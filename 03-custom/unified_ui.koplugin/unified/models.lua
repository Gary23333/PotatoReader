-- 统一领域模型。不得在这里 require 任何内容源模块。
local Models = {}

local CACHE_COUNTS = { [10] = true, [20] = true, [30] = true }

local function nonempty(value)
    if value == nil then return nil end
    local text = tostring(value)
    if text == "" then return nil end
    return text
end

local function number(value, fallback)
    return tonumber(value) or fallback or 0
end

local function integer(value, fallback)
    return math.floor(number(value, fallback))
end

function Models.book(source, raw)
    if type(raw) ~= "table" then return nil, "invalid_book" end
    local source_id = type(source) == "table" and source.id or source
    source_id = nonempty(source_id)
    local book_id = nonempty(raw.book_id or raw.bookId or raw.id)
    if not source_id or not book_id then return nil, "missing_identity" end

    local progress = math.max(0, math.min(1, number(raw.progress, 0)))
    local total = math.max(0, integer(raw.total_chapters or raw.serial_count, 0))
    local read = math.max(0, integer(raw.read_chapters or raw.real_chapter_order, 0))
    if total > 0 then read = math.min(read, total) end

    return {
        uid = source_id .. ":" .. book_id,
        source = source_id,
        source_name = type(source) == "table" and (source.name or source_id) or source_id,
        book_id = book_id,
        title = tostring(raw.title or raw.book_name or raw.name or "未命名"),
        author = tostring(raw.author or raw.author_name or ""),
        description = tostring(raw.description or raw.desc or raw.abstract or ""),
        cover_url = nonempty(raw.cover_url or raw.cover),
        cover_path = nonempty(raw.cover_path),
        progress = progress,
        total_chapters = total,
        read_chapters = read,
        current_chapter_id = nonempty(raw.current_chapter_id or raw.item_id or raw.itemId),
        last_read_at = number(raw.last_read_at or raw.read_timestamp, 0),
        added_at = number(raw.added_at or raw.add_shelf_time, 0),
        added_order = integer(raw.added_order or raw.shelf_index, 0),
        updated_at = number(raw.updated_at or raw.last_chapter_update_time, 0),
        is_completed = tonumber(raw.creation_status) == 0,
        is_stopped = tonumber(raw.update_stop) == 1,
        cache_count = math.max(0, integer(raw.cache_count, 0)),
        raw = raw,
    }
end

function Models.chapter(source, raw, index)
    if type(raw) ~= "table" then return nil, "invalid_chapter" end
    local source_id = type(source) == "table" and source.id or source
    source_id = nonempty(source_id)
    local chapter_id = nonempty(raw.chapter_id or raw.itemId or raw.item_id or raw.id)
    if not source_id or not chapter_id then return nil, "missing_identity" end
    return {
        uid = source_id .. ":" .. chapter_id,
        source = source_id,
        chapter_id = chapter_id,
        title = tostring(raw.title or raw.name or ("第 " .. tostring(index or 0) .. " 章")),
        index = integer(index or raw.index, 0),
        raw = raw,
    }
end

function Models.cacheRequest(book, count)
    count = tonumber(count)
    if type(book) ~= "table" or not book.uid or not book.source or not book.book_id then
        return nil, "invalid_book"
    end
    if not CACHE_COUNTS[count] then return nil, "invalid_cache_count" end
    return {
        uid = book.uid,
        source = book.source,
        book_id = book.book_id,
        count = count,
        start = "current",
        book = book,
    }
end

function Models.progressText(book)
    if type(book) ~= "table" then return "" end
    local total = math.max(0, integer(book.total_chapters, 0))
    local read = math.max(0, integer(book.read_chapters, 0))
    if total > 0 then
        if read <= 0 then return string.format("未读 %d 章", total) end
        return string.format("%d/%d 章", math.min(read, total), total)
    end
    local progress = number(book.progress, 0)
    if progress > 0 then return string.format("已读 %d%%", math.floor(progress * 100 + 0.5)) end
    if number(book.last_read_at, 0) > 0 then return "有阅读记录" end
    return "尚未阅读"
end

--- 0–1 的阅读进度，用于封面下方的进度条；没有进度时返回 nil。
function Models.progressFraction(book)
    if type(book) ~= "table" then return nil end
    local total = math.max(0, integer(book.total_chapters, 0))
    local read = math.max(0, integer(book.read_chapters, 0))
    if total > 0 and read > 0 then return math.min(1, read / total) end
    local progress = number(book.progress, 0)
    if progress > 0 then return math.min(1, progress) end
    return nil
end

--- 这本书是否已有阅读记录。点按封面时据此决定直接续读还是先看详情。
function Models.hasReadingHistory(book)
    if type(book) ~= "table" then return false end
    return number(book.read_chapters, 0) > 0 or number(book.progress, 0) > 0
        or number(book.last_read_at, 0) > 0
end

function Models.statusText(book)
    if type(book) ~= "table" then return "" end
    if book.is_completed then return "已完结" end
    if book.is_stopped then return "已断更" end
    if number(book.updated_at, 0) > 0 and number(book.last_read_at, 0) > 0
            and book.updated_at > book.last_read_at then
        return "更新"
    end
    return "连载中"
end

return Models
