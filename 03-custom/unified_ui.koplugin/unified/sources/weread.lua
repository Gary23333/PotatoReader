local Models = require("unified.models")

local WeRead = {}
WeRead.__index = WeRead
WeRead.id = "weread"
WeRead.name = "XX 读书"
WeRead.local_only = true
WeRead.store_tabs = { "featured", "search" }
WeRead.store_labels = { featured = "为你推荐" }
WeRead.store_title = "XX 读书 · 书城"
WeRead.search_title = "搜索已导入书籍"
WeRead.store_empty_text = "暂无推荐，可搜索已导入书籍"
WeRead.configure_when_unavailable = true
WeRead.welcome_label = "XX 读书"
WeRead.welcome_hint = "官方授权"

local AUTHORIZATION_URL = "https://weread.qq.com/r/weread-skills"
WeRead.login_label = "导入 XX 读书数据"
WeRead.ready_label = "已导入"

local MAX_BYTES = 8 * 1024 * 1024

local function text(value)
    return type(value) == "string" and value or nil
end

local function identifier(value)
    if type(value) == "number" then return tostring(value) end
    if type(value) == "string" and value ~= "" then return value end
end

local function official_link(value)
    if type(value) == "string" and #value <= 1024 and not value:find("[%c%s\\]")
            and value:match("^https://weread%.qq%.com/[^/]") then
        return value
    end
end

local function clean_books(books)
    local clean, seen = {}, {}
    for _, raw in ipairs(books) do
        local id = type(raw) == "table" and identifier(raw.bookId)
        if id and not seen[id] then
            seen[id] = true
            clean[#clean + 1] = {
                bookId = id,
                title = text(raw.title),
                author = text(raw.author),
                intro = text(raw.intro),
                category = text(raw.category),
                readUpdateTime = tonumber(raw.readUpdateTime),
                finishReading = tonumber(raw.finishReading),
                readerLink = official_link(raw.readerLink),
                deepLink = official_link(raw.deepLink),
            }
        end
    end
    return clean
end

local function clean_chapters(raw_groups)
    local groups, known = {}, {}
    for _, raw in ipairs(type(raw_groups) == "table" and raw_groups or {}) do
        local id = type(raw) == "table" and identifier(raw.bookId)
        if id and not known[id] and type(raw.chapters) == "table" then
            known[id] = true
            local chapters, seen = {}, {}
            for _, chapter in ipairs(raw.chapters) do
                local uid = type(chapter) == "table" and identifier(chapter.chapterUid)
                if uid and not seen[uid] then
                    seen[uid] = true
                    chapters[#chapters + 1] = {
                        chapterUid = uid, title = text(chapter.title),
                        level = math.min(3, math.max(1, math.floor(tonumber(chapter.level) or 1))),
                    }
                end
            end
            if #chapters > 0 then groups[#groups + 1] = { bookId = id, chapters = chapters } end
        end
    end
    return groups
end

local function is_array(value)
    if type(value) ~= "table" then return false end
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key > #value or key % 1 ~= 0 then return false end
    end
    return true
end

local function valid_response(raw)
    return type(raw) == "table" and (raw.errcode == nil or tonumber(raw.errcode) == 0)
end

local function catalog_books(catalog)
    if catalog == nil then return {} end
    if not valid_response(catalog) then return nil end
    if is_array(catalog.books) then return catalog.books end
    if not is_array(catalog.results) then return nil end

    local books = {}
    for _, group in ipairs(catalog.results) do
        if type(group) == "table" and is_array(group.books) then
            for _, result in ipairs(group.books) do
                if type(result) == "table" and type(result.bookInfo) == "table" then
                    books[#books + 1] = result.bookInfo
                end
            end
        end
    end
    return books
end

local function clean_snapshot(raw)
    if not valid_response(raw) then return nil end
    if raw.version ~= nil and raw.version ~= 1 then return nil end
    local shelf = raw.shelf or raw
    if not valid_response(shelf) or not is_array(shelf.books) then return nil end
    local recommended = raw.recommendations
    local catalog = catalog_books(raw.catalog)
    if recommended ~= nil and (not valid_response(recommended) or not is_array(recommended.books)) then return nil end
    if not catalog then return nil end
    if raw.chapters ~= nil and not is_array(raw.chapters) then return nil end
    local books = clean_books(shelf.books)
    if #shelf.books > 0 and #books == 0 then return nil end
    return {
        version = 1,
        shelf = { books = books },
        recommendations = { books = clean_books(recommended and recommended.books or {}) },
        catalog = { books = clean_books(catalog) },
        chapters = clean_chapters(raw.chapters),
    }
end

local function read_snapshot(path)
    local file = io.open(path, "rb")
    if not file then return nil, "无法打开导入文件" end
    local payload = file:read(MAX_BYTES + 1)
    file:close()
    if not payload or #payload > MAX_BYTES then return nil, "请选择小于 8 MiB 的 JSON 文件" end
    local json = require("json")
    local ok, raw = pcall(json.decode, (payload:gsub("^\239\187\191", "")))
    local snapshot = ok and clean_snapshot(raw)
    if not snapshot then return nil, "无法识别书架 JSON，请参照 README 中的格式" end
    return snapshot
end

local function remove_snapshot(path)
    local ok, _, code = os.remove(path)
    return ok or code == 2
end

function WeRead.new(path)
    path = path or require("datastorage"):getSettingsDir() .. "/potatoreader-weread.json"
    return setmetatable({ path = path }, WeRead)
end

function WeRead:_replace(snapshot)
    self.snapshot = snapshot
    self.chapters_by_book = {}
    for _, group in ipairs(snapshot and snapshot.chapters or {}) do
        self.chapters_by_book[group.bookId] = group.chapters
    end
    self.loaded = true
end

function WeRead:isAvailable()
    if not self.loaded then self:_replace(read_snapshot(self.path)) end
    return self.snapshot ~= nil
end

WeRead.accountReady = WeRead.isAvailable

function WeRead:importSnapshot(path)
    local snapshot, err = read_snapshot(path)
    if not snapshot then return nil, err end
    local ok, encoded = pcall(require("json").encode, snapshot)
    if not ok or type(encoded) ~= "string" or #encoded > MAX_BYTES then
        return nil, "无法保存这份书架数据"
    end
    local temp = self.path .. ".tmp"
    local file = io.open(temp, "wb")
    if not file then return nil, "无法写入 KOReader 设置目录" end
    local written = file:write(encoded)
    local closed = file:close()
    if not written or not closed or not os.rename(temp, self.path) then
        os.remove(temp)
        return nil, "保存导入数据失败"
    end
    self:_replace(snapshot)
    return true
end

function WeRead:clearSnapshot()
    if not remove_snapshot(self.path .. ".tmp") or not remove_snapshot(self.path) then
        return nil, "清除导入数据失败"
    end
    self:_replace(nil)
    return true
end

function WeRead:fetchShelf()
    if not self:isAvailable() then return {} end
    return self.snapshot.shelf.books
end

WeRead.getCachedShelf = WeRead.fetchShelf

function WeRead:normalizeBook(raw)
    local book = Models.book(self, {
        bookId = raw.bookId,
        title = raw.title,
        author = raw.author,
        description = raw.intro,
        last_read_at = raw.readUpdateTime,
        progress = raw.finishReading == 1 and 1 or 0,
    })
    if book then
        book.category = raw.category
        book.raw = raw
    end
    return book
end

function WeRead:fetchStore(tab, options)
    if not self:isAvailable() then error("请先导入 XX 读书数据", 0) end
    local books, seen = {}, {}
    local snapshot = self.snapshot
    local query = options and options.query or ""
    query = query:match("^%s*(.-)%s*$"):lower()
    local function add(list)
        for _, raw in ipairs(list.books) do
            if not seen[raw.bookId] then
                local search_text = ((raw.title or "") .. "\n" .. (raw.author or "")):lower()
                if tab == "featured" or search_text:find(query, 1, true) then
                    seen[raw.bookId] = true
                    books[#books + 1] = self:normalizeBook(raw)
                end
            end
        end
    end
    if tab == "featured" then
        add(snapshot.recommendations)
    elseif tab == "search" then
        -- 优先展示带书城简介的记录。同一本书在不同内容源之间仍保留独立编号。
        add(snapshot.catalog)
        add(snapshot.recommendations)
        add(snapshot.shelf)
    end
    return { books = books }
end

function WeRead:hasChapters(book)
    return self:isAvailable() and self.chapters_by_book[book.book_id] ~= nil
end

function WeRead:fetchChapters(book)
    local entries = {}
    if self:hasChapters(book) then
        for index, chapter in ipairs(self.chapters_by_book[book.book_id]) do
            local title = chapter.title and (string.rep("　", chapter.level - 1) .. chapter.title)
            entries[#entries + 1] = Models.chapter(self, { id = chapter.chapterUid, title = title }, index)
        end
    end
    return { entries = entries }
end

function WeRead:readingLink(book)
    return official_link(book.raw.readerLink) or official_link(book.raw.deepLink)
end

local function showQr(link, dismiss_callback)
    local Screen = require("device").screen
    local UIManager = require("ui/uimanager")
    local QRMessage = require("ui/widget/qrmessage")
    local size = math.floor(math.min(Screen:getWidth(), Screen:getHeight()) * 0.70)
    UIManager:show(QRMessage:new{
        text = link, width = size, height = size, dismiss_callback = dismiss_callback,
    })
end

function WeRead:showReadingLink(book)
    local link = self:readingLink(book)
    if link then showQr(link) end
end

function WeRead:showAuthorization(on_close)
    showQr(AUTHORIZATION_URL, on_close)
end

function WeRead:login(on_change)
    local UIManager = require("ui/uimanager")
    local Page = require("unified.ui.page")
    local InfoMessage = require("ui/widget/infomessage")
    local function finish(ok, err, message)
        if ok and on_change then on_change() end
        UIManager:show(InfoMessage:new{ text = ok and message or err, timeout = 3 })
    end

    local page
    local rows = {{
        label = "手机扫码打开官方授权页",
        subtitle = "在官方页面登录并获取 API Key",
        callback = function() self:showAuthorization() end,
    }, {
        label = "选取 JSON 文件",
        subtitle = "长按选择从官方 Skill 保存的 JSON",
        callback = function()
            local PathChooser = require("ui/widget/pathchooser")
            page:onClose()
            UIManager:show(PathChooser:new{
                select_file = true,
                select_directory = false,
                file_filter = function(name) return name:lower():match("%.json$") ~= nil end,
                path = "/mnt/us",
                onConfirm = function(path)
                    local ok, err = self:importSnapshot(path)
                    finish(ok, err, "XX 读书数据已导入")
                end,
            })
        end,
    }}
    if self:isAvailable() then
        rows[#rows + 1] = {
            label = "清除已导入数据",
            callback = function()
                local ConfirmBox = require("ui/widget/confirmbox")
                UIManager:show(ConfirmBox:new{
                    text = "从 PotatoReader 清除这份 XX 读书数据？",
                    ok_callback = function()
                        local ok, err = self:clearSnapshot()
                        if ok then page:onClose() end
                        finish(ok, err, "已清除导入数据")
                    end,
                })
            end,
        }
    end
    page = Page.show{
        title = "连接 XX 读书",
        subtitle = "用官方 Skill 取得书架 JSON，再导入 PotatoReader",
        rows = rows,
    }
    return true
end

return WeRead
