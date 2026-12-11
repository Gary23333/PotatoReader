local Models = require("unified.models")
local Registry = require("unified.registry")
local CacheService = require("unified.cache_service")
local Library = require("unified.library")

-- 模型归一化与来源隔离。
local book = Models.book({ id = "fanqie", name = "西红柿" }, {
    book_id = 123, title = "测试书", author_name = "作者", cover = "https://cover",
    progress = 1.8, total_chapters = "100", real_chapter_order = "120",
    item_id = 99, read_timestamp = "200", add_shelf_time = "100",
    shelf_index = "3", last_chapter_update_time = "300", creation_status = 1,
})
eq(book.uid, "fanqie:123")
eq(book.book_id, "123")
eq(book.author, "作者")
eq(book.progress, 1)
eq(book.read_chapters, 100)
eq(book.current_chapter_id, "99")
eq(book.source_name, "西红柿")
eq(Models.statusText(book), "更新")
local invalid = Models.book("fanqie", {})
eq(invalid, nil)
local other = Models.book({ id = "weread", name = "XX 读书" }, { id = 123, title = "测试书" })
check(other.uid ~= book.uid, "same numeric id on different sources must stay separate")
local chapter = Models.chapter("fanqie", { itemId = 456, title = "正文" }, 7)
eq(chapter.uid, "fanqie:456")
eq(chapter.index, 7)
eq(Models.progressText(Models.book("fanqie", { id = 1, total_chapters = 30 })), "未读 30 章")
eq(Models.progressText(book), "100/100 章")
eq(Models.statusText({ is_completed = true, is_stopped = true }), "已完结")
eq(Models.statusText({ is_stopped = true }), "已断更")
for _, count in ipairs({ 10, 20, 30 }) do
    local request = Models.cacheRequest(book, count)
    eq(request.count, count)
    eq(request.start, "current")
end
local bad_request = Models.cacheRequest(book, 50)
eq(bad_request, nil)

-- 注册表：校验、顺序、可用性过滤与注销。
local registry = Registry.new()
local function source(id, name)
    return {
        id = id, name = name, books = {}, fetched = {}, saved = 0,
        fetchShelf = function(self, force) self.fetched[#self.fetched + 1] = force; return self.books end,
        getCachedShelf = function(self) return self.cached end,
        normalizeBook = function(self, raw) return Models.book(self, raw) end,
        saveShelfSnapshot = function(self) self.saved = self.saved + 1 end,
        cacheBook = function(self, value, count)
            self.cache_uid = value.uid
            self.cache_count = count
            return true
        end,
    }
end
local fanqie = source("fanqie", "西红柿")
local weread = source("weread", "XX 读书")
check(registry:register(fanqie))
local duplicate = registry:register(fanqie)
eq(duplicate, nil)
local missing_fetch = registry:register({ id = "bad", name = "坏来源" })
eq(missing_fetch, nil)
check(registry:register(weread))
eq(#registry:list(false), 2)
eq(registry:list(false)[1].id, "fanqie")
weread.isAvailable = function() return false end
eq(#registry:list(true), 1)
check(registry:unregister("weread"))
eq(registry:get("weread"), nil)
check(registry:register(weread))

-- 缓存命令路由与错误边界。
local cache = CacheService.new(registry)
local request = Models.cacheRequest(book, 20)
check(cache:execute(request))
eq(fanqie.cache_uid, book.uid)
eq(fanqie.cache_count, 20)
check(not cache:execute({ book = book, count = 11 }))
check(not cache:execute({ book = { uid = "x:1", source = "x", book_id = "1" }, count = 10 }))
local no_cache = source("nocache", "无缓存")
no_cache.cacheBook = nil
registry:register(no_cache)
local no_cache_book = Models.book(no_cache, { id = 1 })
check(not cache:execute({ book = no_cache_book, count = 10 }))
fanqie.cacheBook = function() error("boom", 0) end
local ok, err = cache:execute(request)
eq(ok, nil)
eq(err, "boom")
fanqie.cacheBook = function(self, value, count) self.cache_count = count; return true end

-- 可控 Async 队列，验证聚合、保存、失败保留旧数据及过期回调隔离。
local jobs = {}
local async = { run = function(work, done, opts)
    jobs[#jobs + 1] = { work = work, done = done, opts = opts }
end }
fanqie.cached = {
    { book_id = "f1", title = "西红柿一", read_timestamp = 10 },
    { book_id = "bad" },
}
weread.cached = { { id = "w1", title = "XX一", read_timestamp = 30 } }
no_cache.cached = {}
weread.isAvailable = function() return true end
local library = Library.new(registry, { async = async })
local cached, cached_status = library:loadCached()
eq(#cached, 3)
eq(cached_status.loading, false)
eq(library.by_source.fanqie[1].uid, "fanqie:f1")
eq(library.by_source.weread[1].uid, "weread:w1")

local updates = 0
fanqie.books = { { id = "f2", title = "西红柿二" } }
weread.books = { { id = "w2", title = "XX二" } }
no_cache.books = {}
check(library:refresh({ force_refresh = true }, function() updates = updates + 1 end))
eq(#jobs, 3)
eq(library.pending, 3)
while #jobs > 0 do
    local job = table.remove(jobs, 1)
    job.done(true, job.work())
end
eq(library.pending, 0)
eq(updates, 3)
eq(fanqie.saved, 1)
eq(weread.saved, 1)
eq(library.by_source.fanqie[1].uid, "fanqie:f2")
eq(library.by_source.weread[1].uid, "weread:w2")

fanqie.fetchShelf = function() error("offline", 0) end
library:refresh({}, function() end)
local failed_job = table.remove(jobs, 1)
local ok, result = pcall(failed_job.work)
failed_job.done(ok, result, ok and nil or result)
eq(library.errors.fanqie, "offline")
eq(library.by_source.fanqie[1].uid, "fanqie:f2", "failed refresh must retain old books")
failed_job.done(true, {})
eq(library.pending, 2)
eq(library.by_source.fanqie[1].uid, "fanqie:f2")
local cancelled_job = table.remove(jobs, 1)
cancelled_job.opts.on_cancel()
eq(library.pending, 1)
eq(library.by_source.weread[1].uid, "weread:w2")
while #jobs > 0 do local job = table.remove(jobs, 1); job.done(true, job.work()) end
eq(library:snapshot().loading, false)

-- 过期刷新回调不得覆盖新一轮数据。
fanqie.fetchShelf = function(self) return self.books end
library:refresh({}, function() end)
local stale = jobs[1]
library:refresh({}, function() end)
stale.done(true, { { id = "stale", title = "过期数据" } })
eq(library.by_source.fanqie[1].uid, "fanqie:f2")
jobs = {}

-- 排序、字面值搜索、原数组不变。
local input = {
    Models.book(fanqie, { id = "a", title = "Z.书名", author = "甲", read_timestamp = 10, progress = 0.2, shelf_index = 2 }),
    Models.book(weread, { id = "b", title = "甲书", author = "乙", read_timestamp = 30, progress = 0.8, shelf_index = 1 }),
    Models.book(fanqie, { id = "c", title = "A书", author = "丙", read_timestamp = 20, progress = 0.5, shelf_index = 3 }),
}
local recent = Library.selectBooks(input, { sort = "recent" })
eq(recent[1].uid, "weread:b")
eq(recent[2].uid, "fanqie:c")
local titles = Library.selectBooks(input, { sort = "title" })
eq(titles[1].title, "A书")
eq(input[1].uid, "fanqie:a")
local literal = Library.selectBooks(input, { filter = "Z." })
eq(#literal, 1)
local by_author = Library.selectBooks(input, { filter = "乙" })
eq(by_author[1].uid, "weread:b")
local by_source = Library.selectBooks(input, { filter = "XX" })
eq(#by_source, 1)
local progress = Library.selectBooks(input, { sort = "progress" })
eq(progress[1].uid, "weread:b")
local descending_titles = Library.selectBooks(input, { sort = "title", asc = false })
eq(descending_titles[1].title, "甲书")
local sample = { Models.book(fanqie, { id = "unread" }), Models.book(fanqie, { id = "read", progress = 0.3 }) }
eq(Library.recentBooks(sample, 6)[1].book_id, "read")
eq(#Library.recentBooks(sample, 6), 1)
for i = 1, 171 do sample[#sample + 1] = Models.book(fanqie, { id = i, read_timestamp = i % 13 }) end
local limited, sorted = Library.recentBooks(sample, 6), Library.selectBooks(sample, { sort = "recent" })
eq(#limited, 6)
for i = 1, 6 do eq(limited[i], sorted[i]) end

-- 书架筛选与置顶。
do
    local Library = require("unified.library")
    local M = require("unified.models")
    local src = { id = "s", name = "源" }
    local function mk(id, fields) fields.id = id; return M.book(src, fields) end
    local books = {
        mk("a", { title = "在读", total_chapters = 10, read_chapters = 4, read_timestamp = 50, last_chapter_update_time = 40 }),
        mk("b", { title = "未读", total_chapters = 10 }),
        mk("c", { title = "读完", total_chapters = 10, read_chapters = 10, read_timestamp = 60, creation_status = 0 }),
        mk("d", { title = "有更新", total_chapters = 10, read_chapters = 2, read_timestamp = 10, last_chapter_update_time = 99 }),
        mk("e", { title = "已缓存", cache_count = 3 }),
    }
    local function titles(opts)
        local out = {}
        for _, book in ipairs(Library.selectBooks(books, opts)) do out[#out + 1] = book.title end
        table.sort(out)
        return table.concat(out, ",")
    end
    eq(titles{ state = "reading" }, "在读,有更新")
    eq(titles{ state = "unread" }, "已缓存,未读")
    eq(titles{ state = "finished" }, "读完")
    eq(titles{ state = "updated" }, "有更新")
    eq(titles{ state = "cached" }, "已缓存")
    eq(titles{ state = "all" }, "在读,已缓存,有更新,未读,读完")
    eq(titles{ state = "bogus" }, "在读,已缓存,有更新,未读,读完")
    eq(titles{ state = "reading", filter = "更新" }, "有更新")
    eq(Library.filterLabel("finished"), "已读完")
    eq(Library.filterLabel("nope"), "全部")
    -- 置顶：不论排序方式都排在最前，置顶之间仍按所选方式。
    local pinned = { [books[3].uid] = true, [books[2].uid] = true }
    local sorted = Library.selectBooks(books, { sort = "title", asc = true, pinned = pinned })
    eq(sorted[1].uid, books[2].uid)
    eq(sorted[2].uid, books[3].uid)
    local by_recent = Library.selectBooks(books, { sort = "recent", pinned = pinned })
    eq(by_recent[1].uid, books[3].uid)
    eq(by_recent[2].uid, books[2].uid)
    eq(by_recent[3].uid, books[1].uid)
end

-- 夜间反色沿用 KOReader 的开关。
do
    local broadcasts = {}
    local screen = { night_mode = false }
    package.loaded["device"] = { screen = screen }
    package.loaded["ui/uimanager"] = { broadcastEvent = function(_, event) broadcasts[#broadcasts + 1] = event end }
    package.loaded["ui/event"] = { new = function(_, name) return name end }
    package.loaded["unified.night_mode"] = nil
    local NightMode = require("unified.night_mode")
    eq(NightMode.isOn(), false)
    eq(NightMode.toggle(), true)
    eq(broadcasts[1], "ToggleNightMode")
    screen.night_mode = true
    eq(NightMode.isOn(), true)
    eq(NightMode.toggle(), false)
    eq(#broadcasts, 2)
    screen.night_mode = nil
    G_reader_settings = { isTrue = function(_, key) return key == "night_mode" end }
    eq(NightMode.isOn(), true)
    package.loaded["device"], package.loaded["ui/uimanager"], package.loaded["ui/event"] = nil, nil, nil
    package.loaded["unified.night_mode"] = nil
end
