-- Areum Hub | Publish the module and this loader together.
-- Add further dependencies in initialization order. Each must return a table.
local libraryList = {
    {
        name = "Areum UI",
        url = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Libraries/AREUM-GUI-LIBRARY.lua",
        version = "408"
    }
}

local function loadLibrary(entry, stage)
    local function fail(message)
        error("[AreumUI] " .. entry.name .. ": " .. message .. "\nSource: " .. entry.url, 0)
    end

    stage("Libraries", "Downloading " .. entry.name)
    if type(loadstring) ~= "function" then
        fail("This environment does not support loadstring. Use AREUM-STANDALONE.lua.")
    end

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

-- The splash is self-contained so it can appear before the first download.
local TweenService = game:GetService("TweenService")
local function createSplash()
    local ok, parent = pcall(function()
        return type(gethui) == "function" and gethui()
    end)
    if not ok or typeof(parent) ~= "Instance" then
        parent = game:GetService("CoreGui")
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
    local gui = make("ScreenGui", parent, {
        Name = "AreumStartup", ResetOnSpawn = false, DisplayOrder = 10000000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    })
    local shade = make("Frame", gui, {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("090713"),
        BackgroundTransparency = 1, BorderSizePixel = 0, Active = true
    })
    local card = make("CanvasGroup", shade, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = dim(0.5, 0, 0.5, 10),
        Size = dim(1, -32, 0, 154), BackgroundTransparency = 1, GroupTransparency = 1
    })
    make("UISizeConstraint", card, {MaxSize = Vector2.new(386, 154)})
    local background = panel(card, px(0, 0), UDim2.fromScale(1, 1), "FFFFFF", 18)
    make("UIGradient", background, {
        Color = ColorSequence.new(Color3.fromHex("302644"), Color3.fromHex("151320")),
        Rotation = 122
    })

    local function text(value, x, y, width, size, color)
        return make("TextLabel", card, {
            Position = px(x, y), Size = dim(1, -width, 0, 26),
            BackgroundTransparency = 1, Text = value, TextSize = size,
            TextColor3 = Color3.fromHex(color), Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        })
    end

    -- Three softly pulsing bars keep long network waits visibly active.
    local pulses = {}
    local mark = panel(card, px(24, 23), px(42, 42), "49386B", 13)
    for index, height in ipairs({12, 23, 16}) do
        local bar = panel(mark, dim(0, 13 + (index - 1) * 8, 0.5, 0), px(3, height), "E2D3FF", 4)
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        local pulse = TweenService:Create(bar,
            TweenInfo.new(0.78 + index * 0.11, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            {Size = px(3, 29 - height), BackgroundTransparency = 0.35})
        pulse:Play()
        table.insert(pulses, pulse)
    end
    text("Areum Hub", 80, 20, 98, 20, "FAF8FF")
    local subtitle = text("Starting up", 80, 43, 98, 12, "C0B2DB")
    local status = text("Preparing libraries", 24, 84, 105, 13, "E8E3F7")
    local count = text("", 24, 84, 48, 12, "CFAEFF")
    count.TextXAlignment = Enum.TextXAlignment.Right
    local track = panel(card, px(24, 117), dim(1, -48, 0, 5), "473E59", 4)
    local fill = panel(track, px(0, 0), dim(0, 0, 1, 0), "FFFFFF", 4)
    make("UIGradient", fill, {
        Color = ColorSequence.new(Color3.fromHex("9867EF"), Color3.fromHex("E1C5FF"))
    })

    animate(shade, 0.32, {BackgroundTransparency = 0.42})
    animate(card, 0.36, {GroupTransparency = 0, Position = dim(0.5, 0, 0.5, 0)})

    local splash = {}
    function splash:update(stage, detail, completed, total)
        subtitle.Text = stage
        status.Text = detail
        count.Text = string.format("%d / %d", completed, total)
        animate(fill, 0.25, {Size = dim(completed / total, 0, 1, 0)})
    end

    function splash:finish(success, total)
        if success then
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
        animate(shade, 0.28, {BackgroundTransparency = 1})
        animate(card, 0.26, {GroupTransparency = 1, Position = dim(0.5, 0, 0.5, -8)})
        task.wait(0.29)
        gui:Destroy()
    end
    return splash
end


local Window
local splash = createSplash()
local total = #libraryList * 3 + 5 -- Window, navigation, controls, appearance and shortcuts.
local started = 0
local currentStage = "Preparing startup"

local function stage(section, detail)
    currentStage = detail
    splash:update(section, detail, started, total)
    started += 1
    -- Give the new status time to render before synchronous work begins.
    task.wait(0.13)
end

local function start()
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

        Text = "Version: " .. AreumUI.Version
            .. "\nDeveloper: Areum"
            .. "\nTheme: " .. Window:GetTheme()
            .. "\nStatus: Loaded"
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

            Status.Text = "Version: " .. AreumUI.Version
                .. "\nDeveloper: Areum\nTheme: " .. name .. "\nStatus: Loaded"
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
    splash:finish(false, total)
    error(result, 0)
end

splash:finish(true, total)
Window.ScreenGui.Enabled = true
Window:Open()
print("[AreumUI] Loaded version", result)
