local Bluetooth = require("unified.kindle_bluetooth")
local UIManager = require("ui/uimanager")
local Panel = {}

-- The radio and the A2DP route change independently. Wait for both without sleeping in the UI.
function Panel.show(controller, return_action)
    local page, pending, discovered, last
    local render, connect
    local function alive() return page and not page.closed and controller._bluetooth == page end
    local function find(status, addr)
        for _, d in ipairs(status.devices) do if d.address == addr then return d end end
    end
    local function run(label, action, check, timeout, after, scanning)
        if pending or not alive() then return end
        if not action() then return render("系统未接受请求，请重试或使用原厂设置") end
        pending = label
        local attempts = 0
        render(label)
        local function poll()
            if not alive() then return end
            attempts = attempts + 1
            local status = Bluetooth.status(discovered)
            local ok = check(status)
            if ok or attempts >= timeout then
                pending = nil
                if ok and after then return after(status) end
                render(ok and "操作完成" or scanning and "搜索结束 · 点设备名称配对" or "未确认成功，请刷新或使用原厂设置", status)
            else
                if scanning then render(label, status) end
                UIManager:scheduleIn(scanning and 2 or 1, poll)
            end
        end
        UIManager:scheduleIn(1, poll)
    end

    connect = function(address, enable)
        run(enable and "正在连接音频…" or "正在断开…",
            function() return Bluetooth.setConnected(address, enable) end,
            function(status)
                local device = find(status, address)
                if not enable then return not device or not device.connected end
                return device and device.connected and status.audio_connected == true
            end, 10)
    end
    local function pair(address)
        run("正在配对，请确认设备提示…", function() return Bluetooth.pair(address) end,
            function(status)
                local device = find(status, address)
                return device and device.paired
            end, 12, function(status)
                if find(status,address).connected then render("已配对", status) else connect(address,true) end
            end)
    end
    local function scan()
        discovered = true
        run("正在搜索附近设备…", Bluetooth.scan, function() return false end, 6, nil, true)
    end
    local function controls(status)
        local rows = {}
        if status.powered == nil then
            rows[1] = {label="无法读取蓝牙状态",subtitle="请确认 Kindle 支持蓝牙，或使用原厂设置"}
        else
            local on = status.powered
            rows[1] = {label="蓝牙",hint=on and "关闭" or "开启",active=on, disabled=pending~=nil,
                subtitle=on and "已开启" or "已关闭 · 开启后可搜索耳机和音箱", callback=function()
                    discovered = false
                    run(on and "正在关闭…" or "正在开启…", function() return Bluetooth.setPower(not on) end,
                        function(s) return s.powered == not on end, 6)
                end}
        end
        if status.powered then
            local ready = status.audio_connected
            rows[#rows+1] = {label="蓝牙音频输出",icon="bluetooth",active=ready, hint=ready == nil and "未知" or ready and "已就绪" or "未就绪",
                subtitle=ready and "可以播放有声书和朗读" or "已连接但无声时，请断开后重新连接"}
            if ready and return_action then
                rows[#rows+1] = {label="返回继续", primary=true,callback=function()
                    controller:_closeDialog("_bluetooth")
                    UIManager:nextTick(return_action)
                end}
            end
            rows[#rows+1] = {label="搜索附近设备",subtitle="请先将耳机或音箱置于配对模式",
                hint=pending and "请稍候" or "搜索",disabled=pending~=nil,callback=scan}
            if #status.devices == 0 then rows[#rows+1]={label="暂无可用设备"} end
            for _, device in ipairs(status.devices) do
                local addr, connected, paired = device.address, device.connected, device.paired
                rows[#rows+1] = {label=device.name, active=connected,disabled=pending~=nil,
                    hint=connected and "断开" or paired and "连接" or "配对",
                    subtitle=(connected and "已连接" or paired and "已配对" or "附近设备").." · "..addr:sub(-5),
                    callback=function()
                        if not connected and not paired then pair(addr) else connect(addr,not connected) end
                    end}
            end
        end
        rows[#rows+1]={label="前往原厂蓝牙设置",subtitle="需要输入配对码或无法连接时使用",callback=function()
            controller:confirmExitToKindle()
        end}
        return rows
    end
    render = function(message, status)
        status = status or Bluetooth.status(discovered)
        local subtitle = message or pending or "耳机与音箱"
        local rows = controls(status)
        local parts = {subtitle}
        for _, row in ipairs(rows) do parts[#parts+1]=row.label..(row.hint or "")..(row.subtitle or "") end
        local fingerprint = table.concat(parts,"|")
        if not page then
            page=controller:_page("_bluetooth",{title="蓝牙连接",subtitle=subtitle,rows=rows,
                action_label="刷新",on_action=function() render() end})
        elseif alive() and last~=fingerprint then
            page.subtitle=subtitle
            page:update(rows)
        end
        last=fingerprint
    end
    render()
    return page
end
return Panel
