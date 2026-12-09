local Library = require("unified.audiobooks")
local Browser = {}

-- One tap opens a directory or plays a file. The current folder has its own explicit action.
function Browser.show(controller, folder_mode, on_choose)
    local fs = require("libs/libkoreader-lfs")
    local root = controller:isKindleAudio() and "/mnt/us" or require("datastorage"):getDataDir()
    local dir = Library.lastFolder() or root
    if dir ~= root and dir:sub(1,#root+1) ~= root.."/" then dir=root end
    local view
    local function choose(path)
        controller:_closeDialog("_audio_browser")
        on_choose(path)
    end
    local function open(path)
        local entries = {}
        local ok = pcall(function()
            for name in fs.dir(path) do
                if name:sub(1,1) ~= "." then
                    local mode=fs.attributes(path.."/"..name,"mode")
                    if mode=="directory" or (not folder_mode and mode=="file" and Library.isAudio(name)) then
                        entries[#entries+1]={name=name,folder=mode=="directory"}
                    end
                end
            end
        end)
        if not ok then return controller:_showInfo("无法打开该目录") end
        table.sort(entries,function(a,b)
            if a.folder~=b.folder then return a.folder end
            return a.name:lower()<b.name:lower()
        end)
        local fixed={}
        if path~=root then fixed[#fixed+1]={label="‹  上一级",callback=function() open(path:match("^(.+)/[^/]+$") or root) end} end
        if folder_mode then fixed[#fixed+1]={label="选择当前文件夹",primary=true,callback=function() choose(path) end} end
        local function rowAt(index)
            if fixed[index] then return fixed[index] end
            local item=entries[index-#fixed]
            local file=path.."/"..item.name
            return {label=item.name,hint=item.folder and "进入" or "播放",callback=function()
                if item.folder then open(file) else choose(file) end
            end}
        end
        local count=#entries+#fixed
        if view then
            view.subtitle,view.row_count,view.row_at=path,count,rowAt
            view:update(nil,1)
        else
            view=controller:_page("_audio_browser",{title=folder_mode and "有声书文件夹" or "选择音频",
                subtitle=path,row_count=count,row_at=rowAt,empty_text="没有找到音频或文件夹"})
        end
    end
    open(dir)
    return view
end
return Browser
