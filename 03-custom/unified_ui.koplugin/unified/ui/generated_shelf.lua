local Shelf=require("unified.generated_audio")
local Player=require("unified.ui.now_playing")
local UI={}
local function edition(controller,book,header)
    local files=Shelf.load(header)
    if not files then return controller:_showInfo("音频或目录文件缺失，请重新生成或恢复备份") end
    local function play(follow)
        local player=Player.backend(controller)
        if not player or not player.media_sync or not player._playAudioFile then
            return controller:_showInfo("请先启用 Audiobook Read-Along")
        end
        local view=controller._edition
        if not Player.ready(controller,player,function()
            if view and view==controller._edition then play(follow) end
        end) then return end
        controller:_closeDialog("_edition")
        Player.start(controller,player,files[1].path,files,book.title.." · "..header.label,0,nil,follow)
    end
    local rows={{label="播放有声书",subtitle="直接播放本机音频，不调用云端",callback=function() play(false) end}}
    if files[1].text then
        table.insert(rows,1,{label="边看边听",primary=true,subtitle=files[1].cues and "按字幕时间切换文字" or "每段播放时显示对应原文",
            callback=function() play(true) end})
    end
    controller:_page("_edition",{title=header.label,subtitle=book.title.." · "..#files.." 段",rows=rows})
end
local function chapters(controller,book)
    controller:_page("_generated_chapters",{title=book.title,subtitle="已保存的朗读与有声书",row_count=#book.entries,
        row_at=function(i)
            local entry=book.entries[i]
            local voice=entry.voice=="mimo_default" and "默认" or entry.voice
            return {label=entry.label, subtitle=(entry.model or "音频")..(voice and " · "..voice or ""),
                hint=entry.count and entry.count.." 段" or "播放",callback=function() edition(controller,book,entry) end}
        end})
end
function UI.show(controller,filter)
    local books=Shelf.list(filter and filter.uid)
    local page=controller:_page("_generated",{title="有声书架",
        subtitle=filter and filter.title or string.format("本机已保存 · %d 本",#books),
        empty_text="暂无音频，请在书籍详情选择「生成有声书」",
        row_count=#books,row_at=function(i)
            local book=books[i]
            return {label=book.title,icon="headphones",subtitle="已保存 "..#book.entries.." 条",hint="打开",
                callback=function() chapters(controller,book) end}
        end})
    return page
end

function UI.generate(controller,book)
    local source=controller:_sourceFor(book)
    if not source or not source.audioCatalog or not source.audioText then
        return controller:_showInfo("当前来源未提供可朗读正文，请使用本地电子书或关联已有音频")
    end
    local page=controller:_page("_generate_book",{title="生成有声书",subtitle=book.title,empty_text="正在读取目录…"})
    local pending=false
    local function load(entry)
        if pending or page.closed then return end
        pending=true
        page.subtitle="正在读取 · "..entry.title
        page:update()
        controller:runSource("potato_speech_text",function() return source:audioText(book,entry) end,
            function(ok,text)
                pending=false
                if page.closed or controller._generate_book~=page then return end
                page.subtitle=book.title
                page:update()
                if not ok or type(text)~="string" or not text:find("%S") then
                    return controller:_showInfo("无法读取该章正文，请检查网络和阅读权限")
                end
                require("unified.ui.plain_tts").show(controller,nil,{
                    text=text,save_only=true,uid=book.uid,title=book.title,label=entry.title,
                    range="chapter:"..entry.id,order=entry.index,
                })
            end,source)
    end
    controller:runSource("potato_speech_catalog",function() return source:audioCatalog(book) end,function(ok,entries)
        if page.closed or controller._generate_book~=page then return end
        if not ok or type(entries)~="table" or #entries==0 then
            page.empty_text="目录暂不可用，请检查网络和阅读权限";page:update();return
        end
        local current=1
        for i,entry in ipairs(entries) do if entry.id==book.current_chapter_id then current=i;break end end
        page.row_count=#entries
        page.row_at=function(i)
            local entry=entries[i]
            return {label=entry.title,active=entry.id==book.current_chapter_id,hint=entry.cached and "本地" or "读取",
                disabled=pending,callback=function() load(entry) end}
        end
        page:update(nil,math.ceil(current/(page.per_page or 1)))
    end,source)
    return page
end
return UI
