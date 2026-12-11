-- 夜间反色：直接复用 KOReader 自带的开关，状态与阅读器里的夜间模式一致。
local NightMode = {}

function NightMode.isOn()
    local Device = require("device")
    local screen = Device.screen
    if screen and screen.night_mode ~= nil then return screen.night_mode == true end
    return G_reader_settings ~= nil and G_reader_settings:isTrue("night_mode")
end

function NightMode.toggle()
    local UIManager = require("ui/uimanager")
    UIManager:broadcastEvent(require("ui/event"):new("ToggleNightMode"))
    return not NightMode.isOn()
end

return NightMode
