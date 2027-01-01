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

local legacyBB
local function captureConfig()
    local values = {black_background_max = legacyBB}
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
    legacyBB = config.values.black_background_max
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

-- Telegram collectible names from https://api.changes.tg/gift/<slug>.
-- Only collections in giftNames are included. Winter Bear has no verified match.
local catalog = {
    ["Astral Shard"] = {
        models = string.split("Amethyst|Ammolite|Aquamarine|Aquarium|Arctite|Barbed|Black Diamond|Blender|Bogartite|Bouquet|Candy Flossite|Citrine|Crystal Punk|Dark Soul|Elven Might|Emerald|Ethereal|Eve’s Apple|Excalibrite|Fractured|Galactite|Garnet|Glowstone|Gold 999|Gramite|Ivy Vine|Jurassic|Labradorite|Lovestone|Moonlit|Moonstone|Muffin|Nectarite|Nouveau Gold|Ocean Jasper|Premium|Pure Silver|RGB-ite|Red Ruby|Ruby Fuchsite|Sapphire|Silver Art|Spinel|Sunstone|Tanzanite|Tourmaline|True Opal|Uranium|Warholite|White Opal", "|"),
        symbols = string.split("Acorn|Alarm|Alkonost|Anchor|Apple|Arabian Horse|Axe|Ball|Bandage|Baphomet|Bastet|Beetle|Bell Pepper|Birthday Cake|Bishop|Blood Drop|Bone|Bottle|Bottlenose|Bow Tie|Bread|Bubble Tea|Bull of Heaven|Bunny|Bunny Ears|Calm Wolf|Candy|Cap|Car|Cash|Cat Mask|Celtic Cross|Celtic Wolf|Champagne|Cheese|Chest|Chili|Chili Pepper|Cicada|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Crab|Croissant|Crown|Crusader|Crystal Ball|Dessert|Diamond|Dice|Doberman|Dragonfly|Eagle|Eikthyrnir|Feather|Fehu Rune|Fenrir|Fire|Firebird|Fish|Fish Skeleton|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flower|Flower Cross|Flower Tulip|Garden Pot|Gear|Gem|Genie Lamp|Gift Box|Glasses|Gold|Golden Scarab|Grape|Grenade|Hamburger|Hammerhead|Hand of God|Heart|Hedgehog|High Heels|Hippo|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Jellyfish|Jumbo Pencil|Key|Kitsune|Knight|Koala|Leaf|Lemon|Light Bulb|Lily|Lion Head|Lion King|Love Letter|Love Lock|Lovely Kiss|Mafdet|Mannaz Rune|Manta Ray|Maple|Maple Leaf|Mask|Mayan Moth|Melon|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Mountain Goat|Mountain Lion|Mushroom|Musical Note|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|Palette|Paw|Pearl|Pegasus|Phoenix|Pickaxe|Piggy Bank|Pineapple|Pizza Slice|Piñata|Plume|Polar Bear|Police Badge|Pomegranate|Pyramid|Rain Drop|Ram of Amun|Rhino Warrior|Ring|Rook|Royal Crown|Sakura|Sauron|Scarab|Scissors|Scorpion|Sea Jelly|Shark Knife|Shield|Skull|Smartphone|Spanner|Sparks|Spider Web|Spirit Impala|Sprout|Star|Star Crown|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sword|The Eye|Tie|Toilet|Tooth|Top Hat|Totem Bear|Tree of Life|Tribal Shield|Trophy|Turkey|Turtle|Twin Peaks|Unicorn Head|Venetian Mask|Viking|Vortex|Wasp|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Bow Tie"] = {
        models = string.split("Baby Yoda|Batwing|Billiards|Blue Morpho|Bordeaux|Bumblebee|Bus Guys|Cambridge|Canada|Chebu|Cherries|Classic|Creator|Cupid’s Bow|Dark Lord|Despicable|Doge Gem|Dracarys|Dribble|Durov’s Dog|Eggplants|Elephant|Farfalle|Firefly|Football|Gamepad|Heritage|Irish Knot|Ladybug|Mistletoe|Modern Art|Mondrian|Prism|Red Rose|Sailor Moon|Singularity|Spider Sense|Squid Tie|Strawberry|The Badger|The Lion|The Raven|The Serpent|Tie Fighter|Tortuga|Union Jack|Utyan|Vampire|Velvet Gold|Volleyball", "|"),
        symbols = string.split("Acorn|Alarm|Alert Serpent|All-Seeing Eye|Ancient Urn|Apple|Arabian Horse|Arcane Mirror|Astronaut|Avocado|Axe|Baby Bottle|Bamboo|Bandage|Baphomet|Baseball Cap|Beanie|Bee|Beetle|Bell Pepper|Bicorne|Bishop|Black Cat|Bobble Hat|Bobby Helmet|Bone|Bottle|Bottlenose|Bow Tie|Brain|Bread|Breeze|Bubble Tea|Bubbles|Bug|Bunny Ears|Burger|Calm Wolf|Candle|Candy|Cap|Carambola|Cat Mask|Celtic Wolf|Champagne|Cheese|Chef Hat|Chick|Chili|Cicada|Clubs|Cobra|Coin|Cone|Coonskin Cap|Cow Skull|Crab|Crescent|Croissant|Crusader|Crusader Cross|Crystal|Crystal Ball|Cursor|Dagger|Dessert|Diamonds|Double Axe|Duck Face|Eagle|Earflap Hat|Earth|Easter Bunny|Eggplant|Elephant|Elf Hat|Evil Dragon|Eye of Horus|Feather|Fedora|Fehu Rune|Fireman Hat|Fish|Fish Skeleton|Flamingo|Flat Cap|Fleur-de-lis|Flipper|Flower Cross|Flower Sun|Flower Tulip|Flying Dragon|Fried Egg|Gamepad|Gear|Geisha Fan|Gem|Genie Lamp|Ghost|Gingerbread|Glasses|Gold|Grape|Greek Helmet|Gua Pi Mao|Guitar|Hammerhead|Hand of God|Hazelnut|Heater Shield|Hersir|Hippo|Holy Grail|Horn|Horned Helm|Ice Cream|Imperial Lion|Inca Sun|Inguz Rune|Iron Helmet|Jellyfish|Jolly Roger|Jörmungandr|Jumbo Pencil|Kashket|Keffiyeh|Key|Khinkali|Kite|Knight|Ladybug|Legionary|Lemon Slice|Leprechaun|Light Bulb|Lion Head|Lion King|Lotus Flower|Love Letter|Mannaz Rune|Maple|Meat Leg|Mining Helmet|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Moon Face|Moose Head|Moto Helmet|Mountain Goat|Mountain Lion|Mustang|Narcissus|Nemean Lion|Neptune|Octopus|Oculus|Okami Wolf|Old Candle|Origami|Owl|PC Mouse|Palette|Paschal Lamb|Paw|Pawn|Peace Dove|Peaked Cap|Pickaxe|Pilot Hat|Pineapple|Plum|Plume Shako|Polar Bear|Police Badge|Police Hat|Porrige|Potion|Propeller Cap|Pumpkin Coach|Pyramid|Radar|Rain Drop|Ramen|Ribeye Steak|Ring|Robin Hood|Rocket|Royal Crown|Sakura|Sauron|Scarab|Scissors|Seahorse|Shark Knife|Sharp Sword|Shield|Shooting Star|Shuriken|Skull|Spades|Sparks|Spellbook|Spirit Impala|Sprout|Steampunk Hat|Sun Lion|Sun Mountain|Sunflower|Sushi Rolls|Sword|Sword Fight|Tamagotchi|Telescope|Tetsubin|The Eye|Thief|Thor Hammer|Thunderbird|Tie|Toilet|Toilet Paper|Top Hat|Toy Bucket|Tree of Life|Tricorne|Trophy|Tsunami|Tulip|Turkey|Turtle|Twin Koi|Two Katanas|Unicorn|Ushanka|Valkyrie|Venetian Mask|Vortex|Wagasa|Warhorse|Wasp|Watching Sun|Watermelon|Wepwawet|White Deer|Winged Helm|Winged Helmet|Winter Hat|Wise Raven|Wizard Hat|Wolf Rage|Wontons|Wreath|Yin-Yang", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Bunny Muffin"] = {
        models = string.split("Airy Souffle|Apple Fresh|Berry Jam|Berry Punch|Berry Tale|Blueberry|Brave Tiger|Bronze|Bubble Gum|Butterfly Tie|Cappuccino|Chill-Out|Choco Bear|Chocolate|Citrus|Citrus Boom|Classic|Clear Sky|Cloud|Cookie Bun|Cornflower|Cotton Candy|Cutie|Dark Cherry|Day and Night|Diamond|Dragon Fruit|Dreamer|Droplet|Eclair|Electric|Froggy|Frosted|Girlfriend|Gold|Gorgeous|Gothic|Grandma’s Pie|Grapefruit|Green Tea|Hackathon|Honey Bee|Hulk|Ice Cream|Iceberry|Jellyfish|Juicy Melon|Key Lime|Latte|Lava Cake|Lavender Kiss|Little Sister|Lollipop|Lovely Ruby|Lu Crystal|Macaron|Mandarin|Matcha|Meltdown|Meow Meow|Mermaid|Mr. Souffle|Neon Sign|Old Batman|Opera Ghost|Orange Bliss|Orchid|Party Clown|Party Time|Photonegative|Pink Bow|Red Alert|Refreshing|Sea Cruise|Shiba Inu|Silent Film|Silver|Slime|Snowman|Softness|Sour Apple|Sour Drop|Space Drive|Spiderman|Sugar Glade|Sunshine|Sweet Grape|Sweet Miracle|Telegram|Tiffani|Unicorn|Valentine|Vanilla|Velvet Rose|Watermelon|Winter Dessert|With Love|Wolverine|Young Chili|Сhamomile", "|"),
        symbols = string.split("Acorn|Alarm|Amour Scoops|Anchor|Apple|Aubergine|Avocado|Bandage|Baphomet|Bee|Birthday Cake|Blood Drop|Blossom|Boat|Bone|Book|Bottlenose|Bow Tie|Broken Heart|Bubble Tea|Bubbles|Bull of Heaven|Bunny|Bunny Ears|Butterfly|Calm Wolf|Candle|Candy|Carambola|Carrot|Cash|Cat Mask|Celtic Cross|Celtic Wolf|Champagne|Cheese|Cherry|Chili|Chocolate|Cocktail|Coffee Bean|Coin|Cone|Crown|Crusader|Crystal Ball|Cunning Fox|Cupcake|Cupid|Cupid’s Arrow|Cursor|Cute Bear|Dessert|Diamond|Diamonds|Double Bed|Drug|Eagle|Eggplant|Fehu Rune|Fenrir|Fire|Firebird|Fish|Fish Skeleton|Fleur-de-lis|Flipper|Flirty Message|Flower|Flower Cross|Flower Tulip|Fluffy Wolf|Flying Heart|Gamepad|Garden Pot|Genie Lamp|Ghost|Gift Box|Gingerbread|Gold|Grape|Guitar|Hamburger|Hammerhead|Heart|Heart Balloon|Heart Shades|Heartbeat|Hedgehog|High Heels|Ice Pop|Inguz Rune|Key|Kitty Cat|Knight|Ladybug|Lemon Slice|Like|Lily|Lingerie|Lion Head|Lips|Love Dove|Love Letter|Love Lock|Loveberry|Lovebirds|Lovely Bra|Lovely Key|Lovely Kiss|Lovely Rain|Lovely Rose|Loving Heart|Mafdet|Maple|Maple Leaf|Mask|Melon|Moon|Moose Head|Mountain Goat|Mushroom|Musical Note|Napkins|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Ouroboros|Padlock|Palette|Passion Latte|Patched Heart|Paw|Pear|Pearl|Pencil|Phoenix|Pickaxe|Pizza Slice|Planet|Plum|Plume|Polar Bear|Police Badge|Potion|Pyramid|Rabbit|Red Deer|Ring|Rocket|Romantic Cake|Rook|Sakura|Scarab|Scissors|Sea Horse|Seahorse|Sharp Sword|Shell|Shield|Shiny Heart|Shooting Star|Smartphone|Spades|Sparks|Spider Web|Spirit Impala|Star Crown|Stilettos|Strawberry|Sunflower|Sweets Box|Sword|Tie|Top Hat|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Tulip|UFO|Unicorn Head|Venetian Mask|Viking|Vortex|Water Drops|Watermelon|Wreath", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Chill Flame"] = {
        models = string.split("Baba Yaga|Balinese|Bear Market|Birthday Cake|Bowl of Hygeia|Bubble Prism|Bull Run|Camelot|Candelabra|Carousel|Dark Relic|Dark Souls|Desk Lamp|Druid Flame|Dungeon|Elder Wand|Eternal Flame|Eye of Sauron|Firebrand|Flamethrower|Flashlight|Ghost Light|Ghost Rider|Ionic Column|Iron Rose|Lava Lamp|Lego|Los Angeles|Medieval|Molotov|Oil Lamp|Olympia|Oracle|Paper Lantern|Pixel Art|Prometheus|Revolt|Royal Goblet|Satis-fire|Sea Horse|Signal Flare|Skyrim|Sochi|Spaceship|Spark Plug|Spring Grove|Terraria|The Match|Tiki Torch|Tribal Totem|Triumph|Victory", "|"),
        symbols = string.split("Acorn|Alarm|Alert Serpent|All-Seeing Eye|Anchor|Ancient Urn|Apple|Avocado|Axe|Aztec Falcon|Aztec Totem|Baby Bottle|Ball|Bandana|Baphomet|Baseball Cap|Basketball|Bastet|Bearskin|Beetle|Bell Pepper|Beret|Bicorne|Bike Helmet|Birthday Cake|Bishop|Blood Drop|Bobby Helmet|Bone|Bonsai|Bottle|Bowler Hat|Brain|Breeze|Bubble Tea|Bubbles|Bucket Hat|Bug|Bunny Ears|Burger|Calm Wolf|Candle|Candy|Cap|Car|Carrot|Cash|Cat Mask|Cavalier Hat|Celtic Wolf|Cheese|Chick|Cicada|Clubs|Coat of Arms|Coconut|Coffee Bean|Coin|Conch|Conical Hat|Coonskin Cap|Corn|Cow Skull|Cowboy Hat|Crab|Cricket Helmet|Croissant|Crown|Crusader Cross|Crystal Ball|Cupcake|Cursor|Deerstalker|Dessert|Diamonds|Dice|Doctor Hat|Doghouse|Dolphin|Donut|Double Axe|Dragonfly|Duck Face|Eagle|Earflap Hat|Easter Bunny|Easter Egg|Egg|Elephant|Evil Dragon|Eye of Horus|Feather|Fehu Rune|Fenrir|Fez|Fireman Hat|Fish|Fish Skeleton|Flamingo|Flashlight|Flat Cap|Fleur-de-lis|Flower Sun|Flower Tulip|Flying Dragon|Fried Egg|Full Moon|Galaxy|Gear|Genie Lamp|Ghost|Glasses|Golden Scarab|Grenade|Gua Pi Mao|Guitar|Hamburger|Hammerhead|Hand of God|Hard Hat|Hazelnut|Hedgehog|High Heels|Holy Grail|Horned Helm|Horseshoe|Hot Matcha|Ice Pop|Inca Sun|Ink Pen|Jewel|Jolly Roger|Jörmungandr|Jumbo Pencil|Key|Kite|Kudu Totem|La Corona|Ladybug|Leaf|Lemon|Leprechaun|Light Bulb|Lightning|Like|Lion King|Lotus Flower|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Hat|Magic Wand|Mannaz Rune|Manta Ray|Maple|Mask|Meat Leg|Melon|Mining Helmet|Monstera|Moon|Moon Eagle|Moon Face|Moose Head|Morgenstern|Mountain Goat|Mountain Lion|Mushroom|Musical Note|Narcissus|Nemes|Neptune|Nordic Wolf|Novus Ordo|Oak Leaf|Obon Lantern|Oculus|Old Candle|Omusubi|Origami|PC Mouse|Palette|Paper Crane|Party Hat|Paschal Lamb|Pawn|Peace Dove|Peaked Cap|Pear|Pearl|Pegasus|Pencil|Pineapple|Piranha|Pirate Hat|Pizza Slice|Piñata|Planet|Plum|Plume|Plume Shako|Police Badge|Police Hat|Potion|Press Hat|Propeller Cap|Puzzle|Pyramid|Radar|Rain Drop|Ram of Amun|Ramen|Red Deer|Rhino Warrior|Ribeye Steak|Ring|Robin Hood|Rook|Rooster|Royal Turban|Sailor Hat|Sakura Flower|Sauron|Scarab|Scissors|Scorpion|Sea Jelly|Serpent|Shako|Shark Knife|Sharp Sword|Shell|Shield|Shooting Star|Shuriken|Silver Ibis|Skull|Sleepy Unicorn|Smartphone|Snail|Spellbook|Spider|Spring Chick|Sprout|Star|Star Crown|Straw Hat|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|Sword Fight|Takoyaki|Tamagotchi|Telescope|Teru Bōzu|Tetsubin|The Eye|Thor Hammer|Thunderbird|Tie|Tiki Mask|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Trickster Fox|Trinity Knot|Tsunami|Tulip|Turban|Turkey|Turtle|Twin Koi|Twin Peaks|Ushanka|Venetian Mask|Viking Shield|Viper|Visor|Wagasa|War Bonnet|Warhorse|Wasp|Watching Sun|Watermelon|Wepwawet|Winged Helmet|Winter Hat|Wizard Hat|Wolf Rage|Wontons|Wreath|Yin-Yang", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Creamy Bowl"] = {
        models = string.split("All In|Amber|Arabian Night|Arcane Magic|Black Caviar|Black Swan|Bloody Treat|Candy Dish|Champagne|Champion|Christmas Eve|Clockwork|Cold Luxury|Combat Zone|Comedian|Coney Island|Corsair|Crystal Skull|Cyber Phantom|Dionysus Feast|Dominatrix|Dragon Soul|Dragon Wealth|Elvish Delight|Event Horizon|Faberge|Firebird|Forest Spirits|Fresh Oysters|Fugu Bite|Funeral Feast|Galactic Core|Golden Onyx|Gorgon Gift|Great Pyramid|Haute Couture|Heavenly|Hellfire|High Voltage|Honey Hive|Huge Luck|Imperial Favor|Infinity Ice|Isotopes|Jade Oracle|Jelly Hearts|Jurassic Ice|Khohloma|King Koi|King’s Favor|Kitsune|La Ofrenda|Lava Lamp|Lava Scoops|Lost Souls|Lucky Paws|Mango Treasure|Maple Bliss|Martian Milk|Mayan Relic|Necromancy|Nightfall|Ogre Parfait|Opal Shell|Peach Melba|Phantom Stone|Poseidon Boon|Precious Gzhel|Prehistoric|Psychedelic|Raspberry Luxe|Raven Clutch|Roman Marble|Royal Peacock|Royal Sundae|Ruby Delight|Sacred Oak|Sacred Regalia|Saint Patrick|Serpent Nest|Silver Spoon|Ski Pass|Snow Cone|Soot Sprites|Space|Spring Sakura|Stained Glass|Sticker Scoop|Surf Sundae|Sweet Bloom|Sweet Elegance|Titan Treat|Token Treasure|Twilight Tree|Unicorn|Vampire Bite|Void|White Wolf|Wormhole|Xeno Eggs", "|"),
        symbols = string.split("Acorn|Anchor|Anubis|Apple|Arabian Horse|Arcane Mirror|Avocado|Axe|Baby Bottle|Ball|Banana|Bandana|Banner|Baseball Cap|Bastet|Battle Axe|Beanie|Bee|Beer|Bell Pepper|Beret|Bicorne|Birthday Cake|Bishop|Black Cat|Blood Drop|Boat|Bobble Hat|Bobby Helmet|Bone|Bottle|Bottlenose|Bow Tie|Bowler Hat|Bread|Bubble Tea|Bucket Hat|Bunny|Bunny Ears|Cactus|Calm Wolf|Candy|Cap|Carambola|Carrot|Cash|Cavalier Hat|Champagne|Cheese|Chef Hat|Cherry|Chest|Chick|Chili|Chili Pepper|Cicada|Clover|Clubs|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Corn|Cowboy Hat|Crab|Crescent|Croissant|Crown|Crusader|Crystal|Crystal Ball|Cupcake|Cursor|Dagger|Deerstalker|Dessert|Diamond|Diamonds|Dice|Doberman|Doctor Hat|Doghouse|Dolphin|Donut|Double Axe|Duck Face|Eagle|Earflap Hat|Earth|Easter Bunny|Easter Egg|Egg|Egg Basket|Eggplant|Elephant|Elf Hat|Fedora|Fehu Rune|Fenrir|Fez|Fire|Firebird|Fireman Hat|Fish|Flag|Flamingo|Flat Cap|Fleur-de-lis|Flipper|Flower|Flower Tulip|Flying Dragon|Gamepad|Garden Pot|Gear|Geisha Fan|Gem|Genie Lamp|Ghost|Gift Box|Gingerbread|Gold|Grape|Greek Helmet|Gua Pi Mao|Hammerhead|Hard Hat|Hazelnut|Heart|Hedgehog|Hermit Shell|High Hat|High Heels|Hippo|Holy Grail|Horn|Hourglass|Ice Cream|Ice Pop|Ink Pen|Iron Helmet|Jellyfish|Jester Hat|Kashket|Key|Khinkali|Kitsune|Kitsune Mask|Knight|Koala|Leaf|Legionary|Lemon|Lemon Slice|Leprechaun|Light Bulb|Lightning|Like|Lily|Lion Head|Lotus Flower|Love Lock|Lovely Kiss|Mafdet|Magic Hat|Magic Vial|Magic Wand|Manta Ray|Maple|Maple Leaf|Mask|Meat Leg|Melon|Moai Head|Monarch|Money Bag|Monstera|Moon|Moon Cross|Moon Face|Moto Helmet|Mountain Goat|Mountain Lion|Mushroom|Mustache|Narcissus|Neptune|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Omusubi|Onigiri|Ouroboros|Owl|PC Mouse|Palette|Paper Crane|Party Hat|Paschal Lamb|Paw|Paw Print|Pawn|Peace Dove|Peaked Cap|Pear|Pearl|Pencil|Phoenix|Pickaxe|Piggy Bank|Pilot Hat|Pineapple|Piranha|Pirate Hat|Pirate Scull|Pith Helmet|Pizza Slice|Piñata|Planet|Plum|Plume|Plume Shako|Polar Bear|Police Badge|Police Hat|Pomegranate|Porrige|Potion|Press Hat|Propeller Cap|Puzzle|Pyramid|Rain Drop|Rhino Warrior|Ribeye Steak|Ring|Robin Hood|Rocket|Rook|Rooster|Rose|Royal Crown|Sailor Hat|Sakura|Sakura Flower|Sauron|Scarab|Scorpion|Sea Horse|Sea Jelly|Seahorse|Serpent|Sharp Sword|Shell|Shield|Shooting Star|Shortsword|Skull|Sleepy Unicorn|Snail|Spades|Spellbook|Spring Chick|Sprout|Star|Star Crown|Strawberry|Sun|Sword|Takoyaki|Tamagotchi|Thief|Tie|Tooth|Top Hat|Toy Bucket|Trophy|Tsunami|Tulip|Turban|Turkey|Twin Peaks|UFO|Unicorn|Unicorn Head|Ushanka|Venetian Mask|Viking|Viper|Warhorse|Wasp|Watermelon|Winged Helm|Winter Hat|Wise Raven|Wizard Hat", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Desk Calendar"] = {
        models = string.split("Adult Tasks|Anniversary|Anno Domini|Aphrodite|April|April Fools|Artwork|August|Balloon Face|Barbie Day|Basic Blue|Beachy|Beet Diary|Black Flip|Black Suede|Blank Page|Blossoms|Blue Sky|Blueprint|Bright Coral|Burning Time|Cat Seasons|Celebration|Celestial Map|Checklist|Choco Top|Count Dracula|Crossed Out|Crunch Time|Cyberpunk|Daily Bread|Dark Binding|Day Five|Day of Mars|Deadline|December|Deep Ocean|Durov Day|Eco Friendly|Fawkes Night|February|Festive Day|Fire Path|First Date|Fresh Start|Friday|Frjádagr|Frog Day|Fund Manager|Gato Ocho|Ghost Party|Glam Day|God of Wine|Going Green|Gold Leaf|Gold Pink|Golden Touch|Golden Years|Green Day|Grimoire|Groundhog Day|Harvest|Heartbreak|Helios|Hermes|Highlighter|Hodler|Holy Month|Independence|Investor|January|July|June|Kawaii|Kronos|Launch Date|Lavendays|Leather Top|Lemon|Like Cycle|Lilac Black|Loki’s Day|Lovely|Lucky Day|Luftballons|Magic Flow|March|May|May the Fourth|Mesozoic|Miami Beach|Minting Date|Monday|Monochrome|Mánadagr|New Year|Newsprint|Ninety Nine|November|October|Orange Mood|Orchestra|Outlaw|Party Time|Payday|Peach Week|Pepe Plans|Pink Day|Pink Hearts|Pink Planner|Plum Peach|Purple Front|Purple Mint|Rare Event|Red Pen|Royal Flush|Samhain|Saturday|Sekhmet|Selena|September|Sherlock|Shinto Shrine|Shocktober|Shopping List|Shuffle|Sol Invictus|Space Era|Steampunk|Sticky Note|Strong Circle|Sunday|Sunshine|Surfer|TON Core|Telegram|The Nineties|Thursday|Tic Tac Toe|Time Spin|Toy Calendar|Treasure Map|Tropical|Tuesday|Týsdagr|Vacation|Very Visible|Vintage|Wedding|Wednesday|Weekly Set|Women’s Day|Yellow Page|Yoga Time|Zeus|Óðinsdagr|Þórsdagr", "|"),
        symbols = string.split("Acorn|Alarm|Alkonost|Anchor|Apple|Arabian Horse|Avocado|Axe|Bandage|Baphomet|Bastet|Bee|Beetle|Bell Pepper|Birthday Cake|Bishop|Blood Drop|Boat|Bone|Book|Bottle|Bottlenose|Bow Tie|Brain|Bread|Bubble Tea|Bubbles|Bug|Bull of Heaven|Bunny|Bunny Ears|Cactus|Calm Wolf|Candle|Candy|Cap|Car|Carambola|Carrot|Cash|Cat Mask|Celtic Cross|Celtic Wolf|Champagne|Cheese|Cherry|Chest|Chili|Chili Pepper|Cicada|Clover|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Cone|Corn|Crab|Croissant|Crown|Crusader|Crystal Ball|Cupcake|Cursor|Dessert|Diamond|Diamonds|Dice|Doberman|Dolphin|Dragonfly|Drug|Eagle|Eggplant|Eikthyrnir|Elephant|Feather|Fehu Rune|Fenrir|Fire|Firebird|Fish|Fish Skeleton|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flower|Flower Cross|Gamepad|Garden Pot|Gear|Gem|Genie Lamp|Ghost|Gift Box|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Grenade|Guitar|Hamburger|Hammerhead|Hand of God|Handset|Heart|Hedgehog|Hermit Shell|High Heels|Hippo|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Jellyfish|Jumbo Pencil|Key|Kite|Kitsune|Knight|Koala|Ladybug|Leaf|Lemon|Lemon Slice|Light Bulb|Lightning|Like|Lily|Lion Head|Lion King|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Wand|Mannaz Rune|Manta Ray|Maple|Maple Leaf|Mask|Mayan Moth|Melon|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Moose Head|Mountain Goat|Mountain Lion|Mushroom|Musical Note|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|PC Mouse|Palette|Paw|Pawn|Pear|Pearl|Pegasus|Pencil|Phoenix|Pickaxe|Piggy Bank|Pineapple|Pizza Slice|Piñata|Planet|Plum|Plume|Polar Bear|Police Badge|Pomegranate|Potion|Pyramid|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ring|Rocket|Rook|Royal Crown|Sakura|Sauron|Scarab|Scissors|Scorpion|Sea Horse|Sea Jelly|Seahorse|Shark Knife|Sharp Sword|Shell|Shield|Shooting Star|Skull|Smartphone|Spades|Spanner|Sparks|Spider Web|Spirit Impala|Sprout|Star|Star Crown|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|Sword|The Eye|Thief|Tie|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Tulip|Turkey|Turtle|Twin Peaks|UFO|Unicorn|Unicorn Head|Venetian Mask|Viking|Vortex|Wasp|Watermelon|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Durov's Cap"] = {
        models = string.split("Apple Slice|Artwork|Ashen|Asterix|Aurora|Autumn|Bluebird|Bog Moss|Bordeaux|Candy Shade|Captain|Cartoon|Chicago Bulls|Classic|Corkwood|Cotton Candy|Creamsicle|Dipper|Duck Tales|Duskwave|Falcon|Freshwave|Frosted Brew|Frosthorn|Fun Time|Goldrose|Honey Bee|Ivory|Jade|Jetspin|Krueger|Macintosh|Mossy|Negative|Neon|Night Ivy|Nightshade|Patriot|Pink Pop|Pinkie Cap|Pokemon|RGB Glitch|Redrum|Sea Sunset|Seabreeze|Sepium|Shadeux|Shadow|Sky High|Snowfall|Sunrise|Toxic Guy|Tron|Villager|Voltage", "|"),
        symbols = string.split("Acorn|Alkonost|Anchor|Apple|Arabian Horse|Avocado|Baphomet|Bastet|Bee|Beetle|Birthday Cake|Bishop|Blood Drop|Bone|Book|Bottlenose|Bow Tie|Brain|Bubble Tea|Bubbles|Bull of Heaven|Bunny|Bunny Ears|Cactus|Calm Wolf|Candle|Candy|Cap|Car|Carambola|Carrot|Cash|Cat Mask|Celtic Cross|Celtic Wolf|Champagne|Cheese|Cherry|Chest|Chili Pepper|Cicada|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Cone|Croissant|Crown|Crusader|Cursor|Diamond|Diamonds|Dice|Doberman|Dolphin|Drug|Eagle|Eikthyrnir|Fehu Rune|Fenrir|Firebird|Fish Skeleton|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flower|Flower Cross|Gear|Gem|Genie Lamp|Gingerbread|Glasses|Gold|Golden Scarab|Grenade|Hamburger|Hammerhead|Hand of God|Handset|Heart|Hermit Shell|High Heels|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Jumbo Pencil|Key|Kitsune|Knight|Koala|Ladybug|Leaf|Lemon Slice|Like|Lion Head|Lion King|Lovely Kiss|Mafdet|Mannaz Rune|Maple|Mask|Mayan Moth|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Mountain Goat|Mountain Lion|Mushroom|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|PC Mouse|Pear|Pearl|Pegasus|Pencil|Phoenix|Pickaxe|Piggy Bank|Pizza Slice|Piñata|Plum|Plume|Polar Bear|Police Badge|Pomegranate|Potion|Pyramid|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ring|Rocket|Rook|Royal Crown|Sakura|Sauron|Scarab|Scissors|Scorpion|Sea Horse|Sea Jelly|Seahorse|Shell|Shield|Shooting Star|Skull|Smartphone|Spades|Spanner|Sparks|Spirit Impala|Star|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|The Eye|Tie|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Tulip|Turkey|Turtle|Twin Peaks|Unicorn|Unicorn Head|Venetian Mask|Viking|Vortex|Wasp|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Evil Eye"] = {
        models = string.split("8 Ball|Apex Predator|Baltic Amber|Blink|Bloodshot|Blue Flame|Blue Period|Canceled|Cirrus|Concentric Circles|Cybernetic|Dark Secret|Deep Purple|Direct Current|Do Not Disturb|Dragonborn|Event Horizon|Eye Bone|First Sight|Golden Gleam|Grayscale|Green Lantern|Grinch Gaze|HAL 9000|Hypnosis|Ice Sight|Inverted|Jarvis|Monochrome|Monster Mash|Morphing|Outbreak|Output Error|Pale Palette|Periwinkle|Pink Eye|Poison Plus|Press Play|Radioactive|Red Ring|Seeing Stars|Silver Glass|Solar Flare|Starlight|Submarine|Succubus|Tesla Coil|Transparency|True North|Visible Spectrum", "|"),
        symbols = string.split("Acorn|Alkonost|Arabian Horse|Autumn Leaves|Bandage|Baphomet|Birthday Cake|Bishop|Black Widow|Blood Drop|Bloody Axe|Boat|Bone|Bottle|Bottlenose|Bow Tie|Brain|Bubbles|Bug|Candle|Candy|Cap|Carrot|Cat Mask|Cauldron|Cherry|Clover|Coffin|Coin|Coin Purse|Crab|Croissant|Crow|Crown|Crystal Ball|Diamonds|Dice|Dragonfly|Drug|Eggplant|Evil Pumpkin|Eyeball|Feather|Fehu Rune|Fire|Fish Skeleton|Flamingo|Flashlight|Flying Witch|Ghost|Glasses|Gold|Gravestone|Grim Reaper|Half Moon|Happy Smile|Heart|Hermit Shell|High Heels|Human Scull|Ice Pop|Illuminati|Inca Sun|Jaws|Jellyfish|Jumbo Pencil|Key|Kitsune|Ladybug|Leaf|Light Bulb|Lily|Lion Head|Lollipop|Lovely Kiss|Magic Wand|Maple|Mayan Moth|Money Bag|Monstera|Moon|Moon Eagle|Mountain Lion|Nice Ghost|Night Bats|Nordic Wolf|Okami Wolf|Owl|Oxen of Fire|Palette|Pawn|Pearl|Pegasus|Phoenix|Pickaxe|Pineapple|Pizza Slice|Piñata|Plum|Plume|Poison Drop|Polar Bear|Police Badge|Pomegranate|Potion|Rain Drop|Red Deer|Rocket|Rook|Sakura|Sauron|Scarab|Scarecrow|Sea Horse|Severed Hand|Shell|Skull|Smartphone|Spanner|Spider Web|Spooky Cat|Sprout|Star Crown|Strawberry|Sun|Treats|Tree of Life|UFO|Venetian Mask|Viking|Voodoo Doll|Vortex|Watermelon|White Deer|Witch’s Hat|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Flying Broom"] = {
        models = string.split("Berry Blaster|Bronze Dash|Bubble Broom|Bunny Broom|Bunsen Burner|Butterflight|Chroma|Color Shift|Colorless|Dark Pine|Dusk Duster|Emergency|Emoji Engine|Finish Line|Fire Flight|Glitch Witch|Graveyard|Green Dragon|Green Machine|Gryffindor|Hextech|Hufflepuff|Hulk Juice|Lightspeed|Magic Mop|Mint Sprint|Nimbus|Pearl Whirl|Pink Plume|Pop Art|RGB Branch|Ravenclaw|Red Rotation|Rosy Rocket|Santa’s Stick|Scribbler|Sleep Sweeper|Slime Time|Slytherin|Stealth Sweep|Sub-Zero|Thunder|Tokyo Torch|Unreliable|Vineyard|Visionary|Warm Oak|Yellowtail|Zig-Zag|Zippy Hearts", "|"),
        symbols = string.split("Alarm|Anchor|Apple|Arabian Horse|Autumn Leaves|Axe|Ball|Baphomet|Bastet|Birthday Cake|Bishop|Black Widow|Blood Drop|Bloody Axe|Bone|Book|Bow Tie|Bread|Burger|Cactus|Candle|Cap|Carambola|Cash|Cat Mask|Cauldron|Celtic Cross|Celtic Wolf|Cheese|Clover|Coat of Arms|Cobra|Coffee Bean|Coffin|Coin|Coin Purse|Cone|Crab|Crow|Crusader|Crystal Ball|Dessert|Doberman|Dolphin|Dragonfly|Drug|Eggplant|Evil Pumpkin|Eyeball|Fenrir|Fish Skeleton|Flipper|Flower Cross|Flying Witch|Garden Pot|Gear|Ghost|Gift Box|Gingerbread|Glasses|Gold|Gravestone|Grim Reaper|Guitar|Half Moon|Hamburger|Hammerhead|Hand of God|Happy Smile|Hippo|Human Scull|Illuminati|Inguz Rune|Jaws|Kitsune|Ladybug|Leaf|Lollipop|Love Lock|Magic Wand|Maple Leaf|Mask|Mayan Moth|Moon|Moon Cross|Moose Head|Mountain Lion|Musical Note|Narcissus|Nice Ghost|Night Bats|Oak Leaf|Okami Wolf|Owl|Oxen of Fire|Palette|Piggy Bank|Piñata|Planet|Plum|Poison Drop|Polar Bear|Potion|Pyramid|Rain Drop|Ram of Amun|Red Deer|Rook|Royal Crown|Sauron|Scarab|Scarecrow|Scissors|Sea Jelly|Severed Hand|Shark Knife|Shell|Shooting Star|Skull|Spanner|Spider Web|Spooky Cat|Star|Star Crown|Strawberry|Sumerian Bird|Sun|Sun Lion|Sunflower|The Eye|Toilet|Tooth|Treats|Turtle|Voodoo Doll|Vortex|Witch’s Hat|Wolf Rage", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Fresh Socks"] = {
        models = string.split("Adventure|Alcatraz|Ambition|Ballerina|Barry Allen|Bartender|Billie Jean|Biohazard|Black Panther|Brothers|Courage|Dark Power|Drumsticks|Foundation|Free Elf|Friend In Me|Garfield|Gingerbread|Goldfinger|Grandma|Gunk Fight|Heavy Rain|Hermes|Intellect|Leopard|Loyalty|Mad Scientist|Monsters|Moon Prism|Passion|Patriot|Peg Leg|Pepe Socks|Puppet Master|Quest Item|Radioactive|Ratatouille|Rebel Spirit|Shrunk|Space Merc|Spider Web|Spike|Sporty|SquareSocks|Stitches|The Office|This Is Fine|Towelie|Trader|Twin Peaks", "|"),
        symbols = string.split("Academic Cap|Amour Scoops|Anthurium|Anubis|Arabian Horse|Arcane Mirror|Aztec Falcon|Baby Bottle|Bamboo|Banana|Bascinet|Basketball|Beanie|Bearskin|Beer|Birthday Cake|Bobble Hat|Bonsai|Bottle|Bouquet|Bow Tie|Bowler Hat|Brain|Breeze|Bubble Tea|Bubbles|Bull of Heaven|Bunny Ears|Burger|Cactus Bloom|Cake|Calendula|Calm Wolf|Candle|Candy|Cap|Carambola|Cavalier Hat|Celtic Cross|Celtic Wolf|Champagne|Chef Hat|Chili Pepper|Clover|Clubs|Coat of Arms|Cocktail|Coin Purse|Conch|Conical Hat|Coonskin Cap|Crab|Croissant|Crusader Cross|Date Pin|Dessert|Diamond|Diamonds|Dice|Doberman|Doctor Hat|Doghouse|Donut|Dragonfly|Drug|Easter Egg|Egg Basket|Eikthyrnir|Elephant|Eye of Horus|Feather|February 14|Fenrir|Fez|Fire|Firebird|Fish|Fish Skeleton|Fishing Hook|Flipper|Flirty Message|Flower|Flower Tulip|Fluffy Wolf|Flying Heart|French Fries|Fried Egg|Full Moon|Gamepad|Gift Box|Gingerbread|Greek Helmet|Guitar|Hamburger|Hand of God|Handset|Hard Hat|Heart|Heart Balloon|Heart Box|Heart Donut|Heater Shield|Hedgehog|Heraldic Lily|Hippo|Horseshoe|Hot Matcha|Ice Cream|Ice Pop|Inca Sun|Inguz Rune|Iron Helmet|Jester Hat|Jewel|Kashket|Keffiyeh|Kitsune|Koala|Kudu Totem|La Corona|Ladybug|Lavender|Light Bulb|Lily Bloom|Lotus|Lotus Flower|Love Candy|Love Daisy|Love Letter|Love Lock|Love Mug|Lovely Rain|Lovely Rose|Lovestruck|Loving Heart|Mafdet|Magic Vial|Mannaz Rune|Manta Ray|Maple Leaf|Mayan Moth|Melon|Mining Helmet|Moai Head|Moon|Mountain Goat|Mountain Lion|Muffin|Musical Note|Mustache|Nemean Lion|Nigiri|Nordic Wolf|Novus Ordo|Oak Leaf|Octopus|Old Candle|Onigiri|PC Mouse|Padlock|Palette|Paper Crane|Party Hat|Pear|Phoenix|Pickaxe|Pilot Hat|Piranha|Pirate Hat|Pirate Scull|Pith Helmet|Piñata|Plume|Plume Shako|Police Badge|Potion|Puzzle|Pyramid|Radar|Rain Drop|Red Deer|Ring|Robin Hood|Romantic Cake|Rook|Royal Crown|Royal Turban|Scarab|Scorpion|Sea Dragon|Sea Jelly|Seahorse|Shako|Sharp Sword|Shell|Shield|Shortsword|Shuriken|Silver Ibis|Snail|Snowdrop|Sombrero|Spanner|Spellbook|Spider Web|Star|Straw Hat|Strawberry|Sun Lion|Sushi Rolls|Sword|Sword Fight|Tamagotchi|Teru Bōzu|Tetsubin|The Eye|Thief|Thor Hammer|Tic-Tac-Toe|Tie|Toilet|Toilet Paper|Tree of Life|Tribal Shield|Trickster Fox|Tricorne|Tulip|Turban|Turkey|Turtle|Twin Koi|Twin Peaks|Two Katanas|UFO|Unicorn|Venetian Mask|Viking|Visor|Vortex|War Bonnet|Warhorse|Wasp|Water Drops|Watermelon|Winged Helm|Winter Hat|Wise Raven|Worker Ant|Yin-Yang|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Ginger Cookie"] = {
        models = string.split("Adam|Amaretto|Banana Bread|Bavarian|Beach Party|Berry Button|Bio Glow|Black Beard|Bone Appétit|Bordeaux|Brand New|Bronze|Brownie|Candy Bar|Candy Cane|Cardamom|Champagne|Cheesecake|Choco Glazed|Choco Swirl|Cinnamon|Cocoa Powder|Coffee Break|Cookie Claus|Cooking...|Cop Cake|Crunched|Dandy Candy|Dark Almond|Dracula|Eskimo|Eve|Faint Blush|Frostbite|Frosty|Frozen Dough|Galleta|Gentleman|Ginger Geek|Ginger Grape|Glowberry|Golden Boy|Hazel Bezel|Headless|Hello Cookie|Herb Garden|Hulking|Ice Latte|Icing Sugar|Johnny Ash|Jolly Roger|Le Biscuit|Lebkuchen|Lil Ginger|Madagascar|Marshmallow|Marzipan|Matrix|Melonius|Mint Fringe|Moon Dust|Mr. Biscuit|Opposite|Paprika|Pepe Pryanik|Periwinkle|Pika Pika|Pink Molasses|Pistachio|Platinum|Pun-Cake|Raspberry|Red Scarf|Red Velvet|Reel Cookie|Rose Gold|Rose Water|Royal Sundae|Rubber Duck|Santa Claus|Shanker|Shortbread|Silver|Snowman|Sprinkles|Strawberry|Sugar Star|Sunspot|Sweetheart|Telegram|Template|Tied Up|Toblerone|Toffee|Truffle|Unicorn|Universe|Vanilla|Waffle|White Gold", "|"),
        symbols = string.split("Alert Serpent|All-Seeing Eye|Anchor|Apple|Ball|Bandage|Bascinet|Beer|Bottlenose|Bowtie|Brain|Bread|Bunny|Bunny Ears|Burger|Candle|Candy|Cap|Carrot|Celtic Wolf|Champagne|Cheese|Chest|Chili Pepper|Christmas Tree|Clubs|Cocktail|Coconut|Coin Purse|Cone|Cookie|Crab|Crown|Cupcake|Cursor|Dessert|Diamond|Dolphin|Egg|Eikthyrnir|Evil Dragon|Festive Wreath|Fire|Fireworks|Flashlight|Fleur-de-lis|Flower|Full Moon|Garden Pot|Gift Box|Gingerbread|Glasses|Grape|Hammerhead|Hazelnut|Heart|Heater Shield|Hot Drink|Hourglass|Ice Cream|Ice Pop|Ice Skates|Inca Sun|Inguz Rune|Jewel|Jingle Bell|Khinkali|Kitsune|La Corona|Legionary|Light Bulb|Mafdet|Magic Vial|Magic Wand|Mannaz Rune|Mask|Meat Leg|Mistletoe|Mittens|Moon Eagle|Mountain Goat|Mustache|New Year’s Eve|Nordic Wolf|Oak Leaf|Obon Lantern|Oculus|Omusubi|Origami|Ornament|Owl|Phoenix|Pickaxe|Piggy Bank|Planet|Plum|Rain Drop|Ram of Amun|Red Deer|Rook|Royal Crown|Rudolph|Santa Hat|Sea Horse|Seahorse|Shield|Shooting Star|Sleepy Unicorn|Snow Angel|Snowflake|Snowman|Spades|Spanner|Sparks|Star|Stocking|Strawberry|Sumerian Bird|Sun Lion|Sushi Rolls|Takoyaki|Thunderbird|Tie|Toilet Paper|Trickster Fox|Turkey|Valkyrie|Venetian Mask|Viper|Wagasa|Watermelon|White Deer|Winter House|Wise Raven|Worker Ant|Wreath", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Heroic Helmet"] = {
        models = string.split("Aegean Sea|Ancient Gold|Aphrodite|Athena|Atlantis|Bengal Tiger|Biker Warrior|Black Thorn|Blue Parrot|Bounty Hunter|Centurion|Chainsaw|Chieftain|Cyberpunk|Desert Camo|Dynamo|Equalizer|Frozen Aegis|Galea Alba|Giraffe|Gladiator|Happy Frog|Hard Hat|Hard Rock|Hippotigris|Inferno|King Leonidas|King Midas|Ladybug|Liberty|Maya Warrior|Mercurial|Milk Legend|Mythic Green|Nekonidas|Neon Legion|Old Leather|Pale Guard|Pancake|Phoenix|Pickelhaube|Praetorian|Punk Skull|Quackus|Skeleton|Son of Ares|Spartan|Steampunk|Unicorn|Watermelon", "|"),
        symbols = string.split("Academic Cap|Acorn|Alarm|Alert Serpent|All-Seeing Eye|Anchor|Ancient Urn|Anubis|Astronaut|Avocado|Aztec Totem|Baby Bottle|Ball|Bandage|Bascinet|Bastet|Battle Axe|Beer|Beret|Bicorne|Birthday Cake|Bishop|Black Cat|Bobble Hat|Bonsai|Book|Bottle|Bottlenose|Bowler Hat|Bread|Breeze|Bug|Bull of Heaven|Bunny|Cactus|Calm Wolf|Candle|Candy|Carambola|Carrot|Cash|Celtic Cross|Celtic Wolf|Champagne|Cherry|Chest|Chili|Cicada|Clover|Clubs|Coat of Arms|Cobra|Cocktail|Coin|Coin Purse|Conch|Conical Hat|Coonskin Cap|Corn|Cow Skull|Crab|Cricket Helmet|Crusader|Crusader Cross|Crystal|Crystal Ball|Dagger|Deerstalker|Diamond|Dice|Divine Falcon|Doberman|Donut|Double Axe|Earflap Hat|Easter Bunny|Egg|Eikthyrnir|Elf Hat|Evil Dragon|Feather|Fehu Rune|Fenrir|Fireman Hat|Fish Skeleton|Fishing Hook|Flag|Flat Cap|Fleur-de-lis|Flying Dragon|Fried Egg|Full Moon|Garden Pot|Geisha Fan|Gem|Genie Lamp|Gift Box|Glasses|Golden Scarab|Greek Helmet|Grenade|Griffon|Gua Pi Mao|Hammerhead|Hand of God|Handset|Heart|Heater Shield|Heraldic Lily|Hersir|Holy Grail|Horseshoe|Hot Matcha|Ice Pop|Illuminati|Imperial Lion|Inca Sun|Inguz Rune|Jewel|Jolly Roger|Jörmungandr|Jumbo Pencil|Kashket|Kite|Kitsune|Kitsune Mask|Knight|Koala|Kudu Totem|Ladybug|Legionary|Lemon|Light Bulb|Like|Lion King|Lion of Babylon|Love Lock|Mafdet|Magic Vial|Magic Wand|Maple|Mask|Mayan Moth|Money Bag|Monstera|Moon|Moon Eagle|Moon Face|Moose Head|Morgenstern|Mountain Goat|Mountain Lion|Musical Note|Mustache|Neptune|Nigiri|Nordic Wolf|Novus Ordo|Oak Leaf|Obon Lantern|Octopus|Oculus|Okami Wolf|Ouroboros|Owl|PC Mouse|Palette|Paper Crane|Paper Lantern|Paw Print|Peace Dove|Pegasus|Pickaxe|Piggy Bank|Pirate Scull|Pizza Slice|Planet|Plume|Plume Shako|Pomegranate|Pyramid|Radar|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ribeye Steak|Ring|Rook|Rooster|Rose|Royal Crown|Sailor Hat|Sakura|Sakura Flower|Sauron|Scarab|Scissors|Scorpion|Sea Dragon|Sea Horse|Shako|Shark Knife|Shinto Shrine|Shooting Star|Shuriken|Silver Ibis|Skull|Snail|Spellbook|Spider Web|Star|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sword|Teru Bōzu|Tetsubin|The Eye|Thor Hammer|Tiki Mask|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trickster Fox|Trinity Knot|Trophy|Tsunami|Turkey|Turtle|Twin Koi|Twin Peaks|Two Katanas|UFO|Unicorn|Valkyrie|Venetian Mask|Viking|Viking Shield|Visor|Vortex|Wagasa|War Bonnet|Warhorse|Wasp|Watching Sun|Wepwawet|White Deer|Winged Helm|Winter Hat|Wise Raven|Wolf Rage|Wontons|Wreath|Yin-Yang|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Hoarse Horse"] = {
        models = string.split("Akhal-Teke|Amber Sunstone|Amethyst|Antique|Apocalypse|Arabian|Areion|Argymak|Art Deco|Astral Strider|Automaton|Bloodstone|Borealis|Brick Steed|Bronze Mane|Buzzy Forest|Carnival|Carousel|Cavalry|Ceramic|Champagne|Charger|Chromium|Cog Steed|Conquest|Cream Wing|Crusader|Crystal|Dark Cyborg|Dark Steed|Deadline|Death|Detective|Diamond|Doom Knight|Draco Flame|Dymkovo|Dynamics|Dynasty|Eco|Elden Mount|Emerald|Expressionism|Famine|Gaussian Splat|Glam Rock|Gold Rush|Golden Dream|Golden Sky|Goldstrike|Great Khan|Griffin|Gym Legend|Gzhel|Heavy Metal|Hellfire|Holly Jolly|Horse Patrol|Hyrule Gold|Incitatus|Jersey Devil|Kelpie|Kintsugi|Lamassu|Lich King|Lightning Star|Maharaja|Mahogany|Meme Legend|Metal Hoof|Metallic Soul|Midas Stripes|Minehorse|My Pony|Neon Ghost|Night Mare|Nightbreaker|Origami|Plague Doctor|Porcelain|Prairie Wind|Prismatic|Prisoner|Protein|Qilin|Rawhide|Red Longma|Red Pearl|Roach|Romany Rose|Royal Topaz|Samurai|Scandi|Secret Order|Sheriff|Shou|Silverglow|Sleipnir|Sparkle Horse|Stained Glass|Steppe Master|Sweet Treasure|Techno Horse|Templar|Terrazzo|Timber Troy|Totem|Troy|Twinkle Pony|Tziminchac|Urban Rebel|Vice City|Violet Guard|Void|Voidborn Steed|War|Yin-Yang", "|"),
        symbols = string.split("Acorn|Ancient Urn|Anubis|Arabian Horse|Arcane Mirror|Axe|Banner|Bascinet|Battle Axe|Bearskin|Bee|Bicorne|Bishop|Bonsai|Bow Tie|Bowler Hat|Breeze|Bull of Heaven|Calm Wolf|Candle|Cat Mask|Cavalier Hat|Champagne|Chest|Clover|Clubs|Coat of Arms|Coin|Coin Purse|Cow Skull|Cowboy Hat|Crown|Crusader|Crusader Cross|Crystal|Crystal Ball|Dagger|Deerstalker|Diamond|Diamonds|Dice|Doberman|Dolphin|Double Axe|Dragonfly|Eagle|Earth|Eikthyrnir|Elephant|Evil Dragon|Feather|Fedora|Fehu Rune|Fenrir|Fire|Firebird|Fish|Fleur-de-lis|Flower|Flying Dragon|Full Moon|Galaxy|Gear|Geisha Fan|Gem|Genie Lamp|Ghost|Glasses|Gold|Greek Helmet|Griffon|Guitar|Hand of God|Heart|Heater Shield|Heraldic Lily|High Hat|Holy Grail|Horned Helm|Horseshoe|Hourglass|Imperial Lion|Inguz Rune|Iron Helmet|Jewel|Jolly Roger|Jörmungandr|Key|Kitsune|Kitsune Mask|Knight|La Corona|Leaf|Legionary|Lightning|Lily|Lion Head|Lion of Babylon|Lotus Flower|Love Lock|Magic Vial|Magic Wand|Mannaz Rune|Manta Ray|Maple Leaf|Mask|Money Bag|Moon|Moon Cross|Moon Eagle|Moose Head|Morgenstern|Mountain Lion|Musical Note|Mustang|Nemean Lion|Neptune|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Origami|Ouroboros|Owl|Palette|Paper Crane|Paper Lantern|Pawn|Pearl|Pegasus|Phoenix|Pickaxe|Piggy Bank|Pirate Hat|Planet|Plume|Plume Shako|Polar Bear|Police Badge|Potion|Pumpkin Coach|Rhino Warrior|Ring|Rook|Rose|Royal Crown|Royal Turban|Sakura|Sakura Flower|Sea Dragon|Sea Horse|Seahorse|Serpent|Shako|Sharp Sword|Shield|Shinto Shrine|Shooting Star|Shortsword|Shuriken|Skull|Sleepy Unicorn|Spades|Sparks|Spellbook|Star|Star Crown|Sun|Sun Lion|Sword|Sword Fight|Telescope|Tetsubin|The Eye|Thor Hammer|Tie|Tiki Mask|Top Hat|Tree of Life|Trickster Fox|Tricorne|Trinity Knot|Trophy|Tulip|Turtle|Twin Koi|Two Katanas|Unicorn|Unicorn Head|Valkyrie|Venetian Mask|Viking|Viking Shield|Vortex|Wagasa|Warhorse|Winged Helm|Wolf Rage|Wreath|Yin-Yang", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Ice Cream"] = {
        models = string.split("Apple Dip|Banana|Beehive|Berry Split|Bite-Size|BiteCoin|Brain Freeze|Bubbles|Choco Almond|Citrus|Cold Fusion|Cold Steel|Crude Oil|Cryo Pepe|Crystal|Cucumber|Cupid Aim|Cyclone|Divine Justice|Emperor|Extra Spicy|Fresh Berry|Fried Chicken|Funky Disco|Ghost Biters|Gold Ingot|Golden Drake|Granite|Ice Craft|Kiwi Sorbet|Kraken|Pawpsicle|Pharaoh|Pigeon|Plastic Pop|Poopsicle|Precious|Resistance|Shivery|Stardust|Starlit|Starship|Strawberry|TNT Stick|Ton Cone|Trio Scoop|Utya Pop|Vice Dream|Watermelon|Whisker", "|"),
        symbols = string.split("Academic Cap|Alert Serpent|Anchor|Ancient Urn|Apple|Arabian Horse|Astronaut|Avocado|Axe|Aztec Falcon|Aztec Totem|Ball|Banana|Bandage|Battle Axe|Beanie|Bee|Beer|Bell Pepper|Beret|Bicorne|Bike Helmet|Blood Drop|Bone|Book|Bottle|Bottlenose|Bow Tie|Bowler Hat|Brain|Bread|Breeze|Bubbles|Bug|Bunny|Burger|Cactus|Calm Wolf|Candle|Candy|Car|Carambola|Carrot|Cash|Celtic Cross|Champagne|Cheese|Cherry|Chest|Coat of Arms|Cobra|Cocktail|Coin Purse|Conch|Conical Hat|Coonskin Cap|Crab|Crescent|Cricket Helmet|Croissant|Crown|Cupcake|Dagger|Deerstalker|Dolphin|Donut|Double Axe|Dragonfly|Easter Egg|Elephant|Elf Hat|Eye of Horus|Fedora|Fenrir|Fire|Fish Skeleton|Flag|Flashlight|Fleur-de-lis|Flipper|Flower Sun|Full Moon|Galaxy|Gamepad|Garden Pot|Geisha Fan|Gem|Glasses|Gold|Grape|Griffon|Gua Pi Mao|Hamburger|Hammerhead|Handset|Heart|Hermit Shell|Hersir|High Heels|Horned Helm|Horseshoe|Ice Cream|Ice Pop|Imperial Lion|Inguz Rune|Jester Hat|Jewel|Khinkali|Kite|Kudu Totem|Leaf|Leprechaun|Lightning|Lion King|Lotus Flower|Love Letter|Love Lock|Manta Ray|Maple|Maple Leaf|Mask|Mayan Moth|Moon|Moon Eagle|Mustang|Narcissus|Nigiri|Obon Lantern|Omusubi|Onigiri|Oxen of Fire|PC Mouse|Paper Lantern|Paschal Lamb|Paw|Pawn|Peace Dove|Pear|Pearl|Pencil|Pickaxe|Piggy Bank|Pilot Hat|Pirate Scull|Piñata|Plum|Police Badge|Pumpkin Coach|Pyramid|Radar|Rain Drop|Ram of Amun|Rhino Warrior|Ring|Rose|Royal Turban|Sailor Hat|Scarab|Scissors|Sea Dragon|Sea Jelly|Serpent|Sharp Sword|Shell|Shield|Shooting Star|Shuriken|Sleepy Unicorn|Spider|Spring Chick|Sprout|Star Crown|Steampunk Hat|Sumerian Bird|Sun Lion|Sword|Tetsubin|The Eye|Thunderbird|Tiki Mask|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trinity Knot|Tulip|Turkey|Twin Koi|Twin Peaks|Two Katanas|UFO|Unicorn Head|Vortex|War Bonnet|War Tiger|Watermelon|Winged Helm|Wizard Hat|Wreath", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Input Key"] = {
        models = string.split("Angel|Astrobot|Ban Hammer|Bitcoin|Black Hole|Blockchain|Champion|Chill Key|Coffee|Continue|Countdown|Creeper|Ctrl+Pi|Doomsday|Earth|End Game|Euro|Gold Star|Hashtag|Helipad|Hot Grill|Incredible|Infinity|Jackpot|Joker|LOL|Like Button|Love Button|Magic 8 Ball|Major|Matrix|Money Printer|Ninja|Nom-Nom|Parking Lot|Phosphorus|Play Button|Press F|Purrfect Key|Quad Damage|Raido Rune|Red Dice|Ronaldo|Scared Cat|Search Engine|Snoop Dogg|Submit Button|Swimming Pool|Switch|Telegram|The King|Typewriter|Underwood|Utya|V For Vegan|Verification|Volcano|Woodland|X-Ray|Zombie", "|"),
        symbols = string.split("Alarm|Alert Serpent|Amour Scoops|Ancient Urn|Anubis|Axe|Aztec Falcon|Ball|Balloon|Banana|Bandana|Banner|Baseball Cap|Basketball|Bastet|Battle Axe|Bearskin|Bee|Bellflower|Bike Helmet|Blooms|Bobble Hat|Bonsai|Bougainvillea|Bow Tie|Brain|Bread|Bubble Tea|Bubbles|Bull of Heaven|Cactus|Candle|Cap|Carambola|Carnation|Celtic Cross|Cheese|Chick|Clematis|Coat of Arms|Cobra|Cocktail|Coffee Bean|Conch|Coonskin Cap|Corn|Cowboy Hat|Crab|Cricket Helmet|Crusader|Crusader Cross|Crystal|Crystal Ball|Cupcake|Cupid Archer|Cute Bear|Dagger|Dandelion|Date Pin|Deerstalker|Dessert|Diamond|Divine Falcon|Doctor Hat|Doghouse|Earflap Hat|Earth|Easter Egg|Eggplant|February 14|Fehu Rune|Flamingo|Fleur-de-lis|Flirty Message|Flower Cross|Flower Sun|Flower Tulip|Fluffy Wolf|Flying Dragon|Flying Heart|Glasses|Golden Scarab|Grape|Greek Sun|Grenade|Griffon|Gua Pi Mao|Guitar|Handcuffs|Handset|Hard Hat|Heart|Heart Balloon|Heart Glasses|Heart Ring|Hearts|Hedgehog|Heraldic Lily|High Hat|High Heels|Holy Grail|Horned Helm|Hot Matcha|Hourglass|Ice Pop|Illuminati|Imperial Lion|Inca Sun|Ink Pen|Iris|Jester Hat|Jörmungandr|Kashket|Key|Kite|Knight|Koala|Kudu Totem|Ladybug|Like|Like Button|Lily|Lingerie|Lion King|Lotus Flower|Love|Love Berry|Love Bulb|Love Candy|Love Cherry|Love Daisy|Love Letter|Love Potion|Love Puzzle|Lovely Key|Lovestruck|Loving Heart|Mafdet|Magic Hat|Magic Vial|Magic Wand|Mailbox|Mannaz Rune|Maple|Mask|May Bells|Monarch|Moon|Moon Cross|Moon Eagle|Moose Head|Moto Helmet|Muffin|Musical Note|Neko Mask|Neptune|Nordic Wolf|Novus Ordo|Oak Leaf|Obon Lantern|Oculus|Orchid|Oxen of Fire|PC Mouse|Padlock|Pansy|Party Hat|Party Popper|Passion Latte|Peace Dove|Pear|Pearl|Pegasus|Pencil|Piggy Bank|Piranha|Pixel Heart|Plume|Plume Shako|Plumeria|Poppy|Pussy Willow|Pyramid|Rabbit Mask|Radar|Ribeye Steak|Ring|Robin Hood|Rooster|Rose|Rose Blossom|Rose Bud|Royal Turban|Sakura Flower|Sauron|Sea Dragon|Serpent|Shako|Shark Knife|Shooting Star|Shortsword|Shuriken|Smartphone|Snowdrop|Sombrero|Sparks|Spicy Chilli|Spider Lily|Spider Web|Spirit Impala|Spring Chick|Starflower|Stilettos|Strelitzia|Succubus|Sunbloom|Sushi Rolls|Sword|Takoyaki|Tamagotchi|Teddy Bear|Telescope|Teru Bōzu|The Eye|Thief|Thor Hammer|Thunderbird|Tic-Tac-Toe|Tie|Tiki Mask|Toilet|Top Hat|Totem Bear|Toy Bucket|Tribal Shield|Tulip Bloom|Turban|Twin Koi|Two Hearts|Two Katanas|Venetian Mask|Viper|Wagasa|War Bonnet|Warhorse|Water Drops|Wepwawet|Winter Hat|Wizard Hat|Wontons", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Jingle Bells"] = {
        models = string.split("Antique|Barbie|Bell Hive|Bellrog|Berry Bell|Black Gold|Blue Chrome|Blue Ribbon|Blue Sapphire|Blue Shadows|Brick Wall|Bubble Pop|Buffering|Bullfinch|Bumblebell|Candy Houses|Cash Bags|Cash Machine|Cast Bronze|Cherry|Circus|Citrus Bell|Classic Cane|Color Shift|Conductive|Confection|Copper Pink|Cozy Winter|Crimson Steel|Crystal|Cyber Glow|Dark Secret|Deep Roots|Dolls|Dragon Lantern|Duality|Dusty Rose|Elsa Bell|Fabergé|Festive Duo|Festive Night|Fire and Ice|Fish Bowl|Flashlights|Fractal|Galaxy|Gamer Color|Gingerbread|Glacier|Glass Bloom|Glitch|Golden Cane|Golden Dice|Grinch|Harlequin|Heatwave|Hedgehogs|Hot Cherry|Hypno Swirl|Ice Chime|Ice Queen|Inner Glow|Jade Jingle|Jam Jar|Jeweler|Jungle Bloom|Krampus|LED Disco|Launchpad|Lichen|Lilac Chime|Lipstick|Liquid Glass|Lithograph|Little Gifts|Lothlorien|Love Song|Lucky Bell|Magnet|Maneki Neko|Meadow|Melting|Monochrome|Motion Blur|Mushrooms|Neon Light|New Blooms|Nightshade|Noble Pearl|Nutcracker|Old Steel|Orchestra|Orchid Ring|Pale Moss|Peonies|Peppermint|Pharaoh|Pink Bow|Pink Crystal|Pink Pearl|Pink Season|Pink Twilight|Placeholder|Polynesia|Puppet|Purple Glass|Purple Horns|Purple Jingle|Purple Ring|Radar|Rainforest|Red Lotus|Red Petals|Red Sparkle|Reindeer|Ribbit|Rose Gold|Royal Call|Royal Charm|Royal Hour|Sagebrush|Saltwater|Santa Claus|Santa Hat|Sarcophagus|Scarlet Leaf|Shiny Opal|Silver Bells|Silver Maces|Sleigh Bells|Soft Blush|Solid Gold|Spinner|Spring Knell|Star Prize|Steampunk|Stranding|Strawberry|Sylvan Echo|Teal Rust|Test Image|Tinker Bell|Topsoil|Tulip Time|Uranium|Waffle Cone|White Gold|White Owl|Wind Chimes|Woodland|Yule Bells", "|"),
        symbols = string.split("Acorn|Alkonost|Anchor|Apple|Arabian Horse|Avocado|Baphomet|Bee|Bell Pepper|Boat|Book|Bottlenose|Bow Tie|Bowtie|Brain|Bubble Tea|Bunny|Burger|Calm Wolf|Candle|Candy|Car|Champagne|Cherry|Chest|Chili|Christmas Tree|Clover|Cocktail|Coconut|Coffee Bean|Coin Purse|Conch|Cone|Cookie|Corn|Crab|Croissant|Crown|Crusader|Crystal Ball|Cupcake|Cursor|Dessert|Diamond|Diamonds|Eikthyrnir|Feather|Fehu Rune|Festive Wreath|Fire|Firebird|Fireworks|Fish|Fish Skeleton|Flipper|Garden Pot|Genie Lamp|Gift Box|Gingerbread|Gold|Grape|Guitar|Hand of God|Heart|Hedgehog|Hot Drink|Ice Pop|Ice Skates|Jingle Bell|Jumbo Pencil|Key|Knight|Leaf|Lemon|Lemon Slice|Lightning|Like|Lily|Magic Wand|Maple Leaf|Melon|Mistletoe|Mittens|Moon|Moose Head|Mountain Goat|Mountain Lion|Mushroom|Narcissus|New Year’s Eve|Nordic Wolf|Octopus|Ornament|Ouroboros|Oxen of Fire|Palette|Paw|Phoenix|Piggy Bank|Pineapple|Pizza Slice|Piñata|Plume|Police Badge|Pomegranate|Ram of Amun|Rocket|Rudolph|Sakura|Santa Hat|Scarab|Sea Horse|Sea Jelly|Sharp Sword|Shooting Star|Skull|Snow Angel|Snowflake|Snowman|Spanner|Sparks|Star|Stocking|Sumerian Bird|Sun Mountain|Toilet|Totem Bear|Trophy|Tulip|Turkey|Twin Peaks|UFO|Unicorn Head|Venetian Mask|White Deer|Winter House|Wolf Rage", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Jolly Chimp"] = {
        models = string.split("Abubu|Alarm Ape|Ape Puppet|Artist|Baby Kong|Bananas|Bank Robber|Bellboy|Belle Bang|Busy Mom|Cavegirl|Caveman|Cherub|Chimp Imp|Chimpool|Clash Elixir|Coco Lime|Count Macaqula|Crystal|Early Adopter|Farm Girl|Fool King|French Cafe|Genie|Golden Monkey|Gravity Bangs|Grayscale|Hex Witch|Hot Springs|Howler|Jason|Jungle Pop|Knight|La Baboon|Liberation|Little Sister|Luminous|Monkey Mouse|Olympia|Patchwork|Policeman|Retro Cartoon|Robo Kong|Shaman|Silverback|Smash King|Snow Yeti|Tired Primate|Toddler|Tourist", "|"),
        symbols = string.split("Acorn|Alarm|Alert Serpent|Alkonost|Anubis|Apple|Arcane Mirror|Astronaut|Baby Bottle|Ball|Bamboo|Banana|Bandana|Banner|Baphomet|Bascinet|Baseball Cap|Battle Axe|Beanie|Bearskin|Bee|Beer|Beret|Birthday Cake|Boat|Bobble Hat|Bonsai|Book|Bottle|Bottlenose|Bowler Hat|Bread|Breeze|Bucket Hat|Bunny Ears|Burger|Candle|Candy|Car|Cavalier Hat|Celtic Cross|Chef Hat|Cherry|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coin Purse|Conch|Cone|Conical Hat|Corn|Crab|Crescent|Crown|Crusader|Crystal|Cupcake|Dagger|Dessert|Dice|Divine Falcon|Doberman|Doctor Hat|Doghouse|Donut|Drug|Duck Face|Eagle|Earflap Hat|Earth|Easter Bunny|Easter Egg|Egg|Elephant|Evil Dragon|Feather|Fenrir|Fez|Fireman Hat|Fishing Hook|Flamingo|Flashlight|Flipper|Flower|Flying Dragon|French Fries|Fried Egg|Full Moon|Gamepad|Gear|Genie Lamp|Gift Box|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Grenade|Gua Pi Mao|Guitar|Hamburger|Hammerhead|Handset|Hazelnut|Hedgehog|Heraldic Lily|Hermit Shell|Hersir|High Hat|High Heels|Hippo|Horn|Horned Helm|Ice Cream|Imperial Lion|Inguz Rune|Ink Pen|Iron Helmet|Jester Hat|Jewel|Jörmungandr|Kashket|Keffiyeh|Kitsune|Kudu Totem|Ladybug|Leaf|Legionary|Lemon|Leprechaun|Lightning|Lily|Love Letter|Mafdet|Magic Hat|Magic Wand|Mannaz Rune|Manta Ray|Maple|Mask|Mayan Moth|Meat Leg|Moai Head|Monarch|Monstera|Moon Face|Morgenstern|Musical Note|Mustang|Nemean Lion|Neptune|Oak Leaf|Octopus|Oculus|Okami Wolf|Omusubi|Onigiri|Origami|Owl|PC Mouse|Paper Crane|Paper Lantern|Paschal Lamb|Paw|Paw Print|Pawn|Pencil|Phoenix|Piggy Bank|Pilot Hat|Pineapple|Piranha|Pith Helmet|Plume Shako|Police Hat|Press Hat|Propeller Cap|Puzzle|Pyramid|Radar|Rain Drop|Ram of Amun|Ramen|Ribeye Steak|Ring|Robin Hood|Rocket|Rook|Rooster|Rose|Royal Turban|Sakura Flower|Sauron|Scarab|Scissors|Scorpion|Sea Dragon|Sea Jelly|Seahorse|Serpent|Shark Knife|Shell|Shooting Star|Silver Ibis|Sleepy Unicorn|Smartphone|Snail|Sombrero|Spades|Spellbook|Spirit Impala|Sprout|Star Crown|Strawberry|Sumerian Bird|Sun|Sun Lion|Sunflower|Sword|Teru Bōzu|Totem Bear|Tribal Shield|Tricorne|Trinity Knot|Trophy|Tsunami|Turban|Two Katanas|UFO|Unicorn|Unicorn Head|Ushanka|Viking|Viking Shield|Viper|Vortex|Wasp|Watching Sun|Watermelon|Wepwawet|White Deer|Winged Helm|Winter Hat|Wise Raven|Wizard Hat|Worker Ant|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Liberty Figure"] = {
        models = string.split("Ali|Amethyst|Aquamarine|Astronaut|Baywatch|Block Lady|Burger Queen|Carrara|Chieftain|Columbia|Columbus|Cowboy|Deputy|Diamond|Earhart|Edison|Excelsior|Fire Opal|Ford|Gearhead|Girl Scout|Gold Rush|Golden Torch|Hippie|Homeland|Hula Girl|Ice Queen|Independence|Jacqueline|Jester|Jordan|Justice|King of Rock|Lincoln|MAGA|Marilyn|Miss USA|Moonwalker|Obsidian|Oppenheimer|Peridot|Pitcher|Plushie|Psycho|Pumpkin|Quarterback|Rebel Royal|Rebellion|Red Porcelain|Rose Quartz|Ruby Flame|Settler|Street Beats|Tesla|Treant|Uncle Sam|Warhol|Washington|West Egg|iFather", "|"),
        symbols = string.split("Academic Cap|Alarm|Alert Serpent|Alkonost|Anchor|Ancient Urn|Anubis|Astronaut|Axe|Aztec Falcon|Baby Bottle|Banner|Baphomet|Baseball Cap|Bearskin|Bee|Beer|Bicorne|Bike Helmet|Birthday Cake|Bobby Helmet|Book|Bottlenose|Bow Tie|Brain|Bread|Breeze|Bubbles|Bull of Heaven|Bunny|Burger|Cactus|Calm Wolf|Candle|Candy|Car|Carambola|Carrot|Cat Mask|Cavalier Hat|Celtic Cross|Celtic Wolf|Cheese|Cherry|Chick|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Conch|Cone|Coonskin Cap|Corn|Cowboy Hat|Crescent|Cricket Helmet|Croissant|Crown|Crystal|Deerstalker|Diamonds|Dolphin|Donut|Double Axe|Dragonfly|Eagle|Easter Egg|Egg|Eggplant|Evil Dragon|Feather|Fedora|Fehu Rune|Fez|Firebird|Fireman Hat|Flag|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flower Sun|Flower Tulip|Flying Dragon|Full Moon|Galaxy|Geisha Fan|Ghost|Gift Box|Gold|Greek Helmet|Greek Sun|Griffon|Guitar|Hamburger|Handset|Hard Hat|Hedgehog|Heraldic Lily|Hermit Shell|Hersir|High Heels|Hippo|Holy Grail|Horned Helm|Hot Matcha|Hourglass|Ice Cream|Ice Pop|Illuminati|Ink Pen|Iron Helmet|Jellyfish|Jewel|Jolly Roger|Jörmungandr|Kashket|Kitsune Mask|Knight|Koala|Kudu Totem|Ladybug|Leaf|Legionary|Light Bulb|Like|Lily|Lion King|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Vial|Mannaz Rune|Maple Leaf|Mask|Mining Helmet|Money Bag|Moon Cross|Moon Eagle|Moon Face|Moose Head|Morgenstern|Moto Helmet|Mountain Goat|Musical Note|Mustache|Nemes|Neptune|Nigiri|Novus Ordo|Octopus|Okami Wolf|Origami|Owl|Paper Crane|Party Hat|Paschal Lamb|Paw|Paw Print|Pencil|Phoenix|Pickaxe|Pineapple|Piranha|Pith Helmet|Pizza Slice|Piñata|Plum|Plume Shako|Polar Bear|Police Badge|Porrige|Potion|Press Hat|Pumpkin Coach|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ribeye Steak|Ring|Rocket|Rooster|Royal Crown|Royal Turban|Sailor Hat|Sakura|Scorpion|Sea Horse|Sea Jelly|Serpent|Shako|Sharp Sword|Shell|Shooting Star|Shortsword|Shuriken|Silver Ibis|Snail|Sombrero|Spanner|Sparks|Spellbook|Spirit Impala|Spring Chick|Sprout|Star|Steampunk Hat|Straw Hat|Strawberry|Sumerian Bird|Sun|Sunflower|Telescope|Tetsubin|Thief|Thor Hammer|Thunderbird|Tie|Tiki Mask|Top Hat|Totem Bear|Toy Bucket|Trickster Fox|Tricorne|Trinity Knot|Trophy|Tsunami|Tulip|Turban|Turtle|Twin Peaks|UFO|Unicorn Head|Valkyrie|Venetian Mask|Viking Shield|Visor|Wagasa|Wasp|Watching Sun|Wise Raven|Wontons|Worker Ant|Wreath|Yin-Yang|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Light Sword"] = {
        models = string.split("Absinthe|Andromeda|Bananakin|Bifrost|Brand Name|Clown Wars|Comics|Crystal Queen|Cultist|Darksaber|Doom Slayer|Double Time|Dragonfire|Duelist|Electric Force|Enforcer|Eva Unit-01|Fruit Katana|Fukushimmer|Fury of Kylo|Gaslight|Hoth Aurora|Hyperdrive|Jedi Luke|Jedi Princess|Jet Fuel|Lava Forge|Lava Lash|Lotus Saber|Love Samurai|Low Battery|Master Yoda|Might of Maul|Nunchaku|Phantom|Police Droid|Polygon|Prismatic|Quasar|Refraction|Sensei|Stargazer|Steve|Stick|Super Saiyan|The Skywalker|The Tempest|Toy Blade|Tsunami|Valhalla|Windu|Wrath of Vader", "|"),
        symbols = string.split("Acorn|Alarm|Alert Serpent|Alkonost|All-Seeing Eye|Anchor|Apple|Arcane Mirror|Axe|Aztec Falcon|Baby Bottle|Banana|Bandana|Beanie|Bee|Beer|Beetle|Bell Pepper|Beret|Bike Helmet|Birthday Cake|Black Cat|Blood Drop|Bobby Helmet|Bone|Book|Bottle|Brain|Breeze|Bubble Tea|Bucket Hat|Bug|Bull of Heaven|Bunny|Burger|Cactus|Candy|Cap|Carrot|Cavalier Hat|Celtic Cross|Champagne|Cheese|Chick|Chili|Chili Pepper|Cocktail|Coffee Bean|Coin|Coin Purse|Cone|Conical Hat|Coonskin Cap|Cow Skull|Crab|Crescent|Crown|Crusader|Cursor|Diamonds|Divine Falcon|Doctor Hat|Dolphin|Double Axe|Drug|Earflap Hat|Easter Egg|Egg Basket|Eggplant|Eikthyrnir|Elephant|Elf Hat|Evil Dragon|Eye of Horus|Feather|Fire|Fireman Hat|Fish|Fish Skeleton|Flamingo|Flashlight|Flat Cap|Flipper|Flower|Flower Cross|Flying Dragon|French Fries|Fried Egg|Galaxy|Gamepad|Garden Pot|Gear|Geisha Fan|Gem|Ghost|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Greek Helmet|Griffon|Gua Pi Mao|Guitar|Hamburger|Hammerhead|Hand of God|Handset|Hard Hat|Heraldic Lily|High Heels|Holy Grail|Horn|Horned Helm|Hot Matcha|Hourglass|Ice Cream|Ice Pop|Illuminati|Inguz Rune|Iron Helmet|Jolly Roger|Kashket|Keffiyeh|Key|Kite|Kitsune|Kitsune Mask|Knight|Koala|Kudu Totem|La Corona|Leaf|Legionary|Lemon Slice|Like|Lily|Lion King|Lion of Babylon|Lotus Flower|Love Lock|Magic Hat|Magic Vial|Magic Wand|Mannaz Rune|Maple|Mayan Moth|Melon|Mining Helmet|Monarch|Money Bag|Moon Cross|Moon Eagle|Moon Face|Morgenstern|Mountain Goat|Mountain Lion|Musical Note|Mustache|Mustang|Nemes|Neptune|Nigiri|Nordic Wolf|Novus Ordo|Oak Leaf|Obon Lantern|Oculus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|Palette|Paper Crane|Paper Lantern|Paschal Lamb|Pawn|Peace Dove|Peaked Cap|Pearl|Phoenix|Piggy Bank|Pilot Hat|Pineapple|Pirate Hat|Pith Helmet|Pizza Slice|Piñata|Planet|Plume|Polar Bear|Police Badge|Pomegranate|Propeller Cap|Pumpkin Coach|Puzzle|Pyramid|Radar|Rain Drop|Ramen|Rhino Warrior|Ring|Rook|Royal Crown|Royal Turban|Sailor Hat|Sakura Flower|Sea Dragon|Sea Horse|Shell|Shinto Shrine|Shooting Star|Shuriken|Silver Ibis|Skull|Sleepy Unicorn|Smartphone|Spellbook|Spring Chick|Sumerian Bird|Sun Mountain|Sushi Rolls|Sword Fight|Telescope|Teru Bōzu|Tetsubin|The Eye|Thief|Thor Hammer|Tiki Mask|Toy Bucket|Tribal Shield|Tricorne|Trophy|Turban|Turkey|Turtle|Twin Koi|UFO|Unicorn|Unicorn Head|Ushanka|Valkyrie|Viking|Viking Shield|Visor|Vortex|Wagasa|Wasp|Watermelon|Wepwawet|White Deer|Wise Raven|Wolf Rage|Wontons|Worker Ant", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Lol Pop"] = {
        models = string.split("Andromeda|Angelina|Bitter Lemon|Blender|Blood Ember|Blood Sucker|Blue Goo|Blueberry Pie|Bubblegum|Cappuccino|Caramel|Celestia|Cherry Berry|Cherry Cola|Cherry Milk|Choco Mint|Choco Pop|Citrone|Cobweb|Comic Crunch|Cookie Dip|Cosmic Green|Cotton Candy|Crystal Comet|Crystalline|Cucumber|Dark Delight|Dark Portal|Dark Sky|Delusion|Doodle Art|Einstein|Fire Vortex|Glowstick|Gobstopper|Gold Star|Golden Amber|Grape Gin|Heart Pop|Hexed Helix|Holidaze|Hollywood|Honey Bee|Iced Latte|Icicle|Icy Touch|Jinxed|Jolly Roger|Lagoon|Lavender Ice|Liquid Lime|Love Bubbles|Lychee Mint|Magic Wand|Mandarin|Mandarin Ice|Melon Spin|Milkshake|Milky Way|Mint Lemon|Mirage|Mortal Sin|Nostalgia|Old Liqueur|Orangery|Pina Colada|Pineapple|Pink Foil|Plastic Ice|Plum Candy|Portable Pop|Prisma|Pumpkin|Pumpkin Latte|Rainbow Dash|Red Grape|Red Shift|Refresh|Rising Star|Romance|Rose Wine|Rosebud|Sailor Moon|Satellite|Shock Wave|Sick Leave|Soap Bubbles|Spearmint|Spectrum|Spicy Tequila|Sugar Free|Sunset Blue|Sweet Yogurt|Sweetheart|Tsunami|Vanilla Jam|Vanilla Swirl|Watermelon|Wild Mango|Wonka Berry", "|"),
        symbols = string.split("Acorn|Alert Serpent|All-Seeing Eye|Anchor|Ancient Urn|Anubis|Apple|Arcane Mirror|Aztec Falcon|Aztec Totem|Baby Bottle|Ball|Banner|Bastet|Bee|Beer|Bell Pepper|Birthday Cake|Blood Drop|Boat|Bone|Book|Bottle|Bottlenose|Bow Tie|Brain|Bread|Breeze|Bunny|Burger|Cactus|Calm Wolf|Candy|Carambola|Carrot|Cat Mask|Celtic Cross|Champagne|Cheese|Chest|Chili Pepper|Coat of Arms|Cobra|Cocktail|Coconut|Coin|Coin Purse|Conch|Cone|Corn|Cow Skull|Crab|Crescent|Crown|Crusader|Crusader Cross|Crystal Ball|Cupcake|Cursor|Dagger|Diamonds|Dice|Doberman|Doghouse|Double Axe|Duck Face|Eagle|Earth|Egg|Eggplant|Eikthyrnir|Elephant|Evil Dragon|Feather|Fenrir|Firebird|Fish|Fishing Hook|Flag|Flashlight|Flower|Flower Sun|Flower Tulip|Full Moon|Galaxy|Gamepad|Garden Pot|Gear|Gem|Genie Lamp|Ghost|Gift Box|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Greek Helmet|Greek Sun|Grenade|Griffon|Guitar|Hammerhead|Handset|Heater Shield|Hedgehog|Hermit Shell|Hippo|Holy Grail|Horn|Horseshoe|Hourglass|Ice Cream|Illuminati|Imperial Lion|Inca Sun|Inguz Rune|Iron Helmet|Jellyfish|Jewel|Jolly Roger|Jörmungandr|Khinkali|Kite|Kitsune|Kitsune Mask|Koala|Kudu Totem|Leaf|Legionary|Lemon Slice|Light Bulb|Lightning|Lily|Lion Head|Lion King|Lotus Flower|Love Lock|Lovely Kiss|Mafdet|Magic Vial|Magic Wand|Mannaz Rune|Maple|Maple Leaf|Mask|Mayan Moth|Melon|Monarch|Money Bag|Moon|Moon Cross|Moon Eagle|Moon Face|Moose Head|Morgenstern|Mushroom|Mustang|Narcissus|Nemean Lion|Nigiri|Octopus|Old Candle|Onigiri|Origami|Ouroboros|Oxen of Fire|Palette|Paper Crane|Pawn|Pear|Pearl|Pickaxe|Piggy Bank|Pineapple|Piranha|Pizza Slice|Piñata|Planet|Plume|Polar Bear|Pomegranate|Pumpkin Coach|Puzzle|Radar|Rain Drop|Ramen|Rhino Warrior|Ribeye Steak|Ring|Rocket|Rose|Royal Crown|Sakura|Sea Dragon|Sea Jelly|Seahorse|Shell|Shield|Shinto Shrine|Shooting Star|Shuriken|Skull|Sleepy Unicorn|Snail|Spades|Sparks|Spider|Spider Web|Sprout|Star Crown|Sun Lion|Sun Mountain|Sushi Rolls|Sword|Takoyaki|Tamagotchi|Telescope|Teru Bōzu|Tetsubin|The Eye|Thief|Thor Hammer|Thunderbird|Toilet|Tooth|Top Hat|Totem Bear|Tree of Life|Trickster Fox|Trinity Knot|Tsunami|Turkey|Turtle|Twin Peaks|Two Katanas|UFO|Unicorn|Unicorn Head|Venetian Mask|Viking|Viking Shield|Viper|Vortex|Wagasa|War Tiger|Wasp|Watching Sun|Wepwawet|White Deer|Winged Helm|Wise Raven|Wontons|Worker Ant|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Loot Bag"] = {
        models = string.split("Academic|Aero Swift|Anemone|Aqua Atoll|Ardente|Argylle|Biscuit|Black Ascot|Black Purrse|Bleu Officier|Boulevard|Bouquet|Burgun Bag|Cargo Citron|Cherry Croc|Cherry Red|Chrome Clutch|Circus|City Life|Conductor|Contour|Cortado|Courchevel|Crypto Byte|Crypto Punk|Dark Arches|Faubourg|Fluorescent|Glacier|Grizzly|Highway|Instabag|Jade Serpent|Jaune Citrone|Jaune Poussin|Liberty|Lust Beat|Matte Mint|Menthol|Metro Trench|Miranda|Money Bag|Night City|Nightmare|Ombre|Orange Croc|Panthera|Pendragon|Pepe Bag|Pink Pulsar|Poison Dart|Potamus|Priestly|Racing Stripes|Reptile Noir|Riot Pack|Riviera|Road Trip|Rose Tyrien|Rouge Royale|Sakura|Satin Beige|Scrooge|Secret Toys|Silver Gator|Soft Suede|Steel Agate|Studded Green|Sunrise Bands|Sunset Stripes|Tangerine|Travel Bag|Tressage|Tropical|Verso Blue|Vert d’Eau|Vertigo|White Pony|Woof Pack|Zip Pocket", "|"),
        symbols = string.split("Acorn|Alert Serpent|Alkonost|All-Seeing Eye|Anchor|Anubis|Apple|Arabian Horse|Aztec Falcon|Aztec Totem|Banner|Baphomet|Bascinet|Bastet|Battle Axe|Beetle|Bell Pepper|Bishop|Black Cat|Blood Drop|Bone|Bonsai|Bow Tie|Brain|Bull of Heaven|Cactus|Calm Wolf|Candy|Cap|Car|Cash|Celtic Cross|Celtic Wolf|Champagne|Cheese|Chest|Cicada|Clover|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Corn|Cow Skull|Crab|Crown|Crusader|Crusader Cross|Crystal|Dagger|Diamond|Dice|Divine Falcon|Doberman|Doghouse|Donut|Double Axe|Drug|Duck Face|Eagle|Egg|Eikthyrnir|Evil Dragon|Eye of Horus|Feather|Fehu Rune|Fenrir|Fire|Firebird|Fish|Flamingo|Fleur-de-lis|Flipper|Flower|Flower Cross|Flower Sun|Flying Dragon|French Fries|Garden Pot|Geisha Fan|Gem|Genie Lamp|Ghost|Gingerbread|Glasses|Gold|Golden Scarab|Greek Helmet|Greek Sun|Grenade|Griffon|Hamburger|Hand of God|Heart|Heater Shield|Hedgehog|Heraldic Lily|Hermit Shell|Hersir|High Heels|Holy Grail|Horseshoe|Hot Matcha|Ice Cream|Ice Pop|Illuminati|Imperial Lion|Inca Sun|Inguz Rune|Ink Pen|Iron Helmet|Jewel|Jolly Roger|Jörmungandr|Kitsune|Kitsune Mask|Knight|Kudu Totem|La Corona|Legionary|Lightning|Lion Head|Lion King|Lion of Babylon|Lotus Flower|Love Lock|Lovely Kiss|Mafdet|Magic Hat|Mannaz Rune|Maple Leaf|Mask|Mayan Moth|Melon|Money Bag|Moon|Moon Cross|Moon Eagle|Moon Face|Morgenstern|Mountain Goat|Mountain Lion|Musical Note|Mustang|Narcissus|Nemean Lion|Nordic Wolf|Novus Ordo|Obon Lantern|Octopus|Oculus|Okami Wolf|Old Candle|Omusubi|Origami|Ouroboros|Owl|Oxen of Fire|PC Mouse|Paper Crane|Paper Lantern|Pawn|Pearl|Pegasus|Phoenix|Pickaxe|Piggy Bank|Pineapple|Pirate Scull|Pizza Slice|Piñata|Polar Bear|Police Badge|Porrige|Potion|Puzzle|Pyramid|Ram of Amun|Red Deer|Rhino Warrior|Ring|Rook|Royal Crown|Sakura|Sakura Flower|Sauron|Scarab|Scorpion|Sea Dragon|Sea Jelly|Seahorse|Serpent|Shield|Shinto Shrine|Silver Ibis|Skull|Snail|Spades|Spanner|Sparks|Spellbook|Spider|Spider Web|Spirit Impala|Star|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sword Fight|Takoyaki|Telescope|The Eye|Thief|Thor Hammer|Thunderbird|Tie|Tiki Mask|Toilet|Toilet Paper|Top Hat|Totem Bear|Tree of Life|Tribal Shield|Trickster Fox|Trinity Knot|Trophy|Tsunami|Tulip|Turtle|Twin Koi|Twin Peaks|Two Katanas|UFO|Unicorn|Unicorn Head|Valkyrie|Venetian Mask|Viking|Viking Shield|Viper|Vortex|War Tiger|Warhorse|Watching Sun|Watermelon|Wepwawet|White Deer|Winged Helm|Wise Raven|Wolf Rage|Wontons|Worker Ant|Wreath|Yin-Yang|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Mood Pack"] = {
        models = string.split("Angel Wings|Aquarium|Bank Vault|Battle Royale|Bloom Pack|Burger Bag|Cat Pack|Croc Sack|Crystal Scarab|Davy Jones|Emo Phase|Fallout|Fashionista|Fast Courier|Fire Show|Fluffy Monster|Gingerbread|Golden Dragon|Goth Gir|Grand Slam|Infernal Goat|Jetpack|Jolly Roger|Lady Arcana|Laika Dog|Love Letters|Master Angler|Moon Power|Movie Night|Net Worth|Nezuko|Paladin|Pepe Unleashed|Plush Shark|Proton Pack|Rare Drop|Retro Wave|Road Rebel|Rock and Roll|Rodeo King|Ruby Heart|Space Cat|Star Pupil|Street Art|Striker|Travel Duck|Turtle Shell|VIP Pass|Void Beast|Wanderer", "|"),
        symbols = string.split("Alarm|Anchor|Anubis|Apple|Arabian Horse|Arcane Mirror|Astronaut|Avocado|Aztec Totem|Bamboo|Bandage|Bandana|Banner|Bascinet|Bastet|Battle Axe|Bee|Bike Helmet|Birthday Cake|Bobble Hat|Bobby Helmet|Bottlenose|Bubble Tea|Bubbles|Bucket Hat|Bunny Ears|Cactus|Calm Wolf|Candle|Cap|Car|Carrot|Cash|Cat Mask|Cavalier Hat|Celtic Cross|Celtic Wolf|Champagne|Chef Hat|Cherry|Chest|Chick|Chili Pepper|Clubs|Coin|Cone|Corn|Cowboy Hat|Crab|Cricket Helmet|Croissant|Crown|Crusader Cross|Crystal|Cupcake|Dice|Double Axe|Dragonfly|Duck Face|Eagle|Easter Egg|Egg|Eggplant|Eikthyrnir|Elf Hat|Evil Dragon|Eye of Horus|Feather|Fehu Rune|Fire|Fireman Hat|Fishing Hook|Flag|Flamingo|Flat Cap|Flower Tulip|Full Moon|Geisha Fan|Genie Lamp|Glasses|Grenade|Hand of God|Handset|Hazelnut|Hedgehog|Heraldic Lily|Hermit Shell|High Heels|Horn|Hot Matcha|Ice Cream|Jolly Roger|Keffiyeh|Key|Knight|Koala|Kudu Totem|Ladybug|Leprechaun|Light Bulb|Lightning|Like|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Hat|Magic Wand|Maple|Maple Leaf|Mayan Moth|Meat Leg|Money Bag|Monstera|Moon Cross|Moon Face|Moose Head|Morgenstern|Mushroom|Mustang|Nigiri|Oak Leaf|Obon Lantern|Octopus|Oculus|Ouroboros|Owl|Oxen of Fire|PC Mouse|Palette|Party Hat|Paschal Lamb|Paw|Peace Dove|Pear|Pencil|Piggy Bank|Pirate Scull|Piñata|Planet|Plum|Plume|Plume Shako|Police Hat|Pomegranate|Porrige|Propeller Cap|Radar|Ramen|Rhino Warrior|Robin Hood|Rook|Rooster|Rose|Royal Turban|Sakura Flower|Sauron|Scissors|Scorpion|Sea Dragon|Sea Jelly|Seahorse|Sharp Sword|Shinto Shrine|Shooting Star|Sleepy Unicorn|Spades|Spanner|Spellbook|Star|Star Crown|Straw Hat|Strawberry|Sun Mountain|Sushi Rolls|Tetsubin|The Eye|Thief|Tie|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Unicorn|Unicorn Head|Valkyrie|Viking|Viking Shield|Viper|Visor|Wagasa|Wasp|Watermelon|White Deer|Winged Helm|Wontons|Yin-Yang", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Myth Mask"] = {
        models = string.split("ALL CAPS|Alien Visitor|Ancient Rune|Anonymous|Anubis|Apollo|Area 51|Arthur Fool|Azure Oracle|Backbreaker|Baldwin|Bella Ciao|Billy Puppet|Bitcoinicle|Black Knight|Brick Face|Broken Time|Clockwork|Crimson Face|Crimson Lady|Crystal Crown|Crystaline|Cuban Pete|Cursed Straw|Cyber Knight|Cyber Wolf|Dark Knight|Dark Masquerade|Dark Skull|Deadly Hug|Death Blossom|Death Skull|Deep One|Doomsday|Dragon Dance|Duality|Enderman|Evil Genius|Fatality|Fire Demon|First Dog|Frontman|Frostbite|Gear Master|Gem Tear|Ghostface|Giggle Grief|Gold Golem|Golden Moth|Golden Ra|Golden Ram|Golden Taurus|Grey Matter|Hannibal|Helios|Hellspawn|Holy Crusader|Horny|Hug Me|Immortal|Iron Maiden|Iron Thorn|Kaleidoscope|Kinkster|Kitsune|La Muerte|Liquid Metal|Little Ghost|Lucky Rabbit|Lunar Rabbit|Mad Package|Marble David|Mayan Mask|Mecha Soldier|Medusa|Midas Bear|Monkey Heist|Mystic Hound|Mystic Kitsune|Neon Jackal|Neon Purge|Neon Rider|Nerdy|Night Howler|Night Vision|No Face|Paint Riot|Panther|Patchy|Pharaoh|Pink Crush|Pink Cupid|Plague Doctor|Predator|Pumpkin Jack|Red Devil|Red Eye|Red Oni|Red Phoenix|Royal Jester|Sacred Glass|Sapphire Kiss|Sea Dragon|Shadow Rome|Shift Mode|Silver Face|Soft Bloom|Star Seeker|Steel Wisdom|Stone Warrior|Sun God|Techno Panda|Temptress|The Donald|The Seeker|Third Eye|Thunderbolt|Tiki Mana|Tragic Face|Tragic Muse|Tribal Warrior|Twisted Jester|Uni Dream|Venus|Wasteland|Weld Master|Wild Stallion|Wise Goddess|Wise Owl|Witch King|Wolf Skull|Wooden Smile|Wrong Number|Zorro", "|"),
        symbols = string.split("Alert Serpent|Alkonost|All-Seeing Eye|Anchor|Ancient Urn|Anubis|Arcane Mirror|Autumn Leaves|Axe|Aztec Falcon|Baby Bottle|Bamboo|Bandage|Baphomet|Baseball Cap|Beanie|Bee|Bell Pepper|Bishop|Black Cat|Black Widow|Blood Drop|Bloody Axe|Bobble Hat|Bone|Bottle|Bowler Hat|Bread|Breeze|Bubble Tea|Bucket Hat|Bull of Heaven|Bunny|Candle|Cap|Car|Carrot|Casket|Cat Mask|Cauldron|Celtic Cross|Champagne|Cheese|Chef Hat|Chick|Chili Pepper|Clover|Coat of Arms|Coffin|Coin|Cone|Cow Skull|Creepy Eye|Crescent|Cricket Helmet|Crow|Crusader|Crusader Cross|Crystal|Crystal Ball|Dagger|Diamond|Dice|Divine Falcon|Drug|Eagle|Earth|Eggplant|Elephant|Evil Dragon|Evil Pumpkin|Eye of Horus|Eyeball|Feather|Fehu Rune|Fenrir|Fire|Firebird|Fish Skeleton|Flamingo|Flat Cap|Fleur-de-lis|Flipper|Flower Cross|Flower Sun|Flower Tulip|Flying Dragon|Flying Witch|French Fries|Full Moon|Galaxy|Garden Pot|Gear|Geisha Fan|Ghost|Gift Box|Golden Scarab|Grape|Gravestone|Greek Helmet|Greek Sun|Grim Reaper|Guitar|Half Moon|Hamburger|Hammerhead|Happy Smile|Hard Hat|Haunted House|Hazelnut|Heater Shield|Hedgehog|Hex Pot|High Heels|Holy Grail|Horn|Horseshoe|Hourglass|Human Scull|Ice Cream|Illuminati|Inguz Rune|Ink Pen|Jack-O-Lantern|Jaws|Jester Hat|Jewel|Jolly Roger|Kashket|Kitsune Mask|Knight|La Corona|Lemon Slice|Light Bulb|Like|Lion King|Lion of Babylon|Lollipop|Love Lock|Magic Elixir|Magic Hat|Magic Vial|Magic Wand|Mannaz Rune|Maple|Mask|Monarch|Money Bag|Moon|Moon Eagle|Mortar|Mountain Goat|Musical Note|Nemes|Nice Ghost|Night Bats|Nordic Wolf|Novus Ordo|Octopus|Oculus|Okami Wolf|Old Candle|Old Scull|Origami|PC Mouse|Paschal Lamb|Peaked Cap|Pearl|Pegasus|Phoenix|Piggy Bank|Pineapple|Pirate Hat|Pirate Scull|Pith Helmet|Planet|Poison Drop|Police Hat|Porrige|Potion|Pumpkin Coach|Pyramid|Rain Drop|Ramen|Robin Hood|Rook|Royal Crown|Royal Turban|Sailor Hat|Sakura|Sakura Flower|Sauron|Scarab|Scarecrow|Scissors|Scorpion|Sea Dragon|Serpent|Severed Hand|Shark Knife|Sharp Sword|Shinto Shrine|Shooting Star|Shortsword|Skull|Spades|Sparks|Spellbook|Spider|Spider Web|Spooky Cat|Star|Steampunk Hat|Straw Hat|Sumerian Bird|Sun Lion|Sword Fight|Tarot Cards|Teru Bōzu|Tetsubin|The Eye|Thief|Thunderbird|Tie|Tiki Mask|Toilet|Tombstone|Top Hat|Toy Bucket|Treats|Tree of Life|Trickster Fox|Trinity Knot|Trophy|Tulip|Turban|Turtle|Twin Koi|Twin Peaks|Two Katanas|UFO|Unicorn Head|Valkyrie|Vampire Bat|Venetian Mask|Viper|Voodoo|Voodoo Doll|War Tiger|Warhorse|Wasp|Wepwawet|Winged Helm|Winter Hat|Wise Raven|Witch Hat|Witch’s Hat|Wolf Rage|Wreath|Yin-Yang|Yogi Shaman|Zombie Hand", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Nail Bracelet"] = {
        models = string.split("Aqua Ring|Argent|Black Panther|Blue Dolphin|Blue Velvet|Candle Wax|Carrot Bunny|Cat Person|Crypto Gem|Diamond|Duck Amulet|Explosive|Firebronze|Gold Rush|Hachikō|Heavy Metal|Hologram|Hypno Kaa|Interstellar|Jade Serpent|Mantis|Mario Pipe|Market Rally|Monster Eye|Moon Cat|Mystic Copper|Needle|Neon Tube|Nuclear Silo|Ocelot|Ouroboros|Pearl Glam|Pencil|Pepe Band|Pug Royale|Pure Amber|Rainbow Pills|Red Fang|Resistance|Rose Gold|Rose Thorn|Rusty Nail|Scorpio|Shadow|Skyline|Succubus|Tesla Coil|Ultramarine|Vague Dream|X-Ray", "|"),
        symbols = string.split("Academic Cap|Alert Serpent|All-Seeing Eye|Anchor|Anubis|Arabian Horse|Aztec Falcon|Aztec Totem|Bamboo|Bandage|Banner|Baphomet|Bascinet|Bastet|Beanie|Bearskin|Bee|Bicorne|Bike Helmet|Blood Drop|Bone|Bonsai|Bowler Hat|Brain|Bread|Bubble Tea|Bug|Bull of Heaven|Bunny Ears|Cactus|Calm Wolf|Car|Carambola|Cash|Cat Mask|Cavalier Hat|Celtic Cross|Champagne|Cheese|Chest|Chick|Chili|Chili Pepper|Cicada|Clubs|Coat of Arms|Cocktail|Coconut|Coin|Conical Hat|Cow Skull|Cowboy Hat|Crab|Crescent|Croissant|Crown|Crusader|Crusader Cross|Crystal|Cursor|Dagger|Diamond|Divine Falcon|Doberman|Doctor Hat|Doghouse|Double Axe|Dragonfly|Earth|Easter Bunny|Egg|Egg Basket|Eikthyrnir|Elephant|Elf Hat|Eye of Horus|Fenrir|Firebird|Flashlight|Flat Cap|Flipper|Flower|Flower Cross|Flower Sun|Flower Tulip|Flying Dragon|French Fries|Fried Egg|Full Moon|Galaxy|Gamepad|Garden Pot|Geisha Fan|Gem|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Greek Sun|Grenade|Griffon|Gua Pi Mao|Guitar|Hamburger|Hand of God|Handset|Hard Hat|Hazelnut|Heart|Heater Shield|Hedgehog|Heraldic Lily|Hermit Shell|Hersir|High Hat|High Heels|Holy Grail|Horn|Horned Helm|Horseshoe|Ice Cream|Ice Pop|Illuminati|Imperial Lion|Inca Sun|Jellyfish|Jester Hat|Jewel|Jolly Roger|Jörmungandr|Kashket|Khinkali|Kitsune|Kitsune Mask|Knight|Kudu Totem|La Corona|Leaf|Legionary|Leprechaun|Like|Lion King|Lion of Babylon|Lotus Flower|Love Letter|Love Lock|Mafdet|Magic Vial|Mannaz Rune|Maple|Mask|Mayan Moth|Mining Helmet|Moai Head|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Moon Face|Morgenstern|Moto Helmet|Mountain Goat|Mushroom|Musical Note|Mustang|Narcissus|Nemean Lion|Nemes|Nordic Wolf|Novus Ordo|Obon Lantern|Octopus|Oculus|Okami Wolf|Old Candle|Onigiri|Ouroboros|Owl|Oxen of Fire|Paw Print|Peace Dove|Peaked Cap|Pearl|Phoenix|Piggy Bank|Pilot Hat|Piranha|Pirate Scull|Planet|Plume Shako|Polar Bear|Police Badge|Pomegranate|Puzzle|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ring|Robin Hood|Rooster|Royal Turban|Sakura|Sakura Flower|Sauron|Scarab|Scorpion|Sea Dragon|Shark Knife|Sharp Sword|Shield|Shooting Star|Shortsword|Silver Ibis|Snail|Spanner|Sparks|Spellbook|Spider|Spirit Impala|Spring Chick|Star|Star Crown|Sumerian Bird|Sun Lion|Sushi Rolls|Sword|Sword Fight|Tamagotchi|Tetsubin|The Eye|Thief|Thor Hammer|Tiki Mask|Top Hat|Tree of Life|Tribal Shield|Trinity Knot|Trophy|Tsunami|Turkey|Twin Koi|Twin Peaks|Two Katanas|Unicorn Head|Ushanka|Venetian Mask|Viking|Viking Shield|Viper|Wagasa|War Tiger|Warhorse|White Deer|Winged Helm|Winged Helmet|Wizard Hat|Wolf Rage|Wontons|Wreath", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Plush Pepe"] = {
        models = string.split("Amalgam|Aqua Plush|Barcelona|Bavaria|Birmingham|Christmas|Cold Heart|Cozy Galaxy|Donatello|Eggplant|Emerald Plush|Emo Boi|Fifty Shades|Frozen|Gucci Leap|Gummy Frog|Hothead|Hue Jester|Kung Fu Pepe|Leonardo|Louis Vuittoad|Magnate|Marble|Midas Pepe|Milano|Ninja Mike|Pepe La Rana|Pepemint|Pink Galaxy|Pink Latex|Poison Dart|Polka Dots|Princess|Pumpkin|Puppy Pug|Raphael|Red Menace|Red Pepple|Santa Pepe|Sketchy|Spectrum|Steel Frog|Stripes|Sunset|Toading...|Tropical|Two Face|X-Ray|Yellow Hug|Yellow Purp", "|"),
        symbols = string.split("Acorn|Alarm|Alkonost|Amour Scoops|Anchor|Apple|Arabian Horse|Aubergine|Avocado|Bandage|Baphomet|Bastet|Bee|Beetle|Bell Pepper|Birthday Cake|Bishop|Blood Drop|Blossom|Boat|Bone|Book|Bottle|Bow Tie|Brain|Broken Heart|Bubble Tea|Bubbles|Bug|Bull of Heaven|Bunny|Bunny Ears|Burger|Butterfly|Cactus|Calm Wolf|Candle|Candy|Cap|Car|Carambola|Carrot|Cash|Cat Mask|Celtic Cross|Celtic Wolf|Champagne|Cheese|Cherry|Chest|Chili|Chili Pepper|Chocolate|Cicada|Clover|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Croissant|Crown|Crusader|Crystal Ball|Cunning Fox|Cupcake|Cupid|Cupid’s Arrow|Cursor|Cute Bear|Dessert|Diamond|Diamonds|Dice|Doberman|Dolphin|Double Bed|Dragonfly|Drug|Eagle|Eggplant|Eikthyrnir|Feather|Fehu Rune|Fenrir|Fire|Firebird|Fish|Fish Skeleton|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flirty Message|Flower|Flower Cross|Flower Tulip|Fluffy Wolf|Flying Heart|Gamepad|Garden Pot|Gear|Gem|Genie Lamp|Ghost|Gift Box|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Grenade|Guitar|Hamburger|Hand of God|Handset|Heart|Heart Balloon|Heart Shades|Heartbeat|Hedgehog|Hermit Shell|High Heels|Ice Pop|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Jellyfish|Jumbo Pencil|Key|Kite|Kitsune|Kitty Cat|Knight|Koala|Ladybug|Lemon|Lemon Slice|Light Bulb|Lightning|Like|Lily|Lingerie|Lion Head|Lion King|Lips|Love Dove|Love Letter|Love Lock|Loveberry|Lovebirds|Lovely Bra|Lovely Key|Lovely Kiss|Lovely Rain|Lovely Rose|Loving Heart|Mafdet|Magic Wand|Mannaz Rune|Manta Ray|Maple|Mask|Mayan Moth|Melon|Money Bag|Moon|Moon Cross|Moon Eagle|Moose Head|Mountain Goat|Mountain Lion|Mushroom|Musical Note|Napkins|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|PC Mouse|Padlock|Palette|Passion Latte|Patched Heart|Paw|Pawn|Pear|Pearl|Pegasus|Pencil|Phoenix|Piggy Bank|Pineapple|Pizza Slice|Planet|Plum|Plume|Police Badge|Pomegranate|Potion|Pyramid|Rabbit|Rain Drop|Ram of Amun|Red Deer|Rhino Warrior|Ring|Rocket|Romantic Cake|Rook|Royal Crown|Sakura|Sauron|Scarab|Scissors|Scorpion|Sea Horse|Sea Jelly|Seahorse|Shark Knife|Shell|Shield|Shiny Heart|Shooting Star|Skull|Smartphone|Spades|Spanner|Sparks|Spider Web|Spirit Impala|Sprout|Star|Star Crown|Stilettos|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|Sweets Box|Sword|The Eye|Thief|Tie|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Tulip|Turkey|Turtle|Twin Peaks|UFO|Unicorn|Unicorn Head|Venetian Mask|Vortex|Wasp|Water Drops|Watermelon|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Resistance Dog"] = {
        models = string.split("ACAB|Adamant|Agent D|Airbender|Amethyst|Angelic|Anonymous|Anubis|Arrakis|Assassin|Asterix|Aura|Aviator|Black Diamond|Blackbird|Breaker|Bruce Lee|Caesar|Che Guevara|Chinese Dragon|Chosen One|Chrome|Cocoon|Cosa Nostra|Creeper|Crypto Spirit|Crystal|Cyber Pilot|Cyberpunk|Dark Raven|Desert Camo|Designer Dog|Digital Rain|Dogfather|Dominant|Dracula|Dropout|Druid|Eight Mile|Electric Purple|Emerald|Encrypted|Fighter|Frankenstein|French Rebel|Future Savior|Geisha|Genius|Ghost Rider|Gopnik|Graffiti|Grim Reaper|Guard Dog|Guerrilla|Hacker|Hologram|Ice Walker|Imposter|Inferno|Justice|Kamina|Ken Dog|Kratos|Leader|Legionnaire|Lightpaw|Loki|Mad Dog|Mastermind|Monument|Netrunner|Nishikigoi|Outline|Peacekeeper|Pharaoh|Pink Cloud|Plague Doctor|Plush Pepe|Privateer|Prometheus|Prophet|Proxy Server|Raincoat|Rambo|Rawhide|Rebel|Reforged|Renegade|Resisted|Road Devil|Rorschach|Ruby|Salvador|Samurai Onna|Satoshi|Shadow Step|Sheikh|Shinobi|Shiny Armor|Short Circuit|Silverhand|Solid Oak|Spartacus|Squid Guard|Squire|Stencil|Streamer|Supernova|Take Flight|The King|The Watcher|Tiger|Titan Slayer|Titanium|To The Moon|Turtle Ninja|Ultras|Uncontrolled|VPN|Valhalla|Vandal|Velour|Violent Pink|Volcano|Wolf Shaman|Yin Yang|Zorro", "|"),
        symbols = string.split("Acorn|Alarm|Alert Serpent|Alkonost|All-Seeing Eye|Anchor|Anubis|Arabian Horse|Avocado|Axe|Aztec Falcon|Aztec Totem|Baby Bottle|Banana|Bandage|Bandana|Baphomet|Bascinet|Baseball Cap|Bastet|Battle Axe|Bicorne|Bishop|Bone|Bowler Hat|Brain|Bubbles|Bull of Heaven|Burger|Calm Wolf|Candy|Cap|Car|Cash|Celtic Cross|Celtic Wolf|Champagne|Chest|Cicada|Coat of Arms|Cobra|Cocktail|Coconut|Coin|Coin Purse|Conical Hat|Cow Skull|Crown|Crusader|Crusader Cross|Crystal|Dagger|Diamond|Dice|Divine Falcon|Doberman|Doctor Hat|Dolphin|Double Axe|Eagle|Egg Basket|Eikthyrnir|Elephant|Evil Dragon|Eye of Horus|Feather|Fehu Rune|Fenrir|Firebird|Flag|Fleur-de-lis|Flower Cross|Flower Sun|Flower Tulip|Flying Dragon|Fried Egg|Full Moon|Geisha Fan|Gem|Genie Lamp|Glasses|Gold|Golden Scarab|Greek Helmet|Greek Sun|Griffon|Gua Pi Mao|Hand of God|Handset|Heater Shield|Hedgehog|Heraldic Lily|Hersir|High Heels|Holy Grail|Horseshoe|Illuminati|Imperial Lion|Inca Sun|Inguz Rune|Ink Pen|Jewel|Jolly Roger|Jörmungandr|Jumbo Pencil|Keffiyeh|Khinkali|Kitsune|Kitsune Mask|Knight|Kudu Totem|La Corona|Legionary|Lemon Slice|Leprechaun|Lion Head|Lion King|Lion of Babylon|Lotus Flower|Mafdet|Mannaz Rune|Mask|Mayan Moth|Meat Leg|Mining Helmet|Monarch|Money Bag|Moon|Moon Cross|Moon Eagle|Moon Face|Morgenstern|Moto Helmet|Mountain Goat|Mountain Lion|Musical Note|Mustang|Nemean Lion|Neptune|Nigiri|Nordic Wolf|Novus Ordo|Oak Leaf|Oculus|Okami Wolf|Origami|Ouroboros|Owl|Oxen of Fire|Paper Crane|Paper Lantern|Party Hat|Paschal Lamb|Paw|Paw Print|Pawn|Pear|Pearl|Pegasus|Pencil|Phoenix|Pickaxe|Piggy Bank|Pirate Scull|Plum|Plume Shako|Police Badge|Press Hat|Pumpkin Coach|Pyramid|Ram of Amun|Ramen|Rhino Warrior|Ring|Rocket|Rook|Royal Crown|Sailor Hat|Sakura|Sakura Flower|Sauron|Scarab|Scissors|Scorpion|Sea Dragon|Serpent|Shako|Shell|Shield|Shinto Shrine|Shooting Star|Shortsword|Silver Ibis|Sleepy Unicorn|Smartphone|Snail|Sombrero|Sparks|Spider|Spirit Impala|Sprout|Star|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sword|The Eye|Thor Hammer|Thunderbird|Tie|Tiki Mask|Top Hat|Totem Bear|Tree of Life|Tribal Shield|Trickster Fox|Tricorne|Trinity Knot|Trophy|Tsunami|Twin Koi|Twin Peaks|Two Katanas|Unicorn Head|Valkyrie|Venetian Mask|Viking Shield|Viper|Wagasa|War Tiger|Warhorse|Wasp|Watching Sun|Watermelon|Wepwawet|White Deer|Winged Helm|Winged Helmet|Wise Raven|Wolf Rage|Wreath|Yin-Yang|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Sakura Flower"] = {
        models = string.split("Aetheris|Allamanda|Anemone|Aster|Aubrieta|Aurivelle|Azure|Barbia|Big Bang|Blazing Dusk|Bronzula|Brunnera|Bubblia|Bull’s Eye|Bumblebee|Carnation|Celestara|Clivia|Cosmea|Crimsonia|Dahlia|Dark Loader|Dark Neo|Dog Flower|Eclipsia|Fabulous|False Bird|Fire Bloom|Flameris|Floravelle|Floraven|Floris|Flowey|Geranium|Gerbera|Ghostia|Glitch|Goldensia|Hawaii|Heartbeat|Hellebore|Hibiscus|Hollyhock|Hybrid|Hydrangea|Icebound|Indigo|Jellybud|Lanceolata|Lemon Queen|Loves Or Not|Luminosia|Lunaris|Marigold|Meadowlyn|Meower|Monsoon|Morning Sun|Myrtella|Nectarium|Nightshade|Noctivis|Orchidra|Oxalis|Party Bloom|Party Time|Peach Perfect|Peony|Petunia|Ping Blossom|Pixel Bloom|Plumeria|Pokerface|Primrose|Red Poppy|Sakura|Savanna|Seraphina|Shake It|Shimeria|Silveria|Snowdrop|Solivine|Spotty Leo|Sunflower|Sylvaris|Tropicana|Twilight|Vanilla|Venus Flytrap|Verdania|Violet|Violet Iris|White Peony|Wildflower|Wilted|Windy|Yellow Poppy|Zap Aster|Zephyra", "|"),
        symbols = string.split("Academic Cap|Acorn|Alert Serpent|All-Seeing Eye|Anchor|Anubis|Avocado|Axe|Aztec Totem|Baby Bottle|Ball|Bamboo|Banana|Banner|Bascinet|Bastet|Battle Axe|Beanie|Bearskin|Beer|Bell Pepper|Beret|Bike Helmet|Birthday Cake|Bishop|Bone|Bonsai|Bow Tie|Bowler Hat|Bread|Breeze|Bubble Tea|Bucket Hat|Bug|Bull of Heaven|Burger|Cactus|Calm Wolf|Candle|Candy|Car|Cash|Cavalier Hat|Celtic Wolf|Champagne|Chef Hat|Cherry|Chick|Chili|Chili Pepper|Clover|Coat of Arms|Cocktail|Coin|Coin Purse|Conch|Cone|Conical Hat|Corn|Cow Skull|Crab|Crescent|Croissant|Crown|Crusader|Crusader Cross|Cupcake|Dagger|Dessert|Diamonds|Double Axe|Dragonfly|Drug|Duck Face|Eagle|Earflap Hat|Earth|Egg|Eggplant|Fehu Rune|Firebird|Fireman Hat|Fish|Flashlight|Fleur-de-lis|Flower|Flower Cross|Flower Sun|Flower Tulip|Flying Dragon|Galaxy|Garden Pot|Gem|Ghost|Gift Box|Golden Scarab|Grape|Greek Helmet|Greek Sun|Grenade|Gua Pi Mao|Hamburger|Hammerhead|Hard Hat|Hazelnut|Heart|Heater Shield|Heraldic Lily|Hermit Shell|High Heels|Hippo|Holy Grail|Horn|Hourglass|Ice Cream|Inca Sun|Jellyfish|Keffiyeh|Khinkali|Kite|Kitsune|Kitsune Mask|Koala|Legionary|Lemon|Lemon Slice|Light Bulb|Like|Lily|Lion Head|Lion of Babylon|Love Letter|Love Lock|Lovely Kiss|Magic Vial|Magic Wand|Maple|Maple Leaf|Mask|Melon|Mining Helmet|Moai Head|Monstera|Moon Face|Moose Head|Mountain Goat|Mountain Lion|Mushroom|Musical Note|Mustache|Nemes|Nigiri|Nordic Wolf|Novus Ordo|Oak Leaf|Obon Lantern|Oculus|Old Candle|Omusubi|Onigiri|Origami|Ouroboros|PC Mouse|Palette|Paper Crane|Party Hat|Paw|Pear|Phoenix|Pickaxe|Piggy Bank|Pilot Hat|Pineapple|Pirate Hat|Planet|Plume|Plume Shako|Police Badge|Police Hat|Pomegranate|Potion|Press Hat|Puzzle|Radar|Ribeye Steak|Ring|Rook|Rose|Royal Crown|Sailor Hat|Sakura|Scarab|Scissors|Scorpion|Sea Dragon|Sea Horse|Sea Jelly|Seahorse|Serpent|Shark Knife|Shell|Shortsword|Shuriken|Smartphone|Spanner|Spellbook|Spider Web|Spirit Impala|Star Crown|Steampunk Hat|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|Sword|Sword Fight|Telescope|Tetsubin|Thor Hammer|Thunderbird|Tie|Tiki Mask|Toilet Paper|Tooth|Toy Bucket|Tree of Life|Tribal Shield|Tricorne|Trinity Knot|Tsunami|Tulip|Turban|Turkey|Turtle|Twin Koi|Twin Peaks|UFO|Unicorn Head|Ushanka|Valkyrie|Viking Shield|Viper|Vortex|War Bonnet|Warhorse|Wasp|Watching Sun|White Deer|Winged Helm|Winged Helmet|Wolf Rage|Worker Ant|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Scared Cat"] = {
        models = string.split("Azuki Siam|Bipolar Cat|Blitzo|Bubblegum|Cake|Caramel|Cat Nukem|Cat2O|Cathulhu|Caustic|Celestia|Chili Whisk|Cookie|Copperclaw|Creeper|El Tigre|Endercat|Esmeralda|Fern|Garfield|Gecko Cat|Goodbye Kitty|Instacat|Jaddy|Jeopard|Mentos|Meowdas|Misty Ash|Nebula|Niko|Nyan Cat|Obelisk|Oreo|Pepe Paws|Phantom|Purrlion|Purrrple|Puss in Boots|Ranni|Ruby|Salem|Silver Napper|Torracat|Vampkitty|Vapurr|Vice Kitty|Virus|Voodoo|Weedcat|Yolkster", "|"),
        symbols = string.split("Alarm|Anchor|Autumn Leaves|Avocado|Baphomet|Bastet|Birthday Cake|Bishop|Black Widow|Blood Drop|Bloody Axe|Book|Brain|Bug|Bunny|Candle|Candy|Carambola|Carrot|Cash|Cat Mask|Cauldron|Celtic Wolf|Champagne|Cheese|Chili|Cicada|Clover|Cobra|Coffin|Coin|Coin Purse|Crow|Crusader|Crystal Ball|Cupcake|Dolphin|Drug|Eggplant|Elephant|Evil Pumpkin|Eyeball|Feather|Fire|Firebird|Fish|Fish Skeleton|Flamingo|Flipper|Flower Cross|Flower Tulip|Flying Witch|Gem|Ghost|Gravestone|Grenade|Grim Reaper|Guitar|Half Moon|Hamburger|Hand of God|Handset|Happy Smile|Heart|High Heels|Human Scull|Illuminati|Inca Sun|Inguz Rune|Jaws|Jellyfish|Kite|Kitsune|Knight|Leaf|Lemon Slice|Light Bulb|Lightning|Lily|Lollipop|Love Letter|Love Lock|Lovely Kiss|Magic Wand|Monstera|Moon|Moon Eagle|Mountain Goat|Mushroom|Musical Note|Nice Ghost|Night Bats|Octopus|Ouroboros|Oxen of Fire|Pegasus|Pencil|Piñata|Poison Drop|Police Badge|Pomegranate|Potion|Pyramid|Rain Drop|Ram of Amun|Rocket|Rook|Sauron|Scarab|Scarecrow|Severed Hand|Shark Knife|Sharp Sword|Shell|Shield|Shooting Star|Skull|Sparks|Spider Web|Spirit Impala|Spooky Cat|Strawberry|Sun|Sword|The Eye|Tie|Tooth|Treats|Tribal Shield|Turkey|Twin Peaks|UFO|Unicorn|Venetian Mask|Viking|Voodoo Doll|Watermelon|Witch’s Hat", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Signet Ring"] = {
        models = string.split("Black Noir|Black Opal|Blue Gold|Blued Steel|Candy Cane|Carpenter|Christmas|Chrome|Citrine|Clubs|Crypto Boom|Diamonds|Dirt Diamond|Emerald|Gold|Golden Pearl|Good Boy|Green Lantern|Green Rose|Hearts|Ice Queen|Jade Lord|Kitteh|Liberty|Little Star|Mandarin|Mood Ring|Nyan Cat|Obsidian|Off-Axis|Onyx Demon|Platinum|Pristine|Ring of Power|Rose Gold|Sakura Gold|Sapphire|Saturn Ring|Silverscreen|Skibidi|Skull|Spades|Star Platinum|Symbolic|TON|Titanium|Tony Stark|Utya|White Gold|Yin-Yang", "|"),
        symbols = string.split("Acorn|Alarm|Alkonost|Anchor|Arabian Horse|Axe|Bandage|Baphomet|Bastet|Bee|Beetle|Bishop|Boat|Bone|Bow Tie|Brain|Bread|Bubbles|Bull of Heaven|Burger|Calm Wolf|Candle|Candy|Cap|Car|Carambola|Carrot|Cash|Celtic Cross|Celtic Wolf|Champagne|Cherry|Chest|Chili|Chili Pepper|Cicada|Clover|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Cone|Corn|Crab|Croissant|Crown|Crusader|Cursor|Dessert|Diamond|Dice|Doberman|Dolphin|Drug|Eagle|Eggplant|Eikthyrnir|Elephant|Feather|Fehu Rune|Fenrir|Firebird|Fish Skeleton|Flamingo|Fleur-de-lis|Flipper|Flower Cross|Flower Tulip|Garden Pot|Gem|Genie Lamp|Ghost|Gift Box|Gingerbread|Glasses|Gold|Golden Scarab|Grape|Grenade|Hammerhead|Hand of God|Handset|Hermit Shell|High Heels|Ice Pop|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Key|Kitsune|Knight|Koala|Ladybug|Leaf|Lemon|Light Bulb|Lightning|Like|Lily|Lion Head|Lion King|Love Letter|Love Lock|Mafdet|Magic Wand|Mannaz Rune|Manta Ray|Maple|Mask|Mayan Moth|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Moose Head|Mountain Goat|Mountain Lion|Mushroom|Nordic Wolf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|PC Mouse|Paw|Pear|Pearl|Pegasus|Pencil|Phoenix|Piggy Bank|Pizza Slice|Piñata|Police Badge|Potion|Pyramid|Ram of Amun|Red Deer|Rhino Warrior|Ring|Rocket|Rook|Royal Crown|Sakura|Sauron|Scarab|Scorpion|Sea Horse|Sea Jelly|Seahorse|Shark Knife|Sharp Sword|Shield|Shooting Star|Skull|Smartphone|Spades|Sparks|Spirit Impala|Sprout|Star|Star Crown|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|The Eye|Tie|Toilet Paper|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Tulip|Turkey|Turtle|Twin Peaks|Unicorn|Unicorn Head|Venetian Mask|Viking|Vortex|Wasp|Watermelon|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Snoop Dogg"] = {
        models = string.split("AI Dogg|Afro Disco|Backspin|Barks A Locks|Barks Lightyear|Beanie|Black Diamond|Black Gold|Blonde|Bollywood|Bow Wizzle|Captain Mack|Chill Homie|Chow Wow|Chrome|Club Dawg|Cold Topaz|Dapper Doggo|Doberman|Doggfather|Double G|Emerald|Fish Hat|Funky Homie|Goldizzle|Green Light|Groove Pup|Horseman|Huggy Bear|Iconic Dude|King Ruby|King Snoop|Label Lord|Long Beach|Old School|Olympics|Peach Mode|Plastic Beach|Purple Hoodie|Red Fur Coat|Retro Vibe|Sapphire|Shower Cap|Silver|Streetwise|Super Bowl|Team USA|Woofee|Y2K Skin|Yap Yap", "|"),
        symbols = string.split("213|Alert Serpent|All-Seeing Eye|Anchor|Anubis|Astronaut|Aztec Falcon|Bamboo|Banana|Bandage|Banner|Baphomet|Baseball Cap|Basketball|Beanie|Bearskin|Beretta|Bicorne|Bike Helmet|Black Bandana|Blood Drop|Blunt|Boat|Bobble Hat|Bone|Bong|Bonsai|Book|Boombox|Bottle|Bow Tie|Bowler Hat|Brass Knuckles|Breeze|Bubble Tea|Bubbles|Bunny|Burger|Calm Wolf|Candle|Cap|Car|Carambola|Cash|Cash Cap|Cavalier Hat|Celtic Wolf|Cheese|Cherry|Chili|Clubs|Cocktail|Coconut|Coin Purse|Cone|Conical Hat|Cow Skull|Cowboy Hat|Cricket Helmet|Crown|Crusader Cross|Crystal|Crystal Ball|Cursor|Cute Paw|Dagger|Desert Eagle|Dessert|Diamond|Doberman|Dollar Graffiti|Earflap Hat|Eikthyrnir|Elephant|Elf Hat|Fehu Rune|Fenrir|Fez|Firebird|Fish|Flamingo|Fleur-de-lis|Flower Cross|Flower Tulip|Gear|Geisha Fan|Gem|Genie Lamp|Gift Box|Glasses|Gold|Greek Helmet|Grenade|Guitar|Hamburger|Head Scarf|Headphones|Heart|Heater Shield|Hermit Shell|Hersir|High Hat|High Heels|Hip-Hop|Hippo|Horn|Horseshoe|Hot Matcha|Ice Cream|Inguz Rune|Ink Pen|Jellyfish|Jester Hat|Jewel|Jolly Roger|Jörmungandr|Keffiyeh|Key|Khinkali|Kitsune Mask|Koala|Ladybug|Legionary|Lemon|Lemon Slice|Leprechaun|Lightning|Like|Lion Head|Los Angeles|Loudspeaker|Love Letter|Love Lock|Low Rider|Mannaz Rune|Meat Leg|Melon|Moai Head|Monarch|Money Bag|Moon Cross|Moon Face|Moose Head|Moto Helmet|Mountain Goat|Mushroom|Music Skull|Musical Note|Mustache|Nemean Lion|Neptune|Nigiri|Octopus|Okami Wolf|Old Candle|Omusubi|Onigiri|Origami|Ouroboros|Owl|Paisley|Palette|Palm Trees|Panty|Paper Crane|Party Hat|Peaked Cap|Pear|Pencil|Phoenix|Pineapple|Pirate Hat|Pith Helmet|Planet|Plume|Plume Shako|Police Badge|Police Hat|Pomegranate|Potion|Press Hat|Pro Headphones|Propeller Cap|Puzzle|Pyramid|Ram of Amun|Rap Mic|Rap Sign|Red Deer|Revolver|Rhino Warrior|Ring|Rocket|Rooster|Royal Crown|Royal Turban|Sailor Hat|Sakura|Scarab|Scissors|Seahorse|Serpent|Shark Knife|Shell|Shield|Shooting Star|Shuriken|Snoop Collar|Snoop Leaf|Snoop Logo|Sparks|Spider|Spray Paint|Spring Chick|Star|Straw Hat|Strawberry|Sun|Sun Mountain|Sunflower|Sushi Rolls|Swag Bandana|Sword|Sword Fight|Teru Bōzu|The Eye|Thief|Thor Hammer|Thunderbird|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Tree of Life|Tribal Shield|Trickster Fox|UZI|Venetian Mask|Viking|Vinyl Record|Viper|Warhorse|Watching Sun|Westside Hand|Wise Raven|Wizard Hat|Worker Ant|Wreath|Yo Sign", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Swiss Watch"] = {
        models = string.split("Amazon|Asteroid|Ball Pit|Blue Bezel|Blue Daytona|Bronze Age|Bruce Wayne|Cherry Time|Chromatic|Copper Clock|Cupid Clock|Day Trader|Day-Date|DeLorean|Diamond Ring|Dr. Strange|El Dorado|Full Tint|Future Watch|Galactic Year|Gameboy|Gold Band|Helicopter|Iced Out|Inception|Infinite Loop|Intergalactic|Memory Flash|Outer Space|Patrician|Patriot|Pink Cycle|Pip-Boy|Platinum|Pot of Gold|Rockefeller|Royal Purple|Salvador|Sean Connery|Secret Agent|Sovereign|Spacewalk|Sputnik|Tachymeter|The Grid|The Original|Timeless|Top Gun|Xenowatch|Zenith", "|"),
        symbols = string.split("Alkonost|Anchor|Arabian Horse|Avocado|Axe|Baphomet|Bastet|Bee|Beetle|Bell Pepper|Birthday Cake|Bishop|Boat|Bone|Book|Brain|Bubble Tea|Bug|Bull of Heaven|Bunny|Burger|Cactus|Calm Wolf|Candle|Candy|Cap|Car|Carambola|Carrot|Cash|Celtic Cross|Celtic Wolf|Champagne|Cheese|Chest|Chili|Chili Pepper|Cicada|Clubs|Coat of Arms|Cobra|Cocktail|Coconut|Coffee Bean|Coin|Coin Purse|Conch|Cone|Corn|Crab|Crown|Crusader|Crystal Ball|Cupcake|Diamond|Diamonds|Dice|Doberman|Dolphin|Dragonfly|Eagle|Eggplant|Eikthyrnir|Fehu Rune|Fenrir|Fire|Firebird|Fish Skeleton|Flamingo|Flashlight|Fleur-de-lis|Flipper|Flower|Flower Cross|Gear|Gem|Genie Lamp|Glasses|Gold|Golden Scarab|Guitar|Hand of God|Handset|Heart|Hedgehog|Hermit Shell|High Heels|Illuminati|Inca Sun|Inguz Rune|Ink Pen|Jumbo Pencil|Kitsune|Knight|Koala|Lemon|Lightning|Lily|Lion Head|Lion King|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Wand|Mannaz Rune|Maple|Maple Leaf|Mask|Mayan Moth|Money Bag|Monstera|Moon|Moon Cross|Moon Eagle|Moose Head|Mountain Goat|Mountain Lion|Musical Note|Narcissus|Nordic Wolf|Oak Leaf|Octopus|Okami Wolf|Ouroboros|Owl|Oxen of Fire|PC Mouse|Palette|Pawn|Pear|Pearl|Pegasus|Pencil|Phoenix|Pickaxe|Piggy Bank|Pineapple|Pizza Slice|Piñata|Planet|Plum|Plume|Potion|Pyramid|Rain Drop|Ram of Amun|Rhino Warrior|Ring|Rook|Royal Crown|Sakura|Sauron|Scarab|Scorpion|Sea Horse|Seahorse|Shark Knife|Shield|Shooting Star|Skull|Spanner|Sparks|Spider Web|Spirit Impala|Sprout|Star|Star Crown|Strawberry|Sumerian Bird|Sun|Sun Lion|Sun Mountain|Sunflower|Sword|The Eye|Thief|Tie|Toilet Paper|Tooth|Top Hat|Totem Bear|Toy Bucket|Tree of Life|Tribal Shield|Trophy|Turkey|Twin Peaks|UFO|Unicorn|Unicorn Head|Venetian Mask|Viking|Vortex|White Deer|Wolf Rage|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Toy Bear"] = {
        models = string.split("Alter Ego|Angel|Bearly Visible|Blue Dandy|Blueberry|Blueprint|Bumblebear|Carrot|Checkmate|Cherry|Chocolate|Circus Bear|Citrus|Color Switch|Contractor|Copper|Coral Reef|Cotton|Cowboy|Cozy Boy|Cuddle|Dark Knight|Deadpool|Diamond|Dragon Ruby|El Rojo|Fazbear|Froggo|Golden Cub|Graduate|Kumamon|Lapis Lazuli|Little Pepe|Los Muertos|Lunaris|Macchiato|Malibu|Matrix|Matroskin|Night Cub|Noir Et Rose|Nurse|Pajamas|Panda|Panda Cow|Peanut|Pineapple|Pink Cactus|Pink Doodle|Polar Bear|Polygon|Pooh|Purple Heart|Red Velvet|Rilakkuma|Skittles|Snowman|Teddy-800|The Devil|Tiger|Toady Bear|Tricolor|Tuxedo|Ursa Major|Viola Pansy|Wall Street|Watermelon|Winnie|Wizard|Zebra", "|"),
        symbols = string.split("Ace Of Hearts|Alkonost|All-Seeing Eye|Amour Scoops|Angel|Angelic Heart|Anubis|Apple|Aubergine|Avocado|Axe|Baby Bottle|Balloon|Bastet|Beetle|Bell Pepper|Bishop|Black Cat|Blossom|Bonsai|Bouquet|Bow Tie|Bread|Broken Heart|Bubbles|Bug|Bunny|Bunny Ears|Butterfly|Cake|Calm Wolf|Candle|Candy|Car|Carambola|Carrot|Cat Mask|Champagne|Cherry|Chili|Chocolate|Cicada|Clover|Coat of Arms|Cocktail|Coffee Bean|Coin Purse|Crescent|Cunning Fox|Cupcake|Cupid|Cupid Archer|Cupid’s Arrow|Cupid’s Bow|Cute Bear|Cute Paw|Date Pin|Dessert|Diamond|Dice|Double Axe|Double Bed|Drug|Eagle|Earth|Egg|Eggplant|Elephant|February 14|Fire|Fishing Hook|Flag|Flaming Heart|Fleur-de-lis|Flirty Message|Flower|Flower Tulip|Fluffy Wolf|Flying Heart|French Fries|Full Moon|Galaxy|Garden Pot|Geisha Fan|Genie Lamp|Gift|Gift Box|Gingerbread|Glasses|Gold|Grape|Greek Helmet|Grenade|Griffon|Hammerhead|Hand of God|Handcuffs|Headband|Heart|Heart Balloon|Heart Box|Heart Donut|Heart Glasses|Heart Lock|Heart Ring|Heart Shades|Heartbeat|Hearts|Heraldic Lily|Hermit Shell|High Heels|Holy Grail|Hot Matcha|Ice Cream|Ice Pop|Imperial Lion|Ink Pen|Jewel|Jörmungandr|Key|Kitsune|Kitsune Mask|Kitty Cat|Ladybug|Lemon|Lemon Slice|Like Button|Lily|Lingerie|Lips|Little Cupid|Lotus Flower|Love|Love Bell|Love Berry|Love Bulb|Love Candy|Love Cherry|Love Daisy|Love Dove|Love Letter|Love Lock|Love Mug|Love Potion|Love Puzzle|Love Scene|Loveberry|Lovebirds|Lovely Bra|Lovely Key|Lovely Kiss|Lovely Rain|Lovely Rose|Lovestruck|Loving Heart|Mailbox|Maple|Mars & Venus|Mask|Mayan Moth|Melon|Monarch|Moon|Moon Cross|Moon Eagle|Muffin|Mustache|Mustang|Napkins|Narcissus|Neko Mask|Nigiri|Nordic Wolf|Novus Ordo|Obon Lantern|Oculus|Okami Wolf|Old Candle|Origami|Padlock|Panty|Paper Crane|Paper Lantern|Party Popper|Passion Latte|Patched Heart|Paw|Paw Print|Pear|Pearl|Pierced Heart|Pigeon|Pineapple|Pirate Scull|Pixel Heart|Pizza Slice|Plum|Plume|Pumpkin Coach|Pyramid|Rabbit|Rabbit Mask|Rainbow|Ram of Amun|Ramen|Ring|Rocket|Romantic Cake|Rose|Rose Blossom|Sakura|Sakura Flower|Sauron|Sea Horse|Shark Knife|Sharp Sword|Shell|Shield|Shinto Shrine|Shiny Heart|Shooting Star|Shortsword|Spades|Spicy Chilli|Spider|Star|Star Crown|Stilettos|Strawberry|Succubus|Sunflower|Sweets Box|Sword|Takoyaki|Teddy Bear|Telescope|Teru Bōzu|Tic-Tac-Toe|Tie|Tiki Mask|Toilet|Tongue|Tooth|Top Hat|Tree of Life|Trickster Fox|Tulip|Twin Koi|Two Hearts|Valentine|Valkyrie|Venetian Mask|Viking Shield|Wagasa|War Tiger|Warhorse|Water Drops|Watermelon|White Deer|Wine Toast|Winged Helm|Wise Raven|Worker Ant|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Cappuccino|Caramel|Carrot Juice|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Lilac|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|French Blue|Grape|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Midnight Blue|Mint Green|Moonstone|Mystic Pearl|Navy Blue|Neon Blue|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Raspberry|Roman Silver|Rosewood|Sapphire|Satin Gold|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Turquoise", "|"),
    },
    ["Vice Cream"] = {
        models = string.split("Bamboo Ice|Berry Shake|Birthday|Bite Me|Bumblebee|Cavendish|Champion Cup|Cherry On Top|Chilly Bones|Choco Cone|Circus|Classic|Cold Paws|Crystal|Dark Lord|Dark Sparkle|Disco Funk|Dreamland|Frappuccino|Gelato Rose|Gold Leaf|Gummy Bear|Iceman|Love Glazed|Mega Scoop|Mermaid|Pine Cone|Porcelain|Pumpkin Spice|Punk Rock|Queen’s Gambit|Raspberry|Red Dragon|Rock Solid|Royal|Scoopzilla|Star Buddy|Stay Chill|Sub-Zero|Sundae Drive|Sushi|Taiyaki|Tralashark|Ube Cream|Unicone|Vanilla|Vanilla Brick|Viceroy|Vintage Bunny|Wafflesaurus", "|"),
        symbols = string.split("Academic Cap|Acorn|Alert Serpent|Alkonost|All-Seeing Eye|Anubis|Apple|Arabian Horse|Astronaut|Axe|Aztec Falcon|Bamboo|Banana|Bandana|Banner|Baphomet|Baseball Cap|Basketball|Battle Axe|Bearskin|Bee|Beer|Beetle|Bell Pepper|Beret|Bicorne|Black Cat|Blood Drop|Bobble Hat|Bone|Book|Bottle|Bread|Breeze|Bull of Heaven|Bunny|Bunny Ears|Burger|Candy|Cap|Car|Carambola|Cat Mask|Celtic Cross|Champagne|Cheese|Chef Hat|Cherry|Chest|Chick|Chili Pepper|Cicada|Clubs|Coat of Arms|Cocktail|Coconut|Coin Purse|Conch|Cone|Conical Hat|Coonskin Cap|Corn|Crab|Croissant|Crusader Cross|Crystal|Crystal Ball|Cursor|Dagger|Deerstalker|Diamond|Dice|Divine Falcon|Doberman|Doctor Hat|Dragonfly|Drug|Duck Face|Eagle|Earth|Easter Egg|Egg|Egg Basket|Eggplant|Eikthyrnir|Elephant|Evil Dragon|Feather|Fedora|Fez|Fire|Firebird|Fish|Fish Skeleton|Flamingo|Flashlight|Flat Cap|Fleur-de-lis|Flower Sun|French Fries|Galaxy|Gamepad|Garden Pot|Gear|Gem|Gift Box|Gingerbread|Golden Scarab|Grape|Greek Helmet|Greek Sun|Griffon|Guitar|Hamburger|Hand of God|Handset|Hard Hat|Heart|Heraldic Lily|Hermit Shell|High Hat|Hippo|Holy Grail|Horn|Horned Helm|Horseshoe|Hot Matcha|Ice Cream|Ice Pop|Imperial Lion|Jester Hat|Jolly Roger|Jörmungandr|Jumbo Pencil|Kashket|Keffiyeh|Key|Khinkali|Kite|Kitsune|Kitsune Mask|Knight|Koala|Kudu Totem|La Corona|Ladybug|Legionary|Lemon|Lemon Slice|Leprechaun|Lightning|Lily|Lion Head|Lion King|Lion of Babylon|Love Letter|Love Lock|Lovely Kiss|Mafdet|Magic Vial|Magic Wand|Mannaz Rune|Manta Ray|Mask|Meat Leg|Melon|Moai Head|Money Bag|Monstera|Moon Cross|Moon Face|Moose Head|Morgenstern|Moto Helmet|Mountain Goat|Mushroom|Musical Note|Narcissus|Nemes|Nordic Wolf|Novus Ordo|Oak Leaf|Octopus|Oculus|Okami Wolf|Onigiri|Ouroboros|Owl|Oxen of Fire|Palette|Paper Crane|Paper Lantern|Party Hat|Paschal Lamb|Paw|Paw Print|Pawn|Peace Dove|Pear|Pegasus|Phoenix|Pickaxe|Piggy Bank|Pilot Hat|Pizza Slice|Piñata|Plume Shako|Polar Bear|Police Hat|Pomegranate|Porrige|Potion|Press Hat|Pumpkin Coach|Pyramid|Radar|Ram of Amun|Red Deer|Rhino Warrior|Ribeye Steak|Ring|Rocket|Rose|Royal Crown|Royal Turban|Sailor Hat|Sakura|Sakura Flower|Sauron|Scissors|Scorpion|Sea Dragon|Sea Horse|Seahorse|Serpent|Shako|Shark Knife|Sharp Sword|Shell|Shinto Shrine|Shooting Star|Shortsword|Skull|Smartphone|Sombrero|Spades|Spanner|Sparks|Spellbook|Sprout|Star Crown|Steampunk Hat|Strawberry|Sun|Sun Lion|Sun Mountain|Sunflower|Sword|Sword Fight|Takoyaki|Tamagotchi|Teru Bōzu|Tetsubin|Tie|Toilet|Toilet Paper|Tooth|Top Hat|Totem Bear|Tree of Life|Tribal Shield|Trickster Fox|Tricorne|Trinity Knot|Tulip|Turkey|Turtle|Two Katanas|UFO|Unicorn|Unicorn Head|Ushanka|Valkyrie|Venetian Mask|Viking|Visor|Vortex|Wagasa|War Tiger|Wasp|Watching Sun|Wepwawet|Winged Helm|Winged Helmet|Wise Raven|Wolf Rage|Wontons|Worker Ant|Wreath|Yogi Shaman", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
    ["Winter Wreath"] = {
        models = string.split("Aquamarine|Barbie Core|Berry Meadow|Berry Yogurt|Black Kitty|Blueberry|Bubble Gum|Butterfly|Candles|Candy Cane|Celebration|Cheesecake|Chocolate|Cold Night|Coloring Book|Comics|Confetti|Cotton Candy|Crossbones|Dragee|Everbright|Evergreen|Festive Pepe|Festivity|Fireworks|Flamingo|Fluffy|Frosty|Gingerbread|Glimmer|Golden Bough|Grape|Halloween|Happy Santa|Harmony|Heart Bell|Hearth|Hellfire|Holly Leaves|Honey Dew|Lemon Cake|Love Smoke|Mojito|Moon Cat|Mouse|Mulled Wine|Negative|Neon Sign|Night Bell|Noel Twist|Old Movie|Ornament|Pine Bloom|Princess Day|Pumpkin|Raspberry|Rowan Berry|Seashell|Snowball|Snowman|Spider Web|Spirit|Sprinkles|Starry Night|Sunny Bunny|Telegram|Tinsel|Unicorn|Winter Tea|Wonderland", "|"),
        symbols = string.split("Acorn|Anchor|Apple|Astronaut|Bandana|Basketball|Beer|Bike Helmet|Birthday Cake|Bishop|Bobby Helmet|Bone|Bowtie|Bubbles|Bug|Bunny|Candle|Candy|Cavalier Hat|Champagne|Chef Hat|Cherry|Chest|Chili|Chili Pepper|Christmas Tree|Clubs|Coat of Arms|Cocktail|Coconut|Coffee Bean|Coin Purse|Conical Hat|Cookie|Corn|Cupcake|Deerstalker|Dessert|Doberman|Dragonfly|Earflap Hat|Egg|Eggplant|Eikthyrnir|Fenrir|Festive Wreath|Fireworks|Fish Skeleton|Flashlight|Flower|Flower Cross|Gem|Genie Lamp|Gift Box|Gingerbread|Greek Helmet|Guitar|Hamburger|Heart|Hedgehog|Hot Drink|Ice Pop|Ice Skates|Jingle Bell|Jörmungandr|Leaf|Lily|Lion King|Lotus Flower|Love Letter|Magic Vial|Magic Wand|Maple Leaf|Mask|Mayan Moth|Mistletoe|Mittens|Monarch|Money Bag|Monstera|Moon Cross|Moon Eagle|Narcissus|New Year’s Eve|Nordic Wolf|Novus Ordo|Octopus|Oculus|Old Candle|Ornament|Peaked Cap|Pear|Phoenix|Piggy Bank|Pineapple|Pizza Slice|Planet|Potion|Press Hat|Propeller Cap|Robin Hood|Rudolph|Santa Hat|Sauron|Scissors|Sea Horse|Seahorse|Shako|Shell|Shinto Shrine|Shooting Star|Smartphone|Snow Angel|Snowflake|Snowman|Sparks|Spellbook|Spider|Spirit Impala|Star|Stocking|Sumerian Bird|Tamagotchi|Telescope|Teru Bōzu|Tetsubin|Thunderbird|Tooth|Tulip|Turban|Turkey|Turtle|Two Katanas|Venetian Mask|Viking|War Bonnet|White Deer|Winter House", "|"),
        backdrops = string.split("Amber|Aquamarine|Azure Blue|Battleship Grey|Black|Burgundy|Burnt Sienna|Camo Green|Cappuccino|Caramel|Carmine|Carrot Juice|Celtic Blue|Chestnut|Chocolate|Cobalt Blue|Copper|Coral Red|Cyberpunk|Dark Green|Dark Lilac|Deep Cyan|Desert Sand|Electric Indigo|Electric Purple|Emerald|English Violet|Fandango|Feldgrau|Fire Engine|French Blue|French Violet|Grape|Gunmetal|Gunship Green|Hunter Green|Indigo Dye|Ivory White|Jade Green|Khaki Green|Lavender|Lemongrass|Light Olive|Malachite|Marine Blue|Mexican Pink|Midnight Blue|Mint Green|Moonstone|Mustard|Mystic Pearl|Navy Blue|Neon Blue|Old Gold|Onyx Black|Orange|Pacific Cyan|Pacific Green|Persimmon|Pine Green|Pistachio|Platinum|Pure Gold|Purple|Ranger Green|Raspberry|Rifle Green|Roman Silver|Rosewood|Sapphire|Satin Gold|Seal Brown|Shamrock Green|Silver Blue|Sky Blue|Steel Grey|Strawberry|Tactical Pine|Tomato|Turquoise", "|"),
    },
}

local function validStars(text)
    return type(text) == "string" and (text == "" or (#text <= 15 and text:match("^%d+$") ~= nil))
end

local function validTon(text)
    if type(text) ~= "string" then return false end
    if text == "" then return true end
    local whole, decimals = text:match("^(%d+)%.?(%d*)$")
    return whole ~= nil and #whole <= 15 and #decimals <= 9
end

local function validTag(text)
    return validStars(text) and (text == "" or tonumber(text) > 0)
end

local traits = {
    {key = "backdrops", label = "Background color"},
    {key = "models", label = "Gift model"},
    {key = "symbols", label = "Background symbol"},
}

local function validGifts(values)
    if type(values) ~= "table" then return false end
    for name, item in pairs(values) do
        if not table.find(giftNames, name) or type(item) ~= "table"
            or type(item.selected) ~= "boolean" or not validTag(item.tag or "") then return false end
        for _, prefix in ipairs({"", "bb"}) do
            if not validStars(item[prefix .. "Stars"] or "") or not validTon(item[prefix .. "TON"] or "") then return false end
        end
        for _, trait in ipairs(traits) do
            local key = trait.key
            if item[key] ~= nil and not (catalog[name] and table.find(catalog[name][key], item[key])) then return false end
        end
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
    local columns = {Stars = 0.48, TON = 0.74}
    for key, x in pairs(columns) do
        local label = Window:_label(panel, key,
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
    local function priceKey(currency)
        return (parameters.price_list == "Black backgrounds" and "bb" or "") .. currency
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
                local text = item and item[priceKey(key)] or ""
                if widgets[key].Text ~= text then widgets[key].Text = text end
            end
        end
        rendering = false
        updateCount()
        if not silent then options.Callback(values) end
    end
    local function edit(nextValues, name, key, value)
        local old = nextValues[name]
        local item = old and table.clone(old) or {selected = false}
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
            local box = field(line, dim(x, 0, 0, 4), dim(0.26, -8, 0, 34), "—")
            widgets[key] = box
            box:GetPropertyChangedSignal("Text"):Connect(function()
                if rendering then return end
                local price = priceKey(key)
                local previous = values[name] and values[name][price] or ""
                if box.Text == previous then return end
                local validate = key == "Stars" and validStars or validTon
                if not validate(box.Text) then box.Text = previous return end
                local nextValues = table.clone(values)
                edit(nextValues, name, price, box.Text)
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
    local summary, picker, refreshFilters
    local importButtons = {}
    local function limits(stars, ton)
        local result = {}
        if stars and stars ~= "" then table.insert(result, stars .. " Stars") end
        if ton and ton ~= "" then table.insert(result, ton .. " TON") end
        return #result == 0 and "Any price" or table.concat(result, " / ")
    end
    local function refreshSummary()
        if not summary then return end
        local lines = {}
        local gifts = parameters.gift_types_in_look or {}
        local pending = legacyBB and legacyBB ~= ""
        for _, name in ipairs(giftNames) do
            local item = gifts[name]
            if item and ((item.price and item.price ~= "") or (item.black and item.black ~= "")) then
                pending = true
            end
            if item and item.selected then
                local line = name .. (item.tag and item.tag ~= "" and " #" .. item.tag or "")
                    .. "   ·   " .. limits(item.Stars, item.TON)
                if parameters.cheap_black_backgrounds then
                    local function bb(currency)
                        local value = item["bb" .. currency]
                        return value and value ~= "" and value or parameters["bb_default_" .. currency]
                    end
                    line ..= "   ·   BB " .. limits(bb("Stars"), bb("TON"))
                end
                for _, trait in ipairs(traits) do
                    if item[trait.key] then line ..= "   ·   " .. item[trait.key] end
                end
                table.insert(lines, line)
            end
        end
        for _, button in ipairs(importButtons) do button.Visible = pending == true end
        if pending then table.insert(lines, "Choose a currency below for saved limits without a unit.") end
        summary.Text = #lines == 0 and "Select gifts or enter limits. Each currency has its own maximum."
            or table.concat(lines, "\n")
    end
    setting(Market, "price_list", "Dropdown", {
        Name = "Edit maximums", Items = {"Regular", "Black backgrounds"}, Default = "Regular",
        Callback = function() if picker then picker:Set(picker:Get(), true) end end,
    })
    picker = setting(Market, "gift_types_in_look", "GiftPicker", {
        Factory = createGiftPicker, Validate = validGifts, Default = {},
        Callback = function()
            refreshSummary()
            if refreshFilters then refreshFilters() end
        end,
    })
    Market:CreateSection("Filters")
    local target, tag, status, current, previousTag
    local controls, updating = {}, false
    local function changeFilter(key, value)
        if updating or not current then return end
        local values = table.clone(picker:Get())
        local item = table.clone(values[current])
        if value == "Any" or value == "" then value = nil end
        if item[key] == value then return end
        item[key] = value
        values[current] = item
        picker:Set(values)
    end
    local loadedGift
    local function showFilters()
        updating = true
        local item = picker:Get()[current] or {}
        local data = catalog[current]
        for _, trait in ipairs(traits) do
            local key = trait.key
            if loadedGift ~= current then
                local items = {"Any"}
                if data then
                    for _, value in ipairs(data[key]) do table.insert(items, value) end
                end
                controls[key]:Refresh(items)
            end
            controls[key]:Set(item[key] or "Any", true)
        end
        loadedGift = current
        previousTag = item.tag or ""
        tag.TextEditable = current ~= nil
        tag.Text = previousTag
        status.Text = not current and "Select a gift above to edit its filters."
            or not data and "No verified attributes for this gift. You can still enter its tag number."
            or "Filters apply to " .. current .. " only. Leave the tag blank to allow any number."
        updating = false
    end
    target = Market:CreateDropdown({
        Name = "Filter gift", Items = {"Select gifts first"}, MaxVisible = 5,
        Callback = function(name)
            if updating or not picker:Get()[name] then return end
            current = name
            refreshFilters()
        end,
    })
    for _, trait in ipairs(traits) do
        controls[trait.key] = Market:CreateDropdown({
            Name = trait.label, Items = {"Any"}, MaxVisible = 6,
            Callback = function(value) changeFilter(trait.key, value) end,
        })
    end
    tag = Market:CreateTextBox({Name = "Tag number", Placeholder = "Any number"})
    Window:_connect(tag:GetPropertyChangedSignal("Text"), function()
        if updating or not current then return end
        if not validTag(tag.Text) then tag.Text = previousTag return end
        previousTag = tag.Text
        changeFilter("tag", tag.Text)
    end)
    status = Market:CreateInfoBox({Name = "Gift filters"})
    addButton(Market, "Clear filters for this gift", function()
        if not current then return end
        local values = table.clone(picker:Get())
        local item = table.clone(values[current])
        for _, trait in ipairs(traits) do item[trait.key] = nil end
        item.tag = nil
        values[current] = item
        picker:Set(values)
    end)
    local lastNames, lastFilters
    refreshFilters = function()
        local names = {}
        for _, name in ipairs(giftNames) do
            if picker:Get()[name] and picker:Get()[name].selected then table.insert(names, name) end
        end
        local signature = table.concat(names, "|")
        if signature ~= lastNames then
            lastNames = signature
            if not current or not table.find(names, current) then current = names[1] end
            target:Refresh(current and names or {"Select gifts first"})
            target:Set(current or "Select gifts first", true)
        end
        local item = picker:Get()[current] or {}
        local filters = table.concat({current or "", item.models or "", item.backdrops or "", item.symbols or ""}, "|")
        if filters ~= lastFilters or (item.tag or "") ~= previousTag then
            lastFilters = filters
            showFilters()
        end
    end
    refreshFilters()
    Market:CreateSection("Black backgrounds")
    setting(Market, "cheap_black_backgrounds", "Toggle", {
        Name = "Look for cheap black backgrounds", Default = false, Callback = refreshSummary,
    })
    for _, currency in ipairs({"Stars", "TON"}) do
        local validate = currency == "Stars" and validStars or validTon
        local box = setting(Market, "bb_default_" .. currency, "TextBox", {
            Name = "BB max in " .. currency, Default = "", Placeholder = "Any amount",
            Validate = validate, Callback = refreshSummary,
        })
        local previous = ""
        Window:_connect(box:GetPropertyChangedSignal("Text"), function()
            if not validate(box.Text) then box.Text = previous return end
            previous = box.Text
            refreshSummary()
        end)
    end
    Market:CreateInfoBox({
        Name = "Black background (BB) limits",
        Text = "Choose Black backgrounds in Edit maximums to override either default for a gift. Blank BB amounts use the corresponding default.",
    })
    summary = Market:CreateInfoBox({Name = "Selected gifts"})
    -- Older profiles used unitless amounts. Never guess a currency or overwrite new limits.
    for _, currency in ipairs({"Stars", "TON"}) do
        local validate = currency == "Stars" and validStars or validTon
        local button = addButton(Market, "Import old limits as " .. currency, function()
            local values = table.clone(picker:Get())
            local function canImport(old, new)
                return not old or old == "" or (validate(old) and (not new or new == "" or old == new))
            end
            local defaultId = "bb_default_" .. currency
            local ok = canImport(legacyBB, parameters[defaultId])
            for name, old in pairs(values) do
                local item = table.clone(old)
                for key, dest in pairs({price = currency, black = "bb" .. currency}) do
                    if not canImport(item[key], item[dest]) then ok = false end
                    if item[key] and item[key] ~= "" then item[dest] = item[key] end
                    item[key] = nil
                end
                values[name] = item
            end
            if not ok then
                configNotice("Check for conflicting limits or unsupported decimals. Stars require whole numbers.", true)
                return
            end
            if legacyBB and legacyBB ~= "" then runtime.Set(defaultId, legacyBB) end
            legacyBB = nil
            picker:Set(values)
        end)
        table.insert(importButtons, button)
    end
    refreshSummary()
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
