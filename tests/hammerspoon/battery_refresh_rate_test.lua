local repo = _cli.args[2]
local M = dofile(repo .. "/config/hammerspoon/battery_refresh_rate.lua")

local function eq(actual, expected, msg)
    assert(actual == expected, msg .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

eq(M.BATTERY_HZ, 60, "battery rate")

local target, restore

-- on battery at a higher rate: lower it and remember the previous rate
target, restore = M.decide("Battery Power", 120, nil)
eq(target, 60, "battery/120 target")
eq(restore, 120, "battery/120 remembers rate")

-- on battery already at 60 or below: leave it alone, keep what was remembered
target, restore = M.decide("Battery Power", 60, nil)
eq(target, nil, "battery/60 target")
eq(restore, nil, "battery/60 keeps no restore rate")
target, restore = M.decide("Battery Power", 60, 120)
eq(target, nil, "battery/60 after our change: no re-apply")
eq(restore, 120, "battery/60 after our change: keeps restore rate")

-- on AC after we lowered it: restore
target, restore = M.decide("AC Power", 60, 120)
eq(target, 120, "ac/60 ours target")
eq(restore, nil, "ac/60 ours clears restore rate")

-- on AC at 60 that we did not set: a manual choice stays
target, restore = M.decide("AC Power", 60, nil)
eq(target, nil, "ac/60 manual target")
eq(restore, nil, "ac/60 manual restore")

-- on AC at the normal rate: nothing to do
target, restore = M.decide("AC Power", 120, nil)
eq(target, nil, "ac/120 target")

-- on AC, remembered rate but user already changed it away from 60: forget it
target, restore = M.decide("AC Power", 120, 120)
eq(target, nil, "ac/120 stale restore target")
eq(restore, nil, "ac/120 stale restore cleared")

return "ok"
