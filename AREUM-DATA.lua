-- Premium records live in AREUM-AUTH.lua. Bans apply to all plans.
local Data = {}
-- Publish the new MM2 loader first, then raise this release number.
Data.LoaderVersion = 201.1

Data.BannedIds = {
    -- {User = 123456789, Reason = "Example", UnbanDate = -1},
    {User = 6050294663, Reason = "We detected that this account is used by Bot. Your session is terminated. If you think It is a mistake, please make a appeal on our DS Server.", UnbanDate = -1},
}

return Data
