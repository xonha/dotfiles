-- Tiled 4K workspace: zones 4 5 (1920x1080 each) above zones 1 2 3.
local zone_count = 5
local stash_prefix = "special:four-zones-"
local zone_priority = { 4, 5, 2, 1, 3 }
local zone_by_window = {}
local covered_center_windows = {}
local center_span_window_id
-- Lower rows shown as two halves, keyed by workspace id. Each entry holds the
-- hidden zone and the stable_id of the window to bring back when the split ends.
local row_splits = {}
local preferred_zone_by_class = {
  ["zapfast"] = 3,
  ["brave-cinhimbnkkaeohfgghhklpknlkffjgod-Default"] = 1,
  ["Metrolist"] = 1,
  ["com.metrolist.desktop"] = 1,
  ["brave-dlgohinmglaoopaiplliaecdpmnepmga-Default"] = 1,
  ["bitwarden"] = 3,
  ["brave-origin"] = 5,
  ["google-chrome-maistodos"] = 4,
  ["google-chrome"] = 4,
  ["foot-local"] = 2,
  ["BambuStudio"] = 4,
}
-- Omarchy floats these by default. Tile them however they open, including from
-- the tray or the launcher, where no shortcut is waiting for the window.
local tile_on_open_classes = {
  ["bitwarden"] = true,
}
-- Shortcuts keep these floating; moving one to a zone still tiles it.
local keep_floating_classes = {
  ["folio"] = true,
}
local pending_launches = {}

local function least_populated_zone(count)
  local best = zone_priority[1]
  for index = 2, #zone_priority do
    local zone = zone_priority[index]
    if count(zone) < count(best) then best = zone end
  end
  return best
end

local function target_id(target)
  local window = target.window
  return window and tostring(window.stable_id) or "target:" .. tostring(target.index)
end

local function stashed_zone(window)
  local name = window.workspace and window.workspace.name or ""
  local zone = tonumber(name:match("^special:four%-zones%-(%d)$"))
  return zone and zone >= 1 and zone <= zone_count and zone or nil
end

local function assigned_zone(window)
  return zone_by_window[tostring(window.stable_id)] or stashed_zone(window)
      or preferred_zone_by_class[window.class]
end

local function zone_boxes(area)
  -- The lower zones 1, 2 and 3 take 22%, 56% and 22% of the width.
  local side = math.floor(area.w * 0.22)
  local center = math.floor(area.w * 0.56)
  local center_x = area.x + side
  local right_x = center_x + center
  local right_width = area.x + area.w - right_x
  -- The upper zones are 16:9; the lower row gives up the height the bar takes.
  local half = math.floor(area.w / 2)
  local upper = math.floor(half * 9 / 16)
  local lower_y, lower = area.y + upper, area.h - upper
  return {
    { x = area.x, y = lower_y, w = side, h = lower },
    { x = center_x, y = lower_y, w = center, h = lower },
    { x = right_x, y = lower_y, w = right_width, h = lower },
    { x = area.x, y = area.y, w = half, h = upper },
    { x = area.x + half, y = area.y, w = area.w - half, h = upper },
  }
end

local function split_row_boxes(boxes, hidden)
  local left, right = boxes[1], boxes[3]
  local x, total = left.x, right.x + right.w - left.x
  local half = math.floor(total / 2)
  local first = true
  for zone = 1, 3 do
    if zone ~= hidden then
      boxes[zone].x = first and x or x + half
      boxes[zone].w = first and half or total - half
      first = false
    end
  end
end

local function place_full(targets, box)
  for _, target in ipairs(targets) do target:place(box) end
end

hl.layout.register("four_zones", {
  recalculate = function(ctx)
    local buckets = { {}, {}, {}, {}, {} }
    local workspace, tall_target
    for _, target in ipairs(ctx.targets) do
      local id = target_id(target)
      workspace = workspace or target.window and target.window.workspace
      local zone = target.window and assigned_zone(target.window) or zone_by_window[id]
      if not zone then
        zone = least_populated_zone(function(index) return #buckets[index] end)
      end
      zone_by_window[id] = zone
      if id == center_span_window_id then
        tall_target = target
      else
        table.insert(buckets[zone], target)
      end
    end
    local boxes = zone_boxes(ctx.area)
    if tall_target then
      -- Three full-height columns; zones 2, 4 and 5 are stashed meanwhile.
      for zone = 1, 3 do boxes[zone].y, boxes[zone].h = ctx.area.y, ctx.area.h end
    else
      local split = workspace and row_splits[workspace.id]
      -- A window that reached the hidden zone some other way brings back three columns.
      if split and #buckets[split.hidden] == 0 then split_row_boxes(boxes, split.hidden) end
    end
    for zone, box in ipairs(boxes) do place_full(buckets[zone], box) end
    if tall_target then tall_target:place(boxes[2]) end
  end,

  layout_msg = function(_, msg)
    if msg == "refresh" then return true end
    return "four_zones: expected refresh"
  end,
})

-- The connector can change between docks; identify the Samsung by its EDID.
local function samsung_connected()
  for _, monitor in ipairs(hl.get_monitors()) do
    if (monitor.description or ""):find("Samsung Electric Company U32J59x", 1, true) then
      return monitor
    end
  end
end

-- The zones need the 4K desktop. Below it (game mode, display_mode.sh game)
-- the Samsung counts as absent: its windows tile normally, stashed windows come
-- back, and app shortcuts just focus or launch.
local function zones_enabled(monitor)
  return monitor.width >= 3840
end

local function samsung_monitor()
  local monitor = samsung_connected()
  if monitor and zones_enabled(monitor) then return monitor end
end

local function samsung_layout(monitor)
  if zones_enabled(monitor) then return "lua:four_zones" end
  local configured = hl.get_config("general.layout")
  if type(configured) == "string" and configured ~= "" and not configured:match("^lua:") then
    return configured
  end
  return "dwindle"
end

local function apply_samsung_layout()
  local monitor = samsung_connected()
  if not monitor then return end
  local layout = samsung_layout(monitor)
  hl.workspace_rule({ workspace = "m[" .. monitor.name .. "]", layout = layout })
  -- Workspaces created earlier carry their own rule, so switch each of them too.
  for _, workspace in ipairs(hl.get_workspaces()) do
    if not workspace.special and workspace.monitor and workspace.monitor.name == monitor.name then
      hl.workspace_rule({ workspace = tostring(workspace.id), layout = layout })
    end
  end
end

apply_samsung_layout()
hl.on("monitor.layout_changed", apply_samsung_layout)
-- A config reload resets existing workspaces to the default layout after this
-- file has run, so the rules must be applied again once the reload finishes.
hl.on("config.reloaded", function()
  hl.timer(apply_samsung_layout, { timeout = 10, type = "oneshot" })
end)
hl.on("workspace.created", function(workspace)
  local monitor = samsung_connected()
  if monitor and workspace.monitor and workspace.monitor.name == monitor.name then
    hl.workspace_rule({ workspace = tostring(workspace.id), layout = samsung_layout(monitor) })
  end
end)

local function samsung_workspace()
  local monitor = samsung_monitor()
  if not monitor then return nil end
  return monitor.active_workspace
end

local function first_available_zone(workspace)
  local counts = { 0, 0, 0, 0, 0 }
  for _, window in ipairs(hl.get_windows()) do
    if window.workspace and (window.workspace.id == workspace.id or stashed_zone(window)) then
      local zone = assigned_zone(window)
      if zone then counts[zone] = counts[zone] + 1 end
    end
  end
  return least_populated_zone(function(zone) return counts[zone] end)
end

local function restore_covered_center_windows(workspace)
  if not center_span_window_id then return end
  center_span_window_id = nil
  for _, covered in ipairs(covered_center_windows) do
    if stashed_zone(covered.window) == covered.zone then
      hl.dispatch(hl.dsp.window.move({ window = covered.window,
        workspace = workspace.name, follow = false }))
    end
  end
  covered_center_windows = {}
end

-- Tiled windows visible in a zone, leaving out the one about to be moved.
local function windows_in_zone(workspace, zone, except)
  local found = {}
  for _, window in ipairs(hl.get_windows()) do
    if window.workspace and window.workspace.id == workspace.id and not window.floating and
        assigned_zone(window) == zone and not (except and window.stable_id == except.stable_id) then
      table.insert(found, window)
    end
  end
  return found
end

-- Pick the zone to hide: empty ones first, then the least recently used side.
-- The wanted zone stays, and so does the center when it has a window.
local function zone_to_hide(workspace, wanted, moving)
  local hidden, lowest, lowest_recency
  for zone = 1, 3 do
    local windows = windows_in_zone(workspace, zone, moving)
    local recency = math.huge
    for _, window in ipairs(windows) do recency = math.min(recency, window.focus_history_id) end
    local score = ((#windows > 0 or moving and zone == wanted) and 4 or 0)
        + (zone == wanted and 2 or 0) + (zone == 2 and 1 or 0)
    if not lowest or score < lowest or score == lowest and recency > lowest_recency then
      hidden, lowest, lowest_recency = zone, score, recency
    end
  end
  return hidden
end

local function split_row(workspace, wanted, moving)
  local hidden = zone_to_hide(workspace, wanted, moving)
  local split = { hidden = hidden }
  row_splits[workspace.id] = split
  for _, window in ipairs(windows_in_zone(workspace, hidden, moving)) do
    split.covered = tostring(window.stable_id)
    hl.dispatch(hl.dsp.window.move({ window = window,
      workspace = stash_prefix .. hidden, follow = false }))
  end
end

local function unsplit_row(workspace)
  local split = row_splits[workspace.id]
  row_splits[workspace.id] = nil
  if not split or not split.covered or #windows_in_zone(workspace, split.hidden) > 0 then return end
  for _, window in ipairs(hl.get_windows()) do
    if tostring(window.stable_id) == split.covered and stashed_zone(window) == split.hidden then
      hl.dispatch(hl.dsp.window.move({ window = window,
        workspace = workspace.name, follow = false }))
      return
    end
  end
end

local function show_window(window, zone)
  local workspace = samsung_workspace()
  if not window or not workspace then return end
  if not zone and window.floating and keep_floating_classes[window.class] then
    if not window.workspace or window.workspace.id ~= workspace.id then
      hl.dispatch(hl.dsp.window.move({ window = window, workspace = workspace.name, follow = false }))
    end
    hl.dispatch(hl.dsp.focus({ window = window }))
    return
  end
  if center_span_window_id and tostring(window.stable_id) ~= center_span_window_id then
    restore_covered_center_windows(workspace)
  end
  local id = tostring(window.stable_id)
  local previous_zone = window.workspace and window.workspace.id == workspace.id
      and assigned_zone(window) or nil
  zone = zone or assigned_zone(window) or first_available_zone(workspace)

  -- Showing a window in the hidden zone of a split row swaps it with another zone.
  local target_split = row_splits[workspace.id]
  if target_split and target_split.hidden == zone then
    split_row(workspace, zone, window)
  end

  -- Keep only the selected window on this zone's visible workspace. A named
  -- special workspace holds each replaced window until its app shortcut is used.
  for _, candidate in ipairs(hl.get_windows()) do
    if candidate.stable_id ~= window.stable_id and candidate.workspace and
        candidate.workspace.id == workspace.id and not candidate.floating and
        assigned_zone(candidate) == zone then
      hl.dispatch(hl.dsp.window.move({ window = candidate,
        workspace = stash_prefix .. zone, follow = false }))
    end
  end

  if not window.workspace or window.workspace.id ~= workspace.id then
    hl.dispatch(hl.dsp.window.move({ window = window, workspace = workspace.name, follow = false }))
  end
  hl.dispatch(hl.dsp.window.fullscreen({ window = window, action = "unset" }))
  hl.dispatch(hl.dsp.window.float({ window = window, action = "disable" }))
  zone_by_window[id] = zone

  -- When a window changes zones, reveal one waiting window in its old zone.
  if previous_zone and previous_zone ~= zone then
    local occupied = false
    local waiting
    for _, candidate in ipairs(hl.get_windows()) do
      if candidate.stable_id ~= window.stable_id and candidate.workspace and
          assigned_zone(candidate) == previous_zone then
        if candidate.workspace.id == workspace.id and not candidate.floating then
          occupied = true
          break
        elseif stashed_zone(candidate) == previous_zone then
          waiting = waiting or candidate
        end
      end
    end
    local previous_split = row_splits[workspace.id]
    if previous_split and previous_split.hidden == previous_zone then
      if not occupied and waiting then previous_split.covered = tostring(waiting.stable_id) end
    elseif not occupied and waiting then
      hl.dispatch(hl.dsp.window.move({ window = waiting,
        workspace = workspace.name, follow = false }))
    end
  end

  -- Avoid Hyprland groups here: group:add crashed the compositor on window events.
  hl.dispatch(hl.dsp.focus({ workspace = workspace.name }))
  hl.dispatch(hl.dsp.layout("refresh"))
  hl.dispatch(hl.dsp.focus({ window = window }))
  -- TV apps, opened from the Nexus panel or a shortcut, stay fullscreen.
  if window.class == "rocks.shy.VacuumTube" or window.class == "nz.plu.lounge" then
    hl.dispatch(hl.dsp.window.fullscreen({ window = window, mode = "fullscreen", action = "set" }))
  end
end

hl.on("window.active", function()
  hl.timer(function()
    local workspace = samsung_workspace()
    local active_workspace = hl.get_active_workspace()
    if workspace and active_workspace and workspace.id == active_workspace.id then
      hl.dispatch(hl.dsp.layout("refresh"))

    end
  end, { timeout = 10, type = "oneshot" })
end)

-- Place a window that a shortcut launched. Its title can arrive before it is
-- mapped, while it does not count as floating yet, so go by class here.
local function place_launched(window)
  for index, pending in ipairs(pending_launches) do
    if pending.match(window) then
      table.remove(pending_launches, index)
      if pending.zone or not keep_floating_classes[window.class] then
        show_window(window, pending.zone or preferred_zone_by_class[window.class])
      end
      return true
    end
  end
  return false
end

hl.on("window.open", function(window)
  if window.class == "Kodi" then return end
  if place_launched(window) then return end
  local workspace = samsung_workspace()
  if workspace and window.workspace and window.workspace.id == workspace.id and
      (not window.floating or tile_on_open_classes[window.class]) then show_window(window) end
end)

hl.on("window.title", place_launched)

local function restore_stashed_without_samsung()
  if samsung_workspace() then return end
  center_span_window_id = nil
  covered_center_windows = {}
  local workspace
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name ~= "FALLBACK" and monitor.active_workspace then
      workspace = monitor.active_workspace
      break
    end
  end
  if not workspace then return end

  for _, window in ipairs(hl.get_windows()) do
    if stashed_zone(window) then
      hl.dispatch(hl.dsp.window.move({ window = window,
        workspace = workspace.name, follow = false }))
    end
  end
end

hl.on("monitor.layout_changed", restore_stashed_without_samsung)
hl.on("config.reloaded", restore_stashed_without_samsung)

-- Give the active window the center column at full height, or put it back.
local function toggle_center_tall()
  local workspace = samsung_workspace()
  local window = hl.get_active_window()
  if not workspace or not window or not window.workspace or
      window.workspace.id ~= workspace.id then return end

  local id = tostring(window.stable_id)
  local was_tall = center_span_window_id == id
  restore_covered_center_windows(workspace)
  if not was_tall then
    unsplit_row(workspace)
    center_span_window_id = id
    for _, candidate in ipairs(hl.get_windows()) do
      if candidate.stable_id ~= window.stable_id and candidate.workspace and
          candidate.workspace.id == workspace.id and not candidate.floating then
        local zone = assigned_zone(candidate)
        if zone == 2 or zone == 4 or zone == 5 then
          table.insert(covered_center_windows, { window = candidate, zone = zone })
          hl.dispatch(hl.dsp.window.move({ window = candidate,
            workspace = stash_prefix .. zone, follow = false }))
        end
      end
    end
  end

  hl.dispatch(hl.dsp.window.fullscreen({ window = window, action = "unset" }))
  hl.dispatch(hl.dsp.window.float({ window = window, action = "disable" }))
  hl.dispatch(hl.dsp.layout("refresh"))
  hl.dispatch(hl.dsp.focus({ window = window }))
end

-- Show the lower row as two halves, or bring back its three zones. The column
-- under the cursor stays visible.
local function toggle_split_row()
  local workspace = samsung_workspace()
  local cursor = hl.get_cursor_pos()
  if not workspace or not cursor then return end
  local monitor = samsung_monitor()
  local scale = monitor.scale > 0 and monitor.scale or 1
  local reserved = monitor.reserved or {}
  local left, top = reserved.left or 0, reserved.top or 0
  local width, height = monitor.width / scale, monitor.height / scale
  if cursor.x < monitor.x or cursor.x >= monitor.x + width or
      cursor.y < monitor.y or cursor.y >= monitor.y + height then return end

  local boxes = zone_boxes({ x = monitor.x + left, y = monitor.y + top,
    w = width - left - (reserved.right or 0), h = height - top - (reserved.bottom or 0) })
  if cursor.y < boxes[1].y then return end
  restore_covered_center_windows(workspace)
  local split = row_splits[workspace.id]
  if split and #windows_in_zone(workspace, split.hidden) == 0 then
    unsplit_row(workspace)
  else
    local wanted = cursor.x < boxes[2].x and 1
        or cursor.x < boxes[3].x and 2 or 3
    split_row(workspace, wanted)
  end
  hl.dispatch(hl.dsp.layout("refresh"))
end

return {
  toggle_split_row = toggle_split_row,

  focus_window = function(address)
    local window = hl.get_window("address:" .. address)
    if not window then return end
    if samsung_workspace() and window.monitor and
        window.monitor.name == samsung_monitor().name then
      show_window(window)
    else
      hl.dispatch(hl.dsp.focus({ window = window }))
    end
  end,
  focus_active_if_stashed = function()
    local window = hl.get_active_window()
    if window and stashed_zone(window) then show_window(window) end
  end,
  move_active = function(zone)
    local window = hl.get_active_window()
    local workspace = samsung_workspace()
    if window and workspace and tostring(window.stable_id) == center_span_window_id then
      restore_covered_center_windows(workspace)
    end
    show_window(window, zone)
  end,

  toggle_center_tall = toggle_center_tall,

  launch_or_focus = function(match, command, default_zone)
    local workspace = samsung_workspace()
    local matches = {}
    for _, window in ipairs(hl.get_windows()) do
      if match(window) then table.insert(matches, window) end
    end
    if #matches > 0 then
      local window = matches[1]
      local active = hl.get_active_window()
      for index, candidate in ipairs(matches) do
        if active and candidate.stable_id == active.stable_id then
          window = matches[index % #matches + 1]
          break
        end
      end
      if workspace then
        local zone = default_zone or preferred_zone_by_class[window.class]
        if not default_zone and (window.class:match("^brave%-") or
            window.class:match("^google%-chrome")) then
          zone = assigned_zone(window) or zone
        end
        show_window(window, zone)
      else
        if stashed_zone(window) then
          local active_workspace = hl.get_active_workspace()
          if active_workspace and not active_workspace.special then
            hl.dispatch(hl.dsp.window.move({ window = window,
              workspace = active_workspace.name, follow = false }))
          end
        end
        hl.dispatch(hl.dsp.focus({ window = window }))
      end
      return
    end

    if not workspace then
      hl.dispatch(hl.dsp.exec_cmd(command))
      return
    end

    -- Repeated shortcuts while an app is starting should share the first launch.
    for _, pending in ipairs(pending_launches) do
      if pending.command == command then
        pending.zone = default_zone
        return
      end
    end

    local pending = { match = match, command = command, zone = default_zone }
    table.insert(pending_launches, pending)
    hl.timer(function()
      for index, candidate in ipairs(pending_launches) do
        if candidate == pending then
          table.remove(pending_launches, index)
          break
        end
      end
    end, { timeout = 30000, type = "oneshot" })
    hl.dispatch(hl.dsp.exec_cmd(command))
  end,
}
