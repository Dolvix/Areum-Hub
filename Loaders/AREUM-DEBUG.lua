-- Areum Hub | Client-only GitHub loader. No Roblox server scripts required.
-- Add further dependencies in initialization order. Each must return a table.
local libraryList = {
    {
        name = "Areum UI",
        url = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Libraries/AREUM-GUI-LIBRARY.lua",
        version = "413"
    }
}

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
    return auth.new(data)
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

-- The splash is self-contained so it can appear before the first download.
local TweenService = game:GetService("TweenService")
local function createSplash()
    local parent = playerGui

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
        local height = blocked and 280 or 242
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

        local function action(title, primary)
            local button = make("TextButton", drawer, {
                Name = title, Text = title, Font = Enum.Font.GothamMedium, TextSize = 14,
                Position = primary and dim(0.5, 5, 1, -62) or dim(0, 20, 1, -62),
                Size = blocked and dim(1, -40, 0, 42) or dim(0.5, -25, 0, 42),
                BackgroundColor3 = Color3.fromHex(primary and "BDA5FF" or "B32940"),
                TextColor3 = Color3.fromHex(primary and "171322" or "FFFFFF"),
                BorderSizePixel = 0
            })
            make("UICorner", button, {CornerRadius = UDim.new(0, 9)})
            return button
        end

        local errorColor = Color3.fromHex("FFA6AE")
        local unload = action("Unload", false)
        local resolved = false
        local decision = Instance.new("BindableEvent")
        local function finish(result)
            if resolved then return end
            resolved = true
            input.Text = ""
            input.TextEditable = false
            decision:Fire(result)
        end
        unload.Activated:Connect(function() finish("cancel") end)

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
            local enter = action("Enter", true)
            local free = action("Use Free Version", false)
            free.Position = dim(0, 20, 1, -114)
            free.Size = dim(1, -40, 0, 42)
            free.BackgroundColor3 = Color3.fromHex("302B42")
            free.TextColor3 = Color3.fromHex("E5DBFF")
            local hint = caption(state.remaining == 1 and "1 attempt remaining"
                or tostring(state.remaining) .. " attempts remaining", 93)
            hint.TextColor3 = Color3.fromHex("B7B3C5")
            hint.TextSize = 13
            local pending = false

            local function submit(useFree)
                if resolved or pending then return end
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

    function splash:finish(success, total, failure)
        if success == nil then
            subtitle.Text = "Unloading"
            status.Text = "Startup cancelled"
        elseif success then
            self:update("Ready", "Interface loaded", total, total)
            task.wait(0.32)
        else
            subtitle.Text = "Startup stopped"
            status.Text = failure or "See console for details"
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

local failure
local function authorize()
    authSession = loadAccess(stage)
    local state = authSession:Status()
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

local function start()
    if not authorize() then
        return nil
    end
    local libraries = {}
    for _, entry in ipairs(libraryList) do
        libraries[entry.name] = loadLibrary(entry, stage)
    end
    local AreumUI = libraries["Areum UI"]
    stage("Interface", "Creating window")
    --============================================================
    -- WINDOW
    --============================================================

    Window = AreumUI:CreateWindow({
        Parent = playerGui,
        Name = "AreumHub_Universal",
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

    --============================================================
    -- TABS
    --============================================================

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

    local function libraryInfo()
        return "Version: " .. AreumUI.Version
            .. "\nDeveloper: Areum"
            .. "\nPlan: " .. activePlan
            .. "\nTheme: " .. Window:GetTheme()
            .. "\nStatus: Loaded"
    end

    stage("Interface", "Building navigation")
    local Home = Window:CreateTab("Home", "Home")
    local General = Window:CreateTab("General", "Grid")
    local Components = Window:CreateTab("Components", "Code")
    local Appearance = Window:CreateTab("Appearance", "Sun")
    local Settings = Window:CreateTab("Settings", "Settings")

    --============================================================
    -- HOME
    --============================================================

    stage("Interface", "Preparing controls")
    Home:CreateSection("Welcome")

    Home:CreateInfoBox({
        Name = "Areum Hub",

        Text = "Welcome to Areum UI Library. "
            .. "Explore the available components and customize "
            .. "your interface using the sidebar."
    })

    local Status = Home:CreateInfoBox({
        Name = "Library Information",

        Text = libraryInfo()
    })

    Home:CreateSection("Navigation")

    Home:CreateButton({
        Name = "Open General",

        Callback = function()
            Window:SelectTab("General")
        end
    })

    Home:CreateButton({
        Name = "View Components",

        Callback = function()
            Window:SelectTab("Components")
        end
    })

    Home:CreateButton({
        Name = "Customize Appearance",

        Callback = function()
            Window:SelectTab("Appearance")
        end
    })

    Home:CreateSystemButton({
        Name = "Open Settings",

        Callback = function()
            Window:SelectTab("Settings")
        end
    })

    --============================================================
    -- GENERAL
    --============================================================

    General:CreateSection("General Settings")

    local Feature = General:CreateToggle({
        Name = "Enable Feature",
        Default = false,

        Callback = function(Value)
            print("[General] Feature:", Value)
        end
    })

    local Effects = General:CreateToggle({
        Name = "Visual Effects",
        Default = true,

        Callback = function(Value)
            print("[General] Visual Effects:", Value)
        end
    })

    local Intensity = General:CreateSlider({
        Name = "Intensity",

        Min = 0,
        Max = 100,
        Default = 50,

        Step = 1,
        Suffix = "%",

        Callback = function(Value)
            print("[General] Intensity:", Value)
        end
    })

    local Mode = General:CreateDropdown({
        Name = "Mode",

        Items = {
            "Default",
            "Performance",
            "Balanced",
            "Quality"
        },

        Default = "Default",

        Callback = function(Value)
            print("[General] Mode:", Value)
        end
    })

    General:CreateSection("Management")

    General:CreateButton({
        Name = "Print Current Values",

        Callback = function()
            print("Feature:", Feature:Get())
            print("Effects:", Effects:Get())
            print("Intensity:", Intensity:Get())
            print("Mode:", Mode:Get())
        end
    })

    General:CreateSystemButton({
        Name = "Reset Settings",

        Callback = function()
            Feature:Set(false)
            Effects:Set(true)
            Intensity:Set(50)
            Mode:Set("Default")
        end
    })

    --============================================================
    -- COMPONENTS
    --============================================================

    Components:CreateSection("Basic Components")

    local Toggle = Components:CreateToggle({
        Name = "Example Toggle",

        Default = false,

        Callback = function(Value)
            print("[Toggle]", Value)
        end
    })

    Components:CreateButton({
        Name = "Example Button",

        Callback = function()
            print("[Button] Pressed")
        end
    })

    local TextBox = Components:CreateTextBox({
        Name = "Example TextBox",

        Placeholder = "Enter text...",
        Default = "",

        Callback = function(Text)
            print("[TextBox]", Text)
        end
    })

    Components:CreateSection("Advanced Components")

    local Slider = Components:CreateSlider({
        Name = "Example Slider",

        Min = 0,
        Max = 100,
        Default = 50,

        Step = 1,
        Suffix = "%",

        Callback = function(Value)
            print("[Slider]", Value)
        end
    })

    local Decimal = Components:CreateSlider({
        Name = "Decimal Slider",

        Min = 0,
        Max = 10,
        Default = 1.5,

        Step = 0.1,
        Suffix = "x",

        CallbackOnRelease = true,

        Callback = function(Value)
            print("[Decimal Slider]", Value)
        end
    })

    local Dropdown = Components:CreateDropdown({
        Name = "Example Dropdown",

        Items = {
            "Option 1",
            "Option 2",
            "Option 3",
            "Option 4",
            "Option 5",
            "Option 6"
        },

        Default = "Option 1",

        MaxVisible = 4,

        Callback = function(Value)
            print("[Dropdown]", Value)
        end
    })

    Components:CreateSection("Component Controls")

    Components:CreateButton({
        Name = "Toggle Switch",

        Callback = function()
            Toggle:Toggle()
        end
    })

    Components:CreateButton({
        Name = "Randomize Slider",

        Callback = function()
            Slider:Set(math.random(0, 100))
        end
    })

    Components:CreateButton({
        Name = "Refresh Dropdown",

        Callback = function()
            Dropdown:Refresh({
                "Updated Option 1",
                "Updated Option 2",
                "Updated Option 3"
            })
        end
    })

    Components:CreateSystemButton({
        Name = "Reset Components",

        Callback = function()
            Toggle:Set(false)
            Slider:Set(50)
            Decimal:Set(1.5)

            TextBox.Text = ""

            Dropdown:Refresh({
                "Option 1",
                "Option 2",
                "Option 3",
                "Option 4",
                "Option 5",
                "Option 6"
            })

            Dropdown:Set("Option 1")
        end
    })

    --============================================================
    -- APPEARANCE
    --============================================================

    stage("Interface", "Applying appearance")
    Appearance:CreateSection("Theme")

    local backgroundInput

    Appearance:CreateDropdown({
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

            Status.Text = libraryInfo()
        end
    })

    Appearance:CreateToggle({
        Name = "Snowfall on Xmas",
        Default = Window.SnowEnabled,
        Callback = function(enabled)
            Window:SetSnowEnabled(enabled)
        end
    })

    Appearance:CreateSection("Background")

    backgroundInput = Appearance:CreateTextBox({
        Name = "Custom image",
        Placeholder = "Enter asset ID...",
        Callback = function(text)
            Window:UpdateBackground(text)
        end
    })

    local transparency = Appearance:CreateSlider({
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

    Appearance:CreateButton({
        Name = "Restore theme background",
        Callback = function()
            backgroundInput.Text = ""
            Window:ResetBackground()
            transparency:Set(65)
        end
    })

    Appearance:CreateSection("Window and navigation")

    Appearance:CreateTextBox({
        Name = "Window title",
        Default = Window.TitleText,
        Placeholder = "Enter title...",
        Callback = function(text)
            if text ~= "" then
                Window:SetTitle(text)
            end
        end
    })

    local icons = {}
    for name in pairs(AreumUI.Icons) do
        table.insert(icons, name)
    end
    table.sort(icons)

    Appearance:CreateDropdown({
        Name = "Home icon",
        Items = icons,
        Default = "Home",
        Callback = function(value)
            Home:SetIcon(value)
        end
    })

    Appearance:CreateToggle({
        Name = "Smooth animations",
        Default = Window.Animations,
        Callback = function(enabled)
            Window:SetAnimations(enabled)
        end
    })

    local floating
    floating = Appearance:CreateToggle({
        Name = "Floating Button",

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

    --============================================================
    -- SETTINGS
    --============================================================

    stage("Interface", "Connecting shortcuts")
    Settings:CreateSection("Keyboard")

    Settings:CreateDropdown({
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

    Settings:CreateSection("Window Controls")

    Settings:CreateButton({
        Name = "Collapse to title bar",
        Callback = function() Window:Collapse() end
    })

    Settings:CreateButton({
        Name = "Return to Home",

        Callback = function()
            Window:SelectTab("Home")
        end
    })

    Settings:CreateButton({
        Name = "Hide Interface",

        Callback = function()
            Window:Hide()
        end
    })

    Settings:CreateInfoBox({
        Name = "Interface Controls",

        Text = "Use Left Control to show or hide the interface "
            .. "on desktop. Touchscreen users can use the "
            .. "floating button."
    })

    Settings:CreateSystemButton({
        Name = "Unload Interface",

        Color = Color3.fromRGB(180, 45, 60),

        Callback = function()
            Window:Unload()
        end
    })

    return AreumUI.Version
end

local success, result = pcall(start)
if not success then
    warn("[AreumUI] " .. currentStage .. " failed: " .. tostring(result))
    if Window then
        pcall(function() Window:Destroy() end)
    end
    splash:finish(false, total, failure)
    error(result, 0)
end

if result == nil then
    splash:finish(nil, total)
    return
end

splash:finish(true, total)
Window.ScreenGui.Enabled = true
Window:Open()
print("[AreumUI] Loaded version", result)
