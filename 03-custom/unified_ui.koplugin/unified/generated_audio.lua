-- An edition is identified by source, range, voice and the ordered audio hashes.
-- The small book headers are enough to list the shelf without reading transcripts.
local Shelf={}
local function fs() return require("libs/libkoreader-lfs") end
local function dataDir()
    local root=require("datastorage"):getDataDir()
    if root:sub(1,1)~="/" then root=fs().currentdir().."/"..root end
    return root
end
function Shelf.dir() return dataDir().."/potatoreader-audio" end
local function read(path)
    local f=io.open(path,"rb")
    if not f then return end
    local raw=f:read(512*1024+1)
    f:close()
    if not raw or #raw>512*1024 then return end
    local ok,t=pcall(require("json").decode,raw)
    if ok and type(t)=="table" then return t end
end
local function write(path,data)
    local bytes=require("json").encode(data)
    local f=io.open(path..".part","wb")
    if not f then return false end
    local ok=f:write(bytes)
    local closed=f:close()
    if ok and closed and os.rename(path..".part",path) then return true end
    os.remove(path..".part")
    return false
end
local function validFile(file)
    return type(file)=="string" and file:match("^[%w_%-]+%.mp3$")~=nil
end
local function exists(path)
    local f=io.open(path,"rb")
    if not f then return false end
    local size=f:seek("end")
    f:close()
    return size and size>0
end
function Shelf.store(plan,meta)
    local dir=Shelf.dir()
    fs().mkdir(dir)
    local tracks,keys={}, {meta.uid,meta.range,plan.voice}
    local moved={}
    for i,entry in ipairs(plan.playlist) do
        local file=entry.path:match("([^/]+)$")
        if not validFile(file) then return end
        local dest=dir.."/"..file
        if not moved[file] and entry.path~=dest then
            if not os.rename(entry.path,dest) then return end
        end
        moved[file]=true
        entry.path=dest
        entry.text=plan.parts[i]
        tracks[i]={file=file,name=entry.name,text=entry.text}
        keys[#keys+1]=file
    end
    local id=require("ffi/sha2").sha256(table.concat(keys,"\0"))
    local header={uid=meta.uid,title=meta.title,label=meta.label,range=meta.range,order=meta.order,
        voice=plan.voice,model="MiMo",count=#tracks,created=os.time(),id=id}
    if not write(dir.."/"..id..".tracks.json",tracks) or not write(dir.."/"..id..".book.json",header) then return end
    return header
end

local function each(dir,callback)
    local ok,iter,handle=pcall(fs().dir,dir)
    if ok and iter then for name in iter,handle do callback(name) end end
end

function Shelf.list(uid)
    local dir=Shelf.dir()
    local groups,by_uid={},{}
    each(dir,function(name)
        local id=name:match("^([%w_%-]+)%.book%.json$")
        if not id then return end
        local h=read(dir.."/"..name)
        if not h or h.id~=id or type(h.uid)~="string" or type(h.title)~="string"
            or type(h.label)~="string" or (uid and h.uid~=uid)
            or type(h.count)~="number" or h.count<1
            or (h.voice~=nil and type(h.voice)~="string")
            or (h.model~=nil and type(h.model)~="string") then return end
        h.legacy=nil
        local book=by_uid[h.uid]
        if not book then
            book={title=h.title,uid=h.uid,entries={},created=0}
            groups[#groups+1]=book
            by_uid[h.uid]=book
        end
        h.created=tonumber(h.created) or 0
        h.order=tonumber(h.order) or 0
        book.entries[#book.entries+1]=h
        book.created=math.max(book.created,h.created)
    end)
    for _,book in ipairs(groups) do
        table.sort(book.entries,function(a,b)
            if a.order~=b.order then return a.order<b.order end
            if a.created~=b.created then return a.created>b.created end
            return a.id<b.id
        end)
    end
    table.sort(groups,function(a,b)
        if a.created~=b.created then return a.created>b.created end
        return a.uid<b.uid
    end)
    -- Older cache entries have no book identity. Expose them without guessing the title.
    if not uid then
        local legacy={title="未归档的朗读片段",entries={},uid="legacy"}
        each(dataDir().."/cache/potatoreader-tts",function(name)
            if #name==68 and name:match("^%x+%.mp3$") then
                legacy.entries[#legacy.entries+1]={legacy=name,label="片段 "..name:sub(1,10),model="旧缓存"}
            end
        end)
        if #legacy.entries>0 then groups[#groups+1]=legacy end
    end
    return groups
end

function Shelf.load(header)
    if header.legacy and validFile(header.legacy) then
        local path=dataDir().."/cache/potatoreader-tts/"..header.legacy
        if exists(path) then return {{name=header.label,path=path}} end
        return
    end
    if type(header.id)~="string" or not header.id:match("^[%w_%-]+$") then return end
    local dir=Shelf.dir()
    local tracks=read(dir.."/"..header.id..".tracks.json")
    if not tracks or #tracks==0 or #tracks~=header.count then return end
    local files={}
    for i,track in ipairs(tracks) do
        if type(track)~="table" or not validFile(track.file) then return end
        local path=dir.."/"..track.file
        if not exists(path) then return end
        files[i]={path=path,name=type(track.name)=="string" and track.name or header.label,
            text=type(track.text)=="string" and track.text or nil,
            cues=type(track.cues)=="table" and track.cues or nil}
    end
    return files
end
return Shelf
