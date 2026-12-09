local manager = install_common_stubs()
local settings = {}
G_reader_settings = {
    readSetting=function(_,k) return settings[k] end,
    saveSetting=function(_,k,v) settings[k]=v end, flush=function() end,
}
package.loaded.datastorage = {getSettingsDir=function() return TEMP_ROOT end, getDataDir=function() return TEMP_ROOT end}
package.loaded["fanqie.content"] = {decode_html_entities=function(s) return (s:gsub("&amp;", "&")) end}
local root = TEMP_ROOT.."/cache/potatoreader-tts"
local dirs = {}
package.loaded["libs/libkoreader-lfs"] = {
    mkdir=function(path)
        assert(path == root or path == TEMP_ROOT.."/cache" or path==TEMP_ROOT.."/potatoreader-audio")
        assert(not path:find("'",1,true))
        os.execute("mkdir -p '"..path.."'")
        dirs[path] = true
    end,
    attributes=function(path) return dirs[path] and "directory" end,
}
local hashes, n = {}, 0
package.loaded["ffi/sha2"] = {sha256=function(text)
    if not hashes[text] then n=n+1; hashes[text] = "test-"..n end
    return hashes[text]
end}
local online = true
package.loaded["ui/network/manager"] = {isWifiOn=function() return online end}
local now = 0
package.loaded.socket = {gettime=function() return now end}
local bytes = "ID3"..string.rep("a", 180)
package.loaded.mime = {unb64=function(data) return data=="encoded" and bytes or "bad" end}
package.loaded.device = {screen={getWidth=function() return 600 end,getHeight=function() return 800 end}}
local T = require("unified.mimo_tts")
local json=require("json")
local function write(path, contents)
    local f=assert(io.open(path,"wb"))
    assert(f:write(contents))
    assert(f:close())
end
local path=TEMP_ROOT.."/chapter_123.html"
write(path, [[<html><head><style>hidden</style></head><body><h1>第一章</h1><p>太阳&amp;月亮<a class="para-comment" href="x">28</a></p><p><a class="para-hit">第二段</a></p><script>hidden</script></body></html>]])
eq(T.chapter(path),"第一章\n太阳&月亮\n第二段\n")
eq(T.chapter(TEMP_ROOT.."/other.html"),nil)
local doc = {file=path, getTextFromXPointers=function() end, getTextFromPositions=function(_,a,b,no_draw)
    eq(a.x,0); eq(b.y,799); check(no_draw); return {text="当前正文"}
end}
eq(T.page({document=doc}),"当前正文")
eq(T.page({document={}}),nil)
local text="地球的表面。🌍月球与地球。中文，English 3.1415。"..string.rep("行",511)
local chunks,count=T.split(text,14)
eq(table.concat(chunks),text)
check(count>511)
for _,part in ipairs(chunks) do
    local _,len=T.split(part)
    check(len<=14)
end
eq(T.plan("  \n"),nil)
eq(T.voice(),"mimo_default")
T.saveVoice("白桦")
T.saveVoice("unknown")
eq(T.voice(),"白桦")
local payload=T.payload(text,T.voice())
eq(payload.model,"mimo-v2.5-tts")
eq(payload.audio.format,"mp3")
eq(payload.audio.voice,"白桦")
eq(payload.messages[2].role,"assistant")
eq(payload.messages[2].content,text)
eq(#payload.messages,2)
eq(T.hasKey(),false)
check(not T.saveKey("bad\nheader: secret"))
local key="dummy-test-key-123"
check(T.saveKey(key))
check(T.hasKey())
check(not T.saveKey("bad"))
check(T.hasKey())
local good='{"choices":[{"finish_reason":"stop","message":{"audio":{"data":"encoded"}}}]}'
eq(T.decode(200,good),bytes)
eq(T.decode(200,good:gsub("stop","length")),nil)
eq(T.decode(200,good:gsub("encoded","invalid")),nil)
eq(T.decode(200,"not json"),nil)
eq(T.decode(200,'{"choices":[]}'),nil)
local _,err=T.decode(401,good)
contains(err,"密钥")
local work,polls=nil,{}
local ffi=require("ffi/util")
ffi.runInSubProcess=function(fn) assert(not work); work=fn;return 5 end
ffi.isSubProcessDone=function() return work==nil end
ffi.terminateSubProcess=function(pid) eq(pid,5);work=nil end
function manager:scheduleIn(_,cb) polls[#polls+1]=cb end
local function poll() table.remove(polls,1)() end
local function finish()
    local fn=assert(work); work=nil
    fn(); poll()
end
local oldPopen=io.popen
local requests,code=0,200
io.popen=function(cmd,mode)
    eq(mode,"w")
    check(not cmd:find(key,1,true))
    check(not cmd:find("正文",1,true))
    contains(cmd,"https://api.xiaomimimo.com/v1/chat/completions")
    check(not cmd:find("insecure",1,true))
    local tmp=assert(cmd:match("%-o '([^']+)%.json'"))
    local pipe={}
    function pipe:write(...)
        local config=table.concat({...})
        contains(config,"api-key: "..key)
        contains(config,"data-binary")
        contains(config,"mimo-v2.5-tts")
        requests=requests+1
        write(tmp..".json",good)
        write(tmp..".status",tostring(code))
    end
    function pipe:close() return true end
    return pipe
end
local result, failure
local function done(files,msg) result,failure=files,msg end
local function progress(i,total) check(i<=total) end
local original=string.rep("甲",220).."正文"
local plan=assert(T.plan(original))
eq(plan.missing,2)
online=false
check(not T.start(plan,progress,done))
online=true
check(T.start(plan,progress,done))
check(not T.start(plan,progress,done))
finish()
eq(requests,1)
code=429
finish()
contains(failure,"受限")
eq(T.active,nil)
eq(T.plan(original).missing,1)
code=200
check(T.start(T.plan(original),progress,done))
finish()
eq(#result,2)
eq(requests,3)
eq(T.plan(original).missing,0)
online=false
check(T.saveKey(nil))
check(T.start(T.plan(original),progress,done))
eq(#result,2)
eq(requests,3)
T.saveVoice("茉莉")
eq(T.plan(original).missing,2)
check(T.saveKey(key))
online=true
check(T.start(T.plan(original),progress,function() error("cancelled playback") end))
T.cancel();poll();poll()
eq(T.active,nil)
eq(work,nil)
eq(requests,3)
check(T.start(T.plan(original),progress,done))
now=101
poll();poll()
eq(T.active,nil)
contains(failure,"中断")
eq(T.plan(string.rep("甲",440)).missing,1)
local played
local player={media_sync={}, _audioOutputReady=function() return true end,
    _playAudioFile=function(_,file,playlist) played=file;eq(file,playlist[1].path) end}
local controller={ reader={session={}}, _target=function() return {document=doc,audiobook=player} end }
function controller:_page(field,opts)
    self[field]=opts
    function opts:update(rows) self.rows=rows end
    return opts
end
function controller:_closeDialog(field)
    local view=self[field]
    if view then view.closed=true; self[field]=nil; if view.on_close then view.on_close(view) end end
end
function controller:closePlainTTS() self:_closeDialog("_tts_prompt");self:_closeDialog("_tts") end
function controller:_showInfo(msg) error(msg) end
local ui=require("unified.ui.plain_tts")
local v=ui.show(controller)
eq(v.rows[1].label,"朗读当前页")
eq(v.rows[2].label,"从头朗读本章")
v.rows[3].callback()
eq(#controller._tts_voices.rows,5)
controller._tts_voices.rows[1].callback()
eq(T.voice(),"mimo_default")
v.rows[1].callback()
eq(requests,3)
local prompt=controller._tts_prompt
contains(prompt.rows[1].subtitle,"按用量计费")
prompt.rows[1].callback()
eq(played,nil)
finish()
check(played)
eq(requests,4)
eq(controller._tts,nil)
local selected=ui.show(controller,"选中内容")
eq(selected.rows[1].label,"朗读选中文字")
selected.rows[1].callback()
controller._tts_prompt.rows[1].callback()
controller:closePlainTTS()
poll();poll()
eq(T.active,nil)
eq(requests,4)
local Shelf=require("unified.generated_audio")
local LibraryUI=require("unified.ui.generated_shelf")
local legacy=string.rep("a",64)..".mp3"
write(root.."/"..legacy,bytes)
package.loaded["libs/libkoreader-lfs"].dir=function(dir)
    local names,i={},0
    if dir==Shelf.dir() then
        for _,id in pairs(hashes) do names[#names+1]=id..".book.json" end
    elseif dir==root then names={legacy,"secret.key","bad.mp3"} end
    return function() i=i+1;return names[i] end
end
local books=Shelf.list()
eq(#books,2)
eq(books[1].title,"chapter_123.html")
eq(#books[2].entries,1)
eq(Shelf.load(books[2].entries[1])[1].path,root.."/"..legacy)
local saved=Shelf.load(books[1].entries[1])
eq(saved[1].text,"当前正文")
eq(T.plan("当前正文").missing,0)
eq(T.plan("当前正文").playlist[1].path,saved[1].path)
eq(Shelf.load({id="../file"}),nil)
eq(Shelf.load({legacy="../test.mp3"}),nil)
eq(#Shelf.list("fanqie:5"),0)
local book={uid="fanqie:5",title="科学读本",current_chapter_id="x"}
local source={}
function controller:_sourceFor() return source end
function controller:runSource(_,fn,done) done(true,fn()) end
function controller:showGeneratedAudio(b) self.saved=b; LibraryUI.show(self,b) end
function source:audioCatalog() return {{title="水",id="x",index=1,cached=true}} end
function source:audioText(_,entry) eq(entry.id,"x");return "水的性质。" end
local target=controller._target
controller._target=function() return {} end
local function choose()
    local catalog=LibraryUI.generate(controller,book)
    eq(catalog.row_count,1)
    check(catalog.row_at(1).active)
    catalog.row_at(1).callback()
    eq(controller._tts.rows[1].label,"生成本章有声书")
    controller._tts.rows[1].callback()
    return controller._tts_prompt.rows[1]
end
local confirm=choose()
contains(confirm.label,"生成 1 段")
eq(requests,4)
played=nil
confirm.callback()
finish()
eq(requests,5)
eq(controller.saved.uid,book.uid)
eq(played,nil)
eq(controller._generated.row_count,1)
check(T.saveKey(nil))
online=false
local offline=choose()
contains(offline.subtitle,"无需联网")
offline.callback()
eq(#Shelf.list(book.uid)[1].entries,1)
eq(requests,5)
controller._target=target
controller._generated.row_at(1).callback()
local library=controller._generated_chapters
eq(library.row_count,1)
eq(library.row_at(1).label,"水")
library.row_at(1).callback()
eq(controller._edition.rows[1].label,"边看边听")
controller._edition.rows[1].callback()
eq(played,Shelf.load(Shelf.list(book.uid)[1].entries[1])[1].path)
eq(requests,5)
io.popen=oldPopen
eq(T.hasKey(),false)
