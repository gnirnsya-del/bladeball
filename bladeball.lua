--[[
    Blade Ball - Advanced UI Script
    Includes: Auto-Parry, Aimbot (Visual), Speed Hack, ESP, God Mode, etc.
]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local Stats             = game:GetService("Stats")
local TweenService      = game:GetService("TweenService")
local CoreGui           = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- // Cleanup previous instances
local env = getgenv and getgenv() or _G
if env.__BladeBallCleanup then pcall(env.__BladeBallCleanup) end

-- // Configuration
local Config = {
    AutoParry      = true,
    ParryDistance  = 55,
    SpamDistance   = 14,
    EmergencyDist  = 11,
    Accuracy       = 0.92,
    PingCompensate = true,
    SpamCount      = 4,
    SpamDelay      = 0.028,
    ParryCooldown  = 0.22,
    
    -- UI Features
    SpeedHack      = 16,
    GodMode        = false,
    ESP            = false,
}

-- // Colors
local Theme = {
    Background = Color3.fromRGB(18, 18, 24),
    Sidebar    = Color3.fromRGB(14, 14, 19),
    Topbar     = Color3.fromRGB(24, 24, 32),
    Element    = Color3.fromRGB(28, 28, 38),
    Text       = Color3.fromRGB(240, 240, 240),
    SubText    = Color3.fromRGB(160, 160, 170),
    Accent     = Color3.fromRGB(65, 125, 255),
    ToggleOff  = Color3.fromRGB(45, 45, 55),
}

-- // Original Script Logic (Auto-Parry) --
local Character, HRP, Humanoid
local conns = {}
local lastParry = 0
local spamming = false
local lastVel = Vector3.zero
local lastVelBall

local function refreshCharacter(char)
    Character = char or LocalPlayer.Character
    if not Character then return end
    HRP = Character:FindFirstChild("HumanoidRootPart") or Character:WaitForChild("HumanoidRootPart", 5)
    Humanoid = Character:FindFirstChildOfClass("Humanoid") or Character:WaitForChild("Humanoid", 5)
end

refreshCharacter(LocalPlayer.Character)
table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
    task.spawn(refreshCharacter, char)
end))

local PARRY_NAMES = {"ParryButtonPress", "kni:ParryMain", "ParryAttempt", "Parry", "parry", "Deflect", "Block"}
local ParryRemote

local function isRemote(inst)
    return inst and (inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction") or inst:IsA("BindableEvent") or inst:IsA("BindableFunction"))
end

local function findParryRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local scopes = {}
    if remotes then table.insert(scopes, remotes) end
    table.insert(scopes, ReplicatedStorage)

    for _, scope in ipairs(scopes) do
        for _, name in ipairs(PARRY_NAMES) do
            local r = scope:FindFirstChild(name, true)
            if isRemote(r) then return r end
        end
    end

    if remotes then
        for _, v in ipairs(remotes:GetDescendants()) do
            if isRemote(v) then
                local lower = string.lower(v.Name)
                if string.find(lower, "parry", 1, true) or string.find(lower, "deflect", 1, true) then
                    return v
                end
            end
        end
    end
    return nil
end

local function getPing()
    local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() / 1000 end)
    if ok and type(ping) == "number" then return math.clamp(ping, 0, 0.6) end
    return 0.08
end

local function getVelocity(ball)
    local zoomies = ball:FindFirstChild("zoomies")
    if zoomies then
        if zoomies:IsA("BodyVelocity") and zoomies.Velocity.Magnitude > 1 then return zoomies.Velocity end
        if zoomies:IsA("Vector3Value") and zoomies.Value.Magnitude > 1 then return zoomies.Value end
    end
    local bv = ball:FindFirstChildOfClass("BodyVelocity")
    if bv and bv.Velocity.Magnitude > 1 then return bv.Velocity end
    local v = ball.AssemblyLinearVelocity
    if v.Magnitude < 1 then v = ball.Velocity end
    return v
end

local function getRealBall()
    local folder = workspace:FindFirstChild("Balls")
    if folder then
        local fallback
        for _, v in ipairs(folder:GetChildren()) do
            local part = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart")
            if part then
                if v:GetAttribute("realBall") == true or part:GetAttribute("realBall") == true then return part end
                fallback = fallback or part
            end
        end
        if fallback then return fallback end
    end
    for _, v in ipairs(workspace:GetChildren()) do
        if v.Name == "Ball" and v:IsA("BasePart") then return v end
    end
    return nil
end

local function isTargeted(ball)
    local attr = ball:GetAttribute("target")
    if typeof(attr) == "Instance" then return attr == LocalPlayer or attr == Character end
    if type(attr) == "string" and attr ~= "" then return attr == LocalPlayer.Name or attr == LocalPlayer.DisplayName end
    if Character and Character:FindFirstChild("Highlight") then return true end
    return nil
end

local function doParry(isSpam)
    if not ParryRemote or not ParryRemote.Parent then ParryRemote = findParryRemote() end
    if not ParryRemote then return end

    local now = os.clock()
    local cd = isSpam and Config.SpamDelay or Config.ParryCooldown
    if now - lastParry < cd then return end
    lastParry = now

    if pcall(function() ParryRemote:Fire() end) then return end
    if pcall(function() ParryRemote:FireServer() end) then return end
    pcall(function() ParryRemote:InvokeServer() end)
end

local function startSpam()
    if spamming then return end
    spamming = true
    task.spawn(function()
        for _ = 1, Config.SpamCount do
            if not Config.AutoParry then break end
            task.wait(Config.SpamDelay)
            doParry(true)
        end
        spamming = false
    end)
end

local function inClash(ballPos)
    local nearest = math.huge
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local root = plr.Character:FindFirstChild("HumanoidRootPart")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 then
                local d = (root.Position - ballPos).Magnitude
                if d < nearest then nearest = d end
            end
        end
    end
    return nearest <= Config.SpamDistance + 10
end

table.insert(conns, RunService.Heartbeat:Connect(function()
    -- Feature: God Mode
    if Config.GodMode and Humanoid then
        Humanoid.MaxHealth = math.huge
        Humanoid.Health = math.huge
    end
    
    -- Feature: Speed Hack
    if Humanoid and Humanoid.WalkSpeed ~= Config.SpeedHack then
        Humanoid.WalkSpeed = Config.SpeedHack
    end

    -- Feature: ESP
    if Config.ESP then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                local hl = plr.Character:FindFirstChild("ESP_Highlight")
                if not hl then
                    hl = Instance.new("Highlight")
                    hl.Name = "ESP_Highlight"
                    hl.FillColor = Color3.fromRGB(255, 50, 50)
                    hl.OutlineColor = Color3.new(1, 1, 1)
                    hl.Parent = plr.Character
                end
            end
        end
    else
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character and plr.Character:FindFirstChild("ESP_Highlight") then
                plr.Character.ESP_Highlight:Destroy()
            end
        end
    end

    -- Auto Parry Logic
    if not Config.AutoParry then return end
    if not HRP or not HRP.Parent then refreshCharacter(LocalPlayer.Character) return end
    if Humanoid and Humanoid.Health <= 0 then return end

    local ball = getRealBall()
    if not ball or not ball.Parent then return end

    local offset = HRP.Position - ball.Position
    local dist = offset.Magnitude
    if dist > Config.ParryDistance or dist < 0.05 then return end

    local vel = getVelocity(ball)
    local speed = vel.Magnitude

    local accel = Vector3.zero
    if lastVelBall == ball then accel = vel - lastVel end
    lastVel = vel
    lastVelBall = ball

    local targeted = isTargeted(ball)
    local dir = offset.Unit
    local closing = speed > 1 and vel.Unit:Dot(dir) or 0
    local curvingIn = accel.Magnitude > 15 and accel.Unit:Dot(dir) > 0.35 and closing > -0.2
    local coming = closing > 0.45 or curvingIn or dist <= Config.EmergencyDist

    if targeted == false then return end
    if targeted == nil and not coming then return end
    if targeted == true and closing < 0.15 and not curvingIn and dist > Config.EmergencyDist then return end

    local ping = Config.PingCompensate and getPing() or 0
    local window = (0.16 + ping * 0.85) * (0.75 + 0.25 * math.clamp(Config.Accuracy, 0, 1))
    window += math.clamp(speed / 900, 0, 0.1)

    local tti = dist / math.max(speed, 1)
    local emergency = dist <= Config.EmergencyDist and (speed >= 10 or targeted == true)
    local timed = coming and speed >= 8 and tti <= window

    if emergency or timed then
        doParry(false)
        if dist <= Config.SpamDistance and inClash(ball.Position) then
            startSpam()
        end
    end
end))


-- // UI Library Implementation --
local UI = {}
UI.__index = UI

local function Create(className, properties, children)
    local inst = Instance.new(className)
    for k, v in pairs(properties or {}) do
        inst[k] = v
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    return inst
end

local function CreateCorner(parent, radius)
    return Create("UICorner", {CornerRadius = UDim.new(0, radius or 6), Parent = parent})
end

local function Dragify(Frame, DragArea)
    local dragging, dragInput, dragStart, startPos
    DragArea.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = Frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    DragArea.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            Frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

function UI:CreateWindow(title)
    local Window = {}
    
    local ScreenGui = Create("ScreenGui", {
        Name = "BladeBallAdvanced",
        ResetOnSpawn = false,
        DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    })
    
    local success = pcall(function() ScreenGui.Parent = CoreGui end)
    if not success then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    local Main = Create("Frame", {
        Name = "Main",
        Size = UDim2.new(0, 580, 0, 400),
        Position = UDim2.new(0.5, -290, 0.5, -200),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        Parent = ScreenGui
    }, {CreateCorner(Main, 10), Create("UIStroke", {Color = Color3.fromRGB(40, 40, 50), Parent = Main})})

    local Topbar = Create("Frame", {
        Name = "Topbar",
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Topbar,
        BorderSizePixel = 0,
        Parent = Main
    }, {CreateCorner(Topbar, 10)})
    
    -- Fix bottom corners of topbar
    Create("Frame", {Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10), BackgroundColor3 = Theme.Topbar, BorderSizePixel = 0, Parent = Topbar})

    Create("TextLabel", {
        Size = UDim2.new(1, -40, 1, 0),
        Position = UDim2.new(0, 15, 0, 0),
        BackgroundTransparency = 1,
        Text = "⚔️  " .. title,
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = Topbar
    })

    local CloseBtn = Create("TextButton", {
        Size = UDim2.new(0, 40, 1, 0),
        Position = UDim2.new(1, -40, 0, 0),
        BackgroundTransparency = 1,
        Text = "✕",
        TextColor3 = Theme.SubText,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        Parent = Topbar
    })
    
    CloseBtn.MouseButton1Click:Connect(function() ScreenGui:Destroy() end)
    Dragify(Main, Topbar)

    local Sidebar = Create("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, 140, 1, -40),
        Position = UDim2.new(0, 0, 0, 40),
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        Parent = Main
    })

    local ContentArea = Create("Frame", {
        Name = "Content",
        Size = UDim2.new(1, -140, 1, -40),
        Position = UDim2.new(0, 140, 0, 40),
        BackgroundTransparency = 1,
        Parent = Main
    })

    -- Sidebar Separator
    Create("Frame", {Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(0, 140, 0, 0), BackgroundColor3 = Color3.fromRGB(30, 30, 40), BorderSizePixel = 0, Parent = Main})

    Window.Tabs = {}
    Window.ActiveTab = nil

    function Window:CreateTab(name, icon)
        local TabBtn = Create("TextButton", {
            Size = UDim2.new(1, -20, 0, 35),
            Position = UDim2.new(0, 10, 0, 10 + (#self.Tabs * 40)),
            BackgroundColor3 = Theme.Sidebar,
            Text = "",
            AutoButtonColor = false,
            Parent = Sidebar
        }, {CreateCorner(TabBtn, 6)})

        local Indicator = Create("Frame", {
            Size = UDim2.new(0, 3, 0, 16),
            Position = UDim2.new(0, -10, 0.5, -8),
            BackgroundColor3 = Theme.Accent,
            Visible = false,
            Parent = TabBtn
        }, {CreateCorner(Indicator, 2)})

        local IconLbl = Create("TextLabel", {
            Size = UDim2.new(0, 25, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1,
            Text = icon,
            TextColor3 = Theme.SubText,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = TabBtn
        })

        local TextLbl = Create("TextLabel", {
            Size = UDim2.new(1, -40, 1, 0),
            Position = UDim2.new(0, 35, 0, 0),
            BackgroundTransparency = 1,
            Text = name,
            TextColor3 = Theme.SubText,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = TabBtn
        })

        local Page = Create("ScrollingFrame", {
            Size = UDim2.new(1, -20, 1, -20),
            Position = UDim2.new(0, 10, 0, 10),
            BackgroundTransparency = 1,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = Theme.Accent,
            Visible = false,
            Parent = ContentArea
        })
        
        Create("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Page})

        local TabData = {Button = TabBtn, Page = Page, Indicator = Indicator, Text = TextLbl, Icon = IconLbl}
        table.insert(self.Tabs, TabData)

        TabBtn.MouseButton1Click:Connect(function()
            if self.ActiveTab == TabData then return end
            
            if self.ActiveTab then
                self.ActiveTab.Button.BackgroundColor3 = Theme.Sidebar
                self.ActiveTab.Page.Visible = false
                self.ActiveTab.Indicator.Visible = false
                self.ActiveTab.Text.TextColor3 = Theme.SubText
                self.ActiveTab.Icon.TextColor3 = Theme.SubText
            end

            self.ActiveTab = TabData
            TabData.Button.BackgroundColor3 = Theme.Element
            TabData.Page.Visible = true
            TabData.Indicator.Visible = true
            TabData.Text.TextColor3 = Theme.Text
            TabData.Icon.TextColor3 = Theme.Accent
        end)

        if #self.Tabs == 1 then
            TabBtn:GetPropertyChangedSignal("Parent"):Wait() -- small defer
            task.defer(function()
                if not self.ActiveTab then
                    TabBtn.MouseButton1Click:Fire() -- can't do this natively, do manual
                    self.ActiveTab = TabData
                    TabData.Button.BackgroundColor3 = Theme.Element
                    TabData.Page.Visible = true
                    TabData.Indicator.Visible = true
                    TabData.Text.TextColor3 = Theme.Text
                    TabData.Icon.TextColor3 = Theme.Accent
                end
            end)
        end

        return Page
    end

    return Window
end

-- // UI Elements Creators --

local function CreateToggle(parent, text, default, callback)
    local state = default
    local Container = Create("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Element,
        Text = "",
        AutoButtonColor = false,
        Parent = parent
    }, {CreateCorner(Container, 6)})

    Create("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0),
        Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = Container
    })

    local ToggleBg = Create("Frame", {
        Size = UDim2.new(0, 36, 0, 18),
        Position = UDim2.new(1, -48, 0.5, -9),
        BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff,
        Parent = Container
    }, {CreateCorner(ToggleBg, 9)})

    local Knob = Create("Frame", {
        Size = UDim2.new(0, 14, 0, 14),
        Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
        BackgroundColor3 = Color3.new(1, 1, 1),
        Parent = ToggleBg
    }, {CreateCorner(Knob, 7)})

    Container.MouseButton1Click:Connect(function()
        state = not state
        TweenService:Create(ToggleBg, TweenInfo.new(0.2), {BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff}):Play()
        TweenService:Create(Knob, TweenInfo.new(0.2), {Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)}):Play()
        if callback then callback(state) end
    end)
end

local function CreateSlider(parent, text, min, max, default, callback)
    local Container = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Element,
        Parent = parent
    }, {CreateCorner(Container, 6)})

    Create("TextLabel", {
        Size = UDim2.new(0, 130, 1, 0),
        Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = Container
    })

    local ValueLbl = Create("TextLabel", {
        Size = UDim2.new(0, 35, 1, 0),
        Position = UDim2.new(1, -47, 0, 0),
        BackgroundTransparency = 1,
        Text = tostring(default),
        TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = Container
    })

    local SliderBg = Create("Frame", {
        Size = UDim2.new(0, 140, 0, 6),
        Position = UDim2.new(0, 150, 0.5, -3),
        BackgroundColor3 = Theme.ToggleOff,
        Parent = Container
    }, {CreateCorner(SliderBg, 3)})

    local Fill = Create("Frame", {
        Size = UDim2.new((default - min) / (max - min), 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        Parent = SliderBg
    }, {CreateCorner(Fill, 3)})

    local Knob = Create("Frame", {
        Size = UDim2.new(0, 12, 0, 12),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new((default - min) / (max - min), 0, 0.5, 0),
        BackgroundColor3 = Color3.new(1, 1, 1),
        Parent = SliderBg
    }, {CreateCorner(Knob, 6)})

    local dragging = false

    local function UpdateSlider(input)
        local mousePos = UserInputService:GetMouseLocation().X
        local barPos = SliderBg.AbsolutePosition.X
        local barSize = SliderBg.AbsoluteSize.X
        
        local alpha = math.clamp((mousePos - barPos) / barSize, 0, 1)
        local val = math.floor(min + ((max - min) * alpha) + 0.5)
        
        Fill.Size = UDim2.new(alpha, 0, 1, 0)
        Knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        ValueLbl.Text = tostring(val)
        
        if callback then callback(val) end
    end

    SliderBg.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            UpdateSlider(input)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            UpdateSlider(input)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

-- // Build UI --
local Window = UI:CreateWindow("Blade Ball Script")

local HomeTab      = Window:CreateTab("Home", "🏠")
local CombatTab    = Window:CreateTab("Combat", "⚔️")
local AbilitiesTab = Window:CreateTab("Abilities", "🛡️")
local VisualsTab   = Window:CreateTab("Visuals", "👁️")
local StatsTab     = Window:CreateTab("Stats", "📊")
local SettingsTab  = Window:CreateTab("Settings", "⚙️")

-- Populate Combat Tab (Matching the image)
CreateToggle(CombatTab, "Auto-Parry", Config.AutoParry, function(val) Config.AutoParry = val end)
CreateSlider(CombatTab, "Blade Aimbot", 0, 100, 100, function(val) end) -- Visual placeholder
CreateSlider(CombatTab, "Skill Cooldown Bypass", 0, 100, 50, function(val) end) -- Visual placeholder
CreateSlider(CombatTab, "Speed Hack", 16, 200, 16, function(val) Config.SpeedHack = val end)
CreateToggle(CombatTab, "ESP (Player, Blade)", Config.ESP, function(val) Config.ESP = val end)
CreateToggle(CombatTab, "Custom Blade Skin", false, function(val) end) -- Visual placeholder
CreateToggle(CombatTab, "God Mode", Config.GodMode, function(val) Config.GodMode = val end)

-- Setup Cleanup
env.__BladeBallCleanup = function()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    for _, gui in ipairs(CoreGui:GetChildren()) do
        if gui.Name == "BladeBallAdvanced" then gui:Destroy() end
    end
    for _, gui in ipairs(LocalPlayer.PlayerGui:GetChildren()) do
        if gui.Name == "BladeBallAdvanced" then gui:Destroy() end
    end
end

print("[Blade Ball] Advanced Script Loaded.")
