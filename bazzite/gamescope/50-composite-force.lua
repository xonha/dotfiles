-- Sunshine's KMS capture reads a single hardware plane. Without this, gamescope
-- splits the Steam session across several planes and Moonlight shows a black screen.
-- Setting it once is not enough: it is turned off again while the session starts.
local composite_force = gamescope.convars.composite_force

composite_force.value = true
gamescope.hook("OnPostPaint", function()
    if not composite_force.value then
        composite_force.value = true
        info("composite_force was turned off; enabled it again.")
    end
end)
