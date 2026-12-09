local Audiobooks = {}

local PRELOAD = "potatoreader_audiobook_preload"
local LAST_FOLDER = "potatoreader_audiobook_folder"
local MAX_MANIFEST_BYTES = 1024 * 1024
local MAX_AUDIO_BYTES = 64 * 1024 * 1024
local FORMATS = { mp3 = true, m4a = true, m4b = true, aac = true,
    ogg = true, opus = true, flac = true, wav = true }

local function fs()
    return require("libs/libkoreader-lfs")
end

function Audiobooks.isAudio(name)
    local extension = name:lower():match("%.([a-z0-9]+)$")
    return FORMATS[extension] == true
end

function Audiobooks.isReady(chapter)
    local attr = fs().attributes(chapter.path)
    return attr ~= nil and attr.mode == "file" and attr.size > 0
end

function Audiobooks.preload()
    local count = G_reader_settings:readSetting(PRELOAD)
    return (count == 1 or count == 3) and count or 0
end

function Audiobooks.savePreload(count)
    if count ~= 0 and count ~= 1 and count ~= 3 then return end
    if Audiobooks.preload() == count then return end
    G_reader_settings:saveSetting(PRELOAD, count)
    G_reader_settings:flush()
    if Audiobooks.selection then Audiobooks:pump() end
end

function Audiobooks.lastFolder()
    local folder = G_reader_settings:readSetting(LAST_FOLDER)
    if type(folder) == "string" and fs().attributes(folder, "mode") == "directory" then return folder end
end

function Audiobooks.saveFolder(folder)
    if G_reader_settings:readSetting(LAST_FOLDER) == folder then return end
    G_reader_settings:saveSetting(LAST_FOLDER, folder)
    G_reader_settings:flush()
    return true
end

local function parseManifest(payload, book, folder)
    local ok, data = pcall(require("json").decode, (payload:gsub("^\239\187\191", "")))
    if not ok or type(data) ~= "table" or type(data.chapters) ~= "table" or #data.chapters == 0 then
        return nil
    end
    local seen = {}
    for _, item in ipairs(data.chapters) do
        if type(item) ~= "table" then return nil end
        local file, url = item.file, item.url
        if type(file) ~= "string" or file:find("[/\\:%c]") or file:sub(1, 1) == "."
                or not Audiobooks.isAudio(file) or seen[file:lower()] then
            return nil
        end
        if url ~= nil and (type(url) ~= "string" or not url:match("^https://[^/%?#%s@]+/")
                or url:find("[%s%c]")) then
            return nil
        end
        seen[file:lower()] = true
        book.chapters[#book.chapters + 1] = {
            name = type(item.title) == "string" and item.title ~= "" and item.title or file,
            path = folder .. "/" .. file,
            url = url,
        }
    end
    if type(data.title) == "string" and data.title ~= "" then book.title = data.title end
    return book
end

function Audiobooks.openFolder(folder)
    folder = folder:gsub("/+$", "")
    local book = { title = folder:match("[^/]+$") or "本地有声书", chapters = {}, folder = folder }
    local manifest = io.open(folder .. "/chapters.json", "rb")
    if manifest then
        local payload = manifest:read(MAX_MANIFEST_BYTES + 1)
        manifest:close()
        if payload and #payload <= MAX_MANIFEST_BYTES then
            local parsed = parseManifest(payload, book, folder)
            if parsed then return parsed end
        end
        return nil, "chapters.json 格式有误"
    end
    local ok, entries, directory = pcall(fs().dir, folder == "" and "/" or folder)
    if not ok or not entries then return nil, "无法打开有声书文件夹" end
    for name in entries, directory do
        if name:sub(1, 1) ~= "." and Audiobooks.isAudio(name) then
            local chapter = { name = name, path = folder .. "/" .. name }
            if Audiobooks.isReady(chapter) then book.chapters[#book.chapters + 1] = chapter end
        end
    end
    table.sort(book.chapters, function(a, b) return a.name:lower() < b.name:lower() end)
    return book
end

local function contiguous(chapters, first)
    local playlist = {}
    for i = first, #chapters do
        local chapter = chapters[i]
        if not Audiobooks.isReady(chapter) then break end
        playlist[#playlist + 1] = { name = chapter.name, path = chapter.path }
    end
    return playlist, first + #playlist
end

function Audiobooks.playlist(book, index)
    local chapters = book.chapters
    local first = index
    while first > 1 and Audiobooks.isReady(chapters[first - 1]) do first = first - 1 end
    return contiguous(chapters, first)
end

local function download(chapter, temp)
    local http = require("socket.http")
    local socket = require("socket")
    local socketutil = require("socketutil")
    local file = io.open(temp, "wb")
    if not file then return end
    local bytes = 0
    local deadline = socket.gettime() + 90
    socketutil:set_timeout(12, 90)
    local ok, result, code, headers = pcall(http.request, {
        url = chapter.url,
        headers = { ["accept-encoding"] = "identity" },
        redirect = false,
        sink = function(chunk, err)
            if err then return nil, err end
            if not chunk then return 1 end
            if socket.gettime() > deadline then return nil, "Audio download timed out" end
            bytes = bytes + #chunk
            if bytes > MAX_AUDIO_BYTES then return nil, "Audio file too large" end
            return file:write(chunk) and 1 or nil
        end,
    })
    socketutil:reset_timeout()
    local closed = file:close()
    if type(headers) ~= "table" then headers = {} end
    local content_type = (headers["content-type"] or ""):lower()
    local expected = tonumber(headers["content-length"])
    if ok and result and code == 200 and closed and bytes > 0 and bytes <= MAX_AUDIO_BYTES
            and (not expected or bytes == expected)
            and (content_type:match("^audio/") or content_type:match("^application/octet%-stream")
                or content_type:match("^video/mp4")) then
        if not Audiobooks.isReady(chapter) then os.rename(temp, chapter.path) end
    end
    os.remove(temp)
end

function Audiobooks.startDownload(chapter, done)
    local NetworkMgr = require("ui/network/manager")
    if not NetworkMgr:isWifiOn() then return nil, "请先连接 Wi-Fi" end
    local ffiUtil = require("ffi/util")
    local UIManager = require("ui/uimanager")
    local temp = chapter.path .. ".potatoreader.part"
    local started, pid = pcall(ffiUtil.runInSubProcess, function() download(chapter, temp) end)
    if not started or not pid or pid <= 0 then return nil, "无法启动音频下载" end
    local deadline = require("socket").gettime() + 105
    local function check()
        if ffiUtil.isSubProcessDone(pid) then
            os.remove(temp)
            done(Audiobooks.isReady(chapter))
        else
            -- The request sink cannot enforce a deadline during DNS or a stalled read.
            if deadline and require("socket").gettime() >= deadline then
                ffiUtil.terminateSubProcess(pid)
                deadline = nil
            end
            UIManager:scheduleIn(0.5, check)
        end
    end
    UIManager:scheduleIn(0.5, check)
    return true
end

function Audiobooks:prepare(book, index, on_ready, on_change, on_extend)
    self.selection = { book = book, index = index, next_index = index + 1,
        on_ready = on_ready, on_change = on_change, on_extend = on_extend }
    self:pump()
end

-- Keep one transfer active. A new selection replaces the remaining preloads.
function Audiobooks:pump()
    local state = self.selection
    if not state then return end
    local chapters = state.book.chapters
    local current = chapters[state.index]
    if state.on_ready and self.isReady(current) then
        local ready = state.on_ready
        state.on_ready = nil
        state.playlist, state.after_playlist = self.playlist(state.book, state.index)
        if ready(current, state.playlist) == false then
            if self.selection == state then self.selection = nil end
            if state.on_change then state.on_change() end
            return
        end
        state.on_change = nil
        if self.selection ~= state then return end
    end
    if self.downloading then return end

    local target = state.on_ready and current or nil
    if not target then
        local last = math.min(#chapters, state.index + self.preload())
        while state.next_index <= last do
            local chapter = chapters[state.next_index]
            state.next_index = state.next_index + 1
            if chapter.url and not self.isReady(chapter) then
                target = chapter
                break
            end
        end
    end
    if not target then
        if state.after_playlist and state.after_playlist > #chapters then self.selection = nil end
        return
    end

    local function fail(message)
        if target == current and state.on_ready then
            local ready = state.on_ready
            state.on_ready = nil
            if self.selection == state then self.selection = nil end
            if state.on_change then state.on_change() end
            ready(nil, nil, message)
        elseif self.selection == state then
            state.next_index = state.next_index - 1
        end
    end
    if not target.url then
        fail("未找到该章的音频文件")
        return
    end
    local started, message = self.startDownload(target, function(ok)
        self.downloading = nil
        if self.selection == state then
            if not ok then
                fail("音频下载失败，请重试")
            elseif state.playlist and state.on_extend then
                local added
                added, state.after_playlist = contiguous(chapters, state.after_playlist)
                if #added > 0 then state.on_extend(state.playlist, added) end
            end
        end
        local selected = self.selection
        if selected and selected.on_change and not self.isReady(selected.book.chapters[selected.index]) then
            selected.on_change()
        end
        if ok or self.selection ~= state then self:pump() end
    end)
    if started then
        self.downloading = target
        if state.on_change then state.on_change() end
    else
        fail(message)
    end
end

return Audiobooks
