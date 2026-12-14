--[[
    ==========================================================
                       AREUM UI LIBRARY
                         Version 4.0.2
    ==========================================================

    Developer: Areum
    Language: Luau
]]

--============================================================
-- INITIALIZATION
--============================================================

local AreumUI = {}
AreumUI.Version = "4.0.2"

local Window = {}
Window.__index = Window

local Tab = {}
Tab.__index = Tab

local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local RGB = Color3.fromRGB
local Offset = UDim2.fromOffset
local Scale = UDim2.fromScale

local WHITE = RGB(248, 248, 252)
local MUTED = RGB(185, 185, 199)

local FONT = Enum.Font.GothamMedium
local BOLD = Enum.Font.GothamBold

--============================================================
-- THEMES
--============================================================

local Themes = {
    Violet = {
        Background = RGB(23, 19, 34),
        Gradient = RGB(15, 13, 23),
        Sidebar = RGB(28, 24, 39),
        Row = RGB(39, 34, 52),
        Hover = RGB(52, 44, 71),
        Stroke = RGB(72, 60, 94),
        Accent = RGB(160, 105, 255),
        Image = "rbxassetid://14731252126"
    },

    Ocean = {
        Background = RGB(19, 30, 45),
        Gradient = RGB(12, 19, 30),
        Sidebar = RGB(23, 36, 52),
        Row = RGB(31, 47, 67),
        Hover = RGB(40, 62, 88),
        Stroke = RGB(55, 80, 110),
        Accent = RGB(80, 175, 255),
        Image = "rbxassetid://9544622638"
    },

    Crimson = {
        Background = RGB(39, 20, 24),
        Gradient = RGB(23, 13, 16),
        Sidebar = RGB(45, 23, 28),
        Row = RGB(58, 31, 36),
        Hover = RGB(78, 40, 47),
        Stroke = RGB(105, 53, 61),
        Accent = RGB(255, 92, 102),
        Image = "rbxassetid://92523071261344"
    },

    Void = {
        Background = RGB(21, 21, 23),
        Gradient = RGB(10, 10, 12),
        Sidebar = RGB(25, 25, 28),
        Row = RGB(37, 37, 41),
        Hover = RGB(48, 48, 54),
        Stroke = RGB(68, 68, 76),
        Accent = RGB(235, 235, 245),
        Image = "rbxassetid://128985227018816"
    },

    Sakura = {
        Background = RGB(47, 26, 42),
        Gradient = RGB(28, 16, 25),
        Sidebar = RGB(53, 30, 48),
        Row = RGB(68, 39, 60),
        Hover = RGB(88, 52, 79),
        Stroke = RGB(112, 66, 99),
        Accent = RGB(255, 157, 218),
        Image = "rbxassetid://17070917034"
    },

    Noise = {
        Background = RGB(48, 48, 52),
        Gradient = RGB(24, 24, 27),
        Sidebar = RGB(40, 40, 44),
        Row = RGB(57, 57, 62),
        Hover = RGB(72, 72, 78),
        Stroke = RGB(92, 92, 100),
        Accent = RGB(220, 220, 230),
        Image = "rbxassetid://79071105946443"
    },

    Xmas = {
        Background = RGB(20, 39, 29),
        Gradient = RGB(12, 24, 18),
        Sidebar = RGB(26, 44, 34),
        Row = RGB(34, 57, 44),
        Hover = RGB(46, 74, 58),
        Stroke = RGB(63, 94, 76),
        Accent = RGB(104, 230, 143),
        Image = "rbxassetid://15769220526"
    }
}

for _, theme in pairs(Themes) do
    theme.TextMuted = MUTED
    theme.BackgroundImage = theme.Image

    theme.BackgroundGradient = {
        theme.Background,
        theme.Gradient
    }
end

AreumUI.Themes = Themes

--============================================================
-- ANIMATIONS
--============================================================

local Motion = {
    Fast = TweenInfo.new(
        0.14,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out
    ),

    Normal = TweenInfo.new(
        0.22,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    ),

    Smooth = TweenInfo.new(
        0.32,
        Enum.EasingStyle.Quint,
        Enum.EasingDirection.Out
    ),

    Open = TweenInfo.new(
        0.38,
        Enum.EasingStyle.Quint,
        Enum.EasingDirection.Out
    ),

    Close = TweenInfo.new(
        0.18,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.In
    )
}

--============================================================
-- UTILITIES
--============================================================

local function New(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties or {}) do
        object[key] = value
    end

    object.Parent = parent

    return object
end

local function Corner(parent, radius)
    return New("UICorner", {
        CornerRadius = UDim.new(0, radius or 8)
    }, parent)
end

local function Stroke(parent, color, transparency)
    return New("UIStroke", {
        Color = color,
        Transparency = transparency or 0.5,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, parent)
end

local function Padding(parent, horizontal, vertical)
    return New("UIPadding", {
        PaddingLeft = UDim.new(0, horizontal),
        PaddingRight = UDim.new(0, horizontal),
        PaddingTop = UDim.new(0, vertical),
        PaddingBottom = UDim.new(0, vertical)
    }, parent)
end

local function Layout(parent, spacing)
    return New("UIListLayout", {
        Padding = UDim.new(0, spacing or 8),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, parent)
end

local function Label(parent, text, size, position, color)
    return New("TextLabel", {
        BackgroundTransparency = 1,

        Text = tostring(text or ""),
        TextColor3 = color or WHITE,
        TextTransparency = 0,

        TextSize = 14,
        Font = FONT,

        Size = size,
        Position = position,

        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,

        ZIndex = 5
    }, parent)
end

local function Button(parent, properties)
    properties = properties or {}

    properties.AutoButtonColor = false
    properties.BorderSizePixel = 0

    properties.Text = properties.Text or ""
    properties.TextColor3 = properties.TextColor3 or WHITE
    properties.TextTransparency = 0
    properties.TextSize = properties.TextSize or 14

    properties.Font = properties.Font or FONT
    properties.ZIndex = properties.ZIndex or 4

    return New("TextButton", properties, parent)
end

local function Asset(value)
    if value == nil then
        return ""
    end

    local text = tostring(value):gsub("%s+", "")

    if text:match("^rbxasset://") then
        return text
    end

    local id = text:match("^%d+$")
        or text:match("^rbxassetid://(%d+)$")
        or text:match("[?&]id=(%d+)")
        or text:match("/library/(%d+)")
        or text:match("/asset/(%d+)")
        or text:match("/catalog/(%d+)")

    return id and "rbxassetid://" .. id or ""
end

local function Callback(callback, ...)
    if typeof(callback) ~= "function" then
        return
    end

    task.spawn(function(...)
        local success, message = pcall(callback, ...)

        if not success then
            warn("[AreumUI] Callback error:", message)
        end
    end, ...)
end

local function Pointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function GetParent()
    local success, result = pcall(function()
        if typeof(gethui) == "function" then
            return gethui()
        end
    end)

    if success and typeof(result) == "Instance" then
        return result
    end

    return CoreGui
end

--============================================================
-- TWEEN CONTROLLER
--============================================================

local function CancelTween(window, object, channel)
    local registry = window.Tweens[object]

    if not registry then
        return
    end

    local previous = registry[channel]

    if previous then
        registry[channel] = nil

        previous:Cancel()
        previous:Destroy()
    end
end

local function Tween(window, object, info, properties, channel, finished)
    if window.Destroyed or not object then
        return
    end

    channel = channel or "Default"

    CancelTween(window, object, channel)

    if not window.Animations then
        for property, value in pairs(properties) do
            object[property] = value
        end

        if finished then
            finished()
        end

        return
    end

    local registry = window.Tweens[object]

    if not registry then
        registry = {}
        window.Tweens[object] = registry
    end

    local tween = TS:Create(object, info, properties)

    registry[channel] = tween

    tween.Completed:Once(function(state)
        if registry[channel] ~= tween then
            return
        end

        registry[channel] = nil
        tween:Destroy()

        if state == Enum.PlaybackState.Completed
            and not window.Destroyed
            and finished then

            finished()
        end
    end)

    tween:Play()

    return tween
end

--============================================================
-- BUTTON EFFECTS
--============================================================

local function Hover(window, button, normal, highlighted)
    local hovered = false

    button.MouseEnter:Connect(function()
        hovered = true

        Tween(window, button, Motion.Fast, {
            BackgroundColor3 = highlighted
        }, "Hover")
    end)

    button.MouseLeave:Connect(function()
        hovered = false

        Tween(window, button, Motion.Fast, {
            BackgroundColor3 = normal
        }, "Hover")
    end)

    button.InputBegan:Connect(function(input)
        if Pointer(input) then
            Tween(window, button, Motion.Fast, {
                BackgroundColor3 = highlighted:Lerp(WHITE, 0.12)
            }, "Hover")
        end
    end)

    button.InputEnded:Connect(function(input)
        if Pointer(input) then
            if input.UserInputType == Enum.UserInputType.Touch then
                hovered = false
            end

            Tween(window, button, Motion.Fast, {
                BackgroundColor3 = hovered and highlighted or normal
            }, "Hover")
        end
    end)
end

--============================================================
-- INPUT MANAGEMENT
--============================================================

function Window:_Connect(signal, callback)
    local connection = signal:Connect(callback)

    table.insert(self.Connections, connection)

    return connection
end

function Window:_BeginPointer(input, update, finish)
    if self.ActivePointer or self.Destroyed then
        return false
    end

    self.ActivePointer = {
        Input = input,
        Update = update,
        Finish = finish
    }

    return true
end

function Window:_EndPointer()
    local active = self.ActivePointer

    self.ActivePointer = nil

    if active and active.Finish then
        active.Finish()
    end
end

function Window:_SetupInput()
    self:_Connect(UIS.InputChanged, function(input)
        local active = self.ActivePointer

        if not active then
            return
        end

        if active.Input.UserInputType == Enum.UserInputType.Touch then
            if input ~= active.Input then
                return
            end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end

        active.Update(input)
    end)

    self:_Connect(UIS.InputEnded, function(input)
        local active = self.ActivePointer

        if not active then
            return
        end

        if input == active.Input then
            self:_EndPointer()

        elseif active.Input.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1 then

            self:_EndPointer()
        end
    end)

    self:_Connect(UIS.WindowFocusReleased, function()
        self:_EndPointer()
    end)

    self:_Connect(UIS.InputBegan, function(input, processed)
        if processed or UIS:GetFocusedTextBox() then
            return
        end

        if self.ToggleKey
            and input.UserInputType == Enum.UserInputType.Keyboard
            and input.KeyCode == self.ToggleKey then

            self:Toggle()
        end
    end)
end

--============================================================
-- WINDOW CONTROLS
--============================================================

function Window:SetVisible(value)
    if self.Destroyed then
        return
    end

    value = not not value

    if self.IsOpen == value then
        return
    end

    self.IsOpen = value
    self:_EndPointer()

    if self.MobileButton then
        self.MobileButton.Text = value
            and self.MobileOpenText
            or self.MobileClosedText
    end

    if value then
        self.MainFrame.Visible = true

        Tween(self, self.WindowScale, Motion.Open, {
            Scale = 1
        }, "Visibility")
    else
        Tween(self, self.WindowScale, Motion.Close, {
            Scale = 0.9
        }, "Visibility", function()
            if not self.IsOpen then
                self.MainFrame.Visible = false
            end
        end)
    end
end

function Window:Open()
    self:SetVisible(true)
end

function Window:Close()
    self:SetVisible(false)
end

function Window:Hide()
    self:Close()
end

function Window:Show()
    self:Open()
end

function Window:Toggle()
    self:SetVisible(not self.IsOpen)
end

function Window:SetTitle(text)
    self.TitleText = tostring(text)
    self.TitleLabel.Text = self.TitleText
end

function Window:UpdateBackground(value)
    local image = Asset(value)

    if image == "" then
        image = self.ThemeData.Image
    end

    self.BgImage.Image = image
    self.BgImage.ImageTransparency = 1

    Tween(self, self.BgImage, Motion.Smooth, {
        ImageTransparency = self.BackgroundTransparency
    }, "Background")
end

function Window:SetBackgroundTransparency(value)
    self.BackgroundTransparency = math.clamp(
        tonumber(value) or 0.9,
        0,
        1
    )

    Tween(self, self.BgImage, Motion.Normal, {
        ImageTransparency = self.BackgroundTransparency
    }, "Background")
end

--============================================================
-- MOBILE BUTTON
--============================================================

function Window:CreateMobileButton(options)
    options = options or {}

    if self.MobileButton then
        self:_EndPointer()
        self.MobileButton:Destroy()
    end

    local theme = self.ThemeData

    local size = math.clamp(
        tonumber(options.Size) or 50,
        40,
        100
    )

    local icon = Asset(options.Icon)

    self.MobileOpenText = options.OpenText
        or options.Text
        or "A"

    self.MobileClosedText = options.ClosedText
        or options.Text
        or "A"

    if icon ~= "" then
        self.MobileOpenText = ""
        self.MobileClosedText = ""
    end

    local mobile = Button(self.ScreenGui, {
        Name = "AreumMobile",

        AnchorPoint = Vector2.new(0, 0.5),
        Position = options.Position or UDim2.new(0, 15, 0.5, 0),
        Size = Offset(size, size),

        BackgroundColor3 = theme.Row,

        Text = self.IsOpen
            and self.MobileOpenText
            or self.MobileClosedText,

        TextColor3 = WHITE,
        TextSize = 19,
        Font = BOLD,

        ZIndex = 100
    })

    Corner(mobile, options.Radius or 13)
    Stroke(mobile, theme.Accent, 0.05)

    local buttonScale = New("UIScale", {
        Scale = 1
    }, mobile)

    if icon ~= "" then
        New("ImageLabel", {
            Name = "Icon",

            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = Scale(0.5, 0.5),
            Size = Scale(0.65, 0.65),

            BackgroundTransparency = 1,

            Image = icon,
            ImageColor3 = WHITE,

            ScaleType = Enum.ScaleType.Fit,

            ZIndex = 101
        }, mobile)
    end

    local moved = false

    mobile.InputBegan:Connect(function(input)
        if not Pointer(input) or self.ActivePointer then
            return
        end

        moved = false

        local start = input.Position
        local original = mobile.Position

        Tween(self, buttonScale, Motion.Fast, {
            Scale = 0.91
        })

        self:_BeginPointer(input, function(movement)
            if options.Draggable == false then
                return
            end

            local delta = movement.Position - start

            if not moved and delta.Magnitude < 8 then
                return
            end

            moved = true

            local area = self.Root.AbsoluteSize

            local x = original.X.Scale * area.X
                + original.X.Offset
                + delta.X

            local y = original.Y.Scale * area.Y
                + original.Y.Offset
                + delta.Y

            x = math.clamp(
                x,
                0,
                math.max(0, area.X - size)
            )

            y = math.clamp(
                y,
                size / 2,
                math.max(size / 2, area.Y - size / 2)
            )

            mobile.Position = Offset(x, y)
        end, function()
            Tween(self, buttonScale, Motion.Normal, {
                Scale = 1
            })
        end)
    end)

    mobile.Activated:Connect(function()
        if not moved then
            self:Toggle()
        end
    end)

    self.MobileButton = mobile

    return mobile
end

--============================================================
-- CREATE WINDOW
--============================================================

function AreumUI:CreateWindow(config)
    config = config or {}

    local self = setmetatable({}, Window)

    self.Connections = {}

    self.Tweens = setmetatable({}, {
        __mode = "k"
    })

    self.Pages = {}
    self.Tabs = {}
    self.TabButtons = {}

    self.Destroyed = false
    self.IsOpen = false

    self.Animations = config.Animations ~= false

    self.CurrentThemeName = Themes[config.Theme]
        and config.Theme
        or "Violet"

    self.ThemeData = Themes[self.CurrentThemeName]

    self.TitleText = config.Title or "Areum Hub"

    self.ToggleKey = config.ToggleKey

    if self.ToggleKey == nil then
        self.ToggleKey = Enum.KeyCode.LeftControl
    end

    self.BackgroundTransparency = math.clamp(
        tonumber(config.BackgroundTransparency) or 0.91,
        0,
        1
    )

    local theme = self.ThemeData

    local parent = config.Parent or GetParent()
    local guiName = config.Name or "AreumHub_Universal"

    if config.ReplaceExisting ~= false then
        local previous = parent:FindFirstChild(guiName)

        if previous
            and previous:IsA("ScreenGui")
            and previous:GetAttribute("AreumUI") == true then

            previous:Destroy()
        end
    end

    --========================================================
    -- SCREEN GUI
    --========================================================

    local gui = New("ScreenGui", {
        Name = guiName,

        ResetOnSpawn = false,
        IgnoreGuiInset = true,

        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = config.DisplayOrder or 9999999
    }, parent)

    gui:SetAttribute("AreumUI", true)

    self.ScreenGui = gui

    local root = New("Frame", {
        Name = "Root",

        Size = Scale(1, 1),

        BackgroundTransparency = 1,
        BorderSizePixel = 0
    }, gui)

    self.Root = root

    --========================================================
    -- MAIN WINDOW
    --========================================================

    local main = New("Frame", {
        Name = "MainFrame",

        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = Scale(0.5, 0.5),
        Size = Offset(720, 470),

        BackgroundColor3 = theme.Background,

        BorderSizePixel = 0,
        ClipsDescendants = true,

        Visible = false,
        ZIndex = 2
    }, root)

    self.MainFrame = main

    Corner(main, 13)
    Stroke(main, theme.Stroke, 0.1)

    self.WindowScale = New("UIScale", {
        Scale = 0.9
    }, main)

    --========================================================
    -- INDEPENDENT BACKGROUND LAYER
    --========================================================

    local background = New("Frame", {
        Name = "BackgroundLayer",

        Size = Scale(1, 1),

        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,

        ZIndex = 1
    }, main)

    Corner(background, 13)

    New("UIGradient", {
        Color = ColorSequence.new(
            theme.Background,
            theme.Gradient
        ),

        Rotation = 125
    }, background)

    local customBackground = Asset(config.CustomBackground)

    self.BgImage = New("ImageLabel", {
        Name = "BackgroundImage",

        Size = Scale(1, 1),

        BackgroundTransparency = 1,

        Image = customBackground ~= ""
            and customBackground
            or theme.Image,

        ImageColor3 = RGB(255, 255, 255),
        ImageTransparency = self.BackgroundTransparency,

        ScaleType = Enum.ScaleType.Crop,

        ZIndex = 2
    }, main)

    Corner(self.BgImage, 13)

    --========================================================
    -- TOPBAR
    --========================================================

    local topbar = New("Frame", {
        Name = "Topbar",

        Size = UDim2.new(1, 0, 0, 60),

        BackgroundTransparency = 1,

        ZIndex = 10
    }, main)

    local dragHandle = New("Frame", {
        Name = "DragHandle",

        Size = UDim2.new(1, -175, 1, 0),

        BackgroundTransparency = 1,
        Active = true,

        ZIndex = 2
    }, topbar)

    local accent = New("Frame", {
        Name = "Accent",

        Position = Offset(18, 18),
        Size = Offset(4, 24),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,

        ZIndex = 4
    }, dragHandle)

    Corner(accent, 3)

    local title = Label(
        dragHandle,
        self.TitleText,
        UDim2.new(1, -42, 1, 0),
        Offset(34, 0),
        WHITE
    )

    title.Font = BOLD
    title.TextSize = 21

    self.TitleLabel = title

    -- Hide button

    local hide = Button(topbar, {
        Name = "Hide",

        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -101, 0.5, 0),
        Size = Offset(62, 34),

        BackgroundColor3 = theme.Row,

        Text = "Hide",
        TextColor3 = WHITE,
        TextSize = 13,

        ZIndex = 6
    })

    Corner(hide, 8)
    Stroke(hide, theme.Stroke, 0.3)

    Hover(self, hide, theme.Row, theme.Hover)

    hide.Activated:Connect(function()
        self:Hide()
    end)

    -- Unload button

    local unload = Button(topbar, {
        Name = "Unload",

        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = Offset(79, 34),

        BackgroundColor3 = RGB(75, 35, 46),

        Text = "Unload",
        TextColor3 = RGB(255, 166, 178),
        TextSize = 13,

        ZIndex = 6
    })

    Corner(unload, 8)
    Stroke(unload, RGB(149, 65, 81), 0.35)

    Hover(
        self,
        unload,
        RGB(75, 35, 46),
        RGB(133, 47, 65)
    )

    unload.Activated:Connect(function()
        self:Destroy()
    end)

    self.HideButton = hide
    self.UnloadButton = unload

    New("Frame", {
        Name = "Separator",

        Position = Offset(15, 59),
        Size = UDim2.new(1, -30, 0, 1),

        BackgroundColor3 = theme.Stroke,
        BackgroundTransparency = 0.25,

        BorderSizePixel = 0,

        ZIndex = 5
    }, topbar)

    --========================================================
    -- SIDEBAR
    --========================================================

    local sidebar = New("Frame", {
        Name = "Sidebar",

        Position = Offset(14, 72),
        Size = UDim2.new(0, 168, 1, -86),

        BackgroundColor3 = theme.Sidebar,
        BackgroundTransparency = 0.03,

        BorderSizePixel = 0,

        ZIndex = 4
    }, main)

    Corner(sidebar, 10)
    Stroke(sidebar, theme.Stroke, 0.55)

    self.Sidebar = sidebar

    local tabs = New("ScrollingFrame", {
        Name = "TabContainer",

        Position = Offset(8, 8),
        Size = UDim2.new(1, -16, 1, -16),

        BackgroundTransparency = 1,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollingDirection = Enum.ScrollingDirection.Y,

        ScrollBarThickness = 2,
        ScrollBarImageColor3 = theme.Accent,

        BorderSizePixel = 0,

        ZIndex = 4
    }, sidebar)

    self.TabContainer = tabs

    local tabLayout = Layout(tabs, 6)

    --========================================================
    -- CONTENT
    --========================================================

    local content = New("Frame", {
        Name = "Content",

        Position = Offset(194, 72),
        Size = UDim2.new(1, -208, 1, -86),

        BackgroundTransparency = 1,
        ClipsDescendants = true,

        ZIndex = 4
    }, main)

    self.ContentFrame = content

    --========================================================
    -- RESPONSIVE SIZING
    --========================================================

    local requestedSize = config.Size or Vector2.new(720, 470)

    local function Resize()
        local area = root.AbsoluteSize

        if area.X <= 0 or area.Y <= 0 then
            return
        end

        self:_EndPointer()

        local width = math.min(
            requestedSize.X,
            math.max(1, area.X - 24)
        )

        local height = math.min(
            requestedSize.Y,
            math.max(1, area.Y - 24)
        )

        main.Size = Offset(width, height)
        main.Position = Scale(0.5, 0.5)

        self.Compact = width < 550

        if self.Compact then
            title.TextSize = 17

            sidebar.Position = Offset(10, 68)
            sidebar.Size = UDim2.new(1, -20, 0, 58)

            tabs.ScrollingDirection = Enum.ScrollingDirection.X
            tabs.AutomaticCanvasSize = Enum.AutomaticSize.X

            tabLayout.FillDirection = Enum.FillDirection.Horizontal

            content.Position = Offset(10, 135)
            content.Size = UDim2.new(1, -20, 1, -145)
        else
            title.TextSize = 21

            sidebar.Position = Offset(14, 72)
            sidebar.Size = UDim2.new(0, 168, 1, -86)

            tabs.ScrollingDirection = Enum.ScrollingDirection.Y
            tabs.AutomaticCanvasSize = Enum.AutomaticSize.Y

            tabLayout.FillDirection = Enum.FillDirection.Vertical

            content.Position = Offset(194, 72)
            content.Size = UDim2.new(1, -208, 1, -86)
        end

        tabs.CanvasPosition = Vector2.zero

        for _, button in pairs(self.TabButtons) do
            button.Size = self.Compact
                and Offset(128, 42)
                or UDim2.new(1, -3, 0, 44)
        end

        if self.MobileButton then
            local mobile = self.MobileButton
            local size = mobile.AbsoluteSize
            local pos = mobile.AbsolutePosition - root.AbsolutePosition

            mobile.Position = Offset(
                math.clamp(
                    pos.X,
                    0,
                    math.max(0, area.X - size.X)
                ),

                math.clamp(
                    pos.Y + size.Y / 2,
                    size.Y / 2,
                    math.max(size.Y / 2, area.Y - size.Y / 2)
                )
            )
        end
    end

    self:_Connect(
        root:GetPropertyChangedSignal("AbsoluteSize"),
        Resize
    )

    Resize()

    --========================================================
    -- DRAGGING
    --========================================================

    if config.Draggable ~= false then
        dragHandle.InputBegan:Connect(function(input)
            if not Pointer(input) or not self.IsOpen then
                return
            end

            local start = input.Position
            local original = main.Position

            self:_BeginPointer(input, function(movement)
                local delta = movement.Position - start

                local area = root.AbsoluteSize
                local size = main.AbsoluteSize

                local x = original.X.Scale * area.X
                    + original.X.Offset
                    + delta.X

                local y = original.Y.Scale * area.Y
                    + original.Y.Offset
                    + delta.Y

                local halfX = math.min(size.X / 2, area.X / 2)
                local halfY = math.min(size.Y / 2, area.Y / 2)

                x = math.clamp(x, halfX, area.X - halfX)
                y = math.clamp(y, halfY, area.Y - halfY)

                main.Position = Offset(x, y)
            end)
        end)
    end

    --========================================================
    -- INITIALIZE
    --========================================================

    self:_SetupInput()

    local mobile = config.MobileButton

    if mobile == true then
        mobile = {}
    end

    if typeof(mobile) == "table"
        and mobile.Enabled ~= false
        and (UIS.TouchEnabled or mobile.MobileOnly == false) then

        self:CreateMobileButton(mobile)
    end

    self:_Connect(gui.Destroying, function()
        self:Destroy(true)
    end)

    if config.StartOpen ~= false then
        self:Open()
    end

    return self
end

--============================================================
-- CREATE TAB
--============================================================

function Window:CreateTab(name, iconAssetId)
    name = tostring(name or "Tab")

    if self.Tabs[name] then
        return self.Tabs[name]
    end

    local tab = setmetatable({}, Tab)

    tab.Name = name
    tab.Window = self

    local theme = self.ThemeData

    local page = New("ScrollingFrame", {
        Name = name,

        Size = Scale(1, 1),

        BackgroundTransparency = 1,
        BorderSizePixel = 0,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollingDirection = Enum.ScrollingDirection.Y,

        ScrollBarThickness = 3,
        ScrollBarImageColor3 = theme.Accent,
        ScrollBarImageTransparency = 0.15,

        Visible = false,

        ZIndex = 4
    }, self.ContentFrame)

    Padding(page, 5, 4)
    Layout(page, 9)

    tab.Page = page

    local button = Button(self.TabContainer, {
        Name = name,

        Size = self.Compact
            and Offset(128, 42)
            or UDim2.new(1, -3, 0, 44),

        BackgroundColor3 = theme.Accent,
        BackgroundTransparency = 1
    })

    Corner(button, 8)

    local indicator = New("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),

        Position = Scale(0, 0.5),
        Size = Offset(3, 0),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,

        ZIndex = 5
    }, button)

    Corner(indicator, 3)

    local iconId = Asset(iconAssetId)
    local icon

    if iconId ~= "" then
        icon = New("ImageLabel", {
            Name = "Icon",

            Position = UDim2.new(0, 12, 0.5, -9),
            Size = Offset(18, 18),

            BackgroundTransparency = 1,

            Image = iconId,
            ImageColor3 = MUTED,

            ZIndex = 5
        }, button)
    end

    local left = icon and 40 or 15

    local text = Label(
        button,
        name,
        UDim2.new(1, -left - 6, 1, 0),
        Offset(left, 0),
        MUTED
    )

    tab.Button = button
    tab.Icon = icon
    tab.Label = text
    tab.Indicator = indicator

    button.MouseEnter:Connect(function()
        if self.ActiveTab ~= name then
            Tween(self, button, Motion.Fast, {
                BackgroundTransparency = 0.88
            }, "Selection")
        end
    end)

    button.MouseLeave:Connect(function()
        if self.ActiveTab ~= name then
            Tween(self, button, Motion.Fast, {
                BackgroundTransparency = 1
            }, "Selection")
        end
    end)

    button.Activated:Connect(function()
        self:SelectTab(name)
    end)

    self.Tabs[name] = tab
    self.Pages[name] = page
    self.TabButtons[name] = button

    if not self.ActiveTab then
        self:SelectTab(name)
    end

    return tab
end

function Window:SelectTab(name)
    local selected = self.Tabs[name]

    if not selected or self.ActiveTab == name then
        return
    end

    self:_EndPointer()

    local previous = self.Tabs[self.ActiveTab]

    local function Style(tab, active)
        Tween(self, tab.Button, Motion.Normal, {
            BackgroundTransparency = active and 0.76 or 1
        }, "Selection")

        Tween(self, tab.Label, Motion.Normal, {
            TextColor3 = active and WHITE or MUTED
        })

        Tween(self, tab.Indicator, Motion.Smooth, {
            Size = Offset(3, active and 24 or 0)
        })

        if tab.Icon then
            Tween(self, tab.Icon, Motion.Normal, {
                ImageColor3 = active and WHITE or MUTED
            })
        end
    end

    if previous then
        previous.Page.Visible = false
        Style(previous, false)
    end

    self.ActiveTab = name

    selected.Page.Position = Offset(12, 0)
    selected.Page.Visible = true

    Tween(self, selected.Page, Motion.Smooth, {
        Position = Offset(0, 0)
    }, "Page")

    Style(selected, true)
end

--============================================================
-- COMPONENT ROW
--============================================================

function Tab:_Row(height, interactive)
    local window = self.Window
    local theme = window.ThemeData

    local properties = {
        Name = "Component",

        Size = UDim2.new(1, -5, 0, height),

        BackgroundColor3 = theme.Row,
        BackgroundTransparency = 0.02,

        BorderSizePixel = 0,

        ZIndex = 4
    }

    local row

    if interactive then
        row = Button(self.Page, properties)

        Hover(window, row, theme.Row, theme.Hover)
    else
        row = New("Frame", properties, self.Page)
    end

    Corner(row, 9)
    Stroke(row, theme.Stroke, 0.45)

    return row
end

--============================================================
-- SECTION
--============================================================

function Tab:CreateSection(text)
    local theme = self.Window.ThemeData

    local section = Label(
        self.Page,
        text or "Section",
        UDim2.new(1, -8, 0, 32),
        Offset(0, 0),
        theme.Accent:Lerp(WHITE, 0.25)
    )

    section.Font = BOLD
    section.TextSize = 14

    Padding(section, 5, 0)

    return section
end

--============================================================
-- BUTTON
--============================================================

function Tab:CreateButton(options)
    options = options or {}

    local row = self:_Row(50, true)

    Label(
        row,
        options.Name or "Button",
        UDim2.new(1, -65, 1, 0),
        Offset(16, 0),
        WHITE
    )

    local arrow = Label(
        row,
        "›",
        Offset(25, 34),
        UDim2.new(1, -40, 0.5, -17),
        self.Window.ThemeData.Accent
    )

    arrow.TextSize = 26
    arrow.TextXAlignment = Enum.TextXAlignment.Center

    row.Activated:Connect(function()
        Callback(options.Callback)
    end)

    return row
end

--============================================================
-- SYSTEM BUTTON
--============================================================

function Tab:CreateSystemButton(options)
    options = options or {}

    local window = self.Window
    local color = options.Color or window.ThemeData.Accent

    local luminance = color.R * 0.299
        + color.G * 0.587
        + color.B * 0.114

    local button = Button(self.Page, {
        Name = "SystemButton",

        Size = UDim2.new(1, -5, 0, 48),

        BackgroundColor3 = color,

        Text = options.Name or "System Action",

        TextColor3 = options.TextColor
            or (luminance > 0.6 and RGB(20, 20, 25) or WHITE),

        Font = BOLD
    })

    Corner(button, 9)

    Hover(
        window,
        button,
        color,
        color:Lerp(WHITE, 0.13)
    )

    button.Activated:Connect(function()
        Callback(options.Callback)
    end)

    return button
end

--============================================================
-- TOGGLE
--============================================================

function Tab:CreateToggle(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local state = options.Default == true

    local row = self:_Row(52, true)

    Label(
        row,
        options.Name or "Toggle",
        UDim2.new(1, -90, 1, 0),
        Offset(16, 0)
    )

    local switch = New("Frame", {
        Name = "Switch",

        AnchorPoint = Vector2.new(1, 0.5),

        Position = UDim2.new(1, -16, 0.5, 0),
        Size = Offset(46, 25),

        BackgroundColor3 = state
            and theme.Accent
            or RGB(74, 73, 87),

        BorderSizePixel = 0,

        ZIndex = 5
    }, row)

    Corner(switch, 20)

    local knob = New("Frame", {
        Name = "Knob",

        AnchorPoint = Vector2.new(0.5, 0.5),

        Position = state
            and UDim2.new(1, -12.5, 0.5, 0)
            or UDim2.new(0, 12.5, 0.5, 0),

        Size = Offset(19, 19),

        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,

        ZIndex = 6
    }, switch)

    Corner(knob, 20)

    local control = {}

    function control:Set(value, silent)
        value = value == true

        if value == state then
            return
        end

        state = value

        Tween(window, switch, Motion.Normal, {
            BackgroundColor3 = state
                and theme.Accent
                or RGB(74, 73, 87)
        })

        Tween(window, knob, Motion.Normal, {
            Position = state
                and UDim2.new(1, -12.5, 0.5, 0)
                or UDim2.new(0, 12.5, 0.5, 0)
        })

        if not silent then
            Callback(options.Callback, state)
        end
    end

    function control:Get()
        return state
    end

    function control:Toggle()
        self:Set(not state)
    end

    function control:Destroy()
        row:Destroy()
    end

    row.Activated:Connect(function()
        control:Toggle()
    end)

    return control
end

--============================================================
-- TEXTBOX
--============================================================

function Tab:CreateTextBox(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local row = self:_Row(58, false)

    Label(
        row,
        options.Name or "TextBox",
        UDim2.new(0.43, -18, 1, 0),
        Offset(16, 0)
    )

    local box = New("TextBox", {
        Name = "Input",

        AnchorPoint = Vector2.new(1, 0.5),

        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.new(0.56, -10, 0, 36),

        BackgroundColor3 = theme.Sidebar,

        Text = tostring(options.Default or ""),
        PlaceholderText = options.Placeholder or "Enter text...",

        TextColor3 = WHITE,
        PlaceholderColor3 = MUTED,

        Font = FONT,
        TextSize = 13,

        ClearTextOnFocus = false,

        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,

        BorderSizePixel = 0,
        ClipsDescendants = true,

        ZIndex = 5
    }, row)

    Corner(box, 7)
    Padding(box, 10, 0)

    local border = Stroke(box, theme.Stroke, 0.25)

    box.Focused:Connect(function()
        Tween(window, border, Motion.Normal, {
            Color = theme.Accent,
            Transparency = 0
        })
    end)

    box.FocusLost:Connect(function(enterPressed)
        Tween(window, border, Motion.Normal, {
            Color = theme.Stroke,
            Transparency = 0.25
        })

        if not options.EnterOnly or enterPressed then
            Callback(options.Callback, box.Text)
        end
    end)

    return box
end

--============================================================
-- SLIDER
--============================================================

function Tab:CreateSlider(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData
    local page = self.Page

    local min = tonumber(options.Min) or 0
    local max = tonumber(options.Max) or 100
    local step = tonumber(options.Step) or 1

    if max < min then
        min, max = max, min
    end

    if step <= 0 then
        step = 1
    end

    local range = max - min
    local current

    local row = self:_Row(80, false)

    Label(
        row,
        options.Name or "Slider",
        UDim2.new(0.7, -16, 0, 38),
        Offset(16, 2)
    )

    local valueLabel = Label(
        row,
        "",
        UDim2.new(0.3, -16, 0, 38),
        UDim2.new(0.7, 0, 0, 2),
        theme.Accent:Lerp(WHITE, 0.25)
    )

    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Font = BOLD

    local hitbox = Button(row, {
        Name = "SliderHitbox",

        Position = Offset(18, 35),
        Size = UDim2.new(1, -36, 0, 40),

        BackgroundTransparency = 1,

        ZIndex = 5
    })

    local track = New("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),

        Position = Scale(0, 0.5),
        Size = UDim2.new(1, 0, 0, 6),

        BackgroundColor3 = RGB(78, 76, 91),
        BorderSizePixel = 0,

        ZIndex = 5
    }, hitbox)

    Corner(track, 6)

    local fill = New("Frame", {
        Size = Scale(0, 1),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,

        ZIndex = 6
    }, track)

    Corner(fill, 6)

    local knob = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),

        Position = Scale(1, 0.5),
        Size = Offset(16, 16),

        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,

        ZIndex = 7
    }, fill)

    Corner(knob, 20)
    Stroke(knob, theme.Accent, 0.1)

    local control = {}

    local function Normalize(value)
        value = math.clamp(value, min, max)

        if value == max then
            return max
        end

        local rounded = min
            + math.round((value - min) / step) * step

        return math.clamp(
            math.round(rounded * 1000000) / 1000000,
            min,
            max
        )
    end

    function control:Set(value, silent, instant)
        value = Normalize(tonumber(value) or min)

        if current == value then
            return
        end

        current = value

        local ratio = range > 0
            and (current - min) / range
            or 0

        valueLabel.Text = tostring(current)
            .. tostring(options.Suffix or "")

        if instant then
            CancelTween(window, fill, "Value")
            fill.Size = Scale(ratio, 1)
        else
            Tween(window, fill, Motion.Normal, {
                Size = Scale(ratio, 1)
            }, "Value")
        end

        if not silent then
            Callback(options.Callback, current)
        end
    end

    function control:Get()
        return current
    end

    local function Update(input)
        local width = track.AbsoluteSize.X

        if width <= 0 then
            return
        end

        local percentage = math.clamp(
            (input.Position.X - track.AbsolutePosition.X) / width,
            0,
            1
        )

        control:Set(
            min + percentage * range,
            options.CallbackOnRelease == true,
            true
        )
    end

    local dragging = false

    hitbox.InputBegan:Connect(function(input)
        if not Pointer(input) then
            return
        end

        local previousScrolling = page.ScrollingEnabled

        local accepted = window:_BeginPointer(
            input,
            Update,
            function()
                dragging = false

                page.ScrollingEnabled = previousScrolling

                Tween(window, knob, Motion.Normal, {
                    Size = Offset(16, 16)
                })

                if options.CallbackOnRelease then
                    Callback(options.Callback, current)
                end
            end
        )

        if not accepted then
            return
        end

        dragging = true
        page.ScrollingEnabled = false

        Tween(window, knob, Motion.Fast, {
            Size = Offset(20, 20)
        })

        Update(input)
    end)

    function control:Destroy()
        if dragging then
            window:_EndPointer()
        end

        row:Destroy()
    end

    control:Set(options.Default or min, true, true)

    return control
end

--============================================================
-- INFOBOX
--============================================================

function Tab:CreateInfoBox(options)
    options = options or {}

    local row = self:_Row(0, false)

    row.AutomaticSize = Enum.AutomaticSize.Y

    Padding(row, 16, 14)
    Layout(row, 7)

    local title = Label(
        row,
        options.Name or "Information",
        UDim2.new(1, 0, 0, 21),
        Offset(0, 0),
        WHITE
    )

    title.Font = BOLD
    title.TextSize = 15
    title.LayoutOrder = 1

    local description = Label(
        row,
        options.Text or "Information",
        UDim2.new(1, 0, 0, 0),
        Offset(0, 0),
        RGB(202, 200, 215)
    )

    description.TextWrapped = true
    description.TextTruncate = Enum.TextTruncate.None
    description.AutomaticSize = Enum.AutomaticSize.Y

    description.TextSize = 13
    description.LineHeight = 1.15
    description.LayoutOrder = 2

    return description
end

--============================================================
-- DROPDOWN
--============================================================

function Tab:CreateDropdown(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local items = table.clone(options.Items or {})
    local selected = options.Default or items[1]

    local opened = false
    local entries = {}

    local row = self:_Row(54, false)

    row.ClipsDescendants = true

    local header = Button(row, {
        Name = "DropdownHeader",

        Size = UDim2.new(1, 0, 0, 54),

        BackgroundTransparency = 1,

        ZIndex = 5
    })

    Label(
        header,
        options.Name or "Dropdown",
        UDim2.new(0.48, -16, 1, 0),
        Offset(16, 0)
    )

    local badge = Label(
        header,
        selected or "Select",
        UDim2.new(0.52, -45, 1, 0),
        UDim2.new(0.48, 0, 0, 0),
        theme.Accent:Lerp(WHITE, 0.25)
    )

    badge.TextXAlignment = Enum.TextXAlignment.Right

    local arrow = Label(
        header,
        "›",
        Offset(25, 25),
        UDim2.new(1, -35, 0.5, -12),
        WHITE
    )

    arrow.TextXAlignment = Enum.TextXAlignment.Center
    arrow.TextSize = 23
    arrow.Rotation = 90

    local list = New("ScrollingFrame", {
        Name = "DropdownItems",

        Position = Offset(9, 54),
        Size = UDim2.new(1, -18, 1, -62),

        BackgroundTransparency = 1,
        BorderSizePixel = 0,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollBarThickness = 2,
        ScrollBarImageColor3 = theme.Accent,

        ScrollingDirection = Enum.ScrollingDirection.Y,

        Visible = false,

        ZIndex = 5
    }, row)

    Layout(list, 4)

    local control = {}

    local function RefreshSelection()
        badge.Text = tostring(selected or "Select")

        for _, entry in ipairs(entries) do
            local active = entry.Value == selected

            Tween(window, entry.Button, Motion.Fast, {
                BackgroundTransparency = active and 0.72 or 1,

                TextColor3 = active
                    and WHITE
                    or MUTED
            })
        end
    end

    function control:SetOpen(value)
        opened = value == true and #items > 0

        local visibleItems = math.min(
            #items,
            math.max(1, tonumber(options.MaxVisible) or 5)
        )

        local height = opened
            and 62 + visibleItems * 42
            or 54

        if opened then
            list.Visible = true
        end

        Tween(window, arrow, Motion.Normal, {
            Rotation = opened and 270 or 90
        })

        Tween(window, row, Motion.Smooth, {
            Size = UDim2.new(1, -5, 0, height)
        }, "Dropdown", function()
            list.Visible = opened
        end)
    end

    function control:Set(value, silent)
        if not table.find(items, value) then
            return
        end

        local changed = selected ~= value

        selected = value

        RefreshSelection()

        if changed and not silent then
            Callback(options.Callback, selected)
        end
    end

    function control:Get()
        return selected
    end

    local function BuildItems()
        for _, entry in ipairs(entries) do
            entry.Button:Destroy()
        end

        table.clear(entries)

        for index, item in ipairs(items) do
            local itemButton = Button(list, {
                Name = "Option_" .. index,

                Size = UDim2.new(1, -4, 0, 38),

                BackgroundColor3 = theme.Accent,
                BackgroundTransparency = 1,

                Text = tostring(item),
                TextColor3 = MUTED,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,

                LayoutOrder = index,

                ZIndex = 6
            })

            Corner(itemButton, 6)
            Padding(itemButton, 12, 0)

            table.insert(entries, {
                Value = item,
                Button = itemButton
            })

            itemButton.Activated:Connect(function()
                control:SetOpen(false)
                control:Set(item)
            end)
        end

        RefreshSelection()
    end

    function control:Refresh(newItems)
        items = table.clone(newItems or {})

        if selected == nil or not table.find(items, selected) then
            selected = items[1]
        end

        list.CanvasPosition = Vector2.zero

        BuildItems()
        self:SetOpen(false)
    end

    function control:Destroy()
        row:Destroy()
    end

    header.Activated:Connect(function()
        control:SetOpen(not opened)
    end)

    if selected == nil or not table.find(items, selected) then
        selected = items[1]
    end

    BuildItems()

    return control
end

--============================================================
-- DESTROY / UNLOAD
--============================================================

function Window:Destroy(fromGui)
    if self.Destroyed then
        return
    end

    self.Destroyed = true
    self.IsOpen = false
    self.ActivePointer = nil

    for _, connection in ipairs(self.Connections) do
        connection:Disconnect()
    end

    table.clear(self.Connections)

    for _, registry in pairs(self.Tweens) do
        for channel, tween in pairs(registry) do
            registry[channel] = nil

            tween:Cancel()
            tween:Destroy()
        end
    end

    table.clear(self.Tweens)

    if self.ScreenGui and not fromGui then
        self.ScreenGui:Destroy()
    end

    table.clear(self.Pages)
    table.clear(self.Tabs)
    table.clear(self.TabButtons)

    self.ScreenGui = nil
    self.MainFrame = nil
    self.MobileButton = nil
    self.Root = nil
    self.Sidebar = nil
    self.ContentFrame = nil
    self.TabContainer = nil
    self.TitleLabel = nil
    self.WindowScale = nil
    self.BgImage = nil
    self.HideButton = nil
    self.UnloadButton = nil

    print("[AreumUI] Interface unloaded.")
end

function Window:Unload()
    self:Destroy()
end

--============================================================
-- RETURN LIBRARY
--============================================================

return AreumUI