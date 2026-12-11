-- 从书架顶部下拉的快捷面板。布局参考 SimpleUI 的 Classic Quick Settings。
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local NetworkMgr = require("ui/network/manager")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Slider = require("unified.ui.slider")

local Screen = Device.screen
local BLACK = Blitbuffer.COLOR_BLACK
local WHITE = Blitbuffer.COLOR_WHITE
local LIGHT_GRAY = Blitbuffer.COLOR_GRAY_E
local GRAY = Blitbuffer.COLOR_GRAY_B
local ICON_DIR = debug.getinfo(1, "S").source:match("^@(.*)/control_center%.lua$") .. "/icons"

local function size(value)
    return math.max(1, math.floor(Screen:scaleBySize(value) + 0.5))
end

local function centered(child, width, height)
    return CenterContainer:new{
        dimen = Geom:new{ w = width, h = height or child:getSize().h },
        child,
    }
end

local function touch_target(child, width, height)
    local wrapper = centered(child, width, height)
    return InputContainer:new{ dimen = wrapper.dimen:copy(), wrapper }
end

local function label(text, bold, max_width)
    return TextWidget:new{ text = text, bold = bold, face = Font:getFace("smallinfofont", 17), max_width = max_width }
end

local function icon(name, width)
    return ImageWidget:new{ file = ICON_DIR .. "/" .. name .. ".svg", width = width, height = width, alpha = true }
end

local function contains(widget, point)
    return widget and widget.dimen and widget.dimen:contains(point)
end

local Panel = InputContainer:extend{ modal = true, stop_events_propagation = true }

function Panel:_addAction(row, action, slot_width, tile_size)
    local face = FrameContainer:new{
        bordersize = 1,
        padding = 0,
        radius = size(12),
        background = action.active and GRAY or LIGHT_GRAY,
        centered(icon(action.icon, size(26)), tile_size - 2, tile_size - 2),
    }
    local stack = VerticalGroup:new{
        align = "center",
        face,
        VerticalSpan:new{ width = size(7) },
        label(action.text, false, slot_width - size(8)),
    }
    local target = touch_target(stack, slot_width)
    row[#row + 1] = target
    self.actions[#self.actions + 1] = { target = target, callback = action.callback }
end

function Panel:_buildLight(content, width)
    local power = self.power
    local step_width = size(40)
    local row_height = size(40)
    self.light = Slider:new{
        dimen = Geom:new{ w = width - 2 * step_width, h = row_height },
        minimum = power.fl_min, maximum = power.fl_max,
        value = math.max(power.fl_min, power:frontlightIntensity()),
    }
    self.light_label = label(self:_lightText(), true)
    self.light_minus = touch_target(label("−", true), step_width, row_height)
    self.light_plus = touch_target(label("+", true), step_width, row_height)
    content[#content + 1] = VerticalSpan:new{ width = size(18) }
    content[#content + 1] = centered(self.light_label, width)
    content[#content + 1] = HorizontalGroup:new{
        align = "center", self.light_minus, self.light, self.light_plus,
    }
end

function Panel:_lightText()
    local light = self.light
    local percent = math.floor(100 * (light.value - light.minimum) / (light.maximum - light.minimum) + 0.5)
    return string.format("前光 %d%%", percent)
end

function Panel:_setLight(value, dragging)
    local light = self.light
    value = math.max(light.minimum, math.min(light.maximum, value))
    if light.value == value then return end
    self.power:setIntensity(value)
    light.value = math.max(light.minimum, self.power:frontlightIntensity())
    self.light_label:setText(self:_lightText())
    UIManager:setDirty(self, dragging and "fast" or "ui", self.surface.dimen)
end

function Panel:init()
    self.dimen = Screen:getSize()
    self.power = Device:getPowerDevice()
    self.actions = {}
    local width = self.dimen.w
    local padding = size(20)
    local inner = width - 2 * padding
    local has_bluetooth_panel = self.on_bluetooth and Device.isKindle and Device:isKindle()
    local count = 2 + (self.on_actions and 1 or 0) + (Device:canSuspend() and 1 or 0)
        + (self.on_settings and 1 or 0) + (has_bluetooth_panel and 1 or 0) + (self.on_audiobooks and 1 or 0) + 1
    local slot_width = math.floor(inner / count)
    local tile_size = math.min(size(58), slot_width - size(6))

    local wifi_on = NetworkMgr:isWifiOn()
    local status = HorizontalGroup:new{
        align = "center",
        label(os.date("%H:%M")),
        HorizontalSpan:new{ width = size(12) },
        label(wifi_on and "Wi-Fi 开" or "Wi-Fi 关"),
        HorizontalSpan:new{ width = size(12) },
        label(string.format("电量 %d%%", self.power:getCapacity())),
    }

    local row = HorizontalGroup:new{ align = "top" }
    self:_addAction(row, { icon = "wifi", text = "Wi-Fi", active = wifi_on, callback = function()
        if NetworkMgr:isWifiOn() then
            NetworkMgr:toggleWifiOff(nil, true)
        else
            NetworkMgr:toggleWifiOn(nil, false, true)
        end
    end }, slot_width, tile_size)
    if has_bluetooth_panel then
        self:_addAction(row, { icon = "bluetooth", text = "蓝牙", callback = self.on_bluetooth,
            active = require("unified.kindle_bluetooth").power() }, slot_width, tile_size)
    end
    if self.on_audiobooks then
        self:_addAction(row, { icon = "headphones", text = "听书", callback = self.on_audiobooks }, slot_width, tile_size)
    end
    if self.on_actions then
        self:_addAction(row, { icon = "library", text = self.actions_label or "书架操作", callback = self.on_actions }, slot_width, tile_size)
    end
    if self.on_settings then
        self:_addAction(row, { icon = "settings", text = "全局设置", callback = self.on_settings }, slot_width, tile_size)
    end
    local NightMode = require("unified.night_mode")
    self:_addAction(row, { icon = "night", text = "夜间", active = NightMode.isOn(), callback = function()
        -- 反色会重绘整个屏幕，先收起面板再切换，避免残影。
        self:onClose()
        UIManager:nextTick(NightMode.toggle)
    end }, slot_width, tile_size)
    self:_addAction(row, { icon = "refresh", text = "全刷", callback = function()
        UIManager:setDirty(nil, "full")
    end }, slot_width, tile_size)
    if Device:canSuspend() then
        self:_addAction(row, { icon = "power", text = "息屏", callback = function()
            UIManager:suspend()
        end }, slot_width, tile_size)
    end

    local content = VerticalGroup:new{
        align = "center",
        VerticalSpan:new{ width = size(24) },
        centered(status, width),
        VerticalSpan:new{ width = size(15) },
        centered(row, width),
    }
    if Device:hasFrontlight() and self.power.fl_max > self.power.fl_min then
        self:_buildLight(content, inner)
    end

    local handle = FrameContainer:new{
        bordersize = 0, padding = 0, radius = size(2), background = GRAY,
        Widget:new{ dimen = Geom:new{ w = size(40), h = size(4) } },
    }
    self.handle = touch_target(handle, width, size(30))
    content[#content + 1] = VerticalSpan:new{ width = size(5) }
    content[#content + 1] = self.handle
    self.surface = FrameContainer:new{
        padding = 0, bordersize = 0, background = WHITE, content,
    }
    self[1] = self.surface

    self.ges_events = {
        TapControl = { GestureRange:new{ ges = "tap", range = self.dimen } },
        SwipeControl = { GestureRange:new{ ges = "swipe", range = self.dimen } },
        PanLight = { GestureRange:new{ ges = "pan", range = self.dimen } },
        ReleaseLight = { GestureRange:new{ ges = "pan_release", range = self.dimen } },
    }
    self.key_events.Close = { { "Back" } }
end

function Panel:onClose()
    UIManager:close(self)
    return true
end

function Panel:onCloseWidget()
    UIManager:setDirty(nil, "ui", self.surface.dimen)
end

function Panel:onTapControl(_, gesture)
    local pos = gesture.pos
    if contains(self.light, pos) then
        self:_setLight(self.light:valueAt(pos.x))
    elseif contains(self.light_minus, pos) then
        self:_setLight(self.light.value - 1)
    elseif contains(self.light_plus, pos) then
        self:_setLight(self.light.value + 1)
    elseif not contains(self.surface, pos) or contains(self.handle, pos) then
        self:onClose()
    else
        for _, action in ipairs(self.actions) do
            if contains(action.target, pos) and action.callback then
                self:onClose()
                action.callback()
                break
            end
        end
    end
    return true
end

function Panel:onPanLight(_, gesture)
    if not self.light_dragging then
        local horizontal = gesture.direction == "west" or gesture.direction == "east"
        if not horizontal or not contains(self.light, gesture.pos) then return false end
        self.light_dragging = true
    end
    self:_setLight(self.light:valueAt(gesture.pos.x), true)
    return true
end

function Panel:onReleaseLight(_, gesture)
    if not self.light_dragging then return false end
    self.light_dragging = false
    self:_setLight(self.light:valueAt(gesture.pos.x))
    UIManager:setDirty(self, "ui", self.surface.dimen)
    return true
end

function Panel:onSwipeControl(_, gesture)
    if self.light_dragging then
        self.light_dragging = false
        UIManager:setDirty(self, "ui", self.surface.dimen)
    elseif gesture.direction == "north" then
        self:onClose()
    elseif contains(self.light, gesture.pos) then
        local signed_distance = gesture.direction == "west" and -(gesture.distance or 0)
            or gesture.direction == "east" and (gesture.distance or 0) or 0
        if signed_distance ~= 0 then
            self:_setLight(self.light:valueAt(gesture.pos.x + signed_distance))
        end
    end
    return true
end

local ControlCenter = {}

function ControlCenter.show(opts)
    local panel = Panel:new(opts or {})
    UIManager:show(panel)
    return panel
end

return ControlCenter
