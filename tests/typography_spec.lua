local UIManager = install_common_stubs()
function UIManager:scheduleIn(_, callback)
    self.scheduled[#self.scheduled + 1] = callback
end
function UIManager:unschedule(action) self.unscheduled = action end

local Base = widget_class()
function Base:free() end
function Base:setText(text) self.text = text end
local Input = widget_class(Base)
Input.key_events = {}
local modules = {
    ["ffi/blitbuffer"] = {},
    ["ui/font"] = { getFace = function() return {} end },
    ["ui/geometry"] = { new = function(_, opts) return opts end },
    ["ui/event"] = { new = function(_, name, val) return { name, val } end },
    ["ui/widget/container/inputcontainer"] = Input,
    ["device"] = { screen = {
        scaleBySize = function(_, value) return value end,
        getSize = function() return { w = 600, h = 800 } end,
    } },
}
for _, name in ipairs({
    "ui/widget/container/centercontainer", "ui/widget/container/framecontainer", "ui/widget/container/leftcontainer",
    "ui/widget/gesturerange", "ui/gesturerange", "ui/widget/horizontalgroup", "ui/widget/horizontalspan",
    "ui/widget/textwidget", "ui/widget/verticalgroup", "ui/widget/verticalspan", "ui/widget/widget",
}) do modules[name] = Base end
for name, value in pairs(modules) do package.preload[name] = function() return value end end

local saved, flushes = { font_size = 22 }, 0
G_reader_settings = {
    isTrue = function() return false end,
    readSetting = function() return saved end,
    saveSetting = function(_, _, new) saved = new end,
    flush = function() flushes = flushes + 1 end,
}

local document = {
    configurable = { font_size = 22, line_spacing = 100, h_page_margins = { 5, 12 } },
    getCurrentPos = function(self) self.reflows = (self.reflows or 0) + 1 end,
    setFontSize = function(self, value) self.font_size = value end,
    setInterlineSpacePercent = function(self, value) self.line_space = value end,
    setPageMargins = function(self, ...) self.margins = { ... } end,
}
local reader = { ui = {
    document = document, typeset = { unscaled_margins = { 5, 8, 12, 9 } },
    rolling = { xpointer = "page-anchor", updatePos = function(self) self.restored = self.xpointer end },
} }
local Sheet = require("unified.ui.typography")
local closed
local sheet = Sheet.show(reader, function() closed = true end)
local font, lines, margins = sheet.rows[1], sheet.rows[2], sheet.rows[3]
eq(margins.slider:normalize(5), 5)
sheet:_set(font, 26, true)
sheet:_set(font, 28, true)
eq(#UIManager.scheduled, 1)
eq(document.font_size, nil)
UIManager.scheduled[1]()
eq(document.font_size, 28)
eq(reader.ui.rolling.restored, "page-anchor")
eq(document.reflows, 1)
eq(flushes, 0)

sheet:_set(lines, 128, true)
sheet:_set(margins, 24, true)
sheet:_finishPreview()
eq(document.line_space, 130)
eq(document.margins[1], 24)
eq(document.margins[2], 8)
eq(document.margins[3], 24)
eq(document.margins[4], 9)
eq(document.reflows, 2)
check(UIManager.unscheduled)
sheet:_set(margins, 5, false)
eq(document.margins[1], 5)
eq(document.margins[3], 12)
eq(sheet.changed.h_page_margins, nil)
sheet:onCloseWidget()
eq(saved.font_size, 28)
eq(saved.line_spacing, 130)
eq(saved.h_page_margins, nil)
eq(flushes, 1)
check(closed)
