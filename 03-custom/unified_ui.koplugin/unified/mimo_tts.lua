-- Plain speech only. The director, book metadata and other providers never enter this request.
local TTS = {
    voices = { "mimo_default", "白桦", "茉莉", "苏打", "冰糖" },
    model = "mimo-v2.5-tts",
    endpoint = "https://api.xiaomimimo.com/v1/chat/completions",
}
local STYLE = "请以平和、清晰、自然的普通话逐字朗读原文。语速适中，按标点停顿，保持同一音色。不增加解说、角色表演、音乐或音效。"
local VOICE = "potatoreader_mimo_tts_voice"
local MAX_RESPONSE = 6 * 1024 * 1024
local function fs() return require("libs/libkoreader-lfs") end
local function keyPath() return require("datastorage"):getSettingsDir() .. "/potatoreader-mimo.key" end
local function read(path, limit)
    local f = io.open(path, "rb")
    if not f then return end
    local data = f:read(limit + 1)
    f:close()
    if data and #data <= limit then return data end
end

local function write(path, data)
    local f = io.open(path .. ".part", "wb")
    if not f then return false end
    local ok = f:write(data)
    local closed = f:close()
    if ok and closed and os.rename(path .. ".part", path) then return true end
    os.remove(path .. ".part")
    return false
end

local function validKey(s)
    return s and #s >= 12 and #s <= 512 and s:match("^[%w_.%-]+$") ~= nil
end

local function getKey()
    local s = read(keyPath(), 514)
    if s then s = s:match("^%s*(.-)%s*$") end
    if validKey(s) then return s end
end

function TTS.hasKey() return getKey() ~= nil end

function TTS.saveKey(key)
    if key == nil then return os.remove(keyPath()) end
    key = key:match("^%s*(.-)%s*$")
    if not validKey(key) then return nil, "请检查 MiMo API Key 格式" end
    if not write(keyPath(), key) then return nil, "无法保存密钥，请检查存储空间" end
    return true
end

function TTS.voice()
    local current = G_reader_settings:readSetting(VOICE)
    for _, voice in ipairs(TTS.voices) do if voice == current then return voice end end
    return TTS.voices[1]
end

function TTS.saveVoice(value)
    for _, voice in ipairs(TTS.voices) do
        if value == voice and value ~= TTS.voice() then
            G_reader_settings:saveSetting(VOICE, voice)
            G_reader_settings:flush()
        end
    end
end

function TTS.fromHTML(html)
    local body = html and html:match("<body[^>]*>(.-)</body>")
    if not body then return end
    body = body:gsub('<a[^>]-class="para%-comment"[^>]*>.-</a>', "")
        :gsub("<script[^>]*>.-</script>", ""):gsub("<style[^>]*>.-</style>", "")
        :gsub("<!%-%-.-%-%->", ""):gsub("<br%s*/?>", "\n")
        :gsub("</[ph]%d?%s*>", "\n"):gsub("</div>", "\n"):gsub("<[^>]+>", "")
    return require("fanqie.content").decode_html_entities(body)
end

function TTS.chapter(path)
    if not path or not path:match("/chapter_[^/]+%.html$") then return end
    return TTS.fromHTML(read(path, 2 * 1024 * 1024))
end

function TTS.page(ui)
    local doc = ui.document
    if not doc or not doc.getTextFromPositions or not doc.getTextFromXPointers then return end
    local screen = require("device").screen
    local range = doc:getTextFromPositions({x=0, y=0},
        {x=screen:getWidth()-1, y=screen:getHeight()-1}, true)
    return range and range.text
end

-- Bound each request by Unicode characters. Prefer sentence ends, then clauses.
local ends = { ["。"]=true, ["！"]=true, ["？"]=true, ["!"]=true, ["?"]=true, ["\n"]=true }
local pauses = { ["，"]=true, ["；"]=true, [","]=true, [" "]=true, ["："]=true }
function TTS.split(text, limit)
    limit = limit or 220
    local parts, chars, count, last, pause = {}, {}, 0
    local function emit(n)
        local s = table.concat(chars, "", 1, n)
        if s:find("%S") then parts[#parts+1] = s end
        local tail = {}
        for i=n+1,#chars do tail[#tail+1] = chars[i] end
        chars, last, pause = tail, nil, nil
    end
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        count = count+1
        chars[#chars+1] = ch
        if ends[ch] then last = #chars elseif pauses[ch] then pause = #chars end
        if #chars == limit then
            emit(last and last >= limit/2 and last or pause and pause >= limit/2 and pause or limit)
        end
    end
    if #chars > 0 then emit(#chars) end
    return parts, count
end

function TTS.payload(text, voice)
    return { model = TTS.model, messages = {
        {role = "user", content = STYLE}, {role = "assistant", content = text},
    }, audio = {format = "mp3", voice = voice} }
end

local function isMP3(bytes)
    if not bytes or #bytes < 128 then return false end
    return bytes:sub(1,3) == "ID3" or (bytes:byte(1) == 255 and bytes:byte(2) >= 224)
end

local function cached(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local head = f:read(128)
    f:close()
    return isMP3(head)
end

function TTS.plan(text)
    if type(text) ~= "string" or not text:find("%S") then return nil, "没有可读正文，请长按选择文字" end
    if #text > 128*1024 then return nil, "正文过长，请分段选择" end
    text = text:gsub("\r\n?", "\n"):gsub("[ \t]+", " "):gsub("\n+", "\n"):match("^%s*(.-)%s*$")
    local parts, count = TTS.split(text)
    if #parts == 0 or #parts > 80 then return nil, "请缩短朗读范围后重试" end
    local root = require("datastorage"):getDataDir()
    if root:sub(1,1) ~= "/" then root = fs().currentdir() .. "/" .. root end
    local dir = root .. "/cache/potatoreader-tts"
    local hash = require("ffi/sha2").sha256
    local voice = TTS.voice()
    local plan = {items={}, playlist={}, count=count, missing=0, voice=voice, dir=dir, parts=parts}
    local seen = {}
    for i, part in ipairs(parts) do
        local name = hash(table.concat({TTS.model, STYLE, voice, part}, "\0")) .. ".mp3"
        local saved = root .. "/potatoreader-audio/" .. name
        local path = cached(saved) and saved or dir .. "/" .. name
        plan.playlist[i] = {name=string.format("纯朗读 · %d / %d", i, #parts), path=path}
        if not seen[path] then
            seen[path] = true
            if not cached(path) then
                plan.missing = plan.missing + 1
                plan.items[plan.missing] = {path=path, text=part}
            end
        end
    end
    return plan
end

local errors = {
    [401]="MiMo 密钥无效，请重新配置", [403]="MiMo 未授权，请检查模型权限",
    [402]="MiMo 余额不足", [429]="MiMo 请求受限，请稍后再试",
}
function TTS.decode(status, raw)
    if status ~= 200 then return nil, errors[status] or "MiMo 请求失败，请检查网络、证书和额度" end
    if not raw then return nil, "语音响应为空或过大" end
    local ok, data = pcall(require("json").decode, raw)
    local choice = ok and type(data)=="table" and type(data.choices)=="table" and data.choices[1]
    if type(choice) ~= "table" or choice.finish_reason ~= "stop" then return nil, "朗读生成不完整，请重试" end
    local audio = type(choice.message)=="table" and choice.message.audio
    if type(audio)~="table" or type(audio.data)~="string" then return nil, "未收到语音数据" end
    local decoded, bytes = pcall(require("mime").unb64, audio.data)
    if not decoded or not isMP3(bytes) then return nil, "语音文件格式错误" end
    return bytes
end

-- curl reads the key and JSON on stdin. Neither appears in argv, logs or a request file.
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function config(s) return '"' .. s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r") .. '"' end
function TTS.request(item, voice, tmp)
    local key = getKey()
    if not key then return nil, "请先配置小米 MiMo API Key" end
    local body = require("json").encode(TTS.payload(item.text, voice))
    local cmd = "umask 077; ulimit -f 12288; curl -q -s --connect-timeout 12 --max-time 90"
        .. " --max-filesize " .. MAX_RESPONSE .. " --config - -o " .. quote(tmp .. ".json")
        .. " -w '%{http_code}' " .. TTS.endpoint .. " > " .. quote(tmp .. ".status") .. " 2>/dev/null"
    local pipe = io.popen(cmd, "w")
    if not pipe then return nil, "无法启动 HTTPS 请求" end
    pipe:write("header = ", config("api-key: " .. key), "\nheader = \"Content-Type: application/json\"\ndata-binary = ", config(body), "\n")
    pipe:close()
    local status = tonumber(read(tmp .. ".status", 8) or "")
    local bytes, err = TTS.decode(status, read(tmp .. ".json", MAX_RESPONSE))
    if not bytes then return nil, err end
    if not write(item.path, bytes) then return nil, "音频保存失败，请检查空间" end
    return true
end

local function cleanup(tmp)
    for _, suffix in ipairs({".json", ".status", ".error", ".error.part"}) do os.remove(tmp .. suffix) end
end

-- One bounded worker per uncached segment. Only the parent updates the UI.
function TTS.start(plan, progress, done)
    if TTS.active then return nil, "已有朗读任务，请先停止" end
    if plan.missing == 0 then done(plan.playlist); return true end
    if not TTS.hasKey() then return nil, "请先配置小米 MiMo API Key" end
    if not require("ui/network/manager"):isWifiOn() then return nil, "请先连接 Wi-Fi" end
    local lfs = fs()
    lfs.mkdir(plan.dir:match("^(.+)/[^/]+$"))
    lfs.mkdir(plan.dir)
    if lfs.attributes(plan.dir, "mode") ~= "directory" then return nil, "无法创建朗读缓存" end
    local ffiUtil, manager, clock = require("ffi/util"), require("ui/uimanager"), require("socket").gettime
    local job = {index = 0}
    TTS.active = job
    local function finish(err)
        TTS.active = nil
        if not job.cancelled then
            if err then done(nil, err) else done(plan.playlist) end
        end
    end
    local function advance()
        job.index = job.index + 1
        local item = plan.items[job.index]
        if not item then return finish() end
        local tmp = item.path .. ".request"
        cleanup(tmp)
        progress(job.index, plan.missing)
        local ok, pid = pcall(ffiUtil.runInSubProcess, function()
            local valid, saved, err = pcall(TTS.request, item, plan.voice, tmp)
            if not valid or not saved then write(tmp .. ".error", valid and err or "语音请求异常") end
        end)
        if not ok or not pid or pid <= 0 then return finish("无法启动朗读进程") end
        job.pid = pid
        local deadline = clock() + 100
        local function poll()
            if not ffiUtil.isSubProcessDone(pid) then
                if deadline and (job.cancelled or clock() >= deadline) then
                    ffiUtil.terminateSubProcess(pid)
                    deadline = nil
                end
                return manager:scheduleIn(0.4, poll)
            end
            local err = read(tmp .. ".error", 512)
            cleanup(tmp)
            os.remove(item.path .. ".part")
            if job.cancelled then return finish() end
            if err or not cached(item.path) then return finish(err or "朗读中断，请重试") end
            advance()
        end
        manager:scheduleIn(0.4, poll)
    end
    advance()
    return true
end

function TTS.cancel()
    if TTS.active then TTS.active.cancelled = true end
end
return TTS
