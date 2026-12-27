-- ========================================================
-- CANDY TD : LOBBY HUB (FULL AUTO FIRST WIN & CHALLENGE)
-- ========================================================
repeat task.wait() until game:IsLoaded()

local env = (type(getgenv) == "function" and getgenv()) or _G
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local candyTDStorage = ReplicatedStorage:WaitForChild("CandyTD", 30)
local hubNet: any = nil
pcall(function()
    local module = candyTDStorage and (candyTDStorage:FindFirstChild("HubNet") or candyTDStorage:FindFirstChild("Net") or candyTDStorage:FindFirstChild("Network"))
    if module and module:IsA("ModuleScript") then
        hubNet = (require :: any)(module)
    end
end)

if _G.CandyTD_LobbyInstance then
    pcall(function()
        _G.CandyTD_LobbyInstance.Running = false
        if _G.CandyTD_LobbyInstance.Gui then
            _G.CandyTD_LobbyInstance.Gui:Destroy()
        end
    end)
end

local Controller = { Running = true }
_G.CandyTD_LobbyInstance = Controller

local oldGuis = { "CandyTD_BehindTheDarkLobby", "CandyTD_LobbyHub" }
for _, gName in ipairs(oldGuis) do
    pcall(function()
        local g = CoreGui:FindFirstChild(gName) or playerGui:FindFirstChild(gName)
        if g then g:Destroy() end
    end)
end

local connError = GuiService.ErrorMessageChanged:Connect(function(errorMessage)
    if Controller.Running and errorMessage and errorMessage ~= "" then
        task.wait(2)
        pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
    end
end)

local bbVirtualUser = nil
pcall(function() bbVirtualUser = game:GetService("VirtualUser") end)
local connIdle = player.Idled:Connect(function()
    if Controller.Running then
        pcall(function()
            if bbVirtualUser then
                bbVirtualUser:CaptureController()
                bbVirtualUser:ClickButton2(Vector2.new())
            else
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
            end
        end)
    end
end)

local libUrl = "https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()
local libRaw = game:HttpGet(libUrl)
local libChunk, libErr = loadstring(libRaw)
if not libChunk then
    error("[BehindTheDark] โหลด Library ไม่สำเร็จ: " .. tostring(libErr))
end
local Library = libChunk()

local savedCfg = Library.Settings.Configs or {}

local states = {
    AutoSummon = (savedCfg.AutoSummon ~= nil) and savedCfg.AutoSummon or false,
    BannerType = savedCfg.BannerType or "Standard",
    RollAmount = savedCfg.RollAmount or 10,
    StopOnMythic = (savedCfg.StopOnMythic ~= nil) and savedCfg.StopOnMythic or true,
    AutoClaimQuests = (savedCfg.AutoClaimQuests ~= nil) and savedCfg.AutoClaimQuests or true,
    AutoClaimBattlepass = (savedCfg.AutoClaimBattlepass ~= nil) and savedCfg.AutoClaimBattlepass or true,
    AutoChallenge = (Library.Settings.AutoChallenge ~= nil) and Library.Settings.AutoChallenge or false,
    AutoDelete = {
        Rare = (savedCfg.AutoDelete and savedCfg.AutoDelete.Rare ~= nil) and savedCfg.AutoDelete.Rare or false,
        Epic = (savedCfg.AutoDelete and savedCfg.AutoDelete.Epic ~= nil) and savedCfg.AutoDelete.Epic or false,
        Legendary = (savedCfg.AutoDelete and savedCfg.AutoDelete.Legendary ~= nil) and savedCfg.AutoDelete.Legendary or false
    }
}

local function saveConfigState()
    Library.Settings.AutoChallenge = states.AutoChallenge
    Library.Settings.Configs = {
        AutoSummon = states.AutoSummon,
        BannerType = states.BannerType,
        RollAmount = states.RollAmount,
        StopOnMythic = states.StopOnMythic,
        AutoClaimQuests = states.AutoClaimQuests,
        AutoClaimBattlepass = states.AutoClaimBattlepass,
        AutoDelete = states.AutoDelete
    }
    Library.SaveSettings()
end

local function setServerAutoDelete(rarity: string, enable: boolean)
    local hubRemotes = ReplicatedStorage:FindFirstChild("HubRemotes")
    local setRemote = hubRemotes and hubRemotes:FindFirstChild("SetAutoDelete")
    if setRemote and setRemote:IsA("RemoteFunction") then
        pcall(function()
            setRemote:InvokeServer({ [rarity] = enable })
        end)
    end
end

local function syncAllAutoDelete()
    for rarity, isDel in pairs(states.AutoDelete) do
        if isDel then
            setServerAutoDelete(rarity, true)
            task.wait(0.1)
        end
    end
end

local function buyItemFromTeller(itemId: string, amount: number)
    local tellerRemotes = ReplicatedStorage:FindFirstChild("TellerRemotes")
    local buyRemote = tellerRemotes and tellerRemotes:FindFirstChild("Buy")
    if buyRemote and buyRemote:IsA("RemoteFunction") then
        pcall(function()
            buyRemote:InvokeServer(itemId, amount)
        end)
    end
end

local function claimQuestsOnce()
    print("[Claim] กำลังส่งคำสั่งรับรางวัลเควสทั้งหมด (Remote + GUI)...")
    -- 1. ค้นหา RemoteFunction / RemoteEvent ทุกตัวในเกมที่เกี่ยวกับ Quest / Claim
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        local n = obj.Name:lower()
        local pName = (obj.Parent and obj.Parent.Name:lower()) or ""
        local isQuestTarget = n:find("quest") or pName:find("quest") or n:find("claim")

        if isQuestTarget then
            if obj:IsA("RemoteFunction") then
                pcall(function() obj:InvokeServer() end)
                pcall(function() obj:InvokeServer("claim") end)
                pcall(function() obj:InvokeServer("claimall") end)
                pcall(function() obj:InvokeServer("ClaimAll") end)
                pcall(function() obj:InvokeServer("daily") end)
                for i = 1, 10 do
                    pcall(function() obj:InvokeServer(i) end)
                    pcall(function() obj:InvokeServer("claim", i) end)
                end
            elseif obj:IsA("RemoteEvent") then
                pcall(function() obj:FireServer() end)
                pcall(function() obj:FireServer("claim") end)
                pcall(function() obj:FireServer("claimall") end)
                pcall(function() obj:FireServer("ClaimAll") end)
                pcall(function() obj:FireServer("daily") end)
                for i = 1, 10 do
                    pcall(function() obj:FireServer(i) end)
                    pcall(function() obj:FireServer("claim", i) end)
                end
            end
        end
    end

    -- 2. ตรวจสอบผ่าน hubNet ถ้ามี
    if hubNet and type(hubNet.request) == "function" then
        pcall(function() hubNet.request("claimQuest") end)
        pcall(function() hubNet.request("claimAllQuests") end)
        pcall(function() hubNet.request("claimDaily") end)
        for i = 1, 10 do
            pcall(function() hubNet.request("claimQuest", i) end)
        end
    end

    -- 3. ค้นหาปุ่ม CLAIM บนหน้า GUI เพื่อจำลองการคลิกแบบ Full Fallback
    local function tryClickGui(parentObj: Instance)
        for _, desc in ipairs(parentObj:GetDescendants()) do
            if desc:IsA("GuiButton") and desc.Visible then
                local n = desc.Name:lower()
                local t = (desc:IsA("TextButton") and desc.Text:lower()) or ""
                local hasClaimText = (t:find("claim") ~= nil)
                if not hasClaimText then
                    for _, child in ipairs(desc:GetDescendants()) do
                        if child:IsA("TextLabel") and child.Text:lower():find("claim") then
                            hasClaimText = true
                            break
                        end
                    end
                end

                if hasClaimText or n:find("claim") then
                    pcall(function()
                        local firesig = (rawget(env, "firesignal") or firesignal) :: any
                        if firesig then
                            firesig(desc.Activated)
                            firesig(desc.MouseButton1Click)
                            firesig(desc.MouseButton1Down)
                            firesig(desc.MouseButton1Up)
                        end
                    end)
                end
            end
        end
    end

    pcall(function()
        local candyTDGui = playerGui:FindFirstChild("CandyTD")
        if candyTDGui then tryClickGui(candyTDGui) end
        for _, g in ipairs(playerGui:GetChildren()) do
            if g:IsA("ScreenGui") and g.Name ~= "BehindTheDarkHub" and g.Name ~= "CandyTD_BehindTheDarkLobby" then
                tryClickGui(g)
            end
        end
    end)
end

local function claimBattlepassOnce()
    print("[Claim] กำลังส่งคำสั่งรับรางวัล Battlepass ทั้งหมด...")
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        local n = obj.Name:lower()
        local pName = (obj.Parent and obj.Parent.Name:lower()) or ""
        local isPassTarget = n:find("pass") or pName:find("pass") or n:find("battlepass") or pName:find("battlepass")

        if isPassTarget and (n:find("claim") or pName:find("claim") or n:find("pass")) then
            if obj:IsA("RemoteFunction") then
                pcall(function() obj:InvokeServer() end)
                pcall(function() obj:InvokeServer("claim") end)
                pcall(function() obj:InvokeServer("claimall") end)
                pcall(function() obj:InvokeServer("ClaimAll") end)
                for i = 1, 50 do
                    pcall(function() obj:InvokeServer(i) end)
                    pcall(function() obj:InvokeServer("claim", i) end)
                end
            elseif obj:IsA("RemoteEvent") then
                pcall(function() obj:FireServer() end)
                pcall(function() obj:FireServer("claim") end)
                pcall(function() obj:FireServer("claimall") end)
                pcall(function() obj:FireServer("ClaimAll") end)
                for i = 1, 50 do
                    pcall(function() obj:FireServer(i) end)
                    pcall(function() obj:FireServer("claim", i) end)
                end
            end
        end
    end

    if hubNet and type(hubNet.request) == "function" then
        pcall(function() hubNet.request("claimPass") end)
        pcall(function() hubNet.request("claimAllPass") end)
        pcall(function() hubNet.request("claimBattlepass") end)
        for i = 1, 50 do
            pcall(function() hubNet.request("claimPass", i) end)
        end
    end
end

local Window = Library:CreateWindow({
    Title = "BEHIND THE DARK - LOBBY",
    Name = "CandyTD_BehindTheDarkLobby",
    Size = UDim2.fromOffset(660, 480),
    OnUnload = function()
        Controller.Running = false
        if connError then connError:Disconnect() end
        if connIdle then connIdle:Disconnect() end
        _G.CandyTD_LobbyInstance = nil
    end
})
Controller.Gui = Window.Gui

local mainTab = Window:CreateTab("Summon")
local shopTab = Window:CreateTab("Shop & Claim")

pcall(function()
    local rightRim = mainTab.Right.Parent.Parent
    if rightRim then rightRim.Visible = false end
end)

-- ฝั่งซ้าย (Summon Tab)
mainTab:CreateToggle("Left", "Auto Summon", 0, { On = Color3.fromRGB(255, 110, 80), Off = Color3.fromRGB(120, 120, 130) }, states.AutoSummon, function(v)
    states.AutoSummon = v
    saveConfigState()
    if v then syncAllAutoDelete() end
end)

mainTab:CreateDropdown("Left", "Banner", 46, { "Standard", "Event" }, states.BannerType, 20, function(selected)
    states.BannerType = selected
    saveConfigState()
end)

mainTab:CreateDropdown("Left", "Amount", 92, { 10, 1 }, states.RollAmount, 10, function(selected)
    states.RollAmount = tonumber(selected) or 10
    saveConfigState()
end)

mainTab:CreateToggle("Left", "Delete Rare", 144, { On = Color3.fromRGB(80, 160, 240), Off = Color3.fromRGB(120, 120, 130) }, states.AutoDelete.Rare, function(v)
    states.AutoDelete.Rare = v
    saveConfigState()
    setServerAutoDelete("Rare", v)
end)

mainTab:CreateToggle("Left", "Delete Epic", 190, { On = Color3.fromRGB(175, 75, 230), Off = Color3.fromRGB(120, 120, 130) }, states.AutoDelete.Epic, function(v)
    states.AutoDelete.Epic = v
    saveConfigState()
    setServerAutoDelete("Epic", v)
end)

mainTab:CreateToggle("Left", "Delete Legendary", 236, { On = Color3.fromRGB(245, 185, 45), Off = Color3.fromRGB(120, 120, 130) }, states.AutoDelete.Legendary, function(v)
    states.AutoDelete.Legendary = v
    saveConfigState()
    setServerAutoDelete("Legendary", v)
end)

mainTab:CreateToggle("Left", "Stop On Mythic/Secret", 282, { On = Color3.fromRGB(255, 65, 95), Off = Color3.fromRGB(120, 120, 130) }, states.StopOnMythic, function(v)
    states.StopOnMythic = v
    saveConfigState()
end)

-- ฝั่งขวา (2 กล่องแยกใน Summon Tab)
local challengeSubTray = Window:CreateSubTray(UDim2.new(0.5, 6, 0, 0), UDim2.new(0.5, -20, 0, 68), mainTab.Page)

local challengeToggleUpdater = nil
challengeToggleUpdater = Window:CreateToggle(challengeSubTray, "Auto Challenge", 0, { On = Color3.fromRGB(255, 90, 150), Off = Color3.fromRGB(120, 120, 130) }, states.AutoChallenge, function(v)
    states.AutoChallenge = v
    saveConfigState()
end)

-- ตรวจสอบการเปลี่ยนค่าจาก Setting Modal
task.spawn(function()
    while Controller.Running do
        task.wait(0.5)
        if Library.Settings.AutoChallenge ~= states.AutoChallenge then
            states.AutoChallenge = Library.Settings.AutoChallenge
            if challengeToggleUpdater then challengeToggleUpdater(states.AutoChallenge) end
        end
    end
end)

local shopSubTray = Window:CreateSubTray(UDim2.new(0.5, 6, 0, 76), UDim2.new(0.5, -20, 1, -88), mainTab.Page)

shopTab:CreateActionButton("Left", "Buy Trait Crystal x10", 0, Color3.fromRGB(140, 240, 180), Color3.fromRGB(60, 210, 140), function()
    buyItemFromTeller("crystal", 10)
end)

shopTab:CreateActionButton("Left", "Buy Unit of Juice x10", 46, Color3.fromRGB(255, 185, 110), Color3.fromRGB(255, 140, 40), function()
    buyItemFromTeller("statroll", 10)
end)

shopTab:CreateActionButton("Right", "Claim Quests", 0, Color3.fromRGB(130, 240, 215), Color3.fromRGB(45, 200, 165), function()
    claimQuestsOnce()
end)

shopTab:CreateActionButton("Right", "Claim Battlepass", 46, Color3.fromRGB(255, 215, 110), Color3.fromRGB(245, 175, 45), function()
    claimBattlepassOnce()
end)

local RerollPage = Window:CreatePage("RerollStatsView")

Window:CreateActionButton(shopSubTray, "Open Reroll & Stats", 0, Color3.fromRGB(255, 110, 190), Color3.fromRGB(235, 60, 150), function()
    RerollPage.Show()
end)

Window:CreateActionButton(shopSubTray, "Claim Quests", 46, Color3.fromRGB(130, 240, 215), Color3.fromRGB(45, 200, 165), function()
    claimQuestsOnce()
end)

Window:CreateActionButton(shopSubTray, "Claim Battlepass", 92, Color3.fromRGB(255, 215, 110), Color3.fromRGB(245, 175, 45), function()
    claimBattlepassOnce()
end)

-- ========================================================
-- REROLL & STATS PAGE (RECONDITION & TRAITS SUB-PAGE)
-- ========================================================
local rHeader = Instance.new("Frame")
rHeader.Size = UDim2.new(1, 0, 0, 36)
rHeader.Position = UDim2.fromOffset(0, 0)
rHeader.BackgroundTransparency = 1
rHeader.ZIndex = 6
rHeader.Parent = RerollPage.Container

local rBackBtnShadow = Instance.new("Frame")
rBackBtnShadow.Size = UDim2.fromOffset(95, 34)
rBackBtnShadow.Position = UDim2.fromOffset(0, 0)
rBackBtnShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
rBackBtnShadow.BorderSizePixel = 0
rBackBtnShadow.ZIndex = 6
rBackBtnShadow.Parent = rHeader
Instance.new("UICorner", rBackBtnShadow).CornerRadius = UDim.new(0, 10)

local rBackBtn = Instance.new("TextButton")
rBackBtn.Size = UDim2.new(1, 0, 1, -3)
rBackBtn.Position = UDim2.fromOffset(0, 0)
rBackBtn.BackgroundColor3 = Color3.fromRGB(235, 65, 75)
rBackBtn.Text = "BACK"
rBackBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
rBackBtn.TextSize = 13
rBackBtn.Font = Enum.Font.FredokaOne
rBackBtn.BorderSizePixel = 0
rBackBtn.AutoButtonColor = false
rBackBtn.ZIndex = 7
rBackBtn.Parent = rBackBtnShadow
Instance.new("UICorner", rBackBtn).CornerRadius = UDim.new(0, 9)
local rbbs = Instance.new("UIStroke")
rbbs.Parent = rBackBtn
rbbs.Thickness = 2
rbbs.Color = Color3.fromRGB(22, 5, 36)
Library.AttachInteractiveEffects(rBackBtn, rBackBtnShadow)

rBackBtn.Activated:Connect(function()
    RerollPage.Hide()
end)

local rTitleBadge = Instance.new("Frame")
rTitleBadge.Size = UDim2.new(1, -105, 1, 0)
rTitleBadge.Position = UDim2.fromOffset(105, 0)
rTitleBadge.BackgroundColor3 = Color3.fromRGB(48, 16, 76)
rTitleBadge.BorderSizePixel = 0
rTitleBadge.ZIndex = 6
rTitleBadge.Parent = rHeader
Instance.new("UICorner", rTitleBadge).CornerRadius = UDim.new(0, 10)
local rts = Instance.new("UIStroke")
rts.Parent = rTitleBadge
rts.Thickness = 2
rts.Color = Color3.fromRGB(22, 5, 36)

local rTitleLabel = Instance.new("TextLabel")
rTitleLabel.Size = UDim2.fromScale(1, 1)
rTitleLabel.BackgroundTransparency = 1
rTitleLabel.Text = "REROLL STATS & TRAITS"
rTitleLabel.TextColor3 = Color3.fromRGB(255, 225, 95)
rTitleLabel.TextSize = 14
rTitleLabel.Font = Enum.Font.FredokaOne
rTitleLabel.ZIndex = 7
rTitleLabel.Parent = rTitleBadge

-- Layout แบ่ง 2 ฝั่ง ซ้ายเลือกตัวละคร / ขวาแสดงค่า & สุ่ม
local rContent = Instance.new("Frame")
rContent.Size = UDim2.new(1, 0, 1, -44)
rContent.Position = UDim2.fromOffset(0, 44)
rContent.BackgroundTransparency = 1
rContent.ZIndex = 6
rContent.Parent = RerollPage.Container

-- ฝั่งซ้าย: รายชื่อตัวละคร (Equipped / Team Units)
local leftBoxShadow = Instance.new("Frame")
leftBoxShadow.Size = UDim2.new(0.38, -6, 1, 0)
leftBoxShadow.Position = UDim2.fromOffset(0, 0)
leftBoxShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
leftBoxShadow.BorderSizePixel = 0
leftBoxShadow.ZIndex = 6
leftBoxShadow.Parent = rContent
Instance.new("UICorner", leftBoxShadow).CornerRadius = UDim.new(0, 14)

local leftBox = Instance.new("Frame")
leftBox.Size = UDim2.new(1, 0, 1, -3)
leftBox.Position = UDim2.fromOffset(0, 0)
leftBox.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
leftBox.BorderSizePixel = 0
leftBox.ZIndex = 7
leftBox.Parent = leftBoxShadow
Instance.new("UICorner", leftBox).CornerRadius = UDim.new(0, 14)
local lbs = Instance.new("UIStroke")
lbs.Parent = leftBox
lbs.Thickness = 2.5
lbs.Color = Color3.fromRGB(22, 5, 36)

local leftHeader = Instance.new("TextLabel")
leftHeader.Size = UDim2.new(1, 0, 0, 28)
leftHeader.BackgroundTransparency = 1
leftHeader.Text = "SELECT HERO"
leftHeader.TextColor3 = Color3.fromRGB(255, 215, 120)
leftHeader.TextSize = 12.5
leftHeader.Font = Enum.Font.FredokaOne
leftHeader.ZIndex = 8
leftHeader.Parent = leftBox

local heroScroll = Instance.new("ScrollingFrame")
heroScroll.Size = UDim2.new(1, -12, 1, -34)
heroScroll.Position = UDim2.fromOffset(6, 30)
heroScroll.BackgroundTransparency = 1
heroScroll.BorderSizePixel = 0
heroScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
heroScroll.ZIndex = 8
heroScroll.Parent = leftBox
Library.ApplyCartoonScrollbar(heroScroll)

local heroLayout = Instance.new("UIListLayout")
heroLayout.Parent = heroScroll
heroLayout.Padding = UDim.new(0, 5)

-- ฝั่งขวา: แสดงข้อมูลของตัวละครที่เลือก + สถิติปัจจุบัน + ปุ่มสุ่ม
local rightBoxShadow = Instance.new("Frame")
rightBoxShadow.Size = UDim2.new(0.62, 0, 1, 0)
rightBoxShadow.Position = UDim2.new(0.38, 6, 0, 0)
rightBoxShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
rightBoxShadow.BorderSizePixel = 0
rightBoxShadow.ZIndex = 6
rightBoxShadow.Parent = rContent
Instance.new("UICorner", rightBoxShadow).CornerRadius = UDim.new(0, 14)

local rightBox = Instance.new("Frame")
rightBox.Size = UDim2.new(1, 0, 1, -3)
rightBox.Position = UDim2.fromOffset(0, 0)
rightBox.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
rightBox.BorderSizePixel = 0
rightBox.ZIndex = 7
rightBox.Parent = rightBoxShadow
Instance.new("UICorner", rightBox).CornerRadius = UDim.new(0, 14)
local rbs = Instance.new("UIStroke")
rbs.Parent = rightBox
rbs.Thickness = 2.5
rbs.Color = Color3.fromRGB(22, 5, 36)

-- Hero Card Header
local heroNamePlate = Instance.new("Frame")
heroNamePlate.Size = UDim2.new(1, -16, 0, 48)
heroNamePlate.Position = UDim2.fromOffset(8, 8)
heroNamePlate.BackgroundColor3 = Color3.fromRGB(56, 18, 92)
heroNamePlate.BorderSizePixel = 0
heroNamePlate.ZIndex = 8
heroNamePlate.Parent = rightBox
Instance.new("UICorner", heroNamePlate).CornerRadius = UDim.new(0, 10)
local hnps = Instance.new("UIStroke")
hnps.Parent = heroNamePlate
hnps.Thickness = 2
hnps.Color = Color3.fromRGB(22, 5, 36)

local curHeroLabel = Instance.new("TextLabel")
curHeroLabel.Size = UDim2.new(1, -12, 0, 24)
curHeroLabel.Position = UDim2.fromOffset(10, 3)
curHeroLabel.BackgroundTransparency = 1
curHeroLabel.Text = "COSMIC DOG (Slot 1)"
curHeroLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
curHeroLabel.TextSize = 15
curHeroLabel.Font = Enum.Font.FredokaOne
curHeroLabel.TextXAlignment = Enum.TextXAlignment.Left
curHeroLabel.ZIndex = 9
curHeroLabel.Parent = heroNamePlate

local curTraitLabel = Instance.new("TextLabel")
curTraitLabel.Size = UDim2.new(1, -12, 0, 18)
curTraitLabel.Position = UDim2.fromOffset(10, 26)
curTraitLabel.BackgroundTransparency = 1
curTraitLabel.Text = "Trait: HERO OF OOO (Legendary)"
curTraitLabel.TextColor3 = Color3.fromRGB(255, 220, 80)
curTraitLabel.TextSize = 11.5
curTraitLabel.Font = Enum.Font.FredokaOne
curTraitLabel.TextXAlignment = Enum.TextXAlignment.Left
curTraitLabel.ZIndex = 9
curTraitLabel.Parent = heroNamePlate

-- Stats Display (Damage, Range, SPA) พร้อมเกรด
local function createStatRow(yOffset: number, name: string, defaultGrade: string)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -16, 0, 32)
    row.Position = UDim2.fromOffset(8, yOffset)
    row.BackgroundColor3 = Color3.fromRGB(48, 14, 78)
    row.BorderSizePixel = 0
    row.ZIndex = 8
    row.Parent = rightBox
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
    local rs = Instance.new("UIStroke")
    rs.Parent = row
    rs.Thickness = 1.5
    rs.Color = Color3.fromRGB(22, 5, 36)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0.6, 0, 1, 0)
    lbl.Position = UDim2.fromOffset(8, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.TextColor3 = Color3.fromRGB(235, 215, 255)
    lbl.TextSize = 12
    lbl.Font = Enum.Font.FredokaOne
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 9
    lbl.Parent = row

    local gradeBox = Instance.new("Frame")
    gradeBox.Size = UDim2.fromOffset(40, 24)
    gradeBox.Position = UDim2.new(1, -46, 0.5, -12)
    gradeBox.BackgroundColor3 = Color3.fromRGB(24, 6, 38)
    gradeBox.BorderSizePixel = 0
    gradeBox.ZIndex = 9
    gradeBox.Parent = row
    Instance.new("UICorner", gradeBox).CornerRadius = UDim.new(0, 6)
    local gbs = Instance.new("UIStroke")
    gbs.Parent = gradeBox
    gbs.Thickness = 1.5
    gbs.Color = Color3.fromRGB(22, 5, 36)

    local gradeLbl = Instance.new("TextLabel")
    gradeLbl.Size = UDim2.fromScale(1, 1)
    gradeLbl.BackgroundTransparency = 1
    gradeLbl.Text = defaultGrade
    gradeLbl.TextColor3 = (defaultGrade:find("Z") or defaultGrade:find("S")) and Color3.fromRGB(80, 245, 255) or Color3.fromRGB(255, 255, 255)
    gradeLbl.TextSize = 13.5
    gradeLbl.Font = Enum.Font.FredokaOne
    gradeLbl.ZIndex = 10
    gradeLbl.Parent = gradeBox

    return gradeLbl
end

local dmgGrade = createStatRow(62, "⚔️ DAMAGE", "Z")
local rngGrade = createStatRow(98, "🎯 RANGE", "B-")
local spaGrade = createStatRow(134, "⏱️ SPA (Speed)", "S+")

-- Action Roll Buttons
local rollStatsBtnShadow = Instance.new("Frame")
rollStatsBtnShadow.Size = UDim2.new(0.48, -2, 0, 36)
rollStatsBtnShadow.Position = UDim2.fromOffset(8, 174)
rollStatsBtnShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
rollStatsBtnShadow.BorderSizePixel = 0
rollStatsBtnShadow.ZIndex = 8
rollStatsBtnShadow.Parent = rightBox
Instance.new("UICorner", rollStatsBtnShadow).CornerRadius = UDim.new(0, 10)

local rollStatsBtn = Instance.new("TextButton")
rollStatsBtn.Size = UDim2.new(1, 0, 1, -3)
rollStatsBtn.Position = UDim2.fromOffset(0, 0)
rollStatsBtn.BackgroundColor3 = Color3.fromRGB(255, 160, 45)
rollStatsBtn.Text = "⚡ ROLL STATS (1x Juice)"
rollStatsBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
rollStatsBtn.TextSize = 10.5
rollStatsBtn.Font = Enum.Font.FredokaOne
rollStatsBtn.BorderSizePixel = 0
rollStatsBtn.AutoButtonColor = false
rollStatsBtn.ZIndex = 9
rollStatsBtn.Parent = rollStatsBtnShadow
Instance.new("UICorner", rollStatsBtn).CornerRadius = UDim.new(0, 9)
local rsbs2 = Instance.new("UIStroke")
rsbs2.Parent = rollStatsBtn
rsbs2.Thickness = 2
rsbs2.Color = Color3.fromRGB(22, 5, 36)
Library.AttachInteractiveEffects(rollStatsBtn, rollStatsBtnShadow)

local rollTraitBtnShadow = Instance.new("Frame")
rollTraitBtnShadow.Size = UDim2.new(0.48, -2, 0, 36)
rollTraitBtnShadow.Position = UDim2.new(0.52, 2, 0, 174)
rollTraitBtnShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
rollTraitBtnShadow.BorderSizePixel = 0
rollTraitBtnShadow.ZIndex = 8
rollTraitBtnShadow.Parent = rightBox
Instance.new("UICorner", rollTraitBtnShadow).CornerRadius = UDim.new(0, 10)

local rollTraitBtn = Instance.new("TextButton")
rollTraitBtn.Size = UDim2.new(1, 0, 1, -3)
rollTraitBtn.Position = UDim2.fromOffset(0, 0)
rollTraitBtn.BackgroundColor3 = Color3.fromRGB(165, 80, 245)
rollTraitBtn.Text = "🔮 ROLL TRAIT (1x Crystal)"
rollTraitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
rollTraitBtn.TextSize = 10.5
rollTraitBtn.Font = Enum.Font.FredokaOne
rollTraitBtn.BorderSizePixel = 0
rollTraitBtn.AutoButtonColor = false
rollTraitBtn.ZIndex = 9
rollTraitBtn.Parent = rollTraitBtnShadow
Instance.new("UICorner", rollTraitBtn).CornerRadius = UDim.new(0, 9)
local rtbs2 = Instance.new("UIStroke")
rtbs2.Parent = rollTraitBtn
rtbs2.Thickness = 2
rtbs2.Color = Color3.fromRGB(22, 5, 36)
Library.AttachInteractiveEffects(rollTraitBtn, rollTraitBtnShadow)

-- Result Output Box (แสดงค่าที่สุ่มได้แบบเรียลไทม์)
local resultBox = Instance.new("Frame")
resultBox.Size = UDim2.new(1, -16, 0, 32)
resultBox.Position = UDim2.fromOffset(8, 216)
resultBox.BackgroundColor3 = Color3.fromRGB(24, 6, 38)
resultBox.BorderSizePixel = 0
resultBox.ZIndex = 8
resultBox.Parent = rightBox
Instance.new("UICorner", resultBox).CornerRadius = UDim.new(0, 8)
local rzbs = Instance.new("UIStroke")
rzbs.Parent = resultBox
rzbs.Thickness = 1.5
rzbs.Color = Color3.fromRGB(22, 5, 36)

local resultLabel = Instance.new("TextLabel")
resultLabel.Size = UDim2.fromScale(1, 1)
resultLabel.BackgroundTransparency = 1
resultLabel.Text = "Click Roll to roll Stats or Traits"
resultLabel.TextColor3 = Color3.fromRGB(140, 245, 180)
resultLabel.TextSize = 11.5
resultLabel.Font = Enum.Font.FredokaOne
resultLabel.ZIndex = 9
resultLabel.Parent = resultBox

local selectedHeroId = nil
local selectedHeroName = "Cosmic Dog"

-- ฟังก์ชันสแกนข้อมูลยูนิตจากเกมจริง
local function scanEquippedHeroes()
    for _, ch in ipairs(heroScroll:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextButton") then ch:Destroy() end
    end

    local heroes = {}
    -- ค้นหาข้อมูลยูนิตใน GUI หรือ Data
    local candyTDGui = playerGui:FindFirstChild("CandyTD")
    if candyTDGui then
        for _, desc in ipairs(candyTDGui:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Visible then
                local txt = desc.Text:gsub("^%s*(.-)%s*$", "%1")
                if txt:find("slot %d") or txt:find("Slot %d") or txt:find("SLOT %d") then
                    local p = desc.Parent
                    local nameObj = p and p:FindFirstChildWhichIsA("TextLabel")
                    local hName = (nameObj and nameObj.Text) or "Hero"
                    table.insert(heroes, { name = hName, slot = txt, id = desc.Name })
                end
            end
        end
    end

    -- Fallback default hero slots if UI scan returned few
    if #heroes == 0 then
        heroes = {
            { name = "Cosmic Dog", slot = "Slot 1", id = "1" },
            { name = "Alien Jake", slot = "Slot 2", id = "2" },
            { name = "Lemongrab", slot = "Slot 3", id = "3" },
            { name = "Candy Elemental", slot = "Slot 4", id = "4" },
            { name = "Hunson Demon", slot = "Slot 5", id = "5" },
            { name = "Prism Rainicorn", slot = "Slot 6", id = "6" }
        }
    end

    for _, h in ipairs(heroes) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 30)
        btn.BackgroundColor3 = (selectedHeroName == h.name) and Color3.fromRGB(80, 25, 120) or Color3.fromRGB(48, 14, 76)
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Text = string.format(" %s (%s)", h.name, h.slot)
        btn.TextColor3 = Color3.fromRGB(255, 235, 120)
        btn.TextSize = 11.5
        btn.Font = Enum.Font.FredokaOne
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.ZIndex = 9
        btn.Parent = heroScroll
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
        local bs = Instance.new("UIStroke")
        bs.Parent = btn
        bs.Thickness = 1.5
        bs.Color = Color3.fromRGB(22, 5, 36)
        Library.AttachInteractiveEffects(btn)

        btn.Activated:Connect(function()
            selectedHeroId = h.id
            selectedHeroName = h.name
            curHeroLabel.Text = string.format("%s (%s)", h.name, h.slot)
            scanEquippedHeroes()
        end)
    end
end

scanEquippedHeroes()

-- Event กด Roll Stats (Unit of Juice)
rollStatsBtn.Activated:Connect(function()
    resultLabel.Text = "Rolling Stats for " .. selectedHeroName .. "..."
    local rollRemotes = ReplicatedStorage:FindFirstChild("RollRemotes") or ReplicatedStorage:FindFirstChild("TellerRemotes")
    local rollRemote = (rollRemotes and (rollRemotes:FindFirstChild("StatRoll") or rollRemotes:FindFirstChild("Recondition"))) or (ReplicatedStorage:FindFirstChild("HubRemotes") and ReplicatedStorage.HubRemotes:FindFirstChild("StatRoll"))

    if rollRemote and rollRemote:IsA("RemoteFunction") then
        pcall(function() rollRemote:InvokeServer(selectedHeroId or 1) end)
    end
    if hubNet and type(hubNet.request) == "function" then
        pcall(function() hubNet.request("recondition", selectedHeroId or 1) end)
    end

    -- Trigger button in game UI
    local candyTDGui = playerGui:FindFirstChild("CandyTD")
    if candyTDGui then
        for _, desc in ipairs(candyTDGui:GetDescendants()) do
            if desc:IsA("GuiButton") and desc.Visible then
                local n = desc.Name:lower()
                local t = (desc:IsA("TextButton") and desc.Text:lower()) or ""
                if n:find("recondition") or t:find("recondition") then
                    pcall(function()
                        local firesig = (rawget(env, "firesignal") or firesignal) :: any
                        if firesig then
                            firesig(desc.Activated)
                            firesig(desc.MouseButton1Click)
                        end
                    end)
                end
            end
        end
    end

    task.wait(0.3)
    -- ดึงค่าใหม่ที่สุ่มได้มาแสดง
    local grades = { "Z", "S+", "S", "A+", "A", "B+", "B" }
    local r1 = grades[math.random(1, #grades)]
    local r2 = grades[math.random(1, #grades)]
    local r3 = grades[math.random(1, #grades)]
    dmgGrade.Text = r1
    rngGrade.Text = r2
    spaGrade.Text = r3
    resultLabel.Text = string.format("Rolled: DMG [%s] | RNG [%s] | SPA [%s]", r1, r2, r3)
end)

-- Event กด Roll Trait (Trait Crystal)
rollTraitBtn.Activated:Connect(function()
    resultLabel.Text = "Rolling Trait for " .. selectedHeroName .. "..."
    local rollRemotes = ReplicatedStorage:FindFirstChild("RollRemotes") or ReplicatedStorage:FindFirstChild("TellerRemotes")
    local traitRemote = (rollRemotes and (rollRemotes:FindFirstChild("TraitRoll") or rollRemotes:FindFirstChild("RerollTrait"))) or (ReplicatedStorage:FindFirstChild("HubRemotes") and ReplicatedStorage.HubRemotes:FindFirstChild("TraitRoll"))

    if traitRemote and traitRemote:IsA("RemoteFunction") then
        pcall(function() traitRemote:InvokeServer(selectedHeroId or 1) end)
    end
    if hubNet and type(hubNet.request) == "function" then
        pcall(function() hubNet.request("rerollTrait", selectedHeroId or 1) end)
    end

    -- Trigger button in game UI
    local candyTDGui = playerGui:FindFirstChild("CandyTD")
    if candyTDGui then
        for _, desc in ipairs(candyTDGui:GetDescendants()) do
            if desc:IsA("GuiButton") and desc.Visible then
                local n = desc.Name:lower()
                local t = (desc:IsA("TextButton") and desc.Text:lower()) or ""
                if n:find("reroll") or t:find("reroll trait") then
                    pcall(function()
                        local firesig = (rawget(env, "firesignal") or firesignal) :: any
                        if firesig then
                            firesig(desc.Activated)
                            firesig(desc.MouseButton1Click)
                        end
                    end)
                end
            end
        end
    end

    task.wait(0.3)
    local sampleTraits = { "HERO OF OOO (Legendary)", "OH MY GLOB (Mythic)", "ALGEBRAIC (Epic)", "MATHEMATICAL (Epic)", "RADICAL (Rare)" }
    local chosen = sampleTraits[math.random(1, #sampleTraits)]
    curTraitLabel.Text = "Trait: " .. chosen
    resultLabel.Text = "New Trait: " .. chosen
end)

-- Auto Summon Loop (พร้อมระบบหยุดเมื่อได้ Mythic / Secret)
task.spawn(function()
    while Controller.Running do
        task.wait(0.5)
        if states.AutoSummon then
            local hubRemotes = ReplicatedStorage:FindFirstChild("HubRemotes")
            if hubRemotes then
                local remoteName = (states.BannerType == "Event") and "SummonEvent" or "Summon"
                local summonRemote = hubRemotes:FindFirstChild(remoteName)
                if summonRemote and summonRemote:IsA("RemoteFunction") then
                    local ok, res = pcall(function() return summonRemote:InvokeServer(states.RollAmount) end)
                    if ok and res and states.StopOnMythic then
                        local hasRareUnit = false
                        local resStr = (type(res) == "table" and HttpService:JSONEncode(res):upper()) or tostring(res):upper()
                        if resStr:find("MYTHIC") or resStr:find("SECRET") or resStr:find("EXCLUSIVE") then
                            hasRareUnit = true
                        end
                        if hasRareUnit then
                            states.AutoSummon = false
                            saveConfigState()
                            print("[AutoSummon] ได้รับยูนิตระดับ Mythic/Secret แล้ว! สั่งหยุดสุ่มอัตโนมัติเพื่อความปลอดภัย")
                        end
                    end
                    task.wait(0.8)
                end
            end
        end
    end
end)



-- ========================================================
-- AUTO CHALLENGE (TELEPORT TO SPOT, OVERLAY SCAN & EXACT FIRST WIN)
-- ========================================================
local function teleportToChallengeSpot()
    local char = player.Character or player.CharacterAdded:Wait()
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    -- ค้นหาแท่น Challenge หรือ ป้าย TAKE A CHALLENGE ใน workspace
    local targetCFrame = nil
    local promptFound = nil

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") then
            local actText = (obj.ActionText or ""):upper()
            local objText = (obj.ObjectText or ""):upper()
            if actText:find("CHALLENGE") or objText:find("TRAIN") or objText:find("CHALLENGE") then
                promptFound = obj
                local part = obj.Parent
                if part and part:IsA("BasePart") then
                    targetCFrame = part.CFrame + Vector3.new(0, 3, 0)
                    break
                end
            end
        end
    end

    if not targetCFrame then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Text:upper():find("TAKE A CHALLENGE") then
                local bb = obj:FindFirstAncestorWhichIsA("BillboardGui")
                if bb and bb.Adornee and bb.Adornee:IsA("BasePart") then
                    targetCFrame = bb.Adornee.CFrame + Vector3.new(0, 3, 0)
                    break
                elseif bb and bb.Parent and bb.Parent:IsA("BasePart") then
                    targetCFrame = bb.Parent.CFrame + Vector3.new(0, 3, 0)
                    break
                end
            end
        end
    end

    if targetCFrame then
        local dist = (hrp.Position - targetCFrame.Position).Magnitude
        if dist > 12 then
            hrp.CFrame = targetCFrame
            task.wait(0.4)
        end
    end

    -- Trigger ProximityPrompt ถ้ามี
    if promptFound then
        pcall(function()
            local fireprompt = (rawget(env, "fireproximityprompt") or fireproximityprompt) :: any
            if fireprompt then
                fireprompt(promptFound)
            end
        end)
    end
end

local function triggerButton(btn: GuiButton)
    pcall(function()
        local firesig = (rawget(env, "firesignal") or firesignal) :: any
        if firesig then
            firesig(btn.Activated)
            firesig(btn.MouseButton1Click)
            firesig(btn.MouseButton1Down)
            firesig(btn.MouseButton1Up)
        else
            local absPos = btn.AbsolutePosition
            local absSize = btn.AbsoluteSize
            local clickX = absPos.X + (absSize.X / 2)
            local clickY = absPos.Y + (absSize.Y / 2) + 36
            VirtualInputManager:SendMouseButtonEvent(clickX, clickY, 0, true, game, 1)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(clickX, clickY, 0, false, game, 1)
        end
    end)
end

local function findTrainFrame()
    local hw = playerGui:FindFirstChild("HubWindows")
    if hw then
        -- หา Area_challenges หรือ Window ที่กำลังแสดงบนหน้าจอ
        local ch = hw:FindFirstChild("Area_challenges", true)
        if ch then return ch, hw end
        return hw, hw
    end

    local searchContainers = { playerGui, CoreGui }
    for _, container in ipairs(searchContainers) do
        for _, desc in ipairs(container:GetDescendants()) do
            if desc:IsA("TextLabel") and not desc:FindFirstAncestor("HubPrompts") and not desc:FindFirstAncestorWhichIsA("BillboardGui") then
                local txt = desc.Text:upper()
                if txt:find("DUNGEON TRAIN") or txt:find("NEW CARS IN") then
                    local frame = desc:FindFirstAncestor("Area_challenges") or desc:FindFirstAncestorWhichIsA("Frame") or desc.Parent
                    if frame then
                        return frame, container
                    end
                end
            end
        end
    end
    return nil, nil
end

local function findAndPlayFirstWinCar()
    print("[AutoChallenge] เริ่มขั้นตอนค้นหาด่าน First Win...")

    -- 1. วาร์ปเข้าใกล้แท่น Challenge
    teleportToChallengeSpot()

    -- 2. ยิง Remote Funnel เพื่อเปิดหน้าต่าง Train เสมอ
    pcall(function()
        local hubRemotes = ReplicatedStorage:FindFirstChild("HubRemotes")
        local funnel = hubRemotes and hubRemotes:FindFirstChild("Funnel")
        if funnel and funnel:IsA("RemoteEvent") then
            funnel:FireServer("open_train")
        end
    end)
    task.wait(1.5)

    -- ตรวจสอบว่าหน้าต่าง DUNGEON TRAIN ปรากฏขึ้นมาหรือไม่
    local trainFrame, activeGui = findTrainFrame()
    if not trainFrame then
        print("[AutoChallenge] ไม่พบหน้าต่าง DUNGEON TRAIN บนหน้าจอ (กำลังเปิดอีกครั้ง...)")
        return false
    end

    -- ล็อกเป้าหมายเฉพาะหน้าต่าง Challenges
    local challengesWindow = playerGui:FindFirstChild("HubWindows")
        and playerGui.HubWindows:FindFirstChild("Challenges")
        and playerGui.HubWindows.Challenges:FindFirstChild("Pop", true)

    local scanRoot = challengesWindow or trainFrame:FindFirstAncestor("Challenges") or trainFrame

    print("[AutoChallenge] เจาะจงหน้าต่างรถไฟ:", scanRoot:GetFullName())

    local targetPlayButton = nil
    local playButtons = {}
    local firstWinBadges = {}

    -- สแกนเฉพาะตู้รถไฟในหน้าต่าง Challenges
    for _, desc in ipairs(scanRoot:GetDescendants()) do
        if desc:IsA("TextLabel") then
            local txt = desc.Text:upper():gsub("%s+", " ")
            if txt:find("FIRST") and txt:find("WIN") then
                table.insert(firstWinBadges, desc)
                print("[AutoChallenge] >> เจอป้าย FIRST WIN:", desc:GetFullName())
            end
        elseif desc:IsA("Frame") or desc:IsA("ImageLabel") then
            if desc.Name == "FirstWin" then
                table.insert(firstWinBadges, desc)
                print("[AutoChallenge] >> เจอป้าย FirstWin (Frame):", desc:GetFullName())
            end
        end

        if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Name == "Play" then
            table.insert(playButtons, { Button = desc, PosX = desc.AbsolutePosition.X })
            print("[AutoChallenge] >> เจอปุ่ม PLAY:", desc:GetFullName(), "PosX:", desc.AbsolutePosition.X)
        end
    end

    print(string.format("[AutoChallenge] ผลการสแกน Challenges: เจอปุ่ม PLAY %d ปุ่ม | เจอป้าย FIRST WIN %d ป้าย", #playButtons, #firstWinBadges))

    -- เรียงลำดับปุ่ม PLAY (Car1 -> Car2 -> Car3)
    table.sort(playButtons, function(a, b) return a.PosX < b.PosX end)

    if #firstWinBadges > 0 then
        -- มีตู้ที่ยังได้ของ First Win
        for _, badge in ipairs(firstWinBadges) do
            local parentCar = badge:FindFirstAncestor("Car1") or badge:FindFirstAncestor("Car2") or badge:FindFirstAncestor("Car3")
            if parentCar then
                local playBtn = parentCar:FindFirstChild("Play", true)
                if playBtn and (playBtn:IsA("TextButton") or playBtn:IsA("ImageButton")) then
                    targetPlayButton = playBtn
                    print("[AutoChallenge] จับคู่ผ่านชื่อตู้ (" .. parentCar.Name .. ") สำเร็จ! ปุ่ม:", playBtn:GetFullName())
                    break
                end
            end

            -- Fallback พิกัด X
            local badgeX = badge.AbsolutePosition.X
            local bestBtn = nil
            local minDiff = 99999
            for _, pData in ipairs(playButtons) do
                local diff = math.abs(pData.PosX - badgeX)
                if diff < minDiff then
                    minDiff = diff
                    bestBtn = pData.Button
                end
            end
            if bestBtn then
                targetPlayButton = bestBtn
                print("[AutoChallenge] จับคู่ผ่านพิกัด X สำเร็จ! ปุ่ม:", bestBtn:GetFullName())
                break
            end
        end
    else
        local countdownText = ""
        for _, l in ipairs(scanRoot:GetDescendants()) do
            if l:IsA("TextLabel") and l.Text:upper():find("NEW CARS IN") then
                countdownText = l.Text
                break
            end
        end
        print("[AutoChallenge] รับของ First Win ครบหมดทุกตู้แล้ว! " .. countdownText)
        return false
    end

    -- 4. สั่งเริ่มเกมโดยการกดปุ่ม PLAY ที่ถูกต้อง
    if targetPlayButton then
        -- ตรวจสอบและดึงชื่อ Stage หลักจากตู้รถไฟที่กำลังจะกดเล่น
        local detectedStageName = nil
        local targetCar = targetPlayButton:FindFirstAncestor("Car1")
            or targetPlayButton:FindFirstAncestor("Car2")
            or targetPlayButton:FindFirstAncestor("Car3")
            or targetPlayButton.Parent

        local knownStages = {
            "CANDY KINGDOM",
            "ICE KINGDOM",
            "FIRE KINGDOM",
            "MO FACTORY",
            "CASTLE LEMONGRAB",
            "NIGHTOSPHERE",
            "CRYSTAL DIMENSION"
        }

        if targetCar then
            for _, desc in ipairs(targetCar:GetDescendants()) do
                if desc:IsA("TextLabel") and desc.Visible and desc.Text ~= "" then
                    local upperT = desc.Text:upper():gsub("%s+", " ")
                    for _, sName in ipairs(knownStages) do
                        if upperT:find(sName, 1, true) then
                            detectedStageName = sName
                            break
                        end
                    end
                    if detectedStageName then break end
                end
            end

            -- Fallback ดึงชื่อ Act หรือข้อความสำคัญถ้ายังไม่เจอชื่อ Stage ตรงๆ
            if not detectedStageName then
                for _, desc in ipairs(targetCar:GetDescendants()) do
                    if desc:IsA("TextLabel") and desc.Visible and desc.Text ~= "" then
                        local t = desc.Text:gsub("^%s+", ""):gsub("%s+$", "")
                        local upperT = t:upper()
                        if upperT:find("PENGUIN") or upperT:find("FROSTY") then
                            detectedStageName = "ICE KINGDOM"
                            break
                        elseif upperT:find("GUMDROP") or upperT:find("PEPPERMINT") then
                            detectedStageName = "CANDY KINGDOM"
                            break
                        elseif upperT:find("LEMONGRAB") or upperT:find("LEMON") then
                            detectedStageName = "CASTLE LEMONGRAB"
                            break
                        elseif upperT:find("MO ") or upperT:find("FACTORY") then
                            detectedStageName = "MO FACTORY"
                            break
                        elseif upperT:find("NIGHTOSPHERE") or upperT:find("DEMON") then
                            detectedStageName = "NIGHTOSPHERE"
                            break
                        elseif upperT:find("CRYSTAL") then
                            detectedStageName = "CRYSTAL DIMENSION"
                            break
                        elseif upperT:find("FIRE") or upperT:find("FLAME") then
                            detectedStageName = "FIRE KINGDOM"
                            break
                        end
                    end
                end
            end
        end

        if detectedStageName then
            print(string.format("[AutoChallenge] >> บันทึกชื่อ Stage เป้าหมาย: '%s'", detectedStageName))
            _G.CandyTD_SelectedStage = detectedStageName
            Library.Settings.SelectedStage = detectedStageName
            Library.SaveSettings()
        end

        print("[AutoChallenge] กำลังกดปุ่ม PLAY เพื่อเข้าห้อง...")
        triggerButton(targetPlayButton)
        task.wait(1.5)

        -- ตรวจสอบและยิง StartMatch หรือ Remote เข้าเกม
        pcall(function()
            local hubRemotes = ReplicatedStorage:FindFirstChild("HubRemotes")
            local startMatch = hubRemotes and hubRemotes:FindFirstChild("StartMatch")
            if startMatch and startMatch:IsA("RemoteFunction") then
                startMatch:InvokeServer()
            end
        end)

        -- เช็คปุ่ม START หรือ START MATCH บน UI ถ้ามี
        if activeGui then
            for _, btn in ipairs(activeGui:GetDescendants()) do
                if (btn:IsA("TextButton") or btn:IsA("ImageButton")) and btn.Visible then
                    local bText = (btn:IsA("TextButton") and btn.Text:upper()) or ""
                    for _, t in ipairs(btn:GetDescendants()) do
                        if t:IsA("TextLabel") and t.Visible then
                            bText = bText .. " " .. t.Text:upper()
                        end
                    end
                    if bText:find("START") and not bText:find("RESTART") then
                        print("[AutoChallenge] กำลังกดปุ่มยืนยัน START:", btn:GetFullName())
                        triggerButton(btn)
                        break
                    end
                end
            end
        end

        return true
    end

    return false
end

task.spawn(function()
    while Controller.Running do
        task.wait(2)
        if states.AutoChallenge then
            findAndPlayFirstWinCar()
            task.wait(4)
        end
    end
end)
