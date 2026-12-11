-- 聚合各内容源的书架，并提供不修改原始缓存的排序与筛选。
local Models = require("unified.models")

local Library = {}
Library.__index = Library

local function normalize_books(source, raw_books)
    if type(raw_books) ~= "table" then return nil end
    local out = {}
    for _, raw in ipairs(raw_books) do
        local book
        if type(source.normalizeBook) == "function" then
            local ok, normalized = pcall(source.normalizeBook, source, raw)
            if ok then book = normalized end
        else
            book = Models.book(source, raw)
        end
        if book then out[#out + 1] = book end
    end
    return out
end

function Library.new(registry, opts)
    opts = opts or {}
    local async = opts.async
    if not async then
        local ok, module = pcall(require, "fanqie.async")
        if ok then async = module end
    end
    return setmetatable({
        registry = registry,
        async = async,
        by_source = {},
        errors = {},
        generation = 0,
        pending = 0,
    }, Library)
end

function Library:allBooks()
    local out = {}
    for _, source in ipairs(self.registry:list(false)) do
        for _, book in ipairs(self.by_source[source.id] or {}) do
            out[#out + 1] = book
        end
    end
    return out
end

function Library:snapshot()
    local errors = {}
    for source, message in pairs(self.errors) do errors[source] = message end
    return {
        loading = self.pending > 0,
        pending = self.pending,
        errors = errors,
        generation = self.generation,
    }
end

function Library:loadCached()
    self.generation = self.generation + 1
    self.by_source = {}
    self.errors = {}
    self.pending = 0
    for _, source in ipairs(self.registry:list(true)) do
        if type(source.getCachedShelf) == "function" then
            local ok, raw_or_err = pcall(source.getCachedShelf, source)
            if ok and type(raw_or_err) == "table" then
                self.by_source[source.id] = normalize_books(source, raw_or_err) or {}
            elseif not ok then
                self.errors[source.id] = tostring(raw_or_err)
            end
        else
            self.by_source[source.id] = {}
        end
    end
    return self:allBooks(), self:snapshot()
end

function Library:clearSource(source_id)
    self.generation = self.generation + 1
    self.pending = 0
    self.by_source[source_id] = nil
    self.errors[source_id] = nil
end

function Library:refresh(opts, on_update)
    opts = opts or {}
    self.generation = self.generation + 1
    local generation = self.generation
    self.errors = {}
    self.pending = 0
    local sources = self.registry:list(true)
    if #sources == 0 then
        if on_update then on_update(self:allBooks(), self:snapshot()) end
        return false
    end
    local function finish_one(source, ok, raw, err)
        if generation ~= self.generation then return end
        self.pending = math.max(0, self.pending - 1)
        if ok and type(raw) == "table" then
            local books = normalize_books(source, raw)
            if books then
                self.by_source[source.id] = books
                if type(source.saveShelfSnapshot) == "function" then
                    pcall(source.saveShelfSnapshot, source, raw)
                end
            else
                self.errors[source.id] = "invalid_shelf"
            end
        else
            self.errors[source.id] = tostring(err or raw or "fetch_failed")
        end
        if on_update then on_update(self:allBooks(), self:snapshot()) end
    end

    self.pending = #sources
    local started = false
    for _, source in ipairs(sources) do
        local work = function() return source:fetchShelf(opts.force_refresh == true) end
        local finished = false
        local function done(ok, raw, err)
            if finished then return end
            finished = true
            finish_one(source, ok, raw, err)
        end
        if source.local_only then
            started = true
            local ok, raw, err = pcall(work)
            done(ok, ok and raw or nil, not ok and raw or err)
        elseif self.async and type(self.async.run) == "function" then
            started = true
            local ok, err = pcall(self.async.run, work, done, {
                poll_interval = 0.3,
                timeout = 60,
                tag = "unified_ui_shelf",
                on_cancel = function() done(false, nil, "刷新已取消") end,
            })
            if not ok then done(false, nil, err) end
        else
            done(false, nil, "async_unavailable")
        end
    end
    return started
end

local SORT_DEFAULT_ASC = {
    title = true,
    source = true,
    added = true,
    recent = false,
    progress = false,
}

local function sort_value(book, key)
    if key == "recent" then return tonumber(book.last_read_at) or 0 end
    if key == "progress" then return tonumber(book.progress) or 0 end
    if key == "added" then return tonumber(book.added_order) or 0 end
    return 0
end

-- 书架筛选。key 与界面上的「筛选」一一对应；未知的 key 视为不筛选。
Library.FILTERS = {
    { key = "all", label = "全部" },
    { key = "reading", label = "在读" },
    { key = "unread", label = "未读" },
    { key = "finished", label = "已读完" },
    { key = "updated", label = "有更新" },
    { key = "cached", label = "已缓存" },
}

local function is_finished(book)
    local fraction = Models.progressFraction(book)
    return fraction ~= nil and fraction >= 1
end

local FILTER_TEST = {
    reading = function(book) return Models.hasReadingHistory(book) and not is_finished(book) end,
    unread = function(book) return not Models.hasReadingHistory(book) end,
    finished = is_finished,
    updated = function(book) return Models.statusText(book) == "更新" end,
    cached = function(book) return (tonumber(book.cache_count) or 0) > 0 end,
}

function Library.filterLabel(key)
    for _, filter in ipairs(Library.FILTERS) do
        if filter.key == key then return filter.label end
    end
    return "全部"
end

-- Keep only the visible recent books, using the same tie-break as selectBooks.
function Library.recentBooks(books, limit)
    local recent = {}
    for _, book in ipairs(books) do
        if book.last_read_at > 0 or book.read_chapters > 0 or book.progress > 0 then
            local pos = #recent + 1
            while pos > 1 do
                local prev = recent[pos - 1]
                if prev.last_read_at > book.last_read_at
                        or (prev.last_read_at == book.last_read_at and prev.uid <= book.uid) then break end
                pos = pos - 1
            end
            if pos <= limit then
                table.insert(recent, pos, book)
                recent[limit + 1] = nil
            end
        end
    end
    return recent
end

function Library.selectBooks(books, opts)
    opts = opts or {}
    local filter = tostring(opts.filter or "")
    filter = filter:match("^%s*(.-)%s*$") or ""
    local needle = string.lower(filter)
    local out = {}
    for _, book in ipairs(books or {}) do
        local matched = needle == ""
        if not matched then
            for _, field in ipairs({ book.title, book.author, book.source_name }) do
                if field and string.find(string.lower(tostring(field)), needle, 1, true) then
                    matched = true
                    break
                end
            end
        end
        local test = FILTER_TEST[opts.state]
        if matched and test and not test(book) then matched = false end
        if matched then out[#out + 1] = book end
    end
    local pinned = opts.pinned or {}

    local key = opts.sort or "recent"
    if not SORT_DEFAULT_ASC[key] and key ~= "recent" and key ~= "progress" then key = "recent" end
    local asc = opts.asc
    if asc == nil then asc = SORT_DEFAULT_ASC[key] == true end
    table.sort(out, function(a, b)
        -- 置顶的书永远排在最前，各自内部仍按所选方式排序。
        local ap, bp = pinned[a.uid] == true, pinned[b.uid] == true
        if ap ~= bp then return ap end
        if key == "title" or key == "source" then
            local av = tostring(key == "title" and a.title or a.source_name or "")
            local bv = tostring(key == "title" and b.title or b.source_name or "")
            if av ~= bv then
                if asc then return av < bv end
                return av > bv
            end
        else
            local av, bv = sort_value(a, key), sort_value(b, key)
            if av ~= bv then
                if asc then return av < bv end
                return av > bv
            end
        end
        return tostring(a.uid) < tostring(b.uid)
    end)
    return out
end

function Library:select(opts)
    return Library.selectBooks(self:allBooks(), opts)
end

return Library
