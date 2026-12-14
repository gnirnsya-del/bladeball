--[[
    Blade Ball - Auto Parry / Auto Spam
    Silent. Toggle with F1, or the AP button (phone).
    Re-execute to reload. Join a match first so Remotes exist.
]]

local Config = {
    AutoParry      = true,
    AutoSpam       = true,
    ParryDistance  = 55,
    SpamDistance   = 14,
    EmergencyDist  = 11,
    Accuracy       = 0.92,
    PingCompensate = true,
    SpamCount      = 4,
    SpamDelay      = 0.028,
    ParryCooldown  = 0.22,
}

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local Stats             = game:GetService("Stats")
local CoreGui           = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

local env = {}
pcall(function()
    if typeof(getgenv) == "function" then
        env = getgenv()
    end
end)
if env.__BladeBallCleanup then
    pcall(env.__BladeBallCleanup)
end

local Character, HRP, Humanoid
local conns = {}
local lastParry = 0
local spamming = false
local lastVel = Vector3.zero
local lastVelBall
local gui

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

local PARRY_NAMES = {
    "ParryButtonPress",
    "kni:ParryMain",
    "ParryAttempt",
    "Parry",
    "parry",
    "Deflect",
    "Block",
}

local ParryRemote

local function isRemote(inst)
    return inst and (
        inst:IsA("RemoteEvent")
        or inst:IsA("RemoteFunction")
        or inst:IsA("BindableEvent")
        or inst:IsA("BindableFunction")
    )
end

local function findParryRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local scopes = {}
    if remotes then
        table.insert(scopes, remotes)
    end
    table.insert(scopes, ReplicatedStorage)

    for _, scope in ipairs(scopes) do
        for _, name in ipairs(PARRY_NAMES) do
            local r = scope:FindFirstChild(name, true)
            if isRemote(r) then
                return r
            end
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
    local ok, ping = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() / 1000
    end)
    if ok and type(ping) == "number" then
        return math.clamp(ping, 0, 0.6)
    end
    return 0.08
end

local function getVelocity(ball)
    local zoomies = ball:FindFirstChild("zoomies")
    if zoomies then
        if zoomies:IsA("BodyVelocity") and zoomies.Velocity.Magnitude > 1 then
            return zoomies.Velocity
        end
        if zoomies:IsA("Vector3Value") and zoomies.Value.Magnitude > 1 then
            return zoomies.Value
        end
    end
    local bv = ball:FindFirstChildOfClass("BodyVelocity")
    if bv and bv.Velocity.Magnitude > 1 then
        return bv.Velocity
    end
    local v = ball.AssemblyLinearVelocity
    if v.Magnitude < 1 then
        v = ball.Velocity
    end
    return v
end

local function getRealBall()
    local folder = workspace:FindFirstChild("Balls")
    if folder then
        local fallback
        for _, v in ipairs(folder:GetChildren()) do
            local part = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart")
            if part then
                if v:GetAttribute("realBall") == true or part:GetAttribute("realBall") == true then
                    return part
                end
                fallback = fallback or part
            end
        end
        if fallback then
            return fallback
        end
    end
    for _, v in ipairs(workspace:GetChildren()) do
        if v.Name == "Ball" and v:IsA("BasePart") then
            return v
        end
    end
    return nil
end

local function isTargeted(ball)
    local attr = ball:GetAttribute("target")
    if typeof(attr) == "Instance" then
        return attr == LocalPlayer or attr == Character
    end
    if type(attr) == "string" and attr ~= "" then
        return attr == LocalPlayer.Name or attr == LocalPlayer.DisplayName
    end
    if Character and Character:FindFirstChild("Highlight") then
        return true
    end
    return nil
end

local function doParry(isSpam)
    if not ParryRemote or not ParryRemote.Parent then
        ParryRemote = findParryRemote()
    end
    if not ParryRemote then
        return
    end

    local now = os.clock()
    local cd = isSpam and Config.SpamDelay or Config.ParryCooldown
    if now - lastParry < cd then
        return
    end
    lastParry = now

    if pcall(function() ParryRemote:Fire() end) then
        return
    end
    if pcall(function() ParryRemote:FireServer() end) then
        return
    end
    pcall(function() ParryRemote:InvokeServer() end)
end

local function startSpam()
    if spamming then
        return
    end
    spamming = true
    task.spawn(function()
        for _ = 1, Config.SpamCount do
            if not Config.AutoParry or not Config.AutoSpam then
                break
            end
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
                if d < nearest then
                    nearest = d
                end
            end
        end
    end
    return nearest <= Config.SpamDistance + 10
end

table.insert(conns, RunService.Heartbeat:Connect(function()
    if not Config.AutoParry then
        return
    end
    if not HRP or not HRP.Parent then
        refreshCharacter(LocalPlayer.Character)
        return
    end
    if Humanoid and Humanoid.Health <= 0 then
        return
    end

    local ball = getRealBall()
    if not ball or not ball.Parent then
        return
    end

    local offset = HRP.Position - ball.Position
    local dist = offset.Magnitude
    if dist > Config.ParryDistance or dist < 0.05 then
        return
    end

    local vel = getVelocity(ball)
    local speed = vel.Magnitude

    local accel = Vector3.zero
    if lastVelBall == ball then
        accel = vel - lastVel
    end
    lastVel = vel
    lastVelBall = ball

    local targeted = isTargeted(ball)
    local dir = offset.Unit
    local closing = speed > 1 and vel.Unit:Dot(dir) or 0
    local curvingIn = accel.Magnitude > 15 and accel.Unit:Dot(dir) > 0.35 and closing > -0.2
    local coming = closing > 0.45 or curvingIn or dist <= Config.EmergencyDist

    if targeted == false then
        return
    end
    if targeted == nil and not coming then
        return
    end
    if targeted == true and closing < 0.15 and not curvingIn and dist > Config.EmergencyDist then
        return
    end

    local ping = Config.PingCompensate and getPing() or 0
    local window = (0.16 + ping * 0.85) * (0.75 + 0.25 * math.clamp(Config.Accuracy, 0, 1))
    window += math.clamp(speed / 900, 0, 0.1)

    local tti = dist / math.max(speed, 1)
    local emergency = dist <= Config.EmergencyDist and (speed >= 10 or targeted == true)
    local timed = coming and speed >= 8 and tti <= window

    if emergency or timed then
        doParry(false)
        if Config.AutoSpam and dist <= Config.SpamDistance and inClash(ball.Position) then
            startSpam()
        end
    end
end))

local function paintButton()
    if not gui then
        return
    end
    local btn = gui:FindFirstChild("Btn")
    if not btn then
        return
    end
    btn.BackgroundColor3 = Config.AutoParry and Color3.fromRGB(36, 168, 92) or Color3.fromRGB(48, 48, 54)
    btn.Text = Config.AutoParry and "AP" or "OFF"
end

local function setEnabled(on)
    Config.AutoParry = on and true or false
    if not Config.AutoParry then
        spamming = false
    end
    paintButton()
end

local function buildToggle()
    local parent = CoreGui
    pcall(function()
        if typeof(gethui) == "function" then
            parent = gethui()
        end
    end)

    local old = parent:FindFirstChild("BladeBallSilentToggle")
    if old then
        old:Destroy()
    end

    gui = Instance.new("ScreenGui")
    gui.Name = "BladeBallSilentToggle"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 50
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local btn = Instance.new("TextButton")
    btn.Name = "Btn"
    btn.AnchorPoint = Vector2.new(1, 0)
    btn.Size = UDim2.fromOffset(52, 52)
    btn.Position = UDim2.new(1, -16, 0, 58)
    btn.BackgroundColor3 = Color3.fromRGB(36, 168, 92)
    btn.Text = "AP"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 16
    btn.AutoButtonColor = true
    btn.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = btn

    btn.MouseButton1Click:Connect(function()
        setEnabled(not Config.AutoParry)
    end)

    local ok = pcall(function()
        gui.Parent = parent
    end)
    if not ok or not gui.Parent then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    paintButton()
end

buildToggle()

table.insert(conns, UserInputService.InputBegan:Connect(function(input, gp)
    if gp then
        return
    end
    if input.KeyCode == Enum.KeyCode.F1 then
        setEnabled(not Config.AutoParry)
    end
end))

env.__BladeBallCleanup = function()
    spamming = false
    for _, c in ipairs(conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    if gui then
        gui:Destroy()
    end
end

print("[AP] on | F1 or the AP button")
