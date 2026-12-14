--[[
    ============================================================
                        AREUM UI LIBRARY
                          Version 4.0.1
    ============================================================

    Developer: Areum
    Language: Luau

    Components:
        Window
        Tabs
        Sections
        Buttons
        System Buttons
        Toggles
        Sliders
        Dropdowns
        TextBoxes
        InfoBoxes
        Mobile Button

    ============================================================
]]

--============================================================
-- LIBRARY INITIALIZATION
--============================================================

local AreumUI = {}
AreumUI.Version = "4.0.1"

local WindowMethods = {}
WindowMethods.__index = WindowMethods

local TabMethods = {}
TabMethods.__index = TabMethods

--============================================================
-- SERVICES
--============================================================

local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local RGB = Color3.fromRGB
local Offset = UDim2.fromOffset
local Scale = UDim2.fromScale

local WHITE = RGB(245, 245, 250)
local BLACK = RGB(0, 0, 0)

local FONT = Enum.Font.GothamMedium
local BOLD = Enum.Font.GothamBold

--============================================================
-- THEMES
--============================================================

local Themes = {
    Violet = {
        BackgroundGradient = {
            RGB(18, 10, 26),
            RGB(8, 6, 12)
        },

        Sidebar = RGB(12, 10, 17),
        Row = RGB(24, 21, 31),
        Stroke = RGB(54, 39, 72),
        Accent = RGB(148, 77, 255),
        TextMuted = RGB(162, 155, 180),

        BackgroundImage = "rbxassetid://14731252126"
    },

    Xmas = {
        BackgroundGradient = {
            RGB(2, 35, 2),
            RGB(1, 15, 1)
        },

        Sidebar = RGB(35, 12, 12),
        Row = RGB(42, 18, 18),
        Stroke = RGB(64, 87, 30),
        Accent = RGB(73, 210, 63),
        TextMuted = RGB(150, 190, 150),

        BackgroundImage = "rbxassetid://15769220526"
    },

    Ocean = {
        BackgroundGradient = {
            RGB(12, 22, 36),
            RGB(5, 9, 14)
        },

        Sidebar = RGB(6, 9, 14),
        Row = RGB(16, 22, 32),
        Stroke = RGB(28, 42, 64),
        Accent = RGB(60, 160, 255),
        TextMuted = RGB(140, 165, 200),

        BackgroundImage = "rbxassetid://9544622638"
    },

    Crimson = {
        BackgroundGradient = {
            RGB(28, 12, 12),
            RGB(10, 5, 5)
        },

        Sidebar = RGB(15, 8, 8),
        Row = RGB(31, 18, 18),
        Stroke = RGB(65, 32, 32),
        Accent = RGB(255, 85, 85),
        TextMuted = RGB(200, 150, 150),

        BackgroundImage = "rbxassetid://92523071261344"
    },

    Noise = {
        BackgroundGradient = {
            RGB(65, 65, 65),
            RGB(24, 24, 24)
        },

        Sidebar = RGB(22, 22, 22),
        Row = RGB(43, 43, 43),
        Stroke = RGB(65, 65, 65),
        Accent = RGB(210, 210, 210),
        TextMuted = RGB(165, 165, 165),

        BackgroundImage = "rbxassetid://79071105946443"
    },

    Sakura = {
        BackgroundGradient = {
            RGB(45, 22, 40),
            RGB(20, 10, 19)
        },

        Sidebar = RGB(30, 15, 27),
        Row = RGB(48, 25, 43),
        Stroke = RGB(83, 43, 70),
        Accent = RGB(255, 155, 217),
        TextMuted = RGB(200, 155, 185),

        BackgroundImage = "rbxassetid://17070917034"
    },

    Void = {
        BackgroundGradient = {
            RGB(17, 17, 17),
            RGB(0, 0, 0)
        },

        Sidebar = RGB(8, 8, 8),
        Row = RGB(18, 18, 18),
        Stroke = RGB(35, 35, 35),
        Accent = RGB(255, 255, 255),
        TextMuted = RGB(168, 168, 168),

        BackgroundImage = "rbxassetid://128985227018816"
    }
}

AreumUI.Themes = Themes

--============================================================
-- ANIMATION PRESETS
--============================================================

local Motion = {
    Instant = TweenInfo.new(
        0.1,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out
    ),

    Fast = TweenInfo.new(
        0.15,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    ),

    Normal = TweenInfo.new(
        0.24,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    ),

    Smooth = TweenInfo.new(
        0.32,
        Enum.EasingStyle.Quint,
        Enum.EasingDirection.Out
    ),

    Open = TweenInfo.new(
        0.4,
        Enum.EasingStyle.Quint,
        Enum.EasingDirection.Out
    ),

    Close = TweenInfo.new(
        0.22,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.In
    )
}

--============================================================
-- UTILITY FUNCTIONS
--============================================================

local function Create(className, properties, parent)
    local object = Instance.new(className)

    for property, value in pairs(properties or {}) do
        object[property] = value
    end

    object.Parent = parent

    return object
end

local function Corner(parent, radius)
    return Create("UICorner", {
        CornerRadius = UDim.new(0, radius or 8)
    }, parent)
end

local function Stroke(parent, color, transparency)
    return Create("UIStroke", {
        Color = color,
        Thickness = 1,
        Transparency = transparency or 0.5,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, parent)
end

local function Padding(parent, horizontal, vertical)
    return Create("UIPadding", {
        PaddingLeft = UDim.new(0, horizontal),
        PaddingRight = UDim.new(0, horizontal),
        PaddingTop = UDim.new(0, vertical),
        PaddingBottom = UDim.new(0, vertical)
    }, parent)
end

local function Layout(parent, spacing)
    return Create("UIListLayout", {
        Padding = UDim.new(0, spacing or 8),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, parent)
end

local function Label(parent, text, size, position, color)
    return Create("TextLabel", {
        BackgroundTransparency = 1,

        Text = tostring(text or ""),
        TextColor3 = color or WHITE,
        TextSize = 14,
        Font = FONT,

        Size = size,
        Position = position,

        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    }, parent)
end

local function Button(parent, properties)
    properties = properties or {}

    properties.AutoButtonColor = false
    properties.BorderSizePixel = 0

    properties.Text = properties.Text or ""
    properties.TextSize = properties.TextSize or 14
    properties.TextColor3 = properties.TextColor3 or WHITE
    properties.Font = properties.Font or FONT

    return Create("TextButton", properties, parent)
end

local function FormatAssetId(value)
    if value == nil then
        return ""
    end

    local input = tostring(value):gsub("%s+", "")

    if input == "" then
        return ""
    end

    if input:match("^rbxasset://") then
        return input
    end

    local id = input:match("^%d+$")
        or input:match("^rbxassetid://(%d+)$")
        or input:match("[?&]id=(%d+)")
        or input:match("/library/(%d+)")
        or input:match("/asset/(%d+)")
        or input:match("/catalog/(%d+)")

    if id then
        return "rbxassetid://" .. id
    end

    return ""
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

local function IsPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function GetParent()
    local success, result = pcall(function()
        if typeof(gethui) == "function" then
            return gethui()
        end

        return nil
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

    local tween = TweenService:Create(
        object,
        info,
        properties
    )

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
-- CONNECTION MANAGEMENT
--============================================================

function WindowMethods:_Connect(signal, callback)
    local connection = signal:Connect(callback)

    table.insert(self.Connections, connection)

    return connection
end

--============================================================
-- BUTTON INTERACTIONS
--============================================================

local function Interact(window, button, baseColor, hoverColor)
    local hovering = false
    local pressing = false

    local function Refresh()
        local color = baseColor

        if pressing then
            color = hoverColor:Lerp(WHITE, 0.08)
        elseif hovering then
            color = hoverColor
        end

        Tween(window, button, Motion.Fast, {
            BackgroundColor3 = color
        }, "Interaction")
    end

    button.MouseEnter:Connect(function()
        hovering = true
        Refresh()
    end)

    button.MouseLeave:Connect(function()
        hovering = false
        pressing = false
        Refresh()
    end)

    button.InputBegan:Connect(function(input)
        if IsPointer(input) then
            pressing = true
            Refresh()
        end
    end)

    button.InputEnded:Connect(function(input)
        if IsPointer(input) then
            pressing = false

            if input.UserInputType == Enum.UserInputType.Touch then
                hovering = false
            end

            Refresh()
        end
    end)
end

--============================================================
-- SHARED INPUT CONTROLLER
--============================================================

function WindowMethods:_BeginPointer(input, update, finish)
    if self.Pointer or self.Destroyed then
        return false
    end

    self.Pointer = {
        Input = input,
        Update = update,
        Finish = finish
    }

    return true
end

function WindowMethods:_EndPointer()
    local pointer = self.Pointer

    self.Pointer = nil

    if pointer and pointer.Finish then
        pointer.Finish()
    end
end

function WindowMethods:_SetupInput()
    self:_Connect(UIS.InputChanged, function(input)
        local pointer = self.Pointer

        if not pointer then
            return
        end

        if pointer.Input.UserInputType == Enum.UserInputType.Touch then
            if pointer.Input ~= input then
                return
            end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end

        pointer.Update(input)
    end)

    self:_Connect(UIS.InputEnded, function(input)
        local pointer = self.Pointer

        if not pointer then
            return
        end

        if pointer.Input == input then
            self:_EndPointer()

        elseif pointer.Input.UserInputType == Enum.UserInputType.MouseButton1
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
-- WINDOW DRAGGING
--============================================================

function WindowMethods:_MakeDraggable(handle)
    handle.Active = true

    handle.InputBegan:Connect(function(input)
        if not IsPointer(input) or not self.IsOpen then
            return
        end

        local start = input.Position
        local original = self.MainFrame.Position

        self:_BeginPointer(input, function(movement)
            local delta = movement.Position - start

            local area = self.Root.AbsoluteSize
            local size = self.MainFrame.AbsoluteSize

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

            self.MainFrame.Position = Offset(x, y)
        end)
    end)
end

--============================================================
-- WINDOW VISIBILITY
--============================================================

function WindowMethods:SetVisible(visible)
    if self.Destroyed then
        return
    end

    visible = not not visible

    if self.IsOpen == visible then
        return
    end

    self.IsOpen = visible
    self:_EndPointer()

    if self._RefreshMobile then
        self._RefreshMobile()
    end

    if visible then
        self.MainFrame.Visible = true

        Tween(self, self.WindowScale, Motion.Open, {
            Scale = 1
        }, "Visibility")

        Tween(self, self.MainFrame, Motion.Smooth, {
            GroupTransparency = 0
        }, "Visibility")
    else
        Tween(self, self.WindowScale, Motion.Close, {
            Scale = 0.94
        }, "Visibility")

        Tween(self, self.MainFrame, Motion.Close, {
            GroupTransparency = 1
        }, "Visibility", function()
            if not self.IsOpen then
                self.MainFrame.Visible = false
            end
        end)
    end
end

function WindowMethods:Open()
    self:SetVisible(true)
end

function WindowMethods:Close()
    self:SetVisible(false)
end

function WindowMethods:Toggle()
    self:SetVisible(not self.IsOpen)
end

function WindowMethods:SetTitle(text)
    self.TitleText = tostring(text)
    self.TitleLabel.Text = self.TitleText
end

function WindowMethods:UpdateBackground(assetInput)
    local image = FormatAssetId(assetInput)

    if image == "" then
        image = self.ThemeData.BackgroundImage
    end

    self.BgImage.Image = image
    self.BgImage.ImageTransparency = 1

    Tween(self, self.BgImage, Motion.Smooth, {
        ImageTransparency = self.BackgroundTransparency
    }, "Background")
end

function WindowMethods:SetBackgroundTransparency(value)
    self.BackgroundTransparency = math.clamp(
        tonumber(value) or 0.88,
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

function WindowMethods:CreateMobileButton(options)
    options = options or {}

    if self.MobileButton then
        self:_EndPointer()
        self.MobileButton:Destroy()
    end

    local theme = self.ThemeData

    local size = math.clamp(
        tonumber(options.Size) or 48,
        36,
        100
    )

    local mobile = Button(self.ScreenGui, {
        Name = "AreumMobileButton",

        AnchorPoint = Vector2.new(0, 0.5),

        Position = options.Position
            or UDim2.new(0, 15, 0.5, 0),

        Size = Offset(size, size),

        BackgroundColor3 = theme.Sidebar,
        BackgroundTransparency = 0.05,

        ZIndex = 100
    })

    Corner(mobile, options.Radius or 13)

    local border = Stroke(mobile, theme.Accent, 0.25)

    local scale = Create("UIScale", {
        Scale = 1
    }, mobile)

    local iconId = FormatAssetId(options.Icon)

    if iconId ~= "" then
        Create("ImageLabel", {
            Name = "Icon",

            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = Scale(0.5, 0.5),
            Size = Scale(0.62, 0.62),

            BackgroundTransparency = 1,

            Image = iconId,
            ImageColor3 = WHITE,
            ScaleType = Enum.ScaleType.Fit,

            ZIndex = 101
        }, mobile)
    else
        local icon = Label(
            mobile,
            options.Text or "A",
            Scale(1, 1),
            Offset(0, 0),
            theme.Accent:Lerp(WHITE, 0.25)
        )

        icon.Font = BOLD
        icon.TextSize = math.floor(size * 0.44)
        icon.TextXAlignment = Enum.TextXAlignment.Center
        icon.ZIndex = 101
    end

    local indicator = Create("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),

        Position = Scale(0.5, 0.93),
        Size = Offset(14, 3),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,

        ZIndex = 102
    }, mobile)

    Corner(indicator, 3)

    local moved = false

    mobile.InputBegan:Connect(function(input)
        if not IsPointer(input) then
            return
        end

        if self.Pointer then
            return
        end

        moved = false

        local start = input.Position
        local original = mobile.Position

        Tween(self, scale, Motion.Fast, {
            Scale = 0.9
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
            Tween(self, scale, Motion.Normal, {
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

    self._RefreshMobile = function()
        Tween(self, indicator, Motion.Normal, {
            Size = self.IsOpen
                and Offset(16, 3)
                or Offset(6, 3),

            BackgroundTransparency = self.IsOpen
                and 0
                or 0.4
        })

        Tween(self, border, Motion.Normal, {
            Transparency = self.IsOpen
                and 0.15
                or 0.65
        })
    end

    self._RefreshMobile()

    return mobile
end

--============================================================
-- WINDOW CREATION
--============================================================

function AreumUI:CreateWindow(config)
    config = config or {}

    local window = setmetatable({}, WindowMethods)

    window.TitleText = config.Title or "Areum Hub"

    window.CurrentThemeName = Themes[config.Theme]
        and config.Theme
        or "Violet"

    window.ThemeData = Themes[window.CurrentThemeName]

    window.ToggleKey = config.ToggleKey

    if window.ToggleKey == nil then
        window.ToggleKey = Enum.KeyCode.LeftControl
    end

    window.Animations = config.Animations ~= false

    window.BackgroundTransparency = math.clamp(
        tonumber(config.BackgroundTransparency) or 0.88,
        0,
        1
    )

    window.Connections = {}
    window.Pages = {}
    window.TabButtons = {}
    window.Tabs = {}

    window.Tweens = setmetatable({}, {
        __mode = "k"
    })

    window.Destroyed = false
    window.IsOpen = false
    window.ActiveTab = nil
    window.Pointer = nil

    local theme = window.ThemeData

    -- ScreenGui

    local gui = Create("ScreenGui", {
        Name = config.Name or "AreumUI",

        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ClipToDeviceSafeArea = false,

        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = config.DisplayOrder or 9999999
    }, config.Parent or GetParent())

    window.ScreenGui = gui

    local root = Create("Frame", {
        Name = "Root",

        Size = Scale(1, 1),
        BackgroundTransparency = 1
    }, gui)

    window.Root = root

    -- Main window

    local main = Create("CanvasGroup", {
        Name = "MainFrame",

        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = Scale(0.5, 0.5),
        Size = Offset(700, 460),

        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,

        GroupTransparency = 1,
        Visible = false
    }, root)

    window.MainFrame = main

    Corner(main, 13)

    Stroke(
        main,
        theme.Accent:Lerp(theme.Stroke, 0.65),
        0.25
    )

    Create("UIGradient", {
        Color = ColorSequence.new(
            theme.BackgroundGradient[1],
            theme.BackgroundGradient[2]
        ),

        Rotation = 120
    }, main)

    window.WindowScale = Create("UIScale", {
        Scale = 0.94
    }, main)

    -- Background

    local background = FormatAssetId(config.CustomBackground)

    window.BgImage = Create("ImageLabel", {
        Name = "Background",

        Size = Scale(1, 1),

        BackgroundTransparency = 1,

        Image = background ~= ""
            and background
            or theme.BackgroundImage,

        ImageTransparency = window.BackgroundTransparency,

        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 1
    }, main)

    Corner(window.BgImage, 13)

    -- Topbar

    local topbar = Create("Frame", {
        Name = "Topbar",

        Size = UDim2.new(1, 0, 0, 54),
        BackgroundTransparency = 1,

        ZIndex = 3
    }, main)

    local dragHandle = Create("Frame", {
        Name = "DragHandle",

        Size = UDim2.new(1, -56, 1, 0),
        BackgroundTransparency = 1
    }, topbar)

    local accent = Create("Frame", {
        Name = "Accent",

        Position = Offset(18, 17),
        Size = Offset(4, 20),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0
    }, dragHandle)

    Corner(accent, 3)

    local title = Label(
        dragHandle,
        window.TitleText,
        UDim2.new(1, -42, 1, 0),
        Offset(32, 0)
    )

    title.Font = BOLD
    title.TextSize = 19

    window.TitleLabel = title

    local close = Button(topbar, {
        Name = "Close",

        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = Offset(36, 36),

        BackgroundColor3 = theme.Row,

        Text = "×",
        TextSize = 23
    })

    Corner(close, 9)

    Interact(window, close, theme.Row, RGB(175, 48, 64))

    close.Activated:Connect(function()
        window:Close()
    end)

    Create("Frame", {
        Name = "Separator",

        Position = Offset(14, 53),
        Size = UDim2.new(1, -28, 0, 1),

        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.92,

        BorderSizePixel = 0,
        ZIndex = 3
    }, main)

    -- Sidebar

    local sidebar = Create("Frame", {
        Name = "Sidebar",

        Position = Offset(12, 65),
        Size = UDim2.new(0, 166, 1, -77),

        BackgroundColor3 = theme.Sidebar,
        BackgroundTransparency = 0.12,

        BorderSizePixel = 0,
        ZIndex = 2
    }, main)

    Corner(sidebar, 10)

    window.Sidebar = sidebar

    local tabs = Create("ScrollingFrame", {
        Name = "Tabs",

        Position = Offset(7, 7),
        Size = UDim2.new(1, -14, 1, -14),

        BackgroundTransparency = 1,
        BorderSizePixel = 0,

        ScrollBarThickness = 2,
        ScrollBarImageColor3 = theme.Accent,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollingDirection = Enum.ScrollingDirection.Y
    }, sidebar)

    window.TabContainer = tabs

    local tabLayout = Layout(tabs, 5)

    -- Content

    local content = Create("Frame", {
        Name = "Content",

        Position = Offset(190, 65),
        Size = UDim2.new(1, -202, 1, -77),

        BackgroundTransparency = 1,
        ClipsDescendants = true,

        ZIndex = 2
    }, main)

    window.ContentFrame = content

    -- Responsive layout

    local requestedSize = config.Size or Vector2.new(700, 460)

    local function Resize()
        local area = root.AbsoluteSize

        if area.X <= 0 or area.Y <= 0 then
            return
        end

        window:_EndPointer()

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

        local compact = width < 550

        window.Compact = compact

        if compact then
            sidebar.Position = Offset(10, 61)
            sidebar.Size = UDim2.new(1, -20, 0, 54)

            tabs.ScrollingDirection = Enum.ScrollingDirection.X
            tabs.AutomaticCanvasSize = Enum.AutomaticSize.X

            tabLayout.FillDirection = Enum.FillDirection.Horizontal

            content.Position = Offset(10, 124)
            content.Size = UDim2.new(1, -20, 1, -134)
        else
            sidebar.Position = Offset(12, 65)
            sidebar.Size = UDim2.new(0, 166, 1, -77)

            tabs.ScrollingDirection = Enum.ScrollingDirection.Y
            tabs.AutomaticCanvasSize = Enum.AutomaticSize.Y

            tabLayout.FillDirection = Enum.FillDirection.Vertical

            content.Position = Offset(190, 65)
            content.Size = UDim2.new(1, -202, 1, -77)
        end

        tabs.CanvasPosition = Vector2.zero

        for _, button in pairs(window.TabButtons) do
            button.Size = compact
                and Offset(130, 40)
                or UDim2.new(1, -3, 0, 42)
        end

        if window.MobileButton then
            local mobile = window.MobileButton

            local position = mobile.AbsolutePosition
                - root.AbsolutePosition

            local size = mobile.AbsoluteSize

            mobile.Position = Offset(
                math.clamp(
                    position.X,
                    0,
                    math.max(0, area.X - size.X)
                ),

                math.clamp(
                    position.Y + size.Y / 2,
                    size.Y / 2,
                    math.max(size.Y / 2, area.Y - size.Y / 2)
                )
            )
        end
    end

    window:_Connect(
        root:GetPropertyChangedSignal("AbsoluteSize"),
        Resize
    )

    Resize()

    window:_SetupInput()

    if config.Draggable ~= false then
        window:_MakeDraggable(dragHandle)
    end

    -- Mobile configuration

    local mobileConfig = config.MobileButton

    if mobileConfig == true then
        mobileConfig = {}
    end

    if typeof(mobileConfig) == "table"
        and mobileConfig.Enabled ~= false
        and (UIS.TouchEnabled or mobileConfig.MobileOnly == false) then

        window:CreateMobileButton(mobileConfig)
    end

    window:_Connect(gui.Destroying, function()
        window:Destroy(true)
    end)

    if config.StartOpen ~= false then
        window:Open()
    end

    return window
end

--============================================================
-- TAB SYSTEM
--============================================================

function WindowMethods:CreateTab(name, iconAssetId)
    name = tostring(name or "Tab")

    if self.Tabs[name] then
        return self.Tabs[name]
    end

    local tab = setmetatable({}, TabMethods)

    tab.Name = name
    tab.Window = self

    local theme = self.ThemeData

    local page = Create("ScrollingFrame", {
        Name = name,

        Size = Scale(1, 1),

        BackgroundTransparency = 1,
        BorderSizePixel = 0,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollBarThickness = 3,
        ScrollBarImageColor3 = theme.Accent,
        ScrollBarImageTransparency = 0.25,

        ScrollingDirection = Enum.ScrollingDirection.Y,

        Visible = false
    }, self.ContentFrame)

    Padding(page, 5, 4)
    Layout(page, 8)

    tab.Page = page

    local button = Button(self.TabContainer, {
        Name = name,

        BackgroundColor3 = theme.Accent,
        BackgroundTransparency = 1,

        Size = self.Compact
            and Offset(130, 40)
            or UDim2.new(1, -3, 0, 42)
    })

    Corner(button, 8)

    local indicator = Create("Frame", {
        Name = "Indicator",

        AnchorPoint = Vector2.new(0, 0.5),
        Position = Scale(0, 0.5),
        Size = Offset(3, 0),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0
    }, button)

    Corner(indicator, 3)

    local iconId = FormatAssetId(iconAssetId)
    local icon

    if iconId ~= "" then
        icon = Create("ImageLabel", {
            Name = "Icon",

            Position = UDim2.new(0, 12, 0.5, -9),
            Size = Offset(18, 18),

            BackgroundTransparency = 1,

            Image = iconId,
            ImageColor3 = theme.TextMuted
        }, button)
    end

    local left = icon and 40 or 14

    local text = Label(
        button,
        name,
        UDim2.new(1, -left - 8, 1, 0),
        Offset(left, 0),
        theme.TextMuted
    )

    tab.Button = button
    tab.Icon = icon
    tab.Label = text
    tab.Indicator = indicator

    button.MouseEnter:Connect(function()
        if self.ActiveTab ~= name then
            Tween(self, button, Motion.Fast, {
                BackgroundTransparency = 0.92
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

    self.Pages[name] = page
    self.TabButtons[name] = button
    self.Tabs[name] = tab

    if not self.ActiveTab then
        self:SelectTab(name)
    end

    return tab
end

function WindowMethods:SelectTab(name)
    local selected = self.Tabs[name]

    if not selected or self.ActiveTab == name then
        return
    end

    self:_EndPointer()

    local previous = self.Tabs[self.ActiveTab]
    local theme = self.ThemeData

    local function Style(tab, active)
        local color = active
            and theme.Accent:Lerp(WHITE, 0.35)
            or theme.TextMuted

        Tween(self, tab.Button, Motion.Normal, {
            BackgroundTransparency = active and 0.8 or 1
        }, "Selection")

        Tween(self, tab.Indicator, Motion.Smooth, {
            Size = Offset(3, active and 21 or 0)
        })

        Tween(self, tab.Label, Motion.Normal, {
            TextColor3 = color
        })

        if tab.Icon then
            Tween(self, tab.Icon, Motion.Normal, {
                ImageColor3 = color
            })
        end
    end

    if previous then
        previous.Page.Visible = false
        Style(previous, false)
    end

    self.ActiveTab = name

    selected.Page.Position = Offset(14, 0)
    selected.Page.Visible = true

    Tween(self, selected.Page, Motion.Smooth, {
        Position = Offset(0, 0)
    }, "Page")

    Style(selected, true)
end

--============================================================
-- SHARED COMPONENT ROW
--============================================================

function TabMethods:_Row(height, interactive)
    local window = self.Window
    local theme = window.ThemeData

    local properties = {
        Name = "Row",

        Size = UDim2.new(1, -4, 0, height),

        BackgroundColor3 = theme.Row,
        BackgroundTransparency = 0.08,

        BorderSizePixel = 0
    }

    local row

    if interactive then
        row = Button(self.Page, properties)

        Interact(
            window,
            row,
            theme.Row,
            theme.Row:Lerp(theme.Accent, 0.12)
        )
    else
        row = Create("Frame", properties, self.Page)
    end

    Corner(row, 9)
    Stroke(row, theme.Stroke, 0.35)

    return row
end

--============================================================
-- SECTION
--============================================================

function TabMethods:CreateSection(titleText)
    local theme = self.Window.ThemeData

    local section = Label(
        self.Page,
        titleText or "Section",
        UDim2.new(1, -8, 0, 32),
        Offset(0, 0),
        theme.Accent:Lerp(WHITE, 0.35)
    )

    section.Font = BOLD
    section.TextSize = 13

    Padding(section, 6, 0)

    return section
end

--============================================================
-- TOGGLE
--============================================================

function TabMethods:CreateToggle(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local state = options.Default == true

    local row = self:_Row(50, true)

    Label(
        row,
        options.Name or "Toggle",
        UDim2.new(1, -90, 1, 0),
        Offset(15, 0)
    )

    local switch = Create("Frame", {
        Name = "Switch",

        AnchorPoint = Vector2.new(1, 0.5),

        Position = UDim2.new(1, -15, 0.5, 0),
        Size = Offset(44, 24),

        BackgroundColor3 = RGB(51, 51, 61),
        BorderSizePixel = 0
    }, row)

    Corner(switch, 20)

    local knob = Create("Frame", {
        Name = "Knob",

        AnchorPoint = Vector2.new(0.5, 0.5),

        Size = Offset(18, 18),
        Position = UDim2.new(0, 12, 0.5, 0),

        BackgroundColor3 = WHITE,
        BorderSizePixel = 0
    }, switch)

    Corner(knob, 20)

    local function Render()
        Tween(window, switch, Motion.Normal, {
            BackgroundColor3 = state
                and theme.Accent
                or RGB(51, 51, 61)
        })

        Tween(window, knob, Motion.Normal, {
            Position = state
                and UDim2.new(1, -12, 0.5, 0)
                or UDim2.new(0, 12, 0.5, 0)
        })
    end

    local control = {}

    function control:Set(value, silent)
        value = value == true

        if state == value then
            return
        end

        state = value

        Render()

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

    Render()

    return control
end

--============================================================
-- BUTTON
--============================================================

function TabMethods:CreateButton(options)
    options = options or {}

    local theme = self.Window.ThemeData

    local row = self:_Row(48, true)

    Label(
        row,
        options.Name or "Button",
        UDim2.new(1, -62, 1, 0),
        Offset(15, 0)
    )

    local arrow = Label(
        row,
        "›",
        Offset(24, 32),
        UDim2.new(1, -38, 0.5, -16),
        theme.Accent:Lerp(WHITE, 0.35)
    )

    arrow.TextSize = 25
    arrow.TextXAlignment = Enum.TextXAlignment.Center

    row.Activated:Connect(function()
        Callback(options.Callback)
    end)

    return row
end

--============================================================
-- SYSTEM BUTTON
--============================================================

function TabMethods:CreateSystemButton(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local color = options.Color or theme.Accent

    local button = Button(self.Page, {
        Name = "SystemButton",

        Size = UDim2.new(1, -4, 0, 46),

        BackgroundColor3 = color,

        Text = options.Name or "System Action",

        Font = BOLD
    })

    local luminance = color.R * 0.299
        + color.G * 0.587
        + color.B * 0.114

    button.TextColor3 = luminance > 0.65
        and BLACK
        or WHITE

    Corner(button, 9)

    Interact(
        window,
        button,
        color,
        color:Lerp(WHITE, 0.12)
    )

    button.Activated:Connect(function()
        Callback(options.Callback)
    end)

    return button
end

--============================================================
-- TEXTBOX
--============================================================

function TabMethods:CreateTextBox(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local row = self:_Row(58, false)

    Label(
        row,
        options.Name or "TextBox",
        UDim2.new(0.43, -18, 1, 0),
        Offset(15, 0)
    )

    local box = Create("TextBox", {
        Name = "Input",

        AnchorPoint = Vector2.new(1, 0.5),

        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.new(0.56, -10, 0, 36),

        BackgroundColor3 = theme.Sidebar,

        Text = tostring(options.Default or ""),
        PlaceholderText = options.Placeholder or "Enter text...",

        PlaceholderColor3 = theme.TextMuted,
        TextColor3 = WHITE,

        TextSize = 13,
        Font = FONT,

        ClearTextOnFocus = false,

        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,

        BorderSizePixel = 0,
        ClipsDescendants = true
    }, row)

    Corner(box, 7)
    Padding(box, 10, 0)

    local border = Stroke(box, theme.Stroke, 0.3)

    box.Focused:Connect(function()
        Tween(window, border, Motion.Normal, {
            Color = theme.Accent,
            Transparency = 0
        })
    end)

    box.FocusLost:Connect(function(enterPressed)
        Tween(window, border, Motion.Normal, {
            Color = theme.Stroke,
            Transparency = 0.3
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

function TabMethods:CreateSlider(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData
    local page = self.Page

    local minimum = tonumber(options.Min) or 0
    local maximum = tonumber(options.Max) or 100
    local step = tonumber(options.Step) or 1

    if maximum < minimum then
        minimum, maximum = maximum, minimum
    end

    if step <= 0 then
        step = 1
    end

    local range = maximum - minimum
    local current

    local row = self:_Row(78, false)

    Label(
        row,
        options.Name or "Slider",
        UDim2.new(0.7, -15, 0, 36),
        Offset(15, 2)
    )

    local valueLabel = Label(
        row,
        "",
        UDim2.new(0.3, -15, 0, 36),
        UDim2.new(0.7, 0, 0, 2),
        theme.Accent:Lerp(WHITE, 0.35)
    )

    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Font = BOLD

    local hitbox = Button(row, {
        Name = "SliderHitbox",

        Position = Offset(16, 34),
        Size = UDim2.new(1, -32, 0, 40),

        BackgroundTransparency = 1
    })

    local track = Create("Frame", {
        Name = "Track",

        AnchorPoint = Vector2.new(0, 0.5),

        Position = Scale(0, 0.5),
        Size = UDim2.new(1, 0, 0, 6),

        BackgroundColor3 = theme.Row:Lerp(WHITE, 0.14),

        BorderSizePixel = 0
    }, hitbox)

    Corner(track, 6)

    local fill = Create("Frame", {
        Name = "Fill",

        Size = Scale(0, 1),

        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0
    }, track)

    Corner(fill, 6)

    local knob = Create("Frame", {
        Name = "Knob",

        AnchorPoint = Vector2.new(0.5, 0.5),

        Position = Scale(1, 0.5),
        Size = Offset(15, 15),

        BackgroundColor3 = WHITE,
        BorderSizePixel = 0
    }, fill)

    Corner(knob, 20)
    Stroke(knob, theme.Accent, 0.15)

    local control = {}

    local function Normalize(value)
        value = math.clamp(value, minimum, maximum)

        if value == maximum then
            return maximum
        end

        local rounded = minimum
            + math.round((value - minimum) / step) * step

        return math.clamp(
            math.round(rounded * 1000000) / 1000000,
            minimum,
            maximum
        )
    end

    function control:Set(value, silent, instant)
        value = Normalize(tonumber(value) or minimum)

        if current == value then
            return
        end

        current = value

        local ratio = range > 0
            and (current - minimum) / range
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

        local ratio = math.clamp(
            (input.Position.X - track.AbsolutePosition.X) / width,
            0,
            1
        )

        control:Set(
            minimum + ratio * range,
            options.CallbackOnRelease == true,
            true
        )
    end

    local dragging = false

    hitbox.InputBegan:Connect(function(input)
        if not IsPointer(input) then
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
                    Size = Offset(15, 15)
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
            Size = Offset(19, 19)
        })

        Update(input)
    end)

    function control:Destroy()
        if dragging then
            window:_EndPointer()
        end

        row:Destroy()
    end

    control:Set(options.Default or minimum, true, true)

    return control
end

--============================================================
-- INFOBOX
--============================================================

function TabMethods:CreateInfoBox(options)
    options = options or {}

    local theme = self.Window.ThemeData

    local row = self:_Row(0, false)

    row.AutomaticSize = Enum.AutomaticSize.Y

    Padding(row, 15, 13)
    Layout(row, 6)

    local title = Label(
        row,
        options.Name or "Info",
        UDim2.new(1, 0, 0, 20),
        Offset(0, 0)
    )

    title.Font = BOLD
    title.LayoutOrder = 1

    local description = Label(
        row,
        options.Text or "Information",
        UDim2.new(1, 0, 0, 0),
        Offset(0, 0),
        theme.TextMuted:Lerp(WHITE, 0.2)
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

function TabMethods:CreateDropdown(options)
    options = options or {}

    local window = self.Window
    local theme = window.ThemeData

    local items = table.clone(options.Items or {})
    local selected = options.Default or items[1]

    local opened = false
    local entries = {}

    local row = self:_Row(52, false)

    row.ClipsDescendants = true

    local header = Button(row, {
        Name = "Header",

        Size = UDim2.new(1, 0, 0, 52),
        BackgroundTransparency = 1
    })

    Label(
        header,
        options.Name or "Dropdown",
        UDim2.new(0.48, -15, 1, 0),
        Offset(15, 0)
    )

    local badge = Label(
        header,
        selected or "Select",
        UDim2.new(0.52, -45, 1, 0),
        UDim2.new(0.48, 0, 0, 0),
        theme.Accent:Lerp(WHITE, 0.35)
    )

    badge.TextXAlignment = Enum.TextXAlignment.Right

    local arrow = Label(
        header,
        "›",
        Offset(24, 24),
        UDim2.new(1, -34, 0.5, -12)
    )

    arrow.TextXAlignment = Enum.TextXAlignment.Center
    arrow.TextSize = 22
    arrow.Rotation = 90

    local list = Create("ScrollingFrame", {
        Name = "Options",

        Position = Offset(8, 52),
        Size = UDim2.new(1, -16, 1, -60),

        BackgroundTransparency = 1,
        BorderSizePixel = 0,

        CanvasSize = Offset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,

        ScrollBarThickness = 2,
        ScrollBarImageColor3 = theme.Accent,

        ScrollingDirection = Enum.ScrollingDirection.Y,

        Visible = false
    }, row)

    Layout(list, 4)

    local control = {}

    local function RefreshSelection()
        badge.Text = tostring(selected or "Select")

        for _, entry in ipairs(entries) do
            local active = entry.Value == selected

            Tween(window, entry.Button, Motion.Fast, {
                BackgroundTransparency = active and 0.8 or 1,

                TextColor3 = active
                    and theme.Accent:Lerp(WHITE, 0.35)
                    or theme.TextMuted:Lerp(WHITE, 0.2)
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
            and 60 + visibleItems * 40
            or 52

        if opened then
            list.Visible = true
        end

        Tween(window, arrow, Motion.Normal, {
            Rotation = opened and 270 or 90
        })

        Tween(window, row, Motion.Smooth, {
            Size = UDim2.new(1, -4, 0, height)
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

                Size = UDim2.new(1, -4, 0, 36),

                BackgroundColor3 = theme.Accent,
                BackgroundTransparency = 1,

                Text = tostring(item),
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,

                LayoutOrder = index
            })

            Corner(itemButton, 6)
            Padding(itemButton, 10, 0)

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
-- CLEANUP
--============================================================

function WindowMethods:Destroy(fromGui)
    if self.Destroyed then
        return
    end

    self.Destroyed = true
    self.Pointer = nil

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
    table.clear(self.TabButtons)
    table.clear(self.Tabs)

    self._RefreshMobile = nil

    self.MobileButton = nil
    self.ScreenGui = nil
    self.MainFrame = nil

    self.Root = nil
    self.Sidebar = nil
    self.ContentFrame = nil
    self.TabContainer = nil
    self.TitleLabel = nil
    self.WindowScale = nil
    self.BgImage = nil
end

--============================================================
-- RETURN LIBRARY
--============================================================

return AreumUI