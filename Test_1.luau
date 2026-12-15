local function doAction(values, clicks)
    if runtime.LocalRole ~= "Murderer" then
        selectionNotice("Murderer required", "You must be the Murderer to use this function.")
        return
    end

    local user = game:GetService("Players").LocalPlayer

    if clicks.kill_player then
        local id = runtime.SelectedUserId
        local player = id and Players:GetPlayerByUserId(id)
        if player and player ~= Players.LocalPlayer then
            task.spawn(function()
                repeat
                    if player.Character and player:GetAttribute("Alive") then
                    if user.Backpack:FindFirstChild("Knife") and user.Character or user.CharacterAdded:Wait() then
                        user.Character.Humanoid:EquipTool(user.Backpack:FindFirstChild("Knife"))
                    end

                    local knife_remote = user.Backpack.Knife.Events.KnifeStabbed or user.Character.Knife.Events.KnifeStabbed

                    if user.Character or user.CharacterAdded:Wait() then
                        player.HumanoidRootPart.CFrame = user.Character.HumanoidRootPart.CFrame * CFrame.new(0, -2, 0)
                        knife_remote:FireServer()
                    end

                    task.wait(0.05)
                end
                until player:GetAttribute("Alive") ~= true
            end)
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
                    repeat
                        if player.Character and player:GetAttribute("Alive") then
                        if user.Backpack:FindFirstChild("Knife") and user.Character or user.CharacterAdded:Wait() then
                            user.Character.Humanoid:EquipTool(user.Backpack:FindFirstChild("Knife"))
                        end

                        local knife_remote = user.Backpack.Knife.Events.KnifeStabbed or user.Character.Knife.Events.KnifeStabbed

                        if user.Character or user.CharacterAdded:Wait() then
                            player.HumanoidRootPart.CFrame = user.Character.HumanoidRootPart.CFrame * CFrame.new(0, -2, 0)
                            knife_remote:FireServer()
                        end

                        task.wait(0.05)
                        end
                    until player:GetAttribute("Alive") ~= true
                end)
            end
        end
    end

    if clicks.kill_everyone then
        local alive_players = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= Players.LocalPlayer and player:GetAttribute("Alive") == true then
                table.insert(alive_players, player)
            end
        end

        if #alive_players == 0 then
            selectionNotice("No alive players found", "No players currently are alive.")
        else
            for _, player in pairs(alive_players) do
                task.spawn(function()
                    repeat
                        if player.Character and player:GetAttribute("Alive") then
                        if user.Backpack:FindFirstChild("Knife") and user.Character or user.CharacterAdded:Wait() then
                            user.Character.Humanoid:EquipTool(user.Backpack:FindFirstChild("Knife"))
                        end

                        local knife_remote = user.Backpack.Knife.Events.KnifeStabbed or user.Character.Knife.Events.KnifeStabbed

                        if user.Character or user.CharacterAdded:Wait() then
                            player.HumanoidRootPart.CFrame = user.Character.HumanoidRootPart.CFrame * CFrame.new(0, -2, 0)
                            knife_remote:FireServer()
                        end

                        task.wait(0.05)
                        end
                    until player:GetAttribute("Alive") ~= true
                end)
            end
        end

    end

end