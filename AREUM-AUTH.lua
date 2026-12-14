-- Only explicitly listed, non-empty keys are accepted. User IDs apply to bans only.
local Auth = {Version = "preset-1"}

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
    local allowed = {}

    for _, key in ipairs(data.AvailableKeys) do
        if type(key) == "string" and key:find("%S") then
            allowed[key:match("^%s*(.-)%s*$")] = true
        end
    end

    function session:Status()
        local ban = findBan(data.BannedIds, userId, os.time())
        if ban then return {status = "banned", ban = ban} end
        if remaining <= 0 then return {status = "locked"} end
        if not next(allowed) then return {status = "unconfigured"} end
        return {status = "ready", remaining = remaining}
    end

    function session:CheckKey(submitted)
        local state = self:Status()
        if state.status ~= "ready" then return state end
        local key = type(submitted) == "string" and submitted:match("^%s*(.-)%s*$") or ""
        if allowed[key] then return {status = "accepted"} end
        remaining -= 1
        return {status = remaining == 0 and "locked" or "invalid", remaining = remaining}
    end

    return session
end

return Auth
