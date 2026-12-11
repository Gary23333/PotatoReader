install_common_stubs()
local Models = require("unified.models")
local FanqieSource = require("unified.sources.fanqie")

local function file_exists(path)
    local file = io.open(path, "rb")
    if file then file:close() return true end
    return false
end

local plugin = {
    name = "fanqie",
    settings = { get_download_dir = function() return TEST_ROOT end },
    cached = { { id = "cached", title = "缓存书" } },
    client = { get_binary = function(self, url) self.last_url = url; return "image-data" end },
    _coverCacheUsable = function() return true end,
}
function plugin:get_shelf(force) self.force = force; return { { id = "fresh", title = "新书架" } } end
function plugin:getCachedShelf() return self.cached end
function plugin:saveShelfSnapshot(raw) self.saved = raw; return true end
function plugin:openBook(raw) self.opened = raw end
function plugin:showChapterListing(raw) self.chapters_for = raw end
function plugin:_startBookDownload(raw, opts) self.cache_raw = raw; self.cache_opts = opts end
function plugin:showStore() self.store_opened = true end

local source = FanqieSource.new(function() return plugin end)
check(source:isAvailable())
eq(source:getCachedShelf()[1].id, "cached")
eq(source:fetchShelf(true)[1].id, "fresh")
eq(plugin.force, true)
check(source:saveShelfSnapshot(plugin.cached))
eq(plugin.saved, plugin.cached)
local book = source:normalizeBook({ id = 7, title = "西红柿书" })
eq(book.uid, "fanqie:7")
check(source:openBook(book))
eq(plugin.opened, book.raw)
check(source:showChapters(book))
eq(plugin.chapters_for, book.raw)
check(source:cacheBook(book, 30))
eq(plugin.cache_opts.shelf_mode, true)
eq(plugin.cache_opts.cache_count, 30)
check(source:showStore())
eq(plugin.store_opened, true)

local unavailable = FanqieSource.new(function() return nil end)
eq(unavailable:isAvailable(), false)
local open_ok, open_err = unavailable:openBook(book)
eq(open_ok, nil)
eq(open_err, "fanqie_unavailable")

-- 缓存统计与封面缓存命中。
package.preload["fanqie.content"] = function() return {
    load_cache_index = function() return { a = "a.html", b = "b.html" } end,
} end
package.loaded["fanqie.content"] = nil
eq(source:cacheInfo(book).count, 2)
eq(book.cache_count, 2)
local content=require("fanqie.content")
local chapter=TEMP_ROOT.."/chapter_a.html"
local part=assert(io.open(chapter,"wb"))
part:write("<body><p>本地内容</p></body>");part:close()
content.load_catalog_cache=function() return {{itemId="a",title="开头"},{itemId="c",title="结尾"}} end
content.find_chapter_file=function(_,_,id) if id=="a" then return chapter end end
content.decode_html_entities=function(s) return s end
content.fetch_chapter_content=function(client,_,raw,item)
    eq(client,plugin.client)
    eq(raw.book_id,"7")
    eq(item.itemId,"c")
    return "<body><p>远程内容</p></body>"
end
local chapters=source:audioCatalog(book)
eq(#chapters,2)
eq(chapters[1].cached,true)
eq(chapters[2].cached,false)
eq(source:audioText(book,chapters[1]),"本地内容\n")
eq(source:audioText(book,chapters[2]),"远程内容\n")
-- 西红柿插件缺失时给出明确错误，而不是对 nil 取字段。
local missing_ok, missing_err = pcall(unavailable.audioCatalog, unavailable, book)
eq(missing_ok, false)
eq(missing_err, "fanqie_unavailable")
missing_ok, missing_err = pcall(unavailable.audioText, unavailable, book, chapters[1])
eq(missing_ok, false)
eq(missing_err, "fanqie_unavailable")

local existing_cover = nil
local cover_target = TEST_ROOT .. "/.cover_test.jpg"
package.preload["fanqie.cover_cache"] = function() return {
    find = function() return existing_cover end,
    path = function() return cover_target end,
} end
package.preload["fanqie.helper"] = function() return { file_exists = file_exists } end
package.loaded["fanqie.cover_cache"] = nil
package.loaded["fanqie.helper"] = nil
book.raw.cover = "https://image"
local info = source:coverInfo(book)
eq(info.cached, false)
eq(info.url, "https://image")
local downloaded = source:fetchCover(book)
eq(downloaded, cover_target)
check(file_exists(cover_target))
check(not file_exists(cover_target .. ".part"))
local file = assert(io.open(cover_target, "rb"))
eq(file:read("*a"), "image-data")
file:close()
eq(plugin.client.last_url, "https://image")
existing_cover = cover_target
eq(source:coverInfo(book).cached, true)
eq(source:fetchCover(book), cover_target)
os.remove(cover_target)

-- 西红柿公开快照接口：真实写盘、读取、转义及状态同步。
local state_snapshot = nil
package.preload["fanqie.helper"] = function() return {
    file_exists = file_exists,
    make_dir = function() end,
    join_path = function(a, b) return a .. "/" .. b end,
} end
package.preload["fanqie.logger"] = function() return {
    info = function() end, warn = function() end, debug = function() end, error = function() end,
} end
package.preload["fanqie.fanqie"] = function() return { mobile_cover = function(value) return value end } end
package.preload["fanqie.state"] = function() return {
    setShelfAll = function(books) state_snapshot = books end,
    clearShelfAll = function() state_snapshot = nil end,
    hasShelfAll = function() return state_snapshot ~= nil end,
} end
package.preload["fanqie.async"] = function() return {} end
for _, name in ipairs({ "fanqie.helper", "fanqie.logger", "fanqie.fanqie", "fanqie.state", "fanqie.async" }) do
    package.loaded[name] = nil
end
package.loaded["fanqie.bookshelf"] = nil
local Bookshelf = require("fanqie.bookshelf")
local settings = { get_download_dir = function() return TEST_ROOT end }
local raw_books = {
    { book_id = "1", title = "带\"引号\"和\\斜线", shelf_index = 1, asterisked = true },
    { book_id = "2", title = "第一行\n第二行", read_timestamp = 20 },
}
check(Bookshelf.saveShelfSnapshot({ settings = settings }, raw_books))
local loaded = Bookshelf.getCachedShelf({ settings = settings })
eq(#loaded, 2)
eq(loaded[1].title, raw_books[1].title)
eq(loaded[2].title, raw_books[2].title)
eq(loaded[1].asterisked, true)
eq(state_snapshot, raw_books)
eq(Bookshelf.saveShelfSnapshot({ settings = settings }, nil), false)
os.remove(TEST_ROOT .. "/shelf_cache.lua")

-- 原西红柿书架三档缓存回归 + 自研 UI 直接执行入口。
local UIManager = require("ui/uimanager")
local ButtonDialog = extend(widget_class())
local InputDialog = extend(widget_class())
function InputDialog:onShowKeyboard() end
local DownloadState = { is_downloading = false }
function DownloadState.localLatestChapterIndex() return _G.current_local_index end
local DownloadContent = { load_cache_index = function() return {} end }
package.preload["ui/widget/buttondialog"] = function() return ButtonDialog end
package.preload["ui/widget/inputdialog"] = function() return InputDialog end
package.preload["fanqie.content"] = function() return DownloadContent end
package.preload["fanqie.state"] = function() return DownloadState end
package.preload["fanqie.download_progress"] = function() return extend(widget_class()) end
package.preload["util"] = function() return {} end
package.loaded["fanqie.content"] = nil
package.loaded["fanqie.state"] = nil
package.loaded["fanqie.download"] = nil
local Download = require("fanqie.download")
Download.execute = function(_, _, _, start_idx, end_idx)
    _G.exec_start, _G.exec_end = start_idx, end_idx
end
local parent = { showInfo = function(_, message) _G.last_info = message end }
local function make_chapters(total)
    local chapters = {}
    for i = 1, total do chapters[i] = { itemId = "item-" .. i, title = "第" .. i .. "章" } end
    return chapters
end
local function reset_download()
    _G.last_shown, _G.last_dialog, _G.last_info, _G.exec_start, _G.exec_end = nil, nil, nil, nil, nil
    _G.current_local_index = nil
    DownloadState.is_downloading = false
end
local function shelf_dialog(raw, total)
    Download.showOptionsDialog(parent, raw, make_chapters(total), { shelf_mode = true })
    return last_shown
end
local function click_range(dialog, column, expected_start, expected_end)
    _G.exec_start, _G.exec_end = nil, nil
    dialog.buttons[1][column].callback()
    eq(exec_start, expected_start)
    eq(exec_end, expected_end)
end

reset_download()
local dialog = shelf_dialog({ book_id = "a" }, 50)
eq(dialog.title, "离线缓存")
click_range(dialog, 1, 1, 10)
click_range(dialog, 2, 1, 20)
click_range(dialog, 3, 1, 30)
reset_download()
current_local_index = 12
dialog = shelf_dialog({ book_id = "b", item_id = "item-3" }, 50)
click_range(dialog, 1, 13, 22)
click_range(dialog, 3, 13, 42)
reset_download()
dialog = shelf_dialog({ book_id = "c", item_id = "item-8" }, 50)
click_range(dialog, 1, 9, 18)
reset_download()
current_local_index = 45
dialog = shelf_dialog({ book_id = "d" }, 50)
click_range(dialog, 3, 46, 50)
reset_download()
current_local_index = 50
eq(shelf_dialog({ book_id = "e" }, 50), nil)
contains(last_info, "已是最后一章")
eq(exec_start, nil)
reset_download()
check(Download.executeNext(parent, { book_id = "f" }, make_chapters(50), 20))
eq(exec_start, 1)
eq(exec_end, 20)
reset_download()
eq(Download.executeNext(parent, { book_id = "g" }, make_chapters(50), 15), false)
eq(exec_start, nil)
reset_download()
DownloadState.is_downloading = true
eq(Download.executeNext(parent, { book_id = "h" }, make_chapters(50), 10), false)
eq(last_info, "正在下载中，请稍候再试")
reset_download()
Download.showOptionsDialog(parent, { book_id = "i" }, make_chapters(50), { current_index = 5 })
eq(last_shown.title, "下载范围")
eq(last_shown.buttons[1][1].text, "全部下载")

local main_file = assert(io.open(FANQIE_ROOT .. "/main.lua", "r"))
local main_source = main_file:read("*a")
main_file:close()
contains(main_source, '"getCachedShelf"')
contains(main_source, '"saveShelfSnapshot"')
contains(main_source, "Download.executeNext(self_ref, book, chapters, opts.cache_count)")

-- 扫码会话只有在真实会话字段保存之后才通知书架。
local qr_login
package.preload["fanqie.qrlogin"] = function() return {
    new = function(_, _, settings)
        qr_login = { generation = 1, jar = {}, settings = settings }
        function qr_login:start() self.started = true end
        function qr_login:show_retry() self.retry = true end
        function qr_login:_finish_login_success()
            self.settings.ready = true
            self.login_completed = true
        end
        return qr_login
    end,
} end
local auth_settings = { is_cookie_configured = function(self) return self.ready end }
local provider = require("unified.sources.fanqie").new(function()
    return { name = "fanqie", client = {}, settings = auth_settings }
end)
local changed = 0
check(provider:login(function() changed = changed + 1 end))
check(qr_login.started)
qr_login:_finish_login_success(0)
eq(changed, 0)
qr_login:_finish_login_success(1)
check(qr_login.retry)
eq(changed, 0)
qr_login.jar.sessionid = "fixture"
qr_login:_finish_login_success(1)
eq(changed, 1)

-- 轮询停止时换码，第二次超时解除模态层并给出短提示。
local timers = {}
package.preload["ui/widget/infomessage"] = function() return widget_class() end
function UIManager:scheduleIn(delay, callback)
    timers[#timers + 1] = { delay = delay, callback = callback }
end
package.loaded["fanqie.qrlogin"] = nil
package.preload["fanqie.qrlogin"] = function() return {
    new = function(_, _, _, plugin)
        qr_login = { generation = 0, plugin = plugin, attempts = 0 }
        function qr_login:cancel()
            self.generation = self.generation + 1
            self.dialog = nil
            self.plugin:closeBusy()
        end
        function qr_login:_begin()
            self:cancel()
            self.attempts = self.attempts + 1
            self.dialog = {}
        end
        function qr_login:start() self:_begin() end
        function qr_login:show_retry() error("native retry dialog should not be shown") end
        return qr_login
    end,
} end
local auth_plugin = { name = "fanqie", client = {}, settings = {} }
function auth_plugin:closeBusy() self.busy_closed = true end
provider = require("unified.sources.fanqie").new(function() return auth_plugin end)
check(provider:login())
eq(timers[1].delay, 25)
eq(timers[2].delay, 120)
timers[2].callback()
eq(qr_login.attempts, 2)
check(auth_plugin.busy_closed)
timers[1].callback()
eq(qr_login.retry, nil)
timers[4].callback()
eq(last_shown.text, "二维码已过期，请重新扫码")
eq(last_shown.timeout, 2)
eq(qr_login.dialog, nil)
check(provider:login())
qr_login.dialog = nil
timers[5].callback()
eq(last_shown.text, "扫码未完成，请重试")
eq(last_shown.timeout, 2)
eq(qr_login.attempts, 1)

qr_login:toast("登录成功")
eq(last_shown.text, "登录成功")
eq(last_shown.timeout, 2)
