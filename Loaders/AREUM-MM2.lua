-- Areum Hub | MM2 UI test loader
-- Runtime: _G.AreumMM2.Parameters, .Actions, .SelectedUserId, .Tick and .Running
-- Local interface, movement, collision protection and visual effects.

-- Stop before creating UI, accessing storage or requesting any remote modules.
if game.PlaceId ~= 142823291 and game.PlaceId ~= 80469437126309 then
    return
end

-- Add further dependencies in initialization order. Each must return a table.
local LOADER_VERSION = 210.2
local releaseRoot = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/"
local libraryList = {
    {
        name = "Areum UI",
        url = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Libraries/AREUM-GUI-LIBRARY.lua",
        version = "417"
    }
}

-- Defer UI version warnings until the window can display them.
local uiVersionWarning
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

    if entry.name == "Areum UI" and entry.version and tostring(library.Version) ~= tostring(entry.version) then
        uiVersionWarning = string.format("Expected UI version %s, loaded %s. Some controls may behave differently.",
            entry.version, tostring(library.Version or "unknown"))
    elseif entry.name ~= "Areum UI" and entry.version and library.Version ~= entry.version then
        fail("Expected library version " .. entry.version .. ", received " .. tostring(library.Version) .. ".")
    end

    return library
end

local function loadAccess(stage)
    local root = releaseRoot
    local auth = loadLibrary({name = "Areum Auth", url = root .. "AREUM-AUTH.lua", version = "owner-3"}, stage)
    local data = loadLibrary({name = "Areum Data", url = root .. "AREUM-DATA.lua"}, stage)
    return auth, data
end

-- Loader-only storage. Change these names here, without editing the UI module.
-- One flat directory. Account prefixes keep saved keys and profiles separate.
local Storage = {
    Root = "Areum-Hub",
    KeyFile = "premium-key.json",
    PreferencesFile = "mm2.preferences.json",
    AutoSaveDelay = 1, -- Seconds after the last edit.
    DefaultName = "MM2_Config",
}

local json = game:GetService("HttpService")
local account = tostring(game:GetService("Players").LocalPlayer.UserId)
local accountPrefix = Storage.Root .. "/" .. account .. "."
local profilePrefix = account .. ".mm2.config."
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

local function saveSignIn(remember, plan, key)
    if not canStore then return end
    if not remember then
        if not pcall(forgetKey) then keyWarning = "Could not clear the previous sign-in." end
        return
    end
    local record = {userId = account}
    if plan == "Free" then record.free = true else record.key = key end
    if not pcall(writeJson, keyPath, record) then keyWarning = "Could not save your sign-in." end
end

-- A cache miss or revoked key must not cost a manual attempt. Check a fresh
-- session against the current data, never a saved plan or access flag.
local function hasPremium(plan)
    return plan == "Premium" or plan == "Admin" or plan == "Developer"
end

local function resumePlan(auth, data)
    if not canStore then return false end
    local ok, valid = pcall(function()
        if not isfile(keyPath) then return false end
        local saved = readJson(keyPath)
        if saved.userId == account and saved.free == true then
            local result = auth.new(data):UseFree()
            return result.status == "accepted" and "Free"
        end
        if saved.userId == account and type(saved.key) == "string" then
            local result = auth.new(data):CheckKey(saved.key)
            if result.status == "accepted" and hasPremium(result.plan) then
                return result.plan
            end
        end
        forgetKey()
        return false
    end)
    if not ok then keyWarning = "Saved key unavailable. Redeem it again." end
    return ok and valid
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

-- The Access key is shared, but MM2 profiles and preferences are independent.
local function prepareStorage()
    if type(isfolder) == "function" and type(makefolder) == "function" then
        ensureFolder()
    end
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
local authSession, accessModule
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
        blocked and full or half, "202020", "E2E2E2")

    -- A restricted session never creates either entry point.
    if not blocked then
        buttons.enter = createAction(drawer, "Enter", dim(0.5, 5, 1, -62),
            half, "F5F5F5", "080808")
        buttons.free = createAction(drawer, "Continue with Free", dim(0, 20, 1, -114),
            full, "141414", "F2F2F2")
    end
    for _, button in pairs(buttons) do
        button.ZIndex = 4
        button.Font = Enum.Font.GothamBold
        if button ~= buttons.enter then
            make("UIStroke", button, {ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                Color = Color3.fromHex("383838"), Thickness = 1})
        end
    end
    return buttons
end

-- The modal belongs to the current ScreenGui, so replacing the GUI also removes it.
-- The same modal confirms session exits and removal of saved files.
local popupSurface
local function confirmExit(gui, onConfirm, onCancel, motion, prompt)
    prompt = prompt or {}
    if gui:FindFirstChild("ConfirmExit") then return end

    local overlay = make("TextButton", gui, {
        Name = "ConfirmExit",
        Size = UDim2.fromScale(1, 1),
        ZIndex = 200,
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Color3.fromHex("000000"),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Selectable = false,
        Active = true,
    })

    local card = popupSurface(overlay, 410, 222, motion, false)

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

    message(prompt.title or "End this session?", 21, 32, 21, "FFFFFF", Enum.Font.GothamBold)
    message(prompt.description or "Areum Hub will close. Run the loader again to start a new session.",
        62, 82, 15, "CECECE", Enum.Font.Gotham)

    local half = dim(0.5, -25, 0, 44)
    local cancel = createAction(card, "Cancel", dim(0, 20, 1, -64), half, "232323", "FAFAFA")
    local confirm = createAction(card, prompt.action or "End session", dim(0.5, 5, 1, -64), half, "F5F5F5", "080808")

    if motion then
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

local HUB_LOGO_ID = "140349655732806"

-- Render the decal thumbnail immediately while the direct artwork loads.
local function createHubLogo(parent, position, size)
    local logo = make("ImageLabel", parent, {
        Name = "AreumLogo",
        Position = position,
        Size = px(size, size),
        Image = "rbxthumb://type=Asset&id=" .. HUB_LOGO_ID .. "&w=150&h=150",
        ImageTransparency = 0,
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 5,
    })
    local artwork = make("ImageLabel", logo, {
        Name = "Decal",
        Size = UDim2.fromScale(1, 1),
        Image = "rbxassetid://" .. HUB_LOGO_ID,
        ImageTransparency = 0,
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 6,
    })
    for _, image in ipairs({logo, artwork}) do
        make("UICorner", image, {CornerRadius = UDim.new(0.15, 0)})
    end
    return logo
end

-- Leave room on all four sides for the stroke, including inside CanvasGroups.
local function cosmoSurface(parent)
    local surface = panel(parent, px(3, 3), dim(1, -6, 1, -6), "060606", 16)
    make("UIStroke", surface, {Color = Color3.fromHex("454545"), Thickness = 1})
    return surface
end

local function createConstellation()
    local center, white = Vector2.new(0.5, 0.5), Color3.fromHex("FFFFFF")
    -- Fixed constellation topology keeps the per-frame work bounded.
    local nodes, edges = {}, {}
    local rng = Random.new(1428)
    local function constellation(surface, cols, rows, left, width, height)
        local field = make("Frame", surface, {
            Name = "CosmoNetwork", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true, ZIndex = 1,
        })
        for row = 1, rows do
            for col = 1, cols do
                local index = #nodes + 1
                local size = rng:NextInteger(2, 4)
                local dot = panel(field, px(0, 0), px(size, size), "FFFFFF", 4)
                dot.AnchorPoint, dot.ZIndex = center, 2
                local node = {
                    dot = dot, phase = rng:NextNumber(0, math.pi * 2),
                    x = left + (col - 0.5 + rng:NextNumber(-0.25, 0.25)) * width / cols,
                    y = (row - 0.5 + rng:NextNumber(-0.24, 0.24)) * height / rows,
                    opacity = 0.08 + 0.55 * (col / cols) ^ 2,
                }
                nodes[index] = node
                local function link(other)
                    local line = make("Frame", field, {
                        AnchorPoint = center, BorderSizePixel = 0, BackgroundColor3 = white,
                    })
                    table.insert(edges, {a = node, b = nodes[other], line = line})
                end
                if col > 1 then link(index - 1) end
                if row > 1 then link(index - cols) end
                if row > 1 and col > 1 and rng:NextNumber() < 0.6 then link(index - cols - 1) end
            end
        end
    end
    local function draw(t)
        for _, n in ipairs(nodes) do
            local angle = n.phase + t * 0.38
            n.px, n.py = n.x + 10 * math.cos(angle), n.y + 7 * math.sin(angle * 1.3)
            n.dot.Position = px(n.px, n.py)
            n.dot.BackgroundTransparency = 1 - n.opacity * (0.8 + 0.2 * math.sin(angle * 2))
        end
        for _, edge in ipairs(edges) do
            local a, b, line = edge.a, edge.b, edge.line
            local dx, dy = b.px - a.px, b.py - a.py
            local length = math.sqrt(dx * dx + dy * dy)
            line.Position = px(a.px + dx / 2, a.py + dy / 2)
            line.Size = px(length, 1)
            line.Rotation = math.deg(math.atan2(dy, dx))
            line.BackgroundTransparency = 1 - a.opacity * 0.55 * math.max(0, 1 - length / 112)
        end
    end
    return constellation, draw
end

popupSurface = function(parent, width, height, motion, corner)
    local target = corner and dim(1, -13, 1, -13) or dim(0.5, 0, 0.5, 0)
    local group = make("CanvasGroup", parent, {
        Name = corner and "LoaderUpdate" or "Confirmation",
        Position = motion and target + px(0, 10) or target, Size = px(width, height),
        AnchorPoint = corner and Vector2.new(1, 1) or Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1, GroupTransparency = motion and 1 or 0,
        ZIndex = corner and 150 or 2,
    })
    local scale = make("UIScale", group, {})
    local function fit()
        local area = parent.AbsoluteSize
        scale.Scale = math.max(0.1, math.min(1, (area.X - 26) / width, (area.Y - 26) / height))
    end
    fit()
    local resize = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local surface = cosmoSurface(group)
    surface.Active = true
    local populate, draw = createConstellation()
    populate(surface, 5, 3, 80, width - 88, height - 8)
    draw(0)
    local render
    if motion then
        animate(group, 0.24, {Position = target, GroupTransparency = 0})
        local elapsed, pending = 0, 0
        render = game:GetService("RunService").PreRender:Connect(function(dt)
            pending += dt
            if pending < 1 / 30 then return end
            elapsed += pending
            pending = 0
            draw(elapsed)
        end)
    end
    group.Destroying:Once(function()
        resize:Disconnect()
        if render then render:Disconnect() end
    end)
    return surface, group
end

local function lengthOf(value)
    local count = 0
    for _ in utf8.graphemes(value) do count += 1 end
    return count
end

-- Shared by the startup ban check and the in-session lock screen.
local function banPopup(parent, ban, close)
    local center = Vector2.new(0.5, 0.5)
    local white = Color3.fromHex("FFFFFF")
    local stack = make("Frame", parent, {
        Name = "Termination", AnchorPoint = center, Position = dim(0.5, 0, 0.5, 0),
        Size = px(436, 416), BackgroundTransparency = 1, ZIndex = 500,
    })
    local scale = make("UIScale", stack, {})
    local function fit()
        local area = parent.AbsoluteSize
        scale.Scale = math.max(0.1, math.min(1, area.X / 464, area.Y / 444))
    end
    fit()
    local resize = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local function plate(name, y, height)
        local group = make("CanvasGroup", stack, {
            Name = name, Position = px(0, y + 16), Size = px(436, height),
            BackgroundTransparency = 1, GroupTransparency = 1,
        })
        local surface = cosmoSurface(group)

        return group, surface
    end
    local top, header = plate("Brand", 0, 70)
    local bottom, card = plate("Restriction", 82, 334)
    local function label(owner, value, x, y, width, height, size, font, color)
        return make("TextLabel", owner, {
            Position = px(x, y), Size = px(width, height), Text = value, TextSize = size,
            TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex(color),
            BackgroundTransparency = 1, Font = font, ZIndex = 3,
        })
    end
    createHubLogo(header, px(22, 16), 36)
    label(header, "Areum Hub", 71, 0, 300, 68, 21, Enum.Font.GothamBold, "FFFFFF")
    label(card, "Terminated", 24, 21, 380, 46, 34, Enum.Font.GothamBold, "FFFFFF")
    local reason = tostring(ban.Reason or ""):match("^%s*(.-)%s*$")
    if reason == "" then reason = "No reason given." end
    local duration = ban.UnbanDate and ("Until " .. formatDate(ban.UnbanDate)
        .. os.date(" at %H:%M UTC", ban.UnbanDate)) or "Permanent"
    local body = make("ScrollingFrame", card, {
        Position = px(25, 82), Size = px(384, 74), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = px(0, 0), ZIndex = 3,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    })
    local message = label(body, reason, 0, 0, 376, 0, 17, Enum.Font.GothamMedium, "EEEEEE")
    message.AutomaticSize, message.TextWrapped = Enum.AutomaticSize.Y, true
    local expiry = label(card, duration, 25, 163, 384, 28, 14, Enum.Font.GothamMedium, "BEBEBE")
    message.MaxVisibleGraphemes, expiry.MaxVisibleGraphemes = 0, 0
    local appeal = label(card, ban.Appeal or "You can appeal this ban on the Areum Hub Discord server.",
        25, 193, 384, 58, 14, Enum.Font.GothamMedium, "D4D4D4")
    appeal.TextWrapped = true
    local okay = createAction(card, "Okay", px(24, 266), px(386, 44), "F3F3F3", "090909")
    okay.ZIndex, okay.TextSize, okay.Font = 4, 15, Enum.Font.GothamBold
    okay.TextXAlignment = Enum.TextXAlignment.Left
    make("UIPadding", okay, {PaddingLeft = UDim.new(0, 16)})

    local constellation, draw = createConstellation()
    constellation(header, 5, 2, 185, 246, 68)
    constellation(card, 7, 5, 0, 434, 332)
    local reasonLength, durationLength = lengthOf(reason), lengthOf(duration)
    local reasonTime = math.clamp(reasonLength / 38, 0.35, 2.4)
    local elapsed, pending, revealed = 0, 0, false
    draw(0)
    animate(top, 0.36, {GroupTransparency = 0, Position = px(0, 0)})
    animate(bottom, 0.5, {GroupTransparency = 0, Position = px(0, 82)})
    local render = game:GetService("RunService").PreRender:Connect(function(dt)
        pending += dt
        if pending < 1 / 30 then return end
        elapsed += pending
        pending = 0
        draw(elapsed)
        if revealed then return end
        local progress = math.clamp((elapsed - 0.25) / reasonTime, 0, 1)
        message.MaxVisibleGraphemes = math.floor(progress * reasonLength)
        local typed = math.max(0, math.floor((elapsed - 0.35 - reasonTime) * 38))
        expiry.MaxVisibleGraphemes = math.min(typed, durationLength)
        revealed = typed >= durationLength
    end)
    local function cleanup()
        render:Disconnect()
        resize:Disconnect()
    end
    stack.Destroying:Once(cleanup)
    okay.Activated:Once(function()
        cleanup()
        close()
    end)
end

local function createSplash()
    local parent = playerGui

    local gui = make("ScreenGui", parent, {
        Name = "AreumStartup", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 10000000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    })
    local shade = make("Frame", gui, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(2, 2), BackgroundColor3 = Color3.fromHex("000000"),
        BackgroundTransparency = 1, BorderSizePixel = 0, Active = true
    })
    -- Only the dimmer is oversized. The cards use the actual screen bounds.
    local viewport = make("Frame", gui, {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2
    })
    local stack = make("Frame", viewport, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = px(436, 154), BackgroundTransparency = 1
    })
    local groupScale = make("UIScale", stack, {})
    local extra = 0
    local function fit()
        local area = viewport.AbsoluteSize
        groupScale.Scale = math.max(0.1, math.min(1, area.X / 464, area.Y / (182 + extra)))
        animate(stack, 0.3, {Position = dim(0.5, 0, 0.5, -extra * groupScale.Scale / 2)})
    end
    viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    fit()
    local card = make("CanvasGroup", stack, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = dim(0.5, 0, 0.5, 10),
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1
    })
    local surface = cosmoSurface(card)
    local constellation, drawHeader = createConstellation()
    constellation(surface, 7, 3, 0, 429, 147)
    local drawDrawer
    local writing = {}
    local function typeIn(label, delay, duration)
        label.MaxVisibleGraphemes = 0
        writing[label] = {time = -delay, duration = duration, count = lengthOf(label.Text)}
    end
    local elapsed, pendingFrame = 0, 0
    local render = game:GetService("RunService").PreRender:Connect(function(dt)
        pendingFrame += dt
        if pendingFrame < 1 / 30 or not stack.Visible then return end
        elapsed += pendingFrame
        drawHeader(elapsed)
        if drawDrawer then drawDrawer(elapsed) end
        for label, item in pairs(writing) do
            item.time += pendingFrame
            if not label.Parent or item.time >= item.duration then
                writing[label] = nil
                if label.Parent then label.MaxVisibleGraphemes = -1 end
            elseif item.time >= 0 then
                label.MaxVisibleGraphemes = math.floor(item.count * item.time / item.duration)
            end
        end
        pendingFrame = 0
    end)
    gui.Destroying:Once(function() render:Disconnect() end)

    local function text(value, x, y, width, size, color)
        return make("TextLabel", card, {
            Position = px(x, y), Size = dim(1, -width, 0, 26),
            BackgroundTransparency = 1, Text = value, TextSize = size,
            TextColor3 = Color3.fromHex(color), Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        })
    end

    -- Stagger the start once so all three bars keep the same rhythm.
    createHubLogo(card, px(24, 23), 42)
    local mark = panel(card, dim(1, -66, 0, 23), px(42, 42), "181818", 13)
    local pulses = {}
    local pulseInfo = TweenInfo.new(0.54, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    for index = 1, 3 do
        local bar = panel(mark, dim(0, 13 + (index - 1) * 8, 0.5, 0), px(3, 8), "FFFFFF", 4)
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
    local brand = text("Areum Hub", 80, 19, 156, 22, "FFFFFF")
    brand.Font = Enum.Font.GothamBold
    typeIn(brand, 0.08, 0.36)
    local subtitle = text("Starting up", 80, 43, 156, 12, "BEBEBE")
    local status = text("Preparing libraries", 24, 84, 105, 13, "EEEEEE")
    local count = text("", 24, 84, 48, 12, "C8C8C8")
    count.TextXAlignment = Enum.TextXAlignment.Right
    local track = panel(card, px(24, 117), dim(1, -48, 0, 5), "303030", 4)
    local fill = panel(track, px(0, 0), dim(0, 0, 1, 0), "F6F6F6", 4)

    animate(shade, 0.32, {BackgroundTransparency = 0.19})
    animate(card, 0.36, {GroupTransparency = 0, Position = dim(0.5, 0, 0.5, 0)})

    local splash = {}
    function splash:update(stage, detail, completed, total)
        subtitle.Text = stage
        status.Text = detail
        count.Text = string.format("%d / %d", completed, total)
        animate(fill, 0.25, {Size = dim(completed / total, 0, 1, 0)})
    end

    -- Both panels use a shared scale and an inset outline.
    function splash:requestKey(state)
        local ban = state.ban
        if ban then
            stack.Visible = false
            local acknowledged = Instance.new("BindableEvent")
            banPopup(viewport, ban, function() acknowledged:Fire() end)
            acknowledged.Event:Wait()
            acknowledged:Destroy()
            return "cancel"
        end
        local blocked = state.status == "terminated"
        local height = blocked and 256 or (canStore and 340 or 274)
        extra = height + 10
        fit()

        local clip = make("CanvasGroup", stack, {
            Name = "AccessPanel", Position = px(0, 180), Size = px(436, height),
            BackgroundTransparency = 1, GroupTransparency = 1
        })
        local drawer = cosmoSurface(clip)
        local populate, draw = createConstellation()
        populate(drawer, 7, 5, 0, 429, height - 7)
        drawDrawer = draw
        local function caption(value, y)
            return make("TextLabel", drawer, {
                Position = px(20, y), Size = dim(1, -40, 0, 22),
                Text = value, BackgroundTransparency = 1, ZIndex = 3,
                Font = Enum.Font.GothamMedium, TextSize = 14,
                TextColor3 = Color3.fromHex("FFFFFF"), TextXAlignment = Enum.TextXAlignment.Left
            })
        end
        local heading = caption(blocked and "Terminated" or "Access key", 18)
        heading.Font, heading.TextSize = Enum.Font.GothamBold, 23
        heading.Size = dim(1, -40, 0, 30)
        typeIn(heading, 0.12, 0.32)
        local input = make("TextBox", drawer, {
            Name = "Key", Position = px(20, 61), Size = dim(1, -40, 0, 46),
            BackgroundColor3 = Color3.fromHex("141414"), BorderSizePixel = 0, ZIndex = 3, Visible = not blocked,
            ClearTextOnFocus = false, TextEditable = not blocked, Active = not blocked,
            Text = "", PlaceholderText = blocked and "Terminated" or "Enter your key",
            TextColor3 = Color3.fromHex("FFFFFF"), PlaceholderColor3 = Color3.fromHex("A3A3A3"),
            Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
            ClipsDescendants = true, MultiLine = false
        })
        make("UICorner", input, {CornerRadius = UDim.new(0, 9)})
        make("UIPadding", input, {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
        local border = make("UIStroke", input, {
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromHex("484848")
        })
        input.Focused:Connect(function()
            animate(border, 0.16, {Color = Color3.fromHex("EEEEEE")})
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
                Position = px(20, 64), Size = dim(1, -40, 0, height - 150), ZIndex = 3,
                BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y
            })
            local notice = "This key is assigned to another Roblox account. "
                .. "Your session has ended. Reload the script to continue."
            local explanation = make("TextLabel", message, {
                Size = dim(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                Text = notice, TextWrapped = true, TextColor3 = errorColor,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
                Font = Enum.Font.GothamMedium, TextSize = 16, BackgroundTransparency = 1
            })
            typeIn(explanation, 0.36, 1.4)
        else
            local enter, free = buttons.enter, buttons.free
            local remember, pending = canStore, false
            if canStore then
                local labelWidth = game:GetService("TextService"):GetTextSize(
                    "Remember Me", 14, Enum.Font.GothamMedium, Vector2.new(390, 34)).X
                local toggle = make("TextButton", drawer, {
                    Name = "RememberMe", Position = px(20, 140), Size = px(labelWidth + 32, 34),
                    Text = "Remember Me", Font = Enum.Font.GothamMedium, TextSize = 14,
                    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("F4F4F4"),
                    BackgroundTransparency = 1, ZIndex = 4,
                })
                local box = panel(toggle, px(labelWidth + 10, 7), px(20, 20), "F5F5F5", 6)
                make("UIStroke", box, {Color = Color3.fromHex("777777"), Thickness = 1})
                local check = make("TextLabel", box, {
                    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                    Text = "✓", Font = Enum.Font.GothamBold, TextSize = 16,
                    TextColor3 = Color3.fromHex("090909"), TextTransparency = 0,
                })
                toggle.Activated:Connect(function()
                    if pending or resolved or confirming then return end
                    remember = not remember
                    animate(box, 0.15, {BackgroundColor3 = Color3.fromHex(remember and "F5F5F5" or "141414")})
                    animate(check, 0.15, {TextTransparency = remember and 0 or 1})
                end)
                local note = caption("Saves your Free choice or a plain-text key on this device.", 171)
                note.TextSize = 12
                note.TextColor3 = Color3.fromHex("B5B5B5")
                typeIn(note, 0.48, 0.8)
                note.TextWrapped = true
                note.Size = dim(1, -40, 0, 34)
            end
            local hint = caption(state.remaining == 1 and "1 attempt remaining"
                or tostring(state.remaining) .. " attempts remaining", 116)
            hint.TextColor3 = Color3.fromHex("DADADA")
            typeIn(hint, 0.25, 0.35)
            hint.TextSize = 13

            -- Both plans share the same ban check. A wrong owner ends this session.
            local function submit(useFree)
                if resolved or pending or confirming then return end
                writing[hint] = nil
                hint.MaxVisibleGraphemes = -1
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
                    if reply.status == "accepted" and (reply.plan == "Free" or hasPremium(reply.plan)) then
                        saveSignIn(remember, reply.plan, key)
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
                animate(border, 0.16, {Color = Color3.fromHex("484848")})
                if pressedEnter then submit(false) end
            end)
            input.ReturnPressedFromOnScreenKeyboard:Connect(function() submit(false) end)
        end

        animate(clip, 0.4, {GroupTransparency = 0, Position = px(0, 164)})
        local result = decision.Event:Wait()
        decision:Destroy()
        if result == "limit" then task.wait(0.65) end
        animate(clip, 0.24, {GroupTransparency = 1, Position = px(0, 180)})
        extra = 0
        fit()
        task.wait(0.31)
        drawDrawer = nil
        clip:Destroy()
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
        render:Disconnect()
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
    accessModule = auth
    authSession = auth.new(data)
    local state = authSession:Status()
    local restored = state.status == "ready" and resumePlan(auth, data)
    if restored then
        stage("Access", restored .. " access restored")
        activePlan = restored
        return true
    end
    stage("Access", state.ban and "Terminated" or "Choose your plan")
    while true do
        if state.status == "banned" or state.status == "terminated" then
            local message = state.status == "banned" and "Terminated" or "Session terminated"
            splash:update("Access", message, started, total)
            if state.ban then state.ban.Appeal = data.BanAppeal end
            splash:requestKey(state)
            return false
        end
        if state.status ~= "ready" then return false end

        local result = splash:requestKey(state)
        if type(result) ~= "table" then return false end
        if result.status == "accepted" and (result.plan == "Free" or hasPremium(result.plan)) then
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

-- MM2 session ---------------------------------------------------------------
-- Read current settings through _G.AreumMM2.Parameters.<id>.
-- One-shot clicks live in Actions for one tick and are never saved or replayed.
local Players = game:GetService("Players")
local TICK_SECONDS = 0.1
local settings = {}
local entries = {}
local parameters = {auto_save = false, auto_load = "Off", hide_high = -40}
local actions = {}
local runtime = {
    Parameters = parameters,
    Actions = actions,
    Running = false,
    Tick = 0,
    SelectedUserId = nil,
}

local stopped = false
local loopThread
local cancelAutoSave
local playerIds = {}
local playerLabels = {}
local pickerFields = {
    selected_player = "SelectedUserId",
    tp_selected_player = "TeleportUserId",
    spectate_selected_player = "SpectateUserId",
}
local pickerConfig = {
    selected_player = "selectedUserId",
    tp_selected_player = "teleportUserId",
    spectate_selected_player = "spectateUserId",
}
local navigationSettings = {}
local updateNavigation, clearNavigation, goToLobby

-- Local visual overrides only. Keep the original values for unload.
local Lighting = game:GetService("Lighting")
local bright = {
    Ambient = Color3.new(1, 1, 1),
    OutdoorAmbient = Color3.new(1, 1, 1),
    Brightness = 2,
    GlobalShadows = false,
}
local originalLight
local skyFaces = {"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp"}
-- The order below is Back, Down, Front, Left, Right, Up.
local skyPresets = {
    Strawberry = {
        SkyboxBk = "rbxassetid://80403614505548",
        SkyboxDn = "rbxassetid://123775700302282",
        SkyboxFt = "rbxassetid://70765772046863",
        SkyboxLf = "rbxassetid://82070602707442",
        SkyboxRt = "rbxassetid://136670714341236",
        SkyboxUp = "rbxassetid://124610619629033",
    },
    ["Full Moon"] = {
        SkyboxBk = "http://www.roblox.com/asset/?id=6285719338",
        SkyboxDn = "http://www.roblox.com/asset/?id=6285721078",
        SkyboxFt = "http://www.roblox.com/asset/?id=6285722964",
        SkyboxLf = "http://www.roblox.com/asset/?id=6285724682",
        SkyboxRt = "http://www.roblox.com/asset/?id=6285726335",
        SkyboxUp = "http://www.roblox.com/asset/?id=6285730635",
    },
    Monochrome = {
        SkyboxBk = "http://www.roblox.com/asset/?id=185544271",
        SkyboxDn = "http://www.roblox.com/asset/?id=185544298",
        SkyboxFt = "http://www.roblox.com/asset/?id=185544329",
        SkyboxLf = "http://www.roblox.com/asset/?id=185544349",
        SkyboxRt = "http://www.roblox.com/asset/?id=185544367",
        SkyboxUp = "http://www.roblox.com/asset/?id=185544404",
    },
}
local sky, originalFaces, appliedFaces
local originalClock, appliedClock
local markVisualChange
local visualSettings = {}
local roleBox

local function setFullbright(enabled)
    if enabled and not originalLight then
        originalLight = {}
        for key, value in pairs(bright) do
            originalLight[key] = Lighting[key]
            Lighting[key] = value
        end
    elseif not enabled and originalLight then
        for key, value in pairs(originalLight) do
            if Lighting[key] == bright[key] then Lighting[key] = value end
        end
        originalLight = nil
    end
end

-- Local rendering overrides are independent of the skybox and clock controls.
local shaderState
local function setShaders(enabled)
    if not enabled then
        local state = shaderState
        if not state then return end
        shaderState = nil
        state.added:Disconnect()
        state.removed:Disconnect()
        for part in pairs(state.parts) do state.restorePart(part) end
        for _, change in ipairs(state.changes) do
            if change.object[change.key] == change.applied then
                change.object[change.key] = change.before
            end
        end
        for _, effect in ipairs(state.created) do effect:Destroy() end
        return
    end
    if stopped or shaderState or not hasPremium(activePlan) then return end
    if parameters.fullbright then runtime.Set("fullbright", false) end
    local state = {parts = {}, changes = {}, created = {}}
    shaderState = state
    local function override(object, key, value)
        local before = object[key]
        if before == value then return end
        object[key] = value
        table.insert(state.changes, {object = object, key = key, before = before, applied = object[key]})
    end
    local function effect(class, properties)
        local object = Lighting:FindFirstChildOfClass(class)
        if not object then
            object = Instance.new(class)
            object.Name = "Areum" .. class
            table.insert(state.created, object)
            for key, value in pairs(properties) do object[key] = value end
            object.Parent = Lighting
        else
            for key, value in pairs(properties) do override(object, key, value) end
        end
    end

    local reflectance = {
        [Enum.Material.Glass] = 1,
        [Enum.Material.Metal] = 0.75,
        [Enum.Material.DiamondPlate] = 0.85,
        [Enum.Material.CorrodedMetal] = 0.45,
        [Enum.Material.SmoothPlastic] = 0.42,
        [Enum.Material.Marble] = 0.52,
    }
    local function applyPart(part)
        if shaderState ~= state or state.parts[part] or not part:IsA("BasePart")
            or part:IsA("Terrain") or not part:IsDescendantOf(workspace) then return end
        local owner = part.Parent
        while owner and owner ~= workspace do
            if owner:IsA("Tool") or owner:IsA("Accessory") or owner:IsA("Camera")
                or (owner:IsA("Model") and owner:FindFirstChildOfClass("Humanoid")) then return end
            owner = owner.Parent
        end
        local before = part.Reflectance
        -- Include every map material, even parts revealed later in the round.
        local target = reflectance[part.Material] or 0.30
        if before >= target then return end
        part.Reflectance = target
        state.parts[part] = {before, part.Reflectance}
    end
    function state.restorePart(part)
        local pair = state.parts[part]
        if not pair then return end
        state.parts[part] = nil
        if part.Reflectance == pair[2] then part.Reflectance = pair[1] end
    end
    state.added = workspace.DescendantAdded:Connect(applyPart)
    state.removed = workspace.DescendantRemoving:Connect(state.restorePart)
    -- Some clients expose the lighting style as read-only.
    local realistic = pcall(function()
        override(Lighting, "LightingStyle", Enum.LightingStyle.Realistic)
    end)
    for key, value in pairs({
        EnvironmentDiffuseScale = 0.32, EnvironmentSpecularScale = 1,
        GlobalShadows = true, ShadowSoftness = 0.28, Brightness = 2.6,
        ExposureCompensation = -0.1, Ambient = Color3.fromRGB(57, 59, 66),
        OutdoorAmbient = Color3.fromRGB(115, 119, 128),
    }) do override(Lighting, key, value) end
    effect("Atmosphere", {
        Color = Color3.new(0, 0, 0), Decay = Color3.fromRGB(112, 122, 140),
        Density = 0.18, Offset = 0.1, Haze = 0.65, Glare = 0.22,
    })
    for _, existing in ipairs(Lighting:GetChildren()) do
        if existing:IsA("SunRaysEffect") then override(existing, "Enabled", false) end
    end
    local rays = Instance.new("SunRaysEffect")
    rays.Name = "AreumSunRays"
    rays.Enabled, rays.Intensity, rays.Spread = true, 1, 1
    table.insert(state.created, rays)
    rays.Parent = Lighting
    effect("BloomEffect", {Enabled = true, Intensity = 0.12, Size = 20, Threshold = 1.5})
    effect("ColorCorrectionEffect", {
        Enabled = true, Brightness = 0, Contrast = 0.08, Saturation = 0.04,
        TintColor = Color3.fromRGB(255, 249, 242),
    })
    if not realistic then
        Window:Notify({Title = "Lighting compatibility", Icon = "Info",
            Description = "Realistic lighting is unavailable. Other shader effects are active."})
    end
    task.defer(function()
        if shaderState ~= state then return end
        for i, object in ipairs(workspace:GetDescendants()) do
            if shaderState ~= state then return end
            applyPart(object)
            if i % 350 == 0 then task.wait() end
        end
    end)
end

-- Strawberry uses separate assets for each face. Resolve them before changing Lighting.
local skyRevision = 0
local strawberryCache
local function loadStrawberry(revision, commit)
    if strawberryCache then
        commit(strawberryCache)
        return
    end

    local marketplace = game:GetService("MarketplaceService")
    local provider = game:GetService("ContentProvider")
    local resolved, previews = {}, {}
    local remaining, finished = #skyFaces, false
    local function current()
        return not finished and not stopped and skyRevision == revision and not Window.Destroyed
    end

    local function fetch(uri)
        local loaded = false
        local ok = pcall(function()
            provider:PreloadAsync({uri}, function(_, status)
                loaded = status == Enum.AssetFetchStatus.Success
            end)
        end)
        return ok and loaded
    end

    local function finish()
        if not current() then return end
        finished = true
        local missing = {}
        for _, key in ipairs(skyFaces) do
            if not resolved[key] then
                table.insert(missing, key)
                warn("[AreumUI] Strawberry " .. key .. " could not load: " .. skyPresets.Strawberry[key])
            end
        end
        if #missing > 0 then
            Window:Notify({
                Title = "Strawberry unavailable",
                Description = "Failed to load " .. table.concat(missing, ", ") .. ". Press Apply Skybox to retry.",
                Icon = "Info", Duration = 7,
            })
            return
        end
        if not next(previews) then strawberryCache = resolved end
        commit(resolved)
        if next(previews) then
            Window:Notify({
                Title = "Strawberry preview",
                Description = "Some faces use lower-resolution Roblox thumbnails. Apply Skybox retries the originals.",
                Icon = "Info", Duration = 5,
            })
        end
    end

    task.delay(18, finish)
    for _, key in ipairs(skyFaces) do
        task.spawn(function()
            local original = skyPresets.Strawberry[key]
            local id = original:match("%d+$")
            local urls = {
                original,
                "http://www.roblox.com/asset/?id=" .. id,
                "rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420",
            }
            -- A decal container can fetch successfully without being a sky texture.
            local ok, info = pcall(function()
                return marketplace:GetProductInfoAsync(tonumber(id), Enum.InfoType.Asset)
            end)
            local isDecal = ok and info and info.AssetTypeId == Enum.AssetType.Decal.Value
            for attempt, uri in ipairs(urls) do
                if isDecal and attempt < 3 then continue end
                if not current() then return end
                local loaded = fetch(uri)
                if not current() then return end
                if loaded then
                    resolved[key] = uri
                    if attempt == 3 then previews[key] = true end
                    break
                end
            end
            remaining -= 1
            if remaining == 0 then finish() end
        end)
    end
end

local function restoreSky()
    skyRevision += 1
    if sky then
        if originalFaces then
            for key, value in pairs(originalFaces) do
                if sky[key] == appliedFaces[key] then sky[key] = value end
            end
        else
            sky:Destroy()
        end
    end
    sky, originalFaces, appliedFaces = nil, nil, nil
end

local function commitSky(faces)
    if sky and sky.Parent ~= Lighting then restoreSky() end
    if not sky then
        sky = Lighting:FindFirstChildOfClass("Sky")
        if sky then
            originalFaces = {}
            for _, key in ipairs(skyFaces) do originalFaces[key] = sky[key] end
        else
            sky = Instance.new("Sky")
            sky.Name = "AreumSky"
        end
    end
    appliedFaces = {}
    for _, key in ipairs(skyFaces) do
        sky[key] = faces[key]
        appliedFaces[key] = sky[key]
    end
    if not sky.Parent then sky.Parent = Lighting end
    return true
end

local function applySky(preset, text)
    if preset == "None" or (preset == "Custom" and not tostring(text or ""):find("%S")) then
        restoreSky()
        return true
    end
    if preset == "Monochrome" and not hasPremium(activePlan) then
        Window:Notify({Title = "Premium required", Description = "Monochrome is a Premium skybox.", Icon = "Star"})
        return false
    end
    local faces = skyPresets[preset]
    if preset == "Custom" then
        local input = tostring(text or ""):match("^%s*(.-)%s*$")
        local id = input:match("^rbxassetid://(%d+)$") or input:match("^(%d+)$")
        if not id or not id:find("[1-9]") then
            Window:Notify({Title = "Skybox", Description = "Select a preset or enter a custom image ID.", Icon = "Info"})
            return false
        end
        faces = {}
        for _, key in ipairs(skyFaces) do faces[key] = "rbxassetid://" .. id end
    end
    if not faces then return false end

    skyRevision += 1
    if preset == "Strawberry" then
        loadStrawberry(skyRevision, commitSky)
        return true
    end
    return commitSky(faces)
end

local function setClock(hour)
    if not hasPremium(activePlan) then return end
    if originalClock == nil then originalClock = Lighting.ClockTime end
    Lighting.ClockTime = hour % 24
    appliedClock = Lighting.ClockTime
end

local function restoreClock()
    if originalClock ~= nil and Lighting.ClockTime == appliedClock then
        Lighting.ClockTime = originalClock
    end
    originalClock, appliedClock = nil, nil
end

local function DetermineRole(player: Player, character: Model?)
    if not player then return "Unknown" end
    local alive = player:GetAttribute("Alive")
    if alive == false then return "Dead" end
    if not character then return "Unknown" end

    local backpack = player:FindFirstChildOfClass("Backpack")
    local function hasTool(name)
        return character:FindFirstChild(name) ~= nil
            or (backpack ~= nil and backpack:FindFirstChild(name) ~= nil)
    end

    if hasTool("Knife") then return "Murderer" end
    if hasTool("Gun") then return "Sheriff" end
    if alive == true then return "Innocent" end
    return "Unknown"
end

-- Client-side effects share the existing tick and are discarded on unload.
-- Tween travel temporarily owns character collisions. Release manual changes
-- before it snapshots the character, then resume after its cleanup.
local traveling, releaseNoclip = false, nil
local function createLocalEffects()
    local localPlayer = Players.LocalPlayer
    local collection = game:GetService("CollectionService")
    local folder = Instance.new("Folder")
    folder.Name = "AreumLocalEffects"
    folder.Parent = workspace

    -- Record values separately for each character and only write on changes.
    local humanoid
    local saved, applied = {}, {}
    local function override(key, value)
        if value == nil then
            if saved[key] ~= nil and humanoid.Parent and humanoid[key] == applied[key] then
                humanoid[key] = saved[key]
            end
            saved[key], applied[key] = nil, nil
        elseif applied[key] ~= value or humanoid[key] ~= value then
            if saved[key] == nil then saved[key] = humanoid[key] end
            humanoid[key] = value
            applied[key] = value
        end
    end

    local function resetMovement()
        if not humanoid then return end
        override("WalkSpeed", nil)
        override("JumpPower", nil)
        override("UseJumpPower", nil)
        humanoid = nil
    end

    local function movement(character, values)
        local current = character and character:FindFirstChildOfClass("Humanoid")
        if current ~= humanoid then
            resetMovement()
            humanoid = current
        end
        if not humanoid then return end
        override("WalkSpeed", values.walkspeed and values.walkspeed_speed or nil)
        override("UseJumpPower", values.jumppower and true or nil)
        override("JumpPower", values.jumppower and values.jumppower_strengh or nil)
    end

    local clipInput = game:GetService("UserInputService")
    local lastClipPosition, lastClipAlive
    local fallSpeed, fastFallSpeed, riseSpeed = 8, 40, 24
    local clipCharacter, clipConnection, addedClipPart, platform, heightY, unsupported
    local original = {}
    local probe = RaycastParams.new()
    probe.RespectCanCollide = true
    local function removeSupport()
        if platform then platform:Destroy() end
        platform, heightY, unsupported = nil, nil, nil
        lastClipPosition, lastClipAlive = nil, nil
    end
    releaseNoclip = function()
        if clipConnection then clipConnection:Disconnect() end
        if addedClipPart then addedClipPart:Disconnect() addedClipPart = nil end
        clipConnection, clipCharacter = nil, nil
        removeSupport()
        for part, previous in pairs(original) do
            if part.Parent then part.CanCollide = previous end
        end
        table.clear(original)
    end

    local function support(root, humanoid, dt)
        local position = root.Position
        local leg = clipCharacter:FindFirstChild("Left Leg")
        local offset = root.Size.Y / 2 + humanoid.HipHeight + (leg and leg.Size.Y or 0)
        local feet = position.Y - offset
        local alive = localPlayer:GetAttribute("Alive")
        -- The server can move the character before or after changing Alive.
        local relocated = not lastClipPosition or alive ~= lastClipAlive
            or (position - lastClipPosition).Magnitude > 8
            or position.Y < lastClipPosition.Y - 3
        if not platform then
            platform = Instance.new("Part")
            platform.Name = "Underplayer"
            platform.Size = Vector3.new(6, 0.5, 6)
            platform.Anchored, platform.CanCollide, platform.CanQuery = true, false, false
            platform.Transparency, platform.CastShadow, platform.CanTouch = 1, false, false
            probe.FilterDescendantsInstances = {clipCharacter, folder}
            heightY, unsupported = feet, 0
        end
        if relocated then heightY, unsupported = feet, 0 end
        local axis = 0
        if not clipInput:GetFocusedTextBox() then
            if clipInput:IsKeyDown(Enum.KeyCode.E) then axis += 1 end
            if clipInput:IsKeyDown(Enum.KeyCode.Q) then axis -= 1 end
        end
        local hit = axis == 0 and workspace:Raycast(position,
            Vector3.new(0, -offset - (relocated and 12 or 1), 0), probe)
        local minimum = workspace.FallenPartsDestroyHeight + 10
        if axis ~= 0 then
            local speed = axis > 0 and riseSpeed or -fastFallSpeed
            heightY, unsupported = math.max(feet + speed * dt, minimum), 0
        elseif hit and hit.Normal.Y > 0.5 and hit.Position.Y <= feet + 0.75 then
            heightY, unsupported = hit.Position.Y, 0
        else
            local before = unsupported
            unsupported += dt
            local descent = math.max(0, unsupported - math.max(2, before)) * fallSpeed
            heightY = math.max(heightY - descent, minimum)
        end
        platform.Position = Vector3.new(position.X, heightY - 0.25, position.Z)
        if not platform.Parent then platform.Parent = folder end
        -- Noclip parts cannot physically collide with the support. Enforce
        -- its top surface without cancelling horizontal motion or jumps.
        if axis ~= 0 or feet <= heightY + 0.02 then
            if axis ~= 0 or feet < heightY then root.CFrame += Vector3.new(0, heightY - feet, 0) end
            local v = root.AssemblyLinearVelocity
            if axis ~= 0 or v.Y < 0 then root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z) end
        end
        lastClipPosition, lastClipAlive = root.Position, alive
    end

    local function noclip(character, values)
        local safe = hasPremium(activePlan) and values.safe_noclip
        if clipCharacter and (clipCharacter ~= character or traveling or not (values.noclip or safe)) then
            releaseNoclip()
        end
        if clipConnection or traveling or not character or not (values.noclip or safe) then return end
        local root = character:FindFirstChild("HumanoidRootPart")
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not root or not humanoid or humanoid.Health <= 0 then return end
        clipCharacter = character
        local function track(part)
            if part:IsA("BasePart") and original[part] == nil then original[part] = part.CanCollide end
        end
        addedClipPart = character.DescendantAdded:Connect(track)
        for _, part in ipairs(character:GetDescendants()) do track(part) end
        clipConnection = game:GetService("RunService").PreSimulation:Connect(function(dt)
            local protect = hasPremium(activePlan) and values.safe_noclip
            if stopped or traveling or localPlayer.Character ~= character or root.Parent ~= character
                or humanoid.Health <= 0 or not (values.noclip or protect) then
                releaseNoclip()
                return
            end
            for part, previous in pairs(original) do
                if not part:IsDescendantOf(character) then
                    if part.Parent then part.CanCollide = previous end
                    original[part] = nil
                elseif part.CanCollide then
                    part.CanCollide = false
                end
            end
            if protect then support(root, humanoid, dt) elseif platform then removeSupport() end
        end)
    end

    -- The top of this four-stud slab is exactly ten studs above destruction.
    local floor
    local function antiVoid(character, enabled)
        local root = enabled and character and character:FindFirstChild("HumanoidRootPart")
        if not root and not floor then return end
        local height = workspace.FallenPartsDestroyHeight
        if not root or height ~= height or math.abs(height) == math.huge then
            if floor then
                floor:Destroy()
                floor = nil
            end
            return
        end
        if not floor then
            floor = Instance.new("Part")
            floor.Name = "VoidGuard"
            floor.Size = Vector3.new(512, 4, 512)
            floor.Anchored = true
            floor.CanCollide = true
            floor.CanTouch = false
            floor.Transparency = 1
            floor.CastShadow = false
        end
        local pos = root.Position
        local center = floor.Position
        if not floor.Parent or center.Y ~= height + 8
            or math.abs(center.X - pos.X) > 128 or math.abs(center.Z - pos.Z) > 128 then
            floor.Position = Vector3.new(pos.X, height + 8, pos.Z)
            floor.Parent = folder
        end
    end

    -- Suppress contact with other avatars locally, including heads and accessories.
    -- Keep our own collision with the world and the void guard intact.
    local tracked = {}
    local physicsConnection, joined, left

    local function releaseCharacter(player)
        local record = tracked[player]
        if not record then return end
        tracked[player] = nil
        record.added:Disconnect()
        record.removing:Disconnect()
        for part in pairs(record.parts) do
            record.restore(part)
        end
    end

    local function trackCharacter(player, character)
        releaseCharacter(player)
        if not character then return end

        local parts = {}
        local function suppress(part)
            if not part:IsA("BasePart") then return end
            if parts[part] == nil then parts[part] = part.CanCollide end
            if part.CanCollide then part.CanCollide = false end
        end
        local function restore(part)
            local original = parts[part]
            if original == nil then return end
            parts[part] = nil
            if original and not part.CanCollide then part.CanCollide = true end
        end
        tracked[player] = {
            character = character,
            parts = parts,
            restore = restore,
            added = character.DescendantAdded:Connect(suppress),
            removing = character.DescendantRemoving:Connect(restore),
        }
        for _, part in ipairs(character:GetDescendants()) do suppress(part) end
    end

    local otherPlayers = {}
    local function addPlayer(player)
        if player == localPlayer then return end
        otherPlayers[player] = true
        trackCharacter(player, player.Character)
    end
    local function removePlayer(player)
        otherPlayers[player] = nil
        releaseCharacter(player)
    end

    local function beforePhysics()
        for player in pairs(otherPlayers) do
            local record = tracked[player]
            local character = player.Character
            if (record and record.character) ~= character then
                trackCharacter(player, character)
            elseif record then
                for part in pairs(record.parts) do
                    if part.CanCollide then part.CanCollide = false end
                end
            end
        end
    end

    local function antiFling(enabled)
        if enabled and not physicsConnection then
            joined = Players.PlayerAdded:Connect(addPlayer)
            left = Players.PlayerRemoving:Connect(removePlayer)
            for _, player in ipairs(Players:GetPlayers()) do addPlayer(player) end
            physicsConnection = game:GetService("RunService").PreSimulation:Connect(beforePhysics)
        elseif not enabled and physicsConnection then
            physicsConnection:Disconnect()
            joined:Disconnect()
            left:Disconnect()
            physicsConnection, joined, left = nil, nil, nil
            for player in pairs(otherPlayers) do removePlayer(player) end
        end
    end

    local colors = {
        innocents = Color3.fromRGB(0, 255, 0),
        murderer = Color3.fromRGB(255, 0, 0),
        sheriff = Color3.fromRGB(0, 0, 255),
        bodies = Color3.fromRGB(150, 150, 150),
        gun = Color3.fromRGB(0, 120, 55),
    }
    local groupByRole = {
        Innocent = "innocents",
        Murderer = "murderer",
        Sheriff = "sheriff",
        Dead = "bodies",
    }

    -- Resolve roles on the main tick. Only project existing lines per frame.
    local lines = {}
    local overlay, renderConnection

    local function drawTracers()
        local camera = workspace.CurrentCamera
        if not camera then
            overlay.Enabled = false
            return
        end
        if not overlay.Enabled then overlay.Enabled = true end
        local size = camera.ViewportSize
        local x, y = size.X * 0.5, size.Y
        for part, line in pairs(lines) do
            if not part:IsDescendantOf(workspace) then
                line.Visible = false
                continue
            end
            local point, visible = camera:WorldToViewportPoint(part.Position)
            line.Visible = visible and point.Z > 0
            if not line.Visible then continue end
            local dx, dy = point.X - x, point.Y - y
            line.Position = UDim2.fromOffset(x + dx * 0.5, y + dy * 0.5)
            line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
            line.Rotation = math.deg(math.atan2(dy, dx))
        end
    end

    local function clearTracers()
        if renderConnection then
            renderConnection:Disconnect()
            renderConnection = nil
        end
        if overlay then
            overlay:Destroy()
            overlay = nil
        end
        table.clear(lines)
    end

    local function syncTracers(targets)
        if not targets or not next(targets) then
            if overlay then clearTracers() end
            return
        end
        if not overlay then
            overlay = Instance.new("ScreenGui")
            overlay.Name = "AreumTracers"
            overlay.ResetOnSpawn = false
            overlay.ScreenInsets = Enum.ScreenInsets.None
            overlay.DisplayOrder = Window.ScreenGui.DisplayOrder - 1
            overlay.Parent = Window.ScreenGui.Parent
            renderConnection = game:GetService("RunService").PreRender:Connect(drawTracers)
        end
        for part, line in pairs(lines) do
            if not targets[part] then
                line:Destroy()
                lines[part] = nil
            end
        end
        for part, color in pairs(targets) do
            local line = lines[part]
            if not line then
                line = Instance.new("Frame")
                line.Name = "Tracer"
                line.AnchorPoint = Vector2.new(0.5, 0.5)
                line.BorderSizePixel = 0
                line.BackgroundTransparency = 0.12
                line.Visible = false
                line.Parent = overlay
                lines[part] = line
            end
            if line.BackgroundColor3 ~= color then line.BackgroundColor3 = color end
        end
    end

    -- Map names change between rounds. Only track direct drops on active maps.
    local mapRecords, drops = {}, {}
    local workspaceAdded, workspaceRemoved

    local function stopMap(map, record)
        if not record.added then return end
        record.added:Disconnect()
        record.removed:Disconnect()
        record.added, record.removed = nil, nil
        for drop, owner in pairs(drops) do
            if owner == map then drops[drop] = nil end
        end
    end

    local function unwatchMap(map)
        local record = mapRecords[map]
        if not record then return end
        record.attribute:Disconnect()
        stopMap(map, record)
        mapRecords[map] = nil
    end

    local function watchMap(map)
        if not workspaceAdded or mapRecords[map] or map.Parent ~= workspace then return end
        if not (map:IsA("Model") or map:IsA("Folder") or map:GetAttribute("MapID") ~= nil) then return end
        local record = {}
        mapRecords[map] = record
        local function added(child)
            if child.Name == "GunDrop" and child.Parent == map then drops[child] = map end
        end
        local function refreshMap()
            if map:GetAttribute("MapID") == nil then
                stopMap(map, record)
            elseif not record.added then
                record.added = map.ChildAdded:Connect(added)
                record.removed = map.ChildRemoved:Connect(function(child)
                    if drops[child] == map then drops[child] = nil end
                end)
                for _, child in ipairs(map:GetChildren()) do added(child) end
            end
        end
        record.attribute = map:GetAttributeChangedSignal("MapID"):Connect(refreshMap)
        refreshMap()
    end

    local function watchDrops(enabled)
        if enabled and not workspaceAdded then
            workspaceAdded = workspace.ChildAdded:Connect(watchMap)
            workspaceRemoved = workspace.ChildRemoved:Connect(unwatchMap)
            for _, map in ipairs(workspace:GetChildren()) do watchMap(map) end
        elseif not enabled and workspaceAdded then
            workspaceAdded:Disconnect()
            workspaceRemoved:Disconnect()
            workspaceAdded, workspaceRemoved = nil, nil
            for map in pairs(mapRecords) do unwatchMap(map) end
            table.clear(drops)
        end
    end

    local function dropAnchor(drop, map)
        if map.Parent ~= workspace or drop.Parent ~= map or drop.Name ~= "GunDrop" then return end
        return drop:IsA("BasePart") and drop
            or (drop:IsA("Model") and drop.PrimaryPart)
            or drop:FindFirstChildWhichIsA("BasePart", true)
    end
    local function findDrop(enabled)
        watchDrops(enabled)
        if not enabled then return end
        for drop, map in pairs(drops) do
            local anchor = dropAnchor(drop, map)
            if anchor then return drop, anchor end
        end
    end

    -- Reuse the same label style for characters and drops.
    local nameTags = {}
    local function updateNameTag(caption, model, color, anchor, height)
        if not anchor or not anchor:IsA("BasePart") then return end

        local tag = nameTags[model]
        if not tag or not tag.gui.Parent then
            local gui = make("BillboardGui", folder, {
                Name = "AreumNameTag",
                AlwaysOnTop = true,
                LightInfluence = 0,
                Size = UDim2.fromOffset(260, 32),
            })
            local label = make("TextLabel", gui, {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Text = caption,
                TextColor3 = color,
                Font = Enum.Font.GothamBold,
                TextSize = 16,
            })
            make("UIStroke", label, {
                ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
                Color = Color3.new(0, 0, 0),
                Thickness = 1.6,
            })
            tag = {gui = gui, label = label}
            nameTags[model] = tag
        end
        if tag.gui.Adornee ~= anchor then
            tag.gui.Adornee = anchor
            tag.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
        end
        if tag.label.TextColor3 ~= color then tag.label.TextColor3 = color end
        tag.active = true
    end

    local highlights = {}
    local function visuals(values, roster)
        local wanted = {}
        local targets = values.tracers and {} or nil
        if roster then
            for _, player in ipairs(roster) do
                local model = player.Character
                if player == localPlayer or not model or not model:IsDescendantOf(workspace) then continue end
                local group = groupByRole[DetermineRole(player, model)]
                if targets and group then
                    local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                        or model:FindFirstChild("Head")
                    if part and part:IsA("BasePart") then targets[part] = colors[group] end
                end
                if group and (values.esp_everyone or values["esp_" .. group]) then
                    wanted[model] = colors[group]
                    local head = model:FindFirstChild("Head")
                    local anchor = head or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                    updateNameTag(player.Name, model, colors[group], anchor, head and 1.65 or 3.2)
                end
            end
        end
        if values.esp_gun then
            for drop, map in pairs(drops) do
                local anchor = dropAnchor(drop, map)
                if anchor then
                    local target = drop:IsA("Model") and drop or anchor
                    wanted[target] = colors.gun
                    if targets then targets[anchor] = colors.gun end
                    updateNameTag("Gun Drop", target, colors.gun, anchor, 1.35)
                end
            end
        end
        for model, tag in pairs(nameTags) do
            if tag.active then
                tag.active = false
            else
                tag.gui:Destroy()
                nameTags[model] = nil
            end
        end
        syncTracers(targets)
        local function tagged(tag, color)
            for _, object in ipairs(collection:GetTagged(tag)) do
                if object:IsDescendantOf(workspace) and (object:IsA("Model") or object:IsA("BasePart")) then
                    wanted[object] = wanted[object] or color
                end
            end
        end
        if values.esp_bodies or values.esp_everyone then tagged("Body", colors.bodies) end


        for target, mark in pairs(highlights) do
            if not wanted[target] then
                mark:Destroy()
                highlights[target] = nil
            end
        end
        local outline = (values.esp_outline_transparency or 0) / 100
        local fill = (values.esp_fill_transparency or 50) / 100
        for target, color in pairs(wanted) do
            local mark = highlights[target]
            if not mark then
                mark = Instance.new("Highlight")
                mark.Adornee = target
                mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                highlights[target] = mark
            end
            if mark.FillColor ~= color then mark.FillColor, mark.OutlineColor = color, color end
            if math.abs(mark.FillTransparency - fill) > 0.0001 then mark.FillTransparency = fill end
            if math.abs(mark.OutlineTransparency - outline) > 0.0001 then mark.OutlineTransparency = outline end
            if not mark.Parent then mark.Parent = folder end
        end
    end

    local function update(values)
        local character = localPlayer.Character
        local needsVisuals = values.tracers or values.esp_bodies or values.esp_everyone or values.esp_innocents
            or values.esp_murderer or values.esp_sheriff
        local roster = needsVisuals and Players:GetPlayers() or nil
        movement(character, values)
        noclip(character, values)
        antiVoid(character, values.anti_void)
        antiFling(values.anti_fling)
        visuals(values, needsVisuals and roster or nil)
    end

    local function cleanup()
        releaseNoclip()
        antiFling(false)
        folder:Destroy()
        clearTracers()
        table.clear(highlights)
        table.clear(nameTags)
        watchDrops(false)
        resetMovement()
    end
    return update, cleanup, findDrop
end

local updateEffects, clearEffects, findDrop, returnFromPickup
local updateCoins, clearCoins, stopCoins, syncAntiKick, pauseCoinTravel

local killEveryone
-- Called once after the configured bag limit is reached and movement has stopped.
local function finished_collecting(bagCount, sessionTotal)
    local user = Players.LocalPlayer
    local character = user.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health > 0 and user:GetAttribute("Alive") == true then
        local started = parameters.kill_all_on_finish and hasPremium(activePlan)
            and killEveryone(user, character)
        if not started and user.Character == character then
            if parameters.goto_lobby_on_finished then
                goToLobby()
            elseif parameters.reset_on_finish then
                humanoid.Health = 0
            end
        end
    end
    Window:Notify({
        Title = "Coin limit reached",
        Description = string.format("In bag: %d   |   Collected this session: %d", bagCount, sessionTotal),
        Icon = "Check",
        Duration = 4,
    })
end
runtime.finished_collecting = finished_collecting
runtime.all_session_coins_collected = 0

-- AFK dashboard. Stats are supplied by the session, never written into profiles.
runtime.Stats = {CoinsGained = 0, XPGained = 0, RoundsWon = 0}

-- Account-specific session data stays independent of configuration profiles.
local syncSessionStats
local statsGeneration = 0
do
    local path = accountPrefix .. "mm2.session.json"
    local saved, deadline, enabled, loaded = {}, 0, false, false
    local retryAt = 0
    local function count(value)
        return type(value) == "number" and value >= 0 and value < math.huge and value or 0
    end
    function syncSessionStats(on, flush)
        local stats = runtime.Stats
        if not stats or _G.AreumMM2 ~= runtime then return end
        local now = DateTime.now().UnixTimestampMillis
        if not loaded then
            loaded = true
            if canStore then
                local ok, record = pcall(function()
                    if isfile(path) then return readJson(path) end
                    return {}
                end)
                if ok then
                    saved = record
                    deadline = count(saved.resetAt)
                    for key in pairs(stats) do stats[key] = count(saved[key]) end
                    runtime.all_session_coins_collected = stats.CoinsGained
                else
                    warn("[Areum] Could not restore session stats.")
                end
            else
                warn("[Areum] Session stats cannot persist without local file storage.")
            end
        end
        -- Expire before processing a late enable, including time spent offline.
        if deadline > 0 and now >= deadline then
            statsGeneration += 1
            stats.CoinsGained, stats.XPGained, stats.RoundsWon = 0, 0, 0
            runtime.all_session_coins_collected, deadline = 0, 0
        end
        if on then
            deadline = 0
        elseif enabled then
            deadline = now + 60000
        end
        enabled = on == true
        if not canStore or (not flush and now < retryAt) then return end
        if saved.resetAt == deadline and saved.CoinsGained == stats.CoinsGained
            and saved.XPGained == stats.XPGained and saved.RoundsWon == stats.RoundsWon then return end
        local record = {resetAt = deadline, CoinsGained = stats.CoinsGained,
            XPGained = stats.XPGained, RoundsWon = stats.RoundsWon}
        if pcall(writeJson, path, record) then
            saved, retryAt = record, 0
        else
            retryAt = now + 5000
            warn("[Areum] Could not save session stats. Retrying in 5 seconds.")
        end
    end
end
local afkView

-- Apply markup only to display labels. Dropdown values and profile data stay plain.
local roleColors = {
    murderer = "#FF969F",
    sheriff = "#91C9FF",
    innocent = "#9BE8B1",
    innocents = "#9BE8B1",
}
local function escapeLabel(value)
    return (tostring(value):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function colorRoles(value)
    return (escapeLabel(value):gsub("[%w_]+", function(word)
        local hex = roleColors[word:lower()]
        if hex then return '<font color="' .. hex .. '">' .. word .. '</font>' end
        return word
    end))
end

local function setCaption(label, markup)
    label.RichText = true
    if label.Text ~= markup then label.Text = markup end
end

local captionBindings = {}
local function updateCaptions(id)
    local list = captionBindings[id]
    if not list then return end
    local value = parameters[id]
    for _, binding in ipairs(list) do
        local caption = colorRoles(binding.default)
        if value and value ~= "None" then
            local selected = pickerFields[id] and escapeLabel(value) or colorRoles(value)
            caption = binding.prefix .. selected .. binding.suffix
        end
        setCaption(binding.label, caption)
    end
end

local function bindCaption(label, id, prefix, suffix)
    if not label then return end
    local list = captionBindings[id] or {}
    captionBindings[id] = list
    table.insert(list, {
        label = label, default = label.Text, prefix = prefix, suffix = colorRoles(suffix or ""),
    })
    label.TextWrapped = true
    label.TextTruncate = Enum.TextTruncate.AtEnd
    updateCaptions(id)
end

local actionCaptions = {
    fling_player = {"selected_player", "Fling "},
    kill_player = {"selected_player", "Kill ", " [MURDERER-ONLY]"},
    shoot_player = {"selected_player", "Shoot ", " [SHERIFF-ONLY]"},
    fling_role = {"fling_role", "Fling "},
    kill_role = {"kill_role", "Kill "},
    tp_player = {"tp_selected_player", "Teleport to "},
    tp_role = {"tp_role_select", "Teleport to "},
    tp_selected_map = {"select_map_tp", "Teleport to "},
}

local function styleOptions(tab)
    local toggles = {
        ["Rejoin If Player Count Below"] = {"player_count", "Rejoin If Player Count Below "},
        ["Spectate Player"] = {"spectate_selected_player", "Spectate "},
        ["Spectate Selected Role"] = {"spectate_role_select", "Spectate "},
        ["Spawnkill Player"] = {"selected_player", "Spawnkill "},
    }
    local roleMenus = {["Fling Role"] = true, ["Kill Role"] = true,
        ["Teleport Role"] = true, ["Spectate Role"] = true}
    for _, item in ipairs(tab.Page:GetDescendants()) do
        if item:IsA("TextLabel") and not item.RichText then
            local caption = item.Text
            local spec = toggles[caption]
            if spec then
                bindCaption(item, table.unpack(spec))
            elseif roleMenus[caption] then
                -- Watch the selected badge without changing the dropdown's stored value.
                for _, badge in ipairs(item.Parent:GetChildren()) do
                    if badge:IsA("TextLabel") and badge ~= item then
                        local function paintBadge()
                            if roleColors[badge.Text:lower()] then
                                setCaption(badge, colorRoles(badge.Text))
                            end
                        end
                        Window:_connect(badge:GetPropertyChangedSignal("Text"), paintBadge)
                        paintBadge()
                    end
                end
            elseif not caption:find("\n", 1, true) then
                local styled = colorRoles(caption)
                if styled ~= escapeLabel(caption) then setCaption(item, styled) end
            end
        elseif item:IsA("TextButton") and roleColors[item.Text:lower()] then
            setCaption(item, colorRoles(item.Text))
        end
    end
end

local function createDashboard(name, isLeaving)
    local rgb, offset, scale = Color3.fromRGB, UDim2.fromOffset, UDim2.fromScale
    local white, soft = rgb(246, 248, 250), rgb(174, 181, 192)
    local mint, lilac = rgb(135, 240, 208), rgb(198, 187, 255)
    local ink, tile = rgb(14, 15, 18), rgb(30, 32, 38)
    local gui = make("ScreenGui", Window.ScreenGui.Parent, {
        Name = name, ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
        DisplayOrder = Window.ScreenGui.DisplayOrder + 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local bg = make("Frame", gui, {
        Size = scale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, Active = true, ClipsDescendants = true,
    })
    local function round(obj, radius)
        make("UICorner", obj, {CornerRadius = UDim.new(0, radius)})
        return obj
    end
    local function frame(parent, x, y, w, h, color)
        return make("Frame", parent, {
            Position = offset(x, y), Size = offset(w, h), BorderSizePixel = 0,
            BackgroundColor3 = color or ink, BackgroundTransparency = color and 0 or 1,
        })
    end
    local function text(parent, caption, x, y, w, h, size, color, font)
        return make("TextLabel", parent, {
            Text = caption, Position = offset(x, y), Size = offset(w, h),
            TextSize = size, Font = font or Enum.Font.GothamMedium,
            TextColor3 = color, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end
    local function button(parent, caption, x, y, w, h, color, bgColor, callback)
        local b = round(make("TextButton", parent, {
            Position = offset(x, y), Size = offset(w, h), BackgroundColor3 = bgColor,
            Text = caption, TextSize = 16, Font = Enum.Font.GothamBold, TextColor3 = color,
            BorderSizePixel = 0,
        }), 13)
        b.Activated:Connect(function()
            if stopped or isLeaving() then return end
            playClick()
            callback()
        end)
        return b
    end

    -- Each point moves within a small area. Only neighboring cells share edges.
    local function createBackdrop()
        local field = make("Frame", bg, {
            Name = "Constellation", Size = scale(1, 1), BackgroundTransparency = 1,
        })
        local nodes, edges = {}, {}
        local columns, rows, elapsed, pending = 0, 0, 0, 0
        local center = Vector2.new(0.5, 0.5)
        local function connect(a, b)
            local line = frame(field, 0, 0, 1, 1, rgb(157, 184, 209))
            line.AnchorPoint = center
            line.ZIndex = 1
            edges[#edges + 1] = {a = a, b = b, line = line}
        end

        local function populate(cols, count)
            field:ClearAllChildren()
            table.clear(nodes)
            table.clear(edges)
            columns, rows = cols, count
            local rng = Random.new(1428)
            for y = 1, rows do
                for x = 1, columns do
                    local i = #nodes + 1
                    local size = rng:NextInteger(2, 4)
                    local dot = round(frame(field, 0, 0, size, size, i % 7 == 0 and mint or white), 4)
                    dot.AnchorPoint = center
                    dot.ZIndex = 2
                    local point = {
                        dot = dot, x = x - 0.5 + rng:NextNumber(-0.25, 0.25),
                        y = y - 0.5 + rng:NextNumber(-0.25, 0.25),
                        phase = rng:NextNumber(0, math.pi * 2),
                        speed = rng:NextNumber(0.14, 0.31),
                    }
                    nodes[i] = point
                    if x > 1 then connect(point, nodes[i - 1]) end
                    if y > 1 then connect(point, nodes[i - columns]) end
                    if x > 1 and y > 1 then
                        if rng:NextNumber() < 0.5 then
                            connect(point, nodes[i - columns - 1])
                        else
                            connect(nodes[i - 1], nodes[i - columns])
                        end
                    end
                end
            end
        end

        local function draw()
            local size = bg.AbsoluteSize
            if size.X < 1 or size.Y < 1 then return end
            local spacing = math.clamp(math.sqrt(size.X * size.Y / 64), 100, 260)
            local cols = math.clamp(math.round(size.X / spacing), 3, 12)
            local count = math.clamp(math.round(size.Y / spacing), 3, 10)
            if cols ~= columns or count ~= rows then populate(cols, count) end
            local width, height = size.X / cols, size.Y / count
            local opacity = 1 - bg.BackgroundTransparency
            for _, point in ipairs(nodes) do
                local t = elapsed * point.speed + point.phase
                point.px = (point.x + 0.26 * math.cos(t)) * width
                point.py = (point.y + 0.26 * math.sin(t * 1.17)) * height
                point.dot.Position = offset(point.px, point.py)
                point.dot.BackgroundTransparency = 1 - opacity * (0.66 + 0.20 * math.sin(t * 2))
            end
            local radius = 1.55 * math.max(width, height)
            for _, edge in ipairs(edges) do
                local a, b, line = edge.a, edge.b, edge.line
                local dx, dy = b.px - a.px, b.py - a.py
                local length = math.sqrt(dx * dx + dy * dy)
                local visible = length < radius
                if line.Visible ~= visible then line.Visible = visible end
                if visible then
                    line.Position = offset(a.px + dx / 2, a.py + dy / 2)
                    line.Size = offset(length, 1)
                    line.Rotation = math.deg(math.atan2(dy, dx))
                    line.BackgroundTransparency = 1 - opacity * 0.42 * (1 - length / radius)
                end
            end
        end

        local render
        if Window.Animations then
            render = game:GetService("RunService").PreRender:Connect(function(dt)
                pending += dt
                if pending < 1 / 30 then return end
                elapsed += math.min(pending, 0.1)
                pending = 0
                draw()
            end)
        else
            bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
            bg:GetPropertyChangedSignal("BackgroundTransparency"):Connect(draw)
        end
        draw()
        return function()
            if render then render:Disconnect() end
        end
    end
    return gui, bg, round, frame, text, button, createBackdrop()
end

-- Purchase integration point. Keep the preview independent of plan and key data.
local function buyPremiumPlan()
end

local premiumView
local function showPremiumPlan()
    if activePlan ~= "Free" or stopped or premiumView or afkView or Window.ConfirmingUnload then return end
    local closing, disposed = false, false
    local gui, bg, round, frame, text, button, clearBackdrop = createDashboard("AreumPremium", function()
        return closing or disposed
    end)
    local rgb = Color3.fromRGB
    local white, soft = rgb(246, 248, 250), rgb(178, 185, 196)
    local mint, ink = rgb(135, 240, 208), rgb(14, 15, 18)
    local center = UDim2.fromScale(0.5, 0.5)
    local card = round(make("CanvasGroup", bg, {
        Name = "PremiumOffer", AnchorPoint = Vector2.new(0.5, 0.5),
        Size = px(510, 482), Position = UDim2.fromScale(0.5, 0.54),
        BackgroundColor3 = ink, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 5,
    }), 22)
    make("UIStroke", card, {Color = white, Transparency = 0.8, Thickness = 1})
    local fit = make("UIScale", card, {})
    local function layout()
        local size = bg.AbsoluteSize
        fit.Scale = math.clamp(math.min((size.X - 30) / 510, (size.Y - 30) / 482), 0.1, 1.18)
    end
    bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
    layout()

    local function icon(id, x, y, size)
        make("ImageLabel", card, {
            BackgroundTransparency = 1, Image = "rbxassetid://" .. id,
            ImageColor3 = id == "138880939782808" and rgb(255, 255, 255) or mint,
            Position = px(x, y), Size = px(size, size),
        })
    end
    local function label(caption, x, y, width, height, size, color, bold)
        local line = text(card, caption, x, y, width, height, size, color,
            bold and Enum.Font.GothamBold or Enum.Font.GothamMedium)
        line.TextXAlignment = Enum.TextXAlignment.Left
        return line
    end

    icon("138880939782808", 28, 27, 21)
    label("A R E U M   /   P R E M I U M", 59, 24, 330, 27, 13, mint, true)
    label("Lifetime access", 28, 63, 454, 48, 36, white, true)
    label("99 Robux", 28, 116, 145, 34, 26, mint, true)
    label("One payment. No renewals.", 178, 116, 304, 34, 16, soft)
    frame(card, 28, 171, 454, 1, rgb(49, 53, 60))

    local perks = {
        {"Auto-Farm +", "Choose more farming methods and fine-tune your speed."},
        {"Anti-Kick", "Disables coin touches while Autofarm is off."},
        {"Trading+  ·  Planned", "Compare item values in a clearer trade view before accepting."},
    }
    for i, perk in ipairs(perks) do
        local y = 189 + (i - 1) * 62
        icon("77216915657818", 28, y + 3, 19)
        label(perk[1], 59, y, 427, 23, 17, white, true)
        local detail = label(perk[2], 59, y + 23, 427, 22, 15, soft)
        detail.TextScaled = true
        make("UITextSizeConstraint", detail, {MinTextSize = 11, MaxTextSize = 15})
    end
    text(card, "Preview only. No Robux will be charged.", 20, 374, 470, 24, 14, soft)

    local view = {}
    premiumView = view
    local wasEnabled = Window.ScreenGui.Enabled
    function view.destroy()
        if disposed then return end
        disposed = true
        clearBackdrop()
        gui:Destroy()
        premiumView = nil
        if not stopped and not Window.Destroyed then Window.ScreenGui.Enabled = wasEnabled end
    end

    local function close(buy)
        if closing or disposed then return end
        closing = true
        local function finish()
            if disposed then return end
            view.destroy()
            if buy and not stopped then
                buyPremiumPlan()
                Window:Notify({
                    Title = "Buy link copied (preview)",
                    Description = "No live purchase link is configured. Your clipboard is unchanged.",
                    Icon = "Info", Duration = 5,
                })
            end
        end
        if not Window.Animations then finish() return end
        Window.ScreenGui.Enabled = wasEnabled
        animate(bg, 0.26, {BackgroundTransparency = 1})
        local exit = animate(card, 0.26, {GroupTransparency = 1, Position = UDim2.fromScale(0.5, 0.54)})
        exit.Completed:Once(finish)
    end

    button(card, "Cancel", 28, 406, 134, 52, white, rgb(35, 38, 45), function() close(false) end)
    button(card, "Buy Premium  ·  99 Robux", 174, 406, 308, 52, ink, mint, function() close(true) end)
    if Window.Animations then
        local opening = animate(bg, 0.32, {BackgroundTransparency = 0})
        opening.Completed:Once(function(state)
            if not disposed and not closing and state == Enum.PlaybackState.Completed then
                Window.ScreenGui.Enabled = false
            end
        end)
        animate(card, 0.38, {GroupTransparency = 0, Position = center})
    else
        Window.ScreenGui.Enabled = false
        bg.BackgroundTransparency, card.GroupTransparency, card.Position = 0, 0, center
    end
end


-- One catalog drives both the dropdown and the AFK dashboard.
local farmModes = {"Teleport to Coins", "Tween to Coins", "Hidden Tween to Coins"}
local collectionMethods = {"Closest", "Random"}
local premiumModes = {
    ["Hidden Tween to Coins"] = true,
}

local function modeLocked(mode)
    return premiumModes[mode] == true and not hasPremium(activePlan)
end

local function createAfkView()
    local rgb, offset, scale = Color3.fromRGB, UDim2.fromOffset, UDim2.fromScale
    local white, soft = rgb(246, 248, 250), rgb(174, 181, 192)
    local mint, lilac = rgb(135, 240, 208), rgb(198, 187, 255)
    local ink, tile = rgb(14, 15, 18), rgb(30, 32, 38)
    local leaving = false
    local gui, bg, round, frame, text, button, clearBackdrop = createDashboard("AreumAFK", function()
        return leaving
    end)
    local renderingPaused = false
    local function pauseRendering(pause)
        if renderingPaused == pause then return end
        local ok, err = pcall(function()
            game:GetService("RunService"):Set3dRenderingEnabled(not pause)
        end)
        if ok then
            renderingPaused = pause
        else
            warn("[Areum] Could not change 3D rendering: " .. tostring(err))
        end
    end
    gui.Destroying:Connect(function() pauseRendering(false) end)
    local function outline(object, color, transparency)
        return make("UIStroke", object, {
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Color = color, Transparency = transparency, Thickness = 1,
        })
    end

    local body = make("CanvasGroup", bg, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.55),
        BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 5,
    })
    local fit = make("UIScale", body, {Scale = 1})
    local intro = frame(body, 0, 0, 520, 132)
    local brand = round(frame(intro, 143, 1, 234, 28, ink), 14)
    outline(brand, white, 0.83)
    local indicator = round(frame(brand, 17, 10, 8, 8, mint), 4)
    text(brand, "A R E U M    /    " .. activePlan:upper(), 24, 0, 196, 28, 13, white)
    local title = text(intro, "", 0, 30, 520, 62, 44, white, Enum.Font.GothamBold)
    title.TextStrokeColor3 = rgb(0, 0, 0)
    title.TextStrokeTransparency = 0.3
    local strip = frame(intro, 0, 95, 520, 35, rgb(8, 11, 12))
    frame(intro, 0, 94, 520, 1, mint).BackgroundTransparency = 0.67
    frame(intro, 0, 130, 520, 1, mint).BackgroundTransparency = 0.67
    strip.ClipsDescendants = true
    local track = frame(strip, -150, 0, 750, 35)
    for i = 0, 4 do
        text(track, "AFK MODE", i * 150, 0, 128, 35, 14, mint, Enum.Font.GothamBold)
        round(frame(track, i * 150 + 135, 14, 7, 7, mint), 4)
    end
    local ticker
    if Window.Animations then
        ticker = TweenService:Create(track, TweenInfo.new(4.5, Enum.EasingStyle.Linear,
            Enum.EasingDirection.InOut, -1), {Position = offset(0, 0)})
        ticker:Play()
    end

    local stats = frame(body, 0, 148, 520, 92)
    local counters = {}
    for i, spec in ipairs({{"CoinsGained", "Coins Gained"}, {"XPGained", "XP Gained"}, {"RoundsWon", "Rounds Won"}}) do
        local card = round(frame(stats, (i - 1) * 176 + 1, 1, 166, 90, ink), 13)
        outline(card, white, 0.85)
        text(card, spec[2], 0, 10, 166, 22, 15, soft)
        counters[spec[1]] = text(card, "0", 4, 33, 158, 44, 30, white, Enum.Font.GothamBold)
    end

    local controls = round(frame(body, 0, 258, 520, 324, ink), 16)
    outline(controls, white, 0.84)
    local toggle = button(controls, "", 16, 16, 488, 54, ink, mint, function()
        runtime.Set("autofarm_process", not parameters.autofarm_process)
    end)
    local hint = text(controls, "Autofarm strategy", 12, 76, 496, 34, 15, soft)
    local choices, borders = {}, {}
    for row, option in ipairs(farmModes) do
        local y = 110 + (row - 1) * 42
        local choice = button(controls, option, 16, y, 488, 36, white, tile, function()
            if modeLocked(option) then
                hint.Text, hint.TextColor3 = "Premium required for this strategy.", rgb(255, 160, 177)
                return
            end
            hint.Text, hint.TextColor3 = "Autofarm strategy", soft
            runtime.Set("autofarm_mode", option)
        end)
        choice.TextSize = 15
        if premiumModes[option] then
            make("ImageLabel", choice, {
                Name = "PremiumStar", Image = "rbxassetid://138880939782808",
                BackgroundTransparency = 1, ImageColor3 = Color3.new(1, 1, 1),
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
                Size = offset(16, 16),
            })
        end
        if modeLocked(option) then choice.TextColor3 = rgb(154, 158, 168) end
        borders[option] = outline(choice, mint, 1)
        choices[option] = choice
    end
    text(controls, "Collection Method", 16, 236, 488, 34, 15, soft)
    local methodButtons, methodBorders = {}, {}
    for i, method in ipairs(collectionMethods) do
        local choice = button(controls, method, 16 + (i - 1) * 248, 270, 240, 38, white, tile, function()
            runtime.Set("collection_method", method)
        end)
        choice.TextSize = 15
        methodButtons[method] = choice
        methodBorders[method] = outline(choice, mint, 1)
    end
    local leave = button(body, "Leave AFK Mode", 0, 600, 520, 64, white, rgb(22, 23, 27), function()
        runtime.Set("afk_mode", false)
    end)
    leave.TextSize = 19
    outline(leave, white, 0.73)

    local function layout()
        local size = bg.AbsoluteSize
        local wide = size.X > size.Y * 1.82
        local w, h = wide and 1064 or 520, wide and 406 or 664
        body.Size = offset(w, h)
        fit.Scale = math.clamp(math.min((size.X - 32) / w, (size.Y - 32) / h), 0.1, 1.35)
        intro.Position = offset(0, wide and 78 or 0)
        stats.Position = offset(0, wide and 229 or 148)
        controls.Position = wide and offset(544, 0) or offset(0, 258)
        leave.Position = wide and offset(544, 342) or offset(0, 600)
    end
    bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
    layout()

    local function tint(object, property, value)
        if Window.Animations and not leaving then
            animate(object, 0.22, {[property] = value})
        else
            object[property] = value
        end
    end
    local lastOn, lastStrategy, lastMethod
    local function refresh()
        local on = parameters.autofarm_process == true
        if lastOn ~= on then
            lastOn = on
            title.Text = on and "AUTO FARM IS ON" or "AUTO FARM IS OFF"
            tint(title, "TextColor3", on and mint or white)
            tint(indicator, "BackgroundColor3", on and mint or soft)
            toggle.Text = on and "Stop Auto Farm" or "Enable Auto Farm"
            tint(toggle, "BackgroundColor3", on and rgb(255, 169, 170) or mint)
        end
        if lastStrategy ~= parameters.autofarm_strategy then
            lastStrategy = parameters.autofarm_strategy
            for option, b in pairs(choices) do
                local selected = option == lastStrategy
                tint(b, "BackgroundColor3", selected and rgb(22, 51, 45) or tile)
                tint(borders[option], "Transparency", selected and 0.18 or 1)
            end
        end
        if lastMethod ~= parameters.collection_method then
            lastMethod = parameters.collection_method
            for method, choice in pairs(methodButtons) do
                local selected = method == lastMethod
                tint(choice, "BackgroundColor3", selected and rgb(22, 51, 45) or tile)
                tint(methodBorders[method], "Transparency", selected and 0.18 or 1)
            end
        end
        for key, label in pairs(counters) do
            local value = tostring(runtime.Stats[key] or 0)
            if label.Text ~= value then label.Text = value end
        end
    end

    local view = {}
    local revision = 0
    local function transition(open)
        revision += 1
        local token = revision
        leaving = not open
        if leaving then pauseRendering(false) end
        local duration = Window.Animations == false and 0 or (open and 0.42 or 0.32)
        if leaving then Window.ScreenGui.Enabled = true end
        local function finish()
            if stopped or token ~= revision then return end
            if open then
                Window.ScreenGui.Enabled = false
                pauseRendering(true)
            else
                view.destroy()
                afkView = nil
            end
        end
        if duration == 0 then
            bg.BackgroundTransparency = open and 0 or 1
            body.GroupTransparency = bg.BackgroundTransparency
            body.Position = scale(0.5, 0.5)
            finish()
            return
        end
        animate(bg, duration, {BackgroundTransparency = open and 0 or 1})
        local motion = animate(body, duration, {
            Position = scale(0.5, open and 0.5 or 0.55), GroupTransparency = open and 0 or 1,
        })
        motion.Completed:Once(function(state)
            if state == Enum.PlaybackState.Completed then finish() end
        end)
    end
    function view.destroy()
        revision += 1
        pauseRendering(false)
        clearBackdrop()
        if ticker then ticker:Cancel() end
        gui:Destroy()
    end
    function view.update(enabled)
        if enabled then refresh() end
        if (enabled and leaving) or (not enabled and not leaving) then transition(enabled) end
    end
    refresh()
    transition(true)
    return view
end

local function stopSession()
    if stopped then return end
    if runtime.Running then syncSessionStats(parameters.autofarm_process, true) end
    stopped = true
    runtime.Running = false
    if returnFromPickup then returnFromPickup() end
    if clearCoins then clearCoins() end
    updateCoins, clearCoins, stopCoins, syncAntiKick, pauseCoinTravel = nil, nil, nil, nil, nil
    runtime.finished_collecting, runtime.all_session_coins_collected = nil, nil
    if premiumView then premiumView.destroy() end
    if clearNavigation then
        clearNavigation()
        updateNavigation, clearNavigation, goToLobby = nil, nil, nil
    end
    if afkView then
        afkView.destroy()
        afkView = nil
    end
    runtime.Stats = nil
    if clearEffects then
        clearEffects()
        updateEffects, clearEffects = nil, nil
    end
    runtime.LocalRole = nil
    roleBox = nil
    setShaders(false)
    setFullbright(false)
    restoreSky()
    restoreClock()
    markVisualChange = nil
    if loopThread and loopThread ~= coroutine.running() and coroutine.status(loopThread) == "suspended" then
        task.cancel(loopThread)
    end
    loopThread = nil
    if cancelAutoSave then cancelAutoSave() end
    cancelAutoSave = nil

    -- An older session must never erase the globals of its replacement.
    if _G.AreumMM2 == runtime then _G.AreumMM2 = nil end
    table.clear(parameters)
    table.clear(actions)
    table.clear(playerIds)
    table.clear(playerLabels)
    table.clear(captionBindings)
    table.clear(entries)
    table.clear(settings)
    runtime.SelectedUserId = nil
    runtime.Plan = nil
    runtime.Tick = 0
    runtime.Unload = nil
    runtime.Set = nil
    initializeProfiles, flushBeforeExit = nil, nil
end

local function attachSession(window)
    runtime.LoaderVersion = LOADER_VERSION
    runtime.Plan = activePlan
    _G.AreumMM2 = runtime

    -- The library routes both explicit unload and ScreenGui destruction here.
    local destroy = window.Destroy
    function window:Destroy(fromGui)
        stopSession()
        destroy(self, fromGui)
    end

    window.Unload = window.Destroy
    runtime.Unload = function()
        if stopped then return end
        if flushBeforeExit and not flushBeforeExit() then return end
        window:Destroy()
    end
end

-- Main loop ----------------------------------------------------------------

local function refreshRole()
    local player = Players.LocalPlayer
    local role = DetermineRole(player, player.Character)
    if runtime.LocalRole == role then return end
    runtime.LocalRole = role
    if roleBox then setCaption(roleBox, colorRoles(role)) end
end

-- Selection diagnostics only. These buttons print usernames to the console.
local function selectionNotice(title, description)
    Window:Notify({
        Title = title,
        Description = description,
        Icon = "Info",
        Duration = 3,
    })
end

local function killPlayer(player: Player, character: Model, user: Player, user_character: Model)
    task.spawn(function()
        if player:GetAttribute("Alive") == true and player.Character then
            
            local knife = user.Backpack:FindFirstChild("Knife") or user.Character:FindFirstChild("Knife")

            if user_character then 

                task.spawn(function()
                    for v = 1, 2 do
                        if stopped then return end
                        user_character.Humanoid:EquipTool(knife)
                        task.wait(0.15)
                        if stopped then return end
                        user_character.Knife:Activate()
                        task.wait(0.75)
                    end
                end)

                task.spawn(function()
                    for i = 1, 20 do
                        if stopped then return end
                        character.HumanoidRootPart.CFrame = user_character.HumanoidRootPart.CFrame * CFrame.new(0, 0, -2)
                        task.wait(0.1)
                    end
                end)
            end
            
        else
            selectionNotice("Player is already Dead", "Please select a player currently alive.")
        end
    end)
end

-- The existing action is asynchronous. Report whether any target was dispatched.
killEveryone = function(user, character)
    if not character or user.Character ~= character or user:GetAttribute("Alive") ~= true
        or DetermineRole(user, character) ~= "Murderer"
        or not character:FindFirstChild("HumanoidRootPart") then return false end
    local started = false
    for _, player in ipairs(Players:GetPlayers()) do
        local target = player.Character
        if player ~= user and player:GetAttribute("Alive") == true
            and target and target:FindFirstChild("HumanoidRootPart") then
            killPlayer(player, target, user, character)
            started = true
        end
    end
    return started
end

local function doAction(values, clicks)
    if runtime.LocalRole ~= "Murderer" then
        selectionNotice("Murderer required", "You must be the Murderer to use this function.")
        return
    end

    local user = game:GetService("Players").LocalPlayer

    if clicks.kill_player then
        local id = runtime.SelectedUserId
        local player = id and Players:GetPlayerByUserId(id)
        local character = player.Character
        local user_character = user.Character or user.CharacterAdded:Wait()
        if player and player ~= Players.LocalPlayer then
            killPlayer(player, character, user, user_character)
        else
            selectionNotice("Selection required", "Please select a player currently in the server.")
        end
    end

    if clicks.kill_role then
        local role = values.kill_role
        if role ~= "Sheriff" and role ~= "Innocents" then
            selectionNotice("Selection required", "Please select a role first.")
            return
        end

        local label = role == "Innocents" and "Innocent" or role
        local alive_players = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= Players.LocalPlayer and DetermineRole(player, player.Character) == label then
                table.insert(alive_players, player)
            end
        end
        if #alive_players == 0 then
            selectionNotice("No matches", "No players currently match the selected role.")
        else
            for _, player in pairs(alive_players) do
                task.spawn(function()
                    local character = player.Character
                    local user_character = user.Character or user.CharacterAdded:Wait()
                    if player and player ~= Players.LocalPlayer then
                        killPlayer(player, character, user, user_character)
                    else
                        selectionNotice("Selection required", "Please select a player currently in the server.")
                    end
                end)
            end
        end
    end

    if clicks.kill_everyone and not killEveryone(user, user.Character) then
        selectionNotice("Action unavailable", "Check your role and whether other players are alive.")
    end

end

-- Teleports and spectating only move the local character or its camera.
local function createNavigation()
    local me = Players.LocalPlayer
    local random = Random.new()
    local cameraState, watchedHumanoid, deathConnection
    local lastPosition, previousAlive, nextLobbyCheck
    local activeMode

    local function getRoot(player)
        local character = player and player.Character
        if not character or not character:IsDescendantOf(workspace) then return end
        local human = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        if human and human.Health > 0 and root and root:IsA("BasePart") then
            return root, human
        end
    end

    local function findPlayer(id, role)
        if role then
            if role == "None" then return nil end
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= me and DetermineRole(player, player.Character) == role and getRoot(player) then
                    return player
                end
            end
        elseif id and id ~= me.UserId then
            return Players:GetPlayerByUserId(id)
        end
        return nil
    end

    local function mapKey(value)
        return tostring(value):lower():gsub("[^%w]", "")
    end

    local function findMap(selected)
        for _, map in ipairs(workspace:GetChildren()) do
            local id = map:GetAttribute("MapID")
            if id ~= nil and map:IsA("Model") then
                local label = type(id) == "string" and id:find("%a") and id or map.Name
                if not selected or mapKey(label) == mapKey(selected) then return map end
            end
        end
    end

    -- Maps and RegularLobby both store their spawn parts under Spawns.
    local function spawnPoints(location)
        local points = {}
        local container = location and location:FindFirstChild("Spawns")
        if container then
            for _, point in ipairs(container:GetDescendants()) do
                if point:IsA("BasePart") then table.insert(points, point) end
            end
        end
        return points
    end

    local function moveTo(position)
        local root = getRoot(me)
        if not root then
            selectionNotice("Teleport", "Wait for your character to spawn.")
            return false
        end
        local character = me.Character
        -- Translate the whole character without inheriting the target rotation.
        local offset = position - root.Position
        character:PivotTo(character:GetPivot() + offset)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        return true
    end

    local function goToSpawn(location, stay)
        local points = spawnPoints(location)
        if #points == 0 then
            selectionNotice("Teleport", "No spawn point is available here.")
            if stay then runtime.Set("stay_in_lobby", false) end
            return
        end
        local point = points[random:NextInteger(1, #points)]
        moveTo(point.Position + Vector3.new(0, 3, 0))
    end

    local function lobbySpawn(stay)
        goToSpawn(workspace:FindFirstChild("RegularLobby"), stay)
    end

    local function rememberDeath()
        if hasPremium(activePlan) and lastPosition then
            runtime.LastDeathCFrame = lastPosition
        end
    end

    local function trackDeath()
        if not hasPremium(activePlan) then return end
        local root, human = getRoot(me)
        local alive = me:GetAttribute("Alive")
        if previousAlive == true and alive == false then rememberDeath() end
        previousAlive = alive
        if not human then return end
        if watchedHumanoid ~= human then
            if deathConnection then deathConnection:Disconnect() end
            watchedHumanoid = human
            lastPosition = nil
            deathConnection = human.Died:Connect(rememberDeath)
        end
        if alive ~= false then lastPosition = root.CFrame end
    end

    local function teleport(values, clicks)
        if clicks.tp_lobby then
            lobbySpawn()
        elseif clicks.tp_map or clicks.tp_selected_map then
            local selected = clicks.tp_selected_map and values.select_map_tp or nil
            if selected == "None" then
                selectionNotice("Teleport", "Please select a map first.")
                return
            end
            local map = findMap(selected)
            if map then
                goToSpawn(map)
            else
                selectionNotice("Teleport", "That map is currently unavailable.")
            end
        elseif clicks.tp_player or clicks.tp_role then
            local role = clicks.tp_role and values.tp_role_select or nil
            local player = findPlayer(runtime.TeleportUserId, role)
            local target = getRoot(player)
            if target then
                moveTo(target.Position - target.CFrame.LookVector * 4)
            else
                selectionNotice("Teleport", "Choose an available player or role.")
            end
        elseif clicks.tp_death_pos and hasPremium(activePlan) then
            if runtime.LastDeathCFrame then
                moveTo(runtime.LastDeathCFrame.Position)
            else
                selectionNotice("Teleport", "No death position recorded this session.")
            end
        end
    end

    local function restoreCamera()
        if cameraState then
            local camera = cameraState.camera
            local subject = cameraState.subject
            if not subject or not subject.Parent or cameraState.localSubject then
                subject = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
            end
            if camera.Parent then
                if subject then camera.CameraSubject = subject end
                camera.CameraType = cameraState.kind
            end
        end
        cameraState, activeMode, runtime.SpectatingUserId = nil, nil, nil
    end

    local function spectate(values)
        if values.spectate and values.spectate_role then
            local rejected = activeMode == "spectate_role" and "spectate" or "spectate_role"
            runtime.Set(rejected, false)
            selectionNotice("Spectate", "Turn off the current spectate mode before switching.")
        end
        local mode = values.spectate and "spectate" or (values.spectate_role and "spectate_role")
        if not mode then
            if cameraState then restoreCamera() end
            return
        end
        local role = mode == "spectate_role" and values.spectate_role_select or nil
        local player = findPlayer(runtime.SpectateUserId, role)
        local _, human = getRoot(player)
        if not human then
            runtime.Set(mode, false)
            restoreCamera()
            selectionNotice("Spectate", "Choose an available player or role.")
            return
        end
        local camera = workspace.CurrentCamera
        if not camera then return end
        if cameraState and cameraState.camera ~= camera then restoreCamera() end
        if not cameraState then
            local subject = camera.CameraSubject
            cameraState = {camera = camera, kind = camera.CameraType, subject = subject,
                localSubject = subject and me.Character and subject:IsDescendantOf(me.Character)}
        end
        activeMode, runtime.SpectatingUserId = mode, player.UserId
        if camera.CameraType ~= Enum.CameraType.Custom then camera.CameraType = Enum.CameraType.Custom end
        if camera.CameraSubject ~= human then camera.CameraSubject = human end
    end

    local function update(values, clicks)
        trackDeath()
        spectate(values)
        if values.stay_in_lobby then
            if clicks.tp_map or clicks.tp_selected_map or clicks.tp_role or clicks.tp_player or clicks.tp_death_pos then
                selectionNotice("Teleport", "Disable Stay In Lobby before leaving the lobby.")
            end
            local root = getRoot(me)
            if root and (clicks.tp_lobby or not nextLobbyCheck or os.clock() >= nextLobbyCheck) then
                local lobby = workspace:FindFirstChild("RegularLobby")
                local inside = false
                if lobby and lobby:IsA("Model") and nextLobbyCheck then
                    local box, size = lobby:GetBoundingBox()
                    local pos = box:PointToObjectSpace(root.Position)
                    inside = math.abs(pos.X) <= size.X/2 + 4 and math.abs(pos.Z) <= size.Z/2 + 4
                        and math.abs(pos.Y) <= size.Y/2 + 10
                elseif nextLobbyCheck then
                    for _, point in ipairs(spawnPoints(lobby)) do
                        if (root.Position - point.Position).Magnitude < 75 then inside = true break end
                    end
                end
                if clicks.tp_lobby or not inside then goToSpawn(lobby, true) end
                nextLobbyCheck = os.clock() + 1
            end
        else
            nextLobbyCheck = nil
            teleport(values, clicks)
        end
    end

    local function clear()
        if deathConnection then deathConnection:Disconnect() end
        restoreCamera()
        runtime.TeleportUserId, runtime.SpectateUserId, runtime.LastDeathCFrame = nil, nil, nil
    end
    return update, clear, lobbySpawn
end

-- Tween strategy. The bag confirms gains, even if a coin disappears before touch fires.
local function createCoinTracker()
    local player = Players.LocalPlayer
    local path = {"MainGUI", "Game", "CoinBags", "Container", "SnowToken", "CurrencyFrame", "Icon", "Coins"}
    local baseSpeed = 16
    local label, labelChanged, lastCount
    local root, container, target, tween, touch, completed, markerRemoved
    local lastPickup, arrived, speed, destination, contact, confirmed
    local running = false
    local collected = setmetatable({}, {__mode = "k"})
    local retryAfter = setmetatable({}, {__mode = "k"})
    local roundContainer, pendingCoin, pendingUntil
    local simulation, addedPart
    local originalCollision = {}
    local hidden, activeMode
    local randomTarget
    local coinRandom = Random.new()

    local function alive()
        return player:GetAttribute("Alive") == true
    end

    -- Only the local avatar is affected. Restore normal floor contact between moves.
    local function restoreCollision()
        traveling = false
        if simulation then simulation:Disconnect() end
        if addedPart then addedPart:Disconnect() end
        simulation, addedPart = nil, nil
        for part, previous in pairs(originalCollision) do
            if part.Parent then part.CanCollide = previous end
        end
        table.clear(originalCollision)
    end

    local function beginTravel(character)
        traveling = true
        releaseNoclip()
        local function track(part)
            if part:IsA("BasePart") and originalCollision[part] == nil then
                originalCollision[part] = part.CanCollide
            end
        end
        addedPart = character.DescendantAdded:Connect(track)
        for _, part in ipairs(character:GetDescendants()) do track(part) end
        local function step()
            if stopped or not running or not alive() or player.Character ~= character
                or not root or root.Parent ~= character then
                restoreCollision()
                return
            end
            for part, previous in pairs(originalCollision) do
                if not part:IsDescendantOf(character) then
                    if part.Parent then part.CanCollide = previous end
                    originalCollision[part] = nil
                elseif part.CanCollide then
                    part.CanCollide = false
                end
            end
            -- Do not carry falling or sideways momentum into the next landing.
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            if hidden and hidden.hold and not returnFromPickup then root.CFrame = hidden.hold end
        end
        simulation = game:GetService("RunService").PreSimulation:Connect(step)
        step()
    end


    local function getLabel()
        local node = playerGui
        for _, name in ipairs(path) do
            node = node:FindFirstChild(name)
            if not node then return nil end
        end
        if node:IsA("TextLabel") then return node end
    end

    local function getContainer()
        if container then
            local map = container.Parent
            if map and map.Parent == workspace and map:GetAttribute("MapID") ~= nil
                and container.Name == "CoinContainer" then return container, map end
        end
        -- The container may replicate several ticks after the map.
        local pendingMap
        for _, map in ipairs(workspace:GetChildren()) do
            if map:IsA("Model") and map:GetAttribute("MapID") ~= nil then
                local folder = map:FindFirstChild("CoinContainer")
                if folder then return folder, map end
                pendingMap = map
            end
        end
        return nil, pendingMap
    end

    -- Watch the container independently of character life and coin availability.
    local watched, coinAdded, coinRemoved
    local originals = {}
    local function suppressTouch(coin)
        if not watched or coin.Parent ~= watched or coin.Name ~= "Coin_Server"
            or not coin:IsA("BasePart") or originals[coin] then return end
        local record = {canTouch = coin.CanTouch}
        originals[coin] = record
        coin.CanTouch = false
        record.changed = coin:GetPropertyChangedSignal("CanTouch"):Connect(function()
            if originals[coin] == record and coin.CanTouch then coin.CanTouch = false end
        end)
    end
    local function restoreTouch(coin)
        local record = originals[coin]
        if not record then return end
        originals[coin] = nil
        record.changed:Disconnect()
        if coin.CanTouch ~= record.canTouch then coin.CanTouch = record.canTouch end
    end
    local function setAntiKick(values)
        local folder
        if values and hasPremium(activePlan) and values.anti_kick and not values.autofarm_process then
            folder = getContainer()
        end
        if watched == folder then return end
        if watched then
            coinAdded:Disconnect()
            coinRemoved:Disconnect()
            for coin in pairs(originals) do restoreTouch(coin) end
        end
        watched = folder
        if watched then
            coinAdded = watched.ChildAdded:Connect(suppressTouch)
            coinRemoved = watched.ChildRemoved:Connect(restoreTouch)
            for _, coin in ipairs(watched:GetChildren()) do suppressTouch(coin) end
        end
    end

    local function cancelMove(keepHidden)
        if markerRemoved then
            markerRemoved:Disconnect()
            markerRemoved = nil
        end
        if touch then touch:Disconnect() end
        if completed then completed:Disconnect() end
        if tween then
            tween:Cancel()
            tween:Destroy()
        end
        if not keepHidden then
            hidden = nil
            restoreCollision()
        end
        touch, completed, tween, target = nil, nil, nil, nil
        arrived, destination, contact, confirmed = nil, nil, nil, false
    end

    local function resetRoute()
        cancelMove()
        randomTarget = nil
        root, container, lastPickup = nil, nil, nil
        pendingCoin, pendingUntil = nil, nil
    end

    local function resetRound()
        resetRoute()
        roundContainer = nil
        table.clear(collected)
        table.clear(retryAfter)
    end

    local function stop()
        running = false
        resetRoute()
    end

    -- Losing Alive pauses this round without changing the saved toggle.
    local aliveChanged = player:GetAttributeChangedSignal("Alive"):Connect(function()
        if not alive() then
            running = false
            resetRound()
        end
    end)
    local removing = player.CharacterRemoving:Connect(stop)

    local pausedAtLimit = false
    local function finish(count)
        if pausedAtLimit or not running or not alive() then return end
        pausedAtLimit = true
        if returnFromPickup then returnFromPickup() end
        stop()
        local callback = runtime.finished_collecting
        local total = runtime.all_session_coins_collected
        if type(callback) == "function" then
            task.spawn(function()
                if stopped then return end
                local ok, err = pcall(callback, count, total)
                if not ok then warn("[Areum] finished_collecting: " .. tostring(err)) end
            end)
        end
    end

    local function readBag()
        if stopped or not label or not label:IsDescendantOf(playerGui) then return nil end
        local plain = label.Text:gsub("<[^>]*>", "")
        local digits = plain:match("%d+")
        local count = digits and tonumber(digits)
        if not count then return nil end
        local before = lastCount
        lastCount = count
        if before and count > before then
            runtime.all_session_coins_collected += count - before
            runtime.Stats.CoinsGained = runtime.all_session_coins_collected
            if running and alive() then
                local now = os.clock()
                if target and not confirmed and root and (contact or arrived
                    or (root.Position - target.Position).Magnitude <= 4) then
                    collected[target] = true
                    confirmed = true
                    lastPickup = contact or arrived or now
                elseif pendingCoin and now <= pendingUntil then
                    collected[pendingCoin] = true
                    pendingCoin, pendingUntil = nil, nil
                    lastPickup = lastPickup or now
                end
            end
        elseif before and count < before then
            resetRound()
        end
        if count < parameters.farm_coin_amount then
            pausedAtLimit = false
        elseif running and alive() then
            finish(count)
        end
        return count
    end


    local function observeBag()
        if not label or not label:IsDescendantOf(playerGui) then
            if labelChanged then labelChanged:Disconnect() end
            label, labelChanged = getLabel(), nil
            if not label then return nil end
            labelChanged = label:GetPropertyChangedSignal("Text"):Connect(readBag)
        end
        return readBag()
    end

    local function available(coin)
        return container ~= nil and coin.Parent == container
            and coin.Name == "Coin_Server" and coin:IsA("BasePart")
            and coin:FindFirstChild("TouchInterest") ~= nil
    end

    local function releaseUnavailable()
        if not confirmed and root and (contact or arrived or (root.Position - target.Position).Magnitude <= 4) then
            -- A delayed bag update can still confirm this pickup.
            pendingCoin, pendingUntil = target, os.clock() + 0.75
        end
        cancelMove()
    end

    local function eligible(coin, now)
        return available(coin) and not collected[coin] and (retryAfter[coin] or 0) <= now
    end

    local function selectCoin(now)
        local random = parameters.collection_method == "Random"
        -- Keep the same draw throughout the distance-based wait.
        if random and randomTarget and eligible(randomTarget, now) then
            return randomTarget, (root.Position - randomTarget.Position).Magnitude
        end
        randomTarget = nil
        local best, shortest, count = nil, math.huge, 0
        for _, coin in ipairs(container:GetChildren()) do
            if not eligible(coin, now) then continue end
            if random then
                -- Reservoir sampling gives every eligible coin an equal chance.
                count += 1
                if coinRandom:NextInteger(1, count) == 1 then best = coin end
            else
                local distance = (root.Position - coin.Position).Magnitude
                if distance < shortest then best, shortest = coin, distance end
            end
        end
        if random and best then
            randomTarget = best
            return best, (root.Position - best.Position).Magnitude
        end
        return best, shortest
    end

    local function teleportToCoin(coin)
        if not available(coin) then return end
        target, destination = coin, coin.Position
        if root.CanTouch then
            touch = root.Touched:Connect(function(part)
                if target ~= coin or part ~= coin or contact then return end
                contact = os.clock()
                lastPickup = contact
            end)
        end
        root.CFrame = root.CFrame + (destination - root.Position)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        -- Start the cooldown even if the coin disappears before Touched fires.
        arrived = os.clock()
        lastPickup = arrived
    end

    local function travel(coin, distance, rate)
        if not available(coin) then return end
        target, speed, destination = coin, rate, coin.Position
        local moving = TweenService:Create(root,
            TweenInfo.new(math.max(distance / rate, 0.01), Enum.EasingStyle.Linear),
            {CFrame = root.CFrame + (destination - root.Position)})
        tween = moving
        markerRemoved = coin.ChildRemoved:Connect(function(child)
            if tween == moving and child.Name == "TouchInterest" and not available(coin) then
                releaseUnavailable()
            end
        end)
        -- Listen on the avatar so this tracker never creates a touch marker on the coin.
        if root.CanTouch then
            touch = root.Touched:Connect(function(part)
                if tween ~= moving or contact or part ~= coin then return end
                contact = os.clock()
                lastPickup = contact
            end)
        end
        completed = moving.Completed:Connect(function(state)
            if tween ~= moving then return end
            if state ~= Enum.PlaybackState.Completed or not alive() or not running
                or not root or root.Parent ~= player.Character then
                cancelMove()
                return
            end
            if not available(coin) then
                releaseUnavailable()
                return
            end
            local endpoint = coin.Position
            if (endpoint - destination).Magnitude > 0.1 and not confirmed then
                cancelMove()
                return
            end
            root.CFrame = root.CFrame + (destination - root.Position)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            arrived = os.clock()
            restoreCollision()
        end)
        beginTravel(player.Character)
        moving:Play()
    end

    -- Keep one lowered position between coins, including during the pickup cooldown.
    local function updateHidden(now, rate, map, bagReady)
        if not hidden then
            -- Alive can change before the server moves the character out of the lobby.
            local box, size = map:GetBoundingBox()
            local p = box:PointToObjectSpace(root.Position)
            if size.Magnitude == 0 or math.abs(p.X) > size.X / 2 + 5
                or math.abs(p.Z) > size.Z / 2 + 5 or math.abs(p.Y) > size.Y / 2 + 12 then return end
            hidden = {phase = "start"}
            beginTravel(player.Character)
        end
        local route = hidden
        local function move(phase, point, nextPhase)
            route.phase, route.hold = phase, nil
            local goal = root.CFrame + (point - root.Position)
            -- Only travel between coins follows the Tween Speed slider.
            local duration = if phase == "cross" then math.max((point - root.Position).Magnitude / rate, 0.01) else 0.1
            local moving = TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = goal})
            tween = moving
            completed = moving.Completed:Connect(function(state)
                if hidden ~= route or tween ~= moving then return end
                if state ~= Enum.PlaybackState.Completed or not running or not alive()
                    or not root or root.Parent ~= player.Character then
                    cancelMove()
                    return
                end
                completed:Disconnect()
                completed, tween = nil, nil
                moving:Destroy()
                root.CFrame = goal
                route.hold, route.phase = goal, nextPhase
                if nextPhase == "below" then
                    move("rise", destination, "pause")
                elseif nextPhase == "pause" then
                    arrived = os.clock()
                    task.delay(0.2, function()
                        while returnFromPickup and hidden == route do task.wait() end
                        if hidden ~= route or route.phase ~= "pause" then return end
                        move("return", destination + route.offset, "ready")
                    end)
                elseif nextPhase == "ready" and target then
                    local time = os.clock()
                    if not confirmed then
                        pendingCoin, pendingUntil = target, time + 0.75
                        retryAfter[target] = time + 1
                    end
                    if contact or confirmed then lastPickup = contact or arrived end
                    cancelMove(true)
                end
            end)
            moving:Play()
        end

        if route.phase == "cross" and not contact and not confirmed
            and (not available(target) or (target.Position - destination).Magnitude > 0.1) then
            route.hold, route.phase = root.CFrame, "ready"
            cancelMove(true)
        end
        if route.phase ~= "start" and route.phase ~= "ready" then return end
        route.offset = Vector3.new(0, -math.abs(parameters.hide_high), 0)
        if route.phase == "start" then
            move("lower", root.Position + route.offset, "ready")
            return
        end
        if not container or not bagReady then return end
        local coin, distance = selectCoin(now)
        if not coin or (lastPickup and now - lastPickup < distance / 25) then return end
        randomTarget = nil
        target, destination = coin, coin.Position
        if root.CanTouch then
            touch = root.Touched:Connect(function(part)
                if hidden == route and target == coin and part == coin and not contact then
                    contact = os.clock()
                    lastPickup = contact
                end
            end)
        end
        move("cross", destination + route.offset, "below")
    end

    local function update(values)
        setAntiKick(values)
        local mode = values.autofarm_mode
        if activeMode ~= mode then
            if running then stop() end
            activeMode = mode
        end
        local teleporting = mode == "Teleport to Coins"
        local enabled = values.autofarm_process and not values.stay_in_lobby
            and table.find(farmModes, mode) ~= nil and not modeLocked(mode)
        local character = player.Character
        local current = character and character:FindFirstChild("HumanoidRootPart")
        if not enabled or not alive() or not current or not current:IsDescendantOf(workspace) then
            if running then stop() end
            observeBag()
            return
        end

        -- Keep the toggle on and watch for a bag reset or a higher limit.
        if pausedAtLimit then
            observeBag()
            if pausedAtLimit then return end
        end
        local folder, map = getContainer()
        local hiddenMode = mode == "Hidden Tween to Coins"
        -- Use the map as the round identity so late coins do not trigger a second descent.
        local round = if hiddenMode then map else folder
        if not round then
            if running then stop() end
            observeBag()
            return
        end
        if round ~= roundContainer then
            resetRound()
            roundContainer = round
        elseif current ~= root then
            resetRoute()
        end
        root, container = current, folder
        running = true
        local count = observeBag()
        if not running or not root then return end
        if not count and not hiddenMode then stop() return end

        local now = os.clock()
        local rate = baseSpeed * math.clamp(tonumber(values.tween_speed) or 1, 0.5, 5)
        if hiddenMode then
            updateHidden(now, rate, map, count ~= nil)
            return
        end
        if target then
            if not available(target) then
                releaseUnavailable()
            elseif arrived then
                -- Wait briefly for a delayed label update, then retry a missed pickup later.
                if not confirmed and not contact and now - arrived < 0.25 then return end
                if not confirmed then
                    pendingCoin, pendingUntil = target, now + 0.75
                    retryAfter[target] = now + 1
                end
                if contact or confirmed then lastPickup = contact or arrived end
                cancelMove()
            elseif not confirmed and (speed ~= rate or (target.Position - destination).Magnitude > 0.1) then
                cancelMove()
            else
                return
            end
        end
        local coin, distance = selectCoin(now)
        if not coin then return end
        if teleporting then
            local multiplier = math.clamp(tonumber(values.teleport_speed_rate) or 1, 0.5, 4)
            local waitTime = (distance / 10) * multiplier
            if lastPickup and now - lastPickup < waitTime then return end
            randomTarget = nil
            teleportToCoin(coin)
            return
        end
        local waitTime = distance / 25
        if lastPickup and now - lastPickup < waitTime then return end
        randomTarget = nil
        travel(coin, distance, rate)
    end

    -- Preserve the current phase and round. A hidden position may lie outside
    -- the spawn bounds and must not go through the initial descent again.
    local function pauseForPickup()
        local moving = tween
        if not moving or moving.PlaybackState ~= Enum.PlaybackState.Playing then return end
        moving:Pause()
        return function()
            if not stopped and running and alive() and tween == moving
                and moving.PlaybackState == Enum.PlaybackState.Paused then
                moving:Play()
            end
        end
    end

    local function cleanup()
        setAntiKick(nil)
        stop()
        aliveChanged:Disconnect()
        removing:Disconnect()
        if labelChanged then labelChanged:Disconnect() end
        labelChanged, label = nil, nil
    end
    return update, cleanup, stop, setAntiKick, pauseForPickup
end


local function createRejoinCheck()
    local service = game:GetService("TeleportService")
    local pending, nextCheck = false, 0
    local function failed()
        if not pending or stopped then return end
        pending, nextCheck = false, os.clock() + 30
        Window:Notify({Title = "Rejoin failed", Description = "Checking player count again in 30 seconds.", Icon = "Info"})
    end
    Window:_connect(service.TeleportInitFailed, function(player, _, _, placeId)
        if player == Players.LocalPlayer and placeId == game.PlaceId then failed() end
    end)
    return function(values)
        if stopped or not hasPremium(activePlan) or not values.rejoin_on_player_count or pending then return end
        local now = os.clock()
        if now < nextCheck or not game:IsLoaded() then return end
        nextCheck = now + 1
        local threshold = tonumber(values.player_count)
        if not threshold or #Players:GetPlayers() >= threshold then return end
        pending = true
        task.spawn(function()
            local ok = pcall(function()
                service:Teleport(game.PlaceId, Players.LocalPlayer)
            end)
            if not ok then failed() end
        end)
    end
end

local nextIdleClick, idleWarning
local function updateIdleClick(enabled)
    if not enabled then
        nextIdleClick, idleWarning = nil, false
        return
    end
    local now = os.clock()
    if not nextIdleClick then nextIdleClick = now + 540 end
    if now < nextIdleClick then return end
    nextIdleClick = now + 540
    local ok = pcall(function()
        local user = game:GetService("VirtualUser")
        user:CaptureController()
        user:ClickButton2(Vector2.new())
    end)
    if not ok and not idleWarning then
        idleWarning = true
        Window:Notify({Title = "Anti-idle unavailable", Description = "Virtual input failed. Move or click manually to stay connected.", Icon = "Info"})
    end
end

local autoWatching, attemptedDrop, attempts, retryPickup = false, nil, 0, 0
local function collectDrop(values, manual)
    local auto = values.auto_collect_gun == true
    local justEnabled = auto and not autoWatching
    autoWatching = auto
    local drop, anchor = findDrop(auto or manual or values.esp_gun)
    if returnFromPickup then return true end
    if justEnabled or attemptedDrop ~= drop then
        attemptedDrop, attempts, retryPickup = drop, 0, 0
    end
    if not auto and not manual then return false end
    if not anchor then
        if manual or justEnabled then
            selectionNotice("Collect Gun", auto and "No gun dropped yet. Waiting for one." or "No gun is currently dropped.")
        end
        return false
    end
    if not manual and (attempts >= 3 or os.clock() < retryPickup) then return false end
    local player = Players.LocalPlayer
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("Alive") ~= true
        or DetermineRole(player, character) ~= "Innocent" then
        if manual then selectionNotice("Collect Gun", "You need to be alive and Innocent to collect the drop.") end
        return false
    end
    attempts += 1
    retryPickup = os.clock() + 1
    releaseNoclip()
    local origin = character:GetPivot()
    local velocity, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
    local resume = pauseCoinTravel()
    local function restore()
        if returnFromPickup ~= restore then return end
        returnFromPickup = nil
        if player.Character ~= character or root.Parent ~= character or humanoid.Health <= 0
            or player:GetAttribute("Alive") ~= true then return end
        local restored, err = pcall(function()
            character:PivotTo(origin)
            root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = velocity, spin
        end)
        if resume then resume() end
        if not restored then warn("[Areum] Pickup return failed:", err) end
    end
    returnFromPickup = restore
    task.delay(0.06, restore)
    local ok, err = pcall(function()
        character:PivotTo(origin + (anchor.Position - root.Position))
        root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
    end)
    if not ok then
        restore()
        warn("[Areum] Pickup interrupted:", err)
    end
    return true
end

local function mainLoop(values, clicks, elapsed)
    updateIdleClick(values.afk_mode)
    if collectDrop(values, clicks.collect_gun) then return end
    updateNavigation(values, clicks)
    updateCoins(values)
    refreshRole()
    if clicks.kill_player or clicks.kill_role or clicks.kill_everyone then doAction(values, clicks) end
    if values.afk_mode and not afkView then
        if premiumView then premiumView.destroy() end
        afkView = createAfkView()
    end
    if afkView then afkView.update(values.afk_mode == true) end
    updateEffects(values)
end

local function trackRoundRewards()
    local player = Players.LocalPlayer
    local storage = game:GetService("ReplicatedStorage")
    local map, sequence = nil, 0
    local function observeRound()
        if map or player:GetAttribute("Alive") ~= true then return end
        for _, child in ipairs(workspace:GetChildren()) do
            if child:IsA("Model") and child:GetAttribute("MapID") ~= nil then
                map = child
                sequence += 1
                break
            end
        end
    end
    Window:_connect(workspace.ChildRemoved, function(child)
        if child ~= map or stopped then return end
        map = nil
        local round, generation = sequence, statsGeneration
        local function current()
            return not stopped and _G.AreumMM2 == runtime and sequence == round
                and statsGeneration == generation
        end
        -- XP and survival may arrive separately. Credit each once per tracked round.
        task.spawn(function()
            local gotXP, gotResult = false, false
            for _, delay in ipairs({1, 2, 4}) do
                task.wait(delay)
                if not current() then return end
                local remotes = storage:FindFirstChild("Remotes")
                local gameplay = remotes and remotes:FindFirstChild("Gameplay")
                local remote = gameplay and gameplay:FindFirstChild("GetLastRoundRewards")
                if not remote or not remote:IsA("RemoteFunction") then continue end
                local ok, data = pcall(function() return remote:InvokeServer() end)
                if not current() then return end
                if not ok or type(data) ~= "table" then continue end
                local records = data.PlayerData
                local result = type(records) == "table" and records[player.Name]
                local xp = type(data.Rewards) == "table" and tonumber(data.Rewards.TotalEarnedXP)
                syncSessionStats(parameters.autofarm_process)
                if not current() then return end
                local changed = false
                if not gotXP and xp and xp >= 0 and xp < math.huge then
                    gotXP = true
                    runtime.Stats.XPGained += math.round(xp)
                    changed = true
                end
                if not gotResult and type(result) == "table" and type(result.Dead) == "boolean" then
                    gotResult = true
                    if not result.Dead then
                        runtime.Stats.RoundsWon += 1
                        changed = true
                    end
                end
                if changed then syncSessionStats(parameters.autofarm_process, true) end
                if gotXP and gotResult then return end
            end
        end)
    end)
    observeRound()
    return observeRound
end

-- A remote ban ends the session now. Only the acknowledgement remains interactive.
local function blockLoader(ban)
    if stopped or Window.Destroyed then return end
    local gui, main = Window.ScreenGui, Window.MainFrame
    Window.ConfirmingUnload = true
    Window.drag = nil
    stopSession()
    local focused = game:GetService("UserInputService"):GetFocusedTextBox()
    if focused and focused:IsDescendantOf(gui) then focused:ReleaseFocus(false) end
    for _, child in ipairs(gui:GetChildren()) do
        if child:IsA("GuiObject") then
            child.Interactable = false
            if child ~= Window.Root then child.Visible = false end
        end
    end
    for _, child in ipairs(Window.Root:GetChildren()) do
        if child:IsA("GuiObject") and child ~= main then child.Visible = false end
    end
    gui.Enabled = true
    Window.IsOpen = true
    Window:_tween(Window.WindowScale, "Scale", 1, 0)
    Window:_tween(main, "Size", Window.ExpandedSize or main.Size, 0)
    Window:_tween(main, "Position", UDim2.fromScale(0.5, 0.5), 0)
    main.Interactable = false
    main.Visible = true
    local shade = panel(main, px(0, 0), UDim2.fromScale(1, 1), "000000", 13)
    shade.BackgroundTransparency, shade.ZIndex = 0.28, 500
    local overlay = make("Frame", gui, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1000,
    })
    banPopup(overlay, ban, function()
        Window.ConfirmingUnload = false
        Window:Destroy()
    end)
end

local function createReleaseCheck()
    local nextCheck, pending, dismissed, card, advertised = 0, false, nil, nil, nil
    local function current()
        return not stopped and not Window.Destroyed and _G.AreumMM2 == runtime
    end
    local function offer(version)
        if dismissed == version or (card and advertised == version) then return end
        if card then card:Destroy() end
        advertised = version
        local surface, notice = popupSurface(Window.ScreenGui, 388, 174, Window.Animations, true)
        card = notice
        Window.UpdateNoticeHeight = 184
        Window:_layoutNotices()
        createHubLogo(surface, px(18, 15), 28)
        make("TextLabel", surface, {
            Position = px(56, 14), Size = dim(1, -74, 0, 30), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = Color3.fromHex("FFFFFF"),
            TextXAlignment = Enum.TextXAlignment.Left, Text = "Areum Hub update available",
        })
        local label = make("TextLabel", surface, {
            Position = px(18, 49), Size = dim(1, -36, 0, 52), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 14, TextWrapped = true,
            TextColor3 = Color3.fromHex("D5D5D5"), TextXAlignment = Enum.TextXAlignment.Left,
            Text = "You’re running version " .. LOADER_VERSION .. ". Reload to switch to version " .. version .. " or keep your current session open.",
        })
        local later = createAction(surface, "Later", px(18, 110), dim(0.5, -23, 0, 40), "232323", "FFFFFF")
        local reload = createAction(surface, "Reload", dim(0.5, 5, 0, 110), dim(0.5, -23, 0, 40), "F5F5F5", "080808")
        local loading = false
        later.Activated:Connect(function()
            if loading or not current() then return end
            dismissed, card = version, nil
            notice:Destroy()
            Window.UpdateNoticeHeight = nil
            Window:_layoutNotices()
        end)
        reload.Activated:Connect(function()
            if loading or not current() then return end
            loading, reload.Text = true, "Loading..."
            local ok, chunk = pcall(function()
                local source = game:HttpGet(releaseRoot .. "Loaders/AREUM-MM2.lua?v=" .. version)
                local build = tonumber(source:match("local%s+LOADER_VERSION%s*=%s*([%d%.]+)"))
                if not build or build < version then return nil end
                return loadstring(source, "@AREUM-MM2")
            end)
            if not current() or card ~= notice then return end
            if not ok or not chunk or (flushBeforeExit and not flushBeforeExit()) then
                label.Text = "Reload unavailable. Your current session is still running."
                loading, reload.Text = false, "Retry"
                return
            end
            Window:Destroy()
            task.defer(chunk)
        end)
    end
    return function(enabled)
        if not enabled then nextCheck = 0 return end
        if pending or os.clock() < nextCheck then return end
        local first = nextCheck == 0
        nextCheck, pending = os.clock() + 60, true
        task.defer(function()
            local ok, state, version = pcall(function()
                local data = loadLibrary({
                    name = "Areum Data", url = releaseRoot .. "AREUM-DATA.lua?t=" .. os.time(),
                }, function() end)
                local status = accessModule.new(data):Status()
                if status.ban then status.ban.Appeal = data.BanAppeal end
                return status, tonumber(data.LoaderVersion)
            end)
            pending = false
            if not current() then return end
            if ok and state.status == "banned" then
                blockLoader(state.ban)
                return
            end
            if not parameters.fetch_version then return end
            if ok and version and version > LOADER_VERSION and version < math.huge then
                offer(version)
            elseif first then
                local message = if ok and version then "No newer loader available."
                    else "Version unavailable. Retrying in 60 seconds."
                Window:Notify({Title = "Fetch Version", Description = message, Icon = "Info"})
            end
        end)
    end
end

local function startMainLoop()
    if stopped or loopThread then return end
    updateEffects, clearEffects, findDrop = createLocalEffects()
    updateNavigation, clearNavigation, goToLobby = createNavigation()
    updateCoins, clearCoins, stopCoins, syncAntiKick, pauseCoinTravel = createCoinTracker()
    local checkRejoin = createRejoinCheck()
    local checkRelease = createReleaseCheck()
    syncSessionStats(parameters.autofarm_process)
    local observeRound = trackRoundRewards()
    Window:_connect(Players.LocalPlayer.OnTeleport, function()
        syncSessionStats(parameters.autofarm_process, true)
    end)
    runtime.Running = true
    loopThread = task.spawn(function()
        while runtime.Running do
            local elapsed = task.wait(TICK_SECONDS)
            if stopped or Window.Destroyed then break end
            if not Window.ScreenGui.Parent or _G.AreumMM2 ~= runtime then
                Window:Destroy()
                break
            end
            runtime.Tick += 1
            checkRelease(parameters.fetch_version)
            observeRound()
            syncSessionStats(parameters.autofarm_process)
            checkRejoin(parameters)
            mainLoop(parameters, actions, elapsed)
            for id in pairs(actions) do actions[id] = false end
        end
    end)
end

-- Stable IDs keep a renamed control locked even if its star is removed.
-- New starred controls also default to Premium.
local premiumIds = {
    shaders = true,
    rejoin_on_player_count = true,
    player_count = true,
    fling_murder_on_finish = true,
    shoot_murder_on_finish = true,
    kill_all_on_finish = true,
    fling_everyone = true,
    gun_trap = true,
    gun_trap_range = true,
    anti_kick = true,
    safe_noclip = true,
    clock_time = true,
    tp_death_pos = true,
    stay_in_lobby = true,
    title = true,
}

local function premiumLocked(id, title)
    return not hasPremium(activePlan)
        and (premiumIds[id] == true or title:find("⭐", 1, true) ~= nil)
end

local function notifyPremium(title)
    if stopped or Window.Destroyed then return end
    local feature = title:gsub("⭐", ""):match("^%s*(.-)%s*$")
    Window:Notify({
        Title = "Premium required",
        Description = feature .. " is locked on the Free plan.",
        Icon = "Star",
        Duration = 4,
    })
end

-- A click on any of these buttons starts the same session-wide cooldown.
local sharedCooldownButtons = {
    kill_player = true,
    kill_role = true,
    kill_everyone = true,
}
local sharedCooldownSeconds = 3.5
local nextButtonTime = 0

local function actionButton(tab, id, title)
    actions[id] = false
    local button = tab:CreateButton({
        Name = title,
        Callback = function()
            if stopped then return end
            if premiumLocked(id, title) then
                notifyPremium(title)
                return
            end
            if sharedCooldownButtons[id] then
                local now = os.clock()
                if now < nextButtonTime then return end
                nextButtonTime = now + sharedCooldownSeconds
            end
            actions[id] = true
        end,
    })
    local spec = actionCaptions[id]
    if spec then bindCaption(button:FindFirstChildOfClass("TextLabel"), table.unpack(spec)) end
end

local function createWindow(AreumUI)
    Window = AreumUI:CreateWindow({
        Parent = playerGui,
        OnUnloadRequest = requestWindowExit,
        Name = "AreumHub_MM2",
        ToggleKey = Enum.KeyCode.LeftControl,
        Title = "Areum Hub",
        Theme = "Cosmo",
        Premium = hasPremium(activePlan),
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

    attachSession(Window)
    Window.ScreenGui.Enabled = false
    Window.Plan = activePlan

    -- Keep plan status visible when changing the title, switching tabs or collapsing.
    local title = Window.TitleLabel
    local logo = createHubLogo(title.Parent, px(29, 20), title.TextSize)
    logo.AnchorPoint = Vector2.new(0, 0.5)
    local planLabel = Instance.new("TextLabel")
    planLabel.Name = "PlanStatus"
    local function layoutTitle()
        local size = title.TextSize
        local left = 29 + size + 8
        logo.Size = px(size, size)
        title.Position = px(left, 6)
        title.Size = dim(1, -left - 3, 0, 28)
        planLabel.Position = px(left, 33)
        planLabel.Size = dim(1, -left - 3, 0, 18)
    end
    Window:_connect(title:GetPropertyChangedSignal("TextSize"), layoutTitle)
    layoutTitle()
    planLabel.BackgroundTransparency = 1
    planLabel.Font = Enum.Font.GothamMedium
    planLabel.TextSize = 12
    planLabel.TextXAlignment = Enum.TextXAlignment.Left
    planLabel.Text = activePlan .. " plan"
    planLabel.Parent = title.Parent
    Window:_bindColor(planLabel, "TextColor3", "TextMuted")
end

local function libraryInfo(AreumUI)
    return "Loader version: " .. LOADER_VERSION .. "   |   UI version: " .. tostring(AreumUI.Version or "unknown")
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

-- Control registration ------------------------------------------------------
-- IDs are shared between the globals, JSON files and control callbacks.
local function syncEntry(entry)
    if stopped or entry.locked then return end
    local value
    if entry.kind == "TextBox" then
        value = entry.control.Text
    else
        value = entry.control:Get()
    end
    local modeChanged = entry.id == "autofarm_mode" and parameters.autofarm_mode ~= value
    if entry.id == "autofarm_mode" then parameters.autofarm_strategy = value end
    parameters[entry.id] = value
    if entry.speedWarning then entry.speedWarning(value) end
    if entry.id == "anti_kick" or entry.id == "autofarm_process" then
        if parameters.autofarm_process and parameters.anti_kick then
            runtime.Set("anti_kick", false)
        end
        if syncAntiKick then syncAntiKick(parameters) end
    end
    if value == true then
        if entry.id == "noclip" and parameters.safe_noclip then
            runtime.Set("safe_noclip", false)
        elseif entry.id == "safe_noclip" and parameters.noclip then
            runtime.Set("noclip", false)
        elseif entry.id == "reset_on_finish" and parameters.goto_lobby_on_finished then
            runtime.Set("goto_lobby_on_finished", false)
        elseif entry.id == "goto_lobby_on_finished" and parameters.reset_on_finish then
            runtime.Set("reset_on_finish", false)
        end
    end
    if entry.id == "afk_mode" and not value then updateIdleClick(false) end
    if entry.id == "autofarm_process" and runtime.Running then
        syncSessionStats(value, true)
    end
    if stopCoins and ((entry.id == "autofarm_process" and not value)
        or modeChanged
        or (entry.id == "stay_in_lobby" and value)) then
        stopCoins()
    end
    local field = pickerFields[entry.id]
    if field then runtime[field] = playerIds[value] end
    updateCaptions(entry.id)
end

local function setting(tab, id, kind, options)
    assert(not entries[id], "Duplicate setting ID: " .. id)
    local restricted = premiumLocked(id, options.Name)
    local disabled = options.Name:find("[DISABLED]", 1, true) ~= nil
    local entry = {
        id = id,
        kind = kind,
        options = options,
        locked = restricted or disabled,
    }
    entries[id] = entry
    table.insert(settings, entry)

    if entry.locked then
        -- Locked rows cannot toggle, even while restoring a Premium profile.
        local inactive = false
        if kind == "Dropdown" then inactive = "None" end
        parameters[id] = inactive
        entry.savedValue = options.Default
        tab:CreateButton({
            Name = options.Name,
            Callback = function()
                if stopped then return end
                if restricted then
                    notifyPremium(options.Name)
                else
                    Window:Notify({Title = "Unavailable", Description = "This control is disabled.", Icon = "Info"})
                end
            end,
        })
        return nil
    end

    local apply = options.Callback
    options.Callback = function(value)
        if stopped then return end
        if apply then apply(value) end
        syncEntry(entry)
    end
    local control = tab["Create" .. kind](tab, options)
    entry.control = control
    syncEntry(entry)
    if kind == "TextBox" then
        Window:_connect(control:GetPropertyChangedSignal("Text"), function()
            syncEntry(entry)
        end)
    end
    return control
end

-- Use Set for programmatic changes so the UI and saved values stay in sync.
function runtime.Set(id, value)
    local entry = entries[id]
    if stopped or not entry then return false end
    if id == "autofarm_mode" and modeLocked(value) then
        notifyPremium(value)
        return false
    end
    if id == "skybox_preset" and value == "Monochrome" and not hasPremium(activePlan) then
        notifyPremium("Monochrome")
        return false
    end
    if (id == "background" or id == "transparency") and Window:GetTheme() == "Cosmo" then
        return false
    end
    if entry.locked then
        if premiumLocked(id, entry.options.Name) then notifyPremium(entry.options.Name) end
        return false
    end

    local kind = entry.kind
    if kind == "TextBox" then
        if type(value) ~= "string" then return false end
        entry.control.Text = value
        entry.options.Callback(value)
    else
        if kind == "Dropdown" and not table.find(entry.options.Items, value) then return false end
        if kind == "Toggle" and type(value) ~= "boolean" then return false end
        if kind == "Slider" and (type(value) ~= "number" or value ~= value) then return false end
        entry.control:Set(value)
    end
    syncEntry(entry)
    return true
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
        if entry.locked then
            values[entry.id] = entry.savedValue
        elseif entry.kind == "TextBox" then
            values[entry.id] = entry.control.Text
        else
            values[entry.id] = entry.control:Get()
        end
    end
    values.title = Window.TitleText
    return {
        schema = 1,
        values = values,
        clockOverride = originalClock ~= nil,
        selectedUserId = runtime.SelectedUserId,
        teleportUserId = runtime.TeleportUserId,
        spectateUserId = runtime.SpectateUserId,
        window = positionOf(Window.MainFrame),
        launcher = positionOf(Window.MobileButton)
    }
end

-- Validate the entire record before changing a single control.
local function validateConfig(config)
    assert(config.schema == 1 and type(config.values) == "table")
    if config.values.fetch_version == nil then config.values.fetch_version = false end
    if config.values.collection_method == nil then config.values.collection_method = "Closest" end
    -- Older profiles used two dropdowns and recorded the active one separately.
    local previous = config.activeStrategy or config.values.autofarm_mode
    config.values.autofarm_mode = table.find(farmModes, previous) and previous or farmModes[1]
    config.activeStrategy = nil
    config.values.autofarm_mode_premium = nil
    if config.values.autofarm_process == true then config.values.anti_kick = false end
    if config.values.goto_lobby_on_finished == nil then
        config.values.goto_lobby_on_finished = false
    elseif config.values.goto_lobby_on_finished == true then
        config.values.reset_on_finish = false
    end
    -- Existing profiles may predate the Teleports tab.
    for id in pairs(navigationSettings) do
        if config.values[id] == nil then config.values[id] = entries[id].options.Default end
    end
    -- Preserve single-image skyboxes in profiles created before the preset picker.
    if config.values.skybox_preset == nil and type(config.values.skybox_id) == "string"
        and config.values.skybox_id ~= "" then
        config.values.skybox_preset = "Custom"
    end
    -- The picker now owns the selection. Ignore stale activeSky from older profiles.
    assert(config.clockOverride == nil or type(config.clockOverride) == "boolean")
    -- Profiles created before the Visuals tab have no entries for its controls.
    for id in pairs(visualSettings) do
        if config.values[id] == nil then config.values[id] = entries[id].options.Default end
    end
    if config.values.fling_role == "Murder" then config.values.fling_role = "Murderer" end
    -- Older MM2 builds called the coin slider "intensity".
    if config.values.farm_coin_amount == nil then
        config.values.farm_coin_amount = config.values.intensity
    end
    for _, entry in ipairs(settings) do
        local value = config.values[entry.id]
        local kind = entry.kind
        if pickerConfig[entry.id] then
            local userId = config[pickerConfig[entry.id]]
            assert(type(value) == "string")
            assert(userId == nil or type(userId) == "number")
        elseif kind == "Toggle" then
            assert(type(value) == "boolean")
        elseif kind == "Slider" then
            if entry.id == "farm_coin_amount" and type(value) == "number" then
                value = math.clamp(value, entry.options.Min, entry.options.Max)
                config.values[entry.id] = value
            end
            assert(type(value) == "number" and value >= entry.options.Min and value <= entry.options.Max)
        elseif kind == "Dropdown" then
            assert(type(value) == "string" and table.find(entry.options.Items, value))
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
    if not hasPremium(activePlan) and config.values.skybox_preset == "Monochrome" then
        notifyPremium("Monochrome")
    end
    for _, entry in ipairs(settings) do
        local control, value = entry.control, config.values[entry.id]
        if entry.locked then
            -- Preserve saved preferences without granting access to locked controls.
            entry.savedValue = value
            continue
        end
        if entry.id == "autofarm_mode" and modeLocked(value) then
            notifyPremium(value)
            value = farmModes[1]
        elseif entry.id == "skybox_preset" and value == "Monochrome" and not hasPremium(activePlan) then
            value = "None"
        elseif entry.id == "background" and Window:GetTheme() == "Cosmo" then
            value = ""
        elseif entry.id == "transparency" and Window:GetTheme() == "Cosmo" then
            value = math.round(Window.BackgroundTransparency * 100)
        end
        if pickerConfig[entry.id] then
            local userId = config[pickerConfig[entry.id]]
            if userId then
                value = playerLabels[userId] or "None"
            elseif not playerIds[value] then
                value = "None"
            end
        end
        if entry.kind == "TextBox" then
            control.Text = value
        else
            control:Set(value, true)
            value = control:Get()
        end
        if entry.id ~= "skychanger" and entry.id ~= "skybox_id"
            and entry.id ~= "skybox_preset" and entry.id ~= "clock_time" then
            entry.options.Callback(value)
        else
            syncEntry(entry)
        end
    end
    if not parameters.skychanger then
        restoreSky()
    elseif not applySky(parameters.skybox_preset, parameters.skybox_id) then
        restoreSky()
        runtime.Set("skybox_preset", "None")
    end
    if config.clockOverride and hasPremium(activePlan) then
        setClock(parameters.clock_time)
    else
        restoreClock()
        if not entries.clock_time.locked then
            entries.clock_time.control:Set(Lighting.ClockTime, true)
            syncEntry(entries.clock_time)
        end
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
            if stopped then return end
            parameters.auto_save = autoSave
            parameters.auto_load = startup or "Off"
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

        cancelAutoSave = cancelTimer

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
            if stopped or restoring or not autoSave or not active or Window.Destroyed then return end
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

        markVisualChange = changed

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
                updateInfo()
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
                if entry.locked then continue end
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
                            if before ~= self:Get() then
                                syncEntry(entry)
                                changed()
                            end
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

    tab:CreateSection("Remember Me")
    if canStore then
        tab:CreateInfoBox({
            Name = "Local sign-in",
            Text = "Forget your saved Free choice or access key to choose a plan next time."
        })
        addButton(tab, "Forget saved sign-in", function()
            confirmStorage("Forget saved sign-in?", "Your current session will stay open. Next time you can choose a plan again.", function()
                local ok = pcall(forgetKey)
                configNotice(ok and "Saved sign-in removed." or "Could not remove the saved sign-in.", not ok)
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
        Text = "Welcome to Areum Hub. "
            .. "Use the tabs to configure your MM2 interface test."
    })

    if activePlan == "Free" then
        addPrimaryButton(Home, "Buy Premium Plan", showPremiumPlan, Color3.fromRGB(135, 240, 208))
    end

    local Status = Home:CreateInfoBox({
        Name = "Loader Info",
        Text = libraryInfo(AreumUI)
    })

    roleBox = Home:CreateInfoBox({Name = "Your role", Text = "Unknown"})
    setting(Home, "fetch_version", "Toggle", {
        Name = "Fetch Version",
        Default = false,
    })
    refreshRole()

    Home:CreateSection("Navigation")

    local function goTo(tabName)
        return function()
            Window:SelectTab(tabName)
        end
    end

    addButton(Home, "View Autofarm Settings", goTo("Autofarm"))
    addButton(Home, "View Player Settings", goTo("General"))
    addButton(Home, "Customize UI Appearance", goTo("Appearance"))
    addPrimaryButton(Home, "Open Settings", goTo("Settings"))
    return Status
end

-- Autofarm controls --------------------------------------------------------
local function markSpeedLimit(id, limit)
    local entry = entries[id]
    if not entry.control then return end
    local row = entry.control.Row
    local hit = row:FindFirstChild("SliderTrack")
    local track = hit and hit:FindFirstChildOfClass("Frame")
    local fill = track and track:FindFirstChildOfClass("Frame")
    if not fill then return end
    -- Sibling sorting requires the thumb and marker to share a parent.
    local thumb = fill:FindFirstChildOfClass("Frame")
    if thumb then
        thumb.Parent = hit
        thumb.ZIndex = hit.ZIndex + 3
        local function positionThumb()
            thumb.Position = UDim2.fromScale(fill.Size.X.Scale, 0.5)
        end
        positionThumb()
        Window:_connect(fill:GetPropertyChangedSignal("Size"), positionThumb)
    end
    local red = Color3.fromRGB(255, 139, 145)
    local icon = "rbxassetid://18576886056"
    local ratio = (limit - entry.options.Min) / (entry.options.Max - entry.options.Min)
    local center = Vector2.new(0.5, 0.5)
    local base = row.Size
    local tint = make("Frame", fill, {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = red, BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = fill.ZIndex,
    })
    make("UICorner", tint, {CornerRadius = UDim.new(1, 0)})
    local white = Color3.new(1, 1, 1)
    local dot = make("Frame", hit, {
        AnchorPoint = center, Position = UDim2.fromScale(ratio, 0.5), Size = UDim2.fromOffset(6, 14),
        BackgroundColor3 = white, BorderSizePixel = 0, ZIndex = hit.ZIndex + 2,
    })
    make("UICorner", dot, {CornerRadius = UDim.new(1, 0)})
    local markerIcon = make("ImageLabel", hit, {
        AnchorPoint = center, Position = UDim2.new(ratio, 0, 0.5, -18),
        Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1,
        Image = icon, ImageColor3 = white, ImageTransparency = 0.25, ZIndex = dot.ZIndex,
    })
    local textSize = 13
    local noteIcon = make("ImageLabel", row, {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(15, 86),
        Size = UDim2.fromOffset(textSize, textSize),
        BackgroundTransparency = 1, Image = icon, ImageColor3 = red, ImageTransparency = 1,
        ZIndex = row.ZIndex + 1,
    })
    local note = make("TextLabel", row, {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(15 + textSize + 6, 86),
        Size = UDim2.new(1, -49, 0, 24), TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1, Text = "High speeds may result kick!", TextColor3 = red,
        TextTransparency = 1, TextSize = textSize, Font = Enum.Font.GothamMedium, ZIndex = row.ZIndex + 2,
    })
    local shown = false
    entry.speedWarning = function(value)
        local high = value > limit
        if high == shown then return end
        shown = high
        Window:_tween(row, "Size", high and base + UDim2.fromOffset(0, 28) or base, 0.2)
        Window:_tween(tint, "BackgroundTransparency", high and 0 or 1, 0.2)
        Window:_tween(dot, "BackgroundColor3", high and red or white, 0.2)
        Window:_tween(markerIcon, "ImageColor3", high and red or white, 0.2)
        Window:_tween(noteIcon, "ImageTransparency", high and 0 or 1, 0.2)
        Window:_tween(note, "TextTransparency", high and 0 or 1, 0.2)
    end
    entry.speedWarning(entry.control:Get())
end

local function buildAutofarm(Autofarm)

    Autofarm:CreateInfoBox({
        Name = "Autofarm Info",
        Text = [[
            Auto-Farm Currency tracks your SnowToken bag.
            Choose a collection method and set your bag limit below.
            Please note that some features are only available for Premium users ⭐
            Have a nice farm!
        ]]
    })

    setting(Autofarm, "afk_mode", "Toggle", {
        Name = "AFK-Farm Mode",
        Default = false,
    })

    Autofarm:CreateSection("Autofarm | Methods")

    setting(Autofarm, "autofarm_process", "Toggle", {
        Name = "Auto-Farm Currency",
        Default = false,
    })

    Autofarm:CreateSection("Autofarm | Configuration")

    local maxCoins = Players.LocalPlayer:GetAttribute("Elite") == true and 50 or 40

    setting(Autofarm, "farm_coin_amount", "Slider", {
        Name = "Farm Coin Amount",
        Min = 2,
        Max = maxCoins,
        Default = maxCoins,
        Step = 1,
        Suffix = " Coins",
    })

    setting(Autofarm, "autofarm_mode", "Dropdown", {
        Name = "Autofarm Mode",
        Items = farmModes,
        Default = farmModes[1],
        PremiumItems = premiumModes,
        CanSelect = function(mode, silent)
            if not modeLocked(mode) then return true end
            if not silent then notifyPremium(mode) end
            return false
        end,
    })

    setting(Autofarm, "collection_method", "Dropdown", {
        Name = "Collection Method",
        Items = collectionMethods,
        Default = "Closest",
    })

    Autofarm:CreateInfoBox({
        Name = "Autofarm Warning",
        Text = "Higher Teleport Speed Rate values increase the wait between teleports."
    })

    setting(Autofarm, "teleport_speed_rate", "Slider", {
        Name = "Teleport Speed Rate",
        Min = 0.5,
        Max = 4,
        Default = 1,
        Step = 0.1,
        Suffix = "x",
    })

    setting(Autofarm, "tween_speed", "Slider", {
        Name = "Tween Speed",
        Min = 0.5,
        Max = 5,
        Default = 1,
        Step = 0.1,
        Suffix = "x",
    })

    markSpeedLimit("teleport_speed_rate", 2)
    markSpeedLimit("tween_speed", 4)
    Autofarm:CreateSection("Autofarm | XP")

    setting(Autofarm, "reset_on_finish", "Toggle", {
        Name = "Reset when Finished",
        Default = false,
    })

    setting(Autofarm, "goto_lobby_on_finished", "Toggle", {
        Name = "Go to Lobby when Finished",
        Default = false,
    })

    setting(Autofarm, "fling_murder_on_finish", "Toggle", {
        Name = "Fling Murderer when Finished ⭐",
        Default = false,
    })

    setting(Autofarm, "shoot_murder_on_finish", "Toggle", {
        Name = "Shoot Murderer when Finished [SHERIFF-ONLY] ⭐",
        Default = false,
    })

    setting(Autofarm, "kill_all_on_finish", "Toggle", {
        Name = "Kill All when Finished [MURDERER-ONLY] ⭐",
        Default = false,
    })

    Autofarm:CreateSection("Autofarm | Server-Controls")

    setting(Autofarm, "rejoin_on_player_count", "Toggle", {
        Name = "Rejoin If Player Count Below ⭐",
        Default = false,
    })

    setting(Autofarm, "player_count", "Slider", {
        Name = "Player Count Requirement: ⭐",
        Min = 2,
        Max = 12,
        Default = 4,
        Step = 1,
        Suffix = " players",
    })
    
end

-- Player picker ------------------------------------------------------------
-- Names are presentation only. Configs store the numeric UserId separately.
local function refreshPlayerPickers(leaving)
    if stopped then return end
    local names = {}
    table.clear(playerIds)
    table.clear(playerLabels)
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= Players.LocalPlayer and player ~= leaving then
            local label = player.DisplayName .. " | @" .. player.Name
            playerIds[label] = player.UserId
            playerLabels[player.UserId] = label
            table.insert(names, label)
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    table.insert(names, 1, "None")
    for id, field in pairs(pickerFields) do
        local entry = entries[id]
        local selectedId = runtime[field]
        entry.options.Items = names
        entry.control:Refresh(names)
        entry.control:Set(playerLabels[selectedId] or "None", true)
        syncEntry(entry)
    end
end

local function createPlayerPicker(tab, id)
    setting(tab, id or "selected_player", "Dropdown", {
        Name = "Selected Player",
        Items = {"None"},
        Default = "None",
    })
end

-- General controls ---------------------------------------------------------
local function buildGeneral(General)
    General:CreateInfoBox({
        Name = "General Tab Info:",
        Text = [[
            General tab is used for basic gameplay.
            Don't abuse features too much (please).
            Please note that some features are only available for Premium users ⭐
            Have a nice gameplay experience!
        ]]
    })

    General:CreateSection("Game Methods | Player Specific")
    createPlayerPicker(General)

    actionButton(General, "fling_player", "Fling Player")

    actionButton(General, "kill_player", "Kill Player [MURDERER-ONLY]")

    actionButton(General, "shoot_player", "Silent Shoot Player [SHERIFF-ONLY]")

    setting(General, "spawnkill_player", "Toggle", {
        Name = "Spawnkill Player",
        Default = false,
    })

    General:CreateSection("Game Methods | All Players")

    actionButton(General, "fling_everyone", "Fling Everyone ⭐")

    General:CreateSection("Game Methods | Roles")

    setting(General, "fling_role", "Dropdown", {
        Name = "Fling Role",
        Items = {"None", "Murderer", "Sheriff", "Innocents"},

        Default = "None",
    })

    setting(General, "kill_role", "Dropdown", {
        Name = "Kill Role",
        Items = {"None", "Sheriff", "Innocents"},

        Default = "None",
    })

    actionButton(General, "fling_role", "Fling Role")
    actionButton(General, "kill_role", "Kill Role")

    General:CreateSection("Sheriff | Configuration")
    actionButton(General, "shoot_murder", "Shoot Murderer")
    actionButton(General, "silent_shoot_murder", "Silent Shoot Murderer")
    actionButton(General, "collect_gun", "Collect Gun")

    setting(General, "silent_aim", "Toggle", {
        Name = "Silent Aim",
        Default = false,
    })

    setting(General, "auto_collect_gun", "Toggle", {
        Name = "Auto Collect Gun",
        Default = false,
    })

    General:CreateSection("Murderer | Configuration")
    actionButton(General, "kill_everyone", "Kill Everyone")

    setting(General, "kill_aura", "Toggle", {
        Name = "Kill Aura",
        Default = false,
    })

    setting(General, "kill_aura_range", "Slider", {
        Name = "Kill Aura Range",
        Min = 3,
        Max = 75,
        Default = 20,
        Step = 1,
        Suffix = " studs",
    })

    setting(General, "hitbox_expand", "Toggle", {
        Name = "Hitbox Expand",
        Default = false,
    })

    setting(General, "hitbox_expand_range", "Slider", {
        Name = "Hitbox Expand Range",
        Min = 5,
        Max = 50,
        Default = 15,
        Step = 1,
        Suffix = " studs",
    })

    setting(General, "gun_trap", "Toggle", {
        Name = "Gun Trap [W.I.P.] ⭐",
        Default = false,
    })

    setting(General, "gun_trap_range", "Slider", {
        Name = "Gun Trap Range ⭐",
        Min = 1,
        Max = 25,
        Default = 15,
        Step = 1,
        Suffix = " studs",
    })
    
end

local function buildPlayerTab(PlayerTab)
    PlayerTab:CreateInfoBox({
        Name = "Player Tab Info:",
        Text = [[
            Player tab is used for character configuration.
            Please note that some features are only available for Premium users ⭐
            Have a nice gameplay experience!
        ]]
    })

    PlayerTab:CreateSection("Character | Anti-Stuff Configuration")

    setting(PlayerTab, "anti_fling", "Toggle", {
        Name = "Anti-Fling",
        Default = false,
    })

    setting(PlayerTab, "anti_void", "Toggle", {
        Name = "Anti-Void",
        Default = false,
    })

    setting(PlayerTab, "anti_kick", "Toggle", {
        Name = "Anti-Kick ⭐",
        Default = false,
    })

    PlayerTab:CreateInfoBox({
        Name = "Anti-kick Note:",
        Text = [[
            Disables coin touches locally. Starting Autofarm turns this off.
            This does not prevent all kicks.
        ]]
    })

    PlayerTab:CreateSection("Character | Movement Configuration")

    setting(PlayerTab, "noclip", "Toggle", {
        Name = "Noclip",
        Default = false,
    })

    setting(PlayerTab, "safe_noclip", "Toggle", {
        Name = "Safe Noclip ⭐",
        Default = false,
    })

    PlayerTab:CreateInfoBox({
        Name = "Safe Noclip Note:",
        Text = [[
            Hold E to rise or Q to descend quickly. Over open space, the
            platform waits 2 seconds before lowering at 8 studs per second.
        ]]
    })

    setting(PlayerTab, "walkspeed", "Toggle", {
        Name = "Walkspeed Modifier",
        Default = false,
    })

    setting(PlayerTab, "walkspeed_speed", "Slider", {
        Name = "Player's Speed",
        Min = 1,
        Max = 200,
        Default = 16,
        Step = 1,
        Suffix = " speed",
    })

    PlayerTab:CreateInfoBox({
        Name = "WARNING:",
        Text = [[
            Playing on high speed may result kick.
            Avoid collecting coins on high speeds!
        ]]
    })

    setting(PlayerTab, "jumppower", "Toggle", {
        Name = "Jump Power Modifier",
        Default = false,
    })

    setting(PlayerTab, "jumppower_strengh", "Slider", {
        Name = "Player's Jump Strengh",
        Min = 0,
        Max = 300,
        Default = 50,
        Step = 1,
        Suffix = " strengh",
    })
    
end

local function buildVisuals(Visuals)
    local function visual(tab, id, kind, options)
        visualSettings[id] = true
        return setting(tab, id, kind, options)
    end
    Visuals:CreateInfoBox({
        Name = "Visuals Tab Info:",
        Text = [[
            Visuals tab is used for UI / World Look editing.
            Please note that some features are only available for Premium users ⭐
            Have a nice gameplay experience!
        ]]
    })

    Visuals:CreateSection("World | World Configuration")

    visual(Visuals, "fullbright", "Toggle", {
        Name = "Fullbright",
        Callback = function(enabled)
            if enabled and parameters.shaders then runtime.Set("shaders", false) end
            setFullbright(enabled)
        end,
        Default = false,
    })

    local function applySelection()
        local preset = entries.skybox_preset.control:Get()
        local text = entries.skybox_id.control.Text
        if not applySky(preset, text) then return false end
        if markVisualChange then markVisualChange() end
        return true
    end

    local function previewSky(preset)
        if preset == "None" then
            restoreSky()
        elseif entries.skychanger.control:Get() then
            if not applySelection() then runtime.Set("skybox_preset", "None") end
        elseif preset ~= "Custom" or entries.skybox_id.control.Text:find("%S") then
            runtime.Set("skychanger", true)
        end
    end

    visual(Visuals, "skychanger", "Toggle", {
        Name = "Skybox Changer",
        Default = false,
        Callback = function(enabled)
            if not enabled then
                restoreSky()
            elseif not applySelection() then
                runtime.Set("skybox_preset", "None")
            end
        end,
    })

    visual(Visuals, "skybox_preset", "Dropdown", {
        Name = "Skybox preset",
        Items = {"None", "Strawberry", "Full Moon", "Monochrome", "Custom"},
        Default = "None",
        Callback = previewSky,
        PremiumItems = {Monochrome = true},
        CanSelect = function(name, silent)
            if name ~= "Monochrome" or hasPremium(activePlan) then return true end
            if not silent then notifyPremium("Monochrome") end
            return false
        end,
    })

    visual(Visuals, "skybox_id", "TextBox", {
        Name = "Set Skybox ID",
        Default = "",
        Placeholder = "rbxassetid://..",
        Callback = function(text)
            if not text:find("%S") then
                if parameters.skybox_preset == "Custom" then runtime.Set("skybox_preset", "None") end
            elseif parameters.skybox_preset == "Custom" then
                previewSky("Custom")
            else
                runtime.Set("skybox_preset", "Custom")
            end
        end,
    })

    addButton(Visuals, "Apply Skybox", function()
        previewSky(entries.skybox_preset.control:Get())
    end)

    visual(Visuals, "shaders", "Toggle", {
        Name = "Shaders ⭐",
        Default = false,
        Callback = setShaders,
    })
    Visuals:CreateInfoBox({
        Name = "Performance warning",
        Text = "Shaders can cause lag and lower frame rates on some devices. Turn them off if movement stutters. Enabling Shaders disables Fullbright.",
    })

    local clock = visual(Visuals, "clock_time", "Slider", {
        Name = "Time of day ⭐",
        Min = 0, Max = 24, Step = 0.25, Suffix = " h",
        Default = math.round(Lighting.ClockTime * 4) / 4,
        Callback = setClock,
    })
    if clock then
        addButton(Visuals, "Restore game time", function()
            restoreClock()
            clock:Set(Lighting.ClockTime, true)
            syncEntry(entries.clock_time)
            if markVisualChange then markVisualChange() end
        end)
    end

    Visuals:CreateSection("Visuals | ESPs & Traces")

    visual(Visuals, "esp_everyone", "Toggle", {
        Name = "ESP Everyone",
        Default = false,
    })

    visual(Visuals, "esp_innocents", "Toggle", {
        Name = "ESP Innocents",
        Default = false,
    })

    visual(Visuals, "esp_murderer", "Toggle", {
        Name = "ESP Murderer",
        Default = false,
    })

    visual(Visuals, "esp_sheriff", "Toggle", {
        Name = "ESP Sheriff",
        Default = false,
    })

    visual(Visuals, "esp_gun", "Toggle", {
        Name = "ESP Gun",
        Default = false,
    })

    visual(Visuals, "tracers", "Toggle", {
        Name = "Tracers",
        Default = false,
    })

    Visuals:CreateSection("Visuals | Configurations")

    visual(Visuals, "esp_outline_transparency", "Slider", {
        Name = "ESP Outline Transparency",
        Min = 0,
        Max = 100,
        Default = 0,
        Step = 1,
        Suffix = "%",
    })

    visual(Visuals, "esp_fill_transparency", "Slider", {
        Name = "ESP Fill Transparency",
        Min = 0,
        Max = 100,
        Default = 50,
        Step = 1,
        Suffix = "%",
    })

    Visuals:CreateSection("Visuals | In-Game UI")

    visual(Visuals, "death_screen", "Toggle", {
        Name = "Disable Death Screen",
        Default = false,
    })
    
end

-- Build Teleports
local function buildTeleportsTab(Teleports)
    local first = #settings + 1

    Teleports:CreateSection("Teleports | Maps & Locations")

    actionButton(Teleports, "tp_lobby", "Teleport To Lobby")
    actionButton(Teleports, "tp_map", "Teleport To Current Map")

    setting(Teleports, "select_map_tp", "Dropdown", {
        Name = "Selected Map",
        Items = {"None", "Factory", "Workplace", "House 2", "Mansion 2", "Research Facility", "Hospital 3", "Bio Lab", "Hotel 2", "Bank 2", "Mil Base", "Office 3", "Police Station"},

        Default = "None",
    })

    actionButton(Teleports, "tp_selected_map", "Teleport To Map")
    actionButton(Teleports, "tp_death_pos", "Teleport To Death Position ⭐")

    setting(Teleports, "stay_in_lobby", "Toggle", {
        Name = "Stay In Lobby ⭐",
        Default = false,
    })

    Teleports:CreateSection("Teleports | Players")

    createPlayerPicker(Teleports, "tp_selected_player")
    actionButton(Teleports, "tp_player", "Teleport To Player")

    setting(Teleports, "tp_role_select", "Dropdown", {
        Name = "Teleport Role",
        Items = {"None", "Murderer", "Sheriff"},

        Default = "None",
    })

    actionButton(Teleports, "tp_role", "Teleport To Role")

    Teleports:CreateSection("Teleports | Spectate")

    createPlayerPicker(Teleports, "spectate_selected_player")

    setting(Teleports, "spectate", "Toggle", {
        Name = "Spectate Player",
        Default = false,
    })

    setting(Teleports, "spectate_role_select", "Dropdown", {
        Name = "Spectate Role",
        Items = {"None", "Murderer", "Sheriff"},
        Default = "None",
    })
    setting(Teleports, "spectate_role", "Toggle", {
        Name = "Spectate Selected Role",
        Default = false,
    })
    for index = first, #settings do navigationSettings[settings[index].id] = true end
end

-- Keep the Home summary synchronized with changes made on Appearance.
local function buildAppearance(Appearance, AreumUI, Home, Status)
    Appearance:CreateSection("Theme")

    local backgroundInput, transparency, restore, heading, cosmoNote
    local function showBackgroundOptions()
        local locked = Window:GetTheme() == "Cosmo"
        if not backgroundInput or not restore then return end
        backgroundInput.Parent.Visible = not locked
        if transparency.Row then transparency.Row.Visible = not locked end
        restore.Visible = not locked
        heading.Visible = not locked
        cosmoNote.Visible = locked
    end

    setting(Appearance, "theme", "Dropdown", {
        Name = "Theme",
        Items = Window:GetThemes(),
        Default = Window:GetTheme(),
        Callback = function(name)
            local hadOverride = Window.CustomBackground ~= ""
            if not Window:SetTheme(name) then
                return
            end

            if hadOverride and name ~= "Cosmo" then Window:ResetBackground() end
            if backgroundInput then backgroundInput.Text = "" end
            showBackgroundOptions()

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

    heading = Appearance:CreateSection("Background")
    cosmoNote = Appearance:CreateSection("Cosmo uses a fixed starfield background.")
    cosmoNote.Visible = false

    backgroundInput = setting(Appearance, "background", "TextBox", {
        Name = "Custom image",
        Placeholder = "Enter asset ID...",
        Callback = function(text)
            Window:UpdateBackground(text)
        end
    })

    transparency = setting(Appearance, "transparency", "Slider", {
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

    restore = addButton(Appearance, "Restore theme background", function()
        if Window:GetTheme() == "Cosmo" then return end
        backgroundInput.Text = ""
        Window:ResetBackground()
        transparency:Set(65)
    end)

    showBackgroundOptions()
    Appearance:CreateSection("Window and navigation")

    setting(Appearance, "title", "TextBox", {
        Name = "Window title ⭐",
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
    local Autofarm = Window:CreateTab("Autofarm", "Bolt")
    local General = Window:CreateTab("General", "Code")
    local PlayerTab = Window:CreateTab("Player", "User")
    local Visuals = Window:CreateTab("Visuals", "Folder")
    local Teleports = Window:CreateTab("Teleports", "Menu")
    local Appearance = Window:CreateTab("Appearance", "Sun")
    local Settings = Window:CreateTab("Settings", "Settings")

    stage("Interface", "Preparing controls")
    local status = buildHome(Home, AreumUI)
    buildAutofarm(Autofarm)
    buildGeneral(General)
    buildPlayerTab(PlayerTab)
    buildVisuals(Visuals)
    buildTeleportsTab(Teleports)
    for _, tab in ipairs({Autofarm, General, PlayerTab, Visuals, Teleports}) do
        styleOptions(tab)
    end
    Window:_connect(Players.PlayerAdded, function() refreshPlayerPickers(nil) end)
    Window:_connect(Players.PlayerRemoving, refreshPlayerPickers)
    refreshPlayerPickers(nil)

    stage("Interface", "Applying appearance")
    buildAppearance(Appearance, AreumUI, Home, status)

    stage("Interface", "Connecting shortcuts")
    buildSettings(Settings)
    return LOADER_VERSION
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
startMainLoop()

if uiVersionWarning then
    Window:Notify({
        Title = "UI version mismatch",
        Description = uiVersionWarning,
        Icon = "Info",
        Duration = 60,
    })
end

Window:Notify({
    Title = "Areum Hub is ready",
    Description = activePlan .. " plan is active.",
    Icon = "Check",
    Duration = 4,
})

if keyWarning then configNotice(keyWarning, true) end
print("[AreumUI] Loaded MM2 loader version", result)
