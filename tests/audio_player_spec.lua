local manager=install_common_stubs()
local queue={}
function manager:scheduleIn(_,fn) queue[#queue+1]=fn end
local function tick() table.remove(queue,1)() end
local stored={}
G_reader_settings={readSetting=function(_,k) return stored[k] end,saveSetting=function(_,k,v) stored[k]=v end,flush=function() end}
local controller={}
function controller:isKindleAudio() return true end
function controller:_page(key,opts)
    self[key]=opts
    function opts:update(rows) self.rows=rows or self.rows end
    test_ui=opts
    return opts
end
function controller:_closeDialog(key)
    if self[key] then self[key].closed=true;self[key]=nil end
end
function controller:showBluetooth(retry) self.bt=true; self.retry=retry end
function controller:_showInfo(msg) self.message=msg end
local media={state="stopped",volume=80,speed=1}
local native=0
function media:showPlaybackBar() native=native+1 end
function media:getSpeed() return self.speed end
function media:getVolume() return self.volume end
function media:setSpeed(v) self.speed=v end
function media:setVolume(v) self.volume=v end
function media:pause() self.state="paused" end
function media:resume() self.state="playing" end
function media:skipBack(t) self.delta=-t end
function media:skipForward(t) self.delta=t end
function media:seekToTime(t) self.seek=t end
function media:switchToPlaylistFile(i)
    local file=self.playlist_files[i]
    for index,item in ipairs(self.playlist_files) do
        if file.path==item.path then self.current_playlist_idx=index;break end
    end
    self:showPlaybackBar()
end
function media:nextChapter() self:switchToPlaylistFile(self.current_playlist_idx+1) end
function media:prevChapter() self:switchToPlaylistFile(self.current_playlist_idx-1) end
media.media_engine={getPosition=function() return 84 end,getDuration=function() return 200 end}
local player={media_sync=media}
function player:stopReadAlong() media.state="stopped" end
function player:_playAudioFile(path,files,pos)
    self.start=pos
    media.playlist_files=files
    media.state="playing"
    media:switchToPlaylistFile(1)
end
function controller:_target() return {{name="readeraudiobook",media_sync=media},audiobook=player} end
local route=false
package.loaded["unified.kindle_bluetooth"]={audioReady=function() return route end}
local P=require("unified.ui.now_playing")
eq(P.backend(controller),player)
check(not P.ready(controller,player,function() route=true end))
check(controller.bt)
controller.retry()
check(P.ready(controller,player))
local files={{name="第一段",path="/1.mp3"},{name="第二段",path="/2.mp3"}}
check(P.start(controller,player,"/1.mp3",files,"测试",32,"/"))
eq(native,0)
eq(stored.potatoreader_audio_last_track,"/1.mp3")
eq(player.start,32)
local p=controller._audio_player
eq(p.rows[2].left,"01:24")
eq(p.rows[2].right,"03:20")
p.rows[2].seek(129)
eq(media.seek,129)
local function tap(r,i) p.rows[r].controls[i].callback() end
eq(p.rows[3].controls[1].callback,nil)
tap(3,2)
eq(p.subtitle,"已暂停")
tap(3,2)
eq(p.subtitle,"正在播放")
tap(3,3)
eq(stored.potatoreader_audio_last_track,"/2.mp3")
eq(p.rows[1].label,"第二段")
eq(p.rows[3].controls[3].callback,nil)
tap(4,1);eq(media.delta,-15)
tap(4,3);eq(media.delta,15)
tap(5,3);eq(media.speed,1.25)
eq(p.rows[5].controls[2].label,"1.25×")
tap(6,1);eq(media.volume,75)
tap(4,2)
eq(controller._audio_queue.row_count,2)
controller._audio_queue.row_at(1).callback()
eq(media.current_playlist_idx,1)
controller:_closeDialog("_audio_player")
tick()
eq(#queue,0)
contains(P.summary(controller),"第一段")
p=P.show(controller)
p.rows[7].callback()
eq(media.state,"stopped")
eq(P.current(controller),nil)
tick()
eq(#queue,0)
media.playlist_files={}
media:showPlaybackBar()
eq(native,1)

local scenes={
    {name="开场",path="/a.mp3",text="开场白",cues={{start=0,text="第一句"},{start=3,text="第二句"}}},
    {name="下一段",path="/b.mp3",text="朗读原文"},
}
local elapsed=0
media.media_engine.getPosition=function() return elapsed end
check(P.start(controller,player,scenes[1].path,scenes,"有声书架",0,nil,true))
p=controller._audio_player
eq(p.title,"边看边听")
eq(p.transcript,"第一句")
elapsed=3
tick()
eq(p.transcript,"第二句")
elapsed=1
tick()
eq(p.transcript,"第一句")
tap(3,2)
eq(p.transcript,nil)
eq(p.rows[2].label,"边看边听")
p.rows[2].callback()
tap(2,3)
eq(p.transcript,"朗读原文")
tap(2,2)
contains(p.subtitle,"已暂停")
tap(3,3)
tick()
eq(#queue,0)
eq(P.current(controller),nil)

-- Local file selection and book-specific folder binding never need a long press.
local folders={["/mnt/us"]={"..",".hidden","课程","notes.txt","test.mp3"},["/mnt/us/课程"]={"01.mp3"}}
package.loaded["libs/libkoreader-lfs"]={
    dir=function(path) local i=0; return function() i=i+1;return folders[path][i] end end,
    attributes=function(path,key)
        local mode=folders[path] and "directory" or "file"
        if key=="mode" then return mode end
        return {mode=mode,size=123}
    end,
}
local home=require("unified.ui.audiobooks").show(controller,{uid="fanqie:1",title="课程"})
home.rows[1].callback()
local browser=controller._audio_browser
eq(browser.row_count,2)
browser.row_at(2).callback()
eq(browser.subtitle,"/mnt/us/课程")
browser.row_at(2).callback()
eq(stored.potatoreader_audio_links["fanqie:1"],"/mnt/us/课程")
eq(stored.potatoreader_audio_links["weread:1"],nil)
eq(controller._audiobook_chapters.row_count,1)
controller:_closeDialog("_audiobook_chapters")
eq(home.rows[1].label,"本书音频目录")
home.rows[#home.rows].callback()
eq(stored.potatoreader_audio_links["fanqie:1"],nil)
home.rows[2].callback()
browser=controller._audio_browser
browser.row_at(1).callback()
eq(browser.row_count,2)
eq(browser.row_at(2).label,"test.mp3")
function player:_getSavedPosition() return 42 end
browser.row_at(2).callback()
eq(controller._audio_resume.title,"继续收听")
controller._audio_resume.rows[1].callback()
eq(player.start,42)
eq(controller._audio_player.rows[1].label,"test.mp3")
local duplicate={{name="第一段",path="/repeat.mp3"},{name="第二段",path="/repeat.mp3"}}
check(P.start(controller,player,duplicate[1].path,duplicate,"纯朗读"))
media:nextChapter()
eq(media.current_playlist_idx,2)
