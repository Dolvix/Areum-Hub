-- Client-side daily key verifier. This module contains no issuing secret.
-- Anyone who can modify the loader can bypass local checks.
local EncodingService = game:GetService("EncodingService")
local Auth = {Version = "1"}

local function digest(message)
    local hash = EncodingService:ComputeBufferHash(buffer.fromstring(message), Enum.HashAlgorithm.Sha256)
    assert(buffer.len(hash) == 32, "Unexpected SHA-256 digest size")
    local bytes = table.create(32)
    for i = 0, 31 do
        bytes[i + 1] = string.format("%02X", buffer.readu8(hash, i))
    end
    return table.concat(bytes)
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
    assert(type(data.BannedIds) == "table" and type(data.DailyHashes) == "table",
        "Expected AREUM-DATA with BannedIds and DailyHashes")
    local userId = game:GetService("Players").LocalPlayer.UserId
    local remaining = 3
    local session = {}

    function session:Status()
        local now = os.time()
        local ban = findBan(data.BannedIds, userId, now)
        if ban then return {status = "banned", ban = ban} end
        if remaining <= 0 then return {status = "locked"} end
        local schedule = data.DailyHashes[userId]
        if not schedule then return {status = "unregistered"} end
        local day = math.floor(now / 86400)
        if not schedule[day] then return {status = "expired"} end
        return {status = "ready", remaining = remaining, day = day}
    end

    function session:CheckKey(submitted)
        -- Re-read the UTC day in case the prompt stayed open across midnight.
        local state = self:Status()
        if state.status ~= "ready" then return state end
        local key = type(submitted) == "string" and #submitted <= 96
            and submitted:match("^%s*(.-)%s*$"):upper() or ""
        local expected = data.DailyHashes[userId][state.day]
        local message = string.format("areum-v1|%.0f|%d|%s", userId, state.day, key)
        if #key == 41 and digest(message) == expected then
            return {status = "accepted"}
        end
        remaining -= 1
        return {status = remaining == 0 and "locked" or "invalid", remaining = remaining}
    end

    return session
end

return Auth
