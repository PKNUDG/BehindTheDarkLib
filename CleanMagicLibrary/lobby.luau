-- ========================================================
-- CLEAN THE MAGIC LIBRARY : LOBBY AUTOMATION
-- Auto Roll + Instant Roll (No Animation) + Bulk x10 + Target Stop Selection
-- Categories: Classes, Familiars (Skins), Wands, Spellbooks
-- Powered by BehindTheDarkLib & Zap Network Protocol
-- ========================================================
repeat task.wait() until game:IsLoaded()

-- --------------------------------------------------------
-- 0. CLEANUP OLD INSTANCE & GUIS
-- --------------------------------------------------------
local GUI_NAME = "CleanMagic_Lobby_Hub"
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local currentToken = tick()
_G.CleanMagicLobby_CurrentToken = currentToken

if _G.CleanMagicLobby_RunningInstance then
    pcall(function()
        _G.CleanMagicLobby_RunningInstance.Running = false
        if _G.CleanMagicLobby_RunningInstance.Cleanup then
            _G.CleanMagicLobby_RunningInstance.Cleanup()
        end
    end)
end

pcall(function()
    for _, g in ipairs(CoreGui:GetChildren()) do
        if g.Name == GUI_NAME or g.Name:find("CleanMagic_Lobby") then
            g:Destroy()
        end
    end
    local pGui = player:FindFirstChild("PlayerGui")
    if pGui then
        for _, g in ipairs(pGui:GetChildren()) do
            if g.Name == GUI_NAME or g.Name:find("CleanMagic_Lobby") then
                g:Destroy()
            end
        end
    end
end)

local ScriptInstance = {
    Running = true,
    Token = currentToken
}
_G.CleanMagicLobby_RunningInstance = ScriptInstance

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

-- --------------------------------------------------------
-- 1. LOAD BEHIND THE DARK UI LIBRARY
-- --------------------------------------------------------
local libUrl = "https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()
local libRaw = game:HttpGet(libUrl)
local libChunk, libErr = loadstring(libRaw)
if not libChunk then
    error("[BehindTheDark] Failed to load library: " .. tostring(libErr))
end
local Library = libChunk()

-- --------------------------------------------------------
-- 2. GAME SERVICES & CONFIG MODULES
-- --------------------------------------------------------
local Network = nil
local Profile = nil
local ClassesCfg = nil
local WandsCfg = nil
local SkinsCfg = nil
local SpellbooksCfg = nil

pcall(function()
    Network = require(ReplicatedStorage:WaitForChild("Network"))
    Profile = require(ReplicatedStorage:WaitForChild("_Shared"):WaitForChild("States"):WaitForChild("Profile"))
    local cfg = ReplicatedStorage:WaitForChild("_Shared"):WaitForChild("Config")
    ClassesCfg = require(cfg:WaitForChild("Classes"))
    WandsCfg = require(cfg:WaitForChild("Wands"))
    SkinsCfg = require(cfg:WaitForChild("Skins"))
    SpellbooksCfg = require(cfg:WaitForChild("Spellbooks"))
end)

-- --------------------------------------------------------
-- 3. SETTINGS & CONFIG PERSISTENCE
-- --------------------------------------------------------
local SETTINGS_FILE = "CleanMagic_Lobby_Settings.json"

local DefaultConfig = {
    Category = "Classes", -- "Classes" | "Familiars" | "Wands" | "Spellbooks"
    AutoRoll = false,
    BulkRoll = true,        -- true = x10, false = x1
    AutoEquipTarget = true, -- สวมใส่อัตโนมัติเมื่อสุ่มได้เป้าหมายที่เลือกไว้
    StopTargets = {
        Classes = { Chosen = true },
        Familiars = { Dragon = true },
        Wands = { Elder = true },
        Spellbooks = { Archivist = true },
    }
}

local Config = {
    Category = DefaultConfig.Category,
    AutoRoll = DefaultConfig.AutoRoll,
    BulkRoll = DefaultConfig.BulkRoll,
    AutoEquipTarget = DefaultConfig.AutoEquipTarget,
    StopTargets = {
        Classes = table.clone(DefaultConfig.StopTargets.Classes),
        Familiars = table.clone(DefaultConfig.StopTargets.Familiars),
        Wands = table.clone(DefaultConfig.StopTargets.Wands),
        Spellbooks = table.clone(DefaultConfig.StopTargets.Spellbooks),
    }
}

local configDirty = false

local function writeConfigNow()
    local wf = (type(writefile) == "function" and writefile) or nil
    if not wf then return end
    pcall(function()
        wf(SETTINGS_FILE, HttpService:JSONEncode(Config))
    end)
end

local function saveConfig()
    configDirty = true
end

local function loadConfig()
    local rf = (type(readfile) == "function" and readfile) or nil
    local isf = (type(isfile) == "function" and isfile) or nil
    if rf and isf and isf(SETTINGS_FILE) then
        local ok, raw = pcall(rf, SETTINGS_FILE)
        if ok and raw and raw ~= "" then
            local ok2, parsed = pcall(function() return HttpService:JSONDecode(raw) end)
            if ok2 and type(parsed) == "table" then
                if type(parsed.Category) == "string" then Config.Category = parsed.Category end
                if type(parsed.BulkRoll) == "boolean" then Config.BulkRoll = parsed.BulkRoll end
                if type(parsed.AutoEquipTarget) == "boolean" then Config.AutoEquipTarget = parsed.AutoEquipTarget end
                if type(parsed.StopTargets) == "table" then
                    for cat, map in pairs(parsed.StopTargets) do
                        if type(map) == "table" then
                            Config.StopTargets[cat] = map
                        end
                    end
                end
            end
        end
    end
end

loadConfig()
-- ไม่ให้ AutoRoll ติดค้างตอนเปิดสคริปต์ใหม่
Config.AutoRoll = false

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagicLobby_CurrentToken == currentToken do
        task.wait(0.5)
        if configDirty then
            configDirty = false
            writeConfigNow()
        end
    end
    if configDirty then
        configDirty = false
        writeConfigNow()
    end
end)

-- --------------------------------------------------------
-- 4. ROLL CATEGORY DEFINITIONS & HELPERS
-- --------------------------------------------------------
local CATEGORIES = { "Classes", "Familiars", "Wands", "Spellbooks" }

local CATEGORY_META = {
    Classes = {
        label = "Classes",
        cfg = ClassesCfg,
        rollRemote = function() return Network and Network.rollClass end,
        equipRemote = function() return Network and Network.equipClass end,
        resultField = "class",
        ownedField = "Classes",
        defaultCost = 100,
    },
    Familiars = {
        label = "Familiars (Owls)",
        cfg = SkinsCfg,
        rollRemote = function() return Network and Network.rollSkin end,
        equipRemote = function() return Network and Network.equipSkin end,
        resultField = "skin",
        ownedField = "Skins",
        defaultCost = 200,
    },
    Wands = {
        label = "Wands",
        cfg = WandsCfg,
        rollRemote = function() return Network and Network.rollWand end,
        equipRemote = function() return Network and Network.equipWand end,
        resultField = "wand",
        ownedField = "Wands",
        defaultCost = 300,
    },
    Spellbooks = {
        label = "Spellbooks",
        cfg = SpellbooksCfg,
        rollRemote = function() return Network and Network.rollSpellbook end,
        equipRemote = function() return Network and Network.equipSpellbook end,
        resultField = "spellbook",
        ownedField = "Spellbooks",
        defaultCost = 250,
    },
}

if not CATEGORY_META[Config.Category] then
    Config.Category = "Classes"
end

local RARITY_COLORS = {
    Common = Color3.fromRGB(200, 200, 200),
    Uncommon = Color3.fromRGB(91, 212, 106),
    Rare = Color3.fromRGB(74, 163, 255),
    Epic = Color3.fromRGB(193, 92, 255),
    Mythic = Color3.fromRGB(255, 200, 61),
}

local function getGems(): number
    if Profile and type(Profile.Data) == "function" then
        local ok, data = pcall(Profile.Data)
        if ok and type(data) == "table" and type(data.Gems) == "number" then
            return data.Gems
        end
    end
    return 0
end

local function getOwnedMap(cat: string): { [string]: boolean }
    local meta = CATEGORY_META[cat]
    if not meta or not Profile or type(Profile.Data) ~= "function" then return {} end
    local ok, data = pcall(Profile.Data)
    if ok and type(data) == "table" and type(data[meta.ownedField]) == "table" then
        return data[meta.ownedField]
    end
    return {}
end

local function getRollableItems(cat: string): { any }
    local meta = CATEGORY_META[cat]
    if not meta or not meta.cfg or type(meta.cfg.List) ~= "table" then return {} end
    local items = {}
    for _, item in ipairs(meta.cfg.List) do
        if not item.Exclusive and (item.Chance or 0) > 0 then
            items[#items + 1] = item
        end
    end
    return items
end

local function getItemInfo(cat: string, id: string): (string, string)
    local meta = CATEGORY_META[cat]
    if meta and meta.cfg and meta.cfg.ById and meta.cfg.ById[id] then
        local info = meta.cfg.ById[id]
        return info.Name or id, info.Rarity or "Common"
    end
    return id, "Common"
end

-- ดึงรายการ ID ทั้งหมดที่สุ่มได้จากผลลัพธ์ของ Network.roll*.call(bulk)
local function extractRolledIds(cat: string, res: any): { string }
    local meta = CATEGORY_META[cat]
    local ids = {}
    if type(res) ~= "table" then return ids end

    local mainId = res[meta.resultField] or res.id
    if type(mainId) == "string" then
        ids[#ids + 1] = mainId
    end

    if type(res.rest) == "table" then
        for _, entry in ipairs(res.rest) do
            if type(entry) == "string" then
                ids[#ids + 1] = entry
            elseif type(entry) == "table" then
                local eid = entry[meta.resultField] or entry.id
                if type(eid) == "string" then
                    ids[#ids + 1] = eid
                end
            end
        end
    end
    return ids
end

-- --------------------------------------------------------
-- 5. CREATE UI WINDOW WITH BEHIND THE DARK LIB
-- --------------------------------------------------------
local Window = Library:CreateWindow({
    Title = "CLEAN THE MAGIC (LOBBY)",
    Name = GUI_NAME,
    Size = UDim2.fromOffset(660, 480),
    OnUnload = function()
        ScriptInstance.Running = false
        Config.AutoRoll = false
        configDirty = false
        writeConfigNow()
    end
})

local mainTab = Window:CreateTab("Main")
local miscTab = Window:CreateTab("Misc")

miscTab:CreateActionButton("Left", "Hide / Show (RShift)", 0, Color3.fromRGB(195, 150, 250), Color3.fromRGB(62, 22, 98), function()
    if Window.ToggleVisibility then Window:ToggleVisibility() end
end)

ScriptInstance.Cleanup = function()
    pcall(function()
        if Window.Gui then Window.Gui:Destroy() end
    end)
    configDirty = false
    writeConfigNow()
end

-- Forward declarations for UI updates
local refreshRightList: () -> ()
local updateStatusText: (string, Color3?) -> ()
local autoRollToggleObj: any = nil

-- --------------------------------------------------------
-- คอลัมน์ซ้าย: ROLL CONTROLS
-- --------------------------------------------------------
local leftCol = mainTab:GetColumn("Left")
local rightCol = mainTab:GetColumn("Right")

-- 1. Category Dropdown Selector
mainTab:CreateDropdown("Left", "Category", 0, CATEGORIES, Config.Category, 20, function(selected)
    if CATEGORY_META[selected] then
        Config.Category = selected
        saveConfig()
        refreshRightList()
        updateStatusText("Selected: " .. CATEGORY_META[selected].label, Color3.fromRGB(220, 210, 255))
    end
end)

-- 2. Toggle: Auto Roll
autoRollToggleObj = mainTab:CreateToggle("Left", "Auto Roll (Target Stop)", 48, {
    On = Color3.fromRGB(0, 230, 150),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoRoll, function(enabled)
    Config.AutoRoll = enabled
    if enabled then
        updateStatusText("Rolling " .. Config.Category .. "...", Color3.fromRGB(120, 255, 180))
    else
        updateStatusText("Idle | Gems: " .. tostring(getGems()), Color3.fromRGB(220, 210, 255))
    end
    print("[Clean Magic Lobby] Auto Roll:", enabled and "ON" or "OFF")
end)

-- 3. Toggle: Bulk x10
mainTab:CreateToggle("Left", "Bulk Roll (x10)", 94, {
    On = Color3.fromRGB(255, 175, 50),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.BulkRoll, function(enabled)
    Config.BulkRoll = enabled
    saveConfig()
end)

-- 4. Toggle: Auto Equip Target
mainTab:CreateToggle("Left", "Auto Equip Hit Target", 140, {
    On = Color3.fromRGB(80, 200, 255),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoEquipTarget, function(enabled)
    Config.AutoEquipTarget = enabled
    saveConfig()
end)

-- 5. Instant Roll (Manual 1-Click No Animation)
local instantRollInFlight = false
local performOneRoll: (boolean) -> () -- forward decl

mainTab:CreateActionButton("Left", "Instant Roll (No Anim)", 188, Color3.fromRGB(170, 50, 95), Color3.fromRGB(240, 90, 140), function()
    if instantRollInFlight then return end
    instantRollInFlight = true
    task.spawn(function()
        performOneRoll(false)
        instantRollInFlight = false
    end)
end)

-- 6. Status Box (Gems + Last Rolled)
local statusFrame = Instance.new("Frame")
statusFrame.Size = UDim2.new(1, 0, 0, 108)
statusFrame.Position = UDim2.fromOffset(0, 240)
statusFrame.BackgroundColor3 = Color3.fromRGB(32, 12, 52)
statusFrame.BorderSizePixel = 0
statusFrame.Parent = leftCol
Instance.new("UICorner", statusFrame).CornerRadius = UDim.new(0, 10)

local statusStroke = Instance.new("UIStroke")
statusStroke.Thickness = 2
statusStroke.Color = Color3.fromRGB(70, 30, 110)
statusStroke.Parent = statusFrame

local gemsLabel = Instance.new("TextLabel")
gemsLabel.Size = UDim2.new(1, -16, 0, 24)
gemsLabel.Position = UDim2.fromOffset(8, 6)
gemsLabel.BackgroundTransparency = 1
gemsLabel.Font = Enum.Font.FredokaOne
gemsLabel.TextSize = 13
gemsLabel.TextColor3 = Color3.fromRGB(110, 225, 255)
gemsLabel.TextXAlignment = Enum.TextXAlignment.Left
gemsLabel.Text = "Gems: " .. tostring(getGems())
gemsLabel.Parent = statusFrame

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -16, 0, 70)
statusLabel.Position = UDim2.fromOffset(8, 30)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.FredokaOne
statusLabel.TextSize = 12
statusLabel.TextColor3 = Color3.fromRGB(220, 210, 255)
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.TextWrapped = true
statusLabel.Text = "Ready to roll."
statusLabel.Parent = statusFrame

updateStatusText = function(msg: string, color: Color3?)
    gemsLabel.Text = "Gems: " .. tostring(getGems())
    statusLabel.Text = msg
    if color then
        statusLabel.TextColor3 = color
    end
end

-- --------------------------------------------------------
-- คอลัมน์ขวา: STOP TARGET CHECKBOXES
-- --------------------------------------------------------
local rightHeader = Instance.new("Frame")
rightHeader.Size = UDim2.new(1, 0, 0, 34)
rightHeader.Position = UDim2.fromOffset(0, 0)
rightHeader.BackgroundTransparency = 1
rightHeader.Parent = rightCol

local rightTitle = Instance.new("TextLabel")
rightTitle.Size = UDim2.new(1, -135, 1, 0)
rightTitle.BackgroundTransparency = 1
rightTitle.Font = Enum.Font.FredokaOne
rightTitle.TextSize = 13
rightTitle.TextColor3 = Color3.fromRGB(255, 225, 95)
rightTitle.TextXAlignment = Enum.TextXAlignment.Left
rightTitle.Text = "Stop Targets: " .. Config.Category
rightTitle.Parent = rightHeader

local function makeSmallBtn(text: string, xOffset: number, bg: Color3, onClick: () -> ())
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(62, 26)
    btn.Position = UDim2.new(1, xOffset, 0.5, -13)
    btn.BackgroundColor3 = bg
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.FredokaOne
    btn.TextSize = 11
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = text
    btn.Parent = rightHeader
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
    btn.Activated:Connect(onClick)
end

makeSmallBtn("Epic+", -130, Color3.fromRGB(145, 70, 220), function()
    local targets = Config.StopTargets[Config.Category]
    if not targets then
        targets = {}
        Config.StopTargets[Config.Category] = targets
    end
    table.clear(targets)
    for _, item in ipairs(getRollableItems(Config.Category)) do
        if item.Rarity == "Epic" or item.Rarity == "Mythic" then
            targets[item.Id] = true
        end
    end
    saveConfig()
    refreshRightList()
end)

makeSmallBtn("Clear", -64, Color3.fromRGB(95, 45, 70), function()
    Config.StopTargets[Config.Category] = {}
    saveConfig()
    refreshRightList()
end)

local targetScroll = Instance.new("ScrollingFrame")
targetScroll.Size = UDim2.new(1, 0, 1, -40)
targetScroll.Position = UDim2.fromOffset(0, 38)
targetScroll.BackgroundColor3 = Color3.fromRGB(28, 10, 44)
targetScroll.BorderSizePixel = 0
targetScroll.ScrollBarThickness = 5
targetScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
targetScroll.CanvasSize = UDim2.fromOffset(0, 0)
targetScroll.Parent = rightCol
Instance.new("UICorner", targetScroll).CornerRadius = UDim.new(0, 10)

local targetPadding = Instance.new("UIPadding")
targetPadding.PaddingTop = UDim.new(0, 6)
targetPadding.PaddingBottom = UDim.new(0, 6)
targetPadding.PaddingLeft = UDim.new(0, 6)
targetPadding.PaddingRight = UDim.new(0, 6)
targetPadding.Parent = targetScroll

local targetLayout = Instance.new("UIListLayout")
targetLayout.Padding = UDim.new(0, 4)
targetLayout.SortOrder = Enum.SortOrder.LayoutOrder
targetLayout.Parent = targetScroll

refreshRightList = function()
    rightTitle.Text = "Stop Targets: " .. Config.Category
    for _, child in ipairs(targetScroll:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end

    local cat = Config.Category
    Config.StopTargets[cat] = Config.StopTargets[cat] or {}
    local targets = Config.StopTargets[cat]
    local owned = getOwnedMap(cat)
    local items = getRollableItems(cat)

    for idx, item in ipairs(items) do
        local isChecked = targets[item.Id] == true
        local rarityColor = RARITY_COLORS[item.Rarity] or Color3.fromRGB(255, 255, 255)

        local row = Instance.new("TextButton")
        row.Name = "Target_" .. item.Id
        row.LayoutOrder = idx
        row.Size = UDim2.new(1, -6, 0, 32)
        row.BackgroundColor3 = Color3.fromRGB(48, 22, 74)
        row.BorderSizePixel = 0
        row.AutoButtonColor = false
        row.Text = ""
        row.Parent = targetScroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

        local box = Instance.new("Frame")
        box.Size = UDim2.fromOffset(18, 18)
        box.Position = UDim2.new(0, 8, 0.5, -9)
        box.BackgroundColor3 = isChecked and Color3.fromRGB(0, 220, 145) or Color3.fromRGB(24, 10, 38)
        box.BorderSizePixel = 0
        box.Parent = row
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)

        local checkLbl = Instance.new("TextLabel")
        checkLbl.Size = UDim2.fromScale(1, 1)
        checkLbl.BackgroundTransparency = 1
        checkLbl.Font = Enum.Font.FredokaOne
        checkLbl.TextSize = 12
        checkLbl.TextColor3 = Color3.fromRGB(16, 3, 26)
        checkLbl.Text = isChecked and "✓" or ""
        checkLbl.Parent = box

        local ownTag = owned[item.Id] and " [OWNED]" or ""
        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -96, 1, 0)
        nameLbl.Position = UDim2.fromOffset(32, 0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Font = Enum.Font.FredokaOne
        nameLbl.TextSize = 11.5
        nameLbl.TextColor3 = rarityColor
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.Text = string.format("%s (%s)%s", item.Name or item.Id, item.Rarity or "", ownTag)
        nameLbl.Parent = row

        local chanceLbl = Instance.new("TextLabel")
        chanceLbl.Size = UDim2.fromOffset(56, 32)
        chanceLbl.Position = UDim2.new(1, -62, 0, 0)
        chanceLbl.BackgroundTransparency = 1
        chanceLbl.Font = Enum.Font.FredokaOne
        chanceLbl.TextSize = 11
        chanceLbl.TextColor3 = Color3.fromRGB(210, 200, 230)
        chanceLbl.TextXAlignment = Enum.TextXAlignment.Right
        chanceLbl.Text = string.format("%.2g%%", item.Chance or 0)
        chanceLbl.Parent = row

        row.Activated:Connect(function()
            local newState = not (targets[item.Id] == true)
            targets[item.Id] = newState or nil
            box.BackgroundColor3 = newState and Color3.fromRGB(0, 220, 145) or Color3.fromRGB(24, 10, 38)
            checkLbl.Text = newState and "✓" or ""
            saveConfig()
        end)
    end
end

refreshRightList()

-- --------------------------------------------------------
-- 6. INSTANT ROLL & AUTO ROLL LOOP (Rate-Limit Safe: 4 calls / 2s)
-- --------------------------------------------------------
local ROLL_QUOTA_LIMIT = 4
local ROLL_QUOTA_WINDOW = 2.04
local rollTimes: { number } = {}
local totalRollsSession = 0

local function waitForRollQuota()
    while ScriptInstance.Running and _G.CleanMagicLobby_CurrentToken == currentToken do
        local now = os.clock()
        local cutoff = now - ROLL_QUOTA_WINDOW
        while #rollTimes > 0 and rollTimes[1] <= cutoff do
            table.remove(rollTimes, 1)
        end
        if #rollTimes < ROLL_QUOTA_LIMIT then
            rollTimes[#rollTimes + 1] = now
            return true
        end
        local waitSec = math.max(0.03, (rollTimes[1] + ROLL_QUOTA_WINDOW) - now)
        task.wait(math.min(waitSec, 0.15))
    end
    return false
end

local function stopAutoRollUI()
    Config.AutoRoll = false
    if type(autoRollToggleObj) == "function" then
        pcall(autoRollToggleObj, false)
    elseif type(autoRollToggleObj) == "table" and autoRollToggleObj.SetState then
        pcall(function()
            autoRollToggleObj.SetState(false)
        end)
    end
end

performOneRoll = function(isAuto: boolean)
    local cat = Config.Category
    local meta = CATEGORY_META[cat]
    if not meta then return end

    local remote = meta.rollRemote()
    if not remote or type(remote.call) ~= "function" then
        updateStatusText("Roll remote missing!", Color3.fromRGB(255, 95, 95))
        if isAuto then stopAutoRollUI() end
        return
    end

    if not waitForRollQuota() then return end

    local ok, res = pcall(function()
        return remote.call(Config.BulkRoll)
    end)

    if not ok or type(res) ~= "table" then
        updateStatusText("Roll call failed.", Color3.fromRGB(255, 95, 95))
        task.wait(0.25)
        return
    end

    if res.status == "NoGems" then
        updateStatusText("Not enough Gems! (Missing " .. tostring(res.missing or "?") .. ")", Color3.fromRGB(255, 110, 110))
        if isAuto then stopAutoRollUI() end
        return
    elseif res.status ~= "Ok" then
        updateStatusText("Server Busy (" .. tostring(res.status) .. "), retrying...", Color3.fromRGB(255, 200, 95))
        task.wait(0.3)
        return
    end

    local rolledIds = extractRolledIds(cat, res)
    totalRollsSession += #rolledIds

    local targets = Config.StopTargets[cat] or {}
    local hitId = nil
    local lastName, lastRarity = "?", "Common"

    for _, rid in ipairs(rolledIds) do
        local n, r = getItemInfo(cat, rid)
        lastName, lastRarity = n, r
        if targets[rid] == true then
            hitId = rid
        end
    end

    if hitId then
        local hitName, hitRarity = getItemInfo(cat, hitId)
        local msg = string.format("TARGET HIT: %s (%s)! [Rolls: %d]", hitName, hitRarity, totalRollsSession)
        updateStatusText(msg, RARITY_COLORS[hitRarity] or Color3.fromRGB(255, 225, 95))
        print("[Clean Magic Lobby]", msg)

        if Config.AutoEquipTarget then
            local eqRemote = meta.equipRemote()
            if eqRemote and type(eqRemote.call) == "function" then
                pcall(function()
                    eqRemote.call(hitId)
                end)
            end
        end

        if isAuto then
            stopAutoRollUI()
        end
        refreshRightList()
    else
        local msg = string.format("Last (%dx): %s [%s] | Total: %d", #rolledIds, lastName, lastRarity, totalRollsSession)
        updateStatusText(msg, RARITY_COLORS[lastRarity] or Color3.fromRGB(220, 210, 255))
    end
end

-- Auto Roll Loop
task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagicLobby_CurrentToken == currentToken do
        if Config.AutoRoll then
            performOneRoll(true)
            task.wait()
        else
            gemsLabel.Text = "Gems: " .. tostring(getGems())
            task.wait(0.35)
        end
    end
end)

print("[BehindTheDark] Clean the Magic Library (Lobby Hub) Loaded.")
