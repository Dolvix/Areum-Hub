
-- Add further dependencies in initialization order. Each must return a table.
local libraryList = {
    {
        name = "Areum UI",
        url = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Libraries/AREUM-GUI-LIBRARY.lua",
        version = "415"
    }
}

-- Stop on mismatched versions so an older UI cannot skip the exit prompt.
local function loadLibrary(entry, stage)
    local function fail(message)
        error("[AreumUI] " .. entry.name .. ": " .. message .. "\nSource: " .. entry.url, 0)
    end

    if type(loadstring) ~= "function" then
        fail("Use the embedded AREUM-STANDALONE loader in a standard LocalScript.")
    end

    stage("Libraries", "Downloading " .. entry.name)
    local downloaded, source = pcall(function()
        return game:HttpGet(entry.url)
    end)

    if not downloaded then
        fail("Download failed: " .. tostring(source))
    end

    if type(source) ~= "string" then
        fail("Expected Lua source, received " .. typeof(source) .. ".")
    end

    source = source:gsub("^\239\187\191", "")
    if not source:find("%S") then
        fail("Empty download. Verify the library file on the main branch.")
    end

    if source:match("^%s*<") or source:match("^%s*404:") then
        fail("The URL returned a web page or a missing file. Check the path and repository visibility.")
    end

    stage("Libraries", "Compiling " .. entry.name)
    if entry.name == "Areum UI" and not source:match("function%s+[%w_]+%s*:%s*CreateWindow%s*%(") then
        fail("This download is not the Areum UI module. Check the Libraries folder on GitHub.")
    end

    local chunk, syntaxError = loadstring(source, "@" .. entry.name)
    if not chunk then
        fail("Compilation failed: " .. tostring(syntaxError))
    end

    stage("Libraries", "Starting " .. entry.name)
    local success, library = pcall(chunk)
    if not success then
        fail("Library initialization failed: " .. tostring(library))
    end

    if type(library) ~= "table" then
        fail("Module returned " .. typeof(library) .. ". Check the final return statement in the published file.")
    end

    if entry.name == "Areum UI" and type(library.CreateWindow) ~= "function" then
        fail("The returned table has no CreateWindow method.")
    end

    if entry.version and library.Version ~= entry.version then
        fail("Expected library version " .. entry.version .. ", received " .. tostring(library.Version) .. ".")
    end

    return library
end

local function loadAccess(stage)
    local root = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/"
    local auth = loadLibrary({name = "Areum Auth", url = root .. "AREUM-AUTH.lua", version = "owner-1"}, stage)
    local data = loadLibrary({name = "Areum Data", url = root .. "AREUM-DATA.lua"}, stage)
    return auth, data
end

-- Loader-only storage. Change these names here, without editing the UI module.
-- One flat directory. Account prefixes keep saved keys and profiles separate.
local Storage = {
    Root = "Areum-Hub",
    KeyFile = "premium-key.json",
    PreferencesFile = "preferences.json",
    AutoSaveDelay = 1, -- Seconds after the last edit.
    DefaultName = "MM2_Config",
}

local json = game:GetService("HttpService")
local account = tostring(game:GetService("Players").LocalPlayer.UserId)
local accountPrefix = Storage.Root .. "/" .. account .. "."
local profilePrefix = account .. ".config."
local preferencesPath = accountPrefix .. Storage.PreferencesFile
local keyPath = accountPrefix .. Storage.KeyFile
local canStore = type(isfile) == "function" and type(readfile) == "function"
    and type(writefile) == "function" and type(makefolder) == "function"
    and type(isfolder) == "function" and type(delfile) == "function"
local canManage = canStore and type(listfiles) == "function"
local keyWarning

local function ensureFolder()
    if not isfolder(Storage.Root) then
        makefolder(Storage.Root)
    end
end

local function readJson(path)
    local contents = readfile(path)
    assert(type(contents) == "string" and #contents <= 1048576, "Invalid file size")
    local value = json:JSONDecode(contents)
    assert(type(value) == "table", "Invalid JSON record")
    return value
end

-- Read back writes before removing a rename source. Roll back failed overwrites.
local function writeJson(path, value)
    local encoded = json:JSONEncode(value)
    assert(#encoded <= 1048576, "File too large")
    ensureFolder()
    local previous = isfile(path) and readfile(path)
    local ok = pcall(function()
        writefile(path, encoded)
        assert(readfile(path) == encoded)
    end)
    if not ok then
        if previous then
            pcall(writefile, path, previous)
        elseif isfile(path) then
            pcall(delfile, path)
        end
        error("Unable to verify the saved file.", 0)
    end
end

local function forgetKey()
    if isfile(keyPath) then
        delfile(keyPath)
        assert(not isfile(keyPath), "Key removal failed")
    end
end

local function rememberKey(key)
    if not canStore then return end
    local ok = pcall(writeJson, keyPath, {userId = account, key = key})
    if not ok then keyWarning = "Could not save your Premium key." end
end

-- A cache miss or revoked key must not cost a manual attempt. Check a fresh
-- session against the current data, never a saved plan or access flag.
local function resumePremium(auth, data)
    if not canStore then return false end
    local ok, valid = pcall(function()
        if not isfile(keyPath) then return false end
        local saved = readJson(keyPath)
        if saved.userId == account and type(saved.key) == "string" then
            local result = auth.new(data):CheckKey(saved.key)
            if result.status == "accepted" and result.plan == "Premium" then
                return true
            end
        end
        forgetKey()
        return false
    end)
    if not ok then keyWarning = "Saved key unavailable. Redeem it again." end
    return ok and valid == true
end

-- Only a single filename is accepted. Paths cannot escape the profile directory.
local function cleanName(value)
    if type(value) ~= "string" then return nil end
    local name = value:match("^%s*(.-)%s*$")
    if name == "" or #name > 64 or name:find('[%c<>:"/\\|?*%.]') then return nil end
    local upper = name:upper()
    if upper == "CON" or upper == "PRN" or upper == "AUX" or upper == "NUL"
        or upper:match("^COM%d$") or upper:match("^LPT%d$") then return nil end
    return name
end

local function configPath(name)
    return Storage.Root .. "/" .. profilePrefix .. assert(cleanName(name), "Invalid profile name") .. ".json"
end

local function fileName(path)
    return path:gsub("\\", "/"):match("([^/]+)$") or ""
end

-- Import the old account directory once. Keep originals as backups and never
-- resurrect deleted profiles or forgotten keys on subsequent launches.
local function prepareStorage()
    if type(isfolder) ~= "function" or type(makefolder) ~= "function" then return end
    ensureFolder()
    if not canManage then return end

    local marker = accountPrefix .. "imported.json"
    local oldRoot = "AreumHub/" .. account
    if isfile(marker) or not isfolder(oldRoot) then return end

    local function importFile(source, target)
        if not isfile(source) or isfile(target) then return end
        local ok, value = pcall(readJson, source)
        if ok then writeJson(target, value) end
    end

    local oldConfigs = oldRoot .. "/Configs"
    if isfolder(oldConfigs) then
        for _, path in ipairs(listfiles(oldConfigs)) do
            local name = fileName(path):match("^(.+)%.json$")
            if name and cleanName(name) == name then
                importFile(oldConfigs .. "/" .. name .. ".json", configPath(name))
            end
        end
    end
    importFile(oldRoot .. "/preferences.json", preferencesPath)
    importFile(oldRoot .. "/premium-key.json", keyPath)
    writeJson(marker, {schema = 1})
end

local function listConfigs()
    ensureFolder()
    local names = {}
    for _, path in ipairs(listfiles(Storage.Root)) do
        local file = fileName(path)
        local name = file:sub(1, #profilePrefix) == profilePrefix
            and file:sub(#profilePrefix + 1):match("^(.+)%.json$")
        if name and cleanName(name) == name and isfile(configPath(name)) then
            table.insert(names, name)
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local authSession
local activePlan

local months = {
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
}

local function formatDate(timestamp)
    local date = os.date("!*t", timestamp)
    local day = date.day
    local suffix = "th"
    if day < 11 or day > 13 then
        suffix = ({[1] = "st", [2] = "nd", [3] = "rd"})[day % 10] or "th"
    end
    return string.format("%s %d%s, %d", months[date.month], day, suffix, date.year)
end

-- Shared UI helpers
-- ------------------------------------------------------------------------
local TweenService = game:GetService("TweenService")

-- The splash buttons are available before the UI library is downloaded.
-- Local one-shot effects. Each sound cleans itself up, even if its asset fails to load.
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local CLICK_SOUND = "rbxassetid://139719503904449"

local function playEffect(asset, volume)
    local sound = Instance.new("Sound")
    sound.Name = "AreumEffect"
    sound.SoundId = asset
    sound.Volume = volume
    sound.Parent = SoundService
    sound.Ended:Once(function()
        sound:Destroy()
    end)
    Debris:AddItem(sound, 10)
    sound:Play()
end

local function playClick()
    playEffect(CLICK_SOUND, 0.35)
end

local function make(kind, container, props)
    local object = Instance.new(kind)
    for key, value in pairs(props) do
        object[key] = value
    end
    object.Parent = container
    return object
end

local function animate(object, duration, target)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local tween = TweenService:Create(object, info, target)
    tween:Play()
    return tween
end

local function panel(container, position, size, color, radius)
    local frame = make("Frame", container, {
        Position = position, Size = size,
        BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex(color)
    })
    make("UICorner", frame, {CornerRadius = UDim.new(0, radius)})
    return frame
end

local px, dim = UDim2.fromOffset, UDim2.new
-- Access buttons and exit confirmation
-- ------------------------------------------------------------------------

-- Button layout is separate from authentication and session management.
local function createAction(parent, title, position, size, background, foreground)
    local button = make("TextButton", parent, {
        Name = title,
        Text = title,
        Position = position,
        Size = size,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        BackgroundColor3 = Color3.fromHex(background),
        TextColor3 = Color3.fromHex(foreground),
        BorderSizePixel = 0,
    })
    make("UICorner", button, {CornerRadius = UDim.new(0, 9)})
    button.Activated:Connect(playClick)
    return button
end

local function createAccessButtons(drawer, blocked)
    local full = dim(1, -40, 0, 42)
    local half = dim(0.5, -25, 0, 42)
    local buttons = {}

    buttons.unload = createAction(drawer, "Unload", dim(0, 20, 1, -62),
        blocked and full or half, "B32940", "FFFFFF")

    -- A restricted session never creates either entry point.
    if not blocked then
        buttons.enter = createAction(drawer, "Enter", dim(0.5, 5, 1, -62),
            half, "BDA5FF", "171322")
        buttons.free = createAction(drawer, "Use free version", dim(0, 20, 1, -114),
            full, "302B42", "E5DBFF")
    end
    return buttons
end

-- The modal belongs to the current ScreenGui, so replacing the GUI also removes it.
-- The same modal confirms session exits and removal of saved files.
local function confirmExit(gui, onConfirm, onCancel, motion, prompt)
    prompt = prompt or {}
    if gui:FindFirstChild("ConfirmExit") then return end

    local overlay = make("TextButton", gui, {
        Name = "ConfirmExit",
        Size = UDim2.fromScale(1, 1),
        ZIndex = 200,
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Color3.fromHex("05040A"),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Selectable = false,
        Active = true,
    })

    local card = panel(overlay, dim(0.5, 0, 0.5, 0), dim(1, -28, 0, 204), "1B1924", 15)
    card.AnchorPoint = Vector2.new(0.5, 0.5)
    card.Active = true
    make("UISizeConstraint", card, {MaxSize = Vector2.new(384, 204)})
    make("UIStroke", card, {Color = Color3.fromHex("453B56"), Transparency = 0.25})

    local function message(value, top, height, size, color, font)
        make("TextLabel", card, {
            Position = px(20, top),
            Size = dim(1, -40, 0, height),
            BackgroundTransparency = 1,
            Text = value,
            TextSize = size,
            TextColor3 = Color3.fromHex(color),
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Font = font,
        })
    end

    message(prompt.title or "End this session?", 20, 28, 19, "FAF8FF", Enum.Font.GothamBold)
    message(prompt.description or "Areum Hub will close. You will need to run the loader again to start a new session.",
        57, 78, 14, "CECADB", Enum.Font.Gotham)

    local half = dim(0.5, -25, 0, 44)
    local cancel = createAction(card, "Cancel", dim(0, 20, 1, -64), half, "353140", "FAF8FF")
    local confirm = createAction(card, prompt.action or "End session", dim(0.5, 5, 1, -64), half, "B32940", "FFFFFF")

    if motion then
        local zoom = make("UIScale", card, {Scale = 0.95})
        animate(zoom, 0.19, {Scale = 1})
        animate(overlay, 0.16, {BackgroundTransparency = 0.28})
    else
        overlay.BackgroundTransparency = 0.28
    end

    local settled = false
    local function choose(callback)
        if settled then return end
        settled = true
        overlay:Destroy()
        callback()
    end
    cancel.Activated:Connect(function() choose(onCancel) end)
    confirm.Activated:Connect(function() choose(onConfirm) end)
end

local initializeProfiles, flushBeforeExit

local function requestWindowExit(window)
    window.ConfirmingUnload = true
    confirmExit(window.ScreenGui, function()
        if flushBeforeExit and not flushBeforeExit() then
            window.ConfirmingUnload = false
            return
        end
        window:Destroy()
    end, function()
        window.ConfirmingUnload = false
    end, window.Animations)
end

-- Loading screen and access drawer
-- ------------------------------------------------------------------------

local function createSplash()
    local parent = playerGui

    local gui = make("ScreenGui", parent, {
        Name = "AreumStartup", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 10000000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    })
    local shade = make("Frame", gui, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(2, 2), BackgroundColor3 = Color3.fromHex("040309"),
        BackgroundTransparency = 1, BorderSizePixel = 0, Active = true
    })
    -- Only the dimmer is oversized. The cards use the actual screen bounds.
    local viewport = make("Frame", gui, {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2
    })
    local stack = make("Frame", viewport, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = dim(1, -32, 0, 154), BackgroundTransparency = 1
    })
    make("UISizeConstraint", stack, {MaxSize = Vector2.new(386, 154)})
    local card = make("CanvasGroup", stack, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = dim(0.5, 0, 0.5, 10),
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1
    })
    panel(card, px(0, 0), UDim2.fromScale(1, 1), "14131B", 16)

    local function text(value, x, y, width, size, color)
        return make("TextLabel", card, {
            Position = px(x, y), Size = dim(1, -width, 0, 26),
            BackgroundTransparency = 1, Text = value, TextSize = size,
            TextColor3 = Color3.fromHex(color), Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        })
    end

    -- Stagger the start once so all three bars keep the same rhythm.
    local mark = panel(card, px(24, 23), px(42, 42), "2B203D", 13)
    local pulses = {}
    local pulseInfo = TweenInfo.new(0.54, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    for index = 1, 3 do
        local bar = panel(mark, dim(0, 13 + (index - 1) * 8, 0.5, 0), px(3, 8), "DAC6FF", 4)
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.BackgroundTransparency = 0.35
        local pulse = TweenService:Create(bar, pulseInfo, {
            Size = px(3, 25), BackgroundTransparency = 0
        })
        pulses[index] = pulse
        task.delay((index - 1) * 0.18, function()
            if pulses[index] and bar.Parent then pulse:Play() end
        end)
    end
    text("Areum Hub", 80, 20, 98, 20, "FAF8FF")
    local subtitle = text("Starting up", 80, 43, 98, 12, "C0B2DB")
    local status = text("Preparing libraries", 24, 84, 105, 13, "E8E3F7")
    local count = text("", 24, 84, 48, 12, "CFAEFF")
    count.TextXAlignment = Enum.TextXAlignment.Right
    local track = panel(card, px(24, 117), dim(1, -48, 0, 5), "312B3C", 4)
    local fill = panel(track, px(0, 0), dim(0, 0, 1, 0), "BDA5FF", 4)

    animate(shade, 0.32, {BackgroundTransparency = 0.19})
    animate(card, 0.36, {GroupTransparency = 0, Position = dim(0.5, 0, 0.5, 0)})

    local splash = {}
    function splash:update(stage, detail, completed, total)
        subtitle.Text = stage
        status.Text = detail
        count.Text = string.format("%d / %d", completed, total)
        animate(fill, 0.25, {Size = dim(completed / total, 0, 1, 0)})
    end

    -- The drawer is a sibling of the card. Only the drawer slides through the
    -- clipping frame, so the loading card remains readable during the reveal.
    function splash:requestKey(state)
        local ban = state.ban
        local blocked = ban ~= nil or state.status == "terminated"
        local height = blocked and 280 or (canStore and 274 or 242)
        local extra = height + 10
        local groupScale = make("UIScale", stack, {Scale = 1})
        local function fit()
            local area = viewport.AbsoluteSize
            groupScale.Scale = math.max(0.1, math.min(1, (area.Y - 20) / (154 + extra)))
        end
        local resize = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            fit()
            animate(stack, 0.18, {Position = dim(0.5, 0, 0.5, -extra * groupScale.Scale / 2)})
        end)
        fit()

        local clip = make("Frame", stack, {
            Name = "DrawerClip", Position = px(0, 164), Size = dim(1, 0, 0, height),
            BackgroundTransparency = 1, ClipsDescendants = true
        })
        local drawer = panel(clip, px(0, -height), dim(1, 0, 0, height), "14131B", 16)
        local function caption(value, y)
            return make("TextLabel", drawer, {
                Position = px(20, y), Size = dim(1, -40, 0, 22),
                Text = value, BackgroundTransparency = 1,
                Font = Enum.Font.GothamMedium, TextSize = 14,
                TextColor3 = Color3.fromHex("F4F2FB"), TextXAlignment = Enum.TextXAlignment.Left
            })
        end
        caption(blocked and "Access restricted" or "Premium key", 14)
        local input = make("TextBox", drawer, {
            Name = "Key", Position = px(20, 43), Size = dim(1, -40, 0, 43),
            BackgroundColor3 = Color3.fromHex("22212C"), BorderSizePixel = 0,
            ClearTextOnFocus = false, TextEditable = not blocked, Active = not blocked,
            Text = "", PlaceholderText = blocked and "Access restricted" or "Enter your key",
            TextColor3 = Color3.fromHex("FAF8FF"), PlaceholderColor3 = Color3.fromHex("AAA7BB"),
            Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
            ClipsDescendants = true, MultiLine = false
        })
        make("UICorner", input, {CornerRadius = UDim.new(0, 9)})
        make("UIPadding", input, {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
        local border = make("UIStroke", input, {
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromHex("393745")
        })
        input.Focused:Connect(function()
            animate(border, 0.16, {Color = Color3.fromHex("A48AE2")})
        end)

        local buttons = createAccessButtons(drawer, blocked)
        local errorColor = Color3.fromHex("FFA6AE")
        local confirming = false
        local resolved = false
        local decision = Instance.new("BindableEvent")
        local function finish(result)
            if resolved then return end
            resolved = true
            input.Text = ""
            input.TextEditable = false
            decision:Fire(result)
        end
        -- Pausing the drawer leaves the key and the attempt count untouched.
        buttons.unload.Activated:Connect(function()
            if resolved or confirming then return end
            confirming = true
            input.TextEditable = false
            confirmExit(gui, function()
                finish("cancel")
            end, function()
                confirming = false
                input.TextEditable = not blocked
            end, true)
        end)

        if blocked then
            local message = make("ScrollingFrame", drawer, {
                Position = px(20, 94), Size = dim(1, -40, 0, height - 164),
                BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y
            })
            local notice
            if ban then
                local reason = tostring(ban.Reason or ""):match("^%s*(.-)%s*$")
                if reason == "" then reason = "No reason given." end
                notice = "User is banned from using this loader.\nReason: " .. reason
                if ban.UnbanDate then
                    notice ..= "\nYou will be unbanned on " .. formatDate(ban.UnbanDate) .. "."
                else
                    notice ..= "\nThis ban is permanent."
                end
            else
                notice = "This key is assigned to another Roblox account. "
                    .. "Your session has ended. Reload the script to continue."
            end
            make("TextLabel", message, {
                Size = dim(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                Text = notice, TextWrapped = true, TextColor3 = errorColor,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
                Font = Enum.Font.GothamMedium, TextSize = 16, BackgroundTransparency = 1
            })
        else
            local enter, free = buttons.enter, buttons.free
            if canStore then
                local note = caption("Premium keys are saved locally as plain text.", 116)
                note.TextSize = 12
                note.TextColor3 = Color3.fromHex("B7B3C5")
                note.TextWrapped = true
                note.Size = dim(1, -40, 0, 34)
            end
            local hint = caption(state.remaining == 1 and "1 attempt remaining"
                or tostring(state.remaining) .. " attempts remaining", 93)
            hint.TextColor3 = Color3.fromHex("B7B3C5")
            hint.TextSize = 13
            local pending = false

            -- Both plans share the same ban check. A wrong owner ends this session.
            local function submit(useFree)
                if resolved or pending or confirming then return end
                local key = input.Text:match("^%s*(.-)%s*$")
                if not useFree and key == "" then
                    hint.Text = "Enter a key to continue."
                    return
                end
                pending = true
                input.TextEditable = false
                hint.Text = "Checking access..."
                local ok, reply
                if useFree then
                    ok, reply = pcall(authSession.UseFree, authSession)
                else
                    ok, reply = pcall(authSession.CheckKey, authSession, key)
                end
                if not ok then reply = {status = "unavailable"} end
                if resolved then return end

                if reply.status == "accepted" or reply.status == "banned" or reply.status == "terminated" then
                    enter:Destroy()
                    free:Destroy()
                    if reply.status == "accepted" and reply.plan == "Premium" then
                        rememberKey(key)
                    end
                    finish(reply)
                    return
                end
                pending = false
                enter.Text = "Enter"
                input.TextEditable = true
                hint.TextColor3 = errorColor
                animate(border, 0.16, {Color = errorColor})
                if reply.status == "locked" then
                    hint.Text = "Too many attempts. Unloading..."
                    finish("limit")
                elseif reply.status == "invalid" then
                    input.Text = ""
                    hint.Text = reply.remaining == 1 and "Invalid key. 1 attempt left."
                        or "Invalid key. 2 attempts left."
                else
                    hint.Text = "Key verification unavailable."
                end
            end
            enter.Activated:Connect(function() submit(false) end)
            free.Activated:Connect(function() submit(true) end)
            input.FocusLost:Connect(function(pressedEnter)
                animate(border, 0.16, {Color = Color3.fromHex("393745")})
                if pressedEnter then submit(false) end
            end)
            input.ReturnPressedFromOnScreenKeyboard:Connect(function() submit(false) end)
        end

        animate(stack, 0.36, {Position = dim(0.5, 0, 0.5, -extra * groupScale.Scale / 2)})
        animate(drawer, 0.40, {Position = px(0, 0)})
        local result = decision.Event:Wait()
        decision:Destroy()
        resize:Disconnect()
        if result == "limit" then task.wait(0.65) end
        animate(drawer, 0.24, {Position = px(0, -height)})
        animate(stack, 0.3, {Position = dim(0.5, 0, 0.5, 0)})
        animate(groupScale, 0.3, {Scale = 1})
        task.wait(0.31)
        clip:Destroy()
        groupScale:Destroy()
        return result
    end

    function splash:finish(success, total)
        if success == nil then
            subtitle.Text = "Unloading"
            status.Text = "Startup cancelled"
        elseif success then
            self:update("Ready", "Interface loaded", total, total)
            task.wait(0.32)
        else
            subtitle.Text = "Startup stopped"
            status.Text = "See console for details"
            status.TextColor3 = Color3.fromHex("FFADBB")
            task.wait(2)
        end
        for _, pulse in ipairs(pulses) do
            pulse:Cancel()
            pulse:Destroy()
        end
        table.clear(pulses)
        animate(shade, 0.28, {BackgroundTransparency = 1})
        animate(card, 0.26, {GroupTransparency = 1, Position = dim(0.5, 0, 0.5, -8)})
        task.wait(0.29)
        gui:Destroy()
    end
    return splash
end

-- Startup progress and plan selection
-- ------------------------------------------------------------------------

local Window
local splash = createSplash()
local total = 6 + 1 + #libraryList * 3 + 5 -- Auth, data, prompt, libraries and window.
local started = 0
local currentStage = "Preparing startup"

local function stage(section, detail)
    currentStage = detail
    splash:update(section, detail, started, total)
    started += 1
    -- Give the new status time to render before synchronous work begins.
    task.wait(0.13)
end

-- Recheck access after selection and before loading any main UI modules.
local function authorize()
    local auth, data = loadAccess(stage)
    authSession = auth.new(data)
    local state = authSession:Status()
    if state.status == "ready" and resumePremium(auth, data) then
        stage("Access", "Premium key verified")
        activePlan = "Premium"
        return true
    end
    stage("Access", state.ban and "Access restricted" or "Choose your plan")
    while true do
        if state.status == "banned" or state.status == "terminated" then
            local message = state.status == "banned" and "Access restricted" or "Session terminated"
            splash:update("Access", message, started, total)
            splash:requestKey(state) -- Only Unload is available.
            return false
        end
        if state.status ~= "ready" then return false end

        local result = splash:requestKey(state)
        if type(result) ~= "table" then return false end
        if result.status == "accepted" and (result.plan == "Free" or result.plan == "Premium") then
            state = authSession:Status()
            if state.status == "ready" then
                activePlan = result.plan
                return true
            end
        else
            state = result
        end
    end
end

-- Main window and plan display
-- ------------------------------------------------------------------------

local function createWindow(AreumUI)
    Window = AreumUI:CreateWindow({
        Parent = playerGui,
        OnUnloadRequest = requestWindowExit,
        Name = "AreumHub_MM2",
        ToggleKey = Enum.KeyCode.LeftControl,
        Title = "Areum Hub",
        Theme = "Violet",
        Size = Vector2.new(720, 470),

        Animations = true,
        Draggable = true,
        StartOpen = false,
        ReplaceExisting = true,
        CustomBackground = "",
        BackgroundTransparency = 0.65,
        SnowEnabled = true,
        SnowCount = 24,
        DisplayOrder = 9999999,
        MobileButton = {
            Enabled = true,
            MobileOnly = true,
            Draggable = true,
            Text = "A",
            Icon = "",
            Size = 50,
            Radius = 13,
            Position = UDim2.new(0, 15, 0.5, 0)
        }
    })

    Window.ScreenGui.Enabled = false
    Window.Plan = activePlan

    -- Keep plan status visible when changing the title, switching tabs or collapsing.
    local title = Window.TitleLabel
    title.Position = UDim2.fromOffset(29, 6)
    title.Size = UDim2.new(1, -32, 0, 28)
    local planLabel = Instance.new("TextLabel")
    planLabel.Name = "PlanStatus"
    planLabel.Position = UDim2.fromOffset(29, 33)
    planLabel.Size = UDim2.new(1, -32, 0, 18)
    planLabel.BackgroundTransparency = 1
    planLabel.Font = Enum.Font.GothamMedium
    planLabel.TextSize = 12
    planLabel.TextXAlignment = Enum.TextXAlignment.Left
    planLabel.Text = activePlan .. " plan"
    planLabel.Parent = title.Parent
    Window:_bindColor(planLabel, "TextColor3", "TextMuted")
end

local function libraryInfo(AreumUI)
    return "Version: " .. AreumUI.Version
        .. "\nDeveloper: Areum"
        .. "\nPlan: " .. activePlan
        .. "\nTheme: " .. Window:GetTheme()
        .. "\nStatus: Loaded"
end

-- Button factories and tab contents
-- ------------------------------------------------------------------------

-- Button factories handle appearance. Each tab owns its callbacks.
local function addButton(tab, title, callback)
    return tab:CreateButton({
        Name = title,
        Callback = callback,
    })
end

local function addPrimaryButton(tab, title, callback, color)
    return tab:CreateSystemButton({
        Name = title,
        Callback = callback,
        Color = color,
    })
end

local function confirmStorage(title, description, onConfirm, action)
    if Window.Destroyed or Window.ConfirmingUnload then return end
    Window.ConfirmingUnload = true
    confirmExit(Window.ScreenGui, function()
        Window.ConfirmingUnload = false
        onConfirm()
    end, function()
        Window.ConfirmingUnload = false
    end, Window.Animations, {
        title = title,
        description = description,
        action = action or "Delete",
    })
end

-- Persistent controls, in creation order. Stable IDs survive renamed UI labels.
-- The loader restores settings silently, then runs their callbacks in order.
-- This applies the theme before custom artwork and never serializes login data.
local settings = {}
local MapTpOptions = {"Workspace", "House 2", "Research Facility", "Hospital 3", "Bank 2"}

local function setting(tab, id, kind, options)
    local control = tab["Create" .. kind](tab, options)
    table.insert(settings, {id = id, kind = kind, control = control, options = options})
    return control
end

-- Use full-size dimensions so the opening animation does not distort positions.
local function geometry(widget)
    local area = Window.Root.AbsoluteSize
    local size = widget == Window.MainFrame and Window.ExpandedSize or widget.Size
    local width, height = size.X.Offset, size.Y.Offset
    local anchor = widget.AnchorPoint
    return area, math.max(0, area.X - width), math.max(0, area.Y - height),
        width * anchor.X, height * anchor.Y
end

local function positionOf(widget)
    if not widget then return nil end
    local area, dx, dy, ax, ay = geometry(widget)
    local position = widget.Position
    local left = position.X.Scale * area.X + position.X.Offset - ax
    local top = position.Y.Scale * area.Y + position.Y.Offset - ay
    if widget == Window.MainFrame and Window.Collapsed then
        top = position.Y.Scale * area.Y + position.Y.Offset - 30
    end
    return {
        x = math.clamp(left / math.max(1, dx), 0, 1),
        y = math.clamp(top / math.max(1, dy), 0, 1)
    }
end

local function restorePosition(widget, point)
    if not widget or not point then return end
    local _, dx, dy, ax, ay = geometry(widget)
    widget.Position = UDim2.fromOffset(point.x * dx + ax, point.y * dy + ay)
end

local function captureConfig()
    local values = {}
    for _, entry in ipairs(settings) do
        if entry.kind == "TextBox" then
            values[entry.id] = entry.control.Text
        else
            values[entry.id] = entry.control:Get()
        end
    end
    values.title = Window.TitleText
    return {
        schema = 1,
        values = values,
        window = positionOf(Window.MainFrame),
        launcher = positionOf(Window.MobileButton)
    }
end

local function choicesFor(entry, value)
    if entry.id == "exampleChoice" and table.find(updatedItems, value) then
        return updatedItems
    end
    return entry.options.Items
end

-- Validate the entire record before changing a single control.
local function validateConfig(config)
    assert(config.schema == 1 and type(config.values) == "table")
    for _, entry in ipairs(settings) do
        local value = config.values[entry.id]
        local kind = entry.kind
        if kind == "Toggle" then
            assert(type(value) == "boolean")
        elseif kind == "Slider" then
            assert(type(value) == "number" and value >= entry.options.Min and value <= entry.options.Max)
        elseif kind == "Dropdown" then
            assert(type(value) == "string" and table.find(choicesFor(entry, value), value))
        else
            assert(type(value) == "string")
        end
    end
    for _, name in ipairs({"window", "launcher"}) do
        local point = config[name]
        if point ~= nil then
            assert(type(point) == "table")
            for _, axis in ipairs({"x", "y"}) do
                local value = point[axis]
                assert(type(value) == "number" and value >= 0 and value <= 1)
            end
        end
    end
end

local function applyConfig(config)
    validateConfig(config)
    Window:SetAnimations(config.values.animations)
    for _, entry in ipairs(settings) do
        local control, value = entry.control, config.values[entry.id]
        if entry.kind == "TextBox" then
            control.Text = value
        else
            if entry.id == "exampleChoice" then
                control:Refresh(choicesFor(entry, value))
            end
            control:Set(value, true)
        end
        if entry.options.Callback then entry.options.Callback(value) end
    end
    restorePosition(Window.MainFrame, config.window)
    restorePosition(Window.MobileButton, config.launcher)
end

local function configNotice(message, failed)
    Window:Notify({
        Title = failed and "Storage error" or "Settings",
        Description = message,
        Icon = failed and "Info" or "Check",
        Duration = 4,
    })
end

local function buildConfigManager(tab)
    tab:CreateSection("Configurations")
    if not canManage then
        tab:CreateInfoBox({
            Name = "File storage unavailable",
            Text = "This environment does not provide the local file functions needed to manage JSON files."
        })
    else
        local selector = tab:CreateDropdown({
            Name = "Saved configs",
            Items = {},
            MaxVisible = 4
        })
        local nameBox = tab:CreateTextBox({
            Name = "Config name",
            Default = Storage.DefaultName,
            Placeholder = "New or replacement name"
        })

        -- The active write target changes only after Create, Save or Load.
        -- Browsing the dropdown never redirects pending edits to another profile.
        local active, startup
        local autoSave = false
        local busy, restoring = false, false
        local timer, dirty
        local autoToggle, startupMenu, info
        local OFF = "Off"

        local function updateInfo()
            local mode = autoSave and (active and "On" or "Paused until you load a config") or "Off"
            info.Text = "Active config: " .. (active or "None") .. "\nAuto-save: " .. mode
        end

        local function savePreferences()
            writeJson(preferencesPath, {
                schema = 1,
                autoSave = autoSave,
                startup = startup or "",
            })
        end

        local function refresh(selected)
            local names = listConfigs()
            selector:Refresh(names)
            if selected and table.find(names, selected) then selector:Set(selected, true) end

            -- Prefix choices so even a config named "Off" can be selected.
            local choices = {OFF}
            for _, name in ipairs(names) do
                table.insert(choices, "Load: " .. name)
            end
            startupMenu:Refresh(choices)
            startupMenu:Set(startup and ("Load: " .. startup) or OFF, true)
            updateInfo()
        end

        local function run(operation)
            if busy or Window.Destroyed then return end
            busy = true
            local ok, message = pcall(operation)
            busy = false
            if not ok then
                configNotice("Check file permissions and the JSON contents.", true)
            elseif message then
                configNotice(message)
            end
        end

        local function cancelTimer()
            if timer then
                task.cancel(timer)
                timer = nil
            end
        end

        local function activate(name)
            cancelTimer()
            active, dirty = name, false
            updateInfo()
        end

        local function flush()
            cancelTimer()
            if not dirty or not autoSave or not active then return end
            local path = configPath(active)
            -- Do not silently recreate a missing file or overwrite broken JSON.
            validateConfig(readJson(path))
            local snapshot = captureConfig()
            validateConfig(snapshot)
            dirty = false
            local ok, err = pcall(writeJson, path, snapshot)
            if not ok then
                dirty = true
                error(err, 0)
            end
        end

        -- Debounce slider drags and typing. No frame loop or idle disk writes.
        local function changed()
            if restoring or not autoSave or not active or Window.Destroyed then return end
            dirty = true
            cancelTimer()
            timer = task.delay(Storage.AutoSaveDelay, function()
                timer = nil
                if Window.Destroyed or not dirty then return end
                if busy or Window.drag then
                    changed()
                    return
                end
                run(flush)
            end)
        end

        local function writeSettings(name)
            local snapshot = captureConfig()
            validateConfig(snapshot)
            writeJson(configPath(name), snapshot)
            activate(name)
        end

        local function restore(name)
            local config = readJson(configPath(name))
            validateConfig(config)
            local previous = captureConfig()
            restoring = true
            local applied, err = pcall(applyConfig, config)
            if not applied then pcall(applyConfig, previous) end
            restoring = false
            if not applied then error(err, 0) end
            activate(name)
            selector:Set(name, true)
            nameBox.Text = name
        end

        local function changeStartup(choice)
            if busy then
                startupMenu:Set(startup and ("Load: " .. startup) or OFF, true)
                return
            end
            run(function()
                local previous = startup
                startup = nil
                if choice ~= OFF then startup = choice:sub(7) end
                local ok = pcall(function()
                    if startup then validateConfig(readJson(configPath(startup))) end
                    savePreferences()
                end)
                if not ok then
                    startup = previous
                    startupMenu:Set(startup and ("Load: " .. startup) or OFF, true)
                    return configNotice("Could not set the startup config.", true)
                end
                return startup and ("Will load " .. startup .. " on startup.") or "Auto-load disabled."
            end)
        end

        local function changeAutoSave(enabled)
            if busy then
                autoToggle:Set(autoSave, true)
                return
            end
            run(function()
                if enabled and not active then
                    autoToggle:Set(false, true)
                    return configNotice("Create or load a config before enabling Auto-save.", true)
                end
                local previous = autoSave
                local ok = pcall(function()
                    if not enabled then flush() end
                    autoSave = enabled
                    savePreferences()
                end)
                if not ok then
                    autoSave = previous
                    autoToggle:Set(previous, true)
                    return configNotice("Could not save your preference.", true)
                end
                if enabled then changed() end
                updateInfo()
            end)
        end

        info = tab:CreateInfoBox({Name = "Config status", Text = "No active config"})
        autoToggle = tab:CreateToggle({
            Name = "Auto-save",
            Default = false,
            Callback = changeAutoSave,
        })
        startupMenu = tab:CreateDropdown({
            Name = "Auto-load",
            Items = {OFF},
            Default = OFF,
            MaxVisible = 5,
            Callback = changeStartup,
        })

        local function followName(old, replacement)
            if active == old then activate(replacement) end
            if startup == old then
                startup = replacement
                if not pcall(savePreferences) then
                    configNotice("Could not update the startup preference.", true)
                end
            end
        end

        local function newName()
            local name = cleanName(nameBox.Text)
            if not name then
                configNotice("Use a short name without dots, slashes or reserved file characters.", true)
                return nil
            end
            for _, existing in ipairs(listConfigs()) do
                if existing:lower() == name:lower() then
                    configNotice("That name is already in use.", true)
                    return nil
                end
            end
            if isfile(configPath(name)) then
                configNotice("That file already exists.", true)
                return nil
            end
            return name
        end

        local function selectedName()
            local name = selector:Get()
            if name and isfile(configPath(name)) then return name end
            refresh()
            configNotice("Select a saved config first.", true)
            return nil
        end

        local function createProfile()
            local name = newName()
            if not name then return end
            flush()
            writeSettings(name)
            refresh(name)
            return "Created " .. name .. "."
        end

        local function saveProfile()
            local name = selectedName()
            if not name then return end
            if active ~= name then flush() end
            writeSettings(name)
            return "Saved " .. name .. "."
        end

        local function loadProfile()
            local name = selectedName()
            if not name then return end
            flush()
            restore(name)
            return "Loaded " .. name .. "."
        end

        local function renameProfile()
            local old = selectedName()
            if not old then return end
            local name = newName()
            if not name then return end
            if active == old then flush() end
            local config = readJson(configPath(old))
            validateConfig(config)
            writeJson(configPath(name), config)
            delfile(configPath(old))
            assert(not isfile(configPath(old)))
            followName(old, name)
            refresh(name)
            return "Renamed " .. old .. " to " .. name .. "."
        end

        local function removeProfile()
            local name = selectedName()
            if not name then return end
            confirmStorage("Delete config?", "Permanently remove " .. name .. ".json?", function()
                run(function()
                    delfile(configPath(name))
                    assert(not isfile(configPath(name)))
                    followName(name, nil)
                    refresh()
                    return "Deleted " .. name .. "."
                end)
            end)
        end

        -- Create and Rename use the text field. All other actions use the selection.
        addButton(tab, "Create config", function() run(createProfile) end)
        addButton(tab, "Save selected config", function() run(saveProfile) end)
        addButton(tab, "Load selected config", function() run(loadProfile) end)
        addButton(tab, "Rename selected config", function() run(renameProfile) end)
        addButton(tab, "Refresh config list", function() run(refresh) end)
        addPrimaryButton(tab, "Delete selected config", function() run(removeProfile) end, Color3.fromRGB(180, 45, 60))
        -- Observe only controls registered through setting(). File-management
        -- controls, key entry and notifications are intentionally excluded.
        local watched = setmetatable({}, {__mode = "k"})
        local function watchPosition(widget)
            if not widget or watched[widget] then return end
            watched[widget] = true
            widget:GetPropertyChangedSignal("Position"):Connect(function()
                if not Window.Collapsed then changed() end
            end)
        end

        local function observeControls()
            for _, entry in ipairs(settings) do
                local control = entry.control
                if entry.kind == "TextBox" then
                    control:GetPropertyChangedSignal("Text"):Connect(changed)
                else
                    -- Set also handles programmatic resets. Dropdown refreshes
                    -- can change a selection even when no callback is emitted.
                    local function observe(method)
                        local original = control[method]
                        control[method] = function(self, ...)
                            local before = self:Get()
                            original(self, ...)
                            if before ~= self:Get() then changed() end
                        end
                    end
                    observe("Set")
                    if entry.kind == "Dropdown" then observe("Refresh") end
                end
            end
            watchPosition(Window.MainFrame)
            watchPosition(Window.MobileButton)
            Window:_connect(Window.Root.ChildAdded, function(child)
                if child.Name == "Launcher" then watchPosition(child) end
            end)
            Window:_connect(Window.ScreenGui.Destroying, cancelTimer)
        end

        -- Restore only after every tab has registered its controls.
        initializeProfiles = function()
            local ok = pcall(function()
                ensureFolder()
                if isfile(preferencesPath) then
                    local preferences = readJson(preferencesPath)
                    assert(preferences.schema == 1)
                    autoSave = preferences.autoSave == true
                    startup = cleanName(preferences.startup)
                end
                refresh(startup)
                if startup then
                    if not isfile(configPath(startup)) then
                        startup = nil
                        savePreferences()
                        refresh()
                        configNotice("Startup config was removed. Auto-load is off.", true)
                    else
                        restore(startup)
                        configNotice("Loaded " .. startup .. " on startup.")
                    end
                end
            end)
            if not ok then
                startup = nil
                autoSave = false
                activate(nil)
                pcall(refresh)
                configNotice("Could not load startup settings. Using defaults.", true)
            end
            autoToggle:Set(autoSave, true)
            updateInfo()
            observeControls()
        end

        flushBeforeExit = function()
            if busy then
                configNotice("A file operation is still in progress. Try again.", true)
                return false
            end
            if not pcall(flush) then
                cancelTimer()
                autoSave = false
                autoToggle:Set(false, true)
                updateInfo()
                configNotice("Auto-save paused. Save a new config or confirm exit again to discard changes.", true)
                return false
            end
            return true
        end
    end

    tab:CreateSection("Saved Premium key")
    if canStore then
        tab:CreateInfoBox({
            Name = "Local sign-in",
            Text = "Your key is stored separately in plain text on this device. Forget it to enter a key next time."
        })
        addButton(tab, "Forget saved key", function()
            confirmStorage("Forget saved key?", "Your current session will stay open. Next time you can choose a plan again.", function()
                local ok = pcall(forgetKey)
                configNotice(ok and "Saved key removed." or "Could not remove the key.", not ok)
            end, "Forget")
        end)
    else
        tab:CreateInfoBox({Name = "Manual sign-in", Text = "This environment cannot save keys locally."})
    end
end

local function buildHome(Home, AreumUI)
    Home:CreateSection("Welcome")

    Home:CreateInfoBox({
        Name = "Areum Hub",
        Text = "Welcome to Areum Hub Community! "
            .. "Explore tabs and add fun to your gameplay. "
    })

    local Status = Home:CreateInfoBox({
        Name = "Loader Info",
        Text = libraryInfo(AreumUI)
    })

    Home:CreateSection("Navigation")

    local function goTo(tabName)
        return function()
            Window:SelectTab(tabName)
        end
    end

    addButton(Home, "View Autofarm Settings", goTo("Autofarm"))
    addButton(Home, "View Player Settings", goTo("Components"))
    addButton(Home, "Customize UI Appearance", goTo("Appearance"))
    addPrimaryButton(Home, "Open Settings", goTo("Settings"))
    return Status
end

-------------------------------------------------------------------------------------------------------------------------------------------------------

local function buildAutofarm(Autofarm)

    Autofarm:CreateInfoBox({
        Name = "Autofarm Tab",
        Text = "Welcome to the Autofarm Tab!"
            .. "Set-up your autofarm configuration and enjoy the benefits of automated farming. "
            .. "You can also enable AFK Farm Mode for better performance. "
            .. "Please note that some features may be disabled for non-premium users. "
            .. "Trades are automaticly declined on AFK Farm Mode."
    })

     local Autofarm_AFK = setting(Autofarm, "afk_mode", "Toggle", {
        Name = "AFK-Farm Mode",
        Default = false,
        Callback = function(Value)
            
        end
    })

    Autofarm:CreateSection("Autofarm Methods")

    local Auto_farm_process = setting(Autofarm, "autofarm_process", "Toggle", {
        Name = "Autofarm Coins",
        Default = false,
        Callback = function(Value)
            
        end
    })

    local Auto_farm_event_currency_process = setting(Autofarm, "autofarm_event_currency_process", "Toggle", {
        Name = "Autofarm Event Currency [DISABLED] ",
        Default = true,
        Callback = function(Value)
            
        end
    })

    Autofarm:CreateSection("Autofarm Configuration")

    local MaxCoins = 40
    if game.Players.LocalPlayer:GetAttribute("Elite") == true then
        MaxCoins = 50
    end

    local FarmCoinAmount = setting(Autofarm, "intensity", "Slider", {
        Name = "Farm Coin Amount",
        Min = 0,
        Max = MaxCoins,
        Default = 20,
        Step = 1,
        Suffix = " Coins",
        Callback = function(Value)
            
        end
    })

    local AutofarmMode = setting(Autofarm, "autofarm_mode", "Dropdown", {
        Name = "Autofarm Mode",
        Items = {
            "Walk to Coins",
            "Teleport to Coins"
        },

        Default = "Teleport to Coins",
        Callback = function(Value)
            
        end
    })

    local AutofarmModePremium = setting(Autofarm, "autofarm_mode_premium", "Dropdown", {
        Name = "Autofarm Mode Plus ⭐",
        Items = {
            "Tween to Coins",
            "Hidden Tween to Coins",
        },

        Default = "Hidden Tween to Coins",
        Callback = function(Value)
            
        end
    })

    Autofarm:CreateInfoBox({
        Name = "Autofarm Warning",
        Text = "WARNING: Using high speed rate may result kick!"
            .. "Using Teleport Speed Rate above 1.7x may result kick"
            .. "Using Tween Speed above 2x may result kick"
    })

    local TeleportSpeedRate = setting(Autofarm, "teleport_speed_rate", "Slider", {
        Name = "Teleport Speed Rate",
        Min = 0.5,
        Max = 2,
        Default = 1,
        Step = 0.1,
        Suffix = "x",
        Callback = function(Value)
            
        end
    })

    local TweenSpeed = setting(Autofarm, "tween_speed", "Slider", {
        Name = "Tween Speed",
        Min = 0.5,
        Max = 3,
        Default = 1,
        Step = 0.1,
        Suffix = "x",
        Callback = function(Value)
            
        end
    })

    Autofarm:CreateSection("XP Farming Configuration")

    local Reset_On_Finish = setting(Autofarm, "reset_on_finish", "Toggle", {
        Name = "Reset when Finished",
        Default = false,
        Callback = function(Value)
            
        end
    })

    local Fling_Murder_On_Finish = setting(Autofarm, "fling_murder_on_finish", "Toggle", {
        Name = "Fling Murder when Finished ⭐",
        Default = false,
        Callback = function(Value)
            
        end
    })

    local Shoot_Murder_On_Finish = setting(Autofarm, "shoot_murder_on_finish", "Toggle", {
        Name = "Shoot Murder when Finished [SHERIFF-ONLY] ⭐",
        Default = false,
        Callback = function(Value)
            
        end
    })

    local Kill_All_On_Finish = setting(Autofarm, "kill_all_on_finish", "Toggle", {
        Name = "Kill All when Finished [MURDER-ONLY] ⭐",
        Default = false,
        Callback = function(Value)
            
        end
    })

end


local function playerList()
    local list = {}

    for _, player in pairs(game:GetService("Players"):GetChildren()) do
        if game:GetService("Players").LocalPlayer.Name ~= player.Name then
            table.insert(list, `{player.DisplayName} | @{player.Name}`)
        end
    end

    table.insert(list, "None")

    return list
end

local function buildGeneral(General)

    General:CreateSection("Game Methods | Player Specific")

    local SelectPlayer = setting(General, "selected_player", "Dropdown", {
        Name = "Selected Player",
        Items = playerList(),

        Default = "None",
        Callback = function(Value)
            
        end
    })

    addButton(General, "Fling Player", function()
        
    end)

    addButton(General, "Kill Player [MURDER-ONLY]", function()
        
    end)

    addButton(General, "Shoot Player [SHERIFF-ONLY]", function()
        
    end)

    local Spawnkill_Player = setting(General, "spawnkill_player", "Toggle", {
        Name = "Spawnkill Player",
        Default = false,
        Callback = function(Value)
            
        end
    })

    General:CreateSection("Game Methods | All Players")

    addButton(General, "Fling Everyone", function()
        
    end)

    addButton(General, "Kill Everyone [MURDER-ONLY]", function()
        
    end)

    General:CreateSection("Game Methods | Roles")

    local Fling_Role_List = setting(General, "fling_role", "Dropdown", {
        Name = "Fling Role",
        Items = {"None", "Murder", "Sheriff", "Innocents"},

        Default = "None",
        Callback = function(Value)
            
        end
    })

    local Kill_Role_List = setting(General, "kill_role", "Dropdown", {
        Name = "Kill Role",
        Items = {"None", "Sheriff", "Innocents"},

        Default = "None",
        Callback = function(Value)
            
        end
    })


    addButton(General, "Fling Role", function()
        
    end)

    addButton(General, "Kill Role", function()
        
    end)

    General:CreateSection("Sheriff | Configuration")

    addButton(General, "Shoot Murder", function()
        
    end)

    addButton(General, "Silent Shoot Murder", function()
        
    end)

    addButton(General, "Collect Gun", function()
        
    end)

    local Silent_Aim = setting(General, "silent_aim", "Toggle", {
        Name = "Silent Aim",
        Default = false,
        Callback = function(Value)
            
        end
    })

    local Auto_Collect_Gun = setting(General, "auto_collect_gun", "Toggle", {
        Name = "Auto Collect Gun ⭐",
        Default = false,
        Callback = function(Value)
            
        end
    })

end

-- Keep the Home summary synchronized with changes made on Appearance.
local function buildAppearance(Appearance, AreumUI, Home, Status)
    Appearance:CreateSection("Theme")

    local backgroundInput

    setting(Appearance, "theme", "Dropdown", {
        Name = "Theme",
        Items = Window:GetThemes(),
        Default = Window:GetTheme(),
        Callback = function(name)
            local hadOverride = Window.CustomBackground ~= ""
            if not Window:SetTheme(name) then
                return
            end

            -- The base library preserves custom artwork. This demo switches the full preset.
            if hadOverride then
                Window:ResetBackground()
            end
            backgroundInput.Text = ""

            Status.Text = libraryInfo(AreumUI)
        end
    })

    setting(Appearance, "snow", "Toggle", {
        Name = "Snowfall on Xmas",
        Default = Window.SnowEnabled,
        Callback = function(enabled)
            Window:SetSnowEnabled(enabled)
        end
    })

    Appearance:CreateSection("Background")

    backgroundInput = setting(Appearance, "background", "TextBox", {
        Name = "Custom image",
        Placeholder = "Enter asset ID...",
        Callback = function(text)
            Window:UpdateBackground(text)
        end
    })

    local transparency = setting(Appearance, "transparency", "Slider", {
        Name = "Background transparency",
        Min = 0,
        Max = 100,
        Default = math.round(Window.BackgroundTransparency * 100),
        Step = 1,
        Suffix = "%",
        Callback = function(value)
            Window:SetBackgroundTransparency(value / 100)
        end
    })

    addButton(Appearance, "Restore theme background", function()
        backgroundInput.Text = ""
        Window:ResetBackground()
        transparency:Set(65)
    end)

    Appearance:CreateSection("Window and navigation")

    setting(Appearance, "title", "TextBox", {
        Name = "Window title",
        Default = Window.TitleText,
        Placeholder = "Enter title...",
        Callback = function(text)
            if text ~= "" then
                Window:SetTitle(text)
            end
        end
    })

    setting(Appearance, "animations", "Toggle", {
        Name = "Smooth animations",
        Default = Window.Animations,
        Callback = function(enabled)
            Window:SetAnimations(enabled)
        end
    })

    local floating
    floating = setting(Appearance, "floating", "Toggle", {
        Name = "Mobile Button",
        Default = Window.MobileButton ~= nil,
        Callback = function(Value)
            if Value then
                if Window.MobileButton then
                    Window.MobileButton.Visible = true
                else
                    Window:CreateMobileButton({
                        Text = "A",

                        Size = 50,
                        Radius = 13,

                        Draggable = true
                    })
                end
            elseif Window.MobileButton then
                if game:GetService("UserInputService").KeyboardEnabled then
                    Window.MobileButton.Visible = false
                else
                    floating:Set(true, true)
                    warn("[AreumUI] Floating button retained for touch access.")
                end
            end
        end
    })
end

local function buildSettings(Settings)
    buildConfigManager(Settings)
    Settings:CreateSection("Keyboard")

    setting(Settings, "hotkey", "Dropdown", {
        Name = "Toggle Key",
        Items = {
            "LeftControl",
            "RightControl",
            "LeftAlt",
            "RightAlt",
            "Insert",
            "Home"
        },

        Default = "LeftControl",
        Callback = function(Value)
            Window.ToggleKey = Enum.KeyCode[Value]

            print("[AreumUI] Toggle key:", Value)
        end
    })


    Settings:CreateInfoBox({
        Name = "Interface Controls",
        Text = "Use the selected toggle key or mobile button to reopen a hidden window. "
            .. "Ending a session requires running the loader again."
    })

    addPrimaryButton(Settings, "Unload Interface", function()
        Window:RequestUnload()
    end, Color3.fromRGB(180, 45, 60))
end

-- Startup sequence
-- ------------------------------------------------------------------------

local function buildInterface(AreumUI)
    stage("Interface", "Creating window")
    createWindow(AreumUI)

    stage("Interface", "Building navigation")
    local Home = Window:CreateTab("Home", "Home")
    local Autofarm = Window:CreateTab("Autofarm", "Grid")
    local General = Window:CreateTab("General", "Code")
    local Appearance = Window:CreateTab("Appearance", "Sun")
    local Settings = Window:CreateTab("Settings", "Settings")

    stage("Interface", "Preparing controls")
    local status = buildHome(Home, AreumUI)
    buildAutofarm(Autofarm)
    buildGeneral(General)

    stage("Interface", "Applying appearance")
    buildAppearance(Appearance, AreumUI, Home, status)

    stage("Interface", "Connecting shortcuts")
    buildSettings(Settings)
    return AreumUI.Version
end

local function start()
    if not pcall(prepareStorage) then
        keyWarning = "Could not prepare Areum-Hub storage. Check local file permissions."
    end
    if not authorize() then return nil end

    local libraries = {}
    for _, entry in ipairs(libraryList) do
        libraries[entry.name] = loadLibrary(entry, stage)
    end
    return buildInterface(libraries["Areum UI"])
end

-- A startup failure must clean up immediately, without a confirmation prompt.
local success, result = pcall(start)
if not success then
    warn("[AreumUI] " .. currentStage .. " failed: " .. tostring(result))
    if Window then
        pcall(function() Window:Destroy() end)
    end
    splash:finish(false, total)
    error(result, 0)
end

if result == nil then
    splash:finish(nil, total)
    return
end

splash:finish(true, total)
Window.ScreenGui.Enabled = true
if initializeProfiles then
    -- Allow Roblox to measure the enabled GUI before restoring drag positions.
    task.wait()
    initializeProfiles()
end
Window:Open()

-- A single welcome notification also demonstrates the API on startup.
Window:Notify({
    Title = "Areum Hub is ready",
    Description = activePlan .. " plan is active.",
    Icon = "Check",
    Duration = 4,
})

if keyWarning then configNotice(keyWarning, true) end
print("[AreumUI] Loaded version", result)
