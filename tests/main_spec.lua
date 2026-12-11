local UIManager = install_common_stubs()
local Models = require("unified.models")
local settings = {}
G_reader_settings = {
    readSetting = function(_, key) return settings[key] end,
    saveSetting = function(_, key, value) settings[key] = value end,
    flush = function() settings.flushed = true end,
}

local WidgetContainer = widget_class()
local ButtonDialog = widget_class()
local InfoMessage = widget_class()
local InputDialog = widget_class()
local ConfirmBox = widget_class()
function InputDialog:getInputText() return self.input or "" end
function InputDialog:onShowKeyboard() self.keyboard_shown = true end
package.preload["ui/widget/container/widgetcontainer"] = function() return WidgetContainer end
package.preload["ui/widget/buttondialog"] = function() return ButtonDialog end
package.preload["ui/widget/infomessage"] = function() return InfoMessage end
package.preload["ui/widget/inputdialog"] = function() return InputDialog end
package.preload["ui/widget/confirmbox"] = function() return ConfirmBox end
local kindle = true
package.preload["device"] = function() return { isKindle = function() return kindle end } end
package.preload["ui/network/manager"] = function() return { isWifiOn = function() return true end } end
package.preload["ui/event"] = function() return { new = function(_, name, value) return { name, value } end } end

local dispatcher_actions = {}
local Dispatcher = { registerAction = function(_, name, opts) dispatcher_actions[name] = opts end }
package.preload["dispatcher"] = function() return Dispatcher end

local source = {
    id = "fanqie", name = "西红柿",
    cached = { { id = "cached", title = "缓存书", read_timestamp = 10 } },
    fetched = { { id = "b", title = "乙书", read_timestamp = 20 }, { id = "a", title = "甲书", read_timestamp = 30 } },
    saved = 0, configured = true, welcome_hint = "扫码登录", welcome_label = "西红柿小说",
}
function source:isAvailable() return self.installed ~= false end
function source:accountReady() return self:isAvailable() and self.configured end
function source:login(on_change) self.on_change = on_change end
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

local second = {
    id = "weread", name = "XX 读书", local_only = true,
    configure_when_unavailable = true, ready_label = "已导入",
    login_label = "导入 XX 读书书架与书城",
    welcome_hint = "官方授权", welcome_label = "XX 读书",
    store_tabs = { "featured", "search" },
    store_labels = { featured = "为你推荐" },
    search_title = "搜索已导入书籍",
    store_empty_text = "尚无推荐快照，可搜索已导入书籍",
    book = { id = "snapshot", title = "导入图书", last_read_at = 40 },
}
function second:isAvailable() return self.configured == true end
second.accountReady = second.isAvailable
function second:login(on_change) self.on_change = on_change end
function second:showAuthorization(on_close)
    self.authorization_opened, self.authorization_closed = true, on_close
end
function second:fetchShelf() return { self.book } end
function second:fetchStore(tab, options)
    self.last_tab, self.last_query = tab, options.query
    if tab == "featured" then return { books = {} } end
    return { books = { Models.book(self, self.book) } }
end
function second:readingLink(book) return book.book_id == "snapshot" end
function second:showReadingLink(book) self.opened_link = book.book_id end
function second:hasChapters(book) return book.book_id == "snapshot" end
function second:fetchChapters()
    return { entries = { Models.chapter(self, { id = "chapter", title = "导入目录条目" }, 1) } }
end
package.preload["unified.sources.weread"] = function() return { new = function() return second end } end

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
    function view:setBooks(books, state)
        self.set_count = self.set_count + 1
        self.state = state
        rebuild(books)
    end
    function view:setWifi(on) self.wifi = on end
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
eq(ui.registry:list(false)[2].id, "weread")
eq(ui:_findFanqie({ { name = "filemanagerweread", showBookshelf = function() end } }), nil)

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
check(ui.store.view.opts.on_category)
ui.store.view.opts.on_rank()
eq(source.store_opened, "rank")
ui.store.view.opts.on_back()
eq(ui.store, nil)

-- 封面按页回填。
view.opts.on_page_changed(1, 1, 1, view)
eq(view.cover_updates["fanqie:a"], "/cached/a.jpg")

-- A page change cancels pending work and a late callback cannot repaint it.
local original_async, original_info = ui.library.async, source.coverInfo
local pending, cancelled = {}, 0
source.coverInfo = function() return { path = "/new", url = "https://example.com/cover" } end
ui.library.async = { run = function(_, done)
    pending[#pending + 1] = done
    return { cancel = function() cancelled = cancelled + 1 end }
end }
view.opts.on_page_changed(1, 1, 2, view)
eq(#pending, 1)
view.opts.on_page_changed(2, 2, 2, view)
eq(cancelled, 1)
eq(#pending, 2)
pending[1](true, "/stale")
eq(view.cover_updates["fanqie:a"], "/cached/a.jpg")
eq(#pending, 2)
pending[2](true, "/new")
eq(view.cover_updates["fanqie:b"], "/new")
eq(view.cover_job, nil)
ui.library.async, source.coverInfo = original_async, original_info

-- 详情 → 三档缓存 → 对应内容源收到 20 章请求。
local current_book = ui.library.by_source.fanqie[1]
function source:audioCatalog() return {} end
function source:audioText() return "" end

-- 读过的书：点按直接续读（首次提示一次），长按进详情。
source.opened = nil
eq(ui._detail, nil)
view.opts.on_select(current_book)
eq(source.opened, current_book.raw)
eq(ui._detail, nil)
contains(last_shown.text, "长按查看详情")
eq(settings.potatoreader_tap_hint_shown, true)
_G.last_shown = nil
source.opened = nil
view.opts.on_select(current_book)
eq(source.opened, current_book.raw)
eq(last_shown, nil, "提示只出现一次")
-- 打开失败给出中文原因。
local open_book_ok = source.openBook
function source:openBook() return nil, "fanqie_unavailable" end
view.opts.on_select(current_book)
eq(last_shown.text, "无法打开书籍：西红柿内容插件未安装或未启用")
source.openBook = open_book_ok
-- 没有阅读记录的书两种手势都进详情。
local fresh = source:normalizeBook({ id = "fresh", title = "新书" })
source.opened = nil
view.opts.on_select(fresh)
eq(source.opened, nil)
check(ui._detail ~= nil)
ui:_closeDialog("_detail")
view.opts.on_hold(fresh)
check(ui._detail ~= nil)
ui:_closeDialog("_detail")

view.opts.on_hold(current_book)
local detail = ui._detail
check(detail ~= nil)
-- 听书入口合并为一个，进去再选本地有声书 / 生成有声书 / 有声书架。
local listen_row
for _, row in ipairs(detail.rows) do if row.label == "听书" then listen_row = row end end
check(listen_row ~= nil)
for _, row in ipairs(detail.rows) do check(row.label ~= "听这本书" and row.label ~= "生成有声书") end
listen_row.callback()
eq(ui._listen.rows[1].label, "本地有声书")
eq(ui._listen.rows[2].label, "生成有声书")
eq(ui._listen.rows[2].hint, "MiMo")
eq(ui._listen.rows[3].label, "有声书架")
ui:_closeDialog("_listen")
-- 继续阅读带上已读章数。
eq(detail.rows[1].label, "继续阅读")
eq(detail.rows[1].hint, nil, "只有阅读时间、没有章数时不显示章号")
contains(detail.hero.meta, " · ")
local with_chapters = source:normalizeBook({ id = "ch", title = "章数书", total_chapters = 50, read_chapters = 7 })
eq(ui:showBook(with_chapters).rows[1].hint, "第 7 章")
ui:_closeDialog("_detail")
ui:showBook(current_book)
-- 简介全文放在单独一页；没有简介的书没有这一行。
local intro_row
for _, row in ipairs(detail.rows) do if row.label == "简介" then intro_row = row end end
if current_book.description ~= "" then
    check(intro_row ~= nil)
    intro_row.callback()
    eq(ui._intro.transcript, current_book.description)
    ui._intro.rows[1].callback()
    eq(ui._intro, nil)
else
    eq(intro_row, nil)
end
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
-- 打开失败时显示中文原因，不暴露内部错误码。
local open_book = source.openBook
function source:openBook() return nil, "fanqie_unavailable" end
ui._detail.rows[1].callback()
eq(last_shown.text, "无法打开书籍：西红柿内容插件未安装或未启用")
function source:openBook() return nil, "x.lua:12: attempt to index a nil value" end
ui._detail.rows[1].callback()
eq(last_shown.text, "无法打开书籍：操作失败，请稍后重试")
source.openBook = open_book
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

-- 阅读栏的上一章 / 下一章。
local original_fetch = source.fetchChapters
function source:fetchChapters(book)
    local raws, entries = {}, {}
    for i, id in ipairs({ "c1", "c2", "c3" }) do
        raws[i] = { itemId = id, title = "章" .. i }
        entries[i] = Models.chapter(self, raws[i], i)
    end
    return { entries = entries, chapters = raws }
end
source.opened_chapter = nil
eq(ui:openAdjacentChapter(current_book, 2, 1), true)
eq(source.opened_chapter, "c3")
ui:openAdjacentChapter(current_book, 2, -1)
eq(source.opened_chapter, "c1")
source.opened_chapter = nil
ui:openAdjacentChapter(current_book, 3, 1)
eq(source.opened_chapter, nil)
eq(last_shown.text, "已经是最后一章")
ui:openAdjacentChapter(current_book, 1, -1)
eq(last_shown.text, "已经是第一章")
-- 不知道当前章时退回目录。
ui:openAdjacentChapter(current_book, 0, 1)
check(ui._chapters ~= nil)
ui:_closeDialog("_chapters")
source.fetchChapters = original_fetch

-- 阅读栏的「听」菜单集中了所有听书入口。
local listened = {}
ui.showPlainTTS = function(_, selection, options) listened[#listened + 1] = options and options.follow and "follow" or "plain" end
ui.showAudiobooks = function() listened[#listened + 1] = "audiobooks" end
ui.showGeneratedAudio = function() listened[#listened + 1] = "generated" end
ui:showListenMenu(current_book)
local labels = {}
for i, row in ipairs(ui._listen.rows) do labels[i] = row.label end
eq(table.concat(labels, "|"), "朗读本页或本章|边看边听|有声书|有声书架")
for _, row in ipairs(ui._listen.rows) do
    ui:showListenMenu(current_book)
    for _, again in ipairs(ui._listen.rows) do
        if again.label == row.label then again.callback() end
    end
    eq(ui._listen, nil, "选择后菜单关闭")
end
eq(table.concat(listened, "|"), "plain|follow|audiobooks|generated")
ui.showPlainTTS, ui.showAudiobooks, ui.showGeneratedAudio = nil, nil, nil

-- 书架播放条跟随播放状态。
local Player = require("unified.ui.now_playing")
local real_summary = Player.summary
view = ui.view
view.mini = "unset"
function view:setMiniPlayer(value) self.mini = value; return true end
Player.summary = function() return "正在播放 · 第一段" end
eq(ui:refreshMiniPlayer(), true)
eq(view.mini, "正在播放 · 第一段")
Player.summary = function() return nil end
ui:refreshMiniPlayer()
eq(view.mini, nil)
Player.summary = real_summary
view.setMiniPlayer = nil
eq(ui:refreshMiniPlayer(), false)

-- 追更缓存：默认关闭；开启后连上 Wi-Fi 才缓存最近在读那本书的后续 10 章。
eq(ui:followCacheEnabled(), false)
source.cache_uid, source.cache_count = nil, nil
eq(ui:followCache(), false)
eq(source.cache_uid, nil, "默认不缓存")
ui:showActions()
local follow_row
for _, row in ipairs(ui._dialog.rows) do if row.label == "追更缓存" then follow_row = row end end
check(follow_row ~= nil)
eq(follow_row.hint, "关")
follow_row.callback()
eq(ui:followCacheEnabled(), true)
eq(ui._dialog.rows[#ui._dialog.rows - 1].hint == "开" or ui._dialog.rows[#ui._dialog.rows].hint == "开", true)
ui:_closeDialog("_dialog")
eq(ui:followCache(), true)
eq(source.cache_count, 10)
check(source.cache_uid ~= nil)
local followed = source.cache_uid
source.cache_uid, source.cache_count = nil, nil
eq(ui:followCache(), false, "6 小时内不重复")
eq(source.cache_uid, nil)
settings.potatoreader_follow_cache_at[followed] = os.time() - 7 * 3600
ui:onNetworkConnected()
eq(source.cache_uid, followed, "连上网络时触发")
eq(source.cache_count, 10)
-- 关掉后不再触发；读完的书不缓存。
source.cache_uid = nil
settings.potatoreader_follow_cache_at = {}
ui:setFollowCache(false)
eq(ui:followCache(), false)
ui:setFollowCache(true)
local recent_book = require("unified.library").recentBooks(ui.library:allBooks(), 1)[1]
recent_book.progress = 1
eq(ui:followCache(), false)
recent_book.progress = 0
ui:setFollowCache(false)

-- 排序与搜索。
ui:open()
view = ui.view
ui:showSort()
eq(ui._sort_dialog.rows[1].label, "筛选")
ui._sort_dialog.rows[4].callback() -- 书名
eq(ui.sort_key, "title")
eq(ui.sort_asc, true)
eq(view.item_table[1].book.title, "乙书")
-- 筛选：从「排序与筛选」进入，只留下符合条件的书；置顶的书永远在最前。
ui:showSort()
ui._sort_dialog.rows[1].callback()
eq(ui._sort_dialog, nil)
local filter_labels = {}
for i, row in ipairs(ui._filter_dialog.rows) do filter_labels[i] = row.label end
eq(table.concat(filter_labels, "|"), "全部|在读|未读|已读完|有更新|已缓存")
ui._filter_dialog.rows[3].callback() -- 未读
eq(ui.state_filter, "unread")
eq(ui._filter_dialog, nil)
eq(view.opts == nil or true, true)
contains(ui:_viewState(2).meta, "筛选 · 未读")
eq(ui:_viewState(2).empty_text, "没有「未读」的书")
ui.state_filter = "all"
ui:_render(true)
local first_uid = view.item_table[1].book.uid
local last_uid = view.item_table[#view.item_table].book.uid
check(first_uid ~= last_uid)
eq(ui:isPinned(view.item_table[#view.item_table].book), false)
eq(ui:togglePin(view.item_table[#view.item_table].book), true)
eq(last_shown.text, "已置顶")
eq(settings.potatoreader_pinned_books[1], last_uid)
eq(view.item_table[1].book.uid, last_uid, "置顶后排到最前")
eq(view.item_table[1].book.pinned, true)
eq(ui:togglePin(view.item_table[1].book), false)
eq(last_shown.text, "已取消置顶")
eq(#settings.potatoreader_pinned_books, 0)
eq(view.item_table[1].book.uid, first_uid)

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

-- 导入来源复用书架、最近阅读、来源选择、书城、详情和只读目录。
ui.store:close()
ui:showSources()
eq(last_shown.rows[3].hint, "未配置")
eq(last_shown.rows[4].label, "导入 XX 读书书架与书城")
last_shown.rows[4].callback()
eq(ui._dialog, nil)
second.configured = true
second.on_change()
eq(#ui.library:allBooks(), 3)
ui:setMode("recent")
eq(ui.view.item_table[1].uid, "weread:snapshot")
ui:setMode("shelf")
ui:showSources()
eq(last_shown.rows[3].hint, "已导入")
ui:showStore()
eq(last_shown.title, "选择书城")
eq(last_shown.rows[1].label, "西红柿")
eq(last_shown.rows[2].label, "XX 读书")
last_shown.rows[2].callback()
local second_store = ui.store
eq(second_store.source, second)
eq(second_store.view.opts.store_tabs[1].label, "为你推荐")
eq(#second_store.view.opts.store_tabs, 1)
eq(second_store.view.opts.on_rank, nil)
eq(second_store.view.opts.on_category, nil)
eq(second_store.view.state.empty_text, second.store_empty_text)
second_store.view.opts.on_search()
eq(last_shown.title, "搜索已导入书籍")
last_shown.input = " 导入 "
last_shown.buttons[1][2].callback()
eq(second.last_tab, "search")
eq(second.last_query, "导入")
eq(second_store.view.item_table[1].uid, "weread:snapshot")
second_store.view.opts.on_select(second_store.view.item_table[1].book)
eq(ui._detail.hero.title, "导入图书")
eq(#ui._detail.rows, 3)
eq(ui._detail.rows[3].label, "听书")
eq(ui._detail.rows[1].label, "手机扫码打开")
ui._detail.rows[1].callback()
eq(second.opened_link, "snapshot")
ui._detail.rows[2].callback()
eq(ui._chapters.rows[1].label, "导入目录条目")
eq(ui._chapters.rows[1].callback, nil)
ui:_closeDialog("_chapters")
ui:_closeDialog("_detail")
local metadata_only = Models.book(second, { id = "metadata", title = "仅有元数据" })
eq(ui:showBook(metadata_only).rows[1].label, "听书")
ui:_closeDialog("_detail")
second_store.view.opts.on_sources()
check(last_shown.rows[2].active)
last_shown.rows[1].callback()
eq(ui.store.source, source)
check(second_store.closed)

-- 正在刷新另一个来源时，配置变化让旧一轮结果失效。
local jobs = {}
ui.library.async = { run = function(_, done) jobs[#jobs + 1] = done end }
ui:refresh(true)
eq(ui.library.pending, 1)
local outdated = jobs[1]
second.book = { id = "replacement", title = "替换书架内容" }
second.on_change()
eq(ui.store, nil)
eq(ui.library.by_source.weread[1].uid, "weread:replacement")
outdated(true, { { id = "outdated", title = "过期书架" } })
eq(ui.library.by_source.fanqie[1].uid, "fanqie:b")
jobs[2](true, source.fetched)
eq(ui.library.pending, 0)
second.book = { id = "snapshot", title = "导入图书" }

-- 无西红柿或其异步模块时，已导入的书架、书城和只读目录仍可打开。
source.installed = false
ui.library.async = nil
ui:open()
eq(#ui.view.item_table, 1)
eq(ui.view.item_table[1].uid, "weread:snapshot")
ui:showStore()
eq(ui.store.source, second)
eq(ui.store.view.opts.on_sources, nil)
ui:showChapters(ui.view.item_table[1].book)
eq(ui._chapters.rows[1].label, "导入目录条目")
second.configured = false
second.on_change()
eq(#ui.view.item_table, 0)
eq(ui.store, nil)
eq(ui._chapters, nil)

-- 主模块不直接访问西红柿业务模块。
local main_file = assert(io.open(UNIFIED_ROOT .. "/main.lua", "r"))
local main_source = main_file:read("*a")
main_file:close()
check(not main_source:find('require("fanqie.', 1, true))

-- 第一次引导可以连续配置两个来源。只有明确进入书架后才结束引导。
source.installed, source.configured, second.configured = true, false, false
ui.library.async = async
local welcome = ui:open()
eq(welcome.title, "PotatoReader")
eq(welcome.layout, "welcome")
eq(ui.view, nil)
eq(#welcome.rows, 3)
eq(welcome.rows[1].label, "西红柿小说")
eq(welcome.rows[2].label, "XX 读书")
eq(settings.potatoreader_welcome_active, true)
eq(welcome.rows[3].label, "跳过")

source.installed = false
welcome.rows[1].callback()
eq(ui._welcome, welcome)
eq(last_shown.text, "内容源暂不可用")

source.installed = true
welcome.rows[1].callback()
check(source.on_change)
eq(ui.view, nil)
source.configured = true
source.on_change()
eq(ui._welcome, welcome)
eq(welcome.rows[1].hint, "已登录")
eq(welcome.rows[1].callback, nil)
eq(welcome.rows[3].label, "进入书架")
eq(ui.view, nil)
welcome = ui:open()
eq(ui._welcome, welcome)
eq(welcome.rows[1].hint, "已登录")

local previous_import = second.on_change
welcome.rows[2].callback()
check(second.authorization_opened)
eq(second.on_change, previous_import)
second.authorization_closed()
eq(ui._welcome, welcome)
eq(welcome.rows[2].hint, "导入书架")
welcome.rows[2].callback()
check(second.on_change ~= previous_import)
second.configured = true
second.on_change()
eq(welcome.rows[1].hint, "已登录")
eq(welcome.rows[2].hint, "已导入")
eq(ui.view, nil)
welcome.rows[3].callback()
eq(ui._welcome, nil)
eq(#ui.view.item_table, 3)
eq(settings.potatoreader_welcome_skipped, true)
eq(settings.flushed, true)
check(ui:open().opts)

-- 旧设备已经有凭据，且从未进入引导，继续直接打开书架。
settings = {}
check(ui:open().opts)
eq(settings.potatoreader_welcome_active, nil)
eq(ui._welcome, nil)

source.configured, second.configured = false, false
welcome = ui:open()
welcome.rows[3].callback()
check(ui.view)
eq(settings.potatoreader_welcome_skipped, true)
check(ui:open().opts)

function UIManager:broadcastEvent(event) self.exit_event = event[1] end
local actions = ui:showActions()
eq(actions.rows[#actions.rows].label, "退出到 Kindle 原厂系统")
actions.rows[#actions.rows].callback()
eq(UIManager.exit_event, nil)
last_shown.ok_callback()
eq(ui.view, nil)
eq(UIManager.exit_event, "Exit")
kindle = false
actions = ui:showActions()
check(actions.rows[#actions.rows].label ~= "退出到 Kindle 原厂系统")

-- KOReader books without the Fanqie reader chrome still expose the selection action.
local make_action, selected
ui.ui = { document = {}, highlight = {
    addToHighlightDialog = function(_, _, callback) make_action = callback end,
} }
ui:init()
ui:addToMainMenu(menu_items)
eq(menu_items.potato_plain_tts.text, "纯朗读 · MiMo")
function ui:showPlainTTS(text) selected = text end
local highlight = { selected_text = {text = "只读这一段"}, onClose = function(self) self.selected_text = nil end }
local action = make_action(highlight)
eq(action.text, "纯朗读")
action.callback()
eq(selected, "只读这一段")
eq(highlight.selected_text, nil)
