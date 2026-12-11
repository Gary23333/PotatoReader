-- 西红柿正文的沉浸模式、阅读栏与全屏手势。
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local Widget = require("ui/widget/widget")

local Screen = Device.screen
local WHITE, BLACK = Blitbuffer.COLOR_WHITE, Blitbuffer.COLOR_BLACK
local GRAY, PAPER = Blitbuffer.COLOR_GRAY_5, Blitbuffer.COLOR_GRAY_E
local Reader = {}
Reader.__index = Reader

local function scale(n)
    return math.max(1, math.floor(Screen:scaleBySize(n) + 0.5))
end

local function label(value, face, width, muted, bold)
    return TextWidget:new{
        text = value, max_width = width, bold = bold,
        face = Font:getFace("smallinfofont", face), fgcolor = muted and GRAY or BLACK,
    }
end

local function frame(widget, width, height, color)
    return FrameContainer:new{
        bordersize = 0, padding = 0, background = color,
        CenterContainer:new{ dimen = Geom:new{ w = width, h = height }, widget },
    }
end

local function line(width)
    local spacer = Widget:new{ dimen = Geom:new{ w = width, h = 1 } }
    return frame(spacer, width, 1, PAPER)
end

function Reader:_progress()
    local reader = self.ui
    local total = reader.document and reader.document:getPageCount() or 0
    if total < 1 then return 0 end
    local page = self.current_page or reader:getCurrentPage() or 1
    return math.max(0, math.min(1, page / total))
end

-- 「第 336/513 章」：在全书里读到哪。总章数未知时只显示当前章。
function Reader:_chapterText()
    local chapter = self.session.chapter
    if chapter <= 0 then return "本章" end
    local book = self.session.book
    local total = book and tonumber(book.total_chapters) or 0
    if total >= chapter then return string.format("第%d/%d章", chapter, total) end
    return string.format("第 %d 章", chapter)
end

function Reader:_build()
    if self.header then self.header:free(); self.footer:free() end
    local w = Screen:getWidth()
    local side = math.min(scale(112), math.floor(w / 4))
    local head_h, footer_h = self.top - 1, self.bottom - 1
    self.back = frame(label("‹  书架", 18, side, false, true), side, head_h, WHITE)
    self.header = VerticalGroup:new{
        align = "center",
        HorizontalGroup:new{
            align = "center", self.back,
            frame(Widget:new{ dimen = Geom:new{ w = 1, h = 1 } }, w - side, head_h, WHITE),
        },
        line(w),
    }

    local progress_h = scale(29)
    local section = math.floor(w / 4)
    local progress_width = w - 2 * section
    local progress = self.bars_visible and self:_progress() or 0
    self.last_progress = progress
    self.percent_text = string.format("%d%%", math.floor(progress * 100 + 0.5))
    self.progress = ProgressWidget:new{
        width = progress_width, height = scale(4), margin_h = 0, margin_v = 0,
        bordersize = 0, radius = 0, bgcolor = PAPER, fillcolor = BLACK,
        percentage = progress,
    }
    self.percent = label(self.percent_text, 13, section, true)
    local progress_row = HorizontalGroup:new{
        align = "center",
        frame(label(self:_chapterText(), 13, section, true), section, progress_h, WHITE),
        frame(self.progress, progress_width, progress_h, WHITE),
        frame(self.percent, section, progress_h, WHITE),
    }
    local bar = HorizontalGroup:new{ align = "center" }
    self.actions = {}
    local items = {
        { "目录", function()
            self:setBarsVisible(false)
            self.controller:showChapters(self.session.book)
        end },
        { "‹ 上一章", function()
            self:setBarsVisible(false)
            self.controller:openAdjacentChapter(self.session.book, self.session.chapter, -1)
        end },
        { "下一章 ›", function()
            self:setBarsVisible(false)
            self.controller:openAdjacentChapter(self.session.book, self.session.chapter, 1)
        end },
        { "排版", function() self.controller:showReaderSettings(self) end },
        -- 有声书、纯朗读、边看边听、有声书架合并成一个入口，点开再选。
        { "听", function()
            self:setBarsVisible(false)
            self.controller:showListenMenu(self.session.book)
        end },
    }
    for i, option in ipairs(items) do
        local width = math.floor(i * w / #items) - math.floor((i - 1) * w / #items)
        local button = frame(label(option[1], 16, width, false, true), width, footer_h - progress_h, PAPER)
        bar[i] = button
        self.actions[i] = { button = button, callback = option[2] }
    end
    self.footer = VerticalGroup:new{ align = "center", line(w), progress_row, bar }
end

function Reader:paintTo(bb, x, y)
    if not self.bars_visible then return end
    self.header:paintTo(bb, x, y)
    self.footer:paintTo(bb, x, y + Screen:getHeight() - self.bottom)
end

function Reader:setBarsVisible(visible)
    if self.bars_visible == visible then return end
    self.bars_visible = visible
    if visible then self:updateProgress() end
    UIManager:setDirty(self.ui.dialog or self.ui, "ui")
end

function Reader:updateProgress(page)
    if type(page) == "number" then self.current_page = page end
    if not self.bars_visible then return end
    local progress = self:_progress()
    if progress == self.last_progress then return end
    self.last_progress = progress
    self.progress:setPercentage(progress)
    local text = string.format("%d%%", math.floor(progress * 100 + 0.5))
    if text ~= self.percent_text then
        self.percent_text = text
        self.percent:setText(text)
    end
end

function Reader:showControls()
    self:setBarsVisible(false)
    local controller = self.controller
    return require("unified.ui.control_center").show{
        on_actions = function() controller:showReaderSettings(self) end,
        actions_label = "阅读设置",
        on_audiobooks = function() controller:showAudiobooks(self.session.book) end,
        on_bluetooth = function() controller:showBluetooth() end,
        on_settings = function() controller:showGlobalSettings() end,
        on_exit = function() controller:confirmExitToKindle() end,
    }
end

function Reader:returnToShelf()
    local ui = self.ui
    if not ui.document then return true end
    local file = ui.document.file
    ui:onClose(false)
    ui:showFileManager(file)
    -- FileManager normally opens the unified shelf from its startup hook. When
    -- it already exists, showFileManager reuses it and the hook is not called.
    local manager = require("apps/filemanager/filemanager").instance
    local shelf = manager and manager.unified_ui
    if shelf and not shelf.view then shelf:open() end
    return true
end

function Reader:tapTop(gesture)
    if not self.bars_visible then return false end
    if self.back.dimen and self.back.dimen:contains(gesture.pos) then
        return self:returnToShelf()
    end
    return true
end

function Reader:tapBottom(gesture)
    if not self.bars_visible then return false end
    for _, action in ipairs(self.actions) do
        if action.button.dimen and action.button.dimen:contains(gesture.pos) then
            action.callback()
            return true
        end
    end
    return true
end

local function vertical(direction)
    return direction == "north" or direction == "south"
end

function Reader:finishVertical(direction, distance)
    if not vertical(direction) or distance < scale(30) then return false end
    if UIManager:getTopmostVisibleWidget() ~= self.ui then return true end
    self.ui:handleEvent(Event:new("HandledAsSwipe"))
    if direction == "south" then
        self:showControls()
    else
        self:setBarsVisible(not self.bars_visible)
    end
    return true
end

function Reader:swipe(gesture)
    local captured = self.vertical_start ~= nil
    self.vertical_start = nil
    return self:finishVertical(gesture.direction, gesture.distance or 0) or captured
end

function Reader:pan(gesture)
    if not self.vertical_start then
        if not vertical(gesture.direction) then return false end
        self.vertical_start = gesture.start_pos or gesture.pos
    end
    return true
end

function Reader:release(gesture)
    local start = self.vertical_start
    self.vertical_start = nil
    if not start then return false end
    local dy = gesture.pos.y - start.y
    if math.abs(dy) > math.abs(gesture.pos.x - start.x) * 1.2 then
        self:finishVertical(dy > 0 and "south" or "north", math.abs(dy))
    end
    return true
end

function Reader:_registerZones()
    local h = Screen:getHeight()
    local top_zone = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = self.top / h }
    local bottom_zone = { ratio_x = 0, ratio_y = 1 - self.bottom / h, ratio_w = 1, ratio_h = self.bottom / h }
    local full = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = 1 }
    self.ui:registerTouchZones({
        {
            id = "unified_reader_header", ges = "tap", screen_zone = top_zone,
            overrides = { "tap_top_left_corner", "tap_top_right_corner", "readerhighlight_tap", "tap_link",
                "readermenu_tap", "readermenu_ext_tap", "tap_forward", "tap_backward" },
            handler = function(ges) return self:tapTop(ges) end,
        },
        {
            id = "unified_reader_swipe", ges = "swipe", screen_zone = full,
            overrides = { "one_finger_swipe_left_edge_down", "one_finger_swipe_right_edge_down",
                "one_finger_swipe_left_edge_up", "one_finger_swipe_right_edge_up", "readermenu_swipe",
                "readermenu_ext_swipe", "readerconfigmenu_swipe", "readerconfigmenu_ext_swipe",
                "rolling_swipe", "paging_swipe" },
            handler = function(ges) return self:swipe(ges) end,
        },
        {
            id = "unified_reader_pan", ges = "pan", screen_zone = full,
            overrides = { "one_finger_swipe_left_edge_down_pan", "one_finger_swipe_right_edge_down_pan",
                "one_finger_swipe_left_edge_up_pan", "one_finger_swipe_right_edge_up_pan", "readermenu_pan",
                "readermenu_ext_pan", "readerconfigmenu_pan", "readerconfigmenu_ext_pan", "rolling_pan", "paging_pan" },
            handler = function(ges) return self:pan(ges) end,
        },
        {
            id = "unified_reader_release", ges = "pan_release", screen_zone = full,
            overrides = { "rolling_pan_release", "paging_pan_release", "one_finger_swipe_left_edge_down_pan_release",
                "one_finger_swipe_right_edge_down_pan_release", "one_finger_swipe_left_edge_up_pan_release",
                "one_finger_swipe_right_edge_up_pan_release" },
            handler = function(ges) return self:release(ges) end,
        },
        {
            id = "unified_reader_footer", ges = "tap", screen_zone = bottom_zone,
            overrides = { "tap_left_bottom_corner", "tap_right_bottom_corner", "readerhighlight_tap", "tap_link",
                "readerconfigmenu_tap", "readerconfigmenu_ext_tap", "readerfooter_tap", "tap_forward", "tap_backward" },
            handler = function(ges) return self:tapBottom(ges) end,
        },
    })
end

function Reader:resize()
    self:_build()
    self:_registerZones()
end

function Reader:detach()
    local view = self.ui.view
    if view and view.view_modules then view.view_modules.unified_reader = nil end
    if self.header then self.header:free(); self.footer:free() end
end

function Reader.attach(ui, controller, session)
    if not (ui.document and ui.document.setPageMargins and ui.view and ui.typeset) then return nil end
    local chrome = setmetatable({
        ui = ui, controller = controller, session = session,
        bars_visible = false, top = scale(45), bottom = scale(78),
    }, Reader)

    local document = ui.document
    local style = G_reader_settings:readSetting("unified_reading_style", {})
    for _, key in ipairs({ "font_size", "line_spacing", "h_page_margins" }) do
        if style[key] ~= nil then document.configurable[key] = style[key] end
    end
    if document.setStatusLineProp then
        local set_status = document.setStatusLineProp
        document.setStatusLineProp = function(doc) return set_status(doc, 1) end
    end
    local footer = ui.view.footer
    footer.reclaim_height = true
    footer:disableFooter()

    -- Existing ReaderMenu gesture closures call these methods on the instance.
    -- Explicit onShowMenu(index) stays available for Global Settings.
    ui.menu.onTapShowMenu = function() return false end
    ui.menu.onSwipeShowMenu = function() return false end
    ui.menu.onPressMenu = function() chrome:setBarsVisible(not chrome.bars_visible); return true end
    ui.menu.onKeyPressShowMenu = ui.menu.onPressMenu
    ui.onHome = function() return chrome:returnToShelf() end
    if ui.config then
        ui.config.onTapShowConfigMenu = function() return false end
        ui.config.onSwipeShowConfigMenu = function() return false end
    end

    ui:registerPostReaderReadyCallback(function()
        chrome:resize()
        ui.view:registerViewModule("unified_reader", chrome)
        Reader.showFirstRunHint(controller)
    end)
    return chrome
end

-- 沉浸模式默认隐藏所有栏，上滑和下滑手势无法自己被发现，第一次进入正文时提示一次。
local HINT_KEY = "potatoreader_reader_hint_shown"
function Reader.showFirstRunHint(controller)
    if G_reader_settings:readSetting(HINT_KEY) then return false end
    G_reader_settings:saveSetting(HINT_KEY, true)
    G_reader_settings:flush()
    if controller and controller._showInfo then
        controller:_showInfo("上滑显示阅读栏，下滑打开控制中心", 5)
    end
    return true
end

return Reader
