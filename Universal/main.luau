-- ========================================================
-- UNIVERSAL : BEHIND THE DARK PLAYER & ESP HUB
-- Fallback for unknown maps in loader.luau
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Safe Reload / Cleanup
if _G.BehindTheDark_UniversalInstance then
    pcall(function()
        _G.BehindTheDark_UniversalInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_UniversalInstance = Controller

local savedLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
}

local function restoreLighting()
    pcall(function()
        Lighting.Brightness = savedLighting.Brightness
        Lighting.ClockTime = savedLighting.ClockTime
        Lighting.FogEnd = savedLighting.FogEnd
        Lighting.GlobalShadows = savedLighting.GlobalShadows
        Lighting.Ambient = savedLighting.Ambient
    end)
end

local function stopFly()
    pcall(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = hrp:FindFirstChild("BTD_UniFlyVel")
            if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild("BTD_UniFlyGyro")
            if bg then bg:Destroy() end
        end
    end)
end

local function restoreNoclip()
    pcall(function()
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
            end
        end
    end)
end

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)
    stopFly()
    restoreNoclip()
    restoreLighting()
    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end)
    if Controller.Window and Controller.Window.Gui then
        pcall(function() Controller.Window.Gui:Destroy() end)
    end
    if _G.BehindTheDark_UniversalInstance == Controller then
        _G.BehindTheDark_UniversalInstance = nil
    end
    pcall(function()
        local old = CoreGui:FindFirstChild("BehindTheDark_Universal")
        if old then old:Destroy() end
        if type(gethui) == "function" then
            local hui = gethui()
            if hui then
                local oldHui = hui:FindFirstChild("BehindTheDark_Universal")
                if oldHui then oldHui:Destroy() end
            end
        end
    end)
end
Controller.Cleanup = cleanup

if STATE and type(STATE.onCleanup) == "function" then
    STATE.onCleanup(cleanup)
end

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

local states = {
    SpeedEnabled = false,
    WalkSpeed = 36,
    Noclip = false,
    InfJump = false,
    Fly = false,
    Fullbright = false,
}

local win = Library.CreateWindow({
    Title = "BEHIND THE DARK : UNIVERSAL",
    Name = "BehindTheDark_Universal",
    Size = UDim2.fromOffset(640, 350),
    OnUnload = cleanup,
})
Controller.Window = win

local playerTab = win:CreateTab("Player")

local toggleColors = {
    On = Color3.fromRGB(115, 245, 85),
    Off = Color3.fromRGB(255, 100, 125),
}

-- ─── LEFT COLUMN : SPEED, SLIDER, NOCLIP ────────────────
playerTab:CreateToggle("Left", "Speed Boost", 0, toggleColors, states.SpeedEnabled, function(val)
    states.SpeedEnabled = val
    if not val then
        pcall(function()
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = 16 end
        end)
    end
end)

playerTab:CreateSlider("Left", "WalkSpeed", 50, 16, 150, states.WalkSpeed, "", function(val)
    states.WalkSpeed = val
end)

playerTab:CreateToggle("Left", "Noclip (Walk Through Walls)", 114, toggleColors, states.Noclip, function(val)
    states.Noclip = val
    if not val then restoreNoclip() end
end)

-- ─── RIGHT COLUMN : INF JUMP, FLY, FULLBRIGHT ───────────
playerTab:CreateToggle("Right", "Infinite Jump", 0, toggleColors, states.InfJump, function(val)
    states.InfJump = val
end)

playerTab:CreateToggle("Right", "Fly (WASD + Space/Ctrl)", 50, toggleColors, states.Fly, function(val)
    states.Fly = val
    if not val then stopFly() end
end)

playerTab:CreateToggle("Right", "Fullbright (No Dark)", 100, toggleColors, states.Fullbright, function(val)
    states.Fullbright = val
    if not val then restoreLighting() end
end)

-- ========================================================
-- MOVEMENT LOOPS
-- ========================================================
table.insert(Controller.Connections, RunService.Heartbeat:Connect(function()
    if not Controller.Running then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if states.SpeedEnabled and hum and not hum.Sit then
        if hum.WalkSpeed ~= states.WalkSpeed then
            hum.WalkSpeed = states.WalkSpeed
        end
    end

    if states.Fly and hrp then
        local cam = workspace.CurrentCamera
        if cam then
            local bv = hrp:FindFirstChild("BTD_UniFlyVel") :: BodyVelocity?
            if not bv then
                bv = Instance.new("BodyVelocity")
                bv.Name = "BTD_UniFlyVel"
                bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
                bv.Parent = hrp
            end
            local bg = hrp:FindFirstChild("BTD_UniFlyGyro") :: BodyGyro?
            if not bg then
                bg = Instance.new("BodyGyro")
                bg.Name = "BTD_UniFlyGyro"
                bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
                bg.P = 1e4
                bg.Parent = hrp
            end
            bg.CFrame = cam.CFrame

            local dir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end

            local flySpeed = math.max(states.WalkSpeed, 30) * 1.4
            bv.Velocity = (dir.Magnitude > 0) and (dir.Unit * flySpeed) or Vector3.zero
        end
    end

    if states.Fullbright then
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.FogEnd = 100000
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(178, 178, 178)
    end
end))

table.insert(Controller.Connections, RunService.Stepped:Connect(function()
    if not Controller.Running or not states.Noclip then return end
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.CanCollide = false
        end
    end
end))

table.insert(Controller.Connections, UserInputService.JumpRequest:Connect(function()
    if not Controller.Running or not states.InfJump then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end))
