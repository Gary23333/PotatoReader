local UIManager = install_common_stubs()
local Base = widget_class()
function Base:free() self.freed = true end
function Base:setText(text) self.text = text end
function Base:setPercentage(value) self.percentage = value end
local modules = {
    ["ffi/blitbuffer"] = {},
    ["ui/geometry"] = { new = function(_, opts) return opts end },
    ["ui/font"] = { getFace = function() return {} end },
    ["ui/event"] = { new = function(_, name) return name end },
    ["device"] = { screen = {
        scaleBySize = function(_, n) return n end,
        getWidth = function() return 600 end,
        getHeight = function() return 800 end,
    } },
}
for _, name in ipairs({
    "ui/widget/container/centercontainer", "ui/widget/container/framecontainer",
    "ui/widget/horizontalgroup", "ui/widget/progresswidget", "ui/widget/textwidget",
    "ui/widget/verticalgroup", "ui/widget/widget",
}) do modules[name] = Base end
for name, value in pairs(modules) do package.preload[name] = function() return value end end
G_reader_settings = { readSetting = function() return { font_size = 22 } end }
local shelf_opened = 0
local shelf = { open = function() shelf_opened = shelf_opened + 1 end }
package.preload["apps/filemanager/filemanager"] = function() return { instance = { unified_ui = shelf } } end

local drawer
package.preload["unified.ui.control_center"] = function() return {
    show = function(opts) drawer = opts; return opts end,
} end
local page_count_reads = 0
local document = {
    file = "/mnt/us/book/chapter_x.html",
    configurable = {},
    setPageMargins = function(self, ...) self.margins = { ... } end,
    setStatusLineProp = function(self, prop) self.status = prop end,
    getPageCount = function() page_count_reads = page_count_reads + 1; return 10 end,
}
local owner = {
    document = document,
    menu = {}, config = {}, typeset = {}, zones = {},
    view = {
        view_modules = {}, footer = { disableFooter = function(self) self.disabled = true end },
        registerViewModule = function(self, name, widget) self.view_modules[name] = widget end,
    },
}
function owner:registerPostReaderReadyCallback(cb) self.ready = cb end
function owner:registerTouchZones(zones)
    for _, zone in ipairs(zones) do self.zones[zone.id] = zone end
end
function owner:handleEvent(event) self.event = event end
function owner:getCurrentPage() return 2 end
function owner:onClose() self.document = nil end
function owner:showFileManager(path) self.closed_file = path end

local controller = {}
function controller:showGlobalSettings() self.settings = true end
local Reader = require("unified.ui.reader")
eq(Reader.attach({}, controller, {}), nil)
local chrome = Reader.attach(owner, controller, { book = { title = "一本书", source_name = "西红柿" }, chapter = 3 })
check(chrome ~= nil)
check(owner.view.footer.disabled)
check(owner.view.footer.reclaim_height)
eq(document.configurable.font_size, 22)
document:setPageMargins(10, 12, 10, 9)
eq(document.margins[1], 10)
eq(document.margins[2], 12)
eq(document.margins[4], 9)
document:setStatusLineProp(0)
eq(document.status, 1)
owner:ready()
eq(owner.view.view_modules.unified_reader, chrome)
local lane = owner.zones.unified_reader_header
check(lane)
eq(lane.overrides[1], "tap_top_left_corner")
local swipe = owner.zones.unified_reader_swipe
local pan = owner.zones.unified_reader_pan
local release = owner.zones.unified_reader_release
eq(swipe.screen_zone.ratio_h, 1)
eq(pan.ges, "pan")
test_ui = owner
eq(chrome.bars_visible, false)
eq(lane.handler{ pos = { x = 30, y = 15 } }, false)
eq(swipe.handler{ direction = "west", distance = 180 }, false)
eq(swipe.handler{ direction = "north", distance = 12 }, false)
eq(swipe.handler{ direction = "north", distance = 160 }, true)
eq(chrome.bars_visible, true)
eq(#chrome.actions, 5)
-- 底栏：目录 / 上一章 / 下一章 / 排版 / 听。
function controller:openAdjacentChapter(book, chapter, delta)
    self.step = { book = book, chapter = chapter, delta = delta }
end
function controller:showListenMenu(book) self.listen_book = book end
chrome:setBarsVisible(true)
chrome.actions[2].callback()
eq(controller.step.delta, -1)
eq(controller.step.chapter, 3)
eq(controller.step.book, chrome.session.book)
eq(chrome.bars_visible, false)
chrome:setBarsVisible(true)
chrome.actions[3].callback()
eq(controller.step.delta, 1)
chrome:setBarsVisible(true)
chrome.actions[5].callback()
eq(controller.listen_book, chrome.session.book)
eq(chrome.bars_visible, false)
-- 章节进度显示全书位置；总章数未知时只显示当前章。
eq(chrome:_chapterText(), "第 3 章")
chrome.session.book.total_chapters = 513
eq(chrome:_chapterText(), "第3/513章")
chrome.session.book.total_chapters = 2
eq(chrome:_chapterText(), "第 3 章")
chrome.session.book.total_chapters = nil
chrome:setBarsVisible(true)
eq(swipe.handler{ direction = "north", distance = 160 }, true)
eq(chrome.bars_visible, false)
eq(pan.handler{ direction = "north", start_pos = { x = 320, y = 530 } }, true)
eq(chrome.bars_visible, false)
eq(release.handler{ pos = { x = 320, y = 360 } }, true)
eq(chrome.bars_visible, true)
eq(swipe.handler{ direction = "south", distance = 160 }, true)
eq(chrome.bars_visible, false)
eq(owner.event, "HandledAsSwipe")
eq(drawer.actions_label, "阅读设置")
drawer.on_settings()
check(controller.settings)
chrome:updateProgress(5)
local hidden_reads = page_count_reads
for _ = 1, 100 do chrome:updateProgress(6) end
eq(page_count_reads, hidden_reads)
chrome:setBarsVisible(true)
eq(chrome.progress.percentage, 0.6)
eq(chrome.percent.text, "60%")
chrome.back.dimen = { contains = function() return true end }
eq(owner.zones.unified_reader_header.handler{ pos = { x = 30, y = 15 } }, true)
eq(owner.closed_file, document.file)
eq(shelf_opened, 1)
chrome:detach()
eq(owner.view.view_modules.unified_reader, nil)
check(chrome.header.freed)

-- 第一次进入正文时提示一次手势。
local saved_settings, stored = G_reader_settings, {}
G_reader_settings = {
    readSetting = function(_, key) return stored[key] end,
    saveSetting = function(_, key, value) stored[key] = value end,
    flush = function() end,
}
local infos = {}
local hint_controller = { _showInfo = function(_, text) infos[#infos + 1] = text end }
eq(Reader.showFirstRunHint(hint_controller), true)
contains(infos[1], "上滑显示阅读栏")
eq(Reader.showFirstRunHint(hint_controller), false)
eq(#infos, 1)
G_reader_settings = saved_settings
