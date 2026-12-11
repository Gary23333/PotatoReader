-- A single PotatoReader player for chapter audio, individual files and MiMo speech.
local UIManager = require("ui/uimanager")
local Player = {}

function Player.backend(controller)
    local ui = controller:_target()
    if not ui then return end
    if ui.audiobook then return ui.audiobook end
    for _, w in ipairs(ui) do
        if w.name == "audiobook" or w.name == "filemanageraudiobook" or w.name == "readeraudiobook" then return w end
    end
end

function Player.ready(controller, player, again)
    if controller.showBluetooth and controller:isKindleAudio() then
        if require("unified.kindle_bluetooth").audioReady() == false then
            controller:showBluetooth(again)
            return false
        end
    end
    return not player._audioOutputReady or player:_audioOutputReady()
end

function Player.current(controller)
    local s = controller.audio_session
    if not s or s.media.playlist_files ~= s.files or s.media.state == "stopped" then return end
    return s
end

local function clock(t)
    t = math.max(0, math.floor(tonumber(t) or 0))
    if t >= 3600 then return string.format("%d:%02d:%02d", math.floor(t/3600), math.floor(t/60)%60, t%60) end
    return string.format("%02d:%02d", math.floor(t/60), t%60)
end

local function read(media, method, fallback)
    if media and media[method] then
        local ok,value = pcall(media[method],media)
        if ok and tonumber(value) then return tonumber(value) end
    end
    return fallback
end

local function activeTrack(session)
    local i = session.media.current_playlist_idx or 1
    return session.files[i] or session.files[1], i
end

function Player.summary(controller)
    local s = Player.current(controller)
    if not s then return end
    local track = activeTrack(s)
    return (s.media.state=="paused" and "已暂停" or "正在播放").." · "..track.name
end

-- 停止当前播放任务（不关界面）。返回是否真的停止了。
function Player.stopPlayback(controller, session)
    local s = Player.current(controller)
    if not s or (session and s ~= session) then return false end
    local library = require("unified.audiobooks")
    if library.selection and library.selection.playlist == s.files then library.selection = nil end
    if s.player.stopReadAlong then s.player:stopReadAlong() else s.media:stop() end
    Player.cancelSleepTimer(controller)
    return true
end

-- 睡眠定时：到点自动停止播放，睡前听书不会一直放到天亮。
function Player.cancelSleepTimer(controller)
    local timer = controller.sleep_timer
    if timer then UIManager:unschedule(timer.fire) end
    controller.sleep_timer = nil
end

function Player.sleepRemaining(controller)
    local timer = controller.sleep_timer
    if not timer then return nil end
    return math.max(0, timer.deadline - os.time())
end

function Player.setSleepTimer(controller, minutes)
    Player.cancelSleepTimer(controller)
    if not minutes or minutes <= 0 then return false end
    local timer = { deadline = os.time() + minutes * 60 }
    timer.fire = function()
        if controller.sleep_timer ~= timer then return end
        controller.sleep_timer = nil
        if Player.stopPlayback(controller) then
            controller:_showInfo("睡眠定时已到，已停止播放")
        end
        if controller._audio_player then controller:_closeDialog("_audio_player") end
        if controller.refreshMiniPlayer then controller:refreshMiniPlayer() end
    end
    controller.sleep_timer = timer
    UIManager:scheduleIn(minutes * 60, timer.fire)
    return true
end

local function sleepLabel(controller)
    local left = Player.sleepRemaining(controller)
    if not left then return "关" end
    return string.format("剩 %d 分钟", math.max(1, math.ceil(left / 60)))
end

function Player.showSleepMenu(controller, after)
    local function choose(minutes)
        return function()
            controller:_closeDialog("_sleep_timer")
            Player.setSleepTimer(controller, minutes)
            controller:_showInfo(minutes and string.format("将在 %d 分钟后停止播放", minutes) or "已关闭睡眠定时")
            if after then after() end
        end
    end
    local rows = {}
    for _, minutes in ipairs({ 15, 30, 60 }) do
        rows[#rows + 1] = { label = string.format("%d 分钟后停止", minutes), callback = choose(minutes) }
    end
    if controller.sleep_timer then
        rows[#rows + 1] = { label = "关闭睡眠定时", hint = sleepLabel(controller), callback = choose(nil) }
    end
    return controller:_page("_sleep_timer", { title = "睡眠定时", subtitle = "到点自动停止播放", rows = rows })
end

local function playlist(controller, session, refresh)
    local media, files = session.media, session.files
    local function row(index)
        local entry = files[index]
        local selected = index == media.current_playlist_idx
        return { label=entry.name,active=selected,hint=selected and "当前" or tostring(index),callback=function()
            controller:_closeDialog("_audio_queue")
            if Player.current(controller) ~= session then return end
            if not selected then media:switchToPlaylistFile(index) end
            refresh()
        end }
    end
    local page=controller:_page("_audio_queue",{title="播放列表",subtitle=session.title,
        row_count=#files, row_at=row})
    if page.per_page and media.current_playlist_idx then
        page:update(nil,1+math.floor((media.current_playlist_idx-1)/page.per_page))
    end
end

function Player.transcript(track,position)
    local text=track.text
    local cue_index=0
    for i,cue in ipairs(track.cues or {}) do
        if type(cue)=="table" and type(cue.start)=="number" and type(cue.text)=="string" then
            if cue.start>position then break end
            text, cue_index=cue.text,i
        end
    end
    return text,cue_index
end

function Player.show(controller, follow)
    local s=Player.current(controller)
    if not s then return controller:_showInfo("当前没有播放任务") end
    if controller._audio_player then return controller._audio_player end
    local media=s.media
    if follow~=nil then s.follow=follow end
    local view, render, stamp, last_bucket
    local function alive() return view and not view.closed and controller._audio_player == view end
    local function invoke(method, ...)
        if Player.current(controller) ~= s then return render() end
        if not media[method] or not pcall(media[method],media,...) then
            return controller:_showInfo("播放器暂不支持此操作")
        end
        render(true)
    end
    local function toggle()
        if media.state == "paused" then
            if Player.ready(controller,s.player,toggle) then invoke("resume") end
        else invoke("pause") end
    end
    local function stop()
        Player.stopPlayback(controller, s)
        controller:_closeDialog("_audio_player")
        if controller._audiobooks and controller._audiobooks.refreshAudio then controller._audiobooks:refreshAudio() end
    end
    render=function(force)
        if view and not alive() then return end
        if Player.current(controller) ~= s then
            if view then
                view.transcript=nil
                view.subtitle="播放已结束"
                view:update({{label="返回",callback=stop}})
            end
            return
        end
        local track,i=activeTrack(s)
        local paused=media.state=="paused"
        local current=read(media.media_engine,"getPosition",0)
        local duration=read(media.media_engine,"getDuration",0)
        local speed,volume=read(media,"getSpeed",1),read(media,"getVolume",100)
        local text,cue=Player.transcript(track,current)
        local following=s.follow and text and text~=""
        local key=table.concat({i,#s.files,media.state or "",duration,speed,volume,following and cue or -1,sleepLabel(controller)},"/")
        local bucket=math.floor(current/5)
        if stamp==key and not force then
            if view.updateElapsed and last_bucket~=bucket then view:updateElapsed(current,clock(current)) end
            last_bucket=bucket
            return
        end
        stamp,last_bucket=key,bucket
        local rows={
            {label=track.name,icon="headphones",subtitle=s.title,hint=string.format("%d / %d",i,#s.files),primary=true},
            {left=clock(current),right=duration>0 and clock(duration) or "--:--",position=current,duration=duration,
                seek=function(t) invoke("seekToTime",t) end},
            {controls={
                {label="上一段",callback=i>1 and function() invoke("prevChapter") end or nil},
                {label=paused and "继续播放" or "暂停",primary=true,callback=toggle},
                {label="下一段",callback=i<#s.files and function() invoke("nextChapter") end or nil},
            }},
            {controls={
                {label="退 15 秒",callback=function() invoke("skipBack",15) end},
                {label="播放列表",callback=function() playlist(controller,s,render) end},
                {label="进 15 秒",callback=function() invoke("skipForward",15) end},
            }},
            {controls={
                {label="慢一点",callback=speed>0.75 and function() invoke("setSpeed",math.max(0.75,speed-0.25)) end or nil},
                {label=string.format("%.3g×",speed),callback=function() invoke("setSpeed",1) end},
                {label="快一点",callback=speed<2 and function() invoke("setSpeed",math.min(2,speed+0.25)) end or nil},
            }},
            {controls={
                {label="音量 −",callback=volume>0 and function() invoke("setVolume",math.max(0,volume-5)) end or nil},
                {label=string.format("%d%%",volume)},
                {label="音量 ＋",callback=volume<100 and function() invoke("setVolume",math.min(100,volume+5)) end or nil},
            }},
            {label="睡眠定时",hint=sleepLabel(controller),subtitle="15 / 30 / 60 分钟后自动停止",
                callback=function() Player.showSleepMenu(controller,function() render(true) end) end},
            {label="停止播放",subtitle="返回上层页面可保持播放",callback=stop},
        }
        local subtitle=paused and "已暂停" or "正在播放"
        local function toggleFollow()
            s.follow=not s.follow
            view.page=1
            render(true)
        end
        if following then
            subtitle=string.format("%s · 第 %d / %d 段 · %s",s.title,i,#s.files,subtitle)
            rows={rows[2],rows[3],{controls={
                {label="播放列表",callback=function() playlist(controller,s,render) end},
                {label="播放器",callback=toggleFollow},
                {label="停止播放",callback=stop},
            }}}
        elseif text and text~="" then
            table.insert(rows,2,{label="边看边听",hint="跟读",subtitle="随播放进度切换文字",callback=toggleFollow})
        end
        local title=following and "边看边听" or "听书"
        local transcript=following and text or nil
        if view then view.title=title;view.transcript=transcript;view.subtitle=subtitle; view:update(rows)
        else
            view=controller:_page("_audio_player",{title=title,transcript=transcript,subtitle=subtitle,rows=rows,
                action_label=controller:isKindleAudio() and "蓝牙" or nil,
                on_action=controller:isKindleAudio() and function() controller:showBluetooth() end or nil})
        end
    end
    render()
    local function tick()
        if not alive() then return end
        if UIManager:getTopmostVisibleWidget()==view then render() end
        if Player.current(controller)==s or UIManager:getTopmostVisibleWidget()~=view then
            UIManager:scheduleIn(s.follow and 0.5 or 5,tick)
        end
    end
    UIManager:scheduleIn(s.follow and 0.5 or 5,tick)
    return view
end

function Player.start(controller, player, path, files, title, position, folder, follow)
    local media=player.media_sync
    if not media or not files[1] then return false end
    -- Scope the native bar override to our playlist identity. Other KOReader
    -- sessions, including aligned reading, keep their default controls.
    if media.showPlaybackBar and not media._potato_bar then
        local original=media.showPlaybackBar
        media._potato_bar=original
        -- Read-Along normally resolves a track by the first matching path.
        -- Identical speech segments can intentionally share one cached MP3.
        local switch=media.switchToPlaylistFile
        if switch then
            media.switchToPlaylistFile=function(self,index,...)
                if self._potato_files and self.playlist_files==self._potato_files then
                    self._potato_target=index
                end
                return switch(self,index,...)
            end
        end
        media.showPlaybackBar=function(self,...)
            if self._potato_files and self.playlist_files==self._potato_files and not self.overlay_mode then
                local entry=self.playlist_files[self.current_playlist_idx or 1]
                local target=self._potato_target and self.playlist_files[self._potato_target]
                if entry and target and target.path==entry.path then self.current_playlist_idx=self._potato_target end
                self._potato_target=nil
                if self._potato_folder and entry then
                    G_reader_settings:saveSetting("potatoreader_audio_last_track",entry.path)
                end
                return
            end
            self._potato_files,self._potato_folder=nil,nil
            return original(self,...)
        end
    end
    media._potato_files=files
    media._potato_folder=folder
    media._potato_target=nil
    local ok=pcall(player._playAudioFile,player,path,files,position or 0)
    if not ok or media.state=="stopped" then
        media._potato_files=nil
        controller:_showInfo("播放未能启动，请检查音频和蓝牙输出")
        return false
    end
    if media.playlist_files==files and media.state then
        controller.audio_session={media=media,files=files,player=player,title=title or "本地有声书"}
        local home=controller._audiobooks
        if home and home.refreshAudio then home:refreshAudio() end
        controller:_closeDialog("_audio_player")
        Player.show(controller,follow)
        if controller.refreshMiniPlayer then controller:refreshMiniPlayer() end
    end
    return true
end

return Player
