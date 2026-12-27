-- ========================================================
-- ELEONS [BETA] : BEHIND THE DARK HUB
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Safe Reload / Cleanup
if _G.BehindTheDark_EleonsInstance then
    pcall(function()
        _G.BehindTheDark_EleonsInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_EleonsInstance = Controller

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
            local bv = hrp:FindFirstChild("BTD_FlyVel")
            if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild("BTD_FlyGyro")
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

local espFolder: Folder? = nil
local function clearESP()
    if espFolder and espFolder.Parent then
        espFolder:Destroy()
    end
    espFolder = nil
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
    clearESP()
    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end)
    if Controller.Window and Controller.Window.Gui then
        pcall(function() Controller.Window.Gui:Destroy() end)
    end
    if _G.BehindTheDark_EleonsInstance == Controller then
        _G.BehindTheDark_EleonsInstance = nil
    end
    pcall(function()
        for _, name in ipairs({ "BehindTheDark_Eleons", "BehindTheDark_EleonsCatchHud" }) do
            local old = CoreGui:FindFirstChild(name)
            if old then old:Destroy() end
            if type(gethui) == "function" then
                local hui = gethui()
                if hui then
                    local oldHui = hui:FindFirstChild(name)
                    if oldHui then oldHui:Destroy() end
                end
            end
        end
    end)
end
Controller.Cleanup = cleanup

if STATE and type(STATE.onCleanup) == "function" then
    STATE.onCleanup(cleanup)
end

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

-- ========================================================
-- STATES & GAME HELPERS
-- ========================================================
local states = {
    AutoBattle = false,
    BattleMode = "Smart Fight", -- "Smart Fight" | "Auto Catch" | "Run"
    CatchHud = true,
    AutoFarmWild = false,
    AutoVictory = true,
    AutoHeal = true,
    AutoClaimChests = false,
    AutoSkip = false,
    ChestESP = false,
    EleonESP = false,
    SpeedEnabled = false,
    WalkSpeed = 36,
    Noclip = false,
    InfJump = false,
    Fly = false,
    Fullbright = false,
    LastAction = "Ready",
}

local function getNodes()
    local ok, nodes = pcall(function()
        return require(ReplicatedStorage.Framework.Nodes)
    end)
    return ok and nodes or nil
end

local function getBattleModules()
    local ok, cbs, fli, vq, lco, gd, uet, cu = pcall(function()
        local b = ReplicatedStorage.Client.Systems.Battle.Session
        return require(b.ClientBattleSession),
            require(b.FirstLegalInput),
            require(b.ViewQuery),
            require(ReplicatedStorage.Shared.Modules.Battle.Contracts.LegalChoiceOptions),
            require(ReplicatedStorage.Shared.GameData),
            require(ReplicatedStorage.Shared.Utils.EleonUtils.UtilEleonType),
            require(ReplicatedStorage.Shared.Modules.Battle.CaptureUtils)
    end)
    if ok then return cbs, fli, vq, lco, gd, uet, cu end
    return nil
end

local statusLabelRef: TextLabel? = nil
local function updateStatus()
    if not statusLabelRef or not statusLabelRef.Parent then return end
    local cbs = getBattleModules()
    local sess = cbs and cbs.current and cbs.current() or nil
    local chests = workspace:FindFirstChild("_LocalChestModels")
    local chestCount = chests and #chests:GetChildren() or 0
    local we = workspace:FindFirstChild("WorldEleons")
    local eleonCount = we and #we:GetChildren() or 0
    statusLabelRef.Text = table.concat({
        string.format("Place: %d | InBattle: %s", game.PlaceId, sess and "YES" or "NO"),
        string.format("Chests Left: %d | WorldEleons: %d", chestCount, eleonCount),
        string.format("Battle: %s (%s) | Chests: %s", states.AutoBattle and "ON" or "OFF", states.BattleMode, states.AutoClaimChests and "ON" or "OFF"),
        string.format("Speed: %s(%d) | ESP: C=%s E=%s", states.SpeedEnabled and "ON" or "OFF", states.WalkSpeed, states.ChestESP and "ON" or "OFF", states.EleonESP and "ON" or "OFF"),
        "Last: " .. tostring(states.LastAction),
    }, "\n")
end

-- ========================================================
-- BEHIND THE DARK UI (640 x 360 WITH 4 TABS)
-- ========================================================
local win = Library.CreateWindow({
    Title = "ELEONS : HUB",
    Name = "BehindTheDark_Eleons",
    Size = UDim2.fromOffset(640, 360),
    OnUnload = cleanup,
})
Controller.Window = win

if type(win.CreateTab) ~= "function" then
    local TweenService = game:GetService("TweenService")
    local card = win.CardInner or (win.MainCard and win.MainCard:FindFirstChild("MainCard"))
    local mainView = win.MainView or (card and card:FindFirstChild("MainView"))
    if card and mainView then
        if win.LeftColumn and win.LeftColumn.Parent and win.LeftColumn.Parent.Parent then
            win.LeftColumn.Parent.Parent.Visible = false
        end
        if win.RightColumn and win.RightColumn.Parent and win.RightColumn.Parent.Parent then
            win.RightColumn.Parent.Parent.Visible = false
        end
        mainView.Position = UDim2.fromOffset(0, 108)
        mainView.Size = UDim2.new(1, 0, 1, -108)

        local tabBar = Instance.new("ScrollingFrame")
        tabBar.Name = "TabBar"
        tabBar.Size = UDim2.new(1, -28, 0, 40)
        tabBar.Position = UDim2.fromOffset(14, 62)
        tabBar.BackgroundTransparency = 1
        tabBar.BorderSizePixel = 0
        tabBar.ScrollBarThickness = 0
        tabBar.ScrollingDirection = Enum.ScrollingDirection.X
        tabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
        tabBar.CanvasSize = UDim2.fromOffset(0, 0)
        tabBar.ZIndex = 10
        tabBar.Parent = card

        local list = Instance.new("UIListLayout")
        list.FillDirection = Enum.FillDirection.Horizontal
        list.VerticalAlignment = Enum.VerticalAlignment.Center
        list.Padding = UDim.new(0, 8)
        list.Parent = tabBar

        local tabs = {}
        local function selectTab(target)
            for _, t in ipairs(tabs) do
                local active = (t == target)
                t.Page.Visible = active
                t._setVisual(active)
            end
        end

        function win:CreateTab(name: string)
            local w = math.max(82, #name * 9 + 28)
            local shadow = Instance.new("Frame")
            shadow.Size = UDim2.fromOffset(w, 34)
            shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
            shadow.BorderSizePixel = 0
            shadow.ZIndex = 11
            shadow.Parent = tabBar
            Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 12)

            local rim = Instance.new("Frame")
            rim.Size = UDim2.new(1, 0, 0, 31)
            rim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
            rim.BorderSizePixel = 0
            rim.ZIndex = 12
            rim.Parent = shadow
            Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 12)
            local st = Instance.new("UIStroke", rim)
            st.Thickness = 2.5
            st.Color = Color3.fromRGB(22, 5, 36)

            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, -4, 1, -4)
            btn.Position = UDim2.fromOffset(2, 2)
            btn.BackgroundColor3 = Color3.fromRGB(62, 24, 98)
            btn.BorderSizePixel = 0
            btn.AutoButtonColor = false
            btn.Text = ""
            btn.ZIndex = 13
            btn.Parent = rim
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Text = name
            lbl.TextColor3 = Color3.fromRGB(220, 200, 245)
            lbl.TextSize = 13
            lbl.Font = Enum.Font.FredokaOne
            lbl.ZIndex = 14
            lbl.Parent = btn
            local ls = Instance.new("UIStroke", lbl)
            ls.Thickness = 2.4
            ls.Color = Color3.fromRGB(22, 5, 36)

            local page = Instance.new("Frame")
            page.Size = UDim2.fromScale(1, 1)
            page.BackgroundTransparency = 1
            page.Visible = false
            page.ZIndex = 3
            page.Parent = mainView

            local function makeTray(pos: UDim2, size: UDim2)
                local tr = Instance.new("Frame")
                tr.Size = size
                tr.Position = pos
                tr.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
                tr.BorderSizePixel = 0
                tr.ZIndex = 3
                tr.Parent = page
                Instance.new("UICorner", tr).CornerRadius = UDim.new(0, 20)
                local ts = Instance.new("UIStroke", tr)
                ts.Thickness = 3.5
                ts.Color = Color3.fromRGB(22, 5, 36)
                local ti = Instance.new("Frame")
                ti.Size = UDim2.new(1, -6, 1, -6)
                ti.Position = UDim2.fromOffset(3, 3)
                ti.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
                ti.BorderSizePixel = 0
                ti.ZIndex = 3
                ti.Parent = tr
                Instance.new("UICorner", ti).CornerRadius = UDim.new(0, 17)
                local c = Instance.new("Frame")
                c.Size = UDim2.new(1, -20, 1, -20)
                c.Position = UDim2.fromOffset(10, 10)
                c.BackgroundTransparency = 1
                c.ZIndex = 4
                c.Parent = ti
                return c
            end

            local leftCol = makeTray(UDim2.fromOffset(14, 0), UDim2.new(0.5, -20, 1, -12))
            local rightCol = makeTray(UDim2.new(0.5, 6, 0, 0), UDim2.new(0.5, -20, 1, -12))

            local tabObj = {
                Name = name,
                Page = page,
                Left = leftCol,
                Right = rightCol,
                _setVisual = function(active: boolean)
                    rim.BackgroundColor3 = active and Color3.fromRGB(255, 225, 95) or Color3.fromRGB(98, 52, 148)
                    btn.BackgroundColor3 = active and Color3.fromRGB(168, 108, 245) or Color3.fromRGB(62, 24, 98)
                    lbl.TextColor3 = active and Color3.fromRGB(255, 235, 130) or Color3.fromRGB(220, 200, 245)
                end,
            }
            function tabObj:GetColumn(side: string)
                return (side == "Right") and self.Right or self.Left
            end
            function tabObj:CreateToggle(side: string, text: string, yPos: number, colors, default: boolean, cb)
                return win:CreateToggle(self:GetColumn(side), text, yPos, colors, default, cb)
            end
            function tabObj:CreateActionButton(side: string, text: string, yPos: number, rc, bc, cb)
                return win:CreateActionButton(self:GetColumn(side), text, yPos, rc, bc, cb)
            end
            function tabObj:CreateDropdown(side: string, title: string, yPos: number, opts, def, z, cb)
                return win:CreateDropdown(self:GetColumn(side), title, yPos, opts, def, z, cb)
            end
            table.insert(tabs, tabObj)
            btn.Activated:Connect(function() selectTab(tabObj) end)
            if #tabs == 1 then selectTab(tabObj) end
            return tabObj
        end
    end
end

local mainTab = win:CreateTab("Main")
local autoTab = win:CreateTab("Auto")
local espTab = win:CreateTab("ESP")
local playerTab = win:CreateTab("Player")

local toggleColors = {
    On = Color3.fromRGB(115, 245, 85),
    Off = Color3.fromRGB(255, 100, 125),
}

-- ─── TAB 1 : MAIN (BATTLE & TRAVEL & STATUS) ─────────────
mainTab:CreateToggle("Left", "Auto Battle (All-in-One)", 0, toggleColors, states.AutoBattle, function(val)
    states.AutoBattle = val
    states.AutoFarmWild = val
    states.AutoVictory = val
    states.AutoHeal = val
    states.LastAction = val and ("Auto Battle ON (" .. states.BattleMode .. ")") or "Auto Battle OFF"
    updateStatus()
end)

mainTab:CreateDropdown("Left", "Battle Mode", 48, { "Smart Fight", "Auto Catch", "Run" }, states.BattleMode, 20, function(val)
    states.BattleMode = tostring(val)
    states.LastAction = "Battle Mode: " .. states.BattleMode
    updateStatus()
end)

mainTab:CreateToggle("Left", "Show Catch % HUD", 98, toggleColors, states.CatchHud, function(val)
    states.CatchHud = val
    updateStatus()
end)

local healingBusy = false
local needsHealFlag = false
local function performHealOnce()
    if healingBusy then return end
    healingBusy = true
    task.spawn(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then
            healingBusy = false
            return
        end
        local savedCF = hrp.CFrame
        local healed = false

        for _, p in ipairs(CollectionService:GetTagged("RouteHealerPrompt")) do
            if p:IsA("ProximityPrompt") and p.Enabled and p.ObjectText == "" then
                local part = p:FindFirstAncestorWhichIsA("BasePart")
                if part then
                    states.LastAction = "Healing (Route Healer)..."
                    updateStatus()
                    hrp.CFrame = part.CFrame * CFrame.new(0, 2, 4)
                    task.wait(1.0)
                    if type(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, p)
                    end
                    task.wait(1.2)
                    healed = true
                    break
                end
            end
        end

        if not healed then
            local town = workspace:FindFirstChild("G1_Town")
            local twn = town and town:FindFirstChild("Twn_01")
            local vols = twn and twn:FindFirstChild("Volumes")
            local pad = vols and vols:FindFirstChild("HealPadVolume")
            if pad then
                local okP, cf = pcall(function() return pad:GetPivot() end)
                if okP then
                    states.LastAction = "Healing (Town Pad)..."
                    updateStatus()
                    hrp.CFrame = cf * CFrame.new(0, 3, 0)
                    task.wait(2.2)
                    healed = true
                end
            end
        end

        if hrp and hrp.Parent then
            hrp.CFrame = savedCF
        end
        needsHealFlag = false
        states.LastAction = healed and "Healed & Skills Reset!" or "Heal Point Not Found"
        updateStatus()
        healingBusy = false
    end)
end

mainTab:CreateActionButton("Left", "Heal Now (TP)", 148, Color3.fromRGB(70, 200, 120), Color3.fromRGB(110, 245, 155), function()
    performHealOnce()
end)

do
    local mainRight = mainTab:GetColumn("Right")
    local statusBox = Instance.new("Frame")
    statusBox.Size = UDim2.new(1, -8, 0, 196)
    statusBox.Position = UDim2.fromOffset(4, 0)
    statusBox.BackgroundColor3 = Color3.fromRGB(34, 10, 54)
    statusBox.BorderSizePixel = 0
    statusBox.ZIndex = 7
    statusBox.Parent = mainRight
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
end

-- ─── TAB 2 : AUTO (CHESTS & MAIL) ────────────────────────
local function getReadyChests(): {Instance}
    local chests = workspace:FindFirstChild("_LocalChestModels")
    if not chests then return {} end
    local pd = nil
    pcall(function()
        local PD = require(ReplicatedStorage.Shared.PlayerData)
        pd = PD.Find and PD.Find() or PD.WaitForLocalPlayer()
    end)
    local cp = (pd and pd.chestProgress) or {}
    local ready = {}
    for _, chest in ipairs(chests:GetChildren()) do
        if cp[chest.Name] == nil then
            table.insert(ready, chest)
        end
    end
    return ready
end

local claimingChestsBusy = false
local function claimAllChestsOnce()
    if claimingChestsBusy then return end
    claimingChestsBusy = true
    task.spawn(function()
        local nodes = getNodes()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not nodes or not hrp then
            claimingChestsBusy = false
            return
        end
        local readyChests = getReadyChests()
        if #readyChests == 0 then
            states.LastAction = "Chests: 0 ready (All Claimed)"
            updateStatus()
            claimingChestsBusy = false
            return
        end
        local savedCF = hrp.CFrame
        local claimed = 0
        for _, chest in ipairs(readyChests) do
            if not Controller.Running then break end
            local cbs = getBattleModules()
            if cbs and cbs.current and cbs.current() then
                states.LastAction = "Paused chests (In Battle)"
                updateStatus()
                break
            end
            local okPivot, cf = pcall(function() return chest:GetPivot() end)
            if okPivot and hrp and hrp.Parent then
                hrp.CFrame = cf * CFrame.new(0, 2, 3)
                task.wait(1.1)
                local okReq, resOk, reason = pcall(function()
                    return nodes.get("CHEST_CLAIM"):request(chest.Name):Wait()
                end)
                if okReq and resOk then
                    claimed += 1
                    states.LastAction = "Claimed: " .. chest.Name
                else
                    states.LastAction = string.format("%s: %s", chest.Name, tostring(reason or "Skipped"))
                end
                updateStatus()
            end
        end
        if hrp and hrp.Parent then
            hrp.CFrame = savedCF
        end
        states.LastAction = string.format("Chest Run Done (%d/%d claimed)", claimed, #readyChests)
        updateStatus()
        claimingChestsBusy = false
    end)
end

autoTab:CreateToggle("Left", "Auto Claim Ready Chests", 0, toggleColors, states.AutoClaimChests, function(val)
    states.AutoClaimChests = val
    if val then claimAllChestsOnce() end
    updateStatus()
end)

autoTab:CreateActionButton("Left", "Claim Ready Chests Now", 50, Color3.fromRGB(200, 145, 30), Color3.fromRGB(255, 195, 65), function()
    claimAllChestsOnce()
end)

autoTab:CreateToggle("Left", "Auto Skip Dialog & Cutscene", 100, toggleColors, states.AutoSkip, function(val)
    states.AutoSkip = val
    if val then
        task.spawn(function()
            local nodes = getNodes()
            if nodes then
                pcall(function() nodes.get("SETTINGS_DIALOGUE_SPEED"):request(2):Wait() end)
            end
        end)
    end
    states.LastAction = val and "Auto Skip ON" or "Auto Skip OFF"
    updateStatus()
end)

autoTab:CreateActionButton("Right", "Collect All Mail", 0, Color3.fromRGB(45, 165, 120), Color3.fromRGB(80, 225, 165), function()
    task.spawn(function()
        local nodes = getNodes()
        if not nodes then return end
        local ok, success, msg = pcall(function()
            return nodes.get("ITEM_MAIL_COLLECT_ALL"):request():Wait()
        end)
        states.LastAction = (ok and success) and "Mail Collected!" or tostring(msg or "No Mail")
        updateStatus()
    end)
end)

autoTab:CreateActionButton("Right", "TP Lobby: Incubator", 50, Color3.fromRGB(16, 130, 190), Color3.fromRGB(55, 200, 255), function()
    task.spawn(function()
        local nodes = getNodes()
        if not nodes then return end
        local ok, success, msg = pcall(function()
            return nodes.get("LOBBY_STATION_TRAVEL"):request("Incubator"):Wait()
        end)
        states.LastAction = (ok and success) and "Traveled: Incubator" or tostring(msg or "Travel Failed")
        updateStatus()
    end)
end)

-- ─── TAB 3 : ESP (CHESTS & WORLD ELEONS / SHINY) ────────
espTab:CreateToggle("Left", "Chest ESP (_LocalChestModels)", 0, toggleColors, states.ChestESP, function(val)
    states.ChestESP = val
    if not val and not states.EleonESP then clearESP() end
    updateStatus()
end)

espTab:CreateToggle("Right", "World Eleons & Shiny ESP", 0, toggleColors, states.EleonESP, function(val)
    states.EleonESP = val
    if not val and not states.ChestESP then clearESP() end
    updateStatus()
end)

-- ─── TAB 4 : PLAYER (MOVEMENT & VISUALS) ────────────────
playerTab:CreateToggle("Left", "Speed Boost", 0, toggleColors, states.SpeedEnabled, function(val)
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

-- Custom 3D Cartoon Slider: WalkSpeed (16 - 150)
do
    local leftCol = playerTab:GetColumn("Left")
    local minVal, maxVal = 16, 150

    local sShadow = Instance.new("Frame")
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
    local rimStroke = Instance.new("UIStroke", sRim)
    rimStroke.Thickness = 3
    rimStroke.Color = Color3.fromRGB(22, 5, 36)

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
    sLabel.Text = "WalkSpeed: " .. tostring(states.WalkSpeed)
    sLabel.TextColor3 = Color3.fromRGB(255, 225, 95)
    sLabel.TextXAlignment = Enum.TextXAlignment.Left
    sLabel.ZIndex = 8
    sLabel.Parent = sBody
    local sls = Instance.new("UIStroke", sLabel)
    sls.Thickness = 2.5
    sls.Color = Color3.fromRGB(22, 5, 36)

    local trackBg = Instance.new("Frame")
    trackBg.Size = UDim2.new(1, -20, 0, 14)
    trackBg.Position = UDim2.fromOffset(10, 30)
    trackBg.BackgroundColor3 = Color3.fromRGB(26, 8, 42)
    trackBg.BorderSizePixel = 0
    trackBg.ZIndex = 8
    trackBg.Parent = sBody
    Instance.new("UICorner", trackBg).CornerRadius = UDim.new(1, 0)
    local tStroke = Instance.new("UIStroke", trackBg)
    tStroke.Thickness = 2
    tStroke.Color = Color3.fromRGB(22, 5, 36)

    local fillBar = Instance.new("Frame")
    fillBar.Size = UDim2.new(0, 0, 1, 0)
    fillBar.BackgroundColor3 = Color3.fromRGB(115, 245, 85)
    fillBar.BorderSizePixel = 0
    fillBar.ZIndex = 9
    fillBar.Parent = trackBg
    Instance.new("UICorner", fillBar).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(18, 18)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0.5, 0)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.ZIndex = 10
    knob.Parent = trackBg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local kStroke = Instance.new("UIStroke", knob)
    kStroke.Thickness = 2.5
    kStroke.Color = Color3.fromRGB(22, 5, 36)

    local hitBtn = Instance.new("TextButton")
    hitBtn.Size = UDim2.new(1, 10, 1, 12)
    hitBtn.Position = UDim2.fromOffset(-5, -6)
    hitBtn.BackgroundTransparency = 1
    hitBtn.Text = ""
    hitBtn.ZIndex = 11
    hitBtn.Parent = trackBg

    local function setFromAlpha(alpha: number)
        alpha = math.clamp(alpha, 0, 1)
        local val = math.floor(minVal + (maxVal - minVal) * alpha + 0.5)
        states.WalkSpeed = val
        sLabel.Text = "WalkSpeed: " .. tostring(val)
        fillBar.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
    end

    setFromAlpha((states.WalkSpeed - minVal) / (maxVal - minVal))

    local dragging = false
    local function updateFromInput(input)
        local absX = trackBg.AbsolutePosition.X
        local absW = math.max(trackBg.AbsoluteSize.X, 1)
        setFromAlpha((input.Position.X - absX) / absW)
    end

    hitBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromInput(input)
        end
    end)

    table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromInput(input)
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

-- ========================================================
-- MOVEMENT, ESP & AUTOMATION LOOPS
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

-- ========================================================
-- CAPTURE % BATTLE HUD OVERLAY
-- ========================================================
local catchHudGui = Instance.new("ScreenGui")
catchHudGui.Name = "BehindTheDark_EleonsCatchHud"
catchHudGui.ResetOnSpawn = false
catchHudGui.IgnoreGuiInset = true
catchHudGui.DisplayOrder = 999990
pcall(function() catchHudGui.Parent = CoreGui end)
if not catchHudGui.Parent then
    catchHudGui.Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

local catchFrame = Instance.new("Frame")
catchFrame.Size = UDim2.fromOffset(290, 88)
catchFrame.Position = UDim2.new(0.5, -145, 0, 56)
catchFrame.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
catchFrame.BorderSizePixel = 0
catchFrame.Visible = false
catchFrame.Parent = catchHudGui
Instance.new("UICorner", catchFrame).CornerRadius = UDim.new(0, 14)
local catchStroke = Instance.new("UIStroke", catchFrame)
catchStroke.Thickness = 3
catchStroke.Color = Color3.fromRGB(255, 225, 95)

local catchLabel = Instance.new("TextLabel")
catchLabel.Size = UDim2.new(1, -16, 1, -10)
catchLabel.Position = UDim2.fromOffset(8, 5)
catchLabel.BackgroundTransparency = 1
catchLabel.Font = Enum.Font.FredokaOne
catchLabel.TextSize = 13
catchLabel.TextColor3 = Color3.fromRGB(255, 240, 175)
catchLabel.TextWrapped = true
catchLabel.TextXAlignment = Enum.TextXAlignment.Left
catchLabel.TextYAlignment = Enum.TextYAlignment.Top
catchLabel.Parent = catchFrame
local cls = Instance.new("UIStroke", catchLabel)
cls.Thickness = 2
cls.Color = Color3.fromRGB(16, 3, 26)

-- ESP, Catch HUD & Auto Battle Loop
task.spawn(function()
    local lastBattleSubmit = 0

    local function getFoeInfo(view, vq)
        if not view or not vq then return nil end
        local foe = vq.findWildFieldEleon and vq.findWildFieldEleon(view)
        if not foe and vq.fieldEleons then
            for _, e in ipairs(vq.fieldEleons(view)) do
                if vq.isFoe and vq.isFoe(view, e.Id or e) then
                    foe = e
                    break
                end
            end
        end
        if not foe then return nil end
        local id = foe.Id or foe
        local species = (vq.speciesNameOf and vq.speciesNameOf(view, id)) or foe.Species or foe.Name or "Unknown"
        local types = (vq.typesOf and vq.typesOf(view, id)) or foe.Types or {}
        local hp = tonumber(foe.Hp or foe.CurrentHp or foe.HP) or 1
        local maxHp = tonumber(foe.MaxHp or foe.MaxHP) or 1
        local status = foe.MajorStatus or foe.Status or nil
        local isShiny = (vq.isShiny and vq.isShiny(view, id)) or foe.Shiny == true
        return {
            Id = id,
            Species = species,
            Types = types,
            Hp = hp,
            MaxHp = maxHp,
            Status = type(status) == "string" and status or nil,
            Shiny = isShiny,
            Level = foe.Level or 1,
        }
    end

    local function ensureEspTag(target: Instance, labelText: string, color: Color3)
        if not espFolder or not espFolder.Parent then
            espFolder = Instance.new("Folder")
            espFolder.Name = "BehindTheDark_EleonsESP"
            espFolder.Parent = CoreGui
        end
        local tagName = "ESP_" .. target:GetDebugId()
        local existing = espFolder:FindFirstChild(tagName) :: BillboardGui?
        if existing then
            local lbl = existing:FindFirstChildOfClass("TextLabel")
            if lbl then lbl.Text = labelText end
            return
        end
        local bb = Instance.new("BillboardGui")
        bb.Name = tagName
        bb.Adornee = target
        bb.Size = UDim2.fromOffset(160, 36)
        bb.StudsOffset = Vector3.new(0, 3, 0)
        bb.AlwaysOnTop = true
        bb.Parent = espFolder

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.FredokaOne
        lbl.TextSize = 13
        lbl.TextColor3 = color
        lbl.Text = labelText
        lbl.Parent = bb
        local st = Instance.new("UIStroke", lbl)
        st.Thickness = 2
        st.Color = Color3.fromRGB(0, 0, 0)
    end

    while Controller.Running do
        local now = os.clock()
        local cbs, fli, vq, lco, gd, uet, cu = getBattleModules()
        local sess = cbs and cbs.current and cbs.current() or nil
        local choices = (sess and sess._choices and sess._choices.Get) and sess._choices:Get() or nil
        local view = (sess and sess.LatestView and sess:LatestView()) or (sess and sess._liveView) or nil
        local foe = getFoeInfo(view, vq)

        -- Update Catch % HUD
        if states.CatchHud and sess and foe and cu then
            local plateLines = {}
            local hexPct = cu.previewCatchPercent("Hexaplate", foe.Species, foe.MaxHp, foe.Hp, foe.Status, {})
            table.insert(plateLines, string.format("HexaPlate: %.0f%%", hexPct))
            if choices and choices.Slots and choices.Slots[1] and choices.Slots[1].CaptureItems then
                for _, ci in ipairs(choices.Slots[1].CaptureItems) do
                    if ci.Kind ~= "Hexaplate" and #plateLines < 3 then
                        local pct = cu.previewCatchPercent(ci.Kind, foe.Species, foe.MaxHp, foe.Hp, foe.Status, {})
                        table.insert(plateLines, string.format("%s (x%d): %.0f%%", tostring(ci.Kind), tonumber(ci.Count) or 1, pct))
                    end
                end
            end
            local shinyTag = foe.Shiny and "✨SHINY " or ""
            local hpPct = math.floor((foe.Hp / math.max(foe.MaxHp, 1)) * 100 + 0.5)
            catchLabel.Text = string.format(
                "🎯 %s%s Lv.%d | HP: %d/%d (%d%%)\n%s",
                shinyTag,
                tostring(foe.Species),
                tonumber(foe.Level) or 1,
                foe.Hp,
                foe.MaxHp,
                hpPct,
                table.concat(plateLines, " | ")
            )
            catchFrame.Visible = true
        else
            catchFrame.Visible = false
        end

        -- Smart Auto Battle
        if states.AutoBattle and sess and choices and (now - lastBattleSubmit >= 0.7) then
            lastBattleSubmit = now
            task.spawn(function()
                local payload = nil
                if choices.Stop == "replacement" and lco and lco.fillReplacement then
                    payload = lco.fillReplacement(choices, function(opts) return opts[1] end)
                elseif choices.Stop == "selection" and lco and lco.chooseSelection then
                    payload = lco.chooseSelection(choices, function(opts, slot)
                        if states.BattleMode == "Run" then
                            for _, o in ipairs(opts) do
                                if o.Kind == "Run" then return o end
                            end
                        end

                        -- Auto Catch: throw best plate when HP <= 35% or catch >= 50%
                        if states.BattleMode == "Auto Catch" and foe and cu then
                            local hpRatio = foe.Hp / math.max(foe.MaxHp, 1)
                            local bestCap, bestPct = nil, 0
                            for _, o in ipairs(opts) do
                                if o.Kind == "Capture" then
                                    local p = cu.previewCatchPercent(o.Item, foe.Species, foe.MaxHp, foe.Hp, foe.Status, {})
                                    if p > bestPct then
                                        bestPct = p
                                        bestCap = o
                                    end
                                end
                            end
                            if bestCap and (hpRatio <= 0.35 or bestPct >= 50) then
                                return bestCap
                            end
                        end

                        -- Smart Fight: Type Effectiveness + Power + STAB
                        local bestSkill, bestScore = nil, -1
                        local allyTypes = (vq and slot and slot.Eleon and vq.typesOf) and vq.typesOf(view, slot.Eleon) or {}
                        for _, o in ipairs(opts) do
                            if o.Kind == "Skill" then
                                local sk = gd and gd.findSkill and gd.findSkill(o.Skill)
                                local pwr = (sk and tonumber(sk.power)) or 40
                                local eff = 1
                                if sk and sk.typeName and foe and foe.Types and #foe.Types > 0 and uet then
                                    eff = uet.getTypeEffectivenessAgainst(sk.typeName, foe.Types[1], foe.Types[2])
                                end
                                local stab = (sk and sk.typeName and table.find(allyTypes, sk.typeName)) and 1.5 or 1
                                local score = pwr * eff * stab
                                if score > bestScore then
                                    bestScore = score
                                    bestSkill = o
                                end
                            end
                        end
                        if bestSkill then return bestSkill end
                        needsHealFlag = true
                        for _, o in ipairs(opts) do
                            if o.Kind ~= "Item" and o.Kind ~= "Capture" then return o end
                        end
                        return opts[1]
                    end)
                elseif fli and fli.choose then
                    payload = fli.choose(choices)
                end

                if payload and sess.SubmitAsync then
                    local ok, accepted = pcall(function()
                        return sess:SubmitAsync(payload)
                    end)
                    if ok and accepted then
                        states.LastAction = "Battle: " .. states.BattleMode
                    end
                end
            end)
        end

        -- Auto Victory Continue (Click ContinueButton with VirtualInputManager + firesignal)
        if states.AutoBattle then
            local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
            local vic = pGui and (pGui:FindFirstChild("VictoryScreen") or pGui:FindFirstChild("Victory"))
            if vic and vic:IsA("ScreenGui") and vic.Enabled then
                local contContainer = vic:FindFirstChild("ContinueButton", true)
                local btn = (contContainer and contContainer:IsA("GuiButton") and contContainer)
                    or (contContainer and contContainer:FindFirstChildWhichIsA("GuiButton", true))
                if btn and btn.Visible and btn.AbsoluteSize.X > 0 then
                    if type(firesignal) == "function" then
                        pcall(firesignal, btn.Activated)
                        pcall(firesignal, btn.MouseButton1Click)
                    end
                    pcall(function()
                        local inset = GuiService:GetGuiInset()
                        local cx = btn.AbsolutePosition.X + btn.AbsoluteSize.X * 0.5
                        local cy = btn.AbsolutePosition.Y + btn.AbsoluteSize.Y * 0.5 + (vic.IgnoreGuiInset and inset.Y or 0)
                        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                        task.wait(0.05)
                        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
                    end)
                    states.LastAction = "Victory: Clicked Continue"
                end
            end
        end

        -- Auto Heal Check when out of battle (included in Auto Battle)
        if states.AutoBattle and not sess and not healingBusy and not claimingChestsBusy then
            local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
            local vic = pGui and pGui:FindFirstChild("VictoryScreen")
            if not (vic and vic:IsA("ScreenGui") and vic.Enabled) then
                local lowHpOrFainted = false
                pcall(function()
                    local ClientData = require(ReplicatedStorage.Client.Modules.ClientData)
                    local cd = ClientData.WaitFor()
                    local p1 = cd and cd.EleonInventory and cd.EleonInventory:GetPartySlotEleonData(1)
                    if p1 then
                        local hp = tonumber(p1.Hp or p1.Health) or 1
                        local maxHp = tonumber(p1.MaxHp or p1.MaxHealth) or 1
                        if p1.Fainted or hp <= 0 or (maxHp > 0 and hp / maxHp <= 0.25) then
                            lowHpOrFainted = true
                        end
                    end
                end)
                if needsHealFlag or lowHpOrFainted then
                    performHealOnce()
                end
            end
        end

        -- Smooth Auto Farm Wild (Walk naturally + random jump inside Auto Battle)
        if states.AutoBattle and not sess and not healingBusy and not claimingChestsBusy then
            local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
            local vic = pGui and pGui:FindFirstChild("VictoryScreen")
            local dlg = pGui and pGui:FindFirstChild("DialogueGui")
            local busyUi = (vic and vic:IsA("ScreenGui") and vic.Enabled) or (dlg and dlg:IsA("ScreenGui") and dlg.Enabled)
            if not busyUi then
                local char = LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hum and hrp and hum.Health > 0 then
                    local grassTarget: Vector3? = nil
                    local grassDist = 140
                    for _, d in ipairs(workspace:GetDescendants()) do
                        if d:IsA("BillboardGui") and d.Name == "ShakingGrass" and d.Enabled and d.Adornee then
                            local okP, cf = pcall(function() return (d.Adornee :: any):GetPivot() end)
                            local p = okP and cf.Position or (d.Adornee:IsA("BasePart") and d.Adornee.Position or nil)
                            if p then
                                local dist = (p - hrp.Position).Magnitude
                                if dist < grassDist then
                                    grassDist = dist
                                    -- Overshoot 4 studs through the shaking grass spot so hitbox always registers
                                    local flatDir = Vector3.new(p.X - hrp.Position.X, 0, p.Z - hrp.Position.Z)
                                    local dir = (flatDir.Magnitude > 0.5) and flatDir.Unit or Vector3.new(0, 0, 1)
                                    grassTarget = p + dir * 4
                                end
                            end
                        end
                    end

                    if grassTarget then
                        if not _G._btdEleonTarget or (grassTarget - _G._btdEleonTarget).Magnitude > 5 or (now - (_G._btdEleonSetAt or 0) > 3) then
                            _G._btdEleonTarget = grassTarget
                            _G._btdEleonSetAt = now
                            hum:MoveTo(grassTarget)
                        end
                        states.LastAction = string.format("Walking to ! (%.0fm)", grassDist)
                    else
                        local needNewPatrol = (not _G._btdEleonTarget)
                            or ((hrp.Position - _G._btdEleonTarget).Magnitude < 4.5)
                            or (now - (_G._btdEleonSetAt or 0) > 2.8)
                        if needNewPatrol then
                            local nearPatch, nearDist = nil, 250
                            for _, patch in ipairs(CollectionService:GetTagged("WildEncounter")) do
                                local okP, cf = pcall(function() return patch:GetPivot() end)
                                if okP then
                                    local dist = (cf.Position - hrp.Position).Magnitude
                                    if dist < nearDist then
                                        nearDist = dist
                                        nearPatch = cf.Position
                                    end
                                end
                            end
                            if nearPatch then
                                local patrolPt = nearPatch + Vector3.new(math.random(-14, 14), 0, math.random(-14, 14))
                                _G._btdEleonTarget = patrolPt
                                _G._btdEleonSetAt = now
                                hum:MoveTo(patrolPt)
                                states.LastAction = "Patrolling Grass..."
                            end
                        end
                    end

                    -- Random human-like jump every 1.6 - 3.6s
                    if now >= (_G._btdEleonNextJump or 0) then
                        _G._btdEleonNextJump = now + 1.6 + math.random() * 2.0
                        if hum.FloorMaterial ~= Enum.Material.Air then
                            hum.Jump = true
                        end
                    end
                end
            end
        else
            _G._btdEleonTarget = nil
        end

        -- Auto Skip Dialog & Cutscenes
        if states.AutoSkip then
            local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
            if pGui then
                local function clickBtn(btn: GuiObject?, sg: ScreenGui?)
                    if not btn or not btn:IsA("GuiButton") or not btn.Visible then return false end
                    if type(firesignal) == "function" then
                        pcall(firesignal, btn.Activated)
                        pcall(firesignal, btn.MouseButton1Click)
                    end
                    if btn.AbsoluteSize.X > 0 then
                        pcall(function()
                            local inset = GuiService:GetGuiInset()
                            local cx = btn.AbsolutePosition.X + btn.AbsoluteSize.X * 0.5
                            local cy = btn.AbsolutePosition.Y + btn.AbsoluteSize.Y * 0.5 + ((sg and sg.IgnoreGuiInset) and inset.Y or 0)
                            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                            task.wait(0.03)
                            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
                        end)
                    end
                    return true
                end

                local cutsceneSkip = pGui:FindFirstChild("CutsceneSkip")
                if cutsceneSkip and cutsceneSkip:IsA("ScreenGui") and cutsceneSkip.Enabled then
                    local skipFrame = cutsceneSkip:FindFirstChild("SkipButton", true) or cutsceneSkip:FindFirstChild("Skip", true)
                    local pill = skipFrame and skipFrame:FindFirstChild("Pill")
                    if skipFrame and skipFrame:IsA("GuiObject") and skipFrame.Visible and pill and clickBtn(pill, cutsceneSkip) then
                        states.LastAction = "Skipped Cutscene"
                    else
                        local surface = cutsceneSkip:FindFirstChild("SkipSurface", true)
                        if surface and clickBtn(surface, cutsceneSkip) then
                            states.LastAction = "Skipped Cutscene"
                        end
                    end
                end

                local sceneControls = pGui:FindFirstChild("ScenePlaybackControls")
                if sceneControls and sceneControls:IsA("ScreenGui") and sceneControls.Enabled then
                    local sceneSkip = sceneControls:FindFirstChild("SceneSkip", true)
                    if sceneSkip and sceneSkip.Visible and clickBtn(sceneSkip, sceneControls) then
                        states.LastAction = "Skipped Scene"
                    end
                end

                local dlgGui = pGui:FindFirstChild("DialogueGui")
                if dlgGui and dlgGui:IsA("ScreenGui") and dlgGui.Enabled then
                    local skipFrame = dlgGui:FindFirstChild("SkipButton", true) or dlgGui:FindFirstChild("Skip", true)
                    local skipPill = skipFrame and skipFrame:FindFirstChild("Pill")
                    if skipFrame and skipFrame:IsA("GuiObject") and skipFrame.Visible and skipPill and clickBtn(skipPill, dlgGui) then
                        states.LastAction = "Skipped Dialogue"
                    else
                        local nextFrame = dlgGui:FindFirstChild("NextButton", true) or dlgGui:FindFirstChild("Next", true)
                        local nextPill = nextFrame and nextFrame:FindFirstChild("Pill")
                        if nextFrame and nextFrame:IsA("GuiObject") and nextFrame.Visible and nextPill and clickBtn(nextPill, dlgGui) then
                            states.LastAction = "Next Dialogue"
                        end
                    end
                end
            end
        end

        -- ESP Update
        if states.ChestESP or states.EleonESP then
            local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            local myPos = hrp and hrp.Position
            if states.ChestESP then
                local chests = workspace:FindFirstChild("_LocalChestModels")
                if chests then
                    for _, c in ipairs(chests:GetChildren()) do
                        local okP, cf = pcall(function() return c:GetPivot() end)
                        if okP then
                            local dist = myPos and math.floor((cf.Position - myPos).Magnitude) or 0
                            ensureEspTag(c, string.format("📦 %s (%dm)", c.Name, dist), Color3.fromRGB(255, 220, 90))
                        end
                    end
                end
            end
            if states.EleonESP then
                local we = workspace:FindFirstChild("WorldEleons")
                if we then
                    for _, e in ipairs(we:GetChildren()) do
                        local isShiny = e:GetAttribute("IsShiny") == true
                        local okP, cf = pcall(function() return e:GetPivot() end)
                        if okP then
                            local dist = myPos and math.floor((cf.Position - myPos).Magnitude) or 0
                            local prefix = isShiny and "✨SHINY " or "🐾 "
                            local col = isShiny and Color3.fromRGB(255, 255, 90) or Color3.fromRGB(130, 235, 255)
                            ensureEspTag(e, string.format("%s%s (%dm)", prefix, e.Name, dist), col)
                        end
                    end
                end
            end
        end

        updateStatus()
        task.wait(0.4)
    end
end)
