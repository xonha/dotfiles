#!/usr/bin/env python3
"""Inspect, enroll, improve, delete, or verify fingerprints on a named fprintd reader."""

import argparse
import json
import sys

from gi.repository import Gio, GLib


BUS_NAME = "net.reactivated.Fprint"
MANAGER_PATH = "/net/reactivated/Fprint/Manager"
MANAGER_INTERFACE = "net.reactivated.Fprint.Manager"
DEVICE_INTERFACE = "net.reactivated.Fprint.Device"
FLAGS = Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION
READER_NAMES = {
    "chipsailing": ("External Reader", "USB Reader", "Chipsailing"),
    "synaptics": ("Internal Reader", "Synaptics"),
}
FINGERS = [
    f"{hand}-{finger}"
    for hand in ("left", "right")
    for finger in ("thumb", "index-finger", "middle-finger", "ring-finger", "little-finger")
]
# Matching compares each scan with the enrolled samples, so samples that cover
# different parts of the finger make later scans more likely to match.
POSITIONS = (
    "the center of the finger, flat",
    "the fingertip",
    "the left side of the finger",
    "the right side of the finger",
    "the lower part of the finger, near the joint",
)
TEST_SCANS = 5
# Calls that may wait for the user to answer a polkit prompt.
NO_TIMEOUT = GLib.MAXINT


def call(proxy, method, parameters=None, timeout=-1):
    return proxy.call_sync(method, parameters, FLAGS, timeout, None)


def cleanup_call(device, method):
    try:
        call(device, method)
    except GLib.Error as error:
        # A disconnected USB reader cannot be stopped or released. Preserve the
        # enrollment/verification result instead of replacing it with this error.
        if not any(
            message in str(error).lower()
            for message in ("removed from the system", "no such device")
        ):
            raise


def proxy_for(connection, path, interface):
    return Gio.DBusProxy.new_sync(
        connection, Gio.DBusProxyFlags.NONE, None, BUS_NAME, path, interface, None
    )


def devices(connection):
    manager = proxy_for(connection, MANAGER_PATH, MANAGER_INTERFACE)
    paths = call(manager, "GetDevices").unpack()[0]
    for path in paths:
        device = proxy_for(connection, path, DEVICE_INTERFACE)
        yield path, device.get_cached_property("name").unpack(), device


def select_device(connection, reader):
    names = READER_NAMES[reader]
    matches = [
        (path, name, device)
        for path, name, device in devices(connection)
        if any(alias.lower() in name.lower() for alias in names)
    ]
    if len(matches) != 1:
        raise RuntimeError(f"Expected one {reader} reader; found {len(matches)}")
    return matches[0]


def enrolled_fingers(device):
    try:
        return call(device, "ListEnrolledFingers", GLib.Variant("(s)", ("",))).unpack()[0]
    except GLib.Error as error:
        if "NoEnrolledPrints" not in error.message:
            raise
        return []


def status_data(connection):
    readers = []
    for path, name, device in devices(connection):
        reader = next(
            (
                key
                for key, aliases in READER_NAMES.items()
                if any(alias.lower() in name.lower() for alias in aliases)
            ),
            "other",
        )
        fingers = enrolled_fingers(device)
        readers.append(
            {
                "reader": reader,
                "name": name,
                "path": path,
                "fingers": fingers,
                "count": len(fingers),
                "stages": device.get_cached_property("num-enroll-stages").unpack(),
            }
        )

    # pam_fprintd 1.94.5 chooses the connected device with the most prints.
    preferred = max(readers, key=lambda item: item["count"], default=None)
    return {
        "readers": readers,
        "preferred": preferred["reader"] if preferred and preferred["count"] else None,
    }


def position_hint(stage, total):
    return POSITIONS[min(stage * len(POSITIONS) // max(total, 1), len(POSITIONS) - 1)]


def scan(device, action, finger):
    """Run one enrollment or verification on a claimed reader; return its final status."""
    enrolling = action == "enroll"
    prefix = "Enroll" if enrolling else "Verify"
    loop = GLib.MainLoop()
    result = {"name": None, "stages": 0}
    total = device.get_cached_property("num-enroll-stages").unpack()
    started = False

    def on_signal(_proxy, _sender, name, parameters):
        if name != f"{prefix}Status":
            return
        status, done = parameters.unpack()
        if status == "enroll-stage-passed":
            result["stages"] += 1
            print(f"Stage {result['stages']}/{total} accepted.", flush=True)
            if not done and result["stages"] < total:
                hint = position_hint(result["stages"], total)
                print(f"  Lift, then touch with {hint}.", flush=True)
        else:
            print(status, flush=True)
        if done:
            result["name"] = status
            loop.quit()

    handler = device.connect("g-signal", on_signal)
    try:
        call(device, f"{prefix}Start", GLib.Variant("(s)", (finger,)), NO_TIMEOUT)
        started = True
        hint = f" with {position_hint(0, total)}" if enrolling else ""
        print(f"Touch the selected reader{hint}.", flush=True)
        loop.run()
    finally:
        device.disconnect(handler)
        if started:
            cleanup_call(device, f"{prefix}Stop")

    if result["name"] in ("enroll-disconnected", "verify-disconnected"):
        print(
            "Reader disconnected during the scan. Try a direct USB port "
            "instead of a hub, then retry.",
            file=sys.stderr,
        )
    return result["name"]


def confirm(question):
    try:
        return input(f"{question} [y/N] ").strip().lower() in ("y", "yes", "s", "sim")
    except EOFError:
        return False


def delete_finger(device, finger):
    call(device, "DeleteEnrolledFinger", GLib.Variant("(s)", (finger,)), NO_TIMEOUT)
    print(f"Deleted {finger} from this reader.", flush=True)


def improve(device, finger):
    """Replace one print with a guided enrollment, then measure how often it matches."""
    # fprintd refuses to enroll a finger twice, so the old print must go first.
    delete_finger(device, finger)
    while True:
        status = scan(device, "enroll", finger)
        if status == "enroll-completed":
            break
        if status == "enroll-disconnected" or not confirm("Enrollment failed. Try again?"):
            print(f"{finger} is no longer enrolled on this reader. Enroll it again.", file=sys.stderr)
            return False

    print(f"\nTesting {finger}: touch the reader {TEST_SCANS} times, as you normally would.")
    matches = 0
    for number in range(1, TEST_SCANS + 1):
        print(f"\nTest {number}/{TEST_SCANS}", flush=True)
        status = scan(device, "verify", finger)
        if status == "verify-disconnected":
            print("Enrollment was saved, but the test did not finish.", file=sys.stderr)
            return False
        matches += status == "verify-match"
    print(f"\n{finger} matched {matches} of {TEST_SCANS} scans.", flush=True)
    if matches < TEST_SCANS - 1:
        print("Clean the sensor, dry your finger, and run improve again.", flush=True)
    return True


def run_action(device, action, finger):
    call(device, "Claim", GLib.Variant("(s)", ("",)))
    try:
        if action == "probe":
            print("Reader claimed successfully.")
            return True

        enrolled = enrolled_fingers(device)
        if action == "enroll" and finger in enrolled:
            raise RuntimeError(f"{finger} is already enrolled on this reader")
        if action in ("delete", "improve") and finger not in enrolled:
            raise RuntimeError(f"{finger} is not enrolled on this reader")

        if action == "delete":
            delete_finger(device, finger)
            return True
        if action == "improve":
            return improve(device, finger)
        expected = "enroll-completed" if action == "enroll" else "verify-match"
        return scan(device, action, finger) == expected
    finally:
        cleanup_call(device, "Release")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("list", "status", "probe", "enroll", "improve", "delete", "verify"))
    parser.add_argument("--reader", choices=READER_NAMES, default="chipsailing")
    parser.add_argument(
        "--finger",
        choices=FINGERS,
        help="defaults to right-index-finger for enroll and to any finger for verify; "
        "required for improve and delete",
    )
    args = parser.parse_args()
    if args.action in ("improve", "delete") and not args.finger:
        parser.error(f"{args.action} requires --finger")
    finger = args.finger or ("any" if args.action == "verify" else "right-index-finger")

    try:
        connection = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        if args.action == "list":
            for path, name, _device in devices(connection):
                print(f"{path}: {name}")
            return 0
        if args.action == "status":
            print(json.dumps(status_data(connection), ensure_ascii=False))
            return 0
        path, name, device = select_device(connection, args.reader)
        print(f"Using {name} at {path}", flush=True)
        # Ask before claiming the reader, so a waiting prompt never blocks PAM.
        if args.action == "delete" and not confirm(f"Delete {finger} from this reader?"):
            return 130
        if args.action == "improve" and not confirm(
            f"This deletes {finger} and enrolls it again; if you stop midway it stays deleted. Continue?"
        ):
            return 130
        return 0 if run_action(device, args.action, finger) else 1
    except (GLib.Error, RuntimeError) as error:
        print(f"Fingerprint operation failed: {error}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\nFingerprint operation cancelled.", file=sys.stderr)
        return 130


if __name__ == "__main__":
    raise SystemExit(main())
