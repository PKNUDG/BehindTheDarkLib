-- ========================================================
-- BUILD AN AI : BEHIND THE DARK PLAYER UTILITIES
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Safe Reload / Cleanup
if _G.BehindTheDark_BAIInstance then
    pcall(function()
        _G.BehindTheDark_BAIInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_BAIInstance = Controller

local origLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
}

local function restoreNoclip()
    local char = LocalPlayer.Character
    if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then
            if p.Name == "HumanoidRootPart" or p.Name == "Torso" or p.Name == "UpperTorso" or p.Name == "LowerTorso" then
                p.CanCollide = true
            end
        end
    end
end

local function stopFly()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hrp then
        local bv = hrp:FindFirstChild("BTD_FlyVel")
        if bv then bv:Destroy() end
        local bg = hrp:FindFirstChild("BTD_FlyGyro")
        if bg then bg:Destroy() end
    end
    if hum then
        hum.PlatformStand = false
    end
end

local function restoreLighting()
    pcall(function()
        Lighting.Brightness = origLighting.Brightness
        Lighting.ClockTime = origLighting.ClockTime
        Lighting.FogEnd = origLighting.FogEnd
        Lighting.GlobalShadows = origLighting.GlobalShadows
        Lighting.Ambient = origLighting.Ambient
    end)
end

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)

    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end)
    pcall(restoreNoclip)
    pcall(stopFly)
    pcall(restoreLighting)

    pcall(function()
        local old = CoreGui:FindFirstChild("BehindTheDark_BuildAnAI")
        if old then old:Destroy() end
    end)
    if type(gethui) == "function" then
        pcall(function()
            local hui = gethui()
            if hui then
                local old = hui:FindFirstChild("BehindTheDark_BuildAnAI")
                if old then old:Destroy() end
            end
        end)
    end
end
Controller.Cleanup = cleanup

if STATE and type(STATE.onCleanup) == "function" then
    STATE.onCleanup(cleanup)
end

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

-- ========================================================
-- STATES & STATUS
-- ========================================================
local states = {
    SpeedEnabled = false,
    WalkSpeed = 36,
    Noclip = false,
    InfJump = false,
    Fly = false,
    Fullbright = false,
    AutoTrain = false,
    AutoDeals = false,
    AutoClaim = false,
    LastAction = "Ready",
}

local statusLabelRef: TextLabel? = nil
local function getGameData()
    local ok, data = pcall(function()
        local dc = require(LocalPlayer.PlayerScripts.Client.Init.Data.DataController)
        local localData = dc.GetLocalData()
        return localData and localData.Data or nil
    end)
    return ok and data or nil
end

local function updateStatus()
    if not statusLabelRef or not statusLabelRef.Parent then return end
    local phase = tostring(LocalPlayer:GetAttribute("TrainPhase") or "-")
    local d = getGameData()
    local activeDeals = (d and d.Deals and type(d.Deals.Active) == "table") and #d.Deals.Active or 0
    local runActive = (d and d.Training and d.Training.Run and d.Training.Run.Active) and "Running" or "Idle"
    statusLabelRef.Text = table.concat({
        string.format("Speed:%s(%d) | Clip:%s | Jump:%s", states.SpeedEnabled and "ON" or "OFF", states.WalkSpeed, states.Noclip and "ON" or "OFF", states.InfJump and "ON" or "OFF"),
        string.format("Fly:%s | Bright:%s", states.Fly and "ON" or "OFF", states.Fullbright and "ON" or "OFF"),
        string.format("Train: %s (%s) | Deals: %d", runActive, phase, activeDeals),
        string.format("Auto: Tr=%s | Dl=%s | Cl=%s", states.AutoTrain and "ON" or "OFF", states.AutoDeals and "ON" or "OFF", states.AutoClaim and "ON" or "OFF"),
        "Last: " .. tostring(states.LastAction),
    }, "\n")
end

-- ========================================================
-- COMPACT BEHIND THE DARK UI (640 x 350 WITH TABS)
-- ========================================================
local win = Library.CreateWindow({
    Title = "BUILD AN AI : HUB",
    Name = "BehindTheDark_BuildAnAI",
    Size = UDim2.fromOffset(640, 350),
    OnUnload = cleanup,
})
Controller.Window = win

local mainTab = win:CreateTab("Main")
local playerTab = win:CreateTab("Player")

local toggleColors = {
    On = Color3.fromRGB(115, 245, 85),
    Off = Color3.fromRGB(255, 100, 125),
}

-- ─── PLAYER TAB : MOVEMENT & VISUALS ────────────────────
local setSpeedToggleUI: ((boolean) -> ())? = nil
local _, updSpeedUI = playerTab:CreateToggle("Left", "Speed Boost", 0, toggleColors, states.SpeedEnabled, function(val)
    states.SpeedEnabled = val
    if not val then
        pcall(function()
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = 16 end
        end)
    end
    updateStatus()
end)
setSpeedToggleUI = updSpeedUI

-- Custom 3D Cartoon Slider: WalkSpeed (16 - 150)
do
    local leftCol = playerTab:GetColumn("Left")
    local minVal, maxVal = 16, 150

    local sShadow = Instance.new("Frame")
    sShadow.Name = "SpeedSliderShadow"
    sShadow.Size = UDim2.new(1, 0, 0, 56)
    sShadow.Position = UDim2.fromOffset(0, 50)
    sShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    sShadow.BorderSizePixel = 0
    sShadow.ZIndex = 5
    sShadow.Parent = leftCol
    Instance.new("UICorner", sShadow).CornerRadius = UDim.new(0, 14)

    local sRim = Instance.new("Frame")
    sRim.Size = UDim2.new(1, 0, 0, 53)
    sRim.BackgroundColor3 = Color3.fromRGB(195, 150, 250)
    sRim.BorderSizePixel = 0
    sRim.ZIndex = 6
    sRim.Parent = sShadow
    Instance.new("UICorner", sRim).CornerRadius = UDim.new(0, 14)

    local rimStroke = Instance.new("UIStroke")
    rimStroke.Thickness = 3
    rimStroke.Color = Color3.fromRGB(22, 5, 36)
    rimStroke.Parent = sRim

    local sBody = Instance.new("Frame")
    sBody.Size = UDim2.new(1, -6, 1, -5)
    sBody.Position = UDim2.fromOffset(3, 2)
    sBody.BackgroundColor3 = Color3.fromRGB(54, 18, 86)
    sBody.BorderSizePixel = 0
    sBody.ZIndex = 7
    sBody.Parent = sRim
    Instance.new("UICorner", sBody).CornerRadius = UDim.new(0, 12)

    local sLabel = Instance.new("TextLabel")
    sLabel.Size = UDim2.new(1, -16, 0, 22)
    sLabel.Position = UDim2.fromOffset(8, 3)
    sLabel.BackgroundTransparency = 1
    sLabel.Font = Enum.Font.FredokaOne
    sLabel.TextSize = 14
    sLabel.TextColor3 = Color3.fromRGB(240, 230, 255)
    sLabel.TextXAlignment = Enum.TextXAlignment.Left
    sLabel.Text = "WalkSpeed: " .. tostring(states.WalkSpeed)
    sLabel.ZIndex = 8
    sLabel.Parent = sBody

    local track = Instance.new("TextButton")
    track.Size = UDim2.new(1, -20, 0, 14)
    track.Position = UDim2.fromOffset(10, 30)
    track.BackgroundColor3 = Color3.fromRGB(28, 8, 46)
    track.BorderSizePixel = 0
    track.Text = ""
    track.AutoButtonColor = false
    track.ZIndex = 8
    track.Parent = sBody
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local initNorm = (states.WalkSpeed - minVal) / (maxVal - minVal)
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(initNorm, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(115, 245, 85)
    fill.BorderSizePixel = 0
    fill.ZIndex = 9
    fill.Parent = track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(16, 16)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(initNorm, 0, 0.5, 0)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.ZIndex = 10
    knob.Parent = track
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local dragging = false
    local function setFromX(x: number)
        local absPos = track.AbsolutePosition.X
        local absSize = math.max(track.AbsoluteSize.X, 1)
        local alpha = math.clamp((x - absPos) / absSize, 0, 1)
        local val = math.floor(minVal + (maxVal - minVal) * alpha + 0.5)
        val = math.clamp(val, minVal, maxVal)
        local norm = (val - minVal) / (maxVal - minVal)
        states.WalkSpeed = val
        if not states.SpeedEnabled then
            states.SpeedEnabled = true
            if setSpeedToggleUI then setSpeedToggleUI(true) end
        end
        fill.Size = UDim2.new(norm, 0, 1, 0)
        knob.Position = UDim2.new(norm, 0, 0.5, 0)
        sLabel.Text = "WalkSpeed: " .. tostring(val)
        updateStatus()
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end)

    table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end))

    table.insert(Controller.Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

playerTab:CreateToggle("Left", "Noclip (Walk Through Walls)", 114, toggleColors, states.Noclip, function(val)
    states.Noclip = val
    if not val then restoreNoclip() end
    updateStatus()
end)

playerTab:CreateToggle("Right", "Infinite Jump", 0, toggleColors, states.InfJump, function(val)
    states.InfJump = val
    updateStatus()
end)

playerTab:CreateToggle("Right", "Fly (WASD + Space/Ctrl)", 50, toggleColors, states.Fly, function(val)
    states.Fly = val
    if not val then stopFly() end
    updateStatus()
end)

playerTab:CreateToggle("Right", "Fullbright (No Dark)", 100, toggleColors, states.Fullbright, function(val)
    states.Fullbright = val
    if not val then restoreLighting() end
    updateStatus()
end)

-- ─── RIGHT COLUMN : VERIFIED AUTOMATION & STATUS ────────
local function getNet()
    local ok, net = pcall(function()
        return require(ReplicatedStorage.Shared.RBXUtil.Net)
    end)
    return ok and net or nil
end

local function findMyLot()
    local street = workspace:FindFirstChild("Street")
    local lots = street and street:FindFirstChild("Lots")
    if not lots then return nil end
    for _, lot in ipairs(lots:GetChildren()) do
        if lot:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
            return lot
        end
    end
    return nil
end

local function toggleBalconyDoor()
    local lot = findMyLot()
    local bldg = lot and lot:FindFirstChild("Building")
    local door = bldg and (bldg:FindFirstChild("BalconyDoor") or bldg:FindFirstChild("FrontDoor"))
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local net = getNet()
    if not door or not hrp or not net then
        states.LastAction = "Door/Lot not found"
        updateStatus()
        return
    end
    local savedCF = hrp.CFrame
    local targetPos = door:IsA("Model") and door:GetPivot().Position or door.Position
    hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 0, 3))
    task.wait(0.15)
    pcall(function()
        net:RemoteEvent("DoorIntent"):FireServer(door)
    end)
    task.wait(0.35)
    if hrp and hrp.Parent then
        hrp.CFrame = savedCF
    end
    local isOpen = door:GetAttribute("Open")
    states.LastAction = string.format("%s: %s", door.Name, isOpen and "OPEN" or "CLOSED")
    updateStatus()
end

mainTab:CreateToggle("Left", "Auto Start Training", 0, toggleColors, states.AutoTrain, function(val)
    states.AutoTrain = val
    updateStatus()
end)

mainTab:CreateToggle("Left", "Auto Sign & Collect Deals", 48, toggleColors, states.AutoDeals, function(val)
    states.AutoDeals = val
    updateStatus()
end)

mainTab:CreateToggle("Left", "Auto Claim Season & Crate", 96, toggleColors, states.AutoClaim, function(val)
    states.AutoClaim = val
    updateStatus()
end)

mainTab:CreateActionButton(
    "Left",
    "Toggle Balcony Door (TP)",
    146,
    Color3.fromRGB(16, 130, 190),
    Color3.fromRGB(55, 200, 255),
    function()
        task.spawn(toggleBalconyDoor)
    end
)

local mainRightCol = mainTab:GetColumn("Right")
local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, -8, 0, 188)
statusBox.Position = UDim2.fromOffset(4, 0)
statusBox.BackgroundColor3 = Color3.fromRGB(34, 10, 54)
statusBox.BorderSizePixel = 0
statusBox.ZIndex = 7
statusBox.Parent = mainRightCol
Instance.new("UICorner", statusBox).CornerRadius = UDim.new(0, 12)
local statusStroke = Instance.new("UIStroke")
statusStroke.Thickness = 2.2
statusStroke.Color = Color3.fromRGB(140, 85, 200)
statusStroke.Parent = statusBox

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 1, -12)
statusLbl.Position = UDim2.fromOffset(8, 6)
statusLbl.BackgroundTransparency = 1
statusLbl.TextColor3 = Color3.fromRGB(255, 235, 145)
statusLbl.TextSize = 12
statusLbl.Font = Enum.Font.FredokaOne
statusLbl.TextWrapped = true
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.TextYAlignment = Enum.TextYAlignment.Top
statusLbl.ZIndex = 8
statusLbl.Parent = statusBox
statusLabelRef = statusLbl
updateStatus()

-- ========================================================
-- MOVEMENT & UTILITY LOOPS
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

    if states.Fly and hrp and hum then
        local cam = workspace.CurrentCamera
        if cam then
            hum.PlatformStand = true
            local bv = hrp:FindFirstChild("BTD_FlyVel") :: BodyVelocity?
            if not bv then
                bv = Instance.new("BodyVelocity")
                bv.Name = "BTD_FlyVel"
                bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
                bv.Parent = hrp
            end
            local bg = hrp:FindFirstChild("BTD_FlyGyro") :: BodyGyro?
            if not bg then
                bg = Instance.new("BodyGyro")
                bg.Name = "BTD_FlyGyro"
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

task.spawn(function()
    local lastTrainTry = 0
    local lastDealTry = 0
    local lastClaimTry = 0
    while Controller.Running do
        local now = os.clock()
        local net = getNet()
        local d = getGameData()

        if states.AutoTrain and net and d and (now - lastTrainTry >= 2) then
            local run = d.Training and d.Training.Run
            if run and not run.Active then
                lastTrainTry = now
                local ok, res = pcall(function()
                    return net:RemoteFunction("TrainingIntent"):InvokeServer("StartRun")
                end)
                if ok and res == true then
                    states.LastAction = "Started Training"
                end
            end
        end

        if states.AutoDeals and net and d and d.Deals and (now - lastDealTry >= 2) then
            lastDealTry = now
            local deals = d.Deals
            if type(deals.Active) == "table" then
                for _, deal in ipairs(deals.Active) do
                    if type(deal) == "table" and deal.Id and (tonumber(deal.Done) or 0) >= (tonumber(deal.Work) or math.huge) then
                        local ok, res = pcall(function()
                            return net:RemoteFunction("DealIntent"):InvokeServer("Collect", deal.Id)
                        end)
                        if ok and res == true then
                            states.LastAction = "Collected Deal #" .. tostring(deal.Id)
                        end
                    end
                end
            end
            if type(deals.Offers) == "table" then
                for _, tier in ipairs({ "Long", "Standard", "Quick" }) do
                    local offer = deals.Offers[tier]
                    if type(offer) == "table" and offer.N and (tonumber(offer.At) or 0) <= 0 then
                        local ok, res = pcall(function()
                            return net:RemoteFunction("DealIntent"):InvokeServer("Sign", offer.N)
                        end)
                        if ok and res == true then
                            states.LastAction = "Signed " .. tostring(offer.Client or tier)
                            break
                        end
                    end
                end
            end
        end

        if states.AutoClaim and net and (now - lastClaimTry >= 5) then
            lastClaimTry = now
            local claimable = tonumber(LocalPlayer:GetAttribute("SeasonClaimable")) or 0
            if claimable > 0 then
                pcall(function()
                    net:RemoteFunction("SeasonIntent"):InvokeServer("Open")
                    local ok, res = net:RemoteFunction("SeasonIntent"):InvokeServer("ClaimAll")
                    if ok and res == true then
                        states.LastAction = "Claimed Season Rewards"
                    end
                end)
            end
            local dailyAt = tonumber(LocalPlayer:GetAttribute("DailyCrateAt")) or math.huge
            if dailyAt <= workspace:GetServerTimeNow() then
                local ok, res = pcall(function()
                    return net:RemoteFunction("CrateIntent"):InvokeServer("Daily", "Daily")
                end)
                if ok and type(res) == "table" and res.Ok then
                    states.LastAction = "Claimed Daily Crate"
                end
            end
        end

        updateStatus()
        task.wait(0.5)
    end
end)
