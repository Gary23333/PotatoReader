-- 西红柿内容源适配器：只有本文件了解西红柿原始字段和插件方法。
local Models = require("unified.models")

local FanqieSource = {}
FanqieSource.__index = FanqieSource
FanqieSource.welcome_label = "西红柿小说"
FanqieSource.welcome_hint = "扫码登录"
FanqieSource.unavailable_hint = "请先安装并启用西红柿内容插件"

function FanqieSource.new(resolver)
    assert(type(resolver) == "function")
    return setmetatable({
        id = "fanqie",
        name = "西红柿",
        resolver = resolver,
    }, FanqieSource)
end

--- 同 main.lua 的判定：不能只看 name，FileManager 会把插件改名为
--- "filemanagerfanqie"，按能力判断才稳。
function FanqieSource:getPlugin()
    local ok, plugin = pcall(self.resolver)
    if not ok or type(plugin) ~= "table" then return nil end
    if type(plugin.showBookshelf) == "function" or type(plugin.get_shelf) == "function" then
        return plugin
    end
    if plugin.name == "fanqie" or plugin.name == "filemanagerfanqie" then return plugin end
    return nil
end

function FanqieSource:isAvailable()
    return self:getPlugin() ~= nil
end

function FanqieSource:getCachedShelf()
    local plugin = self:getPlugin()
    if not plugin or type(plugin.getCachedShelf) ~= "function" then return nil end
    return plugin:getCachedShelf()
end

-- 在 Async 子进程中调用；不要在此操作 UI。
function FanqieSource:fetchShelf(force_refresh)
    local plugin = self:getPlugin()
    if not plugin or type(plugin.get_shelf) ~= "function" then error("fanqie_unavailable", 0) end
    return plugin:get_shelf(force_refresh == true)
end

function FanqieSource:saveShelfSnapshot(raw_books)
    local plugin = self:getPlugin()
    if plugin and type(plugin.saveShelfSnapshot) == "function" then
        return plugin:saveShelfSnapshot(raw_books)
    end
    return false
end

function FanqieSource:normalizeBook(raw)
    return Models.book(self, raw)
end

function FanqieSource:openBook(book)
    local plugin = self:getPlugin()
    if not plugin or type(plugin.openBook) ~= "function" then return nil, "fanqie_unavailable" end
    local ok, err = pcall(function() plugin:openBook(book.raw) end)
    if not ok then return nil, tostring(err) end
    return true
end

function FanqieSource:showChapters(book)
    local plugin = self:getPlugin()
    if not plugin or type(plugin.showChapterListing) ~= "function" then return nil, "fanqie_unavailable" end
    local ok, err = pcall(function() plugin:showChapterListing(book.raw) end)
    if not ok then return nil, tostring(err) end
    return true
end

function FanqieSource:cacheBook(book, count)
    local plugin = self:getPlugin()
    if not plugin or type(plugin._startBookDownload) ~= "function" then return nil, "fanqie_unavailable" end
    local ok, err = pcall(function()
        plugin:_startBookDownload(book.raw, { shelf_mode = true, cache_count = count })
    end)
    if not ok then return nil, tostring(err) end
    return true
end

function FanqieSource:showStore()
    local plugin = self:getPlugin()
    if not plugin or type(plugin.showStore) ~= "function" then return nil, "fanqie_unavailable" end
    local ok, err = pcall(function() plugin:showStore() end)
    if not ok then return nil, tostring(err) end
    return true
end

function FanqieSource:fetchStore(tab, options)
    local plugin = self:getPlugin()
    if not plugin or not plugin.client then error("内容源暂不可用", 0) end
    local Store = require("fanqie.store")
    options = options or {}
    local client, result, err = plugin.client
    if tab == "search" then
        result, err = Store.search(client, options.query, { offset = options.offset or 0 })
    elseif tab == "rank" then
        result, err = Store.rank_top(client)
    elseif tab == "category" then
        result, err = Store.library(client, {
            category_id = options.category.id, gender = options.category.gender,
            page_index = options.offset or 0, page_count = 18,
        })
    else
        result, err = Store.rank_recommend(client, { offset = options.offset or 0, limit = 18 })
    end
    if not result then error(Store.describe_error(err), 0) end
    local books = {}
    for _, raw in ipairs(result.books or {}) do
        local book = self:normalizeBook(raw)
        if book then
            book.category = type(raw.category) == "string" and raw.category or ""
            book.rank = raw.rank_pos
            books[#books + 1] = book
        end
    end
    local offset = options.offset or 0
    local next_offset
    if tab == "search" and result.has_more then
        next_offset = result.next_offset
    elseif tab == "category" and result.has_more then
        next_offset = offset + 1
    elseif tab == "featured" and #books > 0 and result.total > offset + #books then
        next_offset = offset + #books
    end
    return { books = books, next_offset = next_offset }
end

function FanqieSource:fetchCategories(audience)
    local plugin = self:getPlugin()
    if not plugin or not plugin.client then error("内容源暂不可用", 0) end
    local Store = require("fanqie.store")
    local gender = Store.GENDER[audience] or Store.GENDER.male
    local result, err = Store.categories(plugin.client, gender)
    if not result then error(Store.describe_error(err), 0) end
    local categories = {}
    for _, category in ipairs(result) do
        if category.category_id and category.name ~= "" then
            categories[#categories + 1] = { id = category.category_id, name = category.name, gender = gender }
        end
    end
    return categories
end

function FanqieSource:fetchChapters(book)
    local plugin = self:getPlugin()
    if not plugin or not plugin.get_chapters then error("内容源暂不可用", 0) end
    local chapters, err = plugin:get_chapters(book.book_id)
    if not chapters then error(tostring(err or "无法获取目录"), 0) end
    local Content = require("fanqie.content")
    local cached = Content.load_cache_index(plugin.settings, book.book_id) or {}
    local entries = {}
    for index, raw in ipairs(chapters) do
        local chapter = Models.chapter(book.source, raw, index)
        if chapter then
            chapter.cached = cached[chapter.chapter_id] ~= nil
            entries[#entries + 1] = chapter
        end
    end
    return { entries = entries, chapters = chapters }
end

function FanqieSource:audioCatalog(book)
    local plugin = self:getPlugin()
    if not plugin or not plugin.settings then error("fanqie_unavailable", 0) end
    local content = require("fanqie.content")
    local catalog = content.load_catalog_cache(plugin.settings,book.book_id)
    if not catalog or #catalog==0 then catalog=plugin:get_chapters(book.book_id) end
    local cached = content.load_cache_index(plugin.settings,book.book_id) or {}
    local rows={}
    for i,raw in ipairs(catalog or {}) do
        local chapter=Models.chapter(book.source,raw,i)
        if chapter then
            rows[#rows+1]={id=chapter.chapter_id,title=chapter.title,index=i,cached=cached[chapter.chapter_id]~=nil}
        end
    end
    return rows
end

function FanqieSource:audioText(book, entry)
    local plugin=self:getPlugin()
    if not plugin or not plugin.settings then error("fanqie_unavailable", 0) end
    local content=require("fanqie.content")
    local speech=require("unified.mimo_tts")
    local cached=content.load_cache_index(plugin.settings,book.book_id) or {}
    local path=cached[entry.id]
    local text=type(path)=="string" and speech.chapter(path)
    if not text then
        path=content.find_chapter_file(plugin.settings,book.book_id,entry.id)
        text=path and speech.chapter(path)
    end
    if text then return text end
    local raw=book.raw
    if not (raw.book_id or raw.bookId) then raw={book_id=book.book_id,title=book.title} end
    local html=content.fetch_chapter_content(plugin.client,plugin.settings,raw,{itemId=entry.id,title=entry.title},{})
    return speech.fromHTML(html)
end

function FanqieSource:openChapter(book, chapters, index)
    local plugin = self:getPlugin()
    if not plugin or not plugin.openChapter then return nil, "内容源暂不可用" end
    local ok, err = pcall(plugin.openChapter, plugin, book.raw, chapters, index)
    if not ok then return nil, tostring(err) end
    return true
end

function FanqieSource:addToShelf(book, done)
    local plugin = self:getPlugin()
    if plugin and plugin.toggleStoreShelf then return plugin:toggleStoreShelf(book.raw, true, done) end
end

function FanqieSource:accountReady()
    local plugin = self:getPlugin()
    return plugin and plugin.settings and plugin.settings:is_cookie_configured() or false
end

local function protectQrLogin(login)
    local UIManager = require("ui/uimanager")
    local InfoMessage = require("ui/widget/infomessage")
    local _ = require("gettext")
    local begin = login._begin
    local expired = _("二维码已过期")
    local renewed = false

    function login:toast(text)
        UIManager:show(InfoMessage:new{ text = tostring(text), timeout = 2, toast = true, modal = false })
    end

    function login:show_retry(message)
        if message == expired and not renewed then
            renewed = true
            self:_begin()
            return
        end
        self:cancel()
        local hint = message == expired and _("二维码已过期，请重新扫码") or _("扫码未完成，请重试")
        self:toast(hint)
    end

    function login:_begin()
        begin(self)
        local generation = self.generation
        UIManager:scheduleIn(25, function()
            if self.generation == generation and not self.dialog and not self.login_completed then
                self:show_retry(_("获取二维码超时"))
            end
        end)
        UIManager:scheduleIn(120, function()
            if self.generation == generation and self.dialog and not self.login_completed then
                self:show_retry(expired)
            end
        end)
    end
end

function FanqieSource:login(on_change)
    local plugin = self:getPlugin()
    if not plugin or not plugin.client or not plugin.settings then return false, self.unavailable_hint end
    local QRLogin = require("fanqie.qrlogin")
    local login = QRLogin:new(plugin.client, plugin.settings, plugin)
    local finish = login._finish_login_success
    -- 2.16.36 的扫码组件没有完成事件。在本次会话保存登录态后再通知书架。
    if on_change and finish then
        function login:_finish_login_success(generation)
            if generation ~= self.generation then return end
            if not self.jar or not self.jar.sessionid or self.jar.sessionid == "" then
                self:show_retry("登录尚未完成，请重新扫码")
                return
            end
            finish(self, generation)
            if self.login_completed and self.settings:is_cookie_configured() then on_change() end
        end
    end
    if login.manages_expiry then
        -- 新版扫码模块负责计时与清理，避免再挂一组旧版定时器。
        login.renew_once = true
        login.qr_timeout = 120
    elseif login._begin and login.show_retry then
        protectQrLogin(login)
    end
    login:start()
    return true
end

function FanqieSource:downloadJobs()
    local state = require("fanqie.state")
    return state.getDownloadTask(), state.getDownloadHistory()
end

function FanqieSource:getReadingSession()
    local plugin = self:getPlugin()
    if not plugin or not plugin.isCurrentDocFanqie or not plugin:isCurrentDocFanqie() then return nil end
    local path = plugin.ui.document.file
    local state = require("fanqie.state")
    local book_id = state.book_id_from_path(path)
    local raw = plugin:getCurrentBook()
    if not raw or tostring(raw.book_id) ~= tostring(book_id) then
        raw = book_id and { book_id = book_id } or nil
    end
    local book = raw and self:normalizeBook(raw)
    if not book then return nil end
    if not raw.title and not raw.book_name then
        for _, cached in ipairs(self:getCachedShelf() or {}) do
            if tostring(cached.book_id or cached.id) == book.book_id then book = self:normalizeBook(cached); break end
        end
    end
    local chapter_id = path:match("/chapter_([^/]+)%.html$")
    book.current_chapter_id = chapter_id or book.current_chapter_id
    local current = 0
    if state.current_book and tostring(state.current_book.book_id) == book.book_id then
        local chapters = state.current_chapters or {}
        for index, chapter in ipairs(chapters) do
            if tostring(chapter.itemId) == chapter_id then current = index; break end
        end
        book.total_chapters = math.max(book.total_chapters, #chapters)
    end
    return { book = book, chapter = current }
end

function FanqieSource:cacheInfo(book)
    local plugin = self:getPlugin()
    if not plugin or not plugin.settings then return nil end
    local Content = require("fanqie.content")
    local cached = Content.load_cache_index(plugin.settings, book.raw.book_id) or {}
    local count = 0
    for _ in pairs(cached) do count = count + 1 end
    book.cache_count = count
    return { count = count }
end

function FanqieSource:coverInfo(book)
    local plugin = self:getPlugin()
    if not plugin or not plugin.settings then return nil end
    local CoverCache = require("fanqie.cover_cache")
    local H = require("fanqie.helper")
    local raw = book.raw
    if raw.cover_path and H.file_exists(raw.cover_path) and plugin:_coverCacheUsable(raw.cover_path) then
        return { path = raw.cover_path, cached = true }
    end
    local existing = CoverCache.find(plugin.settings, raw, function(path)
        return plugin:_coverCacheUsable(path)
    end)
    if existing then return { path = existing, cached = true } end
    return {
        path = CoverCache.path(plugin.settings, raw),
        url = raw.cover,
        cached = false,
    }
end

-- 在 Async 子进程中调用。先写临时文件再改名，避免中断留下半张封面。
function FanqieSource:fetchCover(book)
    local info = self:coverInfo(book)
    if not info or not info.path then error("cover_path_unavailable", 0) end
    if info.cached then return info.path end
    if type(info.url) ~= "string" or info.url == "" then error("cover_url_unavailable", 0) end
    local plugin = self:getPlugin()
    local data = plugin.client:get_binary(info.url)
    if type(data) ~= "string" or data == "" then error("cover_download_failed", 0) end
    local partial = info.path .. ".part"
    local file = assert(io.open(partial, "wb"))
    local written = file:write(data)
    local closed = file:close()
    if not written or not closed or not os.rename(partial, info.path) then
        os.remove(partial)
        error("cover_save_failed", 0)
    end
    return info.path
end

return FanqieSource
