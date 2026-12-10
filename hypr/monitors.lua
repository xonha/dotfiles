-- Mode, position and scale are left to Omarchy's display panel, which keeps
-- them per physical monitor in ~/.local/state/omarchy/monitors/settings.
hl.monitor({
  output = "desc:Samsung Electric Company U32J59x HCJR902462",
  vrr = 0,
  sdr_min_luminance = 0.2,
  sdr_max_luminance = 80,
})

local omarchy_gdk_scale = 1
local omarchy_monitor_scale = 1

hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })
