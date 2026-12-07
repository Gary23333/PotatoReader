local UIManager = install_common_stubs()
local Models = require("unified.models")

local WidgetContainer = widget_class()
local ButtonDialog = widget_class()
local InfoMessage = widget_class()
local InputDialog = widget_class()
function InputDialog:getInputText() return self.input or "" end
function InputDialog:onShowKeyboard() self.keyboard_shown = true end
package.preload["ui/widget/container/widgetcontainer"] = function() return WidgetContainer end
package.preload["ui/widget/buttondialog"] = function() return ButtonDialog end
package.preload["ui/widget/infomessage"] = function() return InfoMessage end
package.preload["ui/widget/inputdialog"] = function() return InputDialog end
package.preload["ui/network/manager"] = function() return { isWifiOn = function() return true end } end
package.preload["ui/event"] = function() return { new = function(_, name, value) return { name, value } end } end

local dispatcher_actions = {}
local Dispatcher = { registerAction = function(_, name, opts) dispatcher_actions[name] = opts end }
package.preload["dispatcher"] = function() return Dispatcher end

local source = {
    id = "fanqie", name = "西红柿",
    cached = { { id = "cached", title = "缓存书", read_timestamp = 10 } },
    fetched = { { id = "b", title = "乙书", read_timestamp = 20 }, { id = "a", title = "甲书", read_timestamp = 30 } },
    saved = 0,
}
function source:isAvailable() return true end
function source:getCachedShelf() return self.cached end
function source:fetchShelf() return self.fetched end
function source:saveShelfSnapshot() self.saved = self.saved + 1 end
function source:normalizeBook(raw) return Models.book(self, raw) end
function source:cacheInfo(book) book.cache_count = 2; return { count = 2 } end
function source:cacheBook(book, count) self.cache_uid = book.uid; self.cache_count = count; return true end
function source:openBook(book) self.opened = book.raw; return true end
function source:fetchChapters(book)
    self.chapter_book = book.raw
    local raw = { itemId = "one", title = "第一章" }
    return { entries = { Models.chapter(self, raw, 1) }, chapters = { raw } }
end
function source:openChapter(book, chapters, index)
    self.opened_chapter = chapters[index].itemId
    return true
end
function source:fetchStore(tab)
    self.store_opened = tab
    return { books = { self:normalizeBook({ id = "store", title = "书城作品" }) } }
end
function source:coverInfo(book) return { path = "/cached/" .. book.book_id .. ".jpg", cached = true } end
function source:fetchCover(book) return self:coverInfo(book).path end
package.preload["unified.sources.fanqie"] = function() return {
    new = function() return source end,
} end
package.loaded["unified.sources.fanqie"] = nil

local Grid = {}
function Grid.show(opts)
    local view = { opts = opts, cover_updates = {}, set_count = 0 }
    local function rebuild(books)
        view.item_table = {}
        for _, book in ipairs(books) do
            view.item_table[#view.item_table + 1] = { book = book, uid = book.uid }
        end
    end
    rebuild(opts.books or {})
    function view:setBooks(books) self.set_count = self.set_count + 1; rebuild(books) end
    function view:updateCover(uid, path)
        self.cover_updates[uid] = path
        return true
    end
    function view:onCloseWidget() if self.opts.on_close then self.opts.on_close() end end
    UIManager:show(view)
    return view
end
package.preload["unified.ui.book_grid"] = function() return Grid end
package.loaded["unified.ui.book_grid"] = nil
local close_widget = UIManager.close
function UIManager:close(widget)
    close_widget(self, widget)
    if widget.onCloseWidget then widget:onCloseWidget() end
end
package.preload["unified.ui.page"] = function() return {
    show = function(opts)
        opts.per_page = 10
        function opts:update(rows) self.rows = rows or self.rows end
        function opts:onCloseWidget() self.closed = true; if self.on_close then self.on_close(self) end end
        function opts:onClose() UIManager:close(self) end
        UIManager:show(opts)
        return opts
    end,
} end

local async = { run = function(work, done)
    local ok, result = pcall(work)
    done(ok, result, ok and nil or result)
end }
package.preload["fanqie.async"] = function() return async end
package.loaded["unified.library"] = nil
package.loaded["main"] = nil
local ui = require("main")
ui.async = async
local menu = {
    registerToMainMenu = function(self, widget) self.widget = widget end,
    setUpdateItemTable = function(self) self.tab_item_table = { {}, {}, { icon = "appbar.settings" } } end,
    onShowMenu = function(self, index) self.active_tab = index end,
}
ui.ui = { fanqie = { name = "filemanagerfanqie" }, menu = menu }
ui:init()
check(dispatcher_actions.unified_ui_bookshelf ~= nil)
eq(menu.widget, ui)
eq(ui:_findFanqie(), ui.ui.fanqie)
eq(ui.registry:list(false)[1].id, "fanqie")

local menu_items = {}
ui:addToMainMenu(menu_items)
eq(menu_items.unified_ui.text, "PotatoReader")
menu_items.unified_ui.callback()
local view = ui.view
check(view ~= nil)
eq(#view.item_table, 2)
eq(source.saved, 1)
view.opts.on_settings()
eq(menu.active_tab, 3)
view.opts.on_recent()
eq(ui.mode, "recent")
eq(#view.item_table, 2)
view.opts.on_shelf()
eq(ui.mode, "shelf")
view.opts.on_store()
eq(source.store_opened, "featured")
eq(ui.view, view)
eq(ui.store.view.item_table[1].book.title, "书城作品")
ui.store.view.opts.on_back()
eq(ui.store, nil)

-- 封面按页回填。
view.opts.on_page_changed(1, 1, 1, view)
eq(view.cover_updates["fanqie:a"], "/cached/a.jpg")

-- 详情 → 三档缓存 → 对应内容源收到 20 章请求。
local current_book = ui.library.by_source.fanqie[1]
view.opts.on_select(current_book)
local detail = ui._detail
check(detail ~= nil)
eq(detail.rows[3].hint, "2 章")
detail.rows[3].callback()
local cache_dialog = ui._cache
eq(cache_dialog.rows[1].label, "缓存后续 10 章")
cache_dialog.rows[2].callback()
eq(source.cache_uid, current_book.uid)
eq(source.cache_count, 20)

-- 阅读与目录都收到西红柿原始对象，而不是统一模型的外壳。
ui:open()
view = ui.view
current_book = ui.library.by_source.fanqie[1]
ui:showBook(current_book)
ui._detail.rows[1].callback()
eq(source.opened, current_book.raw)
eq(ui.view, view)
ui:onSetupShowReader()
eq(ui.view, nil)
ui:open()
view = ui.view
current_book = ui.library.by_source.fanqie[1]
ui:showBook(current_book)
ui._detail.rows[2].callback()
eq(source.chapter_book, current_book.raw)
ui._chapters.rows[1].callback()
eq(source.opened_chapter, "one")

-- 排序与搜索。
ui:open()
view = ui.view
ui:showSort()
ui._sort_dialog.rows[3].callback() -- 书名
eq(ui.sort_key, "title")
eq(ui.sort_asc, true)
eq(view.item_table[1].book.title, "乙书")
ui:showSearch()
ui._search_dialog.input = "乙书"
ui._search_dialog.buttons[1][2].callback()
eq(#view.item_table, 1)
eq(view.item_table[1].book.title, "乙书")
ui:showSearch()
ui._search_dialog.input = "   "
ui._search_dialog.buttons[1][2].callback()
eq(#view.item_table, 2)

-- 内容源状态与来源能力动作。
ui:showSources()
eq(last_shown.rows[1].hint, "已连接")
eq(last_shown.rows[1].subtitle, "2 本藏书")
ui:showActions()
ui._dialog.rows[5].callback()
eq(source.store_opened, "featured")

-- 主模块不直接访问西红柿业务模块。
local main_file = assert(io.open(UNIFIED_ROOT .. "/main.lua", "r"))
local main_source = main_file:read("*a")
main_file:close()
check(not main_source:find('require("fanqie.', 1, true))
