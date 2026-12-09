local Bluetooth = require("unified.kindle_bluetooth")
local Page = require("unified.ui.page")
local UIManager = require("ui/uimanager")

local Panel = {}

function Panel.show(on_exit)
    local page
    local pending
    local render

    local function change(label, action, reached)
        if pending then return end
        if not action() then
            render("系统未接受请求")
            return
        end
        pending = label
        render(label)
        local attempts = 0
        local function check()
            if page.closed then return end
            attempts = attempts + 1
            local status = Bluetooth.status()
            local done = reached(status)
            if done or attempts >= 6 then
                pending = nil
                render(not done and "操作未确认，请刷新后查看" or nil, status)
            else
                UIManager:scheduleIn(1, check)
            end
        end
        UIManager:scheduleIn(1, check)
    end

    render = function(message, status)
        status = status or Bluetooth.status()
        local rows = {}
        if status.powered == nil then
            rows[1] = { label = "暂时无法读取系统蓝牙状态" }
        else
            local enabled = not status.powered
            rows[1] = {
                label = "蓝牙开关", hint = status.powered and "开" or "关",
                active = status.powered, disabled = pending ~= nil,
                callback = function()
                    change(enabled and "正在开启蓝牙…" or "正在关闭蓝牙…",
                        function() return Bluetooth.setPower(enabled) end,
                        function(current) return current.powered == enabled end)
                end,
            }
        end
        if status.powered then
            local audio = status.audio_connected
            rows[#rows + 1] = {
                label = "蓝牙音频输出",
                hint = audio == nil and "未报告" or (audio and "已就绪" or "未就绪"),
            }
            if #status.devices == 0 then rows[#rows + 1] = { label = "未找到已配对设备" } end
            for _, device in ipairs(status.devices) do
                local connect = not device.connected
                local address = device.address
                rows[#rows + 1] = {
                    label = device.name, hint = connect and "连接" or "断开",
                    active = device.connected, disabled = pending ~= nil,
                    callback = function()
                        change(connect and "正在连接…" or "正在断开…",
                            function() return Bluetooth.setConnected(address, connect) end,
                            function(current)
                                for _, listed in ipairs(current.devices) do
                                    if listed.address == address then return listed.connected == connect end
                                end
                                return not connect and current.powered == true
                            end)
                    end,
                }
            end
        end
        if on_exit then rows[#rows + 1] = { label = "前往原厂系统配对新设备", callback = function()
            page:onClose()
            on_exit()
        end } end
        local subtitle = message or pending or "Kindle 音频设备"
        if page then
            page.subtitle = subtitle
            page:update(rows)
        else
            page = Page:new{
                title = "蓝牙", subtitle = subtitle, rows = rows, action_label = "刷新",
                on_action = function() render() end,
            }
            UIManager:show(page)
        end
    end

    render()
    return page
end

return Panel
