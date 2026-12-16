-- Client-side plan selection. Bans take priority over both plans.
local Auth = {Version = "owner-2"}

-- SHA-256 hex digest and owner ID. Never put issued keys in client source.
local bindings = {
    {"c1c224b03cd9bc7b6a86d77f5dace40191766c485cd55dc48caf9ac873335d6f", 6050294663},
    {"bfe5c846e9b7af05c105fa3d0b0b94ad23e94321a17d60d0699eb9ccd7018bfa", 6050294663},
}

local function digest(key)
    if key == "" or #key > 1024 then return nil end
    local bytes = game:GetService("EncodingService"):ComputeBufferHash(
        buffer.fromstring(key), Enum.HashAlgorithm.Sha256)
    local hex = table.create(32)
    for i = 0, 31 do
        hex[i + 1] = string.format("%02x", buffer.readu8(bytes, i))
    end
    return table.concat(hex)
end

local function findBan(records, userId, now)
    local latest
    for _, record in pairs(records) do
        if tonumber(record.User) == userId then
            local expiry = tonumber(record.UnbanDate)
            if not expiry or expiry <= 0 then
                return {Reason = record.Reason}
            end
            if expiry > now and (not latest or expiry > latest.UnbanDate) then
                latest = {Reason = record.Reason, UnbanDate = expiry}
            end
        end
    end
    return latest
end

function Auth.new(data)
    assert(type(data.BannedIds) == "table", "AREUM-DATA must return BannedIds")
    local userId = game:GetService("Players").LocalPlayer.UserId
    local remaining = 3
    local session = {}
    local owners = {}
    local terminated = false

    for index, record in ipairs(bindings) do
        local key = type(record) == "table" and type(record[1]) == "string"
            and record[1]:match("^%s*(.-)%s*$")
        local owner = type(record) == "table" and tonumber(record[2])
        if key and #key == 64 and key:match("^[0-9a-f]+$") and owner and owner > 0 and owner % 1 == 0 then
            if owners[key] == nil or owners[key] == owner then
                owners[key] = owner
            else
                -- Conflicting assignments disable this key for every account.
                owners[key] = false
                warn("[Areum] Conflicting key assignment at row", index)
            end
        else
            warn("[Areum] Ignoring invalid key record at row", index)
        end
    end

    function session:Status()
        local ban = findBan(data.BannedIds, userId, os.time())
        if ban then return {status = "banned", ban = ban} end
        if terminated then return {status = "terminated"} end
        if remaining <= 0 then return {status = "locked"} end
        return {status = "ready", remaining = remaining}
    end

    function session:UseFree()
        local state = self:Status()
        if state.status ~= "ready" then return state end
        return {status = "accepted", plan = "Free"}
    end

    function session:CheckKey(submitted)
        local state = self:Status()
        if state.status ~= "ready" then return state end
        local key = type(submitted) == "string" and submitted:match("^%s*(.-)%s*$") or ""
        local owner = owners[digest(key)]
        if owner == userId then
            return {status = "accepted", plan = "Premium"}
        end
        if owner then
            terminated = true
            return {status = "terminated"}
        end
        remaining -= 1
        return {status = remaining == 0 and "locked" or "invalid", remaining = remaining}
    end

    return session
end

return Auth
