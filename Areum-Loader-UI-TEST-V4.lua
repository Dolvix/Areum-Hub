--============================================================
-- AREUM UI LIBRARY | EXAMPLE LOADER
--============================================================

local URL = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Areum-UI-Library-V4.lua"

local AreumUI = loadstring(game:HttpGet(URL))()

--============================================================
-- WINDOW
--============================================================

local Window = AreumUI:CreateWindow({
    Title = "Areum Hub",
    Theme = "Violet",

    Size = Vector2.new(700, 460),
    ToggleKey = Enum.KeyCode.LeftControl,

    Animations = true,
    Draggable = true,
    StartOpen = true,

    CustomBackground = "",
    BackgroundTransparency = 0.88,

    MobileButton = {
        Enabled = true,
        MobileOnly = true,
        Draggable = true,

        Text = "A",
        Icon = "",

        Size = 48,
        Radius = 12,

        Position = UDim2.new(0, 15, 0.5, 0)
    }
})

--============================================================
-- TABS
--============================================================

local Home = Window:CreateTab("Home")
local Components = Window:CreateTab("Components")
local Settings = Window:CreateTab("Settings")

--============================================================
-- HOME
--============================================================

Home:CreateSection("Welcome")

Home:CreateInfoBox({
    Name = "Areum Hub",
    Text = "Welcome to Areum UI Library V4. Explore the available components and customize your interface."
})

Home:CreateInfoBox({
    Name = "Library Information",
    Text = "Version: " .. AreumUI.Version .. "\nDeveloper: Areum\nStatus: Loaded"
})

Home:CreateButton({
    Name = "View Components",

    Callback = function()
        Window:SelectTab("Components")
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
        print("Toggle:", Value)
    end
})

Components:CreateButton({
    Name = "Example Button",

    Callback = function()
        print("Button pressed!")
    end
})

Components:CreateTextBox({
    Name = "Example TextBox",
    Placeholder = "Enter something...",
    Default = "",

    Callback = function(Text)
        print("TextBox:", Text)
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
        print("Slider:", Value)
    end
})

local Dropdown = Components:CreateDropdown({
    Name = "Example Dropdown",

    Items = {
        "Option 1",
        "Option 2",
        "Option 3",
        "Option 4",
        "Option 5"
    },

    Default = "Option 1",

    Callback = function(Value)
        print("Dropdown:", Value)
    end
})

Components:CreateSystemButton({
    Name = "Reset Components",

    Callback = function()
        Toggle:Set(false)
        Slider:Set(50)
        Dropdown:Set("Option 1")
    end
})

--============================================================
-- SETTINGS
--============================================================

Settings:CreateSection("Interface")

Settings:CreateToggle({
    Name = "UI Animations",
    Default = true,

    Callback = function(Value)
        Window.Animations = Value
    end
})

Settings:CreateTextBox({
    Name = "Custom Background",
    Placeholder = "Enter Asset ID...",

    Callback = function(Value)
        Window:UpdateBackground(Value)
    end
})

Settings:CreateButton({
    Name = "Reset Background",

    Callback = function()
        Window:UpdateBackground("")
    end
})

Settings:CreateSection("System")

Settings:CreateButton({
    Name = "Hide Interface",

    Callback = function()
        Window:Close()
    end
})

Settings:CreateSystemButton({
    Name = "Destroy Interface",
    Color = Color3.fromRGB(180, 45, 55),

    Callback = function()
        Window:Destroy()
    end
})

--============================================================
-- INITIALIZATION COMPLETE
--============================================================

print("[AreumUI] Successfully loaded V" .. AreumUI.Version)