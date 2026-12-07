#!/usr/bin/env python3
"""Report OpenCode token usage per agent, role, model and week.

Reads the OpenCode SQLite database strictly read-only and only aggregates
numbers. Titles, prompts and message content are never read or stored.
"""
import argparse
import datetime as dt
import json
import os
import sqlite3
import sys
from pathlib import Path

DEFAULT_DB = "~/.local/share/opencode/opencode.db"
DEFAULT_SNAPSHOT_DIR = "~/.local/state/agent-tokens"
MAIN_AGENTS = {"build", "main", "claude", "codex"}
METRICS = ["calls", "input", "output", "reasoning", "cache_read", "cache_write", "fresh_total", "cost"]
INT_METRICS = METRICS[:-1]
DIMENSIONS = ("agent", "role", "model", "week")

QUERY = """
SELECT session_id,
       time_created,
       json_extract(data, '$.agent'),
       json_extract(data, '$.model.providerID'),
       json_extract(data, '$.model.id'),
       json_extract(data, '$.model.variant'),
       json_extract(data, '$.cost'),
       json_extract(data, '$.tokens.input'),
       json_extract(data, '$.tokens.output'),
       json_extract(data, '$.tokens.reasoning'),
       json_extract(data, '$.tokens.cache.read'),
       json_extract(data, '$.tokens.cache.write')
FROM session_message
WHERE type = 'assistant' AND time_created >= ? AND time_created < ?
"""


def role_of(agent):
    return "main" if agent in MAIN_AGENTS else agent


def iso_week(ts_ms):
    year, week, _ = dt.datetime.fromtimestamp(ts_ms / 1000).isocalendar()
    return f"{year}-W{week:02d}"


def num(value):
    return value if isinstance(value, (int, float)) else 0


def fetch(db_path, start_ms, end_ms):
    path = Path(db_path).expanduser()
    if not path.is_file():
        sys.exit(f"agent-tokens: database not found: {path}")
    try:
        conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True, timeout=5)
        conn.execute("PRAGMA query_only = ON")
        return conn.execute(QUERY, (start_ms, end_ms)).fetchall()
    except sqlite3.OperationalError as error:
        sys.exit(f"agent-tokens: cannot read {path} ({error}); is it locked or not an OpenCode database?")


def aggregate(rows, dims):
    groups = {}
    for sid, created, agent, provider, model, variant, cost, tin, tout, tre, cr, cw in rows:
        agent = agent or "unknown"
        model_name = "/".join(p for p in (provider, model) if p) or "unknown"
        if variant:
            model_name += f":{variant}"
        values = {"agent": agent, "role": role_of(agent), "model": model_name, "week": iso_week(created)}
        key = tuple(values[d] for d in dims)
        g = groups.setdefault(key, {"sessions": set(), **{m: 0 for m in METRICS}})
        g["sessions"].add(sid)
        g["calls"] += 1
        g["input"] += int(num(tin))
        g["output"] += int(num(tout))
        g["reasoning"] += int(num(tre))
        g["cache_read"] += int(num(cr))
        g["cache_write"] += int(num(cw))
        g["cost"] += float(num(cost))
    result = []
    for key, g in groups.items():
        g["fresh_total"] = g["input"] + g["output"] + g["reasoning"] + g["cache_write"]
        entry = dict(zip(dims, key))
        entry["sessions"] = len(g.pop("sessions"))
        entry.update(g)
        entry["cost"] = round(entry["cost"], 4)
        result.append(entry)
    sort_key = (lambda e: tuple(e[d] for d in dims)) if "week" in dims else (lambda e: -e["fresh_total"])
    return sorted(result, key=sort_key)


def print_table(entries, dims):
    cols = list(dims) + ["sessions"] + METRICS
    rows = [[str(e[c]) if c != "cost" else f"{e[c]:.2f}" if c in e else "" for c in cols] for e in entries]
    total = {m: sum(e[m] for e in entries) for m in INT_METRICS}
    total["cost"] = sum(e["cost"] for e in entries)
    rows.append(["TOTAL"] + [""] * (len(dims) - 1) + ["-"] + [
        f"{total[m]}" if m != "cost" else f"{total[m]:.2f}" for m in METRICS])
    widths = [max(len(c), *(len(r[i]) for r in rows)) for i, c in enumerate(cols)]
    left = len(dims)
    fmt = lambda r: "  ".join(v.ljust(widths[i]) if i < left else v.rjust(widths[i]) for i, v in enumerate(r))
    print(fmt(cols))
    for r in rows[:-1]:
        print(fmt(r))
    print("  ".join("-" * w for w in widths))
    print(fmt(rows[-1]))


def window(days):
    end = dt.datetime.now()
    start = end - dt.timedelta(days=days)
    return start, end


def snapshot(args):
    start, end = window(7)
    rows = fetch(args.db, int(start.timestamp() * 1000), int(end.timestamp() * 1000))
    # Label by the ISO week of the last full day, so a Monday run records the week that just ended.
    label = iso_week(int((end - dt.timedelta(days=1)).timestamp() * 1000))
    data = {
        "week": label,
        "window_start": start.isoformat(timespec="seconds"),
        "window_end": end.isoformat(timespec="seconds"),
        "by_agent_model": aggregate(rows, ("agent", "model")),
        "by_role": aggregate(rows, ("role",)),
    }
    directory = Path(args.snapshot).expanduser()
    directory.mkdir(parents=True, exist_ok=True)
    target = directory / f"{label}.json"
    tmp = target.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(data, indent=2) + "\n")
    os.replace(tmp, target)
    print(f"agent-tokens: wrote {target}")


def trend(args):
    directory = Path(args.snapshot or DEFAULT_SNAPSHOT_DIR).expanduser()
    files = sorted(directory.glob("????-W??.json"))
    if not files:
        sys.exit(f"agent-tokens: no snapshots in {directory}")
    table, roles = {}, set()
    for f in files:
        for e in json.loads(f.read_text()).get("by_role", []):
            table.setdefault(f.stem, {})[e["role"]] = e["fresh_total"]
            roles.add(e["role"])
    roles = sorted(roles, key=lambda r: -sum(w.get(r, 0) for w in table.values()))
    if args.json:
        print(json.dumps(table, indent=2))
        return
    widths = [max(len(r), 12) for r in roles]
    print("week     " + "  ".join(r.rjust(w) for r, w in zip(roles, widths)))
    for week in sorted(table):
        print(f"{week}  " + "  ".join(str(table[week].get(r, 0)).rjust(w) for r, w in zip(roles, widths)))


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0],
                                formatter_class=argparse.RawDescriptionHelpFormatter,
                                epilog="fresh_total = input + output + reasoning + cache_write. "
                                       "Roles: build/main/claude/codex are grouped as 'main'.")
    p.add_argument("--days", type=int, default=7, help="window in days (default 7)")
    p.add_argument("--by", default="agent",
                   help="comma-separated dimensions: agent, role, model, week (default agent)")
    p.add_argument("--json", action="store_true", help="output JSON")
    p.add_argument("--db", default=DEFAULT_DB, help=f"OpenCode database (default {DEFAULT_DB})")
    p.add_argument("--snapshot", nargs="?", const=DEFAULT_SNAPSHOT_DIR, metavar="DIR",
                   help=f"write the last-7-days snapshot YYYY-Www.json to DIR (default {DEFAULT_SNAPSHOT_DIR})")
    p.add_argument("--trend", action="store_true",
                   help="print per-role fresh_total per week from snapshots (use --snapshot DIR to choose the dir)")
    args = p.parse_args()

    if args.trend:
        return trend(args)
    if args.snapshot:
        return snapshot(args)
    dims = tuple(d.strip() for d in args.by.split(",") if d.strip())
    bad = [d for d in dims if d not in DIMENSIONS]
    if not dims or bad:
        p.error(f"invalid --by {bad or args.by!r}; choose from {', '.join(DIMENSIONS)}")
    start, end = window(args.days)
    rows = fetch(args.db, int(start.timestamp() * 1000), int(end.timestamp() * 1000))
    entries = aggregate(rows, dims)
    if args.json:
        print(json.dumps({"days": args.days, "by": list(dims), "rows": entries}, indent=2))
    else:
        print(f"OpenCode token usage, last {args.days} days, by {','.join(dims)}")
        print_table(entries, dims)


if __name__ == "__main__":
    main()
