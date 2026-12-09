-- =========================================================================
-- AREUM HUB LOADER (Pressure Version)
-- =========================================================================
local Lversion = 1.1
print(`[ Loader Version: v{Lversion} | Pressure Loader ]`)

local env = getfenv(0)

if env.AreumHubExecuted == true then
    warn("[Areum Hub] Hub is already running!")
    return
end

local versions = {
    {12411473842,"Lobby"},
    {12552538292,"Basic"}
}

local compatible = false
for _, v in pairs(versions) do
    if game.PlaceId == v[1] then
        compatible = true
        break
    end
end

if not compatible then
    warn("[Areum Hub] This loader is not compatible with this game!")
    return
end

env.AreumHubExecuted = true

local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local HasDrawing = (typeof(Drawing) == "table" and rawget(Drawing, "new") ~= nil) or (typeof(Drawing) == "userdata" or typeof(Drawing) == "function")

-- =========================================================================
-- CONFIGURATION MANAGER (Crash-Proof Mobile JSON Workspace Saving)
-- =========================================================================
local CONFIG_FILE = "AreumHub_Pressure.json"


local ConfigManager = {
    Data = {
        CurrentTheme = "Violet",
        ToggleKey = "LeftControl",
        MobileButton = false,
        FetchVersions = false,

        --# ESP // Entities
        Player_Esp = false,
        Nodes_Esp = false,
        Edentrees_Esp = false,
        WallDwellers_Esp = false,
        Turrets_Esp = false,
        Speakers_Esp = false,
        NoGoods_Esp = false,
        Searchlights_Esp = false,

        --# ESP // Stuff
        Doors_Esp = false,
        Assets_Esp = false,
        Consumables_Esp = false,
        Tricksters_Esp = false,
        Lockers_Esp = false,
        VoidLockers_Esp = false,
        Landmines_Esp = false,
        Tripwires_Esp = false,
        Generators_Esp = false,
        Items_Esp = false,
        Keycards_Esp = false,

        --# Tracers
        Player_Traces = false,
        Nodes_Traces = false,
        Doors_Traces = false,
        Lockers_Traces = false,
        WallDwellers_Traces = false,
        Assets_Traces = false,
        Consumables_Traces = false,
        Items_Traces = false,
        Keycards_Traces = false,

        --# Visuals
        Fullbright = false,
        Esp_Enabled = false,
        Traces_Enabled = false,
        Remove_Painter_Popups = false,
        Remove_Squid_Ink = false,

        --# Player
        Speed_Enabled = false,
        Speed = 16,
        Crouch_Spoof = false,
        Noclip = false,

        --# Main
        Nodes_Notify = false,
        NoGood_Notify = false,

        --# Main // Antis
        Anti_Pandemonium = false,
        Anti_Minigame = false,
        Anti_Tricksters = false,
        Anti_Holes = false,
    }
}

local GameLighting = {
    Brightness = Lighting.Brightness,
    Ambient = Lighting.Ambient,
    GlobalShadows = Lighting.GlobalShadows,
    ClockTime = Lighting.ClockTime,
    Atmopshere = {
        Density = Lighting.Atmosphere.Density,
        Offset = Lighting.Atmosphere.Offset,
    };
}

function ConfigManager:Load()
    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" then
            if isfile(CONFIG_FILE) then
                local success, content = pcall(readfile, CONFIG_FILE)
                if success and type(content) == "string" then
                    local successDecode, decoded = pcall(function()
                        return HttpService:JSONDecode(content)
                    end)
                    if successDecode and type(decoded) == "table" then
                        print("[Areum Hub] Configuration loaded successfully from workspace.")
                        for k, v in pairs(decoded) do
                            ConfigManager.Data[k] = v
                        end
                    end
                end
            end
        end
    end)
end

function ConfigManager:Save()
    pcall(function()
        if type(writefile) == "function" then
            local successEncode, encoded = pcall(function()
                return HttpService:JSONEncode(self.Data)
            end)
            if successEncode and type(encoded) == "string" then
                writefile(CONFIG_FILE, encoded)
            end
        end
    end)
end

ConfigManager:Load()

-- Environment Configuration Defaults (Synced with ConfigManager.Data)
env.SCRIPT_ACTIVE = true
env.UI_TOGGLE_KEY = Enum.KeyCode[ConfigManager.Data.ToggleKey] or Enum.KeyCode.LeftControl
env.STOP_KEY = Enum.KeyCode.F1

env.CURRENT_THEME = ConfigManager.Data.CurrentTheme
env.MOBILE_BUTTON = ConfigManager.Data.MobileButton
env.FETCHVERSIONS = ConfigManager.Data.FetchVersions

--# ESP

--# ESP // Entity
env.PLAYERS_ESP = ConfigManager.Data.Player_Esp
env.NODES_ESP = ConfigManager.Data.Nodes_Esp
env.EDENTREES_ESP = ConfigManager.Data.Edentrees_Esp
env.WALLDWELLERS_ESP = ConfigManager.Data.WallDwellers_Esp
env.TURRETS_ESP = ConfigManager.Data.Turrets_Esp
env.SPEAKERS_ESP = ConfigManager.Data.Speakers_Esp
env.NOGOODS_ESP = ConfigManager.Data.NoGoods_Esp
env.SEARCHLIGHTS_ESP = ConfigManager.Data.Searchlights_Esp

--# ESP // Stuff
env.DOORS_ESP = ConfigManager.Data.Doors_Esp
env.ASSETS_ESP = ConfigManager.Data.Assets_Esp
env.CONSUMABLES_ESP = ConfigManager.Data.Consumables_Esp
env.TRICKSTERS_ESP = ConfigManager.Data.Tricksters_Esp
env.LOCKERS_ESP = ConfigManager.Data.Lockers_Esp
env.VOIDLOCKERS_ESP = ConfigManager.Data.VoidLockers_Esp
env.LANDMINES_ESP = ConfigManager.Data.Landmines_Esp
env.TRIPSWIRES_ESP = ConfigManager.Data.Tripwires_Esp
env.GENERATORS_ESP = ConfigManager.Data.Generators_Esp
env.ITEMS_ESP = ConfigManager.Data.Items_Esp
env.KEYCARDS_ESP = ConfigManager.Data.Keycards_Esp

--# Tracers
env.PLAYERS_TRACES = ConfigManager.Data.Player_Traces
env.NODES_TRACES = ConfigManager.Data.Nodes_Traces
env.DOORS_TRACES = ConfigManager.Data.Doors_Traces
env.LOCKERS_TRACES = ConfigManager.Data.Lockers_Traces
env.WALLDWELLERS_TRACES = ConfigManager.Data.WallDwellers_Traces
env.ASSETS_TRACES = ConfigManager.Data.Assets_Traces
env.CONSUMABLES_TRACES = ConfigManager.Data.Consumables_Traces
env.ITEMS_TRACES = ConfigManager.Data.Items_Traces
env.KEYCARDS_TRACES = ConfigManager.Data.Keycards_Traces

--# Visuals
env.FULLBRIGHT = ConfigManager.Data.Fullbright
env.ESP_ENABLED = ConfigManager.Data.Esp_Enabled
env.TRACES_ENABLED = ConfigManager.Data.Traces_Enabled
env.REMOVE_PAINTER_POPUPS = ConfigManager.Data.Remove_Painter_Popups
env.REMOVE_SQUID_INK = ConfigManager.Data.Remove_Squid_Ink

--# Player
env.SPEED_ENABLED = ConfigManager.Data.Speed_Enabled
env.SPEED = ConfigManager.Data.Speed

env.CROUCH_SPOOF = ConfigManager.Data.Crouch_Spoof
env.NOCLIP = ConfigManager.Data.Noclip

--# Main
env.NODES_NOTIFY = ConfigManager.Data.Nodes_Notify
env.NOGOOD_NOTIFY = ConfigManager.Data.NoGood_Notify

--# Main // Antis
env.ANTI_PANDEMONIUM = ConfigManager.Data.Anti_Pandemonium
env.ANTI_MINIGAME = ConfigManager.Data.Anti_Minigame
env.ANTI_TRICKSTERS = ConfigManager.Data.Anti_Tricksters
env.ANTI_HOLES = ConfigManager.Data.Anti_Holes

local update_shown = false
local useless_local = false

local UIModuleLink = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/main/Areum-UI-Library-V3.lua"
local DataLibraryLink = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/refs/heads/main/Areum-Data-Configs.lua"
local LoaderLink = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/main/Areum-Pressure-Loader.lua"
local LibraryLink = "https://raw.githubusercontent.com/Dolvix/Areum-Hub/main/Areum-Pressure-Loader.lua" 

local mobileButtonGui = nil

local function setupMobileButton(enabled)
    if enabled then
        if mobileButtonGui then return end
        
        local coreGui = nil
        pcall(function() coreGui = game:GetService("CoreGui") end)
        local parentTarget = coreGui or player:WaitForChild("PlayerGui")
        
        local screenGui = Instance.new("ScreenGui")
        screenGui.Name = "AreumHub_MobileButton"
        screenGui.ResetOnSpawn = false
        
        pcall(function()
            if syn and syn.protect_gui then
                syn.protect_gui(screenGui)
                screenGui.Parent = coreGui
            elseif protectgui then
                protectgui(screenGui)
                screenGui.Parent = coreGui
            else
                screenGui.Parent = parentTarget
            end
        end)
        if not screenGui.Parent then
            screenGui.Parent = parentTarget
        end
        
        local btn = Instance.new("ImageButton")
        btn.Name = "ToggleBtn"
        btn.Size = UDim2.new(0, 45, 0, 45)
        btn.Position = UDim2.new(0, 30, 0, 200)
        btn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
        btn.BorderColor3 = Color3.fromRGB(60, 60, 80)
        btn.BorderSizePixel = 1
        btn.Image = "rbxassetid://18397244060"
        btn.ImageColor3 = Color3.fromRGB(255, 255, 255)
        btn.Parent = screenGui
        
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = btn
        
        local dragging, dragInput, dragStart, startPos
        btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = btn.Position
                
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                    end
                end)
            end
        end)
        
        btn.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end)
        
        UserInputService.InputChanged:Connect(function(input)
            if input == dragInput and dragging then
                local delta = input.Position - dragStart
                btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
        
        btn.MouseButton1Click:Connect(function()
            if env.AreumUI then
                pcall(function()
                    env.AreumUI:Toggle()
                end)
            end
        end)
        
        mobileButtonGui = screenGui
    else
        if mobileButtonGui then
            mobileButtonGui:Destroy()
            mobileButtonGui = nil
        end
    end
end

-- UI Loader
task.spawn(function()
    local success, err = pcall(function()
        local AreumUI = loadstring(game:HttpGet(UIModuleLink))()
        
        local Window = AreumUI:CreateWindow({
            Title = "Pressure Loader",
            Theme = env.CURRENT_THEME,
            ToggleKey = env.UI_TOGGLE_KEY,
            CustomBackground = ConfigManager.Data.CustomAssetURL
        })
        env.AreumUI = Window

        local MainTab = Window:CreateTab("Main", "rbxassetid://8772194322")
        local PlayerTab = Window:CreateTab("Player", "rbxassetid://17769995325")
        local VisualsTab = Window:CreateTab("Visuals", "rbxassetid://136474990712998")
        local ToolsTab = Window:CreateTab("Tools", "rbxassetid://7246622296")
        local ConfigTab = Window:CreateTab("Settings", "rbxassetid://18397244060")
        
                --# Main Tab
        MainTab:CreateSection("Notifications ://")

        --# Main Tab
        MainTab:CreateSection("Notifications ://")

        MainTab:CreateToggle({
            Name = "Nodes Notification",
            Default = env.NODES_NOTIFY,
            Callback = function(state)
                env.NODES_NOTIFY = state
                ConfigManager.Data.Nodes_Notify = state
                ConfigManager:Save()
            end
        })

        MainTab:CreateToggle({
            Name = "No Good Notification",
            Default = env.NOGOOD_NOTIFY,
            Callback = function(state)
                env.NOGOOD_NOTIFY = state
                ConfigManager.Data.NoGood_Notify = state
                ConfigManager:Save()
            end
        })

        MainTab:CreateSection("Anti-Toggles ://")

        MainTab:CreateToggle({
            Name = "Anti-Pandemonium",
            Default = env.ANTI_PANDEMONIUM,
            Callback = function(state)
                env.ANTI_PANDEMONIUM = state
                ConfigManager.Data.Anti_Pandemonium = state
                ConfigManager:Save()
            end
        })

        MainTab:CreateToggle({
            Name = "Anti-Minigame",
            Default = env.ANTI_MINIGAME,
            Callback = function(state)
                env.ANTI_MINIGAME = state
                ConfigManager.Data.Anti_Minigame = state
                ConfigManager:Save()
            end
        })

        MainTab:CreateToggle({
            Name = "Anti-Tricksters",
            Default = env.ANTI_TRICKSTERS,
            Callback = function(state)
                env.ANTI_TRICKSTERS = state
                ConfigManager.Data.Anti_Tricksters = state
                ConfigManager:Save()
            end
        })

        MainTab:CreateToggle({
            Name = "Anti-Holes",
            Default = env.ANTI_HOLES,
            Callback = function(state)
                env.ANTI_HOLES = state
                ConfigManager.Data.Anti_Holes = state
                ConfigManager:Save()
            end
        })

        --# Visuals Tab // Entity ESP
        VisualsTab:CreateSection("Entity ESP ://")

        VisualsTab:CreateToggle({
            Name = "Players ESP",
            Default = env.PLAYERS_ESP,
            Callback = function(state)
                env.PLAYERS_ESP = state
                ConfigManager.Data.Player_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Nodes ESP",
            Default = env.NODES_ESP,
            Callback = function(state)
                env.NODES_ESP = state
                ConfigManager.Data.Nodes_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Edentrees ESP",
            Default = env.EDENTREES_ESP,
            Callback = function(state)
                env.EDENTREES_ESP = state
                ConfigManager.Data.Edentrees_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "WallDwellers ESP",
            Default = env.WALLDWELLERS_ESP,
            Callback = function(state)
                env.WALLDWELLERS_ESP = state
                ConfigManager.Data.WallDwellers_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Turrets ESP",
            Default = env.TURRETS_ESP,
            Callback = function(state)
                env.TURRETS_ESP = state
                ConfigManager.Data.Turrets_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Speakers ESP",
            Default = env.SPEAKERS_ESP,
            Callback = function(state)
                env.SPEAKERS_ESP = state
                ConfigManager.Data.Speakers_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "NoGoods ESP",
            Default = env.NOGOODS_ESP,
            Callback = function(state)
                env.NOGOODS_ESP = state
                ConfigManager.Data.NoGoods_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Searchlights ESP",
            Default = env.SEARCHLIGHTS_ESP,
            Callback = function(state)
                env.SEARCHLIGHTS_ESP = state
                ConfigManager.Data.Searchlights_Esp = state
                ConfigManager:Save()
            end
        })

        --# Visuals Tab // Stuff ESP
        VisualsTab:CreateSection("Objects & Stuff ESP ://")

        VisualsTab:CreateToggle({
            Name = "Doors ESP",
            Default = env.DOORS_ESP,
            Callback = function(state)
                env.DOORS_ESP = state
                ConfigManager.Data.Doors_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Assets ESP",
            Default = env.ASSETS_ESP,
            Callback = function(state)
                env.ASSETS_ESP = state
                ConfigManager.Data.Assets_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Consumables ESP",
            Default = env.CONSUMABLES_ESP,
            Callback = function(state)
                env.CONSUMABLES_ESP = state
                ConfigManager.Data.Consumables_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Tricksters ESP",
            Default = env.TRICKSTERS_ESP,
            Callback = function(state)
                env.TRICKSTERS_ESP = state
                ConfigManager.Data.Tricksters_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Lockers ESP",
            Default = env.LOCKERS_ESP,
            Callback = function(state)
                env.LOCKERS_ESP = state
                ConfigManager.Data.Lockers_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Void Lockers ESP",
            Default = env.VOIDLOCKERS_ESP,
            Callback = function(state)
                env.VOIDLOCKERS_ESP = state
                ConfigManager.Data.VoidLockers_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Landmines ESP",
            Default = env.LANDMINES_ESP,
            Callback = function(state)
                env.LANDMINES_ESP = state
                ConfigManager.Data.Landmines_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Tripwires ESP",
            Default = env.TRIPSWIRES_ESP,
            Callback = function(state)
                env.TRIPSWIRES_ESP = state
                ConfigManager.Data.Tripwires_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Generators ESP",
            Default = env.GENERATORS_ESP,
            Callback = function(state)
                env.GENERATORS_ESP = state
                ConfigManager.Data.Generators_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Items ESP",
            Default = env.ITEMS_ESP,
            Callback = function(state)
                env.ITEMS_ESP = state
                ConfigManager.Data.Items_Esp = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Keycards ESP",
            Default = env.KEYCARDS_ESP,
            Callback = function(state)
                env.KEYCARDS_ESP = state
                ConfigManager.Data.Keycards_Esp = state
                ConfigManager:Save()
            end
        })

        --# Visuals Tab // Tracers
        VisualsTab:CreateSection("Tracers ://")

        VisualsTab:CreateToggle({
            Name = "Players Traces",
            Default = env.PLAYERS_TRACES,
            Callback = function(state)
                env.PLAYERS_TRACES = state
                ConfigManager.Data.Player_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Nodes Traces",
            Default = env.NODES_TRACES,
            Callback = function(state)
                env.NODES_TRACES = state
                ConfigManager.Data.Nodes_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Doors Traces",
            Default = env.DOORS_TRACES,
            Callback = function(state)
                env.DOORS_TRACES = state
                ConfigManager.Data.Doors_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Lockers Traces",
            Default = env.LOCKERS_TRACES,
            Callback = function(state)
                env.LOCKERS_TRACES = state
                ConfigManager.Data.Lockers_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "WallDwellers Traces",
            Default = env.WALLDWELLERS_TRACES,
            Callback = function(state)
                env.WALLDWELLERS_TRACES = state
                ConfigManager.Data.WallDwellers_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Assets Traces",
            Default = env.ASSETS_TRACES,
            Callback = function(state)
                env.ASSETS_TRACES = state
                ConfigManager.Data.Assets_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Consumables Traces",
            Default = env.CONSUMABLES_TRACES,
            Callback = function(state)
                env.CONSUMABLES_TRACES = state
                ConfigManager.Data.Consumables_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Items Traces",
            Default = env.ITEMS_TRACES,
            Callback = function(state)
                env.ITEMS_TRACES = state
                ConfigManager.Data.Items_Traces = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Keycards Traces",
            Default = env.KEYCARDS_TRACES,
            Callback = function(state)
                env.KEYCARDS_TRACES = state
                ConfigManager.Data.Keycards_Traces = state
                ConfigManager:Save()
            end
        })

        --# Visuals Tab // General Visuals
        VisualsTab:CreateSection("Visuals General ://")

        VisualsTab:CreateToggle({
            Name = "Fullbright",
            Default = env.FULLBRIGHT,
            Callback = function(state)
                env.FULLBRIGHT = state
                ConfigManager.Data.Fullbright = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "ESP Enabled",
            Default = env.ESP_ENABLED,
            Callback = function(state)
                env.ESP_ENABLED = state
                ConfigManager.Data.Esp_Enabled = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Traces Enabled",
            Default = env.TRACES_ENABLED,
            Callback = function(state)
                env.TRACES_ENABLED = state
                ConfigManager.Data.Traces_Enabled = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Remove Painter Popups",
            Default = env.REMOVE_PAINTER_POPUPS,
            Callback = function(state)
                env.REMOVE_PAINTER_POPUPS = state
                ConfigManager.Data.Remove_Painter_Popups = state
                ConfigManager:Save()
            end
        })

        VisualsTab:CreateToggle({
            Name = "Remove Squid Ink",
            Default = env.REMOVE_SQUID_INK,
            Callback = function(state)
                env.REMOVE_SQUID_INK = state
                ConfigManager.Data.Remove_Squid_Ink = state
                ConfigManager:Save()
            end
        })

        --# Player Tab
        PlayerTab:CreateSection("Character Modifications ://")

        PlayerTab:CreateSlider({
            Name = "Set Speed to",
            Min = 16,
            Max = 59,
            Default = 16,
            Callback = function(value)
                env.SPEED = value
                ConfigManager.Data.Speed = value
                ConfigManager:Save()
            end
        })

        PlayerTab:CreateToggle({
            Name = "Speed Enabled",
            Default = env.SPEED_ENABLED,
            Callback = function(state)
                env.SPEED_ENABLED = state
                ConfigManager.Data.Speed_Enabled = state
                ConfigManager:Save()
            end
        })

        PlayerTab:CreateToggle({
            Name = "Crouch Spoof",
            Default = env.CROUCH_SPOOF,
            Callback = function(state)
                env.CROUCH_SPOOF = state
                ConfigManager.Data.Crouch_Spoof = state
                ConfigManager:Save()
            end
        })

        PlayerTab:CreateToggle({
            Name = "Noclip",
            Default = env.NOCLIP,
            Callback = function(state)
                env.NOCLIP = state
                ConfigManager.Data.Noclip = state
                ConfigManager:Save()
            end
        })

        -- Settings Tab Components
        ConfigTab:CreateSection("Theme Customization ://")
        
        ConfigTab:CreateDropdown({
            Name = "Theme Selector",
            Items = {"Violet", "AreumCoolTheme", "Xmas", "Ocean", "Crimson", "Noise","Sakura","Void"},
            Default = env.CURRENT_THEME,
            Callback = function(selectedTheme)
                env.CURRENT_THEME = selectedTheme
                ConfigManager.Data.CurrentTheme = selectedTheme
                ConfigManager:Save()
                
                if typeof(env.CloseAreumHub) == "function" then
                    env.CloseAreumHub()
                end
                
                task.spawn(function()
                    pcall(function()
                        loadstring(game:HttpGet(LoaderLink))()
                    end)
                end)
            end
        })

        ConfigTab:CreateTextBox({
            Name = "Custom Background URL",
            Placeholder = "rbxassetid://...",
            Default = ConfigManager.Data.CustomAssetURL,
            Callback = function(assetId)
                ConfigManager.Data.CustomAssetURL = assetId
                ConfigManager:Save()

                Window:UpdateBackground(assetId)
            end
        })

        ConfigTab:CreateSection("Mobile Toggles ://")

        ConfigTab:CreateToggle({
            Name = "Mobile Button",
            Default = env.MOBILE_BUTTON,
            Callback = function(state)
                env.MOBILE_BUTTON = state
                ConfigManager.Data.MobileButton = state
                ConfigManager:Save()
                setupMobileButton(state)
            end
        })

        ConfigTab:CreateSection("System Controls ://")

        -- Separate System Button (Red Warning Accent)
        ConfigTab:CreateSystemButton({
            Name = "Kill Loader (F1)",
            Callback = function()
                if typeof(env.CloseAreumHub) == "function" then
                    env.CloseAreumHub()
                end
            end
        })

        if env.MOBILE_BUTTON then
            setupMobileButton(true)
        end

        onupdate = function(newver: string)
            if update_shown then return end

            update_shown = true
            local UpdateTab = Window:CreateTab("Update!", "rbxassetid://4869184613")

            UpdateTab:CreateSection("Update News ://")

            UpdateTab:CreateToggle({
                Name = `New Version Detected | v.{newver}`,
                Default = useless_local,
                Callback = function(state)
                    useless_local = state
                end
            })

            UpdateTab:CreateButton({
                Name = "Load into New Version | v."..newver,
                Callback = function()
                    if typeof(env.CloseAreumHub) == "function" then
                        task.delay(1,function()
                            pcall(function()
                                loadstring(game:HttpGet(LoaderLink))()
                            end)
                        end)
                        env.CloseAreumHub()
                    end
                end
            })
        end
    end)
    
    if not success then
        warn("[Areum Hub] Failed to load UI module: " .. tostring(err))
    end
end)

local ActiveEsps = {}
local ActiveTracers = {}

local DefaultSpeed = 16

local PlayerGui = player:WaitForChild("PlayerGui")

local Map = {
    ["Game"] = workspace.GameplayFolder,
    
}

Map["Characters"] = Map.Game.Characters
Map["Rooms"] = Map.Game.Rooms
Map["DroppedItems"] = Map.Game.DroppedItems

local UIAssets = {
    ["InkUI"] = PlayerGui.InkSplatEffect,
    ["FFE"] = PlayerGui.FreezeFrameEffect,
    ["Main"] = PlayerGui.Main,
}

UIAssets["PopUps"] = UIAssets.Main.Popups
UIAssets["Currency"] = UIAssets.Main.Currency

UIAssets["Money"] = UIAssets.Currency.ZMainCurrency
UIAssets["Batteries"] = UIAssets.Currency.YBattery
UIAssets["Revives"] = UIAssets.Currency.XRevive
UIAssets["Neostyks"] = UIAssets.Currency.WNeostyk

-- Version Sync Loop
task.spawn(function()
    while task.wait(15) do
        if env.FETCHVERSIONS then
            local success, GitHub_Version = pcall(function()
                return loadstring(game:HttpGet(DataLibraryLink))()
            end)
            if success and GitHub_Version and GitHub_Version.Loaders.UAV_StrikeLoader.Lversion ~= Lversion then
                onupdate(GitHub_Version.Loaders.UAV_StrikeLoader.Lversion)
            end
        end
    end
end)

task.spawn(function()
    while task.wait() and env.SCRIPT_ACTIVE do

        if env.FULLBRIGHT then
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
            Lighting.Brightness = 5
            Lighting.GlobalShadows = false
            Lighting.ClockTime = 12

            if Lighting:FindFirstChildWhichIsA("Atmosphere") then
                Lighting.Atmosphere.Density = 0
                Lighting.Atmosphere.Offset = 0
            end

        else
            Lighting.Ambient = GameLighting.Ambient
            Lighting.Brightness = GameLighting.Brightness
            Lighting.GlobalShadows = GameLighting.GlobalShadows
            Lighting.ClockTime = GameLighting.ClockTime

            if Lighting:FindFirstChildWhichIsA("Atmosphere") then
                Lighting.Atmosphere.Density = GameLighting.Atmopshere.Density
                Lighting.Atmosphere.Offset = GameLighting.Atmopshere.Offset
            end
        end
        
        if env.SPEEDMODIFIFICATIONS and env.SCRIPT_ACTIVE then
            local character = player.Character
            if character and character:FindFirstChild("Humanoid") then
                character.Humanoid.WalkSpeed = env.SPEED
            end
        end


    end
end)

local function CreateESP(Size: Vector3, Color: Color3, Name: string, State: any)
    if object:GetAttribute("FinalState") then return end

	local i_name,i_size,i_color,i_distance = init.ItemDescription(key,state)
	
	if object:FindFirstChild("ObjBox") then
		if object:FindFirstChild("ObjBox").Box.UIStroke.Color ~= i_color then
			object:FindFirstChild("ObjBox").Box.UIStroke.Color = i_color
			object:FindFirstChild("ObjBox").ObjName.TextColor3 = i_color
		end
		return object.ObjBox 
	end
	
	local gui_asset = Instance.new("BillboardGui",object)
	gui_asset.Name = "ObjBox"
	gui_asset.ResetOnSpawn = false
	gui_asset.AlwaysOnTop = true
	gui_asset.LightInfluence = 0
	gui_asset.Enabled = true
	gui_asset.Size = i_size

	if i_distance then
		gui_asset.MaxDistance = i_distance
	end

	local box = Instance.new("Frame",gui_asset)
	box.Name = "Box"
	box.BackgroundTransparency = 1
	box.Size = UDim2.new(0.8,0,0.8,0)
	box.Position = UDim2.new(0.1,0,0.1,0)

	local stroke = Instance.new("UIStroke",box)
	stroke.Thickness = 2
	stroke.Color = i_color

	local tag = Instance.new("TextLabel",gui_asset)
	tag.Name = "ObjName"
	tag.Text = i_name
	tag.TextColor3 = i_color
	tag.Size = UDim2.new(0.9, 0,0.1, 0)
	tag.Position = UDim2.new(0.1,0,0,0)
	tag.BackgroundTransparency = 1
	tag.FontFace = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Bold)
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	
	warn(`[ Initialized Visualization for {key} | Name: {i_name} | Size: {i_size} | Color: {i_color} | Distance: {i_distance} ]`)

	if key ~= "Door" and key ~= "HugeDoor" and key ~= "Generator" and key ~= "WallDweller" and key ~= "Player" then
		object:SetAttribute("FinalState",true)
	end

	if key == "WallDweller" then
		UI_Functions.Notify("Warning! Wall Dweller spawned, be cautious!" ,other.UI,other.MessageUI,5)
	end

	return gui_asset
end

-- Cleanup Routine
local function closeScriptRoutine()
    env.SCRIPT_ACTIVE = false
    env.AreumHubExecuted = false
    env.MOBILE_BUTTON = false
    env.FETCHVERSIONS = false

    Lighting.Ambient = GameLighting.Ambient
    Lighting.Brightness = GameLighting.Brightness
    Lighting.GlobalShadows = GameLighting.GlobalShadows
    Lighting.ClockTime = GameLighting.ClockTime

    if Lighting:FindFirstChildWhichIsA("Atmosphere") then
         Lighting.Atmosphere.Density = GameLighting.Atmopshere.Density
         Lighting.Atmosphere.Offset = GameLighting.Atmopshere.Offset
    end

    RunService:Set3dRenderingEnabled(true)

    setupMobileButton(false)
    
    if env.AreumUI then
        pcall(function() env.AreumUI:Destroy() end)
    end
end
env.CloseAreumHub = closeScriptRoutine

-- Termination Keybind Listener (F1)
local stopInputConn
stopInputConn = UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
    if gameProcessedEvent then return end
    if input.KeyCode == env.STOP_KEY then
        closeScriptRoutine()
        if stopInputConn then stopInputConn:Disconnect() end
    end
end)