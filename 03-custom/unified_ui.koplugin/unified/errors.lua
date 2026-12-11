-- 把内部错误码、异步层和 Lua 报错翻译成用户能看懂的中文。界面不应直接显示 tostring(err)。
local Errors = {}

local DEFAULT = "操作失败，请稍后重试"

local KNOWN = {
    fanqie_unavailable = "西红柿内容插件未安装或未启用",
    source_not_found = "找不到这本书所属的内容源，请刷新书架",
    cache_not_supported = "这个内容源暂不支持离线缓存",
    cache_failed = "缓存没有启动，请稍后重试",
    invalid_cache_request = "书籍信息不完整，请刷新书架后重试",
    invalid_cache_count = "缓存章数无效，请重新选择",
    invalid_book = "书籍信息不完整，请刷新书架后重试",
    invalid_chapter = "章节信息不完整，请刷新目录后重试",
    missing_identity = "书籍信息不完整，请刷新书架后重试",
    invalid_shelf = "书架数据格式异常，请稍后重试",
    fetch_failed = "获取失败，请检查网络后重试",
    async_unavailable = "后台任务暂不可用，请重启 KOReader",
    cover_download_failed = "封面下载失败",
    cover_path_unavailable = "封面暂不可用",
    cover_url_unavailable = "这本书没有封面",
    cover_save_failed = "封面保存失败，请检查存储空间",
}

local function readable(text)
    -- 已经是中文的提示原样保留。
    return text:find("[\128-\255]") ~= nil
end

local function looksInternal(text)
    return text:find("%.lua:%d+") ~= nil or text:find("attempt to ", 1, true) ~= nil
        or text:find("stack traceback", 1, true) ~= nil or text:find("^[%l%d_]+$") ~= nil
end

--- @param err any 错误码、字符串或 nil
--- @param fallback string|nil 无法识别时显示的文字
function Errors.text(err, fallback)
    fallback = fallback or DEFAULT
    if type(err) ~= "string" then return fallback end
    err = err:match("^%s*(.-)%s*$")
    if err == "" then return fallback end
    if KNOWN[err] then return KNOWN[err] end
    if err:find("^async timeout") then return "网络响应太慢，请稍后重试" end
    if err:find("^async poll error") then return fallback end
    if readable(err) and not looksInternal(err) then return err end
    return fallback
end

return Errors
