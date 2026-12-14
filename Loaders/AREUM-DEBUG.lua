-- Areum UI | GitHub example
-- Publish Libraries/AREUM-GUI-LIBRARY-V403.lua before using this loader.
-- Run AREUM-STANDALONE.lua instead to use the embedded copy.

local LibraryURL = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Libraries/AREUM-GUI-LIBRARY-V403.lua"

local function fail(message)
    error("[AreumUI] " .. message .. "\nSource: " .. LibraryURL, 0)
end

local function loadLibrary()
    if type(loadstring) ~= "function" then
        fail("This environment does not support loadstring. Use AREUM-STANDALONE.lua.")
    end

    local downloaded, source = pcall(function()
        return game:HttpGet(LibraryURL)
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

    -- Reject the demo loader itself and stale files before running them.
    if not source:match("function%s+[%w_]+%s*:%s*CreateWindow%s*%(") then
        fail("This download is not the Areum UI module. Check the Libraries folder on GitHub.")
    end

    local chunk, syntaxError = loadstring(source, "@AREUM-GUI-LIBRARY-V403.lua")
    if not chunk then
        fail("Compilation failed: " .. tostring(syntaxError))
    end

    local success, library = pcall(chunk)
    if not success then
        fail("Library initialization failed: " .. tostring(library))
    end

    if type(library) ~= "table" then
        fail("Module returned " .. typeof(library) .. ". Check the final return statement in the published file.")
    end

    if type(library.CreateWindow) ~= "function" then
        fail("The returned table has no CreateWindow method.")
    end

    if library.Version ~= "4.1.0" then
        fail("Expected library version 4.1.0, received " .. tostring(library.Version) .. ".")
    end

    return library
end

local AreumUI = loadLibrary()

--============================================================
-- WINDOW
--============================================================

local Window = AreumUI:CreateWindow({
    Name = "AreumHub_Universal",

    Title = "Areum Hub",
    Theme = "Violet",

    Size = Vector2.new(720, 470),

    ToggleKey = Enum.KeyCode.LeftControl,

    Animations = true,
    Draggable = true,
    StartOpen = true,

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

local Home = Window:CreateTab("Home", "Home")
local General = Window:CreateTab("General", "Grid")
local Components = Window:CreateTab("Components", "Code")
local Appearance = Window:CreateTab("Appearance", "Sun")
local Themes = Window:CreateTab("Themes", "Diamond")
local Settings = Window:CreateTab("Settings", "Settings")

--============================================================
-- HOME
--============================================================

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
        .. "\nTheme: Violet"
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

Appearance:CreateSection("Customization")

Appearance:CreateTextBox({
    Name = "Window Title",

    Default = "Areum Hub",
    Placeholder = "Enter title...",

    Callback = function(Text)
        if Text ~= "" then
            Window:SetTitle(Text)
        end
    end
})

local backgroundChoice
local Background = Appearance:CreateTextBox({
    Name = "Background ID",

    Placeholder = "Enter asset ID...",

    Callback = function(Text)
        Window:UpdateBackground(Text)
        backgroundChoice:Set(Window.CustomBackground == "" and "Follow theme" or "Custom", true)
    end
})

local Transparency = Appearance:CreateSlider({
    Name = "Background Transparency",

    Min = 0,
    Max = 100,
    Default = 65,

    Step = 1,
    Suffix = "%",

    Callback = function(Value)
        Window:SetBackgroundTransparency(Value / 100)
    end
})

Appearance:CreateButton({
    Name = "Reset Background",

    Callback = function()
        Background.Text = ""

        Window:UpdateBackground("")
        backgroundChoice:Set("Follow theme", true)
        Transparency:Set(65)
    end
})

Appearance:CreateSection("Animations")

Appearance:CreateToggle({
    Name = "Smooth Animations",

    Default = true,

    Callback = function(Value)
        Window:SetAnimations(Value)
    end
})

Appearance:CreateSection("Navigation icons")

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

-- THEME AND BACKGROUND PRESETS

Themes:CreateSection("Theme")
local names = Window:GetThemes()
local presets = table.clone(names)
table.insert(presets, 1, "Follow theme")
table.insert(presets, "Custom")

backgroundChoice = Themes:CreateDropdown({
    Name = "Artwork",
    Items = presets,
    Default = "Follow theme",
    Callback = function(value)
        if value == "Custom" then
            Window:SelectTab("Appearance")
            Background:CaptureFocus()
            return
        end
        Background.Text = ""
        if value == "Follow theme" then
            Window:ResetBackground()
        else
            Window:SetBackgroundPreset(value)
        end
    end
})

local function applyTheme(name)
    Window:SetTheme(name)
    Status.Text = "Version: " .. AreumUI.Version
        .. "\nDeveloper: Areum\nTheme: " .. name .. "\nStatus: Loaded"
end

local selector = Themes:CreateDropdown({
    Name = "Interface",
    Items = names,
    Default = Window:GetTheme(),
    Callback = applyTheme
})

Themes:CreateToggle({
    Name = "Snowfall on Xmas",
    Default = true,
    Callback = function(value)
        Window:SetSnowEnabled(value)
    end
})

Themes:CreateSection("Color presets")
for _, name in ipairs(names) do
    Themes:CreateSystemButton({
        Name = name,
        Color = AreumUI.Themes[name].Accent,
        Callback = function()
            selector:Set(name, true)
            applyTheme(name)
        end
    })
end

--============================================================
-- SETTINGS
--============================================================

Settings:CreateSection("Interface")

local floating
floating = Settings:CreateToggle({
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

--============================================================
-- COMPLETE
--============================================================

print("[AreumUI] Successfully initialized.")
print("[AreumUI] Version:", AreumUI.Version)