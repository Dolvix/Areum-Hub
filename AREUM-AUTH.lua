-- Client-side plan selection. Bans take priority over both plans.
local Auth = {Version = "owner-1"}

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
    assert(type(data.BannedIds) == "table" and type(data.AvailableKeys) == "table",
        "AREUM-DATA must return BannedIds and AvailableKeys")
    local userId = game:GetService("Players").LocalPlayer.UserId
    local remaining = 3
    local session = {}
    local owners = {}
    local terminated = false

    -- Each entry is {key, Roblox UserId}. Never accept the old unbound strings.
    for index, record in ipairs(data.AvailableKeys) do
        local key = type(record) == "table" and type(record[1]) == "string"
            and record[1]:match("^%s*(.-)%s*$")
        local owner = type(record) == "table" and tonumber(record[2])
        if key and key ~= "" and owner and owner > 0 and owner % 1 == 0 then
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
        local owner = owners[key]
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
