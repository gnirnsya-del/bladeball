-- VOID | Blade Ball v2.3
-- UI maintenance only; Roblox diagnostics and gameplay logic are unchanged.
-- Original UI and cosmetic improvements; no third-party runtime code bundled.
-- Readable client-side Luau. No downloads, webhooks, or external dependencies.
-- Existing parry approach from the supplied repository is unverified in live games.
-- Local blade cosmetics do not grant inventory items or change server data.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local old = playerGui:FindFirstChild("VOIDBladeBall")
if old then old:Destroy() end
local connections, cosmetics, uiTweens = {}, {}, {}
local running = true
local config = {
    AutoParry = false, SpamParry = false, PingCompensate = true,
    ParryDistance = 55, SpamDistance = 14, EmergencyDist = 11,
    Accuracy = 0.92, SpamCount = 4, SpamDelay = 0.028, ParryCooldown = 0.22,
    BallHighlight = false, Skin = false, Glow = true, Trail = true,
    SkinColor = Color3.fromRGB(170, 91, 255),
    GlowStrength = 1.2, TrailLifetime = 0.18,
}
local theme = {
    bg = Color3.fromRGB(15, 13, 21), sidebar = Color3.fromRGB(20, 16, 29),
    panel = Color3.fromRGB(29, 24, 40), accent = Color3.fromRGB(169, 91, 255),
    text = Color3.fromRGB(242, 237, 250), muted = Color3.fromRGB(157, 149, 176),
}
local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(connections, c)
    return c
end
local function new(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function round(obj, px)
    new("UICorner", obj, {CornerRadius = UDim.new(0, px or 8)})
end
local function text(parent, value, size, pos, dimensions, color)
    return new("TextLabel", parent, {
        BackgroundTransparency = 1, Text = value, TextSize = size,
        Font = Enum.Font.GothamMedium, TextColor3 = color or theme.text,
        Position = pos, Size = dimensions, TextXAlignment = Enum.TextXAlignment.Left,
    })
end
local function button(parent, value, pos, dimensions)
    local obj = new("TextButton", parent, {
        Text = value, Position = pos, Size = dimensions, AutoButtonColor = true,
        BackgroundColor3 = theme.panel, BorderSizePixel = 0,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = theme.text,
    })
    round(obj)
    return obj
end

local gui = new("ScreenGui", playerGui, {
    Name = "VOIDBladeBall", ResetOnSpawn = false, DisplayOrder = 50,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local main = new("Frame", gui, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(560, 390), BackgroundColor3 = theme.bg,
    BorderSizePixel = 0, ClipsDescendants = true,
})
round(main, 12)
local border = new("UIStroke", main, {Color = theme.accent, Transparency = 0.4})
new("UIGradient", border, {Color = ColorSequence.new(theme.accent, Color3.fromRGB(91, 54, 153)), Rotation = 35})
local scale = new("UIScale", main, {Scale = 1})
local function clampWindow()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    local half = main.AbsoluteSize / 2
    local pos = main.Position
    local x = pos.X.Scale * v.X + pos.X.Offset
    local y = pos.Y.Scale * v.Y + pos.Y.Offset
    local marginX = math.min(half.X + 8, v.X / 2)
    local marginY = math.min(half.Y + 8, v.Y / 2)
    x = math.clamp(x, marginX, v.X - marginX)
    y = math.clamp(y, marginY, v.Y - marginY)
    local nextPosition = UDim2.new(pos.X.Scale, x-pos.X.Scale*v.X, pos.Y.Scale, y-pos.Y.Scale*v.Y)
    if main.Position ~= nextPosition then main.Position = nextPosition end
end
local function resize()
    local camera = workspace.CurrentCamera
    if camera then
        local v = camera.ViewportSize
        local nextScale = math.min(1, math.max(0.2, math.min((v.X - 24)/560, (v.Y - 36)/390)))
        if scale.Scale ~= nextScale then scale.Scale = nextScale end
        clampWindow()
    end
end
resize()
local header = new("Frame", main, {
    Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = theme.sidebar, BorderSizePixel = 0,
    Active = true,
})
text(header, "VOID / BLADE BALL", 18, UDim2.fromOffset(15, 0), UDim2.fromOffset(350, 50), theme.accent)
local hide = button(header, "–", UDim2.new(1, -84, 0, 10), UDim2.fromOffset(32, 30))
local close = button(header, "×", UDim2.new(1, -43, 0, 10), UDim2.fromOffset(32, 30))
local reopen = button(gui, "VOID", UDim2.fromOffset(12, 80), UDim2.fromOffset(72, 34))
reopen.Visible = false
local function setVisible(value)
    main.Visible = value
    reopen.Visible = not value
    if value then resize() end
end
connect(hide.Activated, function() setVisible(false) end)
connect(reopen.Activated, function() setVisible(true) end)
local dragStart, dragPosition, dragTouch
connect(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragStart, dragPosition, dragTouch = input.Position, main.Position, input
    end
end)
connect(UserInputService.InputChanged, function(input)
    if dragStart and dragTouch and (input == dragTouch or (dragTouch.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(dragPosition.X.Scale, dragPosition.X.Offset + delta.X, dragPosition.Y.Scale, dragPosition.Y.Offset + delta.Y)
        clampWindow()
    end
end)
connect(UserInputService.InputEnded, function(input)
    if input == dragTouch then dragStart, dragTouch = nil, nil end
end)
connect(UserInputService.WindowFocusReleased, function()
    dragStart, dragTouch = nil, nil
end)
connect(UserInputService.InputBegan, function(input, processed)
    if not processed and not UserInputService:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode.RightShift then setVisible(not main.Visible) end
end)

local side = new("Frame", main, {Position = UDim2.fromOffset(0, 50), Size = UDim2.new(0, 126, 1, -50), BackgroundColor3 = theme.sidebar, BorderSizePixel = 0})
local holder = new("Frame", main, {Position = UDim2.fromOffset(136, 60), Size = UDim2.new(1, -146, 1, -70), BackgroundTransparency = 1})
local tabs, active = {}, nil
local function selectTab(tab)
    for _, t in ipairs(tabs) do
        t.page.Visible = t == tab
        t.button.BackgroundColor3 = t == tab and theme.panel or theme.sidebar
        t.button.TextColor3 = t == tab and theme.accent or theme.muted
    end
    active = tab
end
local function addTab(name)
    local b = button(side, name, UDim2.fromOffset(8, 10 + #tabs * 40), UDim2.fromOffset(110, 34))
    local page = new("ScrollingFrame", holder, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollBarImageColor3 = theme.accent, Visible = false,
    })
    new("UIListLayout", page, {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder})
    local t = {button = b, page = page}
    table.insert(tabs, t)
    connect(b.Activated, function() selectTab(t) end)
    if not active then selectTab(t) end
    return page
end
local function row(page, title, height)
    local frame = new("Frame", page, {Size = UDim2.new(1, -5, 0, height or 38), BackgroundColor3 = theme.panel, BorderSizePixel = 0})
    round(frame)
    text(frame, title, 13, UDim2.fromOffset(12, 0), UDim2.new(1, -100, 1, 0))
    return frame
end
local function toggle(page, title, key, onChange)
    local frame = row(page, title)
    local b = button(frame, "", UDim2.new(1, -72, 0, 6), UDim2.fromOffset(62, 26))
    local function paint()
        b.Text = config[key] and "ON" or "OFF"
        local animation = uiTweens[b]
        if animation then animation:Cancel(); animation:Destroy() end
        animation = TweenService:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = config[key] and theme.accent or theme.sidebar})
        uiTweens[b] = animation
        animation:Play()
    end
    connect(b.Activated, function()
        config[key] = not config[key]
        paint()
        if onChange then onChange() end
    end)
    paint()
    return paint
end
local function slider(page, title, key, low, high, multiplier, onChange)
    multiplier = multiplier or 1
    local frame = row(page, "", 56)
    local label = text(frame, "", 13, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 24))
    local bar = new("TextButton", frame, {Text = "", AutoButtonColor = false, Size = UDim2.new(1, -24, 0, 12), Position = UDim2.fromOffset(12, 32), BackgroundColor3 = theme.sidebar, BorderSizePixel = 0})
    round(bar, 6)
    local fill = new("Frame", bar, {BackgroundColor3 = theme.accent, BorderSizePixel = 0, Active = false})
    round(fill, 6)
    local function paint()
        local shown = math.round(config[key] * multiplier)
        label.Text = title .. ": " .. tostring(shown)
        fill.Size = UDim2.fromScale(math.clamp((shown-low)/(high-low), 0, 1), 1)
    end
    local function set(x)
        if bar.AbsoluteSize.X <= 0 then return end
        local a = math.clamp((x-bar.AbsolutePosition.X)/bar.AbsoluteSize.X, 0, 1)
        local nextValue = math.round(low + (high-low)*a)/multiplier
        if config[key] == nextValue then return end
        config[key] = nextValue
        paint()
        if onChange then onChange() end
    end
    local pressed
    connect(bar.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then pressed = input; set(input.Position.X) end
    end)
    connect(UserInputService.InputChanged, function(input)
        if pressed and (input == pressed or (pressed.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then set(input.Position.X) end
    end)
    connect(UserInputService.InputEnded, function(input) if input == pressed then pressed = nil end end)
    connect(UserInputService.WindowFocusReleased, function() pressed = nil end)
    paint()
    return paint
end
local home = addTab("Overview")
local combat = addTab("Combat")
local visuals = addTab("Visuals")
local skins = addTab("Blade Skin")
local stats = addTab("Statistics")
local settings = addTab("Settings")
local function line(page, initial)
    local f = row(page, "")
    return text(f, initial, 13, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0))
end
line(home, "VOID / clean local client")
local summary = line(home, "Waiting for ball...")
line(home, "Right Shift: show / hide interface")
line(home, "Automation starts OFF. Live compatibility unverified.")
toggle(combat, "Auto-parry", "AutoParry")
toggle(combat, "Clash spam parry", "SpamParry")
toggle(combat, "Ping compensation", "PingCompensate")
slider(combat, "Parry distance", "ParryDistance", 10, 100)
slider(combat, "Timing accuracy %", "Accuracy", 0, 100, 100)
slider(combat, "Emergency distance", "EmergencyDist", 3, 30)
slider(combat, "Clash distance", "SpamDistance", 5, 35)
slider(combat, "Clash attempts", "SpamCount", 1, 8)
toggle(visuals, "Ball highlight", "BallHighlight")
local visSpeed = line(visuals, "Ball speed: —")
local visDistance = line(visuals, "Ball distance: —")
local visTarget = line(visuals, "Target: —")
local speedLabel = line(stats, "Ball speed: —")
local distanceLabel = line(stats, "Distance: —")
local fpsLabel = line(stats, "FPS: —")
local pingLabel = line(stats, "Ping: —")
local attemptsLabel = line(stats, "Parry calls: 0")
local curveLabel = line(stats, "Curve estimate: —")
local remoteLabel = line(stats, "Parry endpoint: not checked")
line(settings, "Right Shift: show / hide")
line(settings, "Close ×: stop and unload")
line(settings, "No external downloads or inventory changes")

-- Cosmetic effects are separate instances; nothing is written to the actual sword.
local currentBlade, cosmeticSignature
local skinStatus = line(skins, "Equip a blade to preview a skin")
local function clearCosmetics()
    for i = #cosmetics, 1, -1 do
        local obj = cosmetics[i]
        pcall(function() obj:Destroy() end)
    end
    table.clear(cosmetics)
    currentBlade, cosmeticSignature = nil, nil
end
local function findBlade()
    local char = player.Character
    if not char then return nil end
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then
        local p = tool:FindFirstChild("Blade", true) or tool:FindFirstChild("Handle", true)
        if p and p:IsA("BasePart") then return p end
        return tool:FindFirstChildWhichIsA("BasePart", true)
    end
    -- Some experiences render swords as a model rather than a Tool.
    for _, child in ipairs(char:GetChildren()) do
        local name = string.lower(child.Name)
        if name:find("sword", 1, true) or name:find("blade", 1, true) or name:find("katana", 1, true) then
            if child:IsA("BasePart") then return child end
            local part = child:FindFirstChildWhichIsA("BasePart", true)
            if part then return part end
        end
    end
end
local function cosmetic(class, parent, props)
    local instance = new(class, parent, props)
    table.insert(cosmetics, instance)
    return instance
end
local function updateCosmetics()
    if not config.Skin then
        clearCosmetics(); skinStatus.Text = "Skin: default"; return
    end
    local blade = findBlade()
    if not blade then clearCosmetics(); skinStatus.Text = "Skin: no supported equipped blade"; return end
    local signature = table.concat({tostring(config.SkinColor), tostring(config.Glow), tostring(config.Trail), tostring(config.GlowStrength), tostring(config.TrailLifetime)}, ":")
    if currentBlade == blade and cosmeticSignature == signature then
        local intact = true
        for _, obj in ipairs(cosmetics) do
            if not obj.Parent then intact = false; break end
        end
        if intact and #cosmetics > 0 then return end
    end
    clearCosmetics()
    currentBlade, cosmeticSignature = blade, signature
    local c = config.SkinColor
    cosmetic("Highlight", blade, {Adornee = blade, FillColor = c, OutlineColor = c, FillTransparency = 0.35, OutlineTransparency = 0.1, DepthMode = Enum.HighlightDepthMode.Occluded})
    if config.Glow then cosmetic("PointLight", blade, {Color = c, Brightness = config.GlowStrength, Range = 8, Shadows = false}) end
    if config.Trail then
        local s = blade.Size
        local axis = s.Y >= s.X and s.Y >= s.Z and Vector3.new(0, s.Y/2, 0) or (s.X >= s.Z and Vector3.new(s.X/2, 0, 0) or Vector3.new(0, 0, s.Z/2))
        local a = cosmetic("Attachment", blade, {Position = -axis})
        local b = cosmetic("Attachment", blade, {Position = axis})
        cosmetic("Trail", blade, {Attachment0 = a, Attachment1 = b, Color = ColorSequence.new(c), Lifetime = config.TrailLifetime, LightEmission = 0.6, Transparency = NumberSequence.new(0.15, 1), FaceCamera = true})
    end
    skinStatus.Text = "Skin: local preview active"
end
local paintSkin = toggle(skins, "Custom blade skin", "Skin", updateCosmetics)
local paintGlow = toggle(skins, "Blade glow", "Glow", updateCosmetics)
local paintTrail = toggle(skins, "Blade trail", "Trail", updateCosmetics)
local paintStrength = slider(skins, "Glow intensity %", "GlowStrength", 0, 300, 100, updateCosmetics)
local paintLifetime = slider(skins, "Trail duration (ms)", "TrailLifetime", 50, 800, 1000, updateCosmetics)
local colorPreview = line(skins, "Selected color: Amethyst")
colorPreview.TextColor3 = config.SkinColor
local resetRow = row(skins, "Restore cosmetic defaults")
local reset = button(resetRow, "Reset", UDim2.new(1, -78, 0, 6), UDim2.fromOffset(68, 26))
connect(reset.Activated, function()
    config.Skin, config.Glow, config.Trail = false, true, true
    config.GlowStrength, config.TrailLifetime = 1.2, 0.18
    config.SkinColor = Color3.fromRGB(170, 91, 255)
    colorPreview.Text = "Selected color: Amethyst"
    colorPreview.TextColor3 = config.SkinColor
    paintSkin(); paintGlow(); paintTrail(); paintStrength(); paintLifetime()
    updateCosmetics()
end)
local palettes = {
    {"Amethyst", Color3.fromRGB(170, 91, 255)}, {"Crimson", Color3.fromRGB(255, 55, 80)},
    {"Frost", Color3.fromRGB(80, 210, 255)}, {"Emerald", Color3.fromRGB(64, 240, 145)},
    {"Gold", Color3.fromRGB(255, 195, 65)}, {"White", Color3.fromRGB(240, 240, 255)},
    {"Rose", Color3.fromRGB(255, 120, 200)}, {"Ocean", Color3.fromRGB(55, 100, 255)},
}
for _, item in ipairs(palettes) do
    local f = row(skins, item[1])
    local b = button(f, "Select", UDim2.new(1, -78, 0, 6), UDim2.fromOffset(68, 26))
    b.BackgroundColor3 = item[2]; b.TextColor3 = theme.bg
    connect(b.Activated, function()
        config.SkinColor = item[2]
        colorPreview.Text = "Selected color: " .. item[1]
        colorPreview.TextColor3 = config.SkinColor
        updateCosmetics()
    end)
end

-- Ball observation and the supplied repository's original parry heuristics.
local function getPing()
    local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() / 1000 end)
    if ok and type(ping) == "number" then return math.clamp(ping, 0, 0.6), true end
    return 0.08, false
end
local function getBall()
    local folder = workspace:FindFirstChild("Balls")
    if folder then
        local fallback
        for _, v in ipairs(folder:GetChildren()) do
            local p = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart")
            if p then
                if v:GetAttribute("realBall") == true or p:GetAttribute("realBall") == true then return p end
                fallback = fallback or p
            end
        end
        if fallback then return fallback end
    end
    local p = workspace:FindFirstChild("Ball")
    if p and p:IsA("BasePart") then return p end
end
local function velocity(ball)
    local z = ball:FindFirstChild("zoomies")
    if z then
        if z:IsA("BodyVelocity") and z.Velocity.Magnitude > 1 then return z.Velocity end
        if z:IsA("Vector3Value") and z.Value.Magnitude > 1 then return z.Value end
    end
    local bv = ball:FindFirstChildOfClass("BodyVelocity")
    if bv and bv.Velocity.Magnitude > 1 then return bv.Velocity end
    return ball.AssemblyLinearVelocity
end
local function targeted(ball, char)
    local attr = ball:GetAttribute("target")
    if typeof(attr) == "Instance" then return attr == player or attr == char end
    if type(attr) == "string" and attr ~= "" then return attr == player.Name or attr == player.DisplayName end
    if char and char:FindFirstChild("Highlight") then return true end
    return nil
end
local ballHighlight = new("Highlight", workspace, {Enabled = false, FillColor = theme.accent, OutlineColor = theme.text, FillTransparency = 0.6, DepthMode = Enum.HighlightDepthMode.Occluded})
local PARRY_NAMES = {"ParryButtonPress", "kni:ParryMain", "ParryAttempt", "Parry", "parry", "Deflect", "Block"}
local remote, lastSearch, lastParry, spamming, attempts = nil, -math.huge, -math.huge, false, 0
local function isRemote(i)
    return i and (i:IsA("RemoteEvent") or i:IsA("RemoteFunction") or i:IsA("BindableEvent") or i:IsA("BindableFunction"))
end
local function findRemote()
    local scopes = {ReplicatedStorage:FindFirstChild("Remotes"), ReplicatedStorage}
    if not scopes[1] then scopes = {ReplicatedStorage} end
    for _, scope in ipairs(scopes) do
        for _, name in ipairs(PARRY_NAMES) do
            local r = scope:FindFirstChild(name, true)
            if isRemote(r) then return r end
        end
    end
end
local busy = false
local function doParry(spam)
    if not running or not config.AutoParry or busy then return end
    local now = os.clock()
    if now-lastParry < (spam and config.SpamDelay or config.ParryCooldown) then return end
    if not remote or not remote.Parent then
        if now-lastSearch < 1 then return end
        lastSearch = now
        remote = findRemote()
        if not remote then return end
    end
    lastParry, busy = now, true
    local r = remote
    task.spawn(function()
        local ok = pcall(function()
            if not running or not config.AutoParry then return end
            if r:IsA("BindableEvent") then r:Fire()
            elseif r:IsA("RemoteEvent") then r:FireServer()
            elseif r:IsA("RemoteFunction") then r:InvokeServer()
            elseif r:IsA("BindableFunction") then r:Invoke() end
            attempts += 1
        end)
        busy = false
        if not ok then remote = nil end
    end)
end
local function inClash(position)
    for _, other in ipairs(Players:GetPlayers()) do
        local char = other ~= player and other.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if root and hum and hum.Health > 0 and (root.Position-position).Magnitude <= config.SpamDistance + 10 then return true end
    end
    return false
end
local function startSpam()
    if spamming or not config.SpamParry then return end
    spamming = true
    task.spawn(function()
        for _ = 1, config.SpamCount do
            task.wait(config.SpamDelay)
            if not running or not config.AutoParry or not config.SpamParry then break end
            doParry(true)
        end
        spamming = false
    end)
end
local lastBall, lastVel = nil, Vector3.zero
local fps = 60
local lastUI = -math.huge
connect(RunService.RenderStepped, function(dt)
    fps += (1/math.max(dt, 0.001)-fps)*0.08
end)
connect(RunService.Heartbeat, function(dt)
    if not running then return end
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local ball = getBall()
    local dist, speed, curve, target = nil, nil, false, nil
    local ping, pingKnown = getPing()
    ballHighlight.Adornee = ball
    ballHighlight.Enabled = ball ~= nil and config.BallHighlight
    if ball and root then
        local offset = root.Position-ball.Position
        dist = offset.Magnitude
        local vel = velocity(ball)
        speed = vel.Magnitude
        local accel = lastBall == ball and (vel-lastVel) or Vector3.zero
        lastBall, lastVel = ball, vel
        target = targeted(ball, char)
        if dist > 0.05 then
            local direction = offset.Unit
            local closing = speed > 1 and vel.Unit:Dot(direction) or 0
            curve = accel.Magnitude > 15 and accel.Unit:Dot(direction) > 0.35 and closing > -0.2
            local coming = closing > 0.45 or curve or dist <= config.EmergencyDist
            local eligible = target ~= false and (target ~= nil or coming) and not (target == true and closing < 0.15 and not curve and dist > config.EmergencyDist)
            if config.AutoParry and hum and hum.Health > 0 and eligible and dist <= config.ParryDistance then
                local usedPing = config.PingCompensate and ping or 0
                local window = (0.16 + usedPing * 0.85)*(0.75 + 0.25*math.clamp(config.Accuracy, 0, 1)) + math.clamp(speed/900, 0, 0.1)
                local emergency = dist <= config.EmergencyDist and (speed >= 10 or target == true)
                local timed = coming and speed >= 8 and dist/math.max(speed, 1) <= window
                if emergency or timed then
                    doParry(false)
                    if dist <= config.SpamDistance and inClash(ball.Position) then startSpam() end
                end
            end
        end
    else
        lastBall, lastVel = nil, Vector3.zero
    end
    local now = os.clock()
    if now-lastUI >= 0.2 then
        lastUI = now
        local s = speed and string.format("%.1f studs/s", speed) or "—"
        local d = dist and string.format("%.1f studs", dist) or "—"
        visSpeed.Text, speedLabel.Text = "Ball speed: "..s, "Ball speed: "..s
        visDistance.Text, distanceLabel.Text = "Distance: "..d, "Distance: "..d
        visTarget.Text = "Target: "..(target == true and "You" or target == false and "Other" or "Unknown")
        summary.Text = ball and ("Ball: "..s.." / "..d) or "Waiting for ball..."
        fpsLabel.Text = string.format("FPS: %.0f", fps)
        pingLabel.Text = pingKnown and string.format("Ping: %.0f ms", ping*1000) or "Ping: unavailable"
        attemptsLabel.Text = "Parry calls: "..attempts.." (not confirmed hits)"
        curveLabel.Text = "Curve estimate: "..(curve and "Yes" or "No")
        remoteLabel.Text = "Parry endpoint: "..(remote and remote.Name or "Not resolved")
        updateCosmetics()
        resize()
    end
end)
local function cleanup(destroyGui)
    if not running then return end
    running = false
    config.AutoParry, config.SpamParry = false, false
    for i = #connections, 1, -1 do
        local c = connections[i]
        pcall(function() c:Disconnect() end)
    end
    table.clear(connections)
    for _, animation in pairs(uiTweens) do
        animation:Cancel()
        animation:Destroy()
    end
    table.clear(uiTweens)
    clearCosmetics()
    ballHighlight:Destroy()
    if destroyGui then gui:Destroy() end
end
connect(close.Activated, function() cleanup(true) end)
connect(gui.Destroying, function() cleanup(false) end)
