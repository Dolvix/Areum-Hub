-- Areum Hub | Larpgram
-- Runtime: _G.AreumLarpgram.Parameters, .Set, .Running and .Unload
local LOADER_VERSION = 1.0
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
    PreferencesFile = "larpgram.preferences.json",
    AutoSaveDelay = 1, -- Seconds after the last edit.
    DefaultName = "LARPGRAM_Config",
}

local json = game:GetService("HttpService")
local account = tostring(game:GetService("Players").LocalPlayer.UserId)
local accountPrefix = Storage.Root .. "/" .. account .. "."
local profilePrefix = account .. ".larpgram.config."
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

-- The Access key is shared, but LARPGRAM profiles and preferences are independent.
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

-- Resolve once so startup and the main window share the same UI container.
local function getGuiParent()
    if type(gethui) == "function" then
        local ok, parent = pcall(gethui)
        if ok and typeof(parent) == "Instance" then return parent end
    end
    return game:GetService("CoreGui")
end
local guiParent = getGuiParent()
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
    local gui = make("ScreenGui", guiParent, {
        Name = "AreumLarpgramStartup", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 10000000,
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

local settings = {}
local entries = {}
local parameters = {auto_save = false, auto_load = "Off"}
local runtime = {Parameters = parameters, Running = false}
local stopped = false
local cancelAutoSave, loopThread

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
    if activePlan ~= "Free" or stopped or premiumView or Window.ConfirmingUnload then return end
    local closing, disposed = false, false
    local gui, bg, round, frame, text, button, clearBackdrop = createDashboard("AreumLarpgramPremium", function()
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
        {"Premium key", "Sign in with your Areum Hub key to use your plan."},
        {"Remember Me", "Save your sign-in on this device for future sessions."},
        {"Larpgram", "Home and Settings are available on every plan."},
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
                    Title = "Premium preview",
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


local function stopSession()
    if stopped then return end
    stopped = true
    runtime.Running = false
    if premiumView then premiumView.destroy() end
    if loopThread and loopThread ~= coroutine.running() and coroutine.status(loopThread) == "suspended" then
        task.cancel(loopThread)
    end
    loopThread = nil
    if cancelAutoSave then cancelAutoSave() end
    cancelAutoSave = nil

    -- An older session must never erase the globals of its replacement.
    if _G.AreumLarpgram == runtime then _G.AreumLarpgram = nil end
    table.clear(parameters)
    table.clear(entries)
    table.clear(settings)
    runtime.Plan = nil
    runtime.Unload = nil
    runtime.Set = nil
    initializeProfiles, flushBeforeExit = nil, nil
end

local function attachSession(window)
    runtime.LoaderVersion = LOADER_VERSION
    runtime.Plan = activePlan
    _G.AreumLarpgram = runtime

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
        return not stopped and not Window.Destroyed and _G.AreumLarpgram == runtime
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
                local source = game:HttpGet(releaseRoot .. "Loaders/AREUM-LARPGRAM.lua?v=" .. version)
                local build = tonumber(source:match("local%s+LOADER_VERSION%s*=%s*([%d%.]+)"))
                if not build or build < version then return nil end
                return loadstring(source, "@AREUM_LARPGRAM")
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
                return status, tonumber(data.LarpgramLoaderVersion)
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

local function startReleaseChecks()
    local checkRelease = createReleaseCheck()
    runtime.Running = true
    loopThread = task.spawn(function()
        while runtime.Running and not Window.Destroyed and _G.AreumLarpgram == runtime do
            checkRelease(parameters.fetch_version)
            task.wait(1)
        end
    end)
end

local function createWindow(AreumUI)
    Window = AreumUI:CreateWindow({
        Parent = guiParent,
        OnUnloadRequest = requestWindowExit,
        Name = "AreumHub_LARPGRAM",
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
    if stopped then return end
    local value
    if entry.kind == "TextBox" then
        value = entry.control.Text
    else
        value = entry.control:Get()
    end
    parameters[entry.id] = value
end

local function setting(tab, id, kind, options)
    assert(not entries[id], "Duplicate setting ID: " .. id)
    local entry = {
        id = id,
        kind = kind,
        options = options,
    }
    entries[id] = entry
    table.insert(settings, entry)

    local apply = options.Callback
    options.Callback = function(value)
        if stopped then return end
        syncEntry(entry)
        if apply then apply(value) end
    end
    local createControl = options.Factory or tab["Create" .. kind]
    local control = createControl(tab, options)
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

    local kind = entry.kind
    if entry.options.Validate and not entry.options.Validate(value) then return false end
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
        if entry.kind == "TextBox" then
            values[entry.id] = entry.control.Text
        else
            values[entry.id] = entry.control:Get()
        end
    end
    return {
        schema = 1,
        values = values,
        window = positionOf(Window.MainFrame),
        launcher = positionOf(Window.MobileButton)
    }
end

-- Validate the entire record before changing a single control.
local function validateConfig(config)
    assert(config.schema == 1 and type(config.values) == "table")
    if config.values.fetch_version == nil then config.values.fetch_version = false end
    for _, entry in ipairs(settings) do
        local value = config.values[entry.id]
        local kind = entry.kind
        if value == nil and entry.options.Default ~= nil then
            value = entry.options.Default
            config.values[entry.id] = value
        end
        if entry.options.Validate then
            assert(entry.options.Validate(value))
        elseif kind == "Toggle" then
            assert(type(value) == "boolean")
        elseif kind == "Slider" then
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
    for _, entry in ipairs(settings) do
        local control, value = entry.control, config.values[entry.id]
        if entry.kind == "TextBox" then
            control.Text = value
        else
            control:Set(value, true)
            value = control:Get()
        end
        entry.options.Callback(value)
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
            .. "Open Settings to manage your Larpgram profiles and keyboard shortcut."
    })

    if activePlan == "Free" then
        addPrimaryButton(Home, "Buy Premium Plan", showPremiumPlan, Color3.fromRGB(135, 240, 208))
    end

    local Status = Home:CreateInfoBox({
        Name = "Loader Info",
        Text = libraryInfo(AreumUI)
    })

    setting(Home, "fetch_version", "Toggle", {
        Name = "Fetch Version",
        Default = false,
    })

    Home:CreateSection("Navigation")

    addPrimaryButton(Home, "Open Settings", function()
        Window:SelectTab("Settings")
    end)
end

local giftNames = {
    "Ice Cream",
    "Vice Cream",
    "Fresh Socks",
    "Lol Pop",
    "Liberty Figure",
    "Desk Calendar",
    "Winter Wreath",
    "Bunny Muffin",
    "Jingle Bells",
    "Flying Broom",
    "Toy Bear",
    "Scared Cat",
    "Loot Bag",
    "Light Sword",
    "Resistance Dog",
    "Plush Pepe",
    "Ginger Cookie",
    "Hoarse Horse",
    "Creamy Bowl",
    "Sakura Flower",
    "Bow Tie",
    "Chill Flame",
    "Jolly Chimp",
    "Evil Eye",
    "Mood Pack",
    "Input Key",
    "Snoop Dogg",
    "Myth Mask",
    "Signet Ring",
    "Swiss Watch",
    "Astral Shard",
    "Nail Bracelet",
    "Durov's Cap",
    "Heroic Helmet",
    "Winter Bear",
}

local function validPrice(text)
    return type(text) == "string" and (text == "" or
        (text:match("^%d+%.?%d*$") ~= nil and tonumber(text) < math.huge))
end

local function validGifts(values)
    if type(values) ~= "table" then return false end
    for name, item in pairs(values) do
        if not table.find(giftNames, name) or type(item) ~= "table"
            or type(item.selected) ~= "boolean" or not validPrice(item.price)
            or not validPrice(item.black) then return false end
    end
    return true
end

-- Keep the multi-select local to Larpgram so existing UI library releases work.
local function createGiftPicker(tab, options)
    local row = tab:_row(54)
    row.ClipsDescendants = true
    local function button(parent, caption, position, size)
        local b = make("TextButton", parent, {
            Position = position, Size = size, BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 14, Text = caption,
            TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0,
        })
        Window:_bindColor(b, "TextColor3", "Text")
        b.Activated:Connect(playClick)
        return b
    end
    local head = button(row, "", px(0, 0), dim(1, 0, 0, 54))
    Window:_option(head, "Gifts to look for", px(15, 0), dim(0.5, -15, 1, 0))
    local count = Window:_label(head, "", dim(0.5, 0, 0, 0), dim(0.5, -15, 1, 0), "Light")
    count.TextXAlignment = Enum.TextXAlignment.Right
    local panel = make("Frame", row, {
        BackgroundTransparency = 1, Position = px(10, 54), Size = dim(1, -20, 0, 280), Visible = false,
    })
    local function field(parent, position, size, hint)
        local box = make("TextBox", parent, {
            Position = position, Size = size, BorderSizePixel = 0,
            ClearTextOnFocus = false, Text = "", PlaceholderText = hint,
            Font = Enum.Font.Gotham, TextSize = 13, ClipsDescendants = true,
        })
        make("UICorner", box, {CornerRadius = UDim.new(0, 7)})
        Window:_bindColor(box, "BackgroundColor3", "Sidebar")
        Window:_bindColor(box, "TextColor3", "Light")
        Window:_bindColor(box, "PlaceholderColor3", "Placeholder")
        return box
    end
    local filter = field(panel, px(0, 0), dim(1, -162, 0, 34), "Filter gift names")
    local all = button(panel, "Select all", dim(1, -158, 0, 0), px(85, 34))
    local clear = button(panel, "Clear", dim(1, -73, 0, 0), px(73, 34))
    local list = make("ScrollingFrame", panel, {
        Position = px(0, 66), Size = dim(1, 0, 0, 210), ScrollBarThickness = 4,
        BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = px(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    })
    make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
    local empty = Window:_label(list, "No matching gifts", px(0, 0), dim(1, 0, 0, 42), "TextMuted")
    empty.Visible = false
    local columns = {price = 0.48, black = 0.74}
    for key, x in pairs(columns) do
        local label = Window:_label(panel, key == "price" and "Max price" or "BB max",
            dim(x, 0, 0, 34), dim(0.26, -8, 0, 32), "TextMuted")
        label.TextXAlignment = Enum.TextXAlignment.Center
        label.TextSize = 13
    end

    local control, rows, values = {}, {}, {}
    local opened, rendering = false, false
    local function updateCount()
        local n = 0
        for _, item in pairs(values) do if item.selected then n += 1 end end
        count.Text = n .. " selected  " .. (opened and "▴" or "▾")
    end
    function control:Get()
        return values
    end
    function control:Set(nextValues, silent)
        values = nextValues
        rendering = true
        for name, widgets in pairs(rows) do
            local item = values[name]
            local selected = item and item.selected
            widgets.pick.Text = (selected and "✓  " or "○  ") .. name
            widgets.pick.BackgroundTransparency = selected and 0.82 or 1
            for key in pairs(columns) do
                local text = item and item[key] or ""
                if widgets[key].Text ~= text then widgets[key].Text = text end
            end
        end
        rendering = false
        updateCount()
        if not silent then options.Callback(values) end
    end
    local function edit(nextValues, name, key, value)
        local old = nextValues[name]
        local item = old and table.clone(old) or {selected = false, price = "", black = ""}
        item[key] = value
        if key ~= "selected" and value ~= "" then item.selected = true end
        nextValues[name] = item
    end
    for index, name in ipairs(giftNames) do
        local line = make("Frame", list, {
            LayoutOrder = index, Size = dim(1, 0, 0, 42), BackgroundTransparency = 1,
        })
        local pick = button(line, "", px(0, 3), dim(0.48, -5, 0, 36))
        pick.TextXAlignment = Enum.TextXAlignment.Left
        make("UICorner", pick, {CornerRadius = UDim.new(0, 7)})
        Window:_bindColor(pick, "BackgroundColor3", "Accent")
        local widgets = {line = line, pick = pick}
        rows[name] = widgets
        pick.Activated:Connect(function()
            local nextValues = table.clone(values)
            edit(nextValues, name, "selected", not (values[name] and values[name].selected))
            control:Set(nextValues)
        end)
        for key, x in pairs(columns) do
            local box = field(line, dim(x, 0, 0, 4), dim(0.26, -8, 0, 34), key == "price" and "Any" or "Default")
            widgets[key] = box
            box:GetPropertyChangedSignal("Text"):Connect(function()
                if rendering then return end
                local previous = values[name] and values[name][key] or ""
                if box.Text == previous then return end
                if not validPrice(box.Text) then box.Text = previous return end
                local nextValues = table.clone(values)
                edit(nextValues, name, key, box.Text)
                control:Set(nextValues)
            end)
        end
    end
    filter:GetPropertyChangedSignal("Text"):Connect(function()
        local query, matches = filter.Text:lower(), 0
        for name, widgets in pairs(rows) do
            widgets.line.Visible = name:lower():find(query, 1, true) ~= nil
            if widgets.line.Visible then matches += 1 end
        end
        empty.Visible = matches == 0
        all.Text = query == "" and "Select all" or "Add shown"
        list.CanvasPosition = Vector2.zero
    end)
    local function selectShown(selected)
        local nextValues = table.clone(values)
        for name, widgets in pairs(rows) do
            if widgets.line.Visible then edit(nextValues, name, "selected", selected) end
        end
        control:Set(nextValues)
    end
    all.Activated:Connect(function() selectShown(true) end)
    clear.Activated:Connect(function() selectShown(false) end)
    head.Activated:Connect(function()
        opened = not opened
        updateCount()
        if opened then panel.Visible = true end
        Window:_tween(row, "Size", dim(1, -5, 0, opened and 342 or 54), 0.25, function()
            panel.Visible = opened
        end)
    end)
    control:Set(options.Default, true)
    return control
end

local function buildMarket(Market)
    Market:CreateSection("Modes | Management")
    Market:CreateInfoBox({
        Name = "Market preview",
        Text = "These settings only save your preferences. Searches and purchases are inactive.",
    })
    setting(Market, "market_mode", "Dropdown", {
        Name = "Mode", Items = {"Auctions", "Market", "Gifts"}, Default = "Market",
    })
    setting(Market, "market_mode_active", "Toggle", {Name = "Enable selected mode", Default = false})
    setting(Market, "autobuy_allowed", "Toggle", {Name = "Allow Auto-Buy", Default = false})

    Market:CreateSection("Market | Looking for")
    local summary
    local function refreshSummary()
        local lines = {}
        local gifts = parameters.gift_types_in_look or {}
        for _, name in ipairs(giftNames) do
            local item = gifts[name]
            if item and item.selected then
                local price = item.price ~= "" and "Max " .. item.price or "Any price"
                local line = name .. "   ·   " .. price
                if parameters.cheap_black_backgrounds then
                    local bb = item.black ~= "" and item.black or parameters.black_background_max
                    line ..= "   ·   BB " .. (bb and bb ~= "" and bb or "Any")
                end
                table.insert(lines, line)
            end
        end
        summary.Text = #lines == 0 and "Choose gifts or enter a price to select one. Blank prices have no limit."
            or table.concat(lines, "\n")
    end
    setting(Market, "gift_types_in_look", "GiftPicker", {
        Factory = createGiftPicker, Validate = validGifts, Default = {}, Callback = refreshSummary,
    })
    summary = Market:CreateInfoBox({Name = "Selected gifts"})
    refreshSummary()
    Market:CreateSection("Black backgrounds")
    setting(Market, "cheap_black_backgrounds", "Toggle", {
        Name = "Look for cheap black backgrounds", Default = false, Callback = refreshSummary,
    })
    local fallback = setting(Market, "black_background_max", "TextBox", {
        Name = "Default BB max", Default = "", Placeholder = "Any price", Validate = validPrice,
        Callback = refreshSummary,
    })
    local previous = ""
    Window:_connect(fallback:GetPropertyChangedSignal("Text"), function()
        if not validPrice(fallback.Text) then fallback.Text = previous return end
        previous = fallback.Text
        refreshSummary()
    end)
    Market:CreateInfoBox({
        Name = "Black background (BB) prices",
        Text = "Set a default maximum for black backgrounds. A gift’s BB max overrides this amount when the filter is on.",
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
    Window:CreateTab("General", "Code")
    local Market = Window:CreateTab("Market", "Folder")
    local Settings = Window:CreateTab("Settings", "Settings")

    stage("Interface", "Preparing controls")
    buildHome(Home, AreumUI)
    buildMarket(Market)
    stage("Interface", "Applying appearance")
    Window:SelectTab("Home")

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
startReleaseChecks()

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
print("[AreumUI] Loaded LARPGRAM loader version", result)
