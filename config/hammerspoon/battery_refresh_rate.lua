-- Caps the built-in display at 60 Hz while on battery and restores the
-- previous rate on AC. Only the built-in display is touched, and only when
-- this module lowered the rate itself (a manual change is never overridden).
local M = {}

M.BATTERY_HZ = 60
M.SETTINGS_KEY = "battery_refresh_rate.restore_hz"

-- Pure decision: returns the target Hz, or nil for "leave it alone".
-- restore_hz is the rate recorded when this module lowered the display.
function M.decide(power_source, current_hz, restore_hz)
    if power_source == "Battery Power" then
        if current_hz > M.BATTERY_HZ then
            return M.BATTERY_HZ, current_hz
        end
        return nil, restore_hz
    end
    if restore_hz ~= nil and current_hz == M.BATTERY_HZ then
        return restore_hz, nil
    end
    return nil, nil
end

local function builtin_screen()
    for _, screen in ipairs(hs.screen.allScreens()) do
        if screen:name():find("Built%-in") then
            return screen
        end
    end
    return nil
end

local function set_freq(screen, freq)
    local mode = screen:currentMode()
    return screen:setMode(mode.w, mode.h, mode.scale, freq, mode.depth)
end

function M.apply()
    local screen = builtin_screen()
    if screen == nil then
        return
    end
    local current_hz = screen:currentMode().freq
    local target, restore_hz = M.decide(
        hs.battery.powerSource(), current_hz, hs.settings.get(M.SETTINGS_KEY))
    if target ~= nil and not set_freq(screen, target) then
        hs.printf("battery_refresh_rate: failed to set %d Hz", target)
        return
    end
    hs.settings.set(M.SETTINGS_KEY, restore_hz)
end

function M.start()
    M.stop()
    M.battery_watcher = hs.battery.watcher.new(M.apply):start()
    M.screen_watcher = hs.screen.watcher.new(M.apply):start()
    M.apply()
end

function M.stop()
    if M.battery_watcher then M.battery_watcher:stop() end
    if M.screen_watcher then M.screen_watcher:stop() end
    M.battery_watcher, M.screen_watcher = nil, nil
end

return M
