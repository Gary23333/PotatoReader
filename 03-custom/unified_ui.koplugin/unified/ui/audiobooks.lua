local Library = require("unified.audiobooks")
local Player = require("unified.ui.now_playing")
local Browser = require("unified.ui.audio_browser")
local Page = {}

local function play(controller, book, index, view, update, position)
    local player = Player.backend(controller)
    if not player or not player.media_sync or type(player._playAudioFile) ~= "function" then
        return controller:_showInfo("请先在 KOReader 启用 Audiobook Read-Along")
    end
    if not view or view.closed then return end
    if position == nil and player._getSavedPosition then
        local saved = player:_getSavedPosition(book.chapters[index].path)
        if saved and saved > 10 then
            local function start(t)
                controller:_closeDialog("_audio_resume")
                play(controller,book,index,view,update,t)
            end
            return controller:_page("_audio_resume",{title="继续收听", subtitle=book.chapters[index].name,rows={
                {label=string.format("从 %d 分 %02d 秒继续",math.floor(saved/60),saved%60),primary=true,
                    callback=function() start(saved) end},
                {label="从头播放",callback=function() start(0) end},
            }})
        end
    end
    local function retry() play(controller,book,index,view,update,position or 0) end
    if not Player.ready(controller,player,retry) then return end
    Library:prepare(book, index, function(chapter, playlist, message)
        if not view or view.closed then return false end
        if not chapter then controller:_showInfo(message); return false end
        if chapter.url and not Player.ready(controller,player,retry) then return false end
        controller:_closeDialog("_audiobook_chapters")
        controller:_closeDialog("_audiobooks")
        return Player.start(controller,player,chapter.path,playlist,book.title,position,book.folder)
    end, update, function(playlist, added)
        -- Audiobook Read-Along follows this table on track advance. Keep its
        -- saved unshuffled order in sync when new chapters finish downloading.
        local media = player.media_sync
        if not media or media.is_shuffled then return end
        for _, entry in ipairs(added) do
            playlist[#playlist + 1] = entry
            if media.playlist_files == playlist and media._original_playlist and media._original_playlist ~= playlist then
                media._original_playlist[#media._original_playlist + 1] = entry
            end
        end
    end)
end

local function openFolder(controller, folder, bind)
    local book, message = Library.openFolder(folder)
    if not book then return controller:_showInfo(message) end
    if bind and bind.uid then
        if #book.chapters==0 then return controller:_showInfo("这个文件夹没有可用章节，未关联") end
        local mapping=G_reader_settings:readSetting("potatoreader_audio_links") or {}
        mapping[bind.uid]=folder
        G_reader_settings:saveSetting("potatoreader_audio_links",mapping)
        G_reader_settings:flush()
    end
    local changed=Library.saveFolder(folder)
    if (changed or bind) and controller._audiobooks then controller._audiobooks:refreshAudio() end
    local view
    local function update()
        if view and not view.closed then view:update() end
    end
    local last=G_reader_settings:readSetting("potatoreader_audio_last_track")
    local current
    if last then
        for i,chapter in ipairs(book.chapters) do if chapter.path==last then current=i; break end end
    end
    local function rowAt(index)
        local chapter = book.chapters[index]
        local ready = Library.isReady(chapter)
        local downloading = Library.downloading and Library.downloading.path == chapter.path
        local status = ready and "本地"
            or (downloading and "下载中" or (chapter.url and "可下载" or "缺少文件"))
        return {
            label = chapter.name, hint = status, disabled = not ready and not chapter.url,
            active = index==current, subtitle=index==current and "上次收听" or nil,
            callback = function() play(controller, book, index, view, update) end,
        }
    end
    view = controller:_page("_audiobook_chapters", {
        title = book.title, subtitle = string.format("%d 章", #book.chapters),
        action_label = "预加载", on_action = function() Page.settings(controller) end,
        row_count = #book.chapters, row_at = rowAt, empty_text = "这个文件夹里没有音频",
    })
    if current and view.per_page and current > view.per_page then
        view:update(nil,1+math.floor((current-1)/view.per_page))
    end
end

local preload_labels = { [0] = "关闭", [1] = "接下来 1 章", [3] = "接下来 3 章" }

local function homeRows(controller, book)
    local links=G_reader_settings:readSetting("potatoreader_audio_links") or {}
    local linked=book and links[book.uid]
    local folder=linked or (not book and Library.lastFolder())
    local rows = {
        { label = book and (linked and "更换关联文件夹" or "关联本书的音频文件夹") or "选择有声书文件夹",
            subtitle = book and book.title or "按文件名或章节清单播放", callback = function()
                Browser.show(controller,true,function(path) openFolder(controller,path,book) end)
            end },
        { label = "播放音频文件", subtitle="点按文件即可播放",callback = function()
            local view = controller._audiobooks
            Browser.show(controller,false,function(path)
                local name=path:match("[^/]+$")
                play(controller,{title="本地音频",chapters={{path=path,name=name}}},1,view)
            end)
        end },
        { label = "有声书预加载", hint = preload_labels[Library.preload()],
            callback = function() Page.settings(controller) end },
        { label = "纯朗读", hint = "MiMo TTS", subtitle = "原文直读 · 音色与密钥",
            callback = function() controller:showPlainTTS() end },
    }
    if folder then
        table.insert(rows, 1, {
            label = linked and "本书音频目录" or "上次打开的有声书", subtitle = folder:match("[^/]+$") or folder,
            callback = function() openFolder(controller, folder) end,
        })
    end
    if controller.showBluetooth and controller:isKindleAudio() then
        local ready=require("unified.kindle_bluetooth").audioReady()
        rows[#rows+1]={label="蓝牙连接",icon="bluetooth",subtitle="耳机、音箱与音频输出",
            hint=ready==nil and "管理" or ready and "已就绪" or "未就绪",callback=function() controller:showBluetooth() end}
    end
    if linked then
        rows[#rows+1]={label="解除本书关联",subtitle="保留音频文件",callback=function()
            links[book.uid]=nil
            G_reader_settings:saveSetting("potatoreader_audio_links",links)
            G_reader_settings:flush()
            controller._audiobooks:refreshAudio()
        end}
    end
    local playing=Player.summary(controller)
    if controller.showGeneratedAudio then
        table.insert(rows,1,{label="有声书架",icon="library",subtitle=book and "查看本书已生成的内容" or "已生成的章节与朗读片段",
            hint="打开",callback=function() controller:showGeneratedAudio(book) end})
    end
    if playing then
        table.insert(rows,1,{label=playing,icon="headphones",subtitle="点按打开播放器",primary=true,active=true,
            callback=function() Player.show(controller) end})
    end
    return rows
end

function Page.show(controller,book)
    local home=controller:_page("_audiobooks", {title="有声书",subtitle=book and book.title or "本地播放与原文朗读",
        rows=homeRows(controller,book),action_label="刷新",
        on_action=function() controller._audiobooks:refreshAudio() end})
    function home:refreshAudio()
        if not self.closed then self:update(homeRows(controller,book)) end
    end
    return home
end

function Page.settings(controller)
    local options = {}
    for _, count in ipairs({ 0, 1, 3 }) do
        options[#options + 1] = {
            label = preload_labels[count], active = Library.preload() == count,
            hint = Library.preload() == count and "已选" or nil,
            callback = function()
                Library.savePreload(count)
                controller:_closeDialog("_audiobook_settings")
                local home = controller._audiobooks
                if home and not home.closed then home:refreshAudio() end
            end,
        }
    end
    return controller:_page("_audiobook_settings", {
        title = "有声书预加载", subtitle = "点播时后台下载已有音频的后续章节", rows = options,
    })
end

return Page
