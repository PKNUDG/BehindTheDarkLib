-- ========================================================
-- SPEAR AND HATCH : BEHIND THE DARK ALL-IN-ONE AUTO FARM
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ThrowStarted = Remotes:WaitForChild("ThrowStarted")
local ThrowRejected = Remotes:WaitForChild("ThrowRejected")
local ThrowReturn = Remotes:WaitForChild("ThrowReturn")
local HatchSkip = Remotes:WaitForChild("HatchSkip")
local HatchCinematic = Remotes:WaitForChild("HatchCinematic")
local MachineUpgrade = Remotes:WaitForChild("MachineUpgrade")
local PlotUpgrade = Remotes:WaitForChild("PlotUpgrade")
local SpearShop = Remotes:WaitForChild("SpearShop")
local PlacePet = Remotes:WaitForChild("PlacePet")
local PetPickup = Remotes:WaitForChild("PetPickup")
local DailyReward = Remotes:WaitForChild("DailyReward")
local QuestsRemote = Remotes:WaitForChild("Quests")
local IndexClaim = Remotes:WaitForChild("IndexClaim")
local OfflineIncome = Remotes:WaitForChild("OfflineIncome")
local LuckySpin = Remotes:WaitForChild("LuckySpin")
local RedeemCode = Remotes:WaitForChild("RedeemCode")
local PetInventoryRemote = Remotes:WaitForChild("PetInventory")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ThrowConfig = require(Shared:WaitForChild("ThrowConfig"))
local PlotConfig = require(Shared:WaitForChild("PlotConfig"))
local PlotRoam = require(Shared:WaitForChild("PlotRoam"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local MutationConfig = require(Shared:WaitForChild("MutationConfig"))
local SpearCatalog = require(Shared:WaitForChild("SpearCatalog"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local ThrowModules = LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Controllers"):WaitForChild("ThrowModules")
local CineHud = require(ThrowModules:WaitForChild("CineHud"))
local CinematicOverlay = require(ThrowModules:WaitForChild("CinematicOverlay"))
local ThrowCamera = require(ThrowModules:WaitForChild("ThrowCamera"))
local ClaimPrompt = require(ThrowModules:WaitForChild("ClaimPrompt"))
local PowerMeter = require(ThrowModules:WaitForChild("PowerMeter"))

-- Safe Reload / Cleanup
if _G.BehindTheDark_SAHInstance then
    pcall(function()
        _G.BehindTheDark_SAHInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_SAHInstance = Controller

local function unfreezePlayer()
    pcall(function() ThrowCamera.Cancel() end)
    pcall(function()
        CinematicOverlay.Reset()
        CinematicOverlay.SetHudHidden(false)
    end)
    pcall(function() CineHud.Show() end)
    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then hrp.Anchored = false end
        if hum then
            if hum.WalkSpeed == 0 then hum.WalkSpeed = 16 end
            if hum.JumpPower == 0 then hum.JumpPower = 50 end
            hum.AutoRotate = true
        end
        local cam = workspace.CurrentCamera
        if cam then
            cam.CameraType = Enum.CameraType.Custom
            if hum then cam.CameraSubject = hum end
        end
    end)
end

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)
    unfreezePlayer()

    pcall(function()
        local old = CoreGui:FindFirstChild("BehindTheDark_SpearAndHatch")
        if old then old:Destroy() end
    end)
    if type(gethui) == "function" then
        pcall(function()
            local hui = gethui()
            if hui then
                local old = hui:FindFirstChild("BehindTheDark_SpearAndHatch")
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
    AutoFarm = false,       -- Throw (Click) -> Best Egg (Click) -> Place Best -> After Throw (Click) -> Loop
    AutoUpgrade = false,    -- Upgrade Machine + Spear + Farm
    AutoClaim = false,      -- Auto claim Daily/Quests/Index/Spin/Offline
    ThrowAgain = true,      -- Toggle 1: Click THROW AGAIN
    ReturnToFarm = false,   -- Toggle 2: Click RETURN
}

local lastNote = "Ready!"
local statusLabelRef: TextLabel? = nil

local function fmtNum(n: any): string
    local v = tonumber(n) or 0
    if NumberFormat and type(NumberFormat.Abbreviate) == "function" then
        local ok, s = pcall(NumberFormat.Abbreviate, math.floor(v))
        if ok and s then return tostring(s) end
    end
    return tostring(math.floor(v))
end

local function getPlotSlots(): (number, number)
    local lv = tonumber(LocalPlayer:GetAttribute("PlotLevel")) or 1
    local tier = (PlotConfig and type(PlotConfig.Tier) == "function") and PlotConfig.Tier(lv) or nil
    local maxSlots = (tier and tonumber(tier.Slots)) or 10
    local placedStr = tostring(LocalPlayer:GetAttribute("PlacedPets") or "")
    local count = 0
    if placedStr ~= "" then
        for _ in placedStr:gmatch("[^,]+") do count += 1 end
    end
    return count, maxSlots
end

local function updateStatus(note: string?)
    if note then lastNote = note end
    if not statusLabelRef or not statusLabelRef.Parent then return end
    local money = LocalPlayer:GetAttribute("Money") or 0
    local power = LocalPlayer:GetAttribute("Power") or LocalPlayer:GetAttribute("ThrowPower") or 0
    local lv = LocalPlayer:GetAttribute("PlotLevel") or 1
    local placed, maxSlots = getPlotSlots()
    statusLabelRef.Text = table.concat({
        string.format("Money: $%s | Power: %s", fmtNum(money), fmtNum(power)),
        string.format("Farm: Lv.%s (%d/%d Pets)", tostring(lv), placed, maxSlots),
        "Info: " .. tostring(lastNote),
    }, "\n")
end

-- ========================================================
-- BEST EGG PICKER & BEST PETS AUTO-EQUIP TO FARM
-- ========================================================
local RARITY_SCORE = {
    Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5,
    Mythic = 6, Mythical = 6, Divine = 7, Secret = 8, Celestial = 9, Eternal = 10,
}

local LOOK_SCORE = {
    Normal = 0, Gold = 2, Diamond = 4, Chrome = 5, Rainbow = 6,
    Shadow = 7, Void = 8, Eclipse = 9, Galaxy = 10,
}

local SIZE_SCORE = {
    Tiny = 0, Small = 0, Normal = 1, Big = 3, Huge = 5, Giant = 6, Titanic = 8, Colossal = 10,
}

local function scoreEgg(egg: any): number
    if type(egg) ~= "table" then return 0 end
    local s = 0
    if egg.top == true then s += 100000 end
    if egg.special == true then s += 50000 end
    if egg.hunt == true then s += 20000 end
    s += (RARITY_SCORE[egg.rarity] or 0) * 1000
    s += (LOOK_SCORE[egg.look] or 0) * 100
    s += (SIZE_SCORE[egg.size] or 0) * 10
    return s
end

local function clickAt(x: number, y: number)
    pcall(function()
        VirtualInputManager:SendMouseMoveEvent(x, y, game)
        task.wait(0.02)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.03)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

local function tapKey(keyCode: Enum.KeyCode)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
        task.wait(0.03)
        VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
    end)
end

local function pickBestEgg(enc: any)
    if type(enc) ~= "table" or type(enc.Eggs) ~= "table" or #enc.Eggs == 0 then return end
    local bestIdx = enc.Default or 1
    local bestScore = -1
    for idx, egg in ipairs(enc.Eggs) do
        local sc = scoreEgg(egg)
        if sc > bestScore then
            bestScore = sc
            bestIdx = idx
        end
    end

    -- Wait for EggEncounterTargeting GUI to appear on screen
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local targetGui = nil
    local waitStart = os.clock()
    while Controller.Running and os.clock() - waitStart < 4.5 do
        targetGui = pg and pg:FindFirstChild("EggEncounterTargeting")
        local box = targetGui and targetGui:FindFirstChild("Box")
        if box and box:IsA("GuiObject") and box.Visible then
            break
        end
        task.wait(0.05)
    end

    if targetGui then
        local defaultIdx = enc.Default or math.ceil(#enc.Eggs / 2)
        local diff = bestIdx - defaultIdx
        if diff < 0 then
            for _ = 1, -diff do
                tapKey(Enum.KeyCode.Left)
                task.wait(0.07)
            end
        elseif diff > 0 then
            for _ = 1, diff do
                tapKey(Enum.KeyCode.Right)
                task.wait(0.07)
            end
        end
        task.wait(0.1)

        local box = targetGui:FindFirstChild("Box")
        if box and box:IsA("GuiObject") then
            local pos = box.AbsolutePosition + box.AbsoluteSize / 2
            clickAt(pos.X, pos.Y)
        end
        task.wait(0.08)
        if pg and pg:FindFirstChild("EggEncounterTargeting") then
            tapKey(Enum.KeyCode.ButtonA)
        end
        local chosen = enc.Eggs[bestIdx]
        if type(chosen) == "table" then
            updateStatus(string.format("Clicked Egg #%d (%s)", bestIdx, tostring(chosen.rarity or "?")))
        end
    end
end

local function getPetIncome(petInst: Instance): number
    local id = (petInst:IsA("StringValue") and petInst.Value) or petInst.Name
    local cfg = (PetConfig and type(PetConfig.Get) == "function") and PetConfig.Get(id) or nil
    local base = (cfg and tonumber(cfg.Income)) or 1
    local mult = 1
    if MutationConfig and type(MutationConfig.MultiplierOf) == "function" then
        local ok, m = pcall(MutationConfig.MultiplierOf, petInst)
        if ok and tonumber(m) then mult = tonumber(m) :: number end
    end
    return base * mult
end

local function getOwnPlot(): Instance?
    local plots = workspace:FindFirstChild("PetPlots")
    if not plots then return nil end
    local pid = LocalPlayer:GetAttribute("PlotId")
    if pid then
        local p = plots:FindFirstChild("Plot" .. tostring(pid))
        if p then return p end
    end
    for _, p in ipairs(plots:GetChildren()) do
        if p:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
            return p
        end
    end
    return nil
end

local function equipBestPetsToFarm()
    local ok, res = pcall(function()
        return PetInventoryRemote:InvokeServer("EquipBest")
    end)
    if ok and type(res) == "table" then
        updateStatus(tostring(res.msg or "Placed Best Pets!"))
    end
end

local function moveToThrowZone()
    local map = workspace:FindFirstChild("Map")
    local field = map and map:FindFirstChild("Field")
    local throwLine = field and field:FindFirstChild("ThrowLine")
    local throwZone = throwLine and throwLine:FindFirstChild("ThrowZone")
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if throwZone and hrp and hrp:IsA("BasePart") then
        local rel = throwZone.CFrame:PointToObjectSpace(hrp.Position)
        local half = throwZone.Size / 2
        if math.abs(rel.X) > half.X or math.abs(rel.Z) > half.Z then
            hrp.CFrame = throwZone.CFrame + Vector3.new(0, 3, 0)
            task.wait(0.15)
        end
    end
end

-- ========================================================
-- REWARD & CLAIM HELPERS
-- ========================================================
local function claimAllOnce(includeCodes: boolean)
    pcall(function() IndexClaim:InvokeServer("*") end)
    pcall(function()
        local claimed = tonumber(LocalPlayer:GetAttribute("DailyClaimed")) or 0
        DailyReward:InvokeServer("Claim", claimed + 1)
    end)
    pcall(function()
        local qState = QuestsRemote:InvokeServer("State")
        if type(qState) == "table" and qState.day then
            if type(qState.quests) == "table" then
                for key, q in pairs(qState.quests) do
                    if type(q) == "table" and q.done and not q.claimed then
                        pcall(function() QuestsRemote:InvokeServer("Claim", key, qState.day) end)
                    end
                end
            end
            pcall(function() QuestsRemote:InvokeServer("ClaimBonus", qState.day) end)
        end
    end)
    pcall(function()
        local spinState = LuckySpin:InvokeServer("State")
        if type(spinState) == "table" and (tonumber(spinState.spins) or 0) > 0 then
            LuckySpin:InvokeServer("Spin")
        end
    end)
    pcall(function()
        local offState = OfflineIncome:InvokeServer("State")
        if type(offState) == "table" and offState.id then
            OfflineIncome:InvokeServer("Claim", offState.id)
        end
    end)
    if includeCodes then
        for _, code in ipairs({ "REALM", "UPDATE6" }) do
            pcall(function() RedeemCode:InvokeServer(code) end)
        end
        updateStatus("Claimed all & redeemed codes!")
    end
end

-- ========================================================
-- COMPACT BEHIND THE DARK UI (640 x 360 WITH TABS)
-- ========================================================
local win = Library.CreateWindow({
    Title = "SPEAR AND HATCH",
    Name = "BehindTheDark_SpearAndHatch",
    Size = UDim2.fromOffset(640, 360),
    OnUnload = cleanup,
})
Controller.Window = win

local mainTab = win:CreateTab("Main")
local upgradeTab = win:CreateTab("Upgrades")

local toggleColors = {
    On = Color3.fromRGB(115, 245, 85),
    Off = Color3.fromRGB(255, 100, 125),
}

-- ─── MAIN TAB : AUTO FARM & AFTER THROW ─────────────────
mainTab:CreateToggle("Left", "Auto Farm (All-in-One)", 0, toggleColors, states.AutoFarm, function(val)
    states.AutoFarm = val
    if not val then unfreezePlayer() end
    updateStatus(val and "Auto Farm ON" or "Auto Farm OFF")
end)

upgradeTab:CreateToggle("Left", "Auto Upgrade (Train+Farm+Spear)", 0, toggleColors, states.AutoUpgrade, function(val)
    states.AutoUpgrade = val
    updateStatus(val and "Auto Upgrade ON" or "Auto Upgrade OFF")
end)

upgradeTab:CreateToggle("Right", "Auto Claim Rewards", 0, toggleColors, states.AutoClaim, function(val)
    states.AutoClaim = val
    if val then task.spawn(claimAllOnce, false) end
end)

-- Side-by-side 2-column mini toggles on Main Tab Left Column (Throw Again | Return)
do
    local leftCol = mainTab:GetColumn("Left")
    local TweenService = game:GetService("TweenService")
    local rowContainer = Instance.new("Frame")
    rowContainer.Size = UDim2.new(1, 0, 0, 44)
    rowContainer.Position = UDim2.fromOffset(0, 52)
    rowContainer.BackgroundTransparency = 1
    rowContainer.ZIndex = 6
    rowContainer.Parent = leftCol

    local function makeMiniToggle(text: string, xScale: number, getVal: () -> boolean, onClick: () -> ())
        local shadow = Instance.new("Frame")
        shadow.Size = UDim2.new(0.485, 0, 0, 42)
        shadow.Position = UDim2.new(xScale, 0, 0, 0)
        shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
        shadow.BorderSizePixel = 0
        shadow.ZIndex = 6
        shadow.Parent = rowContainer
        Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 12)

        local rim = Instance.new("Frame")
        rim.Size = UDim2.new(1, 0, 0, 39)
        rim.BackgroundColor3 = getVal() and Color3.fromRGB(70, 235, 115) or Color3.fromRGB(235, 65, 85)
        rim.BorderSizePixel = 0
        rim.ZIndex = 7
        rim.Parent = shadow
        Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 12)
        local st = Instance.new("UIStroke")
        st.Thickness = 2.5
        st.Color = Color3.fromRGB(22, 5, 36)
        st.Parent = rim

        local body = Instance.new("TextButton")
        body.Size = UDim2.new(1, -4, 1, -4)
        body.Position = UDim2.fromOffset(2, 2)
        body.BackgroundColor3 = getVal() and Color3.fromRGB(92, 50, 145) or Color3.fromRGB(54, 20, 88)
        body.Text = ""
        body.AutoButtonColor = false
        body.BorderSizePixel = 0
        body.ZIndex = 8
        body.Parent = rim
        Instance.new("UICorner", body).CornerRadius = UDim.new(0, 10)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -10, 1, 0)
        lbl.Position = UDim2.fromOffset(5, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = getVal() and Color3.fromRGB(180, 255, 115) or Color3.fromRGB(255, 215, 220)
        lbl.TextSize = 12
        lbl.Font = Enum.Font.FredokaOne
        lbl.TextXAlignment = Enum.TextXAlignment.Center
        lbl.ZIndex = 9
        lbl.Parent = body

        local function refresh()
            local on = getVal()
            TweenService:Create(rim, TweenInfo.new(0.15), {
                BackgroundColor3 = on and Color3.fromRGB(70, 235, 115) or Color3.fromRGB(235, 65, 85),
            }):Play()
            TweenService:Create(body, TweenInfo.new(0.15), {
                BackgroundColor3 = on and Color3.fromRGB(92, 50, 145) or Color3.fromRGB(54, 20, 88),
            }):Play()
            lbl.TextColor3 = on and Color3.fromRGB(180, 255, 115) or Color3.fromRGB(255, 215, 220)
        end

        body.Activated:Connect(function()
            onClick()
        end)
        return refresh
    end

    local refreshAgain, refreshReturn
    refreshAgain = makeMiniToggle("Throw Again", 0, function() return states.ThrowAgain end, function()
        states.ThrowAgain = true
        states.ReturnToFarm = false
        refreshAgain()
        if refreshReturn then refreshReturn() end
    end)
    refreshReturn = makeMiniToggle("Return", 0.515, function() return states.ReturnToFarm end, function()
        states.ReturnToFarm = true
        states.ThrowAgain = false
        refreshReturn()
        if refreshAgain then refreshAgain() end
    end)
end

-- ─── MAIN TAB RIGHT COLUMN : LIVE STATUS ONLY ───────────
local rightCol = mainTab:GetColumn("Right")
local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, -8, 0, 210)
statusBox.Position = UDim2.fromOffset(4, 0)
statusBox.BackgroundColor3 = Color3.fromRGB(34, 10, 54)
statusBox.BorderSizePixel = 0
statusBox.ZIndex = 7
statusBox.Parent = rightCol
Instance.new("UICorner", statusBox).CornerRadius = UDim.new(0, 12)
local statusStroke = Instance.new("UIStroke")
statusStroke.Thickness = 2.2
statusStroke.Color = Color3.fromRGB(140, 85, 200)
statusStroke.Parent = statusBox

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 1, -10)
statusLbl.Position = UDim2.fromOffset(8, 5)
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
updateStatus("Ready!")

-- ========================================================
-- EVENT LISTENERS & LOOPS
-- ========================================================
local isThrowing = false
local lastThrowAt = 0

local function clickClaimPromptButton(targetText: string): boolean
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return false end
    local cpGui = pg:FindFirstChild("ClaimPrompt")
    if not cpGui then return false end
    local inset = GuiService:GetGuiInset()
    for _, desc in ipairs(cpGui:GetDescendants()) do
        if desc:IsA("TextLabel") then
            local txt = desc.Text
            if type(txt) == "string" and txt:upper():find(targetText, 1, true) then
                local btn: GuiObject? = nil
                local p = desc.Parent
                for _ = 1, 5 do
                    if not p or p == cpGui then break end
                    local face = p:FindFirstChild("Face")
                    if face and face:IsA("GuiButton") then
                        btn = face
                        break
                    end
                    p = p.Parent
                end
                local targetObj: GuiObject = btn or desc
                if targetObj.AbsoluteSize.X > 20 and targetObj.AbsoluteSize.Y > 15 then
                    if btn and type(firesignal) == "function" then
                        pcall(firesignal, (btn :: GuiButton).Activated)
                        pcall(firesignal, (btn :: GuiButton).MouseButton1Click)
                    end
                    local offsetY = (not (cpGui :: ScreenGui).IgnoreGuiInset) and inset.Y or 0
                    local pos = targetObj.AbsolutePosition + targetObj.AbsoluteSize / 2
                    clickAt(pos.X, pos.Y + offsetY)
                    return true
                end
            end
        end
    end
    return false
end

local function handleClaimPromptIfOpen(): boolean
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local cpOpen = (ClaimPrompt and type(ClaimPrompt.IsOpen) == "function" and ClaimPrompt.IsOpen())
        or (pg and pg:FindFirstChild("ClaimPrompt") ~= nil)
    if not cpOpen then
        return false
    end
    local wantContinue = states.ThrowAgain and not states.ReturnToFarm
    local wantText = wantContinue and "THROW AGAIN" or "RETURN"
    local choice = wantContinue and "continue" or "line"
    pcall(function() ClaimPrompt.SetChoice(choice) end)
    clickClaimPromptButton(wantText)
    task.wait(0.08)
    if pg and pg:FindFirstChild("ClaimPrompt") then
        tapKey(wantContinue and Enum.KeyCode.ButtonA or Enum.KeyCode.ButtonB)
    end
    updateStatus("Clicked: " .. wantText)
    return true
end

table.insert(Controller.Connections, ThrowStarted.OnClientEvent:Connect(function(data)
    if not Controller.Running or type(data) ~= "table" then return end
    if data.UserId ~= LocalPlayer.UserId then return end
    isThrowing = true
    lastThrowAt = os.clock()
    local dur = tonumber(data.Duration) or 2.5

    task.spawn(function()
        if states.AutoFarm then
            local enc = data.TutorialEncounter or data.EggEncounter
            if type(enc) == "table" then
                pickBestEgg(enc)
            end
        end

        -- Wait for flight + hatch animation, then physically click THROW AGAIN or RETURN
        local deadline = os.clock() + dur + 12.0
        while Controller.Running and os.clock() < deadline do
            if LocalPlayer:GetAttribute("IsThrowing") ~= true then
                break
            end
            if handleClaimPromptIfOpen() then
                task.wait(0.45)
                break
            end
            task.wait(0.15)
        end

        task.wait(0.45)
        if Controller.Running and states.AutoFarm then
            equipBestPetsToFarm()
        end
        isThrowing = false
    end)
end))

table.insert(Controller.Connections, ThrowRejected.OnClientEvent:Connect(function(reason)
    if not Controller.Running then return end
    updateStatus("Rejected: " .. tostring(reason))
    if tostring(reason) ~= "Busy" then
        isThrowing = false
        unfreezePlayer()
    end
end))

table.insert(Controller.Connections, HatchCinematic.OnClientEvent:Connect(function()
    if Controller.Running and states.AutoFarm then
        task.delay(0.1, function()
            if Controller.Running and states.AutoFarm then
                pcall(function() HatchSkip:FireServer() end)
            end
        end)
    end
end))

table.insert(Controller.Connections, LocalPlayer:GetAttributeChangedSignal("Money"):Connect(function()
    if Controller.Running then updateStatus() end
end))

-- Auto Farm Loop (Real Mouse Click at Perfect Meter -> Pick Best Egg -> Place Best -> Loop)
local function clickScreenCenter()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local cx, cy = math.floor(vp.X * 0.25), math.floor(vp.Y * 0.5)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        task.wait(0.03)
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
    end)
end

task.spawn(function()
    local meterMax = tonumber(ThrowConfig and ThrowConfig.MeterMax) or 20
    while Controller.Running do
        if states.AutoFarm then
            local srvThrowing = LocalPlayer:GetAttribute("IsThrowing") == true
            if isThrowing and not srvThrowing and (os.clock() - lastThrowAt > 2.0) then
                isThrowing = false
            elseif isThrowing and (os.clock() - lastThrowAt > 18.0) then
                isThrowing = false
                pcall(function() ThrowReturn:FireServer("line") end)
                unfreezePlayer()
            end

            if handleClaimPromptIfOpen() then
                task.wait(0.45)
            elseif not isThrowing and not srvThrowing then
                moveToThrowZone()
                local meterVisible = PowerMeter and type(PowerMeter.IsVisible) == "function" and PowerMeter.IsVisible()
                if not meterVisible then
                    -- Click once to enter Aim / PowerMeter mode if needed
                    clickScreenCenter()
                    task.wait(0.25)
                else
                    -- Wait until PowerMeter reaches near-max (Perfect!) then click
                    local waitStart = os.clock()
                    while Controller.Running and states.AutoFarm and (os.clock() - waitStart < 3.0) do
                        local val = (type(PowerMeter.Value) == "function") and PowerMeter.Value() or 0
                        if val >= meterMax * 0.94 then
                            clickScreenCenter()
                            break
                        end
                        task.wait(0.015)
                    end
                    task.wait(0.6)
                end
            else
                task.wait(0.2)
            end
        else
            task.wait(0.3)
        end
    end
end)

local function autoUpgradeBestSpear()
    if not SpearCatalog or type(SpearCatalog.List) ~= "table" then return end
    local money = tonumber(LocalPlayer:GetAttribute("Money")) or 0
    local char = LocalPlayer.Character
    local curSpear = char and char:GetAttribute("SpearId")

    local curLuck = 0
    for _, sp in ipairs(SpearCatalog.List) do
        if sp.Id == curSpear then
            curLuck = tonumber(sp.Luck) or 0
            break
        end
    end

    local bestSpear = nil
    local bestLuck = curLuck
    for _, sp in ipairs(SpearCatalog.List) do
        local price = tonumber(sp.Price) or 0
        local luck = tonumber(sp.Luck) or 0
        if sp.Id ~= curSpear and luck > bestLuck and money >= price then
            bestLuck = luck
            bestSpear = sp
        end
    end

    if bestSpear then
        pcall(function() SpearShop:InvokeServer("Buy", bestSpear.Id) end)
        task.wait(0.1)
        pcall(function() SpearShop:InvokeServer("Equip", bestSpear.Id) end)
        updateStatus("Upgraded Spear: " .. tostring(bestSpear.DisplayName or bestSpear.Id))
    end
end

-- Auto Upgrade & Auto Claim Loop
task.spawn(function()
    local maxPlot = (PlotConfig and type(PlotConfig.MaxLevel) == "function") and PlotConfig.MaxLevel() or 6
    while Controller.Running do
        if states.AutoUpgrade then
            pcall(function() MachineUpgrade:InvokeServer("Buy") end)
            autoUpgradeBestSpear()
            local curLv = tonumber(LocalPlayer:GetAttribute("PlotLevel")) or 1
            if curLv < maxPlot then
                local nextTier = (PlotConfig and type(PlotConfig.Tier) == "function") and PlotConfig.Tier(curLv + 1) or nil
                local cost = (nextTier and tonumber(nextTier.Cost)) or 0
                local money = tonumber(LocalPlayer:GetAttribute("Money")) or 0
                if money >= cost then
                    pcall(function() PlotUpgrade:FireServer("buy", curLv + 1) end)
                end
            end
        end
        if states.AutoClaim then
            claimAllOnce(false)
        end
        updateStatus()
        task.wait(2.5)
    end
end)
