local Source = require("unified.sources.weread")
local input = TEMP_ROOT .. "/import.json"
local settings = TEMP_ROOT .. "/settings.json"
local source = Source.new(settings)

local function write(payload)
    local file = assert(io.open(input, "wb"))
    assert(file:write(payload))
    assert(file:close())
end

check(not source:isAvailable())
write([[
{
  "version": 1,
  "shelf": {
    "books": [
      {"bookId": "7", "title": "纸上星河", "author": "Lin", "readUpdateTime": 1700000000,
       "finishReading": 1, "readerLink": "https://weread.qq.com/web/reader/example", "secret": 1},
      {"bookId": "7", "title": "重复项"}
    ],
    "albums": [{"name": "有声书"}]
  },
  "recommendations": {
    "books": [{"bookId": "9", "title": "晨雾", "deepLink": "https://weread.qq.com/bookDetail/example"}]
  },
  "catalog": {
    "results": [{"scope": 17, "books": [
      {"bookInfo": {"bookId": "7", "title": "纸上星河", "author": "Lin", "intro": "书城简介"}},
      {"bookInfo": {"bookId": "8", "title": "雾隐山城", "readerLink": "https://weread.qq.com.example.invalid/web/reader/8"}}
    ]}]
  },
  "chapters": [{"bookId": "7", "chapters": [
    {"chapterUid": 1, "title": "起点"}, {"chapterUid": 2, "title": "长夜", "level": 2}
  ]}],
  "unrelated": "do not persist this"
}
]])
check(source:importSnapshot(input))
check(source:accountReady())
eq(#source:fetchShelf(), 1)
local book = source:normalizeBook(source:fetchShelf()[1])
eq(book.uid, "weread:7")
eq(book.last_read_at, 1700000000)
eq(book.progress, 1)
eq(book.raw.secret, nil)
eq(source:readingLink(book), "https://weread.qq.com/web/reader/example")

local featured = source:fetchStore("featured").books
eq(#featured, 1)
eq(featured[1].uid, "weread:9")
eq(source:readingLink(featured[1]), "https://weread.qq.com/bookDetail/example")
local found = source:fetchStore("search", { query = " LIN " })
eq(#found.books, 1)
eq(found.books[1].description, "书城简介")
eq(found.next_offset, nil)
eq(#source:fetchStore("search", { query = "%" }).books, 0)
eq(source:readingLink(source:fetchStore("search", { query = "山城" }).books[1]), nil)

check(source:hasChapters(book))
eq(source:fetchChapters(book).entries[2].title, "　长夜")
check(not source:hasChapters(featured[1]))
eq(#source:fetchChapters(featured[1]).entries, 0)

local from_disk = Source.new(settings)
check(from_disk:isAvailable())
eq(from_disk:fetchShelf()[1].bookId, "7")
local file = assert(io.open(settings, "rb"))
local payload = file:read("*a")
file:close()
check(not payload:find("unrelated", 1, true))
check(not payload:find("secret", 1, true))

write([=[{"version":99,"shelf":{"books":[]}}]=])
check(not source:importSnapshot(input))
write([=[{"errcode": -1, "books": []}]=])
check(not source:importSnapshot(input))
write([=[{"books":{"id":"not an array"}}]=])
check(not source:importSnapshot(input))
write("invalid JSON")
check(not source:importSnapshot(input))
eq(Source.new(settings):fetchShelf()[1].bookId, "7")

write("\239\187\191" .. [[{"books":[],"albums":[{"name":"有声书"}]}]])
check(source:importSnapshot(input))
eq(#source:fetchShelf(), 0)
check(Source.new(settings):isAvailable())
check(source:clearSnapshot())
check(not source:isAvailable())
check(not Source.new(settings):isAvailable())
check(source:clearSnapshot())
os.remove(input)
