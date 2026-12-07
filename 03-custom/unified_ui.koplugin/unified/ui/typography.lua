-- 底部排版弹窗。滑块先刷新控件，再合并正文重排，保留正在读的文字锚点。
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Slider = require("unified.ui.slider")

local Screen = Device.screen
local WHITE, BLACK = Blitbuffer.COLOR_WHITE, Blitbuffer.COLOR_BLACK
local GRAY, PAPER = Blitbuffer.COLOR_GRAY_5, Blitbuffer.COLOR_GRAY_E
local SETTINGS_KEY = "unified_reading_style"

local CONTROLS = {
    { key = "font_size", label = "字号", min = 12, max = 48, step = 1, suffix = "", default = 22 },
    { key = "line_spacing", label = "行距", min = 75, max = 175, step = 5, suffix = "%", default = 100 },
    { key = "h_page_margins", label = "页边距", min = 4, max = 50, step = 2, suffix = "", default = 10 },
}

local function size(value)
    return math.max(1, math.floor(Screen:scaleBySize(value) + 0.5))
end

local function label(text, points, color, bold)
    return TextWidget:new{
        text = text, face = Font:getFace("smallinfofont", points), fgcolor = color or BLACK, bold = bold,
    }
end

local function box(child, width, height, opts)
    opts = opts or {}
    local container = opts.left and LeftContainer or CenterContainer
    return FrameContainer:new{
        margin = 0, padding = 0, bordersize = 0, radius = opts.radius, background = opts.background,
        container:new{ dimen = Geom:new{ w = width, h = height }, child },
    }
end

local function span(height)
    return VerticalSpan:new{ width = size(height) }
end

local function hit(widget, pos)
    return widget and widget.dimen and widget.dimen.x ~= nil and widget.dimen:contains(pos)
end

local Sheet = InputContainer:extend{ modal = true, stop_events_propagation = true }

function Sheet:_row(spec, width)
    local row = { spec = spec }
    local button_width, track_height = size(46), size(36)
    local initial = self.initial[spec.key]
    row.slider = Slider:new{
        dimen = Geom:new{ w = width - 2 * button_width, h = track_height },
        minimum = math.min(spec.min, initial), maximum = math.max(spec.max, initial), step = spec.step,
        value = self.values[spec.key], anchor = initial, knob_size = 10,
    }
    row.value = label(tostring(row.slider.value) .. spec.suffix, 15, GRAY, true)
    local button = { radius = size(9), background = PAPER }
    row.minus = box(label("−", 21), button_width, track_height, button)
    row.plus = box(label("+", 21), button_width, track_height, button)
    self.rows[#self.rows + 1] = row
    return VerticalGroup:new{
        align = "center",
        HorizontalGroup:new{
            align = "center", box(label(spec.label, 17, BLACK, true), width - size(62), size(27), { left = true }),
            box(row.value, size(62), size(27)),
        },
        HorizontalGroup:new{ align = "center", row.minus, row.slider, row.plus },
    }
end

function Sheet:_build()
    if self.surface then self.surface:free() end
    self.rows = {}
    local gutter, inset = size(16), size(18)
    local inner = self.dimen.w - 2 * (gutter + inset + 1)
    local handle = box(Widget:new{ dimen = Geom:new{ w = 1, h = 1 } }, size(38), size(4), {
        radius = size(2), background = Blitbuffer.COLOR_GRAY_B,
    })
    self.done = box(label("完成", 16, WHITE, true), size(75), size(36), {
        radius = size(12), background = BLACK,
    })
    local header = HorizontalGroup:new{
        align = "center",
        box(label("排版", 22, BLACK, true), inner - size(75), size(40), { left = true }),
        self.done,
    }
    local group = VerticalGroup:new{ align = "center", span(12), handle, span(9), header, span(7) }
    for _, spec in ipairs(CONTROLS) do
        group[#group + 1] = self:_row(spec, inner)
        group[#group + 1] = span(8)
    end
    local night = G_reader_settings:isTrue("night_mode")
    local half = size(76)
    self.day = box(label("日间", 15, night and GRAY or WHITE, not night), half, size(35), {
        background = night and PAPER or BLACK, radius = size(8),
    })
    self.night = box(label("夜间", 15, night and WHITE or GRAY, night), half, size(35), {
        background = night and BLACK or PAPER, radius = size(8),
    })
    group[#group + 1] = HorizontalGroup:new{
        align = "center",
        box(label("背景", 17, BLACK, true), inner - 2 * half - size(6), size(36), { left = true }),
        self.day, HorizontalSpan:new{ width = size(6) }, self.night,
    }
    group[#group + 1] = span(16)
    self.gutter = gutter
    self.surface = FrameContainer:new{
        margin = 0, padding = 0, padding_left = inset, padding_right = inset,
        bordersize = 1, color = Blitbuffer.COLOR_GRAY_B, radius = size(18), background = WHITE, group,
    }
    self[1] = self.surface
end

function Sheet:init()
    self.dimen = Screen:getSize()
    self.values, self.initial, self.changed, self.pending = {}, {}, {}, {}
    local document = self.reader.ui.document
    local config = document.configurable
    self.initial_margins = config.h_page_margins
    for _, spec in ipairs(CONTROLS) do
        local value = config[spec.key]
        if spec.key == "h_page_margins" then value = type(value) == "table" and value[1] or nil end
        local actual = tonumber(value) or spec.default
        self.values[spec.key], self.initial[spec.key] = actual, actual
    end
    local rolling = self.reader.ui.rolling
    self.anchor = rolling and (rolling.xpointer or document:getXPointer())
    self.preview_callback = function() self:_preview() end
    self:_build()
    self.ges_events = {
        TypographyTap = { GestureRange:new{ ges = "tap", range = self.dimen } },
        TypographyPan = { GestureRange:new{ ges = "pan", range = self.dimen } },
        TypographyRelease = { GestureRange:new{ ges = "pan_release", range = self.dimen } },
        TypographySwipe = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    self.key_events.Close = { { "Back" } }
end

function Sheet:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local height = self.surface:getSize().h
    self.surface:paintTo(bb, x + self.gutter, y + self.dimen.h - height - self.gutter)
end

function Sheet:onSetDimensions(dimen)
    if not dimen or (self.dimen.w == dimen.w and self.dimen.h == dimen.h) then return end
    self.dimen.w, self.dimen.h = dimen.w, dimen.h
    self.dragging = nil
    self:_build()
    UIManager:setDirty(self, "ui")
end

function Sheet:_preview()
    self.preview_scheduled = nil
    if not next(self.pending) then return end
    local requested = self.pending
    self.pending = {}
    local ui = self.reader.ui
    local doc = ui.document
    if not doc then return end
    local config = doc.configurable
    if requested.font_size then
        config.font_size = requested.font_size
        doc:setFontSize(size(requested.font_size))
    end
    if requested.line_spacing then
        config.line_spacing = requested.line_spacing
        doc:setInterlineSpacePercent(requested.line_spacing)
    end
    if requested.h_page_margins then
        local margin = requested.h_page_margins
        local old = ui.typeset.unscaled_margins
        local right = margin
        if margin == self.initial.h_page_margins and self.initial_margins then right = self.initial_margins[2] end
        config.h_page_margins = { margin, right }
        ui.typeset.unscaled_margins = { margin, old[2], right, old[4] }
        doc:setPageMargins(Screen:scaleBySize(margin), Screen:scaleBySize(old[2]),
            Screen:scaleBySize(right), Screen:scaleBySize(old[4]))
    end
    if ui.rolling then
        if self.anchor then ui.rolling.xpointer = self.anchor end
        doc:getCurrentPos()
        ui.rolling:updatePos()
    else
        ui:handleEvent(Event:new("UpdatePos"))
    end
    UIManager:setDirty("all", "partial")
end

function Sheet:_finishPreview()
    if self.preview_scheduled then UIManager:unschedule(self.preview_callback) end
    self:_preview()
end

function Sheet:_set(row, value, dragging)
    value = row.slider:normalize(value)
    if value == row.slider.value then return end
    local key = row.spec.key
    self.values[key], self.pending[key] = value, value
    self.changed[key] = value ~= self.initial[key] or nil
    row.slider.value = value
    row.value:setText(tostring(value) .. row.spec.suffix)
    UIManager:setDirty(self, dragging and "fast" or "ui", self.surface.dimen)
    if not dragging then
        self:_finishPreview()
    elseif not self.preview_scheduled then
        self.preview_scheduled = true
        UIManager:scheduleIn(0.22, self.preview_callback)
    end
end

function Sheet:onClose()
    UIManager:close(self)
    return true
end

function Sheet:onCloseWidget()
    self:_finishPreview()
    if next(self.changed) then
        local style = G_reader_settings:readSetting(SETTINGS_KEY, {})
        for key in pairs(self.changed) do
            local value = self.values[key]
            style[key] = key == "h_page_margins" and { value, value } or value
        end
        G_reader_settings:saveSetting(SETTINGS_KEY, style)
        G_reader_settings:flush()
    end
    UIManager:setDirty(nil, "ui", self.surface.dimen)
    if self.on_close then self.on_close(self) end
end

function Sheet:onTypographyTap(_, gesture)
    local pos = gesture.pos
    if hit(self.done, pos) or not hit(self.surface, pos) then return self:onClose() end
    if hit(self.day, pos) or hit(self.night, pos) then
        local night = hit(self.night, pos)
        self.reader.ui:handleEvent(Event:new("SetNightMode", night))
        self:_build()
        UIManager:setDirty("all", "full")
        return true
    end
    for _, row in ipairs(self.rows) do
        if hit(row.slider, pos) then self:_set(row, row.slider:valueAt(pos.x)); break end
        if hit(row.minus, pos) then self:_set(row, row.slider.value - row.spec.step); break end
        if hit(row.plus, pos) then self:_set(row, row.slider.value + row.spec.step); break end
    end
    return true
end

function Sheet:onTypographyPan(_, gesture)
    if not self.dragging then
        if gesture.direction ~= "east" and gesture.direction ~= "west" then return true end
        local start = gesture.start_pos or gesture.pos
        for _, row in ipairs(self.rows) do
            if hit(row.slider, start) then self.dragging = row; break end
        end
    end
    if self.dragging then self:_set(self.dragging, self.dragging.slider:valueAt(gesture.pos.x), true) end
    return true
end

function Sheet:_release(pos)
    local row = self.dragging
    if not row then return false end
    self.dragging = nil
    self:_set(row, row.slider:valueAt(pos.x))
    self:_finishPreview()
    return true
end

function Sheet:onTypographyRelease(_, gesture)
    self:_release(gesture.pos)
    return true
end

function Sheet:onTypographySwipe(_, gesture)
    if self:_release(gesture.end_pos or gesture.pos) then return true end
    if gesture.direction == "south" and hit(self.surface, gesture.pos) then return self:onClose() end
    return true
end

function Sheet.show(reader, on_close)
    local sheet = Sheet:new{ reader = reader, on_close = on_close }
    UIManager:show(sheet)
    return sheet
end

return Sheet
