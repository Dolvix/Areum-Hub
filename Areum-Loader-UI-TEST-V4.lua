--[[
    ============================================================
                       AREUM HUB LOADER
                          Version 4.0.1
    ============================================================
]]

--============================================================
-- LIBRARY LOADER
--============================================================

local LibraryURL = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Areum-UI-Library-V4.lua"

local function LoadLibrary()
    print("[AreumUI] Downloading library...")

    local downloadSuccess, source = pcall(function()
        return game:HttpGet(LibraryURL)
    end)

    if not downloadSuccess then
        error(
            "[AreumUI] Download failed: " .. tostring(source),
            0
        )
    end

    if typeof(source) ~= "string" or source == "" then
        error("[AreumUI] Received empty source.", 0)
    end

    if typeof(loadstring) ~= "function" then
        error("[AreumUI] loadstring is unavailable.", 0)
    end

    local compiled, compileError = loadstring(
        source,
        "AreumUI"
    )

    if not compiled then
        error(
            "[AreumUI] Compilation failed: "
                .. tostring(compileError),
            0
        )
    end

    local executionSuccess, library = pcall(compiled)

    if not executionSuccess then
        error(
            "[AreumUI] Initialization failed: "
                .. tostring(library),
            0
        )
    end

    if typeof(library) ~= "table" then
        error("[AreumUI] Invalid library return value.", 0)
    end

    if typeof(library.CreateWindow) ~= "function" then
        error("[AreumUI] CreateWindow is missing.", 0)
    end

    print(
        "[AreumUI] Loaded version "
            .. tostring(library.Version or "Unknown")
    )

    return library
end

local AreumUI = LoadLibrary()

--============================================================
-- WINDOW CONFIGURATION
--============================================================

local Window = AreumUI:CreateWindow({
    Name = "AreumHub_Universal",

    Title = "Areum Hub",
    Theme = "Violet",

    Size = Vector2.new(700, 460),

    ToggleKey = Enum.KeyCode.LeftControl,

    Animations = true,
    Draggable = true,
    StartOpen = true,

    CustomBackground = "",
    BackgroundTransparency = 0.88,

    DisplayOrder = 9999999,

    MobileButton = {
        Enabled = true,
        MobileOnly = true,

        Draggable = true,

        Text = "A",
        Icon = "",

        Size = 48,
        Radius = 13,

        Position = UDim2.new(0, 15, 0.5, 0)
    }
})

--============================================================
-- TABS
--============================================================

local Home = Window:CreateTab("Home")
local General = Window:CreateTab("General")
local Components = Window:CreateTab("Components")
local Appearance = Window:CreateTab("Appearance")
local Settings = Window:CreateTab("Settings")

--============================================================
-- HOME
--============================================================

Home:CreateSection("Welcome")

Home:CreateInfoBox({
    Name = "Areum Hub",

    Text = "Welcome to Areum UI Library V4. "
        .. "Explore the available components, animations "
        .. "and interface customization options."
})

Home:CreateInfoBox({
    Name = "Library Information",

    Text = "Version: "
        .. tostring(AreumUI.Version)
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
    Name = "Customize Interface",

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

local FeatureEnabled = General:CreateToggle({
    Name = "Enable Feature",
    Default = false,

    Callback = function(Value)
        print("[General] Feature:", Value)
    end
})

local Notifications = General:CreateToggle({
    Name = "Notifications",
    Default = true,

    Callback = function(Value)
        print("[General] Notifications:", Value)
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

General:CreateSection("Actions")

General:CreateButton({
    Name = "Print Current Values",

    Callback = function()
        print("Feature:", FeatureEnabled:Get())
        print("Notifications:", Notifications:Get())
        print("Intensity:", Intensity:Get())
        print("Mode:", Mode:Get())
    end
})

General:CreateSystemButton({
    Name = "Reset General Settings",

    Callback = function()
        FeatureEnabled:Set(false)
        Notifications:Set(true)
        Intensity:Set(50)
        Mode:Set("Default")
    end
})

--============================================================
-- COMPONENTS
--============================================================

Components:CreateSection("Basic Components")

local ExampleToggle = Components:CreateToggle({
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

local ExampleTextBox = Components:CreateTextBox({
    Name = "Example TextBox",

    Placeholder = "Enter text...",
    Default = "",

    EnterOnly = false,

    Callback = function(Text)
        print("[TextBox]", Text)
    end
})

Components:CreateSection("Advanced Components")

local ExampleSlider = Components:CreateSlider({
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

local DecimalSlider = Components:CreateSlider({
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

local ExampleDropdown = Components:CreateDropdown({
    Name = "Example Dropdown",

    Items = {
        "Option 1",
        "Option 2",
        "Option 3",
        "Option 4",
        "Option 5",
        "Option 6",
        "Option 7"
    },

    Default = "Option 1",
    MaxVisible = 4,

    Callback = function(Value)
        print("[Dropdown]", Value)
    end
})

Components:CreateInfoBox({
    Name = "Information",

    Text = "This component automatically adjusts its height "
        .. "depending on the amount of text provided."
})

Components:CreateSection("Component Management")

Components:CreateButton({
    Name = "Toggle Example Switch",

    Callback = function()
        ExampleToggle:Toggle()
    end
})

Components:CreateButton({
    Name = "Refresh Dropdown",

    Callback = function()
        ExampleDropdown:Refresh({
            "Updated Option 1",
            "Updated Option 2",
            "Updated Option 3"
        })
    end
})

Components:CreateButton({
    Name = "Randomize Slider",

    Callback = function()
        ExampleSlider:Set(math.random(0, 100))
    end
})

Components:CreateSystemButton({
    Name = "Reset Components",

    Callback = function()
        ExampleToggle:Set(false)
        ExampleSlider:Set(50)
        DecimalSlider:Set(1.5)

        ExampleTextBox.Text = ""

        ExampleDropdown:Refresh({
            "Option 1",
            "Option 2",
            "Option 3",
            "Option 4",
            "Option 5",
            "Option 6",
            "Option 7"
        })

        ExampleDropdown:Set("Option 1")
    end
})

--============================================================
-- APPEARANCE
--============================================================

Appearance:CreateSection("Window Customization")

Appearance:CreateTextBox({
    Name = "Window Title",

    Placeholder = "Enter title...",
    Default = "Areum Hub",

    Callback = function(Text)
        if Text ~= "" then
            Window:SetTitle(Text)
        end
    end
})

local BackgroundInput = Appearance:CreateTextBox({
    Name = "Background ID",

    Placeholder = "Enter Asset ID...",

    Callback = function(Text)
        Window:UpdateBackground(Text)
    end
})

local BackgroundSlider = Appearance:CreateSlider({
    Name = "Background Transparency",

    Min = 0,
    Max = 100,
    Default = 88,

    Step = 1,
    Suffix = "%",

    Callback = function(Value)
        Window:SetBackgroundTransparency(Value / 100)
    end
})

Appearance:CreateButton({
    Name = "Reset Background",

    Callback = function()
        BackgroundInput.Text = ""

        Window:UpdateBackground("")
        BackgroundSlider:Set(88)
    end
})

Appearance:CreateSection("Animations")

Appearance:CreateToggle({
    Name = "UI Animations",
    Default = true,

    Callback = function(Value)
        Window.Animations = Value
    end
})

Appearance:CreateInfoBox({
    Name = "Available Themes",

    Text = "Violet, Ocean, Crimson, Sakura, Xmas, Noise and Void."
        .. "\nChange the Theme property when creating the window."
})

--============================================================
-- SETTINGS
--============================================================

Settings:CreateSection("Interface")

Settings:CreateToggle({
    Name = "Show Floating Button",

    Default = Window.MobileButton ~= nil,

    Callback = function(Value)
        if Value then
            if Window.MobileButton then
                Window.MobileButton.Visible = true
            else
                Window:CreateMobileButton({
                    Text = "A",

                    Size = 48,
                    Radius = 13,

                    Draggable = true,

                    Position = UDim2.new(0, 15, 0.5, 0)
                })
            end
        elseif Window.MobileButton then
            Window.MobileButton.Visible = false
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

        print("[AreumUI] Toggle key changed:", Value)
    end
})

Settings:CreateSection("System")

Settings:CreateButton({
    Name = "Return to Home",

    Callback = function()
        Window:SelectTab("Home")
    end
})

Settings:CreateButton({
    Name = "Hide Interface",

    Callback = function()
        Window:Close()
    end
})

Settings:CreateSystemButton({
    Name = "Destroy Interface",

    Color = Color3.fromRGB(180, 45, 60),

    Callback = function()
        Window:Destroy()

        print("[AreumUI] Interface destroyed.")
    end
})

--============================================================
-- INITIALIZATION COMPLETE
--============================================================

print("[AreumUI] Interface initialized successfully.")