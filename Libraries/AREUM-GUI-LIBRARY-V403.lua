-- Areum UI 4.1.0 | Client-side Luau
local UI = {Version = "4.1.0", Themes = {}, Icons = {}}
local Window, Tab = {}, {}
Window.__index, Tab.__index = Window, Tab
local Input = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local px, scale, dim = UDim2.fromOffset, UDim2.fromScale, UDim2.new
local rgb, hex = Color3.fromRGB, Color3.fromHex
local white, muted = hex("FAFAFF"), hex("C8C7D8")
local center = Vector2.new(.5,.5)
local function theme(name, image, top, bottom, side, row, edge, accent)
    local t = {
        Image = "rbxassetid://"..image, Background = hex(top), Gradient = hex(bottom),
        Sidebar = hex(side), Row = hex(row), Stroke = hex(edge), Accent = hex(accent),
        TextMuted = muted
    }
    t.Hover = t.Row:Lerp(t.Accent,.16)
    t.Light = t.Accent:Lerp(white,.38)
    t.BackgroundImage = t.Image
    t.BackgroundGradient = {t.Background,t.Gradient}
    UI.Themes[name] = t
end
theme("Violet","14731252126","241B38","100F1B","1C182A","2C263C","594975","AC84FF")
theme("Ocean","9544622638","142D47","0B1423","122437","20364F","385C80","62C8FF")
theme("Crimson","92523071261344","371823","180E15","2C151E","42232F","72394B","FF788B")
theme("Sakura","17070917034","45273D","211421","361E32","4B2D44","835373","FFA4D7")
theme("Void","128985227018816","17171A","050507","141416","232327","404047","EEEEF6")
theme("Noise","79071105946443","404048","1D1D23","292930","393942","60606B","D0D0E0")
theme("Xmas","15769220526","163E31","0A1D1B","451E28","203D34","43705B","88E6AC")

local function asset(value)
    local s = tostring(value or ""):gsub("%s+","")
    if s:match("^rbxasset://") then return s end
    local id = s:match("^%d+$") or s:match("^rbxassetid://(%d+)$")
        or s:match("[?&]id=(%d+)") or s:match("/library/(%d+)") or s:match("/asset/(%d+)") or s:match("/catalog/(%d+)")
    return id and "rbxassetid://"..id or ""
end
local function new(kind,parent,props)
    local o = Instance.new(kind)
    if o:IsA("GuiObject") then
        o.BorderSizePixel = 0
        o.BackgroundTransparency = 1
    end
    if o:IsA("TextButton") or o:IsA("TextLabel") or o:IsA("TextBox") then
        o.Text, o.TextColor3, o.TextSize, o.Font = "", white, 14, Enum.Font.GothamMedium
        o.TextTruncate = Enum.TextTruncate.AtEnd
        if o:IsA("TextButton") then o.AutoButtonColor = false end
    end
    for k,v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end
local function round(o,r)
    new("UICorner",o,{CornerRadius=UDim.new(0,r or 9)})
    return o
end
local function label(p,text,pos,size)
    return new("TextLabel",p,{Text=tostring(text),Position=pos,Size=size,TextXAlignment=Enum.TextXAlignment.Left})
end
local function list(p,gap)
    return new("UIListLayout",p,{Padding=UDim.new(0,gap),SortOrder=Enum.SortOrder.LayoutOrder})
end
local function pad(p,x,y)
    local h,v = UDim.new(0,x),UDim.new(0,y)
    new("UIPadding",p,{PaddingLeft=h,PaddingRight=h,PaddingTop=v,PaddingBottom=v})
end
local function emit(fn,...)
    if type(fn) ~= "function" then return end
    task.spawn(function(...)
        local ok,err = pcall(fn,...)
        if not ok then warn("[AreumUI]",err) end
    end,...)
end
local function pointer(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

-- One active tween per property. Cancelled transitions cannot run stale completions.
function Window:_to(o,key,value,seconds,done)
    if self.Destroyed then return end
    local active = self.moves[o]
    if not active then active = {} self.moves[o] = active end
    local old = active[key]
    if old then
        active[key] = nil
        old:Cancel()
        old:Destroy()
    end
    if not self.Animations or seconds == 0 or o[key] == value then
        o[key] = value
        if done then done() end
        return
    end
    local tween = TS:Create(o,TweenInfo.new(seconds or .2,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{[key]=value})
    active[key] = tween
    tween.Completed:Once(function(state)
        if active[key] ~= tween then return end
        active[key] = nil
        tween:Destroy()
        if not self.Destroyed and state == Enum.PlaybackState.Completed and done then done() end
    end)
    tween:Play()
end
-- Explicit bindings preserve user-specified colors and the selected control state.
function Window:_bind(o,key,role)
    local map = self.colors[o] or {}
    self.colors[o] = map
    map[key] = role
    o[key] = type(role) == "function" and role(self.ThemeData) or self.ThemeData[role]
end
function Window:_edge(o)
    self:_bind(new("UIStroke",o,{Transparency=.4,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}),"Color","Stroke")
end
function Window:_surface(o)
    round(o,9)
    o.BackgroundTransparency = .04
    local hovered, pressed = false,false
    local function color(t)
        if pressed then return t.Hover:Lerp(white,.09) end
        return hovered and t.Hover or t.Row
    end
    self:_bind(o,"BackgroundColor3",color)
    self:_edge(o)
    if o:IsA("GuiButton") then
        local function paint() self:_to(o,"BackgroundColor3",color(self.ThemeData),.13) end
        o.MouseEnter:Connect(function() hovered=true paint() end)
        o.MouseLeave:Connect(function() hovered=false pressed=false paint() end)
        o.InputBegan:Connect(function(i) if pointer(i) then pressed=true paint() end end)
        o.InputEnded:Connect(function(i)
            if pointer(i) then
                pressed=false
                if i.UserInputType==Enum.UserInputType.Touch then hovered=false end
                paint()
            end
        end)
    end
    return o
end

-- Local vector glyphs on a 24 x 24 grid. A single path may contain several strokes.
local paths = {
    Home={{2,11,12,3,22,11},{5,9,5,21,10,21,10,14,14,14,14,21,19,21,19,9}},
    Grid={{3,3,10,3,10,10,3,10,3,3},{14,3,21,3,21,10,14,10,14,3},{3,14,10,14,10,21,3,21,3,14},{14,14,21,14,21,21,14,21,14,14}},
    Settings={{3,6,8,6},{12,6,21,6},{8,4,12,4,12,8,8,8,8,4},{3,17,13,17},{17,17,21,17},{13,15,17,15,17,19,13,19,13,15}},
    User={{4,21,4,18,8,14,16,14,20,18,20,21}},
    Eye={{2,12,6,7,12,5,18,7,22,12,18,17,12,19,6,17,2,12}},
    Folder={{3,5,10,5,13,8,21,8,21,20,3,20,3,5}},
    Star={{12,2,15,9,22,9,17,14,19,21,12,17,5,21,7,14,2,9,9,9,12,2}},
    Menu={{3,6,21,6},{3,12,21,12},{3,18,21,18}},
    Info={{12,11,12,17},{12,7,12,8}}, Search={{15,15,21,21}},
    Plus={{4,12,20,12},{12,4,12,20}}, Minus={{4,12,20,12}},
    Close={{5,5,19,19},{19,5,5,19}}, Collapse={{4,16,12,8,20,16}},
    Expand={{4,8,12,16,20,8}}, Check={{3,12,9,18,21,5}},
    Code={{8,5,2,12,8,19},{16,5,22,12,16,19},{14,3,10,21}},
    Heart={{12,21,3,12,3,7,6,4,10,4,12,7,14,4,18,4,21,7,21,12,12,21}},
    Clock={{12,5,12,12,17,15}}, Sun={},
    Moon={{16,3,10,4,5,8,4,14,7,19,13,21,19,18,21,14,16,15,12,12,12,7,16,3}},
    Diamond={{12,2,22,12,12,22,2,12,12,2}},
    List={{3,5,5,5},{9,5,21,5},{3,12,5,12},{9,12,21,12},{3,19,5,19},{9,19,21,19}},
    Bolt={{14,2,4,14,11,14,9,22,20,9,13,9,14,2}},
    Snow={{2,12,22,12},{7,3,17,21},{7,21,17,3}}
}
local rings = {User={12,7,8},Eye={12,12,6},Info={12,12,19},Search={10,10,14},Clock={12,12,19},Sun={12,12,9}}
for i=0,7 do
    local a=i*math.pi/4
    local x,y=math.cos(a),math.sin(a)
    table.insert(paths.Sun,{12+x*7,12+y*7,12+x*10,12+y*10})
end
for name in pairs(paths) do UI.Icons[name]=name end
local function icon(parent,name,size,color)
    local image = asset(name)
    local box = new("Frame",parent,{Name="Icon",AnchorPoint=center,Position=scale(.5,.5),Size=px(size,size)})
    if image~="" then
        new("ImageLabel",box,{Size=scale(1,1),Image=image,ImageColor3=color,ScaleType=Enum.ScaleType.Fit})
        return box
    end
    local ring=rings[name]
    if ring then
        local circle=round(new("Frame",box,{AnchorPoint=center,Position=scale(ring[1]/24,ring[2]/24),Size=scale(ring[3]/24,ring[3]/24)}),100)
        new("UIStroke",circle,{Color=color,Thickness=1.6})
    end
    for _,path in ipairs(paths[name] or paths.Grid) do
        for i=1,#path-2,2 do
            local x,y=path[i],path[i+1]
            local dx,dy=path[i+2]-x,path[i+3]-y
            new("Frame",box,{AnchorPoint=center,Position=scale((x+dx/2)/24,(y+dy/2)/24),
                Size=dim(math.sqrt(dx*dx+dy*dy)/24,1,0,size<14 and 1 or 2),
                Rotation=math.deg(math.atan2(dy,dx)),BackgroundColor3=color,BackgroundTransparency=0})
        end
    end
    return box
end

function Window:GetThemes()
    local names={}
    for name in pairs(UI.Themes) do table.insert(names,name) end
    table.sort(names)
    return names
end
function Window:GetTheme() return self.CurrentThemeName end
function Window:UpdateBackground(value)
    self.CustomBackground=asset(value)
    local bg=self.BgImage
    bg.Image=self.CustomBackground~="" and self.CustomBackground or self.ThemeData.Image
    bg.ImageTransparency=1
    self:_to(bg,"ImageTransparency",self.BackgroundTransparency,.32)
end
function Window:ResetBackground() self:UpdateBackground("") end
function Window:SetBackgroundPreset(name)
    if UI.Themes[name] then self:UpdateBackground(UI.Themes[name].Image) end
end
function Window:SetBackgroundTransparency(value)
    self.BackgroundTransparency=math.clamp(tonumber(value) or .65,0,1)
    self:_to(self.BgImage,"ImageTransparency",self.BackgroundTransparency,.12)
end
function Window:SetTheme(name)
    local t=UI.Themes[name]
    if self.Destroyed or not t then return false end
    self.CurrentThemeName,self.ThemeData=name,t
    self.BackgroundGradient.Color=ColorSequence.new(t.Background,t.Gradient)
    for o,map in pairs(self.colors) do
        if o.Parent then
            for key,role in pairs(map) do
                self:_to(o,key,type(role)=="function" and role(t) or t[role],.24)
            end
        end
    end
    if self.CustomBackground=="" then self:ResetBackground() end
    self:_snow()
    return true
end

-- Reuse each flake until the window stops displaying the seasonal effect.
function Window:_snow()
    local enabled = not self.Destroyed and self.IsOpen and not self.Collapsed and self.SnowEnabled
        and self.Animations and self.CurrentThemeName=="Xmas"
    if not enabled then
        local layer=self.SnowLayer
        self.SnowLayer=nil
        for _,tw in pairs(self.falls) do tw:Cancel() tw:Destroy() end
        table.clear(self.falls)
        if layer then layer:Destroy() end
        return
    end
    if self.SnowLayer then return end
    local layer=new("Frame",self.MainFrame,{Name="Snow",Size=scale(1,1),ClipsDescendants=true,ZIndex=7,Active=false})
    self.SnowLayer=layer
    local rng=Random.new()
    for i=1,self.SnowCount do
        local flake=icon(layer,"Snow",rng:NextInteger(7,13),hex("E3F4FF"))
        flake.Visible=false
        local alpha=rng:NextNumber(.32,.68)
        for _,arm in ipairs(flake:GetChildren()) do arm.BackgroundTransparency=alpha end
        local function fall()
            if self.SnowLayer~=layer then return end
            local x=rng:NextNumber(.02,.98)
            flake.Position=dim(x,0,0,-12)
            flake.Visible=true
            flake.Rotation=rng:NextInteger(0,180)
            local tw=TS:Create(flake,TweenInfo.new(rng:NextNumber(5,10),Enum.EasingStyle.Linear),{
                Position=dim(x+rng:NextNumber(-.09,.09),0,1,12),Rotation=flake.Rotation+165})
            self.falls[i]=tw
            tw.Completed:Once(function(state)
                if self.SnowLayer~=layer then return end
                self.falls[i]=nil
                tw:Destroy()
                if state==Enum.PlaybackState.Completed then task.defer(fall) end
            end)
            tw:Play()
        end
        task.delay((i-1)*4/self.SnowCount,fall)
    end
end
function Window:SetSnowEnabled(on) self.SnowEnabled=on==true self:_snow() end
function Window:SetAnimations(on) self.Animations=on==true self:_snow() end
function Window:SetTitle(text) self.TitleText=tostring(text) self.TitleLabel.Text=self.TitleText end
function Window:_finish()
    local p=self.drag
    self.drag=nil
    if p and p.finish then p.finish() end
end
function Window:_connect(signal,fn)
    table.insert(self.Connections,signal:Connect(fn))
end
function Window:_inputs()
    self:_connect(Input.InputChanged,function(i)
        local d=self.drag
        if not d then return end
        if d.input.UserInputType==Enum.UserInputType.Touch then
            if i~=d.input then return end
        elseif i.UserInputType~=Enum.UserInputType.MouseMovement then return end
        d.move(i)
    end)
    self:_connect(Input.InputEnded,function(i)
        local d=self.drag
        if d and (i==d.input or (i.UserInputType==Enum.UserInputType.MouseButton1 and d.input.UserInputType==i.UserInputType)) then self:_finish() end
    end)
    self:_connect(Input.WindowFocusReleased,function() self:_finish() end)
    self:_connect(Input.InputBegan,function(i,used)
        if not used and not Input:GetFocusedTextBox() and i.UserInputType==Enum.UserInputType.Keyboard and i.KeyCode==self.ToggleKey then self:Toggle() end
    end)
end
function Window:_place(o,x,y)
    local area,size,anchor=self.Root.AbsoluteSize,o.AbsoluteSize,o.AnchorPoint
    local left=math.clamp(x,0,math.max(0,area.X-size.X))
    local top=math.clamp(y,0,math.max(0,area.Y-size.Y))
    o.Position=px(left+anchor.X*size.X,top+anchor.Y*size.Y)
end
function Window:_draggable(handle,o)
    local moved=false
    handle.Active=true
    handle.InputBegan:Connect(function(i)
        if not pointer(i) or self.drag then return end
        moved=false
        local start=i.Position
        local base=o.AbsolutePosition-self.Root.AbsolutePosition
        self.drag={input=i,move=function(now)
            local delta=now.Position-start
            if not moved and delta.Magnitude<7 then return end
            moved=true
            if self.moves[o] and self.moves[o].Position then self:_to(o,"Position",o.Position,0) end
            self:_place(o,base.X+delta.X,base.Y+delta.Y)
        end}
    end)
    return function() return moved end
end
function Window:CreateMobileButton(opts)
    opts=opts or {}
    if self.MobileButton then self:_finish() self.MobileButton:Destroy() end
    local size=math.clamp(tonumber(opts.Size) or 50,40,100)
    local b=self:_surface(new("TextButton",self.Root,{Name="Launcher",AnchorPoint=Vector2.new(0,.5),
        Position=opts.Position or dim(0,14,.5,0),Size=px(size,size),ZIndex=30,Font=Enum.Font.GothamBold,TextSize=18}))
    b.UICorner.CornerRadius=UDim.new(0,opts.Radius or 13)
    self:_bind(b.UIStroke,"Color","Accent")
    b.UIStroke.Transparency=.05
    local moved=opts.Draggable~=false and self:_draggable(b,b)
    if opts.Icon and opts.Icon~="" then icon(b,opts.Icon,math.floor(size*.54),white)
    else b.Text=opts.Text or "A" end
    b.Activated:Connect(function() if not moved or not moved() then self:Toggle() end end)
    self.MobileButton=b
    return b
end
function Window:SetVisible(on)
    on=not not on
    if self.Destroyed or on==self.IsOpen then return end
    self:_finish()
    if not on and (not Input.KeyboardEnabled or not self.ToggleKey) then
        local launcher=self.MobileButton or self:CreateMobileButton()
        launcher.Visible=true
    end
    self.IsOpen=on
    self:_snow()
    self.MainFrame.Visible=true
    self:_to(self.WindowScale,"Scale",on and 1 or .91,on and .32 or .16,function()
        self.MainFrame.Visible=self.IsOpen
    end)
end
function Window:Open() self:SetVisible(true) end
function Window:Close() self:SetVisible(false) end
Window.Show,Window.Hide=Window.Open,Window.Close
function Window:Toggle() self:SetVisible(not self.IsOpen) end
function Window:SetCollapsed(on)
    on=not not on
    if self.Destroyed or self.Collapsed==on then return end
    self:_finish()
    self.Collapsed=on
    self:_snow()
    local frame=self.MainFrame
    local pos=frame.AbsolutePosition-self.Root.AbsolutePosition
    local target=on and px(self.ExpandedSize.X.Offset,60) or self.ExpandedSize
    local top=math.min(pos.Y,math.max(0,self.Root.AbsoluteSize.Y-target.Y.Offset))
    self:_to(frame,"Position",px(pos.X,top),.26)
    self:_to(self.CollapseIcon,"Rotation",on and 180 or 0,.22)
    self.ContentFrame.Visible=true
    self.Sidebar.Visible=true
    self:_to(frame,"Size",target,.26,function()
        self.ContentFrame.Visible=not self.Collapsed
        self.Sidebar.Visible=not self.Collapsed
    end)
end
function Window:Collapse() self:SetCollapsed(true) end
function Window:Expand() self:SetCollapsed(false) end
function Window:ToggleCollapse() self:SetCollapsed(not self.Collapsed) end
function Window:IsCollapsed() return self.Collapsed end

local function scroll(w,parent)
    local s=new("ScrollingFrame",parent,{Size=scale(1,1),CanvasSize=px(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
        ScrollingDirection=Enum.ScrollingDirection.Y,ScrollBarThickness=3})
    w:_bind(s,"ScrollBarImageColor3","Accent")
    return s
end
local function parentGui()
    local ok,result=pcall(function() return type(gethui)=="function" and gethui() end)
    if ok and typeof(result)=="Instance" then return result end
    return game:GetService("CoreGui")
end
function UI:CreateWindow(c)
    c=c or {}
    local w=setmetatable({Connections={},Tabs={},TabButtons={},Pages={},falls={},
        colors=setmetatable({},{__mode="k"}),moves=setmetatable({},{__mode="k"}),
        Collapsed=false,IsOpen=false,Destroyed=false,Animations=c.Animations~=false,
        SnowEnabled=c.SnowEnabled~=false,SnowCount=math.clamp(math.floor(tonumber(c.SnowCount) or 24),1,60),
        BackgroundTransparency=math.clamp(tonumber(c.BackgroundTransparency) or .65,0,1),
        ToggleKey=c.ToggleKey,CurrentThemeName=UI.Themes[c.Theme] and c.Theme or "Violet"},Window)
    if w.ToggleKey==nil then w.ToggleKey=Enum.KeyCode.LeftControl end
    w.ThemeData=UI.Themes[w.CurrentThemeName]
    local parent,name=c.Parent or parentGui(),c.Name or "AreumHub_Universal"
    local old=parent:FindFirstChild(name)
    if c.ReplaceExisting~=false and old and old:IsA("ScreenGui") and old:GetAttribute("AreumUI")==true then old:Destroy() end
    local gui=new("ScreenGui",parent,{Name=name,ResetOnSpawn=false,DisplayOrder=c.DisplayOrder or 9999999,
        ZIndexBehavior=Enum.ZIndexBehavior.Sibling,IgnoreGuiInset=false})
    gui:SetAttribute("AreumUI",true)
    w.ScreenGui=gui
    local root=new("Frame",gui,{Name="Root",Size=scale(1,1)})
    w.Root=root
    local main=round(new("Frame",root,{Name="Window",ClipsDescendants=true,Visible=false,Size=px(720,470)}),13)
    w.MainFrame=main
    w:_edge(main)
    w.WindowScale=new("UIScale",main,{Scale=.91})
    -- The gradient affects only this background, never the text or controls.
    local bg=round(new("Frame",main,{Name="Gradient",Size=scale(1,1),BackgroundColor3=rgb(255,255,255),BackgroundTransparency=0}),13)
    w.BackgroundGradient=new("UIGradient",bg,{Rotation=125,Color=ColorSequence.new(w.ThemeData.Background,w.ThemeData.Gradient)})
    w.BgImage=round(new("ImageLabel",main,{Name="Artwork",Size=scale(1,1),ScaleType=Enum.ScaleType.Crop,ZIndex=2}),13)
    w:UpdateBackground(c.CustomBackground)
    local bar=new("Frame",main,{Name="Header",Size=dim(1,0,0,60),ZIndex=10})
    w.Topbar=bar
    local handle=new("Frame",bar,{Size=dim(1,-145,1,0)})
    w:_bind(round(new("Frame",handle,{Position=px(15,18),Size=px(4,24),BackgroundTransparency=0}),3),"BackgroundColor3","Accent")
    w.TitleLabel=label(handle,"",px(29,0),dim(1,-32,1,0))
    w.TitleLabel.Font=Enum.Font.GothamBold
    w:SetTitle(c.Title or "Areum Hub")
    local function action(name,glyph,right,fn)
        local b=w:_surface(new("TextButton",bar,{Name=name,AnchorPoint=Vector2.new(1,.5),Position=dim(1,-right,.5,0),Size=px(40,40)}))
        b.Activated:Connect(fn)
        w[name.."Button"]=b
        return icon(b,glyph,19,name=="Unload" and hex("FF8997") or white)
    end
    w.CollapseIcon=action("Collapse","Collapse",102,function() w:ToggleCollapse() end)
    action("Hide","Minus",56,function() w:Hide() end)
    action("Unload","Close",10,function() w:Destroy() end)
    local side=round(new("Frame",main,{Name="Navigation",Position=px(12,64),ZIndex=4,BackgroundTransparency=.07,ClipsDescendants=true}),10)
    w.Sidebar=side
    w:_bind(side,"BackgroundColor3","Sidebar")
    local tabs=scroll(w,side)
    tabs.Position=px(7,7)
    tabs.Size=dim(1,-14,1,-14)
    w.TabContainer=tabs
    local layout=list(tabs,5)
    local content=new("Frame",main,{Name="Pages",ZIndex=4,ClipsDescendants=true})
    w.ContentFrame=content
    local requested=c.Size or Vector2.new(720,470)
    local function resize()
        local a=root.AbsoluteSize
        local width=math.min(requested.X,math.max(1,a.X-20))
        local height=math.min(requested.Y,math.max(60,a.Y-20))
        w:_finish()
        w.ExpandedSize=px(width,height)
        w:_to(main,"Size",w.Collapsed and px(width,60) or w.ExpandedSize,0)
        w:_to(main,"Position",px((a.X-width)/2,(a.Y-(w.Collapsed and 60 or height))/2),0)
        content.Visible=not w.Collapsed
        side.Visible=not w.Collapsed
        local compact=width<550
        w.Compact=compact
        w.TitleLabel.TextSize=compact and 16 or 21
        side.Size=compact and dim(1,-24,0,58) or dim(0,166,1,-76)
        content.Position=compact and px(12,130) or px(190,64)
        content.Size=compact and dim(1,-24,1,-142) or dim(1,-202,1,-76)
        tabs.AutomaticCanvasSize=compact and Enum.AutomaticSize.X or Enum.AutomaticSize.Y
        tabs.ScrollingDirection=compact and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
        layout.FillDirection=compact and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
        tabs.CanvasPosition=Vector2.zero
        for _,b in pairs(w.TabButtons) do b.Size=compact and px(132,42) or dim(1,-3,0,44) end
        if w.MobileButton then
            local p=w.MobileButton.AbsolutePosition-root.AbsolutePosition
            w:_place(w.MobileButton,p.X,p.Y)
        end
    end
    w:_connect(root:GetPropertyChangedSignal("AbsoluteSize"),resize)
    resize()
    w:_inputs()
    if c.Draggable~=false then w:_draggable(handle,main) end
    local mobile=c.MobileButton==true and {} or c.MobileButton
    if type(mobile)=="table" and mobile.Enabled~=false and (Input.TouchEnabled or mobile.MobileOnly==false) then w:CreateMobileButton(mobile) end
    w:_connect(gui.Destroying,function() w:Destroy(true) end)
    if c.StartOpen~=false then w:Open()
    elseif not w.MobileButton and (not Input.KeyboardEnabled or not w.ToggleKey) then w:CreateMobileButton() end
    return w
end

function Window:CreateTab(name,preset)
    if type(name)=="table" then name,preset=name.Name,name.Icon end
    name=tostring(name or "Category")
    if self.Tabs[name] then return self.Tabs[name] end
    local page=scroll(self,self.ContentFrame)
    page.Name,page.Visible=name,false
    pad(page,5,4)
    list(page,9)
    local b=round(new("TextButton",self.TabContainer,{Name=name,Size=self.Compact and px(132,42) or dim(1,-3,0,44)}))
    self:_bind(b,"BackgroundColor3","Accent")
    local mark=round(new("Frame",b,{AnchorPoint=Vector2.new(0,.5),Position=scale(0,.5),Size=px(3,0),BackgroundTransparency=0}),3)
    self:_bind(mark,"BackgroundColor3","Accent")
    local tab=setmetatable({Window=self,Name=name,Page=page,Button=b,Indicator=mark,Label=label(b,name,px(0,0),scale(1,1))},Tab)
    tab.Label.TextColor3=muted
    tab:SetIcon(preset)
    self.Tabs[name],self.Pages[name],self.TabButtons[name]=tab,page,b
    b.Activated:Connect(function() self:SelectTab(name) end)
    b.MouseEnter:Connect(function() if self.ActiveTab~=name then self:_to(b,"BackgroundTransparency",.88,.12) end end)
    b.MouseLeave:Connect(function() if self.ActiveTab~=name then self:_to(b,"BackgroundTransparency",1,.12) end end)
    if not self.ActiveTab then self:SelectTab(name) end
    return tab
end
Window.CreateCategory=Window.CreateTab
function Tab:SetIcon(preset)
    if self.Icon then self.Icon:Destroy() self.Icon=nil end
    if preset and preset~="" then
        self.Icon=icon(self.Button,preset,19,white)
        self.Icon.Position=dim(0,22,.5,0)
    end
    local left=self.Icon and 41 or 13
    self.Label.Position=px(left,0)
    self.Label.Size=dim(1,-left-4,1,0)
end
function Window:SelectTab(name)
    local tab=self.Tabs[name]
    if not tab or self.ActiveTab==name then return end
    self:_finish()
    local function style(t,on)
        t.Page.Visible=on
        self:_to(t.Button,"BackgroundTransparency",on and .74 or 1)
        self:_to(t.Label,"TextColor3",on and white or muted)
        self:_to(t.Indicator,"Size",px(3,on and 24 or 0))
    end
    if self.ActiveTab then style(self.Tabs[self.ActiveTab],false) end
    self.ActiveTab=name
    style(tab,true)
    tab.Page.Position=px(12,0)
    self:_to(tab.Page,"Position",px(0,0),.28)
end
function Tab:_row(height,interactive)
    return self.Window:_surface(new(interactive and "TextButton" or "Frame",self.Page,{Size=dim(1,-5,0,height)}))
end
function Tab:CreateSection(title)
    local text=label(self.Page,title or "Section",px(0,0),dim(1,-6,0,30))
    text.Font=Enum.Font.GothamBold
    self.Window:_bind(text,"TextColor3","Light")
    return text
end
function Tab:CreateInfoBox(o)
    o=o or {}
    local r=self:_row(0)
    r.AutomaticSize=Enum.AutomaticSize.Y
    pad(r,15,12)
    list(r,6)
    local heading=label(r,o.Name or "Info",px(0,0),dim(1,0,0,20))
    heading.Font=Enum.Font.GothamBold
    local body=label(r,o.Text or "",px(0,0),dim(1,0,0,0))
    body.LayoutOrder,body.TextColor3,body.TextSize=1,muted,13
    body.TextTruncate=Enum.TextTruncate.None
    body.TextWrapped=true
    body.AutomaticSize=Enum.AutomaticSize.Y
    return body
end
function Tab:CreateButton(o)
    o=o or {}
    local b=self:_row(48,true)
    label(b,o.Name or "Button",px(15,0),dim(1,-55,1,0))
    local arrow=icon(b,"Expand",16,white)
    arrow.Rotation=-90
    arrow.Position=dim(1,-23,.5,0)
    b.Activated:Connect(function() emit(o.Callback) end)
    return b
end
function Tab:CreateSystemButton(o)
    o=o or {}
    local w=self.Window
    local b=round(new("TextButton",self.Page,{Size=dim(1,-5,0,46),Text=o.Name or "Action",Font=Enum.Font.GothamBold,BackgroundTransparency=0}))
    local hover=false
    local function color(t)
        local c=o.Color or t.Accent
        return hover and c:Lerp(white,.12) or c
    end
    w:_bind(b,"BackgroundColor3",color)
    w:_bind(b,"TextColor3",function(t)
        local c=o.Color or t.Accent
        return o.TextColor or ((c.R*.299+c.G*.587+c.B*.114)>.56 and hex("151320") or white)
    end)
    b.MouseEnter:Connect(function() hover=true w:_to(b,"BackgroundColor3",color(w.ThemeData),.13) end)
    b.MouseLeave:Connect(function() hover=false w:_to(b,"BackgroundColor3",color(w.ThemeData),.13) end)
    b.Activated:Connect(function() emit(o.Callback) end)
    return b
end
function Tab:CreateToggle(o)
    o=o or {}
    local w,b,state=self.Window,self:_row(50,true),o.Default==true
    label(b,o.Name or "Toggle",px(15,0),dim(1,-90,1,0))
    local track=round(new("Frame",b,{Position=dim(1,-60,.5,-12),Size=px(45,24),BackgroundTransparency=0}),20)
    local function color(t) return state and t.Accent or hex("504F60") end
    w:_bind(track,"BackgroundColor3",color)
    local knob=round(new("Frame",track,{Size=px(18,18),Position=px(state and 24 or 3,3),BackgroundColor3=white,BackgroundTransparency=0}),20)
    local control={}
    function control:Get() return state end
    function control:Set(v,silent)
        v=v==true
        if state==v then return end
        state=v
        w:_to(track,"BackgroundColor3",color(w.ThemeData))
        w:_to(knob,"Position",px(state and 24 or 3,3))
        if not silent then emit(o.Callback,state) end
    end
    function control:Toggle() self:Set(not state) end
    function control:Destroy() b:Destroy() end
    b.Activated:Connect(function() control:Toggle() end)
    return control
end
function Tab:CreateTextBox(o)
    o=o or {}
    local w,r=self.Window,self:_row(58)
    label(r,o.Name or "Text",px(15,0),dim(.43,-18,1,0))
    local box=round(new("TextBox",r,{Size=dim(.56,-12,0,36),Position=dim(.44,0,.5,-18),BackgroundTransparency=0,
        PlaceholderText=o.Placeholder or "Enter text...",PlaceholderColor3=muted,Text=tostring(o.Default or ""),
        ClearTextOnFocus=false,TextXAlignment=Enum.TextXAlignment.Left,ClipsDescendants=true}))
    pad(box,9,0)
    w:_bind(box,"BackgroundColor3","Sidebar")
    local edge=new("UIStroke",box,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
    w:_bind(edge,"Color",function(t) return box:IsFocused() and t.Accent or t.Stroke end)
    box.Focused:Connect(function() w:_to(edge,"Color",w.ThemeData.Accent) end)
    box.FocusLost:Connect(function(enter)
        w:_to(edge,"Color",w.ThemeData.Stroke)
        if enter or not o.EnterOnly then emit(o.Callback,box.Text) end
    end)
    return box
end
function Tab:CreateSlider(o)
    o=o or {}
    local w,page,r=self.Window,self.Page,self:_row(78)
    local lo,hi,step=tonumber(o.Min) or 0,tonumber(o.Max) or 100,tonumber(o.Step) or 1
    if hi<lo then lo,hi=hi,lo end
    if step<=0 then step=1 end
    label(r,o.Name or "Slider",px(15,0),dim(.7,-15,0,38))
    local txt=label(r,"",scale(.7,0),dim(.3,-15,0,38))
    txt.TextXAlignment=Enum.TextXAlignment.Right
    w:_bind(txt,"TextColor3","Light")
    local hit=new("TextButton",r,{Position=px(18,34),Size=dim(1,-36,0,40)})
    local track=round(new("Frame",hit,{Size=dim(1,0,0,6),Position=px(0,17),BackgroundColor3=hex("565366"),BackgroundTransparency=0}))
    local fill=round(new("Frame",track,{Size=scale(0,1),BackgroundTransparency=0}))
    w:_bind(fill,"BackgroundColor3","Accent")
    local knob=round(new("Frame",fill,{AnchorPoint=center,Position=scale(1,.5),Size=px(16,16),BackgroundColor3=white,BackgroundTransparency=0}),20)
    local control,current={},nil
    function control:Get() return current end
    function control:Set(v,silent,instant)
        v=math.clamp(tonumber(v) or lo,lo,hi)
        if v~=hi then v=math.clamp(math.round((lo+math.round((v-lo)/step)*step)*1e6)/1e6,lo,hi) end
        if v==current then return end
        current=v
        txt.Text=tostring(v)..(o.Suffix or "")
        w:_to(fill,"Size",scale(hi>lo and (v-lo)/(hi-lo) or 0,1),instant and 0 or .2)
        if not silent then emit(o.Callback,v) end
    end
    local function update(i)
        local x=(i.Position.X-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X)
        control:Set(lo+(hi-lo)*math.clamp(x,0,1),o.CallbackOnRelease,true)
    end
    hit.InputBegan:Connect(function(i)
        if not pointer(i) or w.drag then return end
        local prev=page.ScrollingEnabled
        page.ScrollingEnabled=false
        w.drag={input=i,owner=hit,move=update,finish=function()
            page.ScrollingEnabled=prev
            w:_to(knob,"Size",px(16,16))
            if o.CallbackOnRelease then emit(o.Callback,current) end
        end}
        w:_to(knob,"Size",px(20,20),.12)
        update(i)
    end)
    function control:Destroy()
        if w.drag and w.drag.owner==hit then w:_finish() end
        r:Destroy()
    end
    control:Set(o.Default or lo,true,true)
    return control
end
function Tab:CreateDropdown(o)
    o=o or {}
    local w,r=self.Window,self:_row(54)
    r.ClipsDescendants=true
    local head=new("TextButton",r,{Size=dim(1,0,0,54)})
    label(head,o.Name or "Dropdown",px(15,0),dim(.48,-16,1,0))
    local badge=label(head,"",scale(.48,0),dim(.52,-42,1,0))
    badge.TextXAlignment=Enum.TextXAlignment.Right
    w:_bind(badge,"TextColor3","Light")
    local arrow=icon(head,"Expand",15,white)
    arrow.Position=dim(1,-22,.5,0)
    local panel=scroll(w,r)
    panel.Position=px(8,54)
    panel.Visible=false
    list(panel,4)
    local opened,selected,items=false,o.Default,{}
    local buttons,control={},{}
    function control:SetOpen(v)
        opened=v==true and #items>0
        local h=math.min(#items,math.max(1,tonumber(o.MaxVisible) or 5))*42
        panel.Size=dim(1,-16,0,h)
        if opened then panel.Visible=true end
        w:_to(arrow,"Rotation",opened and 180 or 0)
        w:_to(r,"Size",dim(1,-5,0,opened and 62+h or 54),.27,function() panel.Visible=opened end)
    end
    function control:Get() return selected end
    function control:Set(value,silent)
        if value==nil or not table.find(items,value) then return end
        local old=selected
        selected=value
        badge.Text=tostring(value)
        if buttons[old] then w:_to(buttons[old],"BackgroundTransparency",1,.14) end
        w:_to(buttons[value],"BackgroundTransparency",.7,.14)
        if old~=value and not silent then emit(o.Callback,value) end
    end
    function control:Refresh(values)
        for _,b in pairs(buttons) do b:Destroy() end
        buttons,items={},{}
        for _,value in ipairs(values or {}) do
            if not buttons[value] then
                table.insert(items,value)
                local b=round(new("TextButton",panel,{Text=tostring(value),TextXAlignment=Enum.TextXAlignment.Left,
                    LayoutOrder=#items,Size=dim(1,-4,0,38)}))
                buttons[value]=b
                pad(b,12,0)
                w:_bind(b,"BackgroundColor3","Accent")
                b.Activated:Connect(function() control:SetOpen(false) control:Set(value) end)
            end
        end
        if not buttons[selected] then selected=items[1] end
        badge.Text=tostring(selected or "Select")
        if buttons[selected] then buttons[selected].BackgroundTransparency=.7 end
        panel.CanvasPosition=Vector2.zero
        self:SetOpen(false)
    end
    function control:Destroy() r:Destroy() end
    head.Activated:Connect(function() control:SetOpen(not opened) end)
    control:Refresh(o.Items)
    return control
end
function Window:Destroy(fromGui)
    if self.Destroyed then return end
    self.Destroyed,self.IsOpen,self.drag=true,false,nil
    self:_snow()
    for _,conn in ipairs(self.Connections) do conn:Disconnect() end
    for _,map in pairs(self.moves) do
        for key,tw in pairs(map) do map[key]=nil tw:Cancel() tw:Destroy() end
    end
    if not fromGui then self.ScreenGui:Destroy() end
    for _,map in ipairs({self.Connections,self.moves,self.colors,self.Tabs,self.TabButtons,self.Pages}) do table.clear(map) end
    for k,v in pairs(self) do if typeof(v)=="Instance" then self[k]=nil end end
end
Window.Unload=Window.Destroy
return UI
