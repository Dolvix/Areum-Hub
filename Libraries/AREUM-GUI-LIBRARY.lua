-- Areum UI 415 | Client-side Luau
-- This module exports AreumUI. Load the module before creating a window.
-- Window methods manage navigation and visibility. Tab methods create controls.
-- For an embedded example with no HTTP dependency, use AREUM-STANDALONE.lua.

local AreumUI = {
    Version = "416",
    Themes = {},
    Icons = {},
}

local Window, Tab = {}, {}

Window.__index, Tab.__index = Window, Tab
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local fromOffset, fromScale, udim2 = UDim2.fromOffset, UDim2.fromScale, UDim2.new
local rgb, hex = Color3.fromRGB, Color3.fromHex
local white = hex("FAFAFF")
local center = Vector2.new(0.5, 0.5)

-- Theme palettes and background assets
-- ------------------------------------------------------------------------

local function theme(name, image, top, bottom, side, row, edge, accent)
    local themeData = {
        Image = image ~= "" and "rbxassetid://" .. image or "",
        Background = hex(top),
        Gradient = hex(bottom),
        Sidebar = hex(side),
        Row = hex(row),
        Stroke = hex(edge),
        Accent = hex(accent)
    }
    themeData.Hover = themeData.Row:Lerp(themeData.Accent, 0.16)
    themeData.Light = themeData.Accent:Lerp(white, 0.38)
    -- Tint the text while keeping enough contrast against dark panels.
    themeData.Text = themeData.Accent:Lerp(white, 0.68)
    themeData.TextMuted = themeData.Text:Lerp(themeData.Sidebar, 0.20)
    themeData.Placeholder = themeData.Light:Lerp(themeData.Sidebar, 0.18)
    themeData.BackgroundImage = themeData.Image
    themeData.BackgroundGradient = {themeData.Background, themeData.Gradient}
    AreumUI.Themes[name] = themeData
end

theme("Cosmo", "", "000000", "000000", "101010", "191919", "484848", "E4E4E4")
AreumUI.Themes.Cosmo.Text = hex("F7F7F7")
AreumUI.Themes.Cosmo.TextMuted = hex("BCBCBC")
AreumUI.Themes.Cosmo.Light = hex("FFFFFF")
AreumUI.Themes.Cosmo.Placeholder = hex("ADADAD")
AreumUI.Themes.Cosmo.Hover = hex("303030")
theme("Violet", "14731252126", "241B38", "100F1B", "1C182A", "2C263C", "594975", "AC84FF")
theme("Ocean", "9544622638", "142D47", "0B1423", "122437", "20364F", "385C80", "62C8FF")
theme("Crimson", "92523071261344", "371823", "180E15", "2C151E", "42232F", "72394B", "FF788B")
theme("Sakura", "17070917034", "45273D", "211421", "361E32", "4B2D44", "835373", "FFA4D7")
theme("Void", "128985227018816", "17171A", "050507", "141416", "232327", "404047", "EEEEF6")
theme("Noise", "79071105946443", "404048", "1D1D23", "292930", "393942", "60606B", "D0D0E0")
theme("Xmas", "4451397330", "163E31", "0A1D1B", "451E28", "203D34", "43705B", "88E6AC")

-- Asset and widget helpers
-- ------------------------------------------------------------------------

local function formatAssetId(value)
    local s = tostring(value or ""):gsub("%s+", "")
    if s:match("^rbxasset://") then
        return s
    end
    local id = s:match("^%d+$") or s:match("^rbxassetid://(%d+)$")
        or s:match("[?&]id=(%d+)") or s:match("/library/(%d+)") or s:match("/asset/(%d+)") or s:match("/catalog/(%d+)")
    return id and "rbxassetid://" .. id or ""
end

-- Local one-shot effects. Each sound cleans itself up, even if its asset fails to load.
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local CLICK_SOUND = "rbxassetid://139719503904449"

local function playEffect(asset, volume)
    local sound = Instance.new("Sound")
    sound.Name = "AreumEffect"
    sound.SoundId = asset
    sound.Volume = volume
    sound.Parent = SoundService
    sound.Ended:Once(function()
        sound:Destroy()
    end)
    Debris:AddItem(sound, 10)
    sound:Play()
end

local function playClick()
    playEffect(CLICK_SOUND, 0.35)
end

local function create(kind, parent, properties)
    local object = Instance.new(kind)
    if object:IsA("GuiObject") then
        object.BorderSizePixel = 0
        object.BackgroundTransparency = 1
    end
    if object:IsA("TextButton") or object:IsA("TextLabel") or object:IsA("TextBox") then
        object.Text, object.TextColor3, object.TextSize, object.Font = "", white, 14, Enum.Font.GothamMedium
        object.TextTruncate = Enum.TextTruncate.AtEnd
        if object:IsA("TextButton") then
            object.AutoButtonColor = false
        end
    end
    for k, v in pairs(properties or {}) do
        object[k] = v
    end
    -- The launcher handles its own click so repositioning it stays silent.
    if object:IsA("GuiButton") and object.Name ~= "Launcher" and object.Name ~= "SliderTrack" then
        object.Activated:Connect(playClick)
    end
    object.Parent = parent
    return object
end

local function rounded(object, radius)
    create("UICorner", object, {
        CornerRadius = UDim.new(0, radius or 9)
    })
    return object
end

function Window:_label(parent, text, pos, size, role)
    local label = create("TextLabel", parent, {
        Text = tostring(text),
        Position = pos,
        Size = size,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    self:_bindColor(label, "TextColor3", role or "Text")
    return label
end

local function list(parent, gap)
    return create("UIListLayout", parent, {
        Padding = UDim.new(0, gap),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
end

local function pad(parent, x, y)
    local h, v = UDim.new(0, x), UDim.new(0, y)
    create("UIPadding", parent, {
        PaddingLeft = h,
        PaddingRight = h,
        PaddingTop = v,
        PaddingBottom = v
    })
end

local function invokeCallback(callback, ...)
    if type(callback) ~= "function" then
        return
    end
    task.spawn(function(...)
        local ok, err = pcall(callback, ...)
        if not ok then
            warn("[AreumUI]", err)
        end
    end, ...)
end

local function isPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
-- One active tween per property. Cancelled transitions cannot run stale completions.

-- Animation and color bindings
-- ------------------------------------------------------------------------

function Window:_tween(object, key, value, seconds, done, style, direction)
    if self.Destroyed then
        return
    end
    local active = self.moves[object]
    if not active then
        active = {}
        self.moves[object] = active
    end
    local old = active[key]
    if old then
        active[key] = nil
        old:Cancel()
        old:Destroy()
    end
    if not self.Animations or seconds == 0 or object[key] == value then
        object[key] = value
        if done then
            done()
        end
        return
    end
    local timing = TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quart,
        direction or Enum.EasingDirection.Out)
    local tween = TweenService:Create(object, timing, {
        [key] = value
    })
    active[key] = tween
    tween.Completed:Once(function(state)
        if active[key] ~= tween then
            return
        end
        active[key] = nil
        tween:Destroy()
        if not self.Destroyed and state == Enum.PlaybackState.Completed and done then
            done()
        end
    end)
    tween:Play()
end
-- Explicit bindings preserve user-specified colors and the selected control state.

function Window:_bindColor(object, key, role)
    local map = self.colors[object]
    if not map then
        -- Keep a strong reference even when only the GUI hierarchy owns the widget.
        map = {}
        self.colors[object] = map
        object.Destroying:Once(function()
            self.colors[object] = nil
            local active = self.moves[object]
            if active then
                self.moves[object] = nil
                for property, tween in pairs(active) do
                    active[property] = nil
                    tween:Cancel()
                    tween:Destroy()
                end
            end
        end)
    end
    map[key] = role
    object[key] = type(role) == "function" and role(self.ThemeData) or self.ThemeData[role]
end

function Window:_addStroke(object)
    self:_bindColor(create("UIStroke", object, {
        Transparency = 0.4,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }), "Color", "Stroke")
end

function Window:_styleSurface(object)
    rounded(object, 9)
    self:_bindColor(object, "BackgroundTransparency", function(data)
        return data == AreumUI.Themes.Cosmo and 0.26 or 0.04
    end)
    self:_addStroke(object)
    if not object:IsA("GuiButton") then
        self:_bindColor(object, "BackgroundColor3", "Row")
        return object
    end
    local hovered, pressed = false, false

    local function color(themeData)
        if pressed then
            return themeData.Hover:Lerp(white, 0.09)
        end
        return hovered and themeData.Hover or themeData.Row
    end
    self:_bindColor(object, "BackgroundColor3", color)

    local function paint()
        self:_tween(object, "BackgroundColor3", color(self.ThemeData), 0.13)
    end
    object.MouseEnter:Connect(function()
        hovered = true
        paint()
    end)
    object.MouseLeave:Connect(function()
        hovered = false
        pressed = false
        paint()
    end)
    object.InputBegan:Connect(function(input)
        if isPointer(input) then
            pressed = true
            paint()
        end
    end)
    object.InputEnded:Connect(function(input)
        if isPointer(input) then
            pressed = false
            if input.UserInputType == Enum.UserInputType.Touch then
                hovered = false
            end
            paint()
        end
    end)
    return object
end
-- Local vector glyphs on a 24 x 24 grid. A single path may contain several strokes.

-- Image presets. Preserve the old Snow name and both spellings of Snowflake.
local iconIds = {
    Bolt = "78448098168568",
    Check = "77216915657818",
    Clock = "96714408085433",
    Close = "82404346839314",
    Code = "140013014943385",
    Collapse = "103494810784091",
    Diamond = "131786670465710",
    Expand = "126811543057236",
    Eye = "7035631382",
    Folder = "137882818389597",
    Grid = "134855699168308",
    Heart = "125373934805238",
    Home = "130068439240504",
    Info = "76311199408449",
    List = "1365082797",
    Menu = "83336503449219",
    Minus = "82235228007110",
    Moon = "15606171585",
    Plus = "97347592181196",
    Search = "112577361513774",
    Settings = "7059346373",
    Snowflake = "105536589543550",
    Star = "138880939782808",
    Sun = "8509432937",
    User = "81489458260315"
}

for name, id in pairs(iconIds) do
    AreumUI.Icons[name] = "rbxassetid://" .. id
end

local function icon(parent, name, size, color)
    if name == "Snow" or name == "Snowflace" then
        name = "Snowflake"
    end
    local image = AreumUI.Icons[name] or formatAssetId(name)
    return create("ImageLabel", parent, {
        Name = "Icon",
        AnchorPoint = center,
        Position = fromScale(0.5, 0.5),
        Size = fromOffset(size, size),
        BackgroundTransparency = 1,
        Image = image ~= "" and image or AreumUI.Icons.Grid,
        ImageColor3 = color,
        ScaleType = Enum.ScaleType.Fit
    })
end

-- Show the correct artwork immediately, with a small centered tap animation.
function Window:_setChevron(image, expanded)
    image.Image = expanded and AreumUI.Icons.Collapse or AreumUI.Icons.Expand
    local pulse = image:FindFirstChildOfClass("UIScale") or create("UIScale", image, {})
    pulse.Scale = 0.83
    self:_tween(pulse, "Scale", 1, 0.2)
end

-- Notifications
-- ------------------------------------------------------------------------
-- Window:Notify({Title = "Saved", Description = "Changes applied.", Icon = "Check", Duration = 4})
-- Slot movement is independent of each card's entry and exit animations.
local TextService = game:GetService("TextService")
local NOTIFICATION_SOUND = "rbxassetid://107089652181213"
local CARD_MARGIN, CARD_GAP, CARD_WIDTH = 16, 10, 344

local function measureNotice(notice, width)
    if notice.description == "" then return 56 end
    local bounds = TextService:GetTextSize(
        notice.description, 14, Enum.Font.Gotham, Vector2.new(math.max(1, width - 36), 10000)
    )
    return 62 + math.max(18, bounds.Y)
end

function Window:_layoutNotices()
    if self.Destroyed then return end
    local area = self.Root.AbsoluteSize
    if area.X <= 0 or area.Y <= 0 then return end

    local width = math.min(CARD_WIDTH, math.max(1, area.X - 2 * CARD_MARGIN))
    local room = math.max(80, area.Y - 2 * CARD_MARGIN)
    local used = 0

    -- Queue overflow instead of expiring cards above the top edge of the screen.
    local function heightOf(notice)
        if notice.width ~= width then
            notice.width = width
            notice.measured = measureNotice(notice, width)
        end
        return math.min(room, notice.measured)
    end

    for _, notice in ipairs(self.notices) do
        used += heightOf(notice) + CARD_GAP
    end
    while #self.waiting > 0 do
        local nextNotice = self.waiting[1]
        local height = heightOf(nextNotice)
        if used + height > room then break end
        table.remove(self.waiting, 1)
        table.insert(self.notices, nextNotice)
        used += height + CARD_GAP
    end

    local offset = CARD_MARGIN
    for i = #self.notices, 1, -1 do
        local notice = self.notices[i]
        local height = heightOf(notice)
        local target = udim2(1, -CARD_MARGIN, 1, -offset)
        if not notice.slot then
            self:_showNotice(notice, target, width, height)
        else
            notice.slot.Size = fromOffset(width, height)
            if notice.target ~= target then
                self:_tween(notice.slot, "Position", target, 0.32)
            end
        end
        notice.target = target
        offset += height + CARD_GAP
    end
end

function Window:_dismissNotice(notice)
    if self.Destroyed or notice.closing then return end
    notice.closing = true
    if notice.timer then
        task.cancel(notice.timer)
        notice.timer = nil
    end

    if not notice.slot then
        local queued = table.find(self.waiting, notice)
        if queued then table.remove(self.waiting, queued) end
        self:_layoutNotices()
        return
    end

    self:_tween(notice.card, "Position", fromOffset(32, 0), 0.2)
    self:_tween(notice.card, "GroupTransparency", 1, 0.2, function()
        local index = table.find(self.notices, notice)
        if index then table.remove(self.notices, index) end
        notice.slot:Destroy()
        notice.slot, notice.card = nil, nil
        self:_layoutNotices()
    end)
end

function Window:_showNotice(notice, target, width, height)
    local slot = create("Frame", self.Root, {
        Name = "Notification",
        AnchorPoint = Vector2.new(1, 1),
        Size = fromOffset(width, height),
        Position = target,
        ZIndex = 50
    })
    local card = create("CanvasGroup", slot, {
        Size = fromScale(1, 1),
        Position = fromOffset(40, 8),
        GroupTransparency = 1
    })
    notice.slot, notice.card = slot, card

    -- Only the group opacity is animated. Theme colors belong to the inner panel.
    local surface = rounded(create("Frame", card, {
        Position = fromOffset(1, 1),
        Size = udim2(1, -2, 1, -2),
        BackgroundTransparency = 0.02
    }), 13)
    self:_bindColor(surface, "BackgroundColor3", function(themeData)
        return themeData.Sidebar:Lerp(themeData.Row, 0.55)
    end)
    self:_addStroke(surface)

    local titleLeft = 16
    if notice.image then
        local image = icon(surface, notice.image, 20, white)
        image.Position = fromOffset(26, 25)
        if notice.image == AreumUI.Icons.Star then
            image.ImageColor3 = hex("FFFFFF")
        elseif notice.preset then
            self:_bindColor(image, "ImageColor3", "Light")
        end
        titleLeft = 45
    end

    local heading = self:_label(surface, notice.title, fromOffset(titleLeft, 13),
        udim2(1, -titleLeft - 46, 0, 24), "Text")
    heading.Font = Enum.Font.GothamBold
    heading.TextSize = 15

    if notice.description ~= "" then
        local body = self:_label(surface, notice.description, fromOffset(16, 41),
            udim2(1, -32, 1, -57), "TextMuted")
        body.TextWrapped = true
        body.Font = Enum.Font.Gotham
        body.TextYAlignment = Enum.TextYAlignment.Top
    end

    local close = create("TextButton", surface, {
        Name = "Dismiss",
        Size = fromOffset(40, 40),
        Position = udim2(1, -42, 0, 5)
    })
    local cross = icon(close, "Close", 14, white)
    self:_bindColor(cross, "ImageColor3", "TextMuted")
    close.Activated:Connect(function()
        self:_dismissNotice(notice)
    end)

    local track = rounded(create("Frame", surface, {
        Position = udim2(0, 15, 1, -9),
        Size = udim2(1, -30, 0, 2),
        BackgroundTransparency = 0.35
    }), 2)
    self:_bindColor(track, "BackgroundColor3", "Stroke")
    local meter = rounded(create("Frame", track, {
        Size = fromScale(1, 1),
        BackgroundTransparency = 0
    }), 2)
    self:_bindColor(meter, "BackgroundColor3", "Accent")

    self:_tween(card, "Position", fromOffset(0, 0), 0.32)
    self:_tween(card, "GroupTransparency", 0, 0.24)
    playEffect(NOTIFICATION_SOUND, 0.48)

    -- Lifetime starts when a queued card becomes visible, even with motion disabled.
    if self.Animations then
        TweenService:Create(meter, TweenInfo.new(notice.duration, Enum.EasingStyle.Linear), {
            Size = fromScale(0, 1)
        }):Play()
    end
    notice.timer = task.delay(notice.duration, function()
        notice.timer = nil
        self:_dismissNotice(notice)
    end)
end

function Window:Notify(options)
    if self.Destroyed then return end
    options = options or {}
    local named = options.Icon
    if named == "Snow" or named == "Snowflace" then named = "Snowflake" end
    local preset = AreumUI.Icons[named]
    local image = preset or formatAssetId(named)
    local notice = {
        title = tostring(options.Title or "Notification"),
        description = tostring(options.Description or options.Text or ""),
        image = image ~= "" and image or nil,
        preset = preset ~= nil,
        duration = math.clamp(tonumber(options.Duration or options.Lifetime) or 5, 0.5, 3600)
    }
    table.insert(self.waiting, notice)
    self:_layoutNotices()
    return {
        Dismiss = function()
            self:_dismissNotice(notice)
        end
    }
end

Window.CreateNotification = Window.Notify

-- Theme selection
-- ------------------------------------------------------------------------

-- Draw in unscaled window coordinates so the network follows the opening tween.
function Window:_refreshCosmo()
    if self.CosmoConnection then
        self.CosmoConnection:Disconnect()
        self.CosmoConnection = nil
    end
    if self.Destroyed or self.CurrentThemeName ~= "Cosmo" or not self.IsOpen or self.Collapsed then
        if self.CosmoLayer then self.CosmoLayer:Destroy() end
        self.CosmoLayer, self.CosmoDraw = nil, nil
        return
    end

    if not self.CosmoLayer then
        local layer = create("Frame", self.MainFrame, {
            Name = "CosmoNetwork", Size = fromScale(1, 1), ZIndex = 2, ClipsDescendants = true,
        })
        self.CosmoLayer = layer
        local dots, edges = {}, {}
        local columns, rows, elapsed = 0, 0, 0
        local function connect(a, b)
            local line = create("Frame", layer, {
                Name = "Link", AnchorPoint = center, BackgroundColor3 = hex("D0D0D0"),
                Size = fromOffset(1, 1), ZIndex = 1,
            })
            edges[#edges + 1] = {a = a, b = b, line = line}
        end

        -- Only adjacent cells can link. Reuse the same instances between frames.
        local function populate(cols, count)
            layer:ClearAllChildren()
            table.clear(dots)
            table.clear(edges)
            columns, rows = cols, count
            local rng = Random.new(1428)
            for y = 1, rows do
                for x = 1, columns do
                    local i = #dots + 1
                    local size = rng:NextInteger(2, 4)
                    local dot = rounded(create("Frame", layer, {
                        Name = "Point", AnchorPoint = center, Size = fromOffset(size, size),
                        ZIndex = 2, BackgroundColor3 = hex("FFFFFF"),
                    }), 4)
                    local point = {
                        dot = dot, x = x - 0.5 + rng:NextNumber(-0.25, 0.25),
                        y = y - 0.5 + rng:NextNumber(-0.25, 0.25),
                        speed = rng:NextNumber(0.14, 0.31), phase = rng:NextNumber(0, math.pi * 2),
                    }
                    dots[i] = point
                    if x > 1 then connect(point, dots[i - 1]) end
                    if y > 1 then connect(point, dots[i - columns]) end
                    if x > 1 and y > 1 then
                        if rng:NextNumber() < 0.5 then
                            connect(point, dots[i - columns - 1])
                        else
                            connect(dots[i - 1], dots[i - columns])
                        end
                    end
                end
            end
        end

        self.CosmoDraw = function(dt)
            local size = self.ExpandedSize or self.MainFrame.Size
            local w, h = size.X.Offset, size.Y.Offset
            if w < 1 or h < 1 then return end
            local cols = math.clamp(math.round(w / 86), 4, 10)
            local count = math.clamp(math.round(h / 82), 3, 7)
            if cols ~= columns or count ~= rows then populate(cols, count) end
            elapsed += math.min(dt, 0.1)
            local width, height = w / cols, h / count
            for _, point in ipairs(dots) do
                local phase = elapsed * point.speed + point.phase
                point.px = (point.x + 0.24 * math.cos(phase)) * width
                point.py = (point.y + 0.24 * math.sin(phase * 1.17)) * height
                point.dot.Position = fromOffset(point.px, point.py)
                point.dot.BackgroundTransparency = 0.32 + 0.17 * math.sin(phase * 2)
            end
            local radius = 1.58 * math.max(width, height)
            for _, edge in ipairs(edges) do
                local a, b, line = edge.a, edge.b, edge.line
                local dx, dy = b.px - a.px, b.py - a.py
                local length = math.sqrt(dx * dx + dy * dy)
                local visible = length < radius
                if line.Visible ~= visible then line.Visible = visible end
                if visible then
                    line.Position = fromOffset(a.px + dx / 2, a.py + dy / 2)
                    line.Size = fromOffset(length, 1)
                    line.Rotation = math.deg(math.atan2(dy, dx))
                    line.BackgroundTransparency = 1 - 0.48 * (1 - length / radius)
                end
            end
        end
    end
    self.CosmoDraw(0)
    if not self.Animations then return end
    local pending = 0
    self.CosmoConnection = game:GetService("RunService").PreRender:Connect(function(dt)
        if not self.ScreenGui.Enabled then return end
        pending += dt
        if pending < 1 / 30 then return end
        self.CosmoDraw(pending)
        pending = 0
    end)
end

function Window:GetThemes()
    local names = {}
    for name in pairs(AreumUI.Themes) do
        if name ~= "Cosmo" or self.ShowPremiumThemes then table.insert(names, name) end
    end
    table.sort(names)
    return names
end

function Window:GetTheme()
    return self.CurrentThemeName
end

function Window:UpdateBackground(value)
    if self.CurrentThemeName == "Cosmo" then return false end
    self.CustomBackground = formatAssetId(value)
    local background = self.BgImage
    background.Image = self.CustomBackground ~= "" and self.CustomBackground or self.ThemeData.Image
    background.ImageTransparency = 1
    self:_tween(background, "ImageTransparency", self.BackgroundTransparency, 0.32)
end

function Window:ResetBackground()
    self:UpdateBackground("")
end

function Window:SetBackgroundPreset(name)
    if name ~= "Cosmo" and AreumUI.Themes[name] then
        self:UpdateBackground(AreumUI.Themes[name].Image)
    end
end

function Window:SetBackgroundTransparency(value)
    if self.CurrentThemeName == "Cosmo" then return false end
    self.BackgroundTransparency = math.clamp(tonumber(value) or 0.65, 0, 1)
    self:_tween(self.BgImage, "ImageTransparency", self.BackgroundTransparency, 0.12)
end

function Window:SetTheme(name)
    local themeData = AreumUI.Themes[name]
    if self.Destroyed or not themeData then
        return false
    end
    if name == "Cosmo" and not self.Premium then return false end
    self.CurrentThemeName, self.ThemeData = name, themeData
    self.BgImage.Visible = name ~= "Cosmo"
    if name == "Cosmo" then self.CustomBackground = "" end
    self.BackgroundGradient.Color = ColorSequence.new(themeData.Background, themeData.Gradient)
    for object, map in pairs(self.colors) do
        if object.Parent then
            for key, role in pairs(map) do
                self:_tween(object, key, type(role) == "function" and role(themeData) or themeData[role], 0.24)
            end
        end
    end
    if self.CustomBackground == "" then
        self:ResetBackground()
    end
    self:_refreshSnow()
    self:_refreshCosmo()
    return true
end
-- Reuse each flake until the window stops displaying the seasonal effect.

-- Seasonal effects
-- ------------------------------------------------------------------------

function Window:_refreshSnow()
    local enabled = not self.Destroyed and self.IsOpen and not self.Collapsed and self.SnowEnabled
    and self.Animations and self.CurrentThemeName == "Xmas"
    if not enabled then
        local layer = self.SnowLayer
        self.SnowLayer = nil
        for _, tween in pairs(self.falls) do
            tween:Cancel()
            tween:Destroy()
        end
        table.clear(self.falls)
        if layer then
            layer:Destroy()
        end
        return
    end
    if self.SnowLayer then
        return
    end
    local layer = create("Frame", self.MainFrame, {
        Name = "Snow",
        Size = fromScale(1, 1),
        ClipsDescendants = true,
        ZIndex = 7,
        Active = false
    })
    self.SnowLayer = layer
    local random = Random.new()
    for i = 1, self.SnowCount do
        local flake = icon(layer, "Snowflake", random:NextInteger(10, 16), hex("E3F4FF"))
        flake.Visible = false
        flake.ImageTransparency = random:NextNumber(0.32, 0.68)
        local function fall()
            if self.SnowLayer ~= layer then
                return
            end
            local x = random:NextNumber(0.02, 0.98)
            flake.Position = udim2(x, 0, 0, -12)
            flake.Visible = true
            flake.Rotation = random:NextInteger(0, 180)
            local tween = TweenService:Create(flake, TweenInfo.new(random:NextNumber(5, 10), Enum.EasingStyle.Linear), {
                Position = udim2(x + random:NextNumber(-0.09, 0.09), 0, 1, 12),
                Rotation = flake.Rotation + 165
            })
            self.falls[i] = tween
            tween.Completed:Once(function(state)
                if self.SnowLayer ~= layer then
                    return
                end
                self.falls[i] = nil
                tween:Destroy()
                if state == Enum.PlaybackState.Completed then
                    task.defer(fall)
                end
            end)
            tween:Play()
        end
        task.delay((i - 1) * 4 / self.SnowCount, fall)
    end
end

function Window:SetSnowEnabled(on)
    self.SnowEnabled = on == true
    self:_refreshSnow()
    self:_refreshCosmo()
end

function Window:SetAnimations(on)
    self.Animations = on == true
    self:_refreshSnow()
    self:_refreshCosmo()
end

function Window:SetTitle(text)
    self.TitleText = tostring(text)
    self.TitleLabel.Text = self.TitleText
end

-- Mouse and touch input
-- ------------------------------------------------------------------------

function Window:_finishDrag()
    local dragState = self.drag
    self.drag = nil
    if dragState and dragState.finish then
        dragState.finish()
    end
end

function Window:_connect(signal, callback)
    table.insert(self.Connections, signal:Connect(callback))
end

function Window:_connectInput()

    self:_connect(UserInputService.InputChanged, function(input)
        local dragState = self.drag
        if not dragState then
            return
        end
        if dragState.input.UserInputType == Enum.UserInputType.Touch then
            if input ~= dragState.input then
                return
            end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        dragState.move(input)
    end)

    self:_connect(UserInputService.InputEnded, function(input)
        local dragState = self.drag
        if dragState and (input == dragState.input or (input.UserInputType == Enum.UserInputType.MouseButton1 and dragState.input.UserInputType == input.UserInputType)) then
            self:_finishDrag()
        end
    end)

    self:_connect(UserInputService.WindowFocusReleased, function()
        self:_finishDrag()
    end)

    self:_connect(UserInputService.InputBegan, function(input, used)
        if not self.ConfirmingUnload and self.ScreenGui.Enabled and not used and not UserInputService:GetFocusedTextBox()
            and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == self.ToggleKey then
            self:Toggle()
        end
    end)
end

function Window:_clampPosition(object, x, y)
    local area, size, anchor = self.Root.AbsoluteSize, object.AbsoluteSize, object.AnchorPoint
    local left = math.clamp(x, 0, math.max(0, area.X - size.X))
    local top = math.clamp(y, 0, math.max(0, area.Y - size.Y))
    object.Position = fromOffset(left + anchor.X * size.X, top + anchor.Y * size.Y)
end

function Window:_enableDragging(handle, object)
    local moved = false
    handle.Active = true
    handle.InputBegan:Connect(function(input)
        if not isPointer(input) or self.drag then
            return
        end
        moved = false
        local start = input.Position
        local base = object.AbsolutePosition - self.Root.AbsolutePosition
        self.drag = {
            input = input,
            move = function(now)
                local delta = now.Position - start
                if not moved and delta.Magnitude < 7 then
                    return
                end
                moved = true
                if self.moves[object] and self.moves[object].Position then
                    self:_tween(object, "Position", object.Position, 0)
                end
                self:_clampPosition(object, base.X + delta.X, base.Y + delta.Y)
            end
        }
    end)
    return function()
        return moved
    end
end

-- Mobile launcher
-- ------------------------------------------------------------------------

function Window:CreateMobileButton(options)
    options = options or {}
    if self.MobileButton then
        self:_finishDrag()
        self.MobileButton:Destroy()
    end
    local size = math.clamp(tonumber(options.Size) or 50, 40, 100)
    local button = self:_styleSurface(create("TextButton", self.Root, {
        Name = "Launcher",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = options.Position or udim2(0, 14, 0.5, 0),
        Size = fromOffset(size, size),
        ZIndex = 30,
        Font = Enum.Font.Gotham,
        TextSize = 18
    }))
    button.UICorner.CornerRadius = UDim.new(0, options.Radius or 13)
    self:_bindColor(button.UIStroke, "Color", "Accent")
    self:_bindColor(button, "TextColor3", "Text")
    button.UIStroke.Transparency = 0.05
    local moved = options.Draggable ~= false and self:_enableDragging(button, button)
    if options.Icon and options.Icon ~= "" then
        icon(button, options.Icon, math.floor(size * 0.54), white)
    else
        button.Text = options.Text or "A"
    end
    button.Activated:Connect(function()
        if not moved or not moved() then
            playClick()
            self:Toggle()
        end
    end)
    self.MobileButton = button
    return button
end

-- Visibility and collapse
-- ------------------------------------------------------------------------

-- Keep the center pivot fixed and shorten interrupted transitions.
local function scaleWindow(window, opening, finished)
    local target = opening and 1 or 0
    local distance = math.abs(window.WindowScale.Scale - target)
    local duration = (opening and 0.42 or 0.36) * math.sqrt(distance)
    window:_tween(window.WindowScale, "Scale", target, duration, finished,
        opening and Enum.EasingStyle.Cubic or Enum.EasingStyle.Sine,
        opening and Enum.EasingDirection.Out or Enum.EasingDirection.InOut)
end

function Window:SetVisible(on)
    on = not not on
    if self.Destroyed or self.ClosingForUnload or on == self.IsOpen then
        return
    end
    self:_finishDrag()
    if not on and (not UserInputService.KeyboardEnabled or not self.ToggleKey) then
        local launcher = self.MobileButton or self:CreateMobileButton()
        launcher.Visible = true
    end
    self.IsOpen = on
    self:_refreshSnow()
    self:_refreshCosmo()
    self.MainFrame.Visible = true
    scaleWindow(self, on, function()
        self.MainFrame.Visible = self.IsOpen
    end)
end

function Window:Open()
    self:SetVisible(true)
end

function Window:Close()
    self:SetVisible(false)
end

Window.Show, Window.Hide = Window.Open, Window.Close

function Window:Toggle()
    self:SetVisible(not self.IsOpen)
end

function Window:SetCollapsed(on)
    on = not not on
    if self.Destroyed or self.Collapsed == on then
        return
    end
    self:_finishDrag()
    self.Collapsed = on
    self:_refreshSnow()
    self:_refreshCosmo()
    local frame = self.MainFrame
    -- Keep the title bar in place as height changes around the center pivot.
    local area = self.Root.AbsoluteSize
    local target = on and fromOffset(self.ExpandedSize.X.Offset, 60) or self.ExpandedSize
    local x = frame.Position.X.Scale * area.X + frame.Position.X.Offset
    local y = frame.Position.Y.Scale * area.Y + frame.Position.Y.Offset
    local top = math.clamp(y - frame.Size.Y.Offset / 2, 0, math.max(0, area.Y - target.Y.Offset))
    self:_tween(frame, "Position", fromOffset(x, top + target.Y.Offset / 2), 0.26)
    self:_setChevron(self.CollapseIcon, not on)
    self.ContentFrame.Visible = true
    self.Sidebar.Visible = true
    self:_tween(frame, "Size", target, 0.26, function()
        self.ContentFrame.Visible = not self.Collapsed
        self.Sidebar.Visible = not self.Collapsed
    end)
end

function Window:Collapse()
    self:SetCollapsed(true)
end

function Window:Expand()
    self:SetCollapsed(false)
end

function Window:ToggleCollapse()
    self:SetCollapsed(not self.Collapsed)
end

function Window:IsCollapsed()
    return self.Collapsed
end

-- Window construction
-- ------------------------------------------------------------------------

local function scroll(window, parent)
    local s = create("ScrollingFrame", parent, {
        Size = fromScale(1, 1),
        CanvasSize = fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3
    })
    window:_bindColor(s, "ScrollBarImageColor3", "Accent")
    return s
end

local function getGuiParent()
    local ok, result = pcall(function()
        return type(gethui) == "function" and gethui()
    end)
    if ok and typeof(result) == "Instance" then
        return result
    end
    return game:GetService("CoreGui")
end

function AreumUI:CreateWindow(config)
    config = config or {}
    local window = setmetatable({
        Connections = {},
        Tabs = {},
        TabButtons = {},
        Pages = {},
        falls = {},
        notices = {},
        waiting = {},
        colors = {},
        moves = setmetatable({}, {
            __mode = "k"
        }),
        Collapsed = false,
        IsOpen = false,
        Destroyed = false,
        Animations = config.Animations ~= false,
        SnowEnabled = config.SnowEnabled ~= false,
        SnowCount = math.clamp(math.floor(tonumber(config.SnowCount) or 24), 1, 60),
        BackgroundTransparency = math.clamp(tonumber(config.BackgroundTransparency) or 0.65, 0, 1),
        ToggleKey = config.ToggleKey,
        Premium = config.Premium == true,
        ShowPremiumThemes = config.Premium ~= nil,
        CustomBackground = "",
        CurrentThemeName = AreumUI.Themes[config.Theme] and (config.Theme ~= "Cosmo" or config.Premium == true)
            and config.Theme or "Violet"
    }, Window)
    if window.ToggleKey == nil then
        window.ToggleKey = Enum.KeyCode.LeftControl
    end
    window.ThemeData = AreumUI.Themes[window.CurrentThemeName]
    local parent, name = config.Parent or getGuiParent(), config.Name or "AreumHub_Universal"
    local old = parent:FindFirstChild(name)
    if config.ReplaceExisting ~= false and old and old:IsA("ScreenGui") and old:GetAttribute("AreumUI") == true then
        old:Destroy()
    end
    local gui = create("ScreenGui", parent, {
        Name = name,
        ResetOnSpawn = false,
        DisplayOrder = config.DisplayOrder or 9999999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true
    })
    gui:SetAttribute("AreumUI", true)
    window.ScreenGui = gui
    local root = create("Frame", gui, {
        Name = "Root",
        Size = fromScale(1, 1)
    })
    window.Root = root
    local main = rounded(create("Frame", root, {
        Name = "Window",
        AnchorPoint = center,
        Position = fromScale(0.5, 0.5),
        ClipsDescendants = true,
        Visible = false,
        Size = fromOffset(720, 470)
    }), 13)
    window.MainFrame = main
    window:_addStroke(main)
    window.WindowScale = create("UIScale", main, {
        Scale = 0
    })
    -- The gradient affects only this background, never the text or controls.
    local background = rounded(create("Frame", main, {
        Name = "Gradient",
        Size = fromScale(1, 1),
        BackgroundColor3 = rgb(255, 255, 255),
        BackgroundTransparency = 0
    }), 13)
    window.BackgroundGradient = create("UIGradient", background, {
        Rotation = 125,
        Color = ColorSequence.new(window.ThemeData.Background, window.ThemeData.Gradient)
    })
    window.BgImage = rounded(create("ImageLabel", main, {
        Name = "Artwork",
        Size = fromScale(1, 1),
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 2
    }), 13)
    window.BgImage.Visible = window.CurrentThemeName ~= "Cosmo"
    window:UpdateBackground(config.CustomBackground)
    local bar = create("Frame", main, {
        Name = "Header",
        Size = udim2(1, 0, 0, 60),
        ZIndex = 10
    })
    window.Topbar = bar
    local handle = create("Frame", bar, {
        Size = udim2(1, -145, 1, 0)
    })
    window.TitleAccent = rounded(create("Frame", handle, {
        Name = "TitleAccent",
        Position = fromOffset(15, 18),
        Size = fromOffset(4, 24),
        BackgroundTransparency = 0
    }), 3)
    window:_bindColor(window.TitleAccent, "BackgroundColor3", "Accent")
    window.TitleLabel = window:_label(handle, "", fromOffset(29, 0), udim2(1, -32, 1, 0), "Light")
    window.TitleLabel.Font = Enum.Font.GothamBold
    window:SetTitle(config.Title or "Areum Hub")

    local function action(name, glyph, right, callback)
        local button = window:_styleSurface(create("TextButton", bar, {
            Name = name,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = udim2(1, -right, 0.5, 0),
            Size = fromOffset(40, 40)
        }))
        button.Activated:Connect(callback)
        window[name .. "Button"] = button
        return icon(button, glyph, 19, name == "Unload" and hex("FF8997") or white)
    end
    window.CollapseIcon = action("Collapse", "Collapse", 102, function()
        window:ToggleCollapse()
    end)
    action("Hide", "Minus", 56, function()
        window:Hide()
    end)
    -- Let the host confirm user-initiated exits. Destroy stays immediate for cleanup.
    window.OnUnloadRequest = config.OnUnloadRequest
    action("Unload", "Close", 10, function()
        window:RequestUnload()
    end)
    local side = rounded(create("Frame", main, {
        Name = "Navigation",
        Position = fromOffset(12, 64),
        ZIndex = 4,
        BackgroundTransparency = 0.07,
        ClipsDescendants = true
    }), 10)
    window.Sidebar = side
    window:_bindColor(side, "BackgroundColor3", "Sidebar")
    window:_bindColor(side, "BackgroundTransparency", function(data)
        return data == AreumUI.Themes.Cosmo and 0.21 or 0.07
    end)
    local tabs = scroll(window, side)
    tabs.Position = fromOffset(7, 7)
    tabs.Size = udim2(1, -14, 1, -14)
    window.TabContainer = tabs
    local layout = list(tabs, 5)
    local content = create("Frame", main, {
        Name = "Pages",
        ZIndex = 4,
        ClipsDescendants = true
    })
    window.ContentFrame = content
    local requested = config.Size or Vector2.new(720, 470)

    local function resize()
        local a = root.AbsoluteSize
        local width = math.min(requested.X, math.max(1, a.X - 20))
        local height = math.min(requested.Y, math.max(60, a.Y - 20))
        window:_finishDrag()
        window.ExpandedSize = fromOffset(width, height)
        if window.CosmoDraw then window.CosmoDraw(0) end
        window:_tween(main, "Size", window.Collapsed and fromOffset(width, 60) or window.ExpandedSize, 0)
        window:_tween(main, "Position", fromScale(0.5, 0.5), 0)
        content.Visible = not window.Collapsed
        side.Visible = not window.Collapsed
        local compact = width < 550
        window.Compact = compact
        window.TitleLabel.TextSize = compact and 16 or 21
        side.Size = compact and udim2(1, -24, 0, 58) or udim2(0, 166, 1, -76)
        content.Position = compact and fromOffset(12, 130) or fromOffset(190, 64)
        content.Size = compact and udim2(1, -24, 1, -142) or udim2(1, -202, 1, -76)
        tabs.AutomaticCanvasSize = compact and Enum.AutomaticSize.X or Enum.AutomaticSize.Y
        tabs.ScrollingDirection = compact and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
        layout.FillDirection = compact and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
        tabs.CanvasPosition = Vector2.zero
        for _, button in pairs(window.TabButtons) do
            button.Size = compact and fromOffset(132, 42) or udim2(1, -3, 0, 44)
        end
        if window.MobileButton then
            local position = window.MobileButton.AbsolutePosition - root.AbsolutePosition
            window:_clampPosition(window.MobileButton, position.X, position.Y)
        end
    end

    window:_connect(root:GetPropertyChangedSignal("AbsoluteSize"), function()
        resize()
        window:_layoutNotices()
    end)
    resize()
    window:_connectInput()
    if config.Draggable ~= false then
        window:_enableDragging(handle, main)
    end
    local mobile = config.MobileButton == true and {} or config.MobileButton
    if type(mobile) == "table" and mobile.Enabled ~= false and (UserInputService.TouchEnabled or mobile.MobileOnly == false) then
        window:CreateMobileButton(mobile)
    end

    window:_connect(gui.Destroying, function()
        window:Destroy(true)
    end)
    if config.StartOpen ~= false then
        window:Open()
    elseif not window.MobileButton and (not UserInputService.KeyboardEnabled or not window.ToggleKey) then
        window:CreateMobileButton()
    end
    return window
end

-- Tabs and navigation
-- ------------------------------------------------------------------------

function Window:CreateTab(name, preset)
    if type(name) == "table" then
        name, preset = name.Name, name.Icon
    end
    name = tostring(name or "Category")
    if self.Tabs[name] then
        return self.Tabs[name]
    end
    local page = scroll(self, self.ContentFrame)
    page.Name, page.Visible = name, false
    pad(page, 5, 4)
    list(page, 9)
    local button = rounded(create("TextButton", self.TabContainer, {
        Name = name,
        Size = self.Compact and fromOffset(132, 42) or udim2(1, -3, 0, 44)
    }))
    self:_bindColor(button, "BackgroundColor3", "Accent")
    local mark = rounded(create("Frame", button, {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = fromScale(0, 0.5),
        Size = fromOffset(3, 0),
        BackgroundTransparency = 0
    }), 3)
    self:_bindColor(mark, "BackgroundColor3", "Accent")
    local tab = setmetatable({
        Window = self,
        Name = name,
        Page = page,
        Button = button,
        Indicator = mark,
        Label = self:_label(button, name, fromOffset(0, 0), fromScale(1, 1), function(themeData)
            return self.ActiveTab == name and themeData.Text or themeData.TextMuted
        end)
    }, Tab)
    tab:SetIcon(preset)
    self.Tabs[name], self.Pages[name], self.TabButtons[name] = tab, page, button
    button.Activated:Connect(function()
        self:SelectTab(name)
    end)
    button.MouseEnter:Connect(function()
        if self.ActiveTab ~= name then
            self:_tween(button, "BackgroundTransparency", 0.88, 0.12)
        end
    end)
    button.MouseLeave:Connect(function()
        if self.ActiveTab ~= name then
            self:_tween(button, "BackgroundTransparency", 1, 0.12)
        end
    end)
    if not self.ActiveTab then
        self:SelectTab(name)
    end
    return tab
end

Window.CreateCategory = Window.CreateTab

function Tab:SetIcon(preset)
    if self.Icon then
        self.Icon:Destroy()
        self.Icon = nil
    end
    if preset and preset ~= "" then
        self.Icon = icon(self.Button, preset, 19, white)
        self.Icon.Position = udim2(0, 22, 0.5, 0)
    end
    local left = self.Icon and 41 or 13
    self.Label.Position = fromOffset(left, 0)
    self.Label.Size = udim2(1, -left - 4, 1, 0)
end

function Window:SelectTab(name)
    local tab = self.Tabs[name]
    if not tab or self.ActiveTab == name then
        return
    end
    self:_finishDrag()

    local function style(tab, on)
        tab.Page.Visible = on
        self:_tween(tab.Button, "BackgroundTransparency", on and 0.74 or 1)
        self:_tween(tab.Label, "TextColor3", on and self.ThemeData.Text or self.ThemeData.TextMuted)
        self:_tween(tab.Indicator, "Size", fromOffset(3, on and 24 or 0))
    end
    if self.ActiveTab then
        style(self.Tabs[self.ActiveTab], false)
    end
    self.ActiveTab = name
    style(tab, true)
    tab.Page.Position = fromOffset(12, 0)
    self:_tween(tab.Page, "Position", fromOffset(0, 0), 0.28)
end

-- Shared rows and labels
-- ------------------------------------------------------------------------

function Tab:_row(height, interactive)
    return self.Window:_styleSurface(create(interactive and "TextButton" or "Frame", self.Page, {
        Size = udim2(1, -5, 0, height)
    }))
end

function Tab:CreateSection(title)
    local text = self.Window:_label(self.Page, title or "Section", fromOffset(0, 0), udim2(1, -6, 0, 30), "Light")
    text.Font = Enum.Font.GothamBold
    return text
end

-- Keep stars outside the text so roles, truncation and stored values stay independent.
local function starAfter(label, alignRight)
    local star = icon(label, "Star", 16, hex("FFFFFF"))
    star.Name = "PremiumStar"
    local function place()
        if alignRight then
            star.Position = udim2(1, 12, 0.5, 0)
        else
            star.Position = udim2(0, math.min(label.TextBounds.X, label.AbsoluteSize.X) + 12, 0.5, 0)
        end
    end
    label:GetPropertyChangedSignal("TextBounds"):Connect(place)
    label:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    place()
    return star
end

function Window:_option(parent, caption, position, size)
    if not caption:find("⭐", 1, true) then return self:_label(parent, caption, position, size) end
    local label = self:_label(parent, caption:gsub("%s*⭐", ""), position, size - fromOffset(22, 0))
    starAfter(label)
    return label
end

function Tab:CreateInfoBox(options)
    options = options or {}
    local row = self:_row(0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    pad(row, 15, 12)
    list(row, 6)
    local heading = self.Window:_option(row, options.Name or "Info", fromOffset(0, 0), udim2(1, 0, 0, 20))
    heading.Font = Enum.Font.GothamBold
    local description = tostring(options.Text or "")
    if description:find("⭐", 1, true) then
        starAfter(heading)
        description = description:gsub("[ \t]*⭐", "")
    end
    local body = self.Window:_label(row, description, fromOffset(0, 0), udim2(1, 0, 0, 0), "TextMuted")
    body.LayoutOrder, body.TextSize = 1, 13
    body.TextTruncate = Enum.TextTruncate.None
    body.TextWrapped = true
    body.AutomaticSize = Enum.AutomaticSize.Y
    return body
end

-- Buttons
-- ------------------------------------------------------------------------

function Tab:CreateButton(options)
    options = options or {}
    local button = self:_row(48, true)
    self.Window:_option(button, options.Name or "Button", fromOffset(15, 0), udim2(1, -55, 1, 0))
    local arrow = icon(button, "Expand", 16, white)
    arrow.Rotation = -90
    arrow.Position = udim2(1, -23, 0.5, 0)
    button.Activated:Connect(function()
        invokeCallback(options.Callback)
    end)
    return button
end

function Tab:CreateSystemButton(options)
    options = options or {}
    local window = self.Window
    local button = rounded(create("TextButton", self.Page, {
        Size = udim2(1, -5, 0, 46),
        Text = options.Name or "Action",
        Font = Enum.Font.GothamBold,
        BackgroundTransparency = 0
    }))
    local hover = false

    local function color(themeData)
        local baseColor = options.Color or themeData.Accent
        return hover and baseColor:Lerp(white, 0.12) or baseColor
    end
    window:_bindColor(button, "BackgroundColor3", color)
    window:_bindColor(button, "TextColor3", function(themeData)
        local baseColor = options.Color or themeData.Accent
        return options.TextColor or ((baseColor.R * 0.299 + baseColor.G * 0.587 + baseColor.B * 0.114) > 0.56 and hex("151320") or white)
    end)
    button.MouseEnter:Connect(function()
        hover = true
        window:_tween(button, "BackgroundColor3", color(window.ThemeData), 0.13)
    end)
    button.MouseLeave:Connect(function()
        hover = false
        window:_tween(button, "BackgroundColor3", color(window.ThemeData), 0.13)
    end)
    button.Activated:Connect(function()
        invokeCallback(options.Callback)
    end)
    return button
end

-- Toggle switch
-- ------------------------------------------------------------------------

function Tab:CreateToggle(options)
    options = options or {}
    local window, button, state = self.Window, self:_row(50, true), options.Default == true
    window:_option(button, options.Name or "Toggle", fromOffset(15, 0), udim2(1, -90, 1, 0))
    local track = rounded(create("Frame", button, {
        Position = udim2(1, -60, 0.5, -12),
        Size = fromOffset(45, 24),
        BackgroundTransparency = 0
    }), 20)

    local function color(themeData)
        if themeData == AreumUI.Themes.Cosmo then return state and hex("969696") or hex("3D3D3D") end
        return state and themeData.Accent or hex("504F60")
    end
    window:_bindColor(track, "BackgroundColor3", color)
    local knob = rounded(create("Frame", track, {
        Size = fromOffset(18, 18),
        Position = fromOffset(state and 24 or 3, 3),
        BackgroundColor3 = white,
        BackgroundTransparency = 0
    }), 20)
    local control = {}

    function control:Get()
        return state
    end

    function control:Set(v, silent)
        v = v == true
        if state == v then
            return
        end
        state = v
        window:_tween(track, "BackgroundColor3", color(window.ThemeData))
        window:_tween(knob, "Position", fromOffset(state and 24 or 3, 3))
        if not silent then
            invokeCallback(options.Callback, state)
        end
    end

    function control:Toggle()
        self:Set(not state)
    end

    function control:Destroy()
        button:Destroy()
    end
    button.Activated:Connect(function()
        control:Toggle()
    end)
    return control
end

-- Text input
-- ------------------------------------------------------------------------

function Tab:CreateTextBox(options)
    options = options or {}
    local window, row = self.Window, self:_row(58)
    window:_option(row, options.Name or "Text", fromOffset(15, 0), udim2(0.43, -18, 1, 0))
    local box = rounded(create("TextBox", row, {
        Size = udim2(0.56, -12, 0, 36),
        Position = udim2(0.44, 0, 0.5, -18),
        BackgroundTransparency = 0,
        PlaceholderText = options.Placeholder or "Enter text...",
        Text = tostring(options.Default or ""),
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClipsDescendants = true
    }))
    pad(box, 9, 0)
    window:_bindColor(box, "BackgroundColor3", "Sidebar")
    window:_bindColor(box, "TextColor3", "Light")
    window:_bindColor(box, "PlaceholderColor3", "Placeholder")
    local edge = create("UIStroke", box, {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    })
    window:_bindColor(edge, "Color", function(themeData)
        return box:IsFocused() and themeData.Accent or themeData.Stroke
    end)
    box.Focused:Connect(function()
        window:_tween(edge, "Color", window.ThemeData.Accent)
    end)
    box.FocusLost:Connect(function(enter)
        window:_tween(edge, "Color", window.ThemeData.Stroke)
        if enter or not options.EnterOnly then
            invokeCallback(options.Callback, box.Text)
        end
    end)
    return box
end

-- Slider
-- ------------------------------------------------------------------------

function Tab:CreateSlider(options)
    options = options or {}
    local window, page, row = self.Window, self.Page, self:_row(78)
    local minimum, maximum, step = tonumber(options.Min) or 0, tonumber(options.Max) or 100, tonumber(options.Step) or 1
    if maximum < minimum then
        minimum, maximum = maximum, minimum
    end
    if step <= 0 then
        step = 1
    end
    window:_option(row, options.Name or "Slider", fromOffset(15, 0), udim2(0.7, -15, 0, 38))
    local valueLabel = window:_label(row, "", fromScale(0.7, 0), udim2(0.3, -15, 0, 38), "Light")
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    local hit = create("TextButton", row, {
        Name = "SliderTrack",
        Position = fromOffset(18, 34),
        Size = udim2(1, -36, 0, 40)
    })
    local track = rounded(create("Frame", hit, {
        Size = udim2(1, 0, 0, 6),
        Position = fromOffset(0, 17),
        BackgroundColor3 = hex("565366"),
        BackgroundTransparency = 0
    }))
    local fill = rounded(create("Frame", track, {
        Size = fromScale(0, 1),
        BackgroundTransparency = 0
    }))
    window:_bindColor(track, "BackgroundColor3", function(data)
        return data == AreumUI.Themes.Cosmo and hex("404040") or hex("565366")
    end)
    window:_bindColor(fill, "BackgroundColor3", "Accent")
    local knob = rounded(create("Frame", fill, {
        AnchorPoint = center,
        Position = fromScale(1, 0.5),
        Size = fromOffset(16, 16),
        BackgroundColor3 = white,
        BackgroundTransparency = 0
    }), 20)
    local control, current = {Row = row}, nil

    function control:Get()
        return current
    end

    function control:Set(v, silent, instant)
        v = math.clamp(tonumber(v) or minimum, minimum, maximum)
        if v ~= maximum then
            v = math.clamp(math.round((minimum + math.round((v - minimum) / step) * step) * 1e6) / 1e6, minimum, maximum)
        end
        if v == current then
            return
        end
        current = v
        valueLabel.Text = tostring(v) .. (options.Suffix or "")
        window:_tween(fill, "Size", fromScale(maximum > minimum and (v - minimum) / (maximum - minimum) or 0, 1), instant and 0 or 0.2)
        if not silent then
            invokeCallback(options.Callback, v)
        end
    end

    local function update(input)
        local x = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
        control:Set(minimum + (maximum - minimum) * math.clamp(x, 0, 1), options.CallbackOnRelease, true)
    end
    hit.InputBegan:Connect(function(input)
        if not isPointer(input) or window.drag then
            return
        end
        local previous = page.ScrollingEnabled
        page.ScrollingEnabled = false
        window.drag = {
            input = input,
            owner = hit,
            move = update,
            finish = function()
                page.ScrollingEnabled = previous
                window:_tween(knob, "Size", fromOffset(16, 16))
                if options.CallbackOnRelease then
                    invokeCallback(options.Callback, current)
                end
            end
        }
        window:_tween(knob, "Size", fromOffset(20, 20), 0.12)
        update(input)
    end)

    function control:Destroy()
        if window.drag and window.drag.owner == hit then
            window:_finishDrag()
        end
        row:Destroy()
    end
    control:Set(options.Default or minimum, true, true)
    return control
end

-- Dropdown
-- ------------------------------------------------------------------------

function Tab:CreateDropdown(options)
    options = options or {}
    local window, row = self.Window, self:_row(54)
    row.ClipsDescendants = true
    local head = create("TextButton", row, {
        Size = udim2(1, 0, 0, 54)
    })
    window:_option(head, options.Name or "Dropdown", fromOffset(15, 0), udim2(0.48, -16, 1, 0))
    local badge = window:_label(head, "", fromScale(0.48, 0), udim2(0.52, -42, 1, 0), "Light")
    badge.TextXAlignment = Enum.TextXAlignment.Right
    local badgeStar = options.PremiumItems and starAfter(badge, true)
    local function showValue(value)
        badge.Text = tostring(value or "Select")
        if badgeStar then
            badgeStar.Visible = options.PremiumItems[value] == true
            badge.Size = udim2(0.52, badgeStar.Visible and -64 or -42, 1, 0)
        end
    end
    local arrow = icon(head, "Expand", 15, white)
    arrow.Position = udim2(1, -22, 0.5, 0)
    local panel = scroll(window, row)
    panel.Position = fromOffset(8, 54)
    panel.Visible = false
    list(panel, 4)
    local opened, selected, items = false, options.Default, {}
    local buttons, control = {}, {}

    function control:SetOpen(v)
        opened = v == true and #items > 0
        local h = math.min(#items, math.max(1, tonumber(options.MaxVisible) or 5)) * 42
        panel.Size = udim2(1, -16, 0, h)
        if opened then
            panel.Visible = true
        end
        window:_setChevron(arrow, opened)
        window:_tween(row, "Size", udim2(1, -5, 0, opened and 62 + h or 54), 0.27, function()
            panel.Visible = opened
        end)
    end

    function control:Get()
        return selected
    end

    function control:Set(value, silent)
        if value == nil or not table.find(items, value) then
            return
        end
        if options.CanSelect and not options.CanSelect(value, silent) then return end
        local old = selected
        selected = value
        showValue(value)
        if buttons[old] then
            window:_tween(buttons[old], "BackgroundTransparency", 1, 0.14)
        end
        window:_tween(buttons[value], "BackgroundTransparency", 0.7, 0.14)
        if old ~= value and not silent then
            invokeCallback(options.Callback, value)
        end
    end

    function control:Refresh(values)
        for _, button in pairs(buttons) do
            button:Destroy()
        end
        buttons, items = {}, {}
        for _, value in ipairs(values or {}) do
            if not buttons[value] then
                table.insert(items, value)
                local button = rounded(create("TextButton", panel, {
                    Text = tostring(value),
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = #items,
                    Size = udim2(1, -4, 0, 38)
                }))
                buttons[value] = button
                pad(button, 12, 0)
                if options.PremiumItems and options.PremiumItems[value] then starAfter(button) end
                window:_bindColor(button, "BackgroundColor3", "Accent")
                window:_bindColor(button, "TextColor3", "Text")
                button.Activated:Connect(function()
                    control:SetOpen(false)
                    control:Set(value)
                end)
            end
        end
        if not buttons[selected] then
            selected = items[1]
        end
        showValue(selected)
        if buttons[selected] then
            buttons[selected].BackgroundTransparency = 0.7
        end
        panel.CanvasPosition = Vector2.zero
        self:SetOpen(false)
    end

    function control:Destroy()
        row:Destroy()
    end
    head.Activated:Connect(function()
        control:SetOpen(not opened)
    end)
    control:Refresh(options.Items)
    return control
end

-- Cleanup
-- ------------------------------------------------------------------------

function Window:RequestUnload()
    if self.Destroyed or self.ConfirmingUnload then
        return
    end

    self:_finishDrag()
    if self.OnUnloadRequest then
        self.OnUnloadRequest(self)
    else
        self.ConfirmingUnload = true
        self:Destroy()
    end
end

function Window:Destroy(fromGui)
    if self.Destroyed then
        return
    end
    -- A confirmed user exit can animate. External destruction must clean up now.
    if not fromGui and self.ConfirmingUnload and self.Animations and self.MainFrame.Visible then
        if self.ClosingForUnload then return end
        self.ClosingForUnload = true
        self.IsOpen = false
        self:_finishDrag()
        self:_refreshSnow()
        self:_refreshCosmo()
        self.MainFrame.Interactable = false
        if self.MobileButton then self.MobileButton.Visible = false end
        scaleWindow(self, false, function()
            self.MainFrame.Visible = false
            self:Destroy()
        end)
        return
    end
    self.Destroyed, self.IsOpen, self.drag = true, false, nil
    for _, notice in ipairs(self.notices) do
        if notice.timer then task.cancel(notice.timer) end
    end
    table.clear(self.notices)
    table.clear(self.waiting)
    self:_refreshSnow()
    self:_refreshCosmo()
    for _, connection in ipairs(self.Connections) do
        connection:Disconnect()
    end
    for _, map in pairs(self.moves) do
        for key, tween in pairs(map) do
            map[key] = nil
            tween:Cancel()
            tween:Destroy()
        end
    end
    if not fromGui then
        self.ScreenGui:Destroy()
    end
    for _, map in ipairs({self.Connections, self.moves, self.colors, self.Tabs, self.TabButtons, self.Pages}) do
        table.clear(map)
    end
    for k, v in pairs(self) do
        if typeof(v) == "Instance" then
            self[k] = nil
        end
    end
end

Window.Unload = Window.Destroy

return AreumUI
