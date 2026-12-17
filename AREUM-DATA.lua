-- Premium records live in AREUM-AUTH.lua. Bans apply to all plans.
local Data = {}
-- Publish the new MM2 loader first, then raise this release number.
Data.LoaderVersion = 206.3

Data.BanReasons = {
    StolenKey = "This account used a Premium key obtained without the owner's permission.",
    BotActivity = "We detected automated activity on this account that violates our rules.",
    TermsViolation = "This account violated the Areum Hub Terms of Service.",
    PersonalReason = "The Areum Hub team restricted access for a private reason. You may request more details through an appeal.",
    UnofficialLoader = "This account accessed Areum Hub through an unofficial loader.",
}

Data.BanAppeal = "To appeal, contact moderators on the Areum Hub Discord server with your Roblox username and reason for appeal."

Data.BannedIds = {
    -- Choose a preset or enter your own text. Use -1 for a permanent ban.
    -- {User = 123456789, Reason = Data.BanReasons.StolenKey, UnbanDate = -1},
    -- {User = 987654321, Reason = "Your custom reason here.", UnbanDate = -1},
    -- {User = 123456789, Reason = "Example", UnbanDate = -1},

    --{User = 6050294663, Reason = Data.BanReasons.TermsViolation, UnbanDate = 1798459200},
}

return Data
