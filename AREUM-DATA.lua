-- Public client data. Only publish digests, never the keys or issuing secret.
local Data = {DailyHashes = {}}

Data.BannedIds = {
    -- {User = 123456789, Reason = "Example", UnbanDate = -1},
}

-- New-AreumKey.ps1 maintains one block per account below.
-- END DAILY HASHES
return Data
