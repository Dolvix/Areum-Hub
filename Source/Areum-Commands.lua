--[[

task.spawn(function()
    local success, err = pcall(function()
        local AreumUI = loadstring(game:HttpGet(UIModuleLink))()
        
        local Window = AreumUI:CreateWindow({
            Title = "Debug Menu",
            Theme = env.CURRENT_THEME,
            ToggleKey = env.UI_TOGGLE_KEY,
            CustomBackground = ConfigManager.Data.CustomAssetURL
        })
        env.AreumUI = Window

        local ToolsTab = Window:CreateTab("Tools", "rbxassetid://8772194322")
        local ConfigTab = Window:CreateTab("Settings", "rbxassetid://18397244060")
        
        -- Tools Tab Components
        ToolsTab:CreateSection("External Tools ://")

        ToolsTab:CreateButton({
            Name = "Test Button A1",
            Callback = function()
                print("[Debug Tool]: Button A1 Pressed")
            end
        })

        ToolsTab:CreateSlider({
            Name = "Test Value Slider A2",
            Min = 1,
            Max = 1234,
            Default = ConfigManager.Data.DebugSliderVal,
            Callback = function(val)
                ConfigManager.Data.DebugSliderVal = val
                ConfigManager:Save()
            end
        })

        ToolsTab:CreateTextBox({
            Name = "Test Input A3",
            Placeholder = "Type code or arguments...",
            Default = ConfigManager.Data.DebugInputText,
            Callback = function(txt)
                ConfigManager.Data.DebugInputText = txt
                ConfigManager:Save()
                print("[Debug Tool Input]: " .. txt)
            end
        })

        ToolsTab:CreateInfoBox({
            Name = "Test Info Display A4",
            Text = ConfigManager.Data.InfoDisplay
        })

        -- Settings Tab Components
        ConfigTab:CreateSection("Theme Customization ://")
        
        ConfigTab:CreateDropdown({
            Name = "Theme Selector",
            Items = {"Violet", "Xmas", "Ocean", "Crimson", "Noise","Sakura","Void"},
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

]]