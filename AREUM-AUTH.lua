-- Client-side plan selection. Bans take priority over all plans.
local Auth = {Version = "owner-3"}

-- Add {"YOUR-KEY", {123456789, 987654321}, "Premium"}, below. Anyone reading this script can see the keys.
local bindings = {
    {"holidays", "Everyone", "Premium"},
    {"Admin", {6050294663}, "Admin"},
    {"1", {6050294663}, "Developer"},
    {"dev-mode", {6050294663}, "Developer"},
    {"PLUS-x0dt-9wxq-9ld0", {6050294663}, "Premium"},
    {"12345", {12229136554}, "Premium"},
    {"PLUS-k7s9-n39g-1mmf", {6132071143}, "Premium"},
    {"PLUS-sZ1x-f93o-s3m1", {400345609}, "Premium"},
    -- END OWNER KEYS
}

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
        local ids = type(record) == "table" and record[2]
        local plan = type(record) == "table" and record[3]
        -- Only this promotion can grant access without an owner list.
        local public = key == "holidays" and ids == "Everyone" and plan == "Premium"
        local valid = type(ids) == "table" and #ids > 0
            and (plan == "Premium" or plan == "Admin" or plan == "Developer")
        local allowed = {}
        if valid then
            for i, id in pairs(ids) do
                if type(i) ~= "number" or i < 1 or i > #ids or i % 1 ~= 0
                    or type(id) ~= "number" or id <= 0 or id > 9007199254740991 or id % 1 ~= 0 then
                    valid = false
                    break
                end
                allowed[id] = true
            end
        end
        if key and key ~= "" and (valid or public) and owners[key] == nil then
            owners[key] = {plan = plan, allowed = allowed, public = public}
        else
            if key and key ~= "" then owners[key] = false end
            warn("[Areum] Disabled invalid or duplicate key at row", index)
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
        if owner and (owner.public or owner.allowed[userId]) then
            return {status = "accepted", plan = owner.plan}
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
