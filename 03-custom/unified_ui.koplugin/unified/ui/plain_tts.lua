local TTS = require("unified.mimo_tts")
local Player = require("unified.ui.now_playing")
local UIManager = require("ui/uimanager")
local Page = {}
local SAMPLE = "水在常压下加热到一百摄氏度时会沸腾。海拔越高，气压越低，水的沸点也越低。"

local function voiceLabel(voice)
    return voice == "mimo_default" and "默认" or voice
end

local function inputKey(controller, refresh)
    local dialog
    local function close() controller:_closeDialog("_tts_input") end
    dialog = require("ui/widget/inputdialog"):new{
        title = "小米 MiMo API Key", text_type = "password", input = "",
        input_hint = "输入新密钥", description = "仅保存在本机设置目录，文件未加密。请勿分享。",
        buttons = {{ { text = "取消", callback = close }, {
            text = "保存", callback = function()
                local ok, err = TTS.saveKey(dialog:getInputText() or "")
                if not ok then return controller:_showInfo(err) end
                close()
                refresh()
            end,
        } }},
    }
    controller._tts_input = dialog
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

local function voices(controller, refresh)
    local rows = {}
    for _, voice in ipairs(TTS.voices) do
        rows[#rows+1] = { label = voiceLabel(voice), active = TTS.voice() == voice,
            hint = TTS.voice() == voice and "已选" or nil, callback = function()
                TTS.saveVoice(voice)
                controller:_closeDialog("_tts_voices")
                refresh()
            end }
    end
    controller:_page("_tts_voices", {title="朗读音色", subtitle="同一音色贯穿全文", rows=rows})
end

local function prepare(controller, title, getText, meta)
    local save_only=meta and meta.save_only
    local ok, text = pcall(getText)
    if not ok then return controller:_showInfo("正文提取失败，请长按选择文字") end
    local plan, message = TTS.plan(text)
    if not plan then return controller:_showInfo(message) end
    local player = Player.backend(controller)
    if not save_only and (not player or not player.media_sync or not player._playAudioFile) then
        return controller:_showInfo("请先在 KOReader 启用 Audiobook Read-Along")
    end
    if plan.missing > 0 and not TTS.hasKey() then return controller:_showInfo("请先配置小米 MiMo API Key") end
    local prompt, busy
    local function close() controller:_closeDialog("_tts_prompt") end
    local function finish(files, err)
        busy = false
        if not prompt or prompt.closed or controller._tts_prompt ~= prompt then return end
        close()
        if not files then return controller:_showInfo(err, 5) end
        if meta then
            local stored,header=pcall(require("unified.generated_audio").store,plan,meta)
            if not stored or not header then return controller:_showInfo("音频已合成，归档失败，请检查存储空间后重试") end
        end
        if save_only then
            controller:_closeDialog("_tts")
            controller:_closeDialog("_generate_book")
            controller:showGeneratedAudio({uid=meta.uid,title=meta.title})
            return
        end
        local source=controller._tts
        local function play()
            if source.closed or controller._tts~=source then return end
            if not Player.ready(controller, player, play) then return end
            controller:_closeDialog("_tts")
            controller:_closeDialog("_audiobooks")
            Player.start(controller,player,files[1].path,files,meta and meta.title or "MiMo · "..title,0,nil,meta and meta.follow)
        end
        play()
    end
    local function start()
        if busy or prompt.closed then return end
        if not save_only and not Player.ready(controller, player) then return end
        busy = true
        local started, err = TTS.start(plan, function(i, total)
            prompt:update({
                {label=string.format("正在合成第 %d / %d 段", i, total), subtitle=save_only and "完成后存入有声书架" or "全部完成后开始播放"},
                {label="停止合成", subtitle="已完成的音频会保留", callback=close},
            })
        end, finish)
        if not started then finish(nil, err) end
    end
    local offline = plan.missing == 0
    prompt = controller:_page("_tts_prompt", {
        title=title, subtitle=string.format("%d 字 · %d 段 · %s", plan.count, #plan.playlist, voiceLabel(plan.voice)),
        rows={
            {label=save_only and (offline and "将已缓存的朗读加入书架" or string.format("生成 %d 段并存入有声书架",plan.missing))
                or offline and "播放已缓存的朗读" or string.format("合成并播放 · 需生成 %d 段", plan.missing),
                subtitle=offline and "无需联网，不产生费用" or "未缓存的原文将发送至小米 MiMo，按用量计费",
                primary=true, callback=start},
            {label="取消", callback=close},
        },
    })
    local on_close = prompt.on_close
    prompt.on_close = function(view)
        if busy then TTS.cancel() end
        if on_close then on_close(view) end
    end
end

function Page.show(controller, selection, options)
    options=options or {}
    controller:closePlainTTS()
    local view
    local ui = controller:_target()
    local function rows()
        local list = {}
        local function add(label, getText,kind)
            local session=controller.reader and controller.reader.session
            local book=session and session.book
            local file=ui and ui.document and ui.document.file or ""
            local chapter=session and session.chapter or 0
            local page=ui and ui.getCurrentPage and ui:getCurrentPage() or 1
            local meta=options.save_only and options or {
                uid=book and book.uid or "local:"..require("ffi/sha2").sha256(file),
                title=book and book.title or file:match("([^/]+)$") or "本地电子书",
                label=kind=="chapter" and ("第 "..chapter.." 章") or (kind=="selection" and "选文" or "正文").." · 第 "..page.." 页",
                range=kind..":"..tostring(book and book.current_chapter_id or file)..(kind=="chapter" and "" or ":"..page),
                order=chapter>0 and chapter or page,follow=options.follow,
            }
            list[#list+1] = {label=label, primary=true, callback=function() prepare(controller, label, getText,meta) end}
        end
        if options.save_only then
            add("生成本章有声书",function() return options.text end,"chapter")
        elseif selection then
            add("朗读选中文字", function() return selection end,"selection")
        elseif ui and ui.document then
            if ui.document.getTextFromXPointers and ui.document.getTextFromPositions then
                add("朗读当前页", function() return TTS.page(ui) end,"page")
            end
            if controller.reader and controller.reader.session then
                add("从头朗读本章", function() return TTS.chapter(ui.document.file) end,"chapter")
            end
        end
        if options.follow and controller.reader and controller.reader.session and controller.showGeneratedAudio then
            local book=controller.reader.session.book
            list[#list+1]={label="本书已生成的内容",subtitle="从有声书架选取已有版本",callback=function()
                controller:showGeneratedAudio(book)
            end}
        end
        if #list == 0 then
            list[1] = {label="在书中开始朗读", subtitle="打开正文使用「纯朗读」，或长按选择一段文字"}
        end
        local function refresh() if view and not view.closed then view:update(rows()) end end
        local has_key = TTS.hasKey()
        list[#list+1] = {label="朗读音色", hint=voiceLabel(TTS.voice()), callback=function() voices(controller, refresh) end}
        list[#list+1] = {label="小米 MiMo API Key", hint=has_key and "已配置" or "未配置",
            callback=function() inputKey(controller, refresh) end}
        list[#list+1] = {label="试听科普短句", subtitle="使用内置示例，不发送书籍内容",
            callback=function() prepare(controller, "试听科普短句", function() return SAMPLE end) end}
        if controller.showBluetooth and controller:isKindleAudio() then
            list[#list+1]={label="蓝牙连接",subtitle="检查耳机与音箱输出",callback=function() controller:showBluetooth() end}
        end
        if has_key then
            list[#list+1] = {label="移除本机密钥", callback=function()
                controller:_page("_tts_prompt", {title="移除密钥？", subtitle="已缓存的朗读仍可使用", rows={
                    {label="取消", callback=function() controller:_closeDialog("_tts_prompt") end},
                    {label="确认移除", callback=function()
                        if not TTS.saveKey(nil) then controller:_showInfo("密钥移除失败") end
                        controller:_closeDialog("_tts_prompt")
                        refresh()
                    end},
                }})
            end}
        end
        return list
    end
    view = controller:_page("_tts", {title=options.save_only and "生成有声书" or options.follow and "边看边听" or "纯朗读",
        subtitle=options.label or "MiMo TTS · 原文直读 · 无配乐与音效", rows=rows()})
    return view
end
return Page
