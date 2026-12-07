-- 来源无关的缓存命令路由。具体下载、目录获取与断点策略由内容源实现。
local Models = require("unified.models")

local CacheService = {}
CacheService.__index = CacheService

function CacheService.new(registry)
    assert(type(registry) == "table" and type(registry.get) == "function")
    return setmetatable({ registry = registry }, CacheService)
end

function CacheService:execute(request)
    if type(request) ~= "table" or type(request.book) ~= "table" then
        return nil, "invalid_cache_request"
    end
    local normalized, err = Models.cacheRequest(request.book, request.count)
    if not normalized then return nil, err end
    local source = self.registry:get(normalized.source)
    if not source then return nil, "source_not_found" end
    if type(source.cacheBook) ~= "function" then return nil, "cache_not_supported" end
    local ok, result, source_err = pcall(source.cacheBook, source, request.book, normalized.count)
    if not ok then return nil, tostring(result) end
    if result == false or result == nil then return nil, tostring(source_err or "cache_failed") end
    return true
end

return CacheService
