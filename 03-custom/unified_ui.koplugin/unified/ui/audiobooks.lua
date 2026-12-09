local Library = require("unified.audiobooks")
local UIManager = require("ui/uimanager")
local Page = {}

local function choosePath(options)
    local Device = require("device")
    options.path = Library.lastFolder()
        or (Device.isKindle and Device:isKindle() and "/mnt/us")
        or require("datastorage"):getDataDir()
    UIManager:show(require("ui/widget/pathchooser"):new(options))
end

local function playerFor(ui)
    if not ui then return end
    if ui.audiobook then return ui.audiobook end
    for _, widget in ipairs(ui) do
        if widget.name == "audiobook" or widget.name == "filemanageraudiobook" or widget.name == "readeraudiobook" then
            return widget
        end
    end
end

local function play(controller, book, index, view, update)
    local player = playerFor(controller:_target())
    if not player or not player.media_sync or type(player._playAudioFile) ~= "function" then
        return controller:_showInfo("请先在 KOReader 启用 Audiobook Read-Along")
    end
    Library:prepare(book, index, function(chapter, playlist, message)
        if not view or view.closed then return false end
        if not chapter then controller:_showInfo(message); return false end
        if player._audioOutputReady and not player:_audioOutputReady() then return false end
        controller:_closeDialog("_audiobook_chapters")
        controller:_closeDialog("_audiobooks")
        player:_playAudioFile(chapter.path, playlist)
        return true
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

local function openFolder(controller, folder)
    local book, message = Library.openFolder(folder)
    if not book then return controller:_showInfo(message) end
    Library.saveFolder(folder)
    local view
    local function update()
        if view and not view.closed then view:update() end
    end
    local function rowAt(index)
        local chapter = book.chapters[index]
        local ready = Library.isReady(chapter)
        local downloading = Library.downloading and Library.downloading.path == chapter.path
        local status = ready and "本地"
            or (downloading and "下载中" or (chapter.url and "可下载" or "缺少文件"))
        return {
            label = chapter.name, hint = status, disabled = not ready and not chapter.url,
            callback = function() play(controller, book, index, view, update) end,
        }
    end
    view = controller:_page("_audiobook_chapters", {
        title = book.title, subtitle = string.format("%d 章", #book.chapters),
        row_count = #book.chapters, row_at = rowAt, empty_text = "这个文件夹里没有音频",
    })
end

local preload_labels = { [0] = "关闭", [1] = "接下来 1 章", [3] = "接下来 3 章" }

local function homeRows(controller)
    local folder = Library.lastFolder()
    local rows = {
        { label = "选择有声书文件夹", subtitle = "长按文件夹名称确认", callback = function()
            choosePath{
                title = "长按选择有声书文件夹", select_file = false, show_files = false,
                onConfirm = function(path)
                    openFolder(controller, path)
                    local home = controller._audiobooks
                    if home and not home.closed then home:update(homeRows(controller)) end
                end,
            }
        end },
        { label = "播放音频文件", callback = function()
            local view = controller._audiobooks
            choosePath{
                title = "长按选择音频文件", select_directory = false, select_file = true,
                file_filter = Library.isAudio,
                onConfirm = function(path)
                    local book = { chapters = { { path = path, name = path:match("[^/]+$") } } }
                    UIManager:nextTick(function() play(controller, book, 1, view) end)
                end,
            }
        end },
        { label = "有声书预加载", hint = preload_labels[Library.preload()],
            callback = function() Page.settings(controller) end },
    }
    if folder then
        table.insert(rows, 1, {
            label = "上次打开的有声书", subtitle = folder:match("[^/]+$") or folder,
            callback = function() openFolder(controller, folder) end,
        })
    end
    return rows
end

function Page.show(controller)
    return controller:_page("_audiobooks", { title = "有声书", rows = homeRows(controller) })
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
                if home and not home.closed then home:update(homeRows(controller)) end
            end,
        }
    end
    return controller:_page("_audiobook_settings", {
        title = "有声书预加载", subtitle = "点播时后台下载已有音频的后续章节", rows = options,
    })
end

return Page
