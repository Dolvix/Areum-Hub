--[[
## This is open-source code script dedicated to make your pressure gameplay much more easier and comfortable.
## Platina Hub does not take any responsibility for any modified non-original code.
## This script is provided as-is, without any warranty or support.
## Updates take around 1-2 days, can be delayed if something big is coming.
## Report bugs to Main Scripter (aka @kipo.dev)
## Thanks for using our script ❤


<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>
<DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS> <DO NOT REDACT SOURCE CODE AS IT CAN CAUSE UNFIXABLE ERRORS>

]]

local client = game.Players.LocalPlayer
local userId = client.UserId

--$Variables -----------------------------------
local game_id = 12552538292 --#Pressure ID
local _version = "v1.5.4"
local _full_version = 1542

local VISUAL_toggle = false
local VISUAL_KEYBIND = Enum.KeyCode.F1

local GUI_toggle = false
local GUI_KEYBIND = Enum.KeyCode.F2

local FULLBRIGHT_toggle = false
local FULLBRIGHT_KEYBIND = Enum.KeyCode.F3

local HIDEPAINTER_toggle = false
local HIDEPAINTER_KEYBIND = Enum.KeyCode.F4

local PANDY_toggle = false
local PANDY_KEYBIND = Enum.KeyCode.F5

local NOFRIENDS_toggle = false
local NOFRIENDS_KEYBIND = Enum.KeyCode.F6

local ENDSESSION_KEYBIND = Enum.KeyCode.Home

--#Debug Stuff

local SESSION_CLOSED = false

--$Assets --------------------------------------

local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local playerGui = client:WaitForChild("PlayerGui")
local TweenService = game:GetService("TweenService")

--#Gui
local ink_splat_screen = playerGui:WaitForChild("InkSplatEffect")
local ink_splat_label = ink_splat_screen:WaitForChild("InkSplatLabel")

local freeze_frame_effect = playerGui:WaitForChild("FreezeFrameEffect")

local main_screen = playerGui:WaitForChild("Main")
local popups = main_screen:WaitForChild("Popups")
local currency = main_screen:WaitForChild("Currency")

local z_main_currency = currency:WaitForChild("ZMainCurrency")
local y_battery = currency:WaitForChild("YBattery")
local x_revive = currency:WaitForChild("XRevive")
local w_neostyk = currency:WaitForChild("WNeostyk")

--#Workspace -----------
local gameplay_folder = workspace:WaitForChild("GameplayFolder")

local characters_folder = gameplay_folder:WaitForChild("Characters")
local dropped_items_folder = gameplay_folder:WaitForChild("DroppedItems")
local rooms_folder = gameplay_folder:WaitForChild("Rooms")

--$Source ---------------------------------------

if game.PlaceId ~= game_id then
	client:Kick("Platina Hub Encountered Fatal Error: [Unsupported Game]")
	SESSION_CLOSED = true
	return
end

x_revive.CurrencyIcon.Image = "rbxassetid://135993629820866"
y_battery.CurrencyIcon.Image = "rbxassetid://135993629820866"
w_neostyk.CurrencyIcon.Image = "rbxassetid://135993629820866"
z_main_currency.CurrencyIcon.Image = "rbxassetid://135993629820866"

local init = {}

function init.InitGUI()
	local screen = Instance.new("ScreenGui")
	screen.Name = "Pressure_Platina_UI"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 1000000004
	screen.Enabled = true
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.ClipToDeviceSafeArea = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui

	--# UI Frame
	local ui = Instance.new("Frame")
	ui.Name = "UI"
	ui.BackgroundTransparency = 0.14
	ui.BackgroundColor3 = Color3.fromRGB(3, 5, 7)
	ui.BorderColor3 = Color3.fromRGB(27, 42, 53)
	ui.BorderSizePixel = 0
	ui.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.Size = UDim2.fromScale(0.183123186, 0.550646961)
	ui.Position = UDim2.fromScale(0.0912026614, 0.316383541)
	ui.ZIndex = 2
	ui.Parent = screen

	local uiGradient = Instance.new("UIGradient")
	uiGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 42, 17)),
		ColorSequenceKeypoint.new(0.38, Color3.fromRGB(2, 7, 9)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(1, 3, 5)),
	})
	uiGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.45, 0.34),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	uiGradient.Parent = ui

	local uiStroke = Instance.new("UIStroke")
	uiStroke.Color = Color3.fromRGB(226, 255, 233)
	uiStroke.Thickness = 1
	uiStroke.Transparency = 0.22
	uiStroke.ZIndex = 1
	uiStroke.Parent = ui

	local uiCorners = {
		{name = "Corner_TL_H", pos = UDim2.fromScale(0.0115978839, 0.0168949664), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_TL_V", pos = UDim2.fromScale(0.0115978839, 0.0168949664), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_TR_H", pos = UDim2.fromScale(0.937978864, 0.0168949664), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_TR_V", pos = UDim2.fromScale(0.982920647, 0.0232305788), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_BL_H", pos = UDim2.fromScale(0.0115978839, 0.976769447), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_BL_V", pos = UDim2.fromScale(0.0115978839, 0.911301434), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_BR_H", pos = UDim2.fromScale(0.939111114, 0.976769447), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_BR_V", pos = UDim2.fromScale(0.984052896, 0.911301434), size = UDim2.fromScale(0.00434920657, 0.071803607)},
	}
	for _, data in ipairs(uiCorners) do
		local corner = Instance.new("Frame")
		corner.Name = data.name
		corner.Position = data.pos
		corner.Size = data.size
		corner.BackgroundColor3 = Color3.fromRGB(236, 255, 244)
		corner.BackgroundTransparency = 0
		corner.BorderSizePixel = 0
		corner.ZIndex = 5
		corner.Parent = ui
	end

	local hubName = Instance.new("TextLabel")
	hubName.Name = "HubName"
	hubName.Text = "Platina Hub"
	hubName.TextColor3 = Color3.new(1, 1, 1)
	hubName.TextScaled = true
	hubName.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	hubName.TextYAlignment = Enum.TextYAlignment.Bottom
	hubName.TextXAlignment = Enum.TextXAlignment.Left
	hubName.BackgroundTransparency = 1
	hubName.BackgroundColor3 = Color3.fromRGB(163, 162, 165)
	hubName.BorderSizePixel = 1
	hubName.BorderColor3 = Color3.fromRGB(27, 42, 53)
	hubName.Position = UDim2.fromScale(0.0480667055, 0.00432159891)
	hubName.Size = UDim2.fromScale(0.468173891, 0.0900000185)
	hubName.ZIndex = 3
	hubName.TextWrapped = true
	hubName.RichText = true
	hubName.TextStrokeTransparency = 1
	hubName.Parent = ui

	local scriptVersion = Instance.new("TextLabel")
	scriptVersion.Name = "ScriptVersion"
	scriptVersion.Text = _version
	scriptVersion.TextColor3 = Color3.new(1, 1, 1)
	scriptVersion.TextTransparency = 0.5
	scriptVersion.TextScaled = true
	scriptVersion.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
	scriptVersion.TextYAlignment = Enum.TextYAlignment.Bottom
	scriptVersion.TextXAlignment = Enum.TextXAlignment.Left
	scriptVersion.BackgroundTransparency = 1
	scriptVersion.BorderSizePixel = 1
	scriptVersion.BorderColor3 = Color3.fromRGB(27, 42, 53)
	scriptVersion.Position = UDim2.fromScale(0.556723356, 0.038135279)
	scriptVersion.Size = UDim2.fromScale(0.424976975, 0.0549077205)
	scriptVersion.ZIndex = 3
	scriptVersion.TextWrapped = true
	scriptVersion.RichText = true
	scriptVersion.TextStrokeTransparency = 1
	scriptVersion.Parent = ui

	local credits = Instance.new("TextLabel")
	credits.Name = "Credits"
	credits.Text = "Made By Kipo"
	credits.TextColor3 = Color3.new(1, 1, 1)
	credits.TextTransparency = 0.6
	credits.TextScaled = true
	credits.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
	credits.TextYAlignment = Enum.TextYAlignment.Bottom
	credits.TextXAlignment = Enum.TextXAlignment.Left
	credits.BackgroundTransparency = 1
	credits.BorderSizePixel = 1
	credits.BorderColor3 = Color3.fromRGB(27, 42, 53)
	credits.Position = UDim2.fromScale(0.455918074, 0.949697733)
	credits.Size = UDim2.fromScale(0.527230918, 0.0503020696)
	credits.ZIndex = 3
	credits.TextWrapped = true
	credits.RichText = true
	credits.TextStrokeTransparency = 1
	credits.Parent = ui

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Size = UDim2.fromScale(0.906000018, 0.00499999989)
	divider.Position = UDim2.fromScale(0.0115978904, 0.0928281546)
	divider.BackgroundColor3 = Color3.fromRGB(235, 255, 240)
	divider.BorderSizePixel = 0
	divider.ZIndex = 3
	divider.Parent = ui

	local funcs = Instance.new("ScrollingFrame")
	funcs.Name = "Funcs"
	funcs.Size = UDim2.fromScale(0.937810659, 0.805619299)
	funcs.Position = UDim2.fromScale(0.015947016, 0.141813353)
	funcs.BackgroundTransparency = 1
	funcs.CanvasSize = UDim2.fromScale(0, 2)
	funcs.ScrollBarThickness = 0
	funcs.ScrollingEnabled = true
	funcs.ClipsDescendants = true
	funcs.ZIndex = 1
	funcs.BorderSizePixel = 0
	funcs.SelectionGroup = true
	funcs.Selectable = true
	funcs.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	funcs.ScrollingDirection = Enum.ScrollingDirection.Y
	funcs.VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Right
	funcs.Parent = ui

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0.01, 0)
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	listLayout.Parent = funcs

	local funcData = {
		{name = "func_1", funcName = "Visual++", funcKey = "[ F1 ]"},
		{name = "func_2", funcName = "Hide UI", funcKey = "[ F2 ]"},
		{name = "func_3", funcName = "Fullbright+", funcKey = "[ F3 ]"},
		{name = "func_4", funcName = "No Pop-Ups", funcKey = "[ F4 ]"},
		{name = "func_5", funcName = "Pandy+", funcKey = "[ F5 ]"},
		{name = "func_6", funcName = "No Friends", funcKey = "[ F6 ]"},
		{name = "func_7", funcName = "Kill script", funcKey = "[ HM ]"},
	}

	local funcCornerH = {
		{pos = UDim2.fromScale(-0.000150128602, 0.00360481418), size = UDim2.fromScale(0.0495807603, 0.0481119156)},
		{pos = UDim2.fromScale(0.94699043, 0.00360481418), size = UDim2.fromScale(0.051161956, 0.0481119156)},
		{pos = UDim2.fromScale(-0.000150352163, 0.94841975), size = UDim2.fromScale(0.0495807938, 0.0488908142)},
		{pos = UDim2.fromScale(0.946990192, 0.94841975), size = UDim2.fromScale(0.0511044785, 0.0488908142)},
	}

	local funcCornerV = {
		{pos = UDim2.fromScale(-0.00015047389, 0.0517167076), size = UDim2.fromScale(0.0143429227, 0.196311295)},
		{pos = UDim2.fromScale(0.984329879, 0.0517167076), size = UDim2.fromScale(0.0143427709, 0.196311295)},
		{pos = UDim2.fromScale(-0.000150257067, 0.750567853), size = UDim2.fromScale(0.0143428175, 0.246742904)},
		{pos = UDim2.fromScale(0.984329879, 0.750567853), size = UDim2.fromScale(0.0143427709, 0.246742904)},
	}

	for _, data in ipairs(funcData) do
		local func = Instance.new("Frame")
		func.Name = data.name
		func.Size = UDim2.fromScale(1, 0.0511064865)
		func.Position = UDim2.fromScale(0.5, 0.0102931159)
		func.AnchorPoint = Vector2.new(0.5, 0.5)
		func.BackgroundTransparency = 1
		func.BackgroundColor3 = Color3.fromRGB(0, 25, 3)
		func.ZIndex = 2
		func.BorderSizePixel = 0
		func.Parent = funcs

		local funcName = Instance.new("TextLabel")
		funcName.Name = "FuncName"
		funcName.Text = data.funcName
		funcName.TextColor3 = Color3.fromRGB(100,100,100)
		funcName.TextScaled = true
		funcName.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
		funcName.TextYAlignment = Enum.TextYAlignment.Bottom
		funcName.TextXAlignment = Enum.TextXAlignment.Left
		funcName.BackgroundTransparency = 1
		funcName.BorderSizePixel = 1
		funcName.BorderColor3 = Color3.fromRGB(27, 42, 53)
		funcName.Position = UDim2.fromScale(0.0494304523, 0.0517169833)
		funcName.Size = UDim2.fromScale(0.59659332, 0.893302202)
		funcName.ZIndex = 3
		funcName.TextWrapped = true
		funcName.RichText = true
		funcName.TextStrokeTransparency = 1
		funcName.Parent = func

		local funcKey = Instance.new("TextLabel")
		funcKey.Name = "FuncKey"
		funcKey.Text = data.funcKey
		funcKey.TextColor3 = Color3.new(1, 1, 1)
		funcKey.TextScaled = true
		funcKey.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
		funcKey.TextYAlignment = Enum.TextYAlignment.Center
		funcKey.TextXAlignment = Enum.TextXAlignment.Center
		funcKey.BackgroundTransparency = 1
		funcKey.BorderSizePixel = 1
		funcKey.BorderColor3 = Color3.fromRGB(27, 42, 53)
		funcKey.Position = UDim2.fromScale(0.681026518, -0.00615686784)
		funcKey.Size = UDim2.fromScale(0.2998555, 0.893301845)
		funcKey.ZIndex = 3
		funcKey.TextWrapped = true
		funcKey.RichText = true
		funcKey.TextStrokeTransparency = 1
		funcKey.Parent = func

		for _, corner in ipairs(funcCornerH) do
			local c = Instance.new("Frame")
			c.Name = "Corner_H"
			c.Position = corner.pos
			c.Size = corner.size
			c.BackgroundColor3 = Color3.fromRGB(236, 255, 244)
			c.BackgroundTransparency = 0
			c.BorderSizePixel = 0
			c.ZIndex = 5
			c.Parent = func
		end

		for _, corner in ipairs(funcCornerV) do
			local c = Instance.new("Frame")
			c.Name = "Corners_V"
			c.Position = corner.pos
			c.Size = corner.size
			c.BackgroundColor3 = Color3.fromRGB(236, 255, 244)
			c.BackgroundTransparency = 0
			c.BorderSizePixel = 0
			c.ZIndex = 5
			c.Parent = func
		end
	end

	--# Message Frame
	local message = Instance.new("Frame")
	message.Name = "Message"
	message.BackgroundTransparency = 0.14
	message.BackgroundColor3 = Color3.fromRGB(3, 5, 7)
	message.BorderColor3 = Color3.fromRGB(27, 42, 53)
	message.BorderSizePixel = 0
	message.AnchorPoint = Vector2.new(0.5, 0.5)
	message.Size = UDim2.fromScale(0.259184092, 0.166282132)
	message.Position = UDim2.fromScale(0.869825542, 0.886416137)
	message.ZIndex = 2
	message.Parent = screen
	message.Visible = false

	local messageGradient = Instance.new("UIGradient")
	messageGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 42, 17)),
		ColorSequenceKeypoint.new(0.38, Color3.fromRGB(2, 7, 9)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(1, 3, 5)),
	})
	messageGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.45, 0.34),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	messageGradient.Parent = message

	local messageStroke = Instance.new("UIStroke")
	messageStroke.Color = Color3.fromRGB(226, 255, 233)
	messageStroke.Thickness = 1
	messageStroke.Transparency = 0.22
	messageStroke.ZIndex = 1
	messageStroke.Parent = message

	local messageCorners = {
		{name = "Corner_TL_H", pos = UDim2.fromScale(0.0115978839, 0.0168949664), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_TL_V", pos = UDim2.fromScale(0.0115978839, 0.0168949664), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_TR_H", pos = UDim2.fromScale(0.937978864, 0.0168949664), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_TR_V", pos = UDim2.fromScale(0.982920651, 0.0168949664), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_BL_H", pos = UDim2.fromScale(0.0115978839, 0.976769447), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_BL_V", pos = UDim2.fromScale(0.0115978839, 0.911301434), size = UDim2.fromScale(0.00434920657, 0.071803607)},
		{name = "Corner_BR_H", pos = UDim2.fromScale(0.939111114, 0.976769447), size = UDim2.fromScale(0.0492910072, 0.00633561239)},
		{name = "Corner_BR_V", pos = UDim2.fromScale(0.984052896, 0.911301434), size = UDim2.fromScale(0.00434920657, 0.071803607)},
	}
	for _, corner in ipairs(messageCorners) do
		local c = Instance.new("Frame")
		c.Name = corner.name
		c.Position = corner.pos
		c.Size = corner.size
		c.BackgroundColor3 = Color3.fromRGB(236, 255, 244)
		c.BackgroundTransparency = 0
		c.BorderSizePixel = 0
		c.ZIndex = 5
		c.Parent = message
	end

	local typeLabel = Instance.new("TextLabel")
	typeLabel.Name = "Type"
	typeLabel.Text = "Notification"
	typeLabel.TextColor3 = Color3.new(1, 1, 1)
	typeLabel.TextScaled = true
	typeLabel.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	typeLabel.TextYAlignment = Enum.TextYAlignment.Bottom
	typeLabel.TextXAlignment = Enum.TextXAlignment.Center
	typeLabel.BackgroundTransparency = 1
	typeLabel.BorderSizePixel = 1
	typeLabel.BorderColor3 = Color3.fromRGB(27, 42, 53)
	typeLabel.Position = UDim2.fromScale(0.0387994088, 0.0232304558)
	typeLabel.Size = UDim2.fromScale(0.944121182, 0.216777608)
	typeLabel.ZIndex = 3
	typeLabel.TextWrapped = true
	typeLabel.RichText = true
	typeLabel.TextStrokeTransparency = 1
	typeLabel.Parent = message

	local warning = Instance.new("TextLabel")
	warning.Name = "Warning"
	warning.Text = "<default-node> has spawned. Quickly, Find place to hide!"
	warning.TextColor3 = Color3.new(1, 1, 1)
	warning.TextScaled = true
	warning.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
	warning.TextYAlignment = Enum.TextYAlignment.Center
	warning.TextXAlignment = Enum.TextXAlignment.Left
	warning.BackgroundTransparency = 1
	warning.BorderSizePixel = 1
	warning.BorderColor3 = Color3.fromRGB(27, 42, 53)
	warning.Position = UDim2.fromScale(0.264302284, 0.249747276)
	warning.Size = UDim2.fromScale(0.705565512, 0.695472658)
	warning.ZIndex = 3
	warning.Visible = false
	warning.TextWrapped = true
	warning.RichText = true
	warning.TextStrokeTransparency = 1
	warning.Parent = message

	local notification = Instance.new("TextLabel")
	notification.Name = "Notification"
	notification.Text = "<text-here>"
	notification.TextColor3 = Color3.new(1, 1, 1)
	notification.TextScaled = true
	notification.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
	notification.TextYAlignment = Enum.TextYAlignment.Bottom
	notification.TextXAlignment = Enum.TextXAlignment.Center
	notification.BackgroundTransparency = 1
	notification.BorderSizePixel = 1
	notification.BorderColor3 = Color3.fromRGB(27, 42, 53)
	notification.Position = UDim2.fromScale(0.0486667827, 0.249747276)
	notification.Size = UDim2.fromScale(0.92120111, 0.695472658)
	notification.ZIndex = 3
	notification.TextWrapped = true
	notification.RichText = true
	notification.TextStrokeTransparency = 1
	notification.Parent = message

	local nodeIcon = Instance.new("ImageLabel")
	nodeIcon.Name = "NodeIcon"
	nodeIcon.Image = "rbxassetid://99207315574595"
	nodeIcon.Size = UDim2.fromScale(0.209457368, 0.66155386)
	nodeIcon.Position = UDim2.fromScale(0.0363104604, 0.308514774)
	nodeIcon.Visible = false
	nodeIcon.BackgroundTransparency = 1
	nodeIcon.ZIndex = 1
	nodeIcon.BorderSizePixel = 0
	nodeIcon.Parent = message

	local messageDivider = Instance.new("Frame")
	messageDivider.Name = "Divider"
	messageDivider.Size = UDim2.fromScale(0.906000018, 0.00999999978)
	messageDivider.Position = UDim2.fromScale(0.0486667827, 0.239747047)
	messageDivider.BackgroundColor3 = Color3.fromRGB(235, 255, 240)
	messageDivider.BorderSizePixel = 0
	messageDivider.ZIndex = 3
	messageDivider.Parent = message

	return screen,message,funcs
end;

local descriptions = {
------# Drawers Stuff ------------------------------------------
	["Asset"] = {
		Color = Color3.fromRGB(255, 135, 37);
		Size = UDim2.fromScale(1.55,1.55);
		Distance = 250
	};
	
	["Item"] = {
		Size = UDim2.fromScale(2.5,2.5);
		Colors = {
			["SmallMedkit"] = Color3.fromRGB(0, 227, 0);
			["Medkit"] = Color3.fromRGB(0, 227, 0);
			["BigMedkit"] = Color3.fromRGB(0, 227, 0);

			["SmallFlashlight"] = Color3.fromRGB(255, 249, 84);
			["Flashlight"] = Color3.fromRGB(255, 249, 84);
			["BigFlashlight"] = Color3.fromRGB(255, 249, 84);

			["SmallLantern"] = Color3.fromRGB(170, 123, 65);
			["Lantern"] = Color3.fromRGB(170, 123, 65);
			["BigLantern"] = Color3.fromRGB(170, 123, 65);

			["SmallBeaconGun"] = Color3.fromRGB(235, 162, 72);
			["BeaconGun"] = Color3.fromRGB(235, 162, 72);
			["BigBeaconGun"] = Color3.fromRGB(235, 162, 72);

			["SmallCodeBreacher"] = Color3.fromRGB(170, 0, 0);
			["CodeBreacher"] = Color3.fromRGB(170, 0, 0);
			["BigCodeBreacher"] = Color3.fromRGB(170, 0, 0);

			["SmallSPRINT"] = Color3.fromRGB(0, 170, 255);
			["SPRINT"] = Color3.fromRGB(0, 170, 255);
			["BigSPRINT"] = Color3.fromRGB(0, 170, 255);

			["SmallHealthBoost"] = Color3.fromRGB(255, 88, 88);
			["HealthBoost"] = Color3.fromRGB(255, 88, 88);
			["BigHealthBoost"] = Color3.fromRGB(255, 88, 88);

			["SmallBook"] = Color3.fromRGB(85, 0, 0);
			["Book"] = Color3.fromRGB(85, 0, 0);
			["BigBook"] = Color3.fromRGB(85, 0, 0);

			["SmallDwellerPiece"] = Color3.fromRGB(148, 126, 16);
			["DwellerPiece"] = Color3.fromRGB(148, 126, 16);
			["BigDwellerPiece"] = Color3.fromRGB(148, 126, 16);

			["SmallDefib"] = Color3.fromRGB(85, 0, 255);
			["Defib"] = Color3.fromRGB(85, 0, 255);
			["BigDefib"] = Color3.fromRGB(85, 0, 255);

			["SmallSebScanner"] = Color3.fromRGB(85, 170, 127);
			["SebScanner"] = Color3.fromRGB(85, 170, 127);
			["BigSebScanner"] = Color3.fromRGB(85, 170, 127);

			["SmallFlashBeacon"] = Color3.fromRGB(255, 255, 0);
			["FlashBeacon"] = Color3.fromRGB(255, 255, 0);
			["BigFlashBeacon"] = Color3.fromRGB(255, 255, 0);

			["SmallGummylight"] = Color3.fromRGB(0, 255, 127);
			["Gummylight"] = Color3.fromRGB(0, 255, 127);
			["BigGummylight"] = Color3.fromRGB(0, 255, 127);

			["SmallBlacklight"] = Color3.fromRGB(85, 0, 127);
			["Blacklight"] = Color3.fromRGB(85, 0, 127);
			["BigBlacklight"] = Color3.fromRGB(85, 0, 127);

			["SmallWindupLight"] = Color3.fromRGB(170, 136, 0);
			["WindupLight"] = Color3.fromRGB(170, 136, 0);
			["BigWindupLight"] = Color3.fromRGB(170, 136, 0);

			["SmallSplorglight"] = Color3.fromRGB(85, 170, 255);
			["Splorglight"] = Color3.fromRGB(85, 170, 255);
			["BigSplorglight"] = Color3.fromRGB(85, 170, 255);

			["SmallToyRemote"] = Color3.fromRGB(255, 93, 131);
			["ToyRemote"] = Color3.fromRGB(255, 93, 131);
			["BigToyRemote"] = Color3.fromRGB(255, 93, 131);

			["SmallBlueToyRemote"] = Color3.fromRGB(0, 26, 255);
			["BlueToyRemote"] = Color3.fromRGB(0, 26, 255);
			["BigBlueToyRemote"] = Color3.fromRGB(0, 26, 255);

			["SmallDecoder"] = Color3.fromRGB(85, 85, 0);
			["Decoder"] = Color3.fromRGB(85, 85, 0);
			["BigDecoder"] = Color3.fromRGB(85, 85, 0);

			["SmallBL1"] = Color3.fromRGB(255, 170, 0);
			["BL1"] = Color3.fromRGB(255, 170, 0);
			["BigBL1"] = Color3.fromRGB(255, 170, 0);
		},

		TrueName = {
			["SmallMedkit"] = "Medkit";
			["Medkit"] = "Medkit";
			["BigMedkit"] = "Medkit";

			["SmallFlashlight"] = "Flashlight";
			["Flashlight"] = "Flashlight";
			["BigFlashlight"] = "Flashlight";

			["SmallLantern"] = "Lantern";
			["Lantern"] = "Lantern";
			["BigLantern"] = "Lantern";

			["SmallBeaconGun"] = "Beacon Gun";
			["BeaconGun"] = "Beacon Gun";
			["BigBeaconGun"] = "Beacon Gun";

			["SmallCodeBreacher"] = "Code Breacher";
			["CodeBreacher"] = "Code Breacher";
			["BigCodeBreacher"] = "Code Breacher";

			["SmallSPRINT"] = "SPR-INT";
			["SPRINT"] = "SPR-INT";
			["BigSPRINT"] = "SPR-INT";

			["SmallHealthBoost"] = "Health Boost";
			["HealthBoost"] = "Health Boost";
			["BigHealthBoost"] = "Health Boost";

			["SmallBook"] = "Necrobloxicon";
			["Book"] = "Necrobloxicon";
			["BigBook"] = "Necrobloxicon";

			["SmallDwellerPiece"] = "Dweller Chunk";
			["DwellerPiece"] = "Dweller Chunk";
			["BigDwellerPiece"] = "Dweller Chunk";

			["SmallDefib"] = "Defibrillator";
			["Defib"] = "Defibrillator";
			["BigDefib"] = "Defibrillator";

			["SmallSebScanner"] = "Seb Scanner";
			["SebScanner"] = "Seb Scanner";
			["BigSebScanner"] = "Seb Scanner";

			["SmallFlashBeacon"] = "Flash Beacon";
			["FlashBeacon"] = "Flash Beacon";
			["BigFlashBeacon"] = "Flash Beacon";

			["SmallGummylight"] = "Gummylight";
			["Gummylight"] = "Gummylight";
			["BigGummylight"] = "Gummylight";

			["SmallBlacklight"] = "Blacklight";
			["Blacklight"] = "Blacklight";
			["BigBlacklight"] = "Blacklight";

			["SmallWindupLight"] = "Windup Light";
			["WindupLight"] = "Windup Light";
			["BigWindupLight"] = "Windup Light";

			["SmallSplorglight"] = "Splorglight";
			["Splorglight"] = "Splorglight";
			["BigSplorglight"] = "Splorglight";

			["SmallToyRemote"] = "Toy Remote";
			["ToyRemote"] = "Toy Remote";
			["BigToyRemote"] = "Toy Remote";

			["SmallBlueToyRemote"] = "Blue Toy Remote";
			["BlueToyRemote"] = "Blue Toy Remote";
			["BigBlueToyRemote"] = "Blue Toy Remote";

			["SmallDecoder"] = "Decoder";
			["Decoder"] = "Decoder";
			["BigDecoder"] = "Decoder";

			["SmallBL1"] = "BL1";
			["BL1"] = "BL1";
			["BigBL1"] = "BL1";
		}
	};
	
	["Refiller"] = {
		Size = UDim2.fromScale(1,1);
		Distance = 250;
		Colors = {
			["Battery"] = Color3.fromRGB(122, 59, 14);
			["Neostyk"] = Color3.fromRGB(111, 255, 176);
		};
	};
	
	["Key"] = {
		Color = Color3.fromRGB(255, 255, 255);
		Size = UDim2.fromScale(2,2);
	};
	
	["SubKey"] = {
		Color = Color3.fromRGB(85, 85, 255);
		Size = UDim2.fromScale(1.8,1.8);
	};
	
	["DrawerMine"] = {
		Color = Color3.fromRGB(255, 0, 0);
		Size = UDim2.fromScale(2,2);
		Distance = 250
	};
	
------# Room Stuff ------------------------------------------
	["Door"] = {
		Size = UDim2.fromScale(7.5,11);
		Colors = {
			["Locked"] = Color3.fromRGB(0, 37, 53);
			["Open"] = Color3.fromRGB(188, 232, 255);
			["Closed"] = Color3.fromRGB(0, 170, 255);
		};
	};
	
	["HugeDoor"] = {
		Size = UDim2.fromScale(40,35);
		Colors = {
			["Locked"] = Color3.fromRGB(0, 37, 53);
			["Open"] = Color3.fromRGB(188, 232, 255);
			["Closed"] = Color3.fromRGB(0, 170, 255);
		};
	};
	
	["FakeDoor"] = {
		Size = UDim2.fromScale(7.5,11);
		Color = Color3.fromRGB(255, 49, 52);
	};
	
	["Landmine"] = {
		Size = UDim2.fromScale(2.3,2.3);
		Color = Color3.fromRGB(239, 0, 0);
		Distance = 150
	};
	
	["Tripwire"] = {
		Size = UDim2.fromScale(2.3,2.3);
		Color = Color3.fromRGB(181, 181, 181);
		Distance = 125
	};
	
	["Turret"] = {
		Size = UDim2.fromScale(6,6);
		Color = Color3.fromRGB(170, 255, 255);
		Distance = 250
	};
	
	["TurretControls"] = {
		Size = UDim2.fromScale(7,7);
		Color = Color3.fromRGB(62, 255, 117);
		Distance = 250
	};
	
	["Locker"] = {
		Size = UDim2.fromScale(7,13);
		Color = Color3.fromRGB(170, 255, 127);
		Distance = 150
	};
	
	["VoidLocker"] = {
		Size = UDim2.fromScale(7,13);
		Color = Color3.fromRGB(170, 0, 255);
		Distance = 100
	};
	
	["Speaker"] = {
		Size = UDim2.fromScale(35,35);
		Color = Color3.fromRGB(0, 85, 0);
		Distance = 500
	};
	
	["Generator"] = {
		Size = UDim2.fromScale(4,5);
		Colors = {
			["Broken"] = Color3.fromRGB(255, 42, 0);
			["Fixed"] = Color3.fromRGB(85, 255, 127);
		};
	};
	
------# Entity Stuff ------------------------------------------
	
	["Node"] = {
		Size = UDim2.fromScale(15,15);
		Colors = {
			["Angler"] = Color3.fromRGB(91, 172, 189);
			["Pinkie"] = Color3.fromRGB(216, 0, 162);
			["Blitz"] = Color3.fromRGB(65, 121, 173);
			["Chainsmoker"] = Color3.fromRGB(0, 114, 0);
			["Froger"] = Color3.fromRGB(184, 184, 1);
			["A60"] = Color3.fromRGB(170, 0, 0);
			["A200"] = Color3.fromRGB(211, 211, 211);
			["Bleach"] = Color3.fromRGB(204, 204, 204);
			["Mirage"] = Color3.fromRGB(255, 255, 255);
			["Pipsqueak"] = Color3.fromRGB(170, 40, 0);
			["Pandemonium"] = Color3.fromRGB(170, 40, 0);
			["Harbinger"] = Color3.fromRGB(0, 0, 0);
			["Anglemonium"] = Color3.fromRGB(170, 40, 0);
			["Frogermonium"] = Color3.fromRGB(170, 40, 0);
			["Pinkimonium"] = Color3.fromRGB(170, 40, 0);
			["Blitzemonium"] = Color3.fromRGB(170, 40, 0);
			["Pandesmoker"] = Color3.fromRGB(170, 40, 0);
			
		};
	};
	
	["NoGood"] = {
		Size = UDim2.fromScale(6.5,10);
		Color = Color3.fromRGB(255, 255, 255);
		Distance = 350
	};
	
	["EdenTree"] = {
		Size = UDim2.fromScale(4,10);
		Color = Color3.fromRGB(223, 223, 223);
		Distance = 100
	};
	
	["WallDweller"] = {
		Size = UDim2.fromScale(6.5,8);
		Colors = {
			["Active"] = Color3.fromRGB(255, 170, 0);
			["Scared"] = Color3.fromRGB(113, 75, 0);
			["Dead"] = Color3.fromRGB(231, 208, 117);
		};
	};
	
	["CementShoes"] = {
		Size = UDim2.fromScale(4.5,11);
		Color = Color3.fromRGB(120, 120, 120);
	};
	
	["Searchlights"] = {
		Size = UDim2.fromScale(150,50);
		Color = Color3.fromRGB(255, 85, 0);
	};
	
------# Other Stuff ------------------------------------------
	
	["Player"] = {
		Size = UDim2.fromScale(4,6);
		Colors = {
			["Alive"] = Color3.fromRGB(170, 93, 208);
			["Dead"] = Color3.fromRGB(81, 31, 79);
		};
	};
	
}

function init.ConvertRidgeNodes(key)
	if key == "RidgeAngler" then
		return "Angler"
	elseif key == "RidgePinkie" then
		return "Pinkie"
	elseif key == "RidgeBlitz" then
		return "Blitz"
	elseif key == "RidgeFroger" then
		return "Froger"
	elseif key == "RidgePipsqueak" then
		return "Pipsqueak"
	end
	
	return key
end

function init.ItemDescription(key,_key)
	local data = {}
	
	_key = init.ConvertRidgeNodes(_key)
	
	data.name = key
	data.size = descriptions[key].Size

	if descriptions[key].Distance then
		data.distance = descriptions[key].Distance
	else
		data.distance = nil
	end
	
	if _key and key ~= "Asset" then
		if descriptions[key].Colors[_key] then
			data.color = descriptions[key].Colors[_key]
		else
			warn(`[Could Not Match Color to Given Type! Requested Type: {_key}. Reseted to Default Color.]`)
			data.color = Color3.fromRGB(255, 255, 255)
		end
	else
		data.color = descriptions[key].Color
	end

	if key == "Asset" then
		data.name = `{_key}$`
	elseif key == "Node" then
		data.name = _key
	elseif key == "Item" then
		if descriptions[key].TrueName[_key] then
			data.name = descriptions[key].TrueName[_key]
		else
			warn(`[Could Not Match Name to Given Type! Requested Type: {_key}. Reseted to Model Name.]`)
			data.name = _key
		end
	end
	
	return data.name,data.size,data.color,data.distance
end

local nodes = {
	"Angler",
	"RidgeAngler",
	"Froger",
	"Pinkie",
	"Blitz",
	"Chainsmoker",
	"A60",
	"A200",
	"Bleach",
	"Mirage",

	"RidgeAngler",
	"RidgePinkie",
	"RidgeBlitz",
	"RidgeFroger",

	"Pipsqueak",
	"RidgePipsqueak",
}

local icons = {
	["Angler"] = "rbxassetid://88547589693897",
	["Froger"] = "rbxassetid://18641049287",
	["Pinkie"] = "rbxassetid://18640400761",
	["Blitz"] = "rbxassetid://15850194731",
	["RidgeAngler"] = "rbxassetid://88547589693897",
	["RidgeFroger"] = "rbxassetid://18641049287",
	["RidgePinkie"] = "rbxassetid://18640400761",
	["RidgeBlitz"] = "rbxassetid://15850194731",
	["Chainsmoker"] = "rbxassetid://18219378617",
	["A60"] = "rbxassetid://16095836980",
	["A200"] = "rbxassetid://12843303526",
	["Bleach"] = "rbxassetid://394719559",
	["Mirage"] = "rbxassetid://78164975814880",
	["Pandemonium"] = "rbxassetid://16044390951",
	["Anglemonium"] = "rbxassetid://16044390951",
	["Frogermonium"] = "rbxassetid://16044390951",
	["Pinkimonium"] = "rbxassetid://16044390951",
	["Blitzemonium"] = "rbxassetid://16044390951",
	["Pipsqueak"] = "rbxassetid://88119697926222",
	["Harbinger"] = "rbxassetid://15824088072",
	["Pandesmoker"] = "rbxassetid://16044390951",

}

local pands = {
	"Pandemonium",
	"Anglemonium",
	"Frogermonium",
	"Pinkimonium",
	"Pandesmoker",
	"Blitzemonium",
	"Harbinger"
}

local DEBOUNCED_NODE = {}

local UI_Functions = {
	["NodeWarning"] = function(key,screen,ui,time)
		if table.find(DEBOUNCED_NODE,key) then return end
		table.insert(DEBOUNCED_NODE,key)
		
		if screen:FindFirstChild("Message_Active") then
			screen:FindFirstChild("Message_Active"):Destroy()
		end
		
		local message = ui:Clone()
		message.Name = "Message_Active"
		message.Parent = screen
		
		message.Visible = true
		message.Position = UDim2.fromScale(1.2, 0.886416137)
		
		message.Notification.Visible = false
		message.Warning.Visible = true
		message.NodeIcon.Visible = true
		
		message.Type.Text = "Warning"
		message.Warning.Text = `{key} has spawned! Quickly, Find a place to hide!`
		message.NodeIcon.Image = icons[key]
		
		TweenService:Create(message,TweenInfo.new(0.4,Enum.EasingStyle.Cubic,Enum.EasingDirection.InOut),{Position = UDim2.fromScale(0.869825542, 0.886416137)}):Play()
		
		local proceed = true
		
		task.spawn(function()
			while proceed do
				message.Type.TextColor3 = Color3.fromRGB(255, 200, 0)
				message.Warning.TextColor3 = Color3.fromRGB(255, 200, 0)
				message.UIStroke.Color = Color3.fromRGB(255, 200, 0)
				message.Divider.BackgroundColor3 = Color3.fromRGB(255, 200, 0)

				message.Corner_BL_H.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_BL_V.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_BR_H.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_BR_V.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_TL_H.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_TL_V.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_TR_H.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				message.Corner_TR_V.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
				
				task.wait(0.5)
				
				message.Type.TextColor3 = Color3.fromRGB(255, 50, 0)
				message.Warning.TextColor3 = Color3.fromRGB(255, 50, 0)
				message.UIStroke.Color = Color3.fromRGB(255, 50, 0)
				message.Divider.BackgroundColor3 = Color3.fromRGB(255, 50, 0)

				message.Corner_BL_H.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_BL_V.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_BR_H.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_BR_V.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_TL_H.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_TL_V.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_TR_H.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				message.Corner_TR_V.BackgroundColor3 = Color3.fromRGB(255, 50, 0)
				
				task.wait(0.5)
			end
		end)

		local alert = Instance.new("Sound",game:GetService("SoundService"))
		alert.Volume = 1
		alert.RollOffMaxDistance = 9999999
		alert.RollOffMinDistance = 9999999
		alert.Looped = false
		alert.SoundId = "rbxassetid://129478418290516"
		alert:Play()
		
		task.delay(5,function() alert:Destroy() end)
		
		task.wait(time)
		
		proceed = false
		message:Destroy()

	end,
	
	["PandemoniumWarning"] = function(key,screen,ui,time)
		if table.find(DEBOUNCED_NODE,key) then return end
		table.insert(DEBOUNCED_NODE,key)

		if screen:FindFirstChild("Message_Active") then
			screen:FindFirstChild("Message_Active"):Destroy()
		end

		local message = ui:Clone()
		message.Name = "Message_Active"
		message.Parent = screen

		message.Visible = true
		message.Position = UDim2.fromScale(1.2, 0.886416137)

		message.Notification.Visible = false
		message.Warning.Visible = true
		message.NodeIcon.Visible = true

		message.Type.Text = "MINIGAMES INCOMING"
		message.Warning.Text = `{key} has spawned! Quickly, Find a place to hide or get ready for minigames!`
		message.NodeIcon.Image = icons[key]
		
		if key == "Harbinger" then
			message.Type.Text = "GGs"
			message.Warning.Text = `{key} has spawned! You're cooked bro.`
		end

		TweenService:Create(message,TweenInfo.new(0.4,Enum.EasingStyle.Cubic,Enum.EasingDirection.InOut),{Position = UDim2.fromScale(0.869825542, 0.886416137)}):Play()

		local proceed = true

		task.spawn(function()
			while proceed do
				message.Type.TextColor3 = Color3.fromRGB(255, 85, 0)
				message.Warning.TextColor3 = Color3.fromRGB(255, 85, 0)
				message.UIStroke.Color = Color3.fromRGB(255, 85, 0)
				message.Divider.BackgroundColor3 = Color3.fromRGB(255, 85, 0)

				message.Corner_BL_H.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_BL_V.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_BR_H.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_BR_V.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_TL_H.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_TL_V.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_TR_H.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
				message.Corner_TR_V.BackgroundColor3 = Color3.fromRGB(255, 85, 0)

				task.wait(0.25)

				message.Type.TextColor3 = Color3.fromRGB(255, 0, 0)
				message.Warning.TextColor3 = Color3.fromRGB(255, 0, 0)
				message.UIStroke.Color = Color3.fromRGB(255, 0, 0)
				message.Divider.BackgroundColor3 = Color3.fromRGB(255, 0, 0)

				message.Corner_BL_H.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_BL_V.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_BR_H.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_BR_V.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_TL_H.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_TL_V.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_TR_H.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				message.Corner_TR_V.BackgroundColor3 = Color3.fromRGB(255, 0, 0)

				task.wait(0.5)
			end
		end)

		local alert = Instance.new("Sound",game:GetService("SoundService"))
		alert.Volume = 1.5
		alert.RollOffMaxDistance = 9999999
		alert.RollOffMinDistance = 9999999
		alert.Looped = false
		alert.SoundId = "rbxassetid://129478418290516"
		alert:Play()

		task.delay(5,function() alert:Destroy() end)

		task.wait(time)

		proceed = false
		message:Destroy()

	end,
	
	["Notify"] = function(text,screen,ui,time)

		if screen:FindFirstChild("Message_Active") then
			screen:FindFirstChild("Message_Active"):Destroy()
		end

		local message = ui:Clone()
		message.Name = "Message_Active"
		message.Parent = screen

		message.Visible = true
		message.Position = UDim2.fromScale(1.2, 0.886416137)

		message.Notification.Visible = true
		message.Warning.Visible = false
		message.NodeIcon.Visible = false

		message.Type.Text = "Notification"
		message.Notification.Text = text

		TweenService:Create(message,TweenInfo.new(1,Enum.EasingStyle.Cubic,Enum.EasingDirection.InOut),{Position = UDim2.fromScale(0.869825542, 0.886416137)}):Play()

		local alert = Instance.new("Sound",game:GetService("SoundService"))
		alert.Volume = 1
		alert.RollOffMaxDistance = 9999999
		alert.RollOffMinDistance = 9999999
		alert.Looped = false
		alert.SoundId = "rbxassetid://17208361335"
		alert:Play()

		task.delay(5,function() alert:Destroy() end)

		task.wait(time)

		message:Destroy()

	end,
}

function init.State(object,mtype)
	if mtype == "Door" then
		if object.OpenValue.Value == true then
			return "Open"
		elseif object.OpenValue.Value == false then
			if object:FindFirstChild("Lock") then
				return "Locked"
			else
				return "Closed"
			end
		end
	elseif mtype == "Items" then
		return object.Name
	elseif mtype == "HugeDoor" then
		
	elseif mtype == "Generator" then
		if object.Fixed.Value == 0 then
			return "Broken"
		elseif object.Fixed.Value == 100 then
			return "Fixed"
		end
	elseif mtype == "Nodes" then
		return object.Name
	elseif mtype == "WallDweller" then
		if object.Parent:GetAttribute("Active") == true or object.Parent:GetAttribute("State") == "Idle" then
			if object.Parent:GetAttribute("Speed") == 55 then
				return "Scared"
			end
			return "Active"
		end
	elseif mtype == "Players" then
		
	end
end

function init.Visualize(object,key,state,other)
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

function init.InitVisual(UI,MessageUI)
	task.spawn(function()
		while task.wait(0.5) do
			if VISUAL_toggle then
				
				
				--$ Nodes Check ------------------------------------------------
				for _, node in pairs(workspace:GetChildren()) do
					if node:IsA("BasePart") or node:IsA("Part") then
						if table.find(nodes,node.Name) then
							init.Visualize(node,"Node",init.ConvertRidgeNodes(node.Name))
							task.spawn(function()
								UI_Functions.NodeWarning(node.Name,UI,MessageUI,10)
							end)
							node.Destroying:Once(function()
								table.remove(DEBOUNCED_NODE,table.find(DEBOUNCED_NODE,init.ConvertRidgeNodes(node.Name)))
							end)
							for indx, v in pairs(node:GetChildren()) do
								if v:IsA("Beam") then
									v.Texture = "rbxassetid://116929888275139"
								end
							end
						elseif table.find(pands,node.Name) then
							init.Visualize(node,"Node",init.ConvertRidgeNodes(node.Name))

							node.Destroying:Once(function()
								table.remove(DEBOUNCED_NODE,table.find(DEBOUNCED_NODE,init.ConvertRidgeNodes(node.Name)))
							end)

							if PANDY_toggle then
								task.spawn(function()
									UI_Functions.PandemoniumWarning(node.Name,UI,MessageUI,11)
								end)

								for indx, v in pairs(node:GetChildren()) do
									if v:IsA("Beam") then
										v.Texture = "rbxassetid://126419557361847"
									end
								end
							else
								task.spawn(function()
									UI_Functions.NodeWarning(node.Name,UI,MessageUI,11)
								end)
							end
						end
					end

					if node.Name == "NoGood" then
						UI_Functions.Notify("Warning! No-Good is in the next room. Wait 3 Seconds before coming in!",UI,MessageUI,4)
						init.Visualize(node.Root,"NoGood",nil)

						node.Destroying:Once(function()
							table.remove(DEBOUNCED_NODE,table.find(DEBOUNCED_NODE,"NoGood"))
						end)

					end
				end
				
				--$ Room Check ------------------------------------------------

				for _, room in pairs(rooms_folder:GetChildren()) do
					task.spawn(function()
						for _x, obj_1 in pairs(room:GetChildren()) do
							task.spawn(function()
								
								--# Locker ----------------------------------------------------------
								if obj_1.Name == "Locker" then
									init.Visualize(obj_1.Root,"Locker",nil)
									
								end
								
								--# Eden Tree ----------------------------------------------------------
								if obj_1:FindFirstChild("TreeBranches") then
									init.Visualize(obj_1.RootPart,"EdenTree",nil)
								end
								
								--# Interactables Folder ----------------------------------------------------------

								if obj_1.Name == "Interactables" then
									for ____x, obj_2 in pairs(obj_1:GetChildren()) do
										if obj_2:IsA("Part") then
											if obj_2:FindFirstChild("Turret") then
												init.Visualize(obj_2:FindFirstChild("Turret").Root,"Turret",nil)
											end
											if obj_2:FindFirstChild("Eyefestation") then
												obj_2:FindFirstChild("Eyefestation").Active.Value = false
											end
										end
										if obj_2.Name == "Searchlights" then
											init.Visualize(obj_2.HRP,"Searchlights",nil)
										end
										if obj_2.Name == "Generator" or obj_2.Name == "PresetGenerator" then
											init.Visualize(obj_2.ProxyPart,"Generator",init.State(obj_2,"Generator"))
										end
										if obj_2.Name == "TurretControls" then
											init.Visualize(obj_2.Part,"TurretControls",nil)
										end
									end
								end
								
								--# Tripwire ----------------------------------------------------------

								if obj_1.Name == "Tripwire" then
									init.Visualize(obj_1.ProxyPart,"Tripwire",nil)
								end
								
								--# Speaker ----------------------------------------------------------

								if obj_1.Name == "Speaker" then
									init.Visualize(obj_1.Part1,"Speaker",nil)
								end
								
								--# Dweller check ----------------------------------------------------------

								for ___x, dweller in pairs(gameplay_folder.Monsters:GetChildren()) do
									if dweller and dweller:FindFirstChild("DwellerModel") then
										init.Visualize(dweller:FindFirstChild("DwellerModel").HumanoidRootPart,"WallDweller",init.State(dweller:FindFirstChild("DwellerModel"),"WallDweller"),{UI = UI,MessageUI = MessageUI})
									end
								end

								--# Searchlights ----------------------------------------------------------
								if obj_1.Name == "Searchlights" then
									init.Visualize(obj_1.HRP,"Searchlights",nil)
								end
								
								--# Door ----------------------------------------------------------

								if obj_1.Name == "Entrances" then
									if obj_1:FindFirstChild("DoubleDoor") or obj_1:FindFirstChild("DoubleDoorSewer") then
										for __x, door in pairs(obj_1:FindFirstChildWhichIsA("Model"):GetChildren()) do
											if door.Name == "NormalDoor" then
												init.Visualize(door.Root,"Door",init.State(door,"Door"))
											end
										end
									elseif obj_1:FindFirstChild("BigDoor") then
										init.Visualize(obj_1.BigDoor.Root,"HugeDoor",init.State(obj_1.BigDoor,"Door"))
									else
										init.Visualize(obj_1.NormalDoor.Root,"Door",init.State(obj_1.NormalDoor,"Door"))
									end

								end
								--# Dropped Items ----------------------------------------------------------

								for ___x, item in pairs(dropped_items_folder:GetChildren()) do
									if item:IsA("Model") then
										local asset_temp = item
										if asset_temp:GetAttribute("InteractionType") == "ItemBase" then
											init.Visualize(asset_temp.ProxyPart,"Item",asset_temp.Name)
										end
									end
								end

								--# VoidLocker ----------------------------------------------------------

								if obj_1.Name == "MonsterLocker" then
									init.Visualize(obj_1.Void.Void,"VoidLocker",nil)
								end
								
								--# Fake Door ----------------------------------------------------------
								if obj_1.Name == "TricksterRoom" or obj_1.Name == "ModifierTricksterRoom" then
									init.Visualize(obj_1.Interactables.Trickster.TricksterDoor.Root,"FakeDoor",nil)
								end
								
								--# Landmine ----------------------------------------------------------
								if obj_1.Name == "Landmine" then
									init.Visualize(obj_1.Main,"Landmine",nil)
								end
								
								--# Drawer Objects ----------------------------------------------------------
								if obj_1:IsA("Model") and obj_1:FindFirstChild("SpawnLocations") then
									for _2, obj_spawn in pairs(obj_1:FindFirstChild("SpawnLocations"):GetChildren()) do
										if obj_spawn:FindFirstChildWhichIsA("Model") then
											local asset_temp = obj_spawn:FindFirstChildWhichIsA("Model")
											if asset_temp:GetAttribute("InteractionType") == "CurrencyBase" then
												print(`[ Trying to Visualize Asset | Name: {asset_temp.Name} | Amount: {asset_temp:GetAttribute("Amount")} ]`)
												init.Visualize(asset_temp.ProxyPart,"Asset",asset_temp:GetAttribute("Amount"))
											elseif asset_temp:GetAttribute("InteractionType") == "ItemBase" then
												init.Visualize(asset_temp.ProxyPart,"Item",asset_temp.Name)
											elseif asset_temp:GetAttribute("InteractionType") == "KeyCard" or asset_temp:GetAttribute("InteractionType") == "PasswordPaper" then
												init.Visualize(asset_temp.ProxyPart,"Key",nil)
											elseif asset_temp:GetAttribute("InteractionType") == "InnerKeyCard" then
												init.Visualize(asset_temp.ProxyPart,"SubKey",nil)
											elseif asset_temp:GetAttribute("InteractionType") == "Battery" then
												init.Visualize(asset_temp.ProxyPart,"Refiller","Battery")
											elseif asset_temp:GetAttribute("InteractionType") == "NeoStykPickup" then
												init.Visualize(asset_temp.ProxyPart,"Refiller","Neostyk")
											end
										end
									end
								elseif obj_1:IsA("Model") and obj_1:FindFirstChild("Interactables") then
									for ____x, obj_2 in pairs(obj_1:FindFirstChild("Interactables"):GetChildren()) do
										if obj_2:IsA("Part") then
											if obj_2:FindFirstChild("Eyefestation") then
												obj_2:FindFirstChild("Eyefestation").Active.Value = false
											end
										end
										if obj_2.Name == "TurretControls" then
											init.Visualize(obj_2.Part,'TurretControls',nil)
										end
									end
								end
							end)
						end
					end)
				end
			end
			
			if NOFRIENDS_toggle then
				for _g, gui in pairs(playerGui:GetChildren()) do
					if gui.Name == "Pixel" then
						gui.Enabled = false
					end
				end
			end

			popups.Visible = not HIDEPAINTER_toggle

		end
	end)
end;

function init.GetState(boolean)
	if boolean then return "[ENABLED]"
	else return "[DISABLED]"
	end
end

function init.Fullbright()
	if FULLBRIGHT_toggle then return end
	FULLBRIGHT_toggle = true

	Lighting.Brightness = 1
	Lighting.Ambient = Color3.fromRGB(255,255,255)
	Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
	Lighting.GlobalShadows = false
	Lighting.ClockTime = 0
	Lighting.ColorShift_Top = Color3.fromRGB(255,255,255)
	Lighting.ColorShift_Bottom = Color3.fromRGB(255,255,255)
	Lighting:IsA("ParticleEmitter")
	Lighting:FindFirstChildWhichIsA("Atmosphere").Density = 0

	playerGui.Visor.Visor.Visible = false
	playerGui.EdentreeStatic.Enabled = false
	freeze_frame_effect.Enabled = false
	playerGui.Main.Water.BackgroundTransparency = 1
	ink_splat_label.Visible = false

	if client.Character then
		local hrp = client.Character.HumanoidRootPart
		if hrp:FindFirstChild("FogParticle") then
			for _z, z in pairs(hrp:FindFirstChild("FogParticle"):GetDescendants()) do
				if z:IsA("ParticleEmitter") then
					z.Enabled = false
				end
			end
		end
	end

	Lighting.ChildAdded:Connect(function(child)
		if child.Name == "BLEACH_WARNING" then
			child.Enabled = false
		end
	end)	

	task.spawn(function()
		while task.wait(0.25) do
			if client.Character then
				local hrp = client.Character.HumanoidRootPart
				if hrp:FindFirstChild("FogParticle") then
					for _z, z in pairs(hrp:FindFirstChild("FogParticle"):GetDescendants()) do
						if z:IsA("ParticleEmitter") then
							z.Enabled = false
						end
					end
				end
			end

			playerGui.Visor.Visor.Visible = false
			playerGui.EdentreeStatic.Enabled = false
			freeze_frame_effect.Enabled = false
			playerGui.Main.Water.BackgroundTransparency = 1
			ink_splat_label.Visible = false

			Lighting.Brightness = 1
			Lighting.Ambient = Color3.fromRGB(255,255,255)
			Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
			Lighting.GlobalShadows = false
			Lighting.ClockTime = 0
			Lighting.ColorShift_Top = Color3.fromRGB(255,255,255)
			Lighting.ColorShift_Bottom = Color3.fromRGB(255,255,255)
			Lighting:FindFirstChildWhichIsA("Atmosphere").Density = 0
		end
	end)
end

function init.ColorValue(value)
	if value then return Color3.fromRGB(255, 255, 255) else return Color3.fromRGB(100,100,100) end
end

--$Connections-End ----------------------------------------------------------------------------------

local UI,MessageUI,Functions = init.InitGUI()
init.InitVisual(UI,MessageUI)

playerGui.ChildAdded:Connect(function(child)
	if child.Name == "Pixel" then
		child.Enabled = not NOFRIENDS_toggle
	end
end)

--[[
local funcData = {
		{name = "func_1", funcName = "Visual++", funcKey = "[ F1 ]"},
		{name = "func_2", funcName = "Hide UI", funcKey = "[ F2 ]"},
		{name = "func_3", funcName = "Fullbright+", funcKey = "[ F3 ]"},
		{name = "func_4", funcName = "No Pop-Ups", funcKey = "[ F4 ]"},
		{name = "func_5", funcName = "Pandy+", funcKey = "[ F5 ]"},
		{name = "func_6", funcName = "No Friends", funcKey = "[ F6 ]"},
		{name = "func_7", funcName = "Kill script", funcKey = "[ HM ]"},
	}

]]

UserInputService.InputBegan:Connect(function(key,processed)
	if processed or SESSION_CLOSED then return end

	if key.KeyCode == VISUAL_KEYBIND then
		VISUAL_toggle = not VISUAL_toggle
		Functions.func_1.FuncName.TextColor3 = init.ColorValue(VISUAL_toggle)
	elseif key.KeyCode == GUI_KEYBIND then
		GUI_toggle = not GUI_toggle
		UI.Enabled = not GUI_toggle
		Functions.func_2.FuncName.TextColor3 = init.ColorValue(GUI_toggle)
	elseif key.KeyCode == FULLBRIGHT_KEYBIND then
		init.Fullbright()
		Functions.func_3.FuncName.TextColor3 = init.ColorValue(FULLBRIGHT_toggle)
	elseif key.KeyCode == HIDEPAINTER_KEYBIND then
		HIDEPAINTER_toggle = not HIDEPAINTER_toggle
		Functions.func_4.FuncName.TextColor3 = init.ColorValue(HIDEPAINTER_toggle)
	elseif key.KeyCode == PANDY_KEYBIND then
		PANDY_toggle = not PANDY_toggle
		Functions.func_5.FuncName.TextColor3 = init.ColorValue(PANDY_toggle)
	elseif key.KeyCode == NOFRIENDS_KEYBIND then
		NOFRIENDS_toggle = not NOFRIENDS_toggle
		Functions.func_6.FuncName.TextColor3 = init.ColorValue(NOFRIENDS_toggle)
	elseif key.KeyCode == ENDSESSION_KEYBIND then
		VISUAL_toggle = false
		GUI_toggle = false
		HIDEPAINTER_toggle = false
		PANDY_toggle = false
		NOFRIENDS_toggle = false
		SESSION_CLOSED = true

		UI:Destroy()
	end

end)
