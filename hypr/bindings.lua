-- App shortcuts
local four_zones = require("hypr.four_zones")
local brave_flags = "--max-unused-resource-memory-usage-mb=128 --disk-cache-size=67108864"
local function brave_app(id)
	return ("brave-origin --profile-directory=Default --app-id=%s %s"):format(id, brave_flags)
end
local function browser_profile(browser, class_name)
	return ("%s --profile-directory=Default --class=%s"):format(browser, class_name)
end
local function match_classes(...)
	local classes = {}
	for _, class in ipairs({ ... }) do
		classes[class] = true
	end
	return function(window)
		return classes[window.class] == true
	end
end
local function grid_app(classes, command, default_zone)
	return function()
		four_zones.launch_or_focus(classes, o.launch(command), default_zone)
	end
end
hl.unbind("SUPER + C")
hl.unbind("SUPER + D")
hl.unbind("SUPER + V")
hl.unbind("SUPER + F")
hl.unbind("SUPER + Q")
hl.unbind("SUPER + W")
hl.unbind("SUPER + T")
hl.unbind("SUPER + G")
hl.unbind("SUPER + R")
hl.unbind("SUPER + S")
o.bind(
	"SUPER + C",
	"Foot + tmux",
	grid_app(match_classes("foot-local"), "foot --app-id=foot-local -e tmux new-session -A -s main", 2)
)
o.bind("SUPER + F", "Brave Origin", grid_app(match_classes("brave-origin"), "brave-origin"))
o.bind("SUPER + Q", "Close window", hl.dsp.window.close())
o.bind(
	"SUPER + R",
	"WhatsApp",
	grid_app(
		match_classes("brave-web.whatsapp.com__-Default"),
		"brave-origin --profile-directory=Default --app=https://web.whatsapp.com/"
	)
)
o.rebind("SUPER + X", "Files", grid_app(match_classes("folio"), "folio", 2)) -- Omarchy default: Universal cut
o.bind("SUPER + S", "Files (position 5)", grid_app(match_classes("folio"), "folio", 5))
o.bind("SUPER + W", "Passport", grid_app(match_classes("nz.plu.passport"), "passport"))
o.bind(
	"SUPER + T",
	"Todoist",
	grid_app(
		match_classes("brave-dlgohinmglaoopaiplliaecdpmnepmga-Default"),
		brave_app("dlgohinmglaoopaiplliaecdpmnepmga")
	)
)
o.rebind("SUPER + E", "Metrolist", grid_app(match_classes("Metrolist"), "metrolist"))
o.bind(
	"SUPER + V",
	"Mais Todos",
	grid_app(
		match_classes("google-chrome-maistodos", "google-chrome"),
		browser_profile("google-chrome-stable", "google-chrome-maistodos")
	)
)
-- Windows
hl.unbind("SUPER + B")
o.bind("SUPER + H", "Focus left", hl.dsp.focus({ direction = "l" }))
o.bind("SUPER + ALT + H", "Move window left", hl.dsp.window.move({ direction = "l" }))
o.bind("SUPER + ALT + L", "Move window right", hl.dsp.window.move({ direction = "r" }))
o.bind("SUPER + SHIFT + H", "Resize left", hl.dsp.window.resize({ x = -20, y = 0, relative = true }))
o.bind("SUPER + SHIFT + L", "Resize right", hl.dsp.window.resize({ x = 20, y = 0, relative = true }))
-- Omarchy menus
hl.unbind("SUPER + RETURN")
hl.unbind("SUPER + SHIFT + CTRL + SPACE")
hl.unbind("SUPER + SHIFT + K")
hl.unbind("SUPER + SHIFT + ALT + SPACE")
o.bind("SUPER + U", "Calculator", "omacalc")
o.bind("SUPER + I", "Phone Operate", "omarchy-menu toggle")
hl.unbind("SUPER + Y")
hl.unbind("SUPER + H")
hl.unbind("SUPER + M")
hl.unbind("SUPER + J")
hl.unbind("SUPER + K")
hl.unbind("SUPER + O")
hl.unbind("SUPER + N")
o.bind("SUPER + H", "Focus left", hl.dsp.focus({ direction = "l" }))
o.bind("SUPER + Y", "Reload state", "~/.config/scripts/reload-orchestrator.sh")
o.bind("SUPER + M", "Keybindings", "omarchy-menu-keybindings")
o.bind("SUPER + N", "Theme menu", "omarchy-menu toggle theme")
o.rebind("SUPER + A", "Capture and edit region", "omasnap region --editor=window") -- Omarchy default: Select all
o.bind("SUPER + ALT + Z", "Settings", "omarchy-menu toggle")
o.bind("SUPER + DELETE", "Omarchy menu", "omarchy-menu toggle root")
o.bind("SUPER + RETURN", "Apps menu", "omarchy-menu toggle apps")
-- Media and lock screen
o.bind("code:194", "Previous track", "playerctl previous")
o.bind("code:195", "Play/pause", "playerctl play-pause")
o.bind("code:196", "Next track", "playerctl next")
o.bind("SUPER + code:47", "Lock screen", "omarchy system lock")
o.rebind("SUPER + Z", "Nexus", "~/.local/bin/nexus-toggle")
-- The XING WEI receiver sends F19 when the airmouse's Power button is pressed.
o.bind("F19", "Nexus (airmouse)", "~/.local/bin/nexus-toggle")
o.bind(
	"SUPER + D",
	"Foot + tmux (position 5)",
	grid_app(match_classes("foot-local"), "foot --app-id=foot-local -e tmux new-session -A -s main", 5)
)
-- System shortcuts
hl.unbind("SUPER + BACKSPACE")
hl.unbind("SUPER + P")
hl.unbind("SUPER + SHIFT + M")
hl.unbind("SUPER + SHIFT + B")
hl.unbind("SUPER + SHIFT + W") -- Omarchy default: Omawrite
hl.unbind("SUPER + SHIFT + RETURN")
hl.unbind("SUPER + L")
hl.unbind("SUPER + J")
hl.unbind("SUPER + K")
o.bind("SUPER + BACKSPACE", "Menu de sessão", "omarchy-menu toggle system")
o.bind("SUPER + P", "Selecionar cor da tela", "hyprpicker --autocopy --notify")
o.bind("SUPER + B", "Ativar/silenciar microfone", "~/.config/scripts/mute-microphone.sh")
o.bind(
	"SUPER + SHIFT + M",
	"Reativar tela interna",
	[[hyprctl eval 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1, disabled = false })']]
)
o.bind("SUPER + SHIFT + B", "Toggle fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
o.bind("SUPER + SHIFT + RETURN", "Toggle fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
o.rebind("SUPER + SHIFT + X", "Kill window (pick with cursor)", "hyprctl kill") -- Omarchy default: X
o.bind("SUPER + L", "Focus right", hl.dsp.focus({ direction = "r" }))

-- Previous SUPER + SHIFT actions replaced by the 4K zones.
-- Change the key and uncomment a line to restore an action elsewhere.
-- o.bind("SUPER + SHIFT + E", "Email", { webapp = "https://app.hey.com" }) -- Omarchy default
-- o.bind("SUPER + SHIFT + R", "Set reminder", "omarchy-menu toggle reminder-set")
-- o.bind("SUPER + SHIFT + F", "Full screen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
-- o.bind("SUPER + SHIFT + D", "Docker", { tui = "omarchy-launch-docker-tui" }) -- Omarchy default
-- Omarchy's older SUPER + SHIFT + C action was Calendar (https://app.hey.com/calendar/weeks/).

-- Free SUPER + SHIFT + C (Omarchy's older SUPER + SHIFT + C was Calendar).
-- D toggles floating and C toggles simulated fullscreen; V is the lower-center zone.
hl.unbind("SUPER + SHIFT + C")
hl.unbind("SUPER + SHIFT + D")
hl.unbind("SUPER + SHIFT + V")
-- Cleared Omarchy defaults: Q was Calculator, A was ChatGPT. Z stays unbound.
hl.unbind("SUPER + SHIFT + Q")
hl.unbind("SUPER + SHIFT + A")

-- Restore the SUPER + ALT actions replaced by the former zone shortcuts.
hl.unbind("SUPER + ALT + E")
hl.unbind("SUPER + ALT + R")
hl.unbind("SUPER + ALT + F")
hl.unbind("SUPER + ALT + D")
hl.unbind("SUPER + ALT + C")
o.bind("SUPER + ALT + E", "Emojis", "omarchy-shell shell toggle omarchy.emojis")
o.bind("SUPER + ALT + R", "Show reminders", "omarchy-reminder show")
o.bind("SUPER + ALT + D", "Display", "omarchy-shell shell toggle omarchy.monitor")
o.bind("SUPER + ALT + C", "Control center", "omarchy-menu toggle system")
local window_zone_shortcuts_4k = {
	{ key = "W", zone = 4, name = "upper left" },
	{ key = "F", zone = 5, name = "upper center" },
	{ key = "T", zone = 6, name = "upper right" },
	{ key = "S", zone = 1, name = "lower left" },
	{ key = "V", zone = 2, name = "lower center" },
	{ key = "G", zone = 3, name = "lower right" },
}

hl.unbind("SUPER + SHIFT + E")
hl.unbind("SUPER + SHIFT + R")
o.bind("SUPER + SHIFT + E", "Move window to new workspace", hl.dsp.window.move({ workspace = "emptynm" }))
o.bind("SUPER + SHIFT + D", "Docker", { tui = "omarchy-launch-docker-tui" }) -- Omarchy default
-- Omarchy's older SUPER + SHIFT + C action was Calendar (https://app.hey.com/calendar/weeks/).

-- Free SUPER + SHIFT + C (Omarchy's older SUPER + SHIFT + C was Calendar).
-- D toggles floating and C toggles simulated fullscreen; V is the lower-center zone.
hl.unbind("SUPER + SHIFT + C")
hl.unbind("SUPER + SHIFT + D")
hl.unbind("SUPER + SHIFT + V")
-- Cleared Omarchy defaults: Q was Calculator, A was ChatGPT. Z stays unbound.
hl.unbind("SUPER + SHIFT + Q")
hl.unbind("SUPER + SHIFT + A")

-- Restore the SUPER + ALT actions replaced by the former zone shortcuts.
hl.unbind("SUPER + ALT + E")
hl.unbind("SUPER + ALT + R")
hl.unbind("SUPER + ALT + F")
hl.unbind("SUPER + ALT + D")
hl.unbind("SUPER + ALT + C")
o.bind("SUPER + ALT + E", "Emojis", "omarchy-shell shell toggle omarchy.emojis")
o.bind("SUPER + ALT + R", "Show reminders", "omarchy-reminder show")
o.bind("SUPER + ALT + D", "Display", "omarchy-shell shell toggle omarchy.monitor")
o.bind("SUPER + ALT + C", "Control center", "omarchy-menu toggle system")
local window_zone_shortcuts_4k = {
	{ key = "W", zone = 4, name = "upper left" },
	{ key = "F", zone = 5, name = "upper center" },
	{ key = "T", zone = 6, name = "upper right" },
	{ key = "S", zone = 1, name = "lower left" },
	{ key = "V", zone = 2, name = "lower center" },
	{ key = "G", zone = 3, name = "lower right" },
}

hl.unbind("SUPER + SHIFT + E")
hl.unbind("SUPER + SHIFT + R")
o.bind("SUPER + SHIFT + E", "Move window to new workspace", hl.dsp.window.move({ workspace = "emptynm" }))
-- Floating-window helpers. Window and monitor coordinates are global logical
-- pixels; monitor.size is in physical pixels, so it is divided by the scale,
-- and monitor.reserved holds the bar/panel edges in logical pixels.
local function fit_box(window_box, monitor)
	local scale = monitor.scale > 0 and monitor.scale or 1
	local reserved = monitor.reserved or {}
	local left, top = reserved.left or 0, reserved.top or 0
	local area = {
		x = math.floor(monitor.x + left),
		y = math.floor(monitor.y + top),
		w = math.floor(monitor.width / scale - left - (reserved.right or 0)),
		h = math.floor(monitor.height / scale - top - (reserved.bottom or 0)),
	}
	local w = math.min(window_box.w, area.w)
	local h = math.min(window_box.h, area.h)
	local x = math.max(area.x, math.min(window_box.x, area.x + area.w - w))
	local y = math.max(area.y, math.min(window_box.y, area.y + area.h - h))
	return { x = x, y = y, w = w, h = h }
end

local function active_floating_window()
	local window = hl.get_active_window()
	if window and window.floating then
		return window
	end
end

o.bind("SUPER + SHIFT + D", "Toggle floating window", function()
	local window = hl.get_active_window()
	if not window then
		return
	end
	local was_floating = window.floating
	hl.dispatch(hl.dsp.window.float({ window = window, action = "toggle" }))
	if not was_floating then
		hl.dispatch(hl.dsp.window.resize({ window = window, x = 1920, y = 1080, relative = false }))
		hl.dispatch(hl.dsp.window.center({ window = window }))
	end
end)
o.bind("SUPER + SHIFT + C", "Toggle simulated fullscreen", hl.dsp.window.fullscreen_state({ internal = 0, client = 2, action = "toggle" }))
o.bind("SUPER + SHIFT + R", "Toggle 4K center column", function()
	four_zones.toggle_center_tall()
end)
for _, shortcut in ipairs(window_zone_shortcuts_4k) do
	local key = "SUPER + SHIFT + " .. shortcut.key
	hl.unbind(key)
	o.bind(key, "4K zone " .. shortcut.name, function()
		four_zones.move_active(shortcut.zone)
	end)
end
-- Ctrl-free Omarchy remapping.
-- Applications
hl.unbind("SUPER + CTRL + X")
hl.unbind("SUPER + CTRL + RETURN")
hl.unbind("SUPER + CTRL + V")
hl.unbind("SUPER + ALT + X")
o.bind("SUPER + SHIFT + ALT + RETURN", "Herdr", { omarchy = "terminal-herdr" })
o.bind("SUPER + SHIFT + ALT + V", "Clipboard manager", "omarchy-shell shell toggle omarchy.clipboard")
-- Windows
hl.unbind("SUPER + CTRL + F")
hl.unbind("SUPER + SHIFT + ALT + F")
hl.unbind("SUPER + CTRL + TAB")
hl.unbind("SUPER + SHIFT + ALT + TAB")
hl.unbind("SUPER + CTRL + LEFT")
hl.unbind("SUPER + CTRL + RIGHT")
hl.unbind("SUPER + ALT + TAB")
hl.unbind("SUPER + CTRL + code:20")
hl.unbind("SUPER + CTRL + code:21")
hl.unbind("SUPER + CTRL + SHIFT + code:20")
hl.unbind("SUPER + CTRL + SHIFT + code:21")
hl.unbind("SUPER + ALT + code:20")
hl.unbind("SUPER + ALT + code:21")
hl.unbind("SUPER + SHIFT + ALT + code:20")
hl.unbind("SUPER + SHIFT + ALT + code:21")
o.bind("SUPER + SHIFT + ALT + F", "Tiled full screen", "omarchy-hyprland-window-tiled-fullscreen-toggle")
o.bind("SUPER + SHIFT + ALT + N", "File manager (cwd)", { omarchy = "files-cwd" })
o.bind("SUPER + SHIFT + ALT + TAB", "Former workspace", hl.dsp.focus({ workspace = "previous" }))
o.bind("SUPER + ALT + PAGE_DOWN", "Next window in group", hl.dsp.group.next())
o.bind("SUPER + ALT + PAGE_UP", "Previous window in group", hl.dsp.group.prev())
o.bind(
	"SUPER + SHIFT + ALT + code:20",
	"Expand window left a lot",
	hl.dsp.window.resize({ x = -300, y = 0, relative = true })
)
o.bind(
	"SUPER + SHIFT + ALT + code:21",
	"Shrink window left a lot",
	hl.dsp.window.resize({ x = 300, y = 0, relative = true })
)
o.bind("SUPER + ALT + code:20", "Shrink window up a lot", hl.dsp.window.resize({ x = 0, y = -300, relative = true }))
o.bind("SUPER + ALT + code:21", "Expand window down a lot", hl.dsp.window.resize({ x = 0, y = 300, relative = true }))
-- Global controls
hl.unbind("CTRL + ALT + DELETE")
hl.unbind("CTRL + ALT + TAB")
hl.unbind("CTRL + ALT + SHIFT + TAB")
hl.unbind("SUPER + CTRL + ALT + Delete")

o.bind("SUPER + SHIFT + ALT + Delete", "Close all windows", "omarchy-hyprland-window-close-all")
o.bind("SUPER + ALT + TAB", "Focus on next monitor", hl.dsp.focus({ monitor = "+1" }))
o.bind("SUPER + SHIFT + ALT + PAGE_UP", "Focus on previous monitor", hl.dsp.focus({ monitor = "-1" }))

-- Utilities
o.rebind("PRINT", "Screenshot", "omasnap")
o.rebind("SUPER + CTRL + ALT + C", "Screenshot", "omasnap")
hl.unbind("SUPER + CTRL + E")
hl.unbind("SUPER + CTRL + C")
hl.unbind("SUPER + CTRL + O")
hl.unbind("SUPER + CTRL + H")
hl.unbind("SUPER + CTRL + K")
hl.unbind("SUPER + CTRL + Q")
hl.unbind("SUPER + CTRL + SPACE")
hl.unbind("SUPER + ALT + SPACE")
hl.unbind("SUPER + SHIFT + CTRL + SPACE")
hl.unbind("SUPER + CTRL + BACKSPACE")
hl.unbind("SUPER + CTRL + comma")
hl.unbind("SUPER + CTRL + I")
hl.unbind("SUPER + CTRL + N")
hl.unbind("SUPER + CTRL + Delete")
hl.unbind("SUPER + CTRL + PRINT")
hl.unbind("SUPER + CTRL + S")
hl.unbind("SUPER + CTRL + PERIOD")
hl.unbind("SUPER + CTRL + R")
hl.unbind("SUPER + CTRL + ALT + R")
hl.unbind("SUPER + SHIFT + CTRL + R")
hl.unbind("SUPER + CTRL + ALT + T")
hl.unbind("SUPER + CTRL + ALT + B")
hl.unbind("SUPER + SHIFT + ALT + B")
hl.unbind("SUPER + CTRL + ALT + W")
hl.unbind("SUPER + SHIFT + CTRL + A")
hl.unbind("SUPER + SHIFT + ALT + A")
hl.unbind("SUPER + CTRL + A")
hl.unbind("SUPER + CTRL + B")
hl.unbind("SUPER + CTRL + D")
hl.unbind("SUPER + CTRL + ALT + D")
hl.unbind("SUPER + CTRL + W")
hl.unbind("SUPER + CTRL + P")
hl.unbind("SUPER + CTRL + T")
o.bind("SUPER + SHIFT + ALT + C", "Capture menu", "omarchy-menu toggle capture")
o.bind("SUPER + ALT + O", "Toggle menu", "omarchy-menu toggle toggle")
o.bind("SUPER + SHIFT + ALT + H", "Hardware menu", "omarchy-menu toggle hardware")
o.bind("SUPER + SHIFT + ALT + K", "Herdr keybindings", "omarchy-menu-herdr-keybindings")
o.bind("SUPER + ALT + Q", "Calculator", "omacalc")
o.bind("SUPER + ALT + SPACE", "Background switcher", "omarchy-menu toggle background")
o.bind(
	"SUPER + ALT + BACKSPACE",
	"Toggle single-window square aspect",
	"omarchy-hyprland-window-single-square-aspect-toggle"
)
o.bind_toggle("SUPER + ALT + comma", "Toggle silencing notifications", "notification-silencing")
o.bind_toggle("SUPER + ALT + I", "Toggle locking on idle", "idle")
o.bind_toggle("SUPER + ALT + N", "Toggle nightlight", "nightlight")
o.bind("SUPER + ALT + Delete", "Toggle laptop display", "omarchy-hyprland-monitor-internal toggle")
o.bind("SUPER + ALT + 0", "Toggle laptop display mirroring", "omarchy-hyprland-monitor-internal-mirror toggle")
o.bind("SUPER + ALT + PRINT", "Extract text (OCR) from screenshot", "omarchy-capture-text")
o.bind("SUPER + SHIFT + ALT + S", "Share", "omarchy-menu toggle share")
o.bind("SUPER + ALT + PERIOD", "Transcode", "omarchy-transcode")
o.bind("SUPER + SHIFT + ALT + R", "Clear reminders", "omarchy-reminder clear")
o.bind("SUPER + SHIFT + ALT + T", "Show time", "omarchy-notification-time")
o.bind("SUPER + SHIFT + ALT + B", "Show battery remaining", "omarchy-notification-battery")
o.bind("SUPER + SHIFT + ALT + W", "Toggle weather", "omarchy-notification-weather")
o.bind("SUPER + SHIFT + ALT + A", "Agent", "omarchy-agent --pick")
o.bind("SUPER + ALT + A", "Audio", "omarchy-shell shell toggle omarchy.audio")
o.bind("SUPER + SHIFT + ALT + Y", "Bluetooth", "omarchy-shell shell toggle omarchy.bluetooth")
o.bind("SUPER + SHIFT + ALT + D", "Calendar", "omarchy-shell shell toggle omarchy.clock")
o.bind("SUPER + ALT + W", "Network", "omarchy-shell shell toggle omarchy.network")
o.bind("SUPER + ALT + P", "Power", "omarchy-shell shell toggle omarchy.power")
o.bind("SUPER + ALT + T", "Activity", { tui = "btop" })

-- Bar panels
for panel = 1, 9 do
	hl.unbind("SUPER + CTRL + code:" .. tostring(panel + 9))
	hl.unbind("SUPER + SHIFT + ALT + code:" .. tostring(panel + 9))
end

for panel = 1, 9 do
	o.bind(
		"SUPER + SHIFT + ALT + code:" .. tostring(panel + 9),
		"Bar panel " .. panel,
		"omarchy-shell -q shell togglePanelAt right " .. panel
	)
end
-- Zoom and lock
hl.unbind("SUPER + CTRL + Z")
hl.unbind("SUPER + CTRL + ALT + Z")
hl.unbind("SUPER + CTRL + L")
o.bind("SUPER + SHIFT + ALT + Z", "Zoom in", function()
	local zoom = hl.get_config("cursor.zoom_factor") or 1
	hl.config({ cursor = { zoom_factor = zoom + 1 } })
end)
o.bind("SUPER + SHIFT + ALT + 0", "Reset zoom", function()
	hl.config({ cursor = { zoom_factor = 1 } })
end)
o.bind("SUPER + ALT + L", "Lock system", "omarchy-system-lock")

-- Dictation keys from before Alt + Space and Right Alt became the defaults.
-- Remove these lines to give the keys back to applications.
if o.dictation_installed and o.dictation_installed() then
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end
