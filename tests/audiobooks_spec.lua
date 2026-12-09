local UIManager = install_common_stubs()
local stored = {}
G_reader_settings = {
    readSetting = function(_, key) return stored[key] end,
    saveSetting = function(_, key, value) stored[key] = value end,
    flush = function() stored.flushed = true end,
}

local function write(name, contents)
    local file = assert(io.open(TEMP_ROOT .. "/" .. name, "wb"))
    file:write(contents)
    file:close()
end

local stat_calls = 0
local local_names = { ".", "..", "02.MP3", "01.mp3", "empty.wav", "cover.jpg", ".ignored.mp3" }
package.preload["libs/libkoreader-lfs"] = function()
    return {
        attributes = function(path, name)
            stat_calls = stat_calls + 1
            if path == TEMP_ROOT then return name == "mode" and "directory" or { mode = "directory" } end
            local file = io.open(path, "rb")
            if not file then return end
            local size = file:seek("end")
            file:close()
            return name == "mode" and "file" or { size = size, mode = "file" }
        end,
        dir = function(path)
            assert(path == TEMP_ROOT)
            local i = 0
            return function() i = i + 1; return local_names[i] end
        end,
    }
end

local wifi_on = true
package.preload["ui/network/manager"] = function() return { isWifiOn = function() return wifi_on end } end
local response = { code = 200, body = "sample audio", mime = "audio/mpeg" }
local requests = {}
package.preload["socket.http"] = function()
    return { request = function(opts)
        requests[#requests + 1] = opts.url
        assert(opts.sink(response.body))
        assert(opts.sink(nil))
        return 1, response.code, { ["content-type"] = response.mime, ["content-length"] = response.size }
    end }
end
local now = 0
package.preload["socket"] = function() return { gettime = function() return now end } end
package.preload["socketutil"] = function() return { set_timeout = function() end, reset_timeout = function() end } end
local work
local ffiUtil = require("ffi/util")
ffiUtil.runInSubProcess = function(task) work = task; return 1 end
ffiUtil.isSubProcessDone = function() return work == nil end
ffiUtil.terminateSubProcess = function(pid) eq(pid, 1); work = nil end
local polls = {}
function UIManager:scheduleIn(_, task) polls[#polls + 1] = task end
local function finish()
    local task = assert(work)
    work = nil
    task()
    table.remove(polls, 1)()
end

local Library = require("unified.audiobooks")
eq(Library.preload(), 0)
Library.savePreload(5)
eq(Library.preload(), 0)
eq(Library.lastFolder(), nil)
Library.saveFolder(TEMP_ROOT)
eq(Library.lastFolder(), TEMP_ROOT)
check(stored.flushed)
stored.flushed = false
Library.saveFolder(TEMP_ROOT)
Library.savePreload(0)
check(not stored.flushed)

write("01.mp3", "first")
write("02.MP3", "second")
write("empty.wav", "")
write(".ignored.mp3", "ignored")
local local_book = assert(Library.openFolder(TEMP_ROOT))
eq(#local_book.chapters, 2)
eq(local_book.chapters[1].name, "01.mp3")
eq(local_book.chapters[2].name, "02.MP3")
eq(#Library.playlist(local_book, 2), 2)

write("chapters.json", [[{"title":"听书测试","chapters":[
    {"file":"01.mp3","title":"第一章"},
    {"file":"remote2.mp3","url":"https://example.com/2"},
    {"file":"remote3.mp3","url":"https://example.com/3"},
    {"file":"remote4.mp3","url":"https://example.com/4"},
    {"file":"remote5.mp3","url":"https://example.com/5"}
]}]])
local book = assert(Library.openFolder(TEMP_ROOT))
eq(book.title, "听书测试")
eq(book.chapters[1].name, "第一章")
local played, playlist_len, play_error, ready_count
local function play(chapter, playlist, message)
    played, playlist_len, play_error = chapter and chapter.path, playlist and #playlist, message
end
local function updatePlaylist(playlist, added)
    eq(#added, 1)
    for _, entry in ipairs(added) do playlist[#playlist + 1] = entry end
    ready_count = #playlist
end

Library:prepare(book, 1, play, nil, updatePlaylist)
eq(played, TEMP_ROOT .. "/01.mp3")
eq(playlist_len, 1)
eq(work, nil)

Library.savePreload(1)
eq(Library.downloading.path, TEMP_ROOT .. "/remote2.mp3")
finish()
eq(requests[1], "https://example.com/2")
eq(ready_count, 2)
check(Library.isReady(book.chapters[2]))
eq(work, nil)

Library.savePreload(3)
eq(Library.downloading.path, TEMP_ROOT .. "/remote3.mp3")
finish()
eq(ready_count, 3)
eq(Library.downloading.path, TEMP_ROOT .. "/remote4.mp3")
finish()
eq(ready_count, 4)
eq(work, nil)
check(not Library.isReady(book.chapters[5]))

Library.savePreload(0)
wifi_on = false
Library:prepare(book, 5, play)
eq(play_error, "请先连接 Wi-Fi")
eq(Library.selection, nil)
eq(work, nil)

wifi_on = true
response.code = 404
Library:prepare(book, 5, play)
finish()
eq(play_error, "音频下载失败，请重试")
check(not Library.isReady(book.chapters[5]))
eq(io.open(book.chapters[5].path .. ".potatoreader.part", "rb"), nil)

response.code = 200
response.size = 99
Library:prepare(book, 5, play)
finish()
eq(play_error, "音频下载失败，请重试")
check(not Library.isReady(book.chapters[5]))

response.size = nil
play_error = nil
Library:prepare(book, 5, play)
now = 106
table.remove(polls, 1)()
eq(work, nil)
table.remove(polls, 1)()
eq(play_error, "音频下载失败，请重试")
eq(Library.downloading, nil)
eq(Library.selection, nil)
eq(#polls, 0)
local run = ffiUtil.runInSubProcess
ffiUtil.runInSubProcess = function() error("fork failed") end
Library:prepare(book, 5, play)
eq(play_error, "无法启动音频下载")
eq(Library.downloading, nil)
ffiUtil.runInSubProcess = run
Library:prepare(book, 5, function() error("Stale selection started playback") end)
Library:prepare(book, 2, play)
eq(played, TEMP_ROOT .. "/remote2.mp3")
finish()
eq(played, TEMP_ROOT .. "/remote2.mp3")
eq(#requests, 6)
check(Library.isReady(book.chapters[5]))

write("chapters.json", [[{"chapters":[{"file":"../outside.mp3","url":"https://example.com/audio"}]}]])
local invalid, err = Library.openFolder(TEMP_ROOT)
eq(invalid, nil)
eq(err, "chapters.json 格式有误")

write("chapters.json", [[{"chapters":[{"file":"01.mp3"},{"file":"01.MP3"}]}]])
eq(Library.openFolder(TEMP_ROOT), nil)

write("chapters.json", [[{"title":"有声样书","chapters":[{"file":"01.mp3"},{"file":"02.MP3"}]}]])
local chapter_played
local player = {
    media_sync = {},
    _audioOutputReady = function() return true end,
    _playAudioFile = function(_, path, playlist) chapter_played = { path, playlist } end,
}
local controller = {
    _target = function() return { audiobook = player } end,
    _page = function(self, field, options)
        self[field] = options
        function options:update(rows) self.rows = rows end
        return options
    end,
    _closeDialog = function(self, field)
        if self[field] then self[field].closed = true end
        self[field] = nil
    end,
    _showInfo = function(_, message) error(message) end,
}
local page = require("unified.ui.audiobooks").show(controller)
eq(page.title, "有声书")
eq(page.rows[4].hint, "关闭")
eq(page.rows[5].label, "纯朗读")
function controller:showPlainTTS() self.opened_tts = true end
page.rows[5].callback()
check(controller.opened_tts)
page.rows[4].callback()
eq(controller._audiobook_settings.title, "有声书预加载")
controller._audiobook_settings.rows[2].callback()
eq(page.rows[4].hint, "接下来 1 章")
stat_calls = 0
page.rows[1].callback()
eq(controller._audiobook_chapters.title, "有声样书")
eq(controller._audiobook_chapters.row_count, 2)
eq(stat_calls, 0)
local row = controller._audiobook_chapters.row_at(2)
eq(stat_calls, 1)
row.callback()
eq(chapter_played[1], TEMP_ROOT .. "/02.MP3")
eq(#chapter_played[2], 2)
check(page.closed)
