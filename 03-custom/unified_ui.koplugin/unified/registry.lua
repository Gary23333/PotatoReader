-- 内容源注册表：UI 只通过这里发现来源，不硬编码平台列表。
local Registry = {}
Registry.__index = Registry

function Registry.new()
    return setmetatable({ _sources = {}, _order = {} }, Registry)
end

function Registry:register(source)
    if type(source) ~= "table" or type(source.id) ~= "string" or source.id == "" then
        return nil, "invalid_source"
    end
    if type(source.name) ~= "string" or source.name == "" then
        return nil, "invalid_source_name"
    end
    if type(source.fetchShelf) ~= "function" then
        return nil, "missing_fetch_shelf"
    end
    if self._sources[source.id] then return nil, "duplicate_source" end
    self._sources[source.id] = source
    self._order[#self._order + 1] = source.id
    return source
end

function Registry:unregister(source_id)
    source_id = tostring(source_id or "")
    local source = self._sources[source_id]
    if not source then return false end
    self._sources[source_id] = nil
    for i, id in ipairs(self._order) do
        if id == source_id then
            table.remove(self._order, i)
            break
        end
    end
    return true
end

function Registry:get(source_id)
    return self._sources[tostring(source_id or "")]
end

function Registry:list(available_only)
    local out = {}
    for _, id in ipairs(self._order) do
        local source = self._sources[id]
        local available = true
        if available_only and type(source.isAvailable) == "function" then
            local ok, result = pcall(source.isAvailable, source)
            available = ok and result == true
        end
        if available then out[#out + 1] = source end
    end
    return out
end

return Registry
