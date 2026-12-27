-- ========================================================
-- CLEAN THE MAGIC LIBRARY : ALL-IN-ONE AUTOMATION (IN-MATCH)
-- Auto Books + Auto Gems (Dedicated Toggle) + Auto Upgrades (Dual Priority & Balanced)
-- Robust Single-Instance Controller & Smart Front-Facing Shelving (Room Center Safe Zone)
-- Focused Single-Shelf Rush (จบทีละตู้เพื่อ Spell Points ไวสุด) + True Placed Progress Tracking
-- Ultra-Fast Zero-Delay Shelving & Dynamic PickUp Retry Loop
-- Powered by BehindTheDarkLib & Zap Network Protocol
-- ========================================================
repeat task.wait() until game:IsLoaded()

-- --------------------------------------------------------
-- 0. CLEANUP EVERY OLD SCRIPT INSTANCE & CORRESPONDING GUIS
-- --------------------------------------------------------
local GUI_NAME = "CleanMagic_FullAuto_Hub"
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local currentToken = tick()
_G.CleanMagic_CurrentToken = currentToken

if _G.CleanMagic_RunningInstance then
    pcall(function()
        _G.CleanMagic_RunningInstance.Running = false
        if _G.CleanMagic_RunningInstance.Cleanup then
            _G.CleanMagic_RunningInstance.Cleanup()
        end
    end)
end

pcall(function()
    for _, g in ipairs(CoreGui:GetChildren()) do
        if g.Name == GUI_NAME or g.Name:find("CleanMagic_") or g.Name:find("PowerUpPopup") or g.Name:find("SpellPopup") then
            g:Destroy()
        end
    end
    local pGui = player:FindFirstChild("PlayerGui")
    if pGui then
        for _, g in ipairs(pGui:GetChildren()) do
            if g.Name == GUI_NAME or g.Name:find("CleanMagic_") or g.Name:find("PowerUpPopup") or g.Name:find("SpellPopup") then
                g:Destroy()
            end
        end
    end
end)

local ScriptInstance = {
    Running = true,
    Token = currentToken
}
_G.CleanMagic_RunningInstance = ScriptInstance

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local character = player.Character or player.CharacterAdded:Wait()
player.CharacterAdded:Connect(function(char)
    character = char
end)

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
-- 2. GAME SERVICES & MODULES
-- --------------------------------------------------------
local Network = nil
local Charm = nil
local LibraryState = nil
local WizardState = nil
local UpgradesConfig = nil
local LooseLib = nil
local ModeLib = nil

pcall(function()
    Network = require(ReplicatedStorage:WaitForChild("Network"))
    Charm = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Charm"))
    LibraryState = require(ReplicatedStorage:WaitForChild("States"):WaitForChild("Library"))
    WizardState = require(ReplicatedStorage:WaitForChild("States"):WaitForChild("Wizard"))
    UpgradesConfig = require(ReplicatedStorage:WaitForChild("_Shared"):WaitForChild("Config"):WaitForChild("Upgrades"))
    LooseLib = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Loose"))
    ModeLib = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Mode"))
end)

-- --------------------------------------------------------
-- 3. SETTINGS & CONFIG PERSISTENCE
-- --------------------------------------------------------
local SETTINGS_FILE = "CleanMagic_Settings.json"

local PURE_POWERUP_DEFAULT = {
    "Reach",       -- ระยะหยิบ/ส่ง (เต็มแล้วเป็น inf ไม่ต้องวาร์ป!)
    "Extension",   -- เพิ่มความจุหนังสือ (Capacity)
    "Owls",        -- นกช่วยเก็บ (Familiars)
    "Haste",       -- วิ่งเร็วขึ้น (Speed)
    "Levitation"   -- กระโดดสูง (Jump)
}

local ALL_SPELL_IDS = {
    "ShelfFill", "Echo", "Cloning", "Volley", "OwlFlock", "March",
    "Summon", "Vortex", "Sort", "Reveal", "Seek", "Sonar",
    "Teleport", "Portal", "Stacking", "Ending"
}

local FAST_AUTO_SKILL_DEFAULTS = {
    ShelfFill = true,
    Echo = true,
}

-- lower-case ที่คำนวณไว้ล่วงหน้า (กัน string allocation ในลูปสแกน GUI)
local SPELL_LOWER_LIST = {}
for _, id in ipairs(ALL_SPELL_IDS) do
    SPELL_LOWER_LIST[#SPELL_LOWER_LIST + 1] = { id = id, lower = id:lower() }
end

local function sanitizeOrder(saved: any, defaults: { string }): { string }
    local allowed = {}
    for _, id in ipairs(defaults) do
        allowed[id] = true
    end
    local result = {}
    local seen = {}
    if type(saved) == "table" then
        for _, id in ipairs(saved) do
            if allowed[id] and not seen[id] then
                result[#result + 1] = id
                seen[id] = true
            end
        end
    end
    for _, id in ipairs(defaults) do
        if not seen[id] then
            result[#result + 1] = id
            seen[id] = true
        end
    end
    return result
end

local DefaultConfig = {
    SettingsVersion = 3,
    AutoFarm = false,     -- ฟาร์มหนังสือส่งตู้
    AutoGems = false,     -- ฟาร์มเก็บเพชร (แยกปุ่มอิสระ)
    AutoSkill = true,     -- กดใช้สกิลอัตโนมัติ (เฉพาะ ShelfFill + Echo)
    BookESP = false,      -- Dynamic Series Book & Shelf ESP
    AutoUpgrade = false,  -- อัปเกรดอัตโนมัติ
    AggressiveMode = true, -- โหมดยิง remote ขนาน (เร็วสุด)
    AutoAfterRun = false, -- เลือก NextRun / Lobby อัตโนมัติเมื่อจบแมตช์
    AfterRunChoice = "NextRun", -- "NextRun" | "Lobby"
    AutoSkillCheckboxes = {}, -- สกิลในโหลดเอาท์ที่เปิดใช้งาน { [id] = true/false }
    AutoSkillOrder = {},      -- ลำดับการกดสกิล { id1, id2, ... }
    PowerUpOrder = table.clone(PURE_POWERUP_DEFAULT),
    SpellOrder = table.clone(ALL_SPELL_IDS),
    PowerUpCheckboxes = {
        ["Reach"] = true,
        ["Extension"] = true,
        ["Owls"] = false,
        ["Haste"] = true,
        ["Levitation"] = true
    },
    SpellCheckboxes = {
        ["ShelfFill"] = true,
        ["Echo"] = true,
        ["Cloning"] = false,
        ["Volley"] = false,
        ["OwlFlock"] = false,
        ["March"] = false,
        ["Summon"] = false,
        ["Vortex"] = false,
        ["Sort"] = false,
        ["Reveal"] = false,
        ["Seek"] = false,
        ["Sonar"] = false,
        ["Teleport"] = false,
        ["Portal"] = false,
        ["Stacking"] = false,
        ["Ending"] = false
    }
}

local Config = table.clone(DefaultConfig)

-- เขียนไฟล์แบบ debounce: writefile เป็น synchronous ถ้าเขียนทุกคลิกจะบล็อก thread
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
    if rf then
        local ok, data = pcall(rf, SETTINGS_FILE)
        if ok and data and data ~= "" then
            local decOk, parsed = pcall(HttpService.JSONDecode, HttpService, data)
            if decOk and type(parsed) == "table" then
                for k, v in pairs(parsed) do
                    Config[k] = v
                end
                Config.AutoSkillCheckboxes = Config.AutoSkillCheckboxes or {}
                Config.AutoSkillOrder = Config.AutoSkillOrder or {}
                Config.PowerUpOrder = sanitizeOrder(Config.PowerUpOrder, PURE_POWERUP_DEFAULT)
                Config.SpellOrder = sanitizeOrder(Config.SpellOrder, ALL_SPELL_IDS)
                Config.PowerUpCheckboxes = Config.PowerUpCheckboxes or DefaultConfig.PowerUpCheckboxes
                Config.SpellCheckboxes = Config.SpellCheckboxes or DefaultConfig.SpellCheckboxes
                if parsed.SettingsVersion ~= DefaultConfig.SettingsVersion then
                    Config.SettingsVersion = DefaultConfig.SettingsVersion
                    Config.AutoSkill = true
                    Config.AutoSkillCheckboxes = { ShelfFill = true, Echo = true }
                    Config.AutoSkillOrder = { "ShelfFill", "Echo" }
                    Config.PowerUpCheckboxes["Owls"] = false
                    Config.SpellCheckboxes["Cloning"] = false
                    Config.SpellCheckboxes["OwlFlock"] = false
                    Config.SpellCheckboxes["Volley"] = false
                    Config.SpellCheckboxes["March"] = false
                    Config.SpellCheckboxes["ShelfFill"] = true
                    Config.SpellCheckboxes["Echo"] = true
                    saveConfig()
                end
            end
        end
    end
end

loadConfig()

-- Flush ค่า config ที่ค้างอยู่ทุก 0.5 วิ (และ flush รอบสุดท้ายตอนปิดสคริปต์)
task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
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
-- 4. UTILITIES & REAL GAME STATE READERS
-- --------------------------------------------------------
local function getRootPart(): BasePart?
    local char = player.Character
    if not char then return nil end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health > 0 then
        return humanoid.RootPart or char:FindFirstChild("HumanoidRootPart")
    end
    return char:FindFirstChild("HumanoidRootPart")
end

local function getMaxCapacity(): number
    if Charm and WizardState and WizardState.Resolved then
        local wiz = Charm.peek(WizardState.Resolved)
        if wiz and wiz.Capacity then
            return tonumber(wiz.Capacity) or 1
        end
    end
    return 7
end

local function getReach(): number
    if Charm and WizardState and WizardState.Resolved then
        local wiz = Charm.peek(WizardState.Resolved)
        if wiz and wiz.Reach then
            return tonumber(wiz.Reach) or 22
        end
    end
    return 22
end

local function getShelveRange(): number
    if Charm and WizardState and WizardState.Resolved then
        local wiz = Charm.peek(WizardState.Resolved)
        if wiz and wiz.ShelveRange then
            return tonumber(wiz.ShelveRange) or 30
        end
    end
    return 30
end

local function getTargetCopies(): number
    if ModeLib and typeof(ModeLib.Copies) == "function" then
        local copies = ModeLib.Copies()
        if type(copies) == "number" then return copies end
    end
    return 28
end

local function getCarriedBooks(): {Instance}
    if Charm and LibraryState and LibraryState.Carried then
        local carried = Charm.peek(LibraryState.Carried)
        if type(carried) == "table" then return carried end
    end
    return {}
end

-- อ่านจำนวนหนังสือที่ใส่ในตู้จริงจาก State Placed ของเกม (แม่นยำ 100%)
-- cache = ตาราง { [series] = placed } ใช้ซ้ำภายในสเต็ปเดียว ลดการเรียก Charm.peek
local function getPlacedForSeries(series: string, cache: { [string]: number }?): number
    if cache then
        local cachedValue = cache[series]
        if cachedValue ~= nil then return cachedValue end
    end

    local value = 0
    if Charm and LibraryState and LibraryState.Placed then
        local placedMap = Charm.peek(LibraryState.Placed)
        if type(placedMap) == "table" and placedMap[series] then
            value = tonumber(placedMap[series]) or 0
        end
    end

    if cache then cache[series] = value end
    return value
end

local function isShelfCompleted(series: string, targetCopies: number?, cache: { [string]: number }?): boolean
    return getPlacedForSeries(series, cache) >= (targetCopies or getTargetCopies())
end

local function isBookAvailable(book: Instance, targetCopies: number?, cache: { [string]: number }?): boolean
    if not book or not book.Parent or not book:IsA("BasePart") then return false end
    if book:GetAttribute("Placed") then return false end

    local s = book:GetAttribute("Series")
    if not s or isShelfCompleted(s, targetCopies, cache) then return false end

    if LooseLib and typeof(LooseLib.Is) == "function" then
        if not LooseLib.Is(book) then
            return false
        end
    end

    if book:GetAttribute("Carrier") ~= nil then return false end
    if book:GetAttribute("Owl") ~= nil then return false end
    if book:GetAttribute("WalkEnd") ~= nil then return false end
    if book:GetAttribute("Target") ~= nil then return false end

    return true
end

-- --------------------------------------------------------
-- 4.1 SHELF CACHE (กัน GetTagged/attribute reads ซ้ำทุกเฟรม)
-- --------------------------------------------------------
local shelfList = {}
local shelfBySeries = {}
local shelfCacheDirty = true
local lastForcedShelfRebuild = -math.huge

local function rebuildShelfCache()
    shelfCacheDirty = false
    lastForcedShelfRebuild = os.clock()
    table.clear(shelfList)
    table.clear(shelfBySeries)

    for _, sh in ipairs(CollectionService:GetTagged("Shelf")) do
        if sh:IsA("BasePart") then
            shelfList[#shelfList + 1] = sh
            local series = sh:GetAttribute("Series")
            if series and not shelfBySeries[series] then
                shelfBySeries[series] = sh
            end
        end
    end
end

local function getShelves(): { BasePart }
    if shelfCacheDirty then rebuildShelfCache() end
    return shelfList
end

local function findShelfBySeries(series: string): BasePart?
    if shelfCacheDirty then rebuildShelfCache() end

    local sh = shelfBySeries[series]
    if sh and sh.Parent then return sh end

    -- attribute "Series" อาจถูกเซ็ตหลัง tag ถูกเพิ่ม: บังคับรีเฟรชแบบจำกัดความถี่
    local now = os.clock()
    if now - lastForcedShelfRebuild > 0.75 then
        rebuildShelfCache()
        sh = shelfBySeries[series]
        if sh and sh.Parent then return sh end
    end
    return nil
end

CollectionService:GetInstanceAddedSignal("Shelf"):Connect(function()
    shelfCacheDirty = true
end)
CollectionService:GetInstanceRemovedSignal("Shelf"):Connect(function()
    shelfCacheDirty = true
end)

-- cache ตู้ -> room / front CFrame (นิ่งตลอดแมตช์) ใช้ weak key กันตู้ที่ถูกทำลายค้างในหน่วยความจำ
local shelfRoomCache = setmetatable({}, { __mode = "k" })
local shelfFrontCache = setmetatable({}, { __mode = "k" })

local function resolveShelfRoom(shelf: BasePart): Instance?
    local cached = shelfRoomCache[shelf]
    if cached then return cached end

    local secModel = shelf:FindFirstAncestorOfClass("Model")
    if secModel and secModel.Parent and secModel.Parent.Name ~= "Sections" then
        local anc = shelf.Parent
        while anc and anc.Parent and anc.Parent.Name ~= "Sections" do
            anc = anc.Parent
        end
        if anc and anc.Parent and anc.Parent.Name == "Sections" then
            secModel = anc
        end
    end

    shelfRoomCache[shelf] = secModel
    return secModel
end

-- พิกัดยืนหน้าตู้ที่ปลอดภัย 100%: คำนวณเวกเตอร์ 8 สตัดมุ่งหน้าเข้าสู่โซนกลางห้อง (ไม่ติดกำแพงหลังตู้ ไม่ตก Void)
local function getShelfFrontCFrame(shelf: BasePart): CFrame
    local cached = shelfFrontCache[shelf]
    if cached then return cached end

    local secModel = resolveShelfRoom(shelf)
    local roomCenter = secModel and secModel:GetPivot().Position or Vector3.new(-18, shelf.Position.Y, 0)
    local dirToRoomCenter = (Vector3.new(roomCenter.X, shelf.Position.Y, roomCenter.Z) - shelf.Position)

    local safePos
    if dirToRoomCenter.Magnitude > 0.1 then
        safePos = shelf.Position + dirToRoomCenter.Unit * 8
    else
        safePos = shelf.Position + shelf.CFrame.LookVector * 8
    end

    safePos = Vector3.new(safePos.X, shelf.Position.Y - 0.93, safePos.Z)
    local cf = CFrame.new(safePos, Vector3.new(shelf.Position.X, safePos.Y, shelf.Position.Z))
    shelfFrontCache[shelf] = cf
    return cf
end

-- เก็บ Gem ละแวกใกล้เคียงแบบ Fast Sweep + cooldown ต่อ gem (กัน remote ซ้ำ)
local GEM_COOLDOWN = 0.35
local gemLastTry = setmetatable({}, { __mode = "k" })

local function sweepNearbyGems(maxDist: number?, root: BasePart?)
    if not Config.AutoGems or not Network or not Network.collectGem then return end
    root = root or getRootPart()
    if not root then return end
    local gemsFolder = Workspace:FindFirstChild("Gems")
    if not gemsFolder then return end

    local now = os.clock()
    local range = maxDist or 18
    local rootPos = root.Position

    for _, gem in ipairs(gemsFolder:GetChildren()) do
        if gem.Parent and gem:IsA("Model") then
            local last = gemLastTry[gem]
            if not last or now - last >= GEM_COOLDOWN then
                if (gem:GetPivot().Position - rootPos).Magnitude <= range then
                    gemLastTry[gem] = now
                    pcall(function()
                        Network.collectGem.call(gem)
                    end)
                end
            end
        end
    end
end

-- เก็บหนังสือแบบ Dynamic Fast-Retry (สปีดสูงสุด Hyper-Speed ไม่รอดีเลย์)
local function fastPickUpBook(root: BasePart, book: Instance): boolean
    if not book or not book.Parent or not Network or not Network.pickUp then return false end
    root.CFrame = CFrame.new(book.Position + Vector3.new(0, 1.2, 0))
    sweepNearbyGems(25, root)

    local startT = os.clock()
    while (os.clock() - startT) < 0.12 and book.Parent and ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        local res = Network.pickUp.call(book)
        if res and res.status == "Ok" then
            return true
        elseif res and (res.status == "Full" or res.status == "TooMany") then
            -- หากเซิร์ฟเวอร์แจ้งว่ามือเต็มแล้ว ให้ตัดจบเพื่อไปส่งตู้ทันที
            return false
        end
        task.wait()
    end
    return false
end

-- --------------------------------------------------------
-- 5. FOCUSED SINGLE-SHELF RUSH (ฟาร์มจบทีละตู้ / ทีละห้อง เพื่อ SPELL POINTS ไวสุด)
-- --------------------------------------------------------
local isFarming = false
local currentTargetSeries = nil
local currentTargetRoom = nil

local function getShelfRoom(shelf: BasePart): Instance?
    return resolveShelfRoom(shelf)
end

local function getBestTargetSeries(looseBooks: { any }, targetCopies: number?, placedCache: { [string]: number }?): string?
    targetCopies = targetCopies or getTargetCopies()
    placedCache = placedCache or {}

    local candidates = {}
    local looseCounts = {}

    for _, entry in ipairs(looseBooks) do
        local s = entry.series
        if s then
            looseCounts[s] = (looseCounts[s] or 0) + 1
        end
    end

    for _, sh in ipairs(getShelves()) do
        local series = sh:GetAttribute("Series")
        if series then
            local placed = getPlacedForSeries(series, placedCache)
            local needed = targetCopies - placed
            local available = looseCounts[series] or 0

            if needed > 0 and available > 0 then
                candidates[#candidates + 1] = {
                    series = series,
                    needed = needed,
                    placed = placed,
                    available = available,
                    room = getShelfRoom(sh)
                }
            end
        end
    end

    if #candidates == 0 then return nil end

    -- ลำดับความสำคัญ:
    -- 1. ถ้ามีห้องเป้าหมายเดิมที่ยังไม่เสร็จ ให้เน้นตู้ในห้องเดิมก่อน (เคลียร์ทีละห้อง)
    -- 2. เลือกตู้ที่ใกล้เต็มที่สุด (needed น้อยสุด)
    table.sort(candidates, function(a, b)
        if currentTargetRoom and (a.room == currentTargetRoom) ~= (b.room == currentTargetRoom) then
            return a.room == currentTargetRoom
        end
        return a.needed < b.needed
    end)

    currentTargetRoom = candidates[1].room
    return candidates[1].series
end

-- สร้าง snapshot ของหนังสือที่หยิบได้ (ใช้ LooseLib.Books() แทนการสแกนทั้ง 2000+ เล่ม และ cache 0.15 วิ)
local looseCache = {}
local looseCacheStamp = -math.huge

local function buildLooseSnapshot(booksFolder: Instance?, targetCopies: number, placedCache: { [string]: number }, forceFresh: boolean?): { any }
    local now = os.clock()
    if not forceFresh and (now - looseCacheStamp) < 0.15 and #looseCache > 0 then
        -- กรองเฉพาะเล่มที่ยังอยู่ในแมพและตู้ยังไม่เต็ม
        local filtered = {}
        for _, entry in ipairs(looseCache) do
            local b = entry.book
            if b and b.Parent and not b:GetAttribute("Placed") and b:GetAttribute("Carrier") == nil and not isShelfCompleted(entry.series, targetCopies, placedCache) then
                filtered[#filtered + 1] = entry
            end
        end
        return filtered
    end

    local loose = {}
    if LooseLib and typeof(LooseLib.Books) == "function" then
        local map = LooseLib.Books()
        if type(map) == "table" then
            for b, isLoose in pairs(map) do
                if isLoose and typeof(b) == "Instance" and isBookAvailable(b, targetCopies, placedCache) then
                    loose[#loose + 1] = {
                        book = b,
                        series = b:GetAttribute("Series"),
                        pos = b.Position
                    }
                end
            end
            looseCache = loose
            looseCacheStamp = now
            return loose
        end
    end

    if not booksFolder then return loose end
    for _, b in ipairs(booksFolder:GetChildren()) do
        if isBookAvailable(b, targetCopies, placedCache) then
            loose[#loose + 1] = {
                book = b,
                series = b:GetAttribute("Series"),
                pos = b.Position
            }
        end
    end
    looseCache = loose
    looseCacheStamp = now
    return loose
end

local function processFarmStep()
    if isFarming or not Config.AutoFarm or not ScriptInstance.Running or _G.CleanMagic_CurrentToken ~= currentToken then return end
    isFarming = true

    local root = getRootPart()
    if not root then
        isFarming = false
        return
    end

    local carried = getCarriedBooks()
    local maxCapacity = getMaxCapacity()
    local targetCopies = getTargetCopies()
    local placedCache = {}
    local booksFolder = Workspace:FindFirstChild("Books")
    local loose = buildLooseSnapshot(booksFolder, targetCopies, placedCache)

    -- [กรณีที่ 1]: มีหนังสืออยู่ในมือ
    if #carried > 0 then
        local carriedSeries = carried[1]:GetAttribute("Series")
        local currentShelfPlaced = carriedSeries and getPlacedForSeries(carriedSeries, placedCache) or 0
        local shelfNeeded = math.max(0, targetCopies - currentShelfPlaced)

        -- 1.1 ถ้าในมือยังไม่เต็มความจุ และตู้ยังต้องการหนังสือเพิ่มอีก ให้หาซีรีส์เดิมมาเก็บต่อ (ห้ามเก็บซีรีส์อื่นปน)
        if #carried < maxCapacity and #carried < shelfNeeded and carriedSeries and not isShelfCompleted(carriedSeries, targetCopies, placedCache) then
            local sameSeriesBook = nil
            local bestDist = math.huge
            local myPos = root.Position

            for _, entry in ipairs(loose) do
                if entry.series == carriedSeries then
                    local d = (entry.pos - myPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        sameSeriesBook = entry.book
                    end
                end
            end

            if sameSeriesBook then
                local picked = fastPickUpBook(root, sameSeriesBook)
                if picked then
                    isFarming = false
                    return
                end
                -- หากหยิบไม่สำเร็จ ให้ไหลลงไป 1.2 เพื่อไปส่งตู้ทันที
            end
        end

        -- 1.2 วาปไปหน้าตู้และส่งหนังสือเข้าตู้แบบ Synchronous Rapid Zero-Delay (เสร็จไวระดับมิลลิวินาที ไม่ข้ามตู้)
        local targetShelf = carriedSeries and findShelfBySeries(carriedSeries)
        if targetShelf then
            root.CFrame = getShelfFrontCFrame(targetShelf)
            sweepNearbyGems(25, root)

            local maxShelveAttempts = math.max(25, #carried * 3 + 10)
            local attempts = 0
            while attempts < maxShelveAttempts and ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
                attempts += 1

                local currentCarried = getCarriedBooks()
                if #currentCarried == 0 then break end

                local topBook = currentCarried[1]
                local topSeries = topBook and topBook:GetAttribute("Series") or carriedSeries
                local curShelf = topSeries and findShelfBySeries(topSeries) or targetShelf

                if curShelf then
                    if (root.Position - curShelf.Position).Magnitude > 26 then
                        root.CFrame = getShelfFrontCFrame(curShelf)
                    end

                    local ok, res = pcall(function()
                        return Network.shelve.call(curShelf, topBook)
                    end)

                    -- หากส่งผิดตู้เพราะมีเล่มคละซีรีส์หลุดมา ให้รีบย้ายไปตู้ที่ถูกต้อง
                    if ok and type(res) == "table" and res.status == "WrongShelf" and res.series then
                        local correctShelf = findShelfBySeries(res.series)
                        if correctShelf then
                            root.CFrame = getShelfFrontCFrame(correctShelf)
                            pcall(function()
                                Network.shelve.call(correctShelf, topBook)
                            end)
                        end
                    end
                end
                task.wait(0.02)
            end

            -- placed เปลี่ยนหลังส่งหนังสือ: เคลียร์ cache ก่อนเช็คว่าตู้จบหรือยัง
            table.clear(placedCache)
            if carriedSeries and isShelfCompleted(carriedSeries, targetCopies, placedCache) then
                print(string.format("[Clean Magic] Shelf %s Completed! 1 Spell Point Earned!", carriedSeries))
                currentTargetSeries = nil
            end
        end
        isFarming = false
        return
    end

    -- [กรณีที่ 2]: หากมือว่าง ให้ล็อคเป้าหมายที่ "ตู้เดิมในห้องเดิมที่ยังไม่เต็ม"
    if not currentTargetSeries or isShelfCompleted(currentTargetSeries, targetCopies, placedCache) then
        currentTargetSeries = getBestTargetSeries(loose, targetCopies, placedCache)
    end

    if currentTargetSeries then
        local myPos = root.Position
        local bestBook = nil
        local bestDist = math.huge

        for _, entry in ipairs(loose) do
            if entry.series == currentTargetSeries then
                local d = (entry.pos - myPos).Magnitude
                if d < bestDist then
                    bestDist = d
                    bestBook = entry.book
                end
            end
        end

        if bestBook then
            fastPickUpBook(root, bestBook)
            isFarming = false
            return
        else
            currentTargetSeries = getBestTargetSeries(loose, targetCopies, placedCache)
        end
    end

    -- กรณี Fallback: เลือกเล่มที่ตู้ยังไม่เต็ม และตรงกับห้องปัจจุบันที่สุด
    if #loose > 0 then
        local myPos = root.Position
        local bestBook = nil
        local bestDist = math.huge

        for _, entry in ipairs(loose) do
            local d = (entry.pos - myPos).Magnitude
            if d < bestDist then
                bestDist = d
                bestBook = entry.book
            end
        end

        if bestBook then
            currentTargetSeries = bestBook:GetAttribute("Series")
            fastPickUpBook(root, bestBook)
            isFarming = false
            return
        end
    end

    task.wait(0.01)
    isFarming = false
end

-- --------------------------------------------------------
-- 5.1 AGGRESSIVE BURST PIPELINE (Token-Bucket 0ms Burst + Pipelining + Adaptive Warp Sync)
--     ข้อจำกัดฝั่งเซิร์ฟเวอร์จริง:
--       PickupLimit = 20 / 2s, ShelveLimit = 14 / 2s, Zap pending limit = 256
--     1. ไม่หยุดรอ 2 วินาที: ถ้าโควตา shelve เต็มชั่วคราว ให้สลับไปดูดหนังสือชุดถัดไปรอทันที (Pipelining)
--     2. ข้ามการวาร์ป (0ms) ถ้าเป้าหมายอยู่ในระยะ Reach / ShelveRange (รองรับ Reach = inf)
--     3. ถ้านอกระยะ: วาร์ปไปจุดเป้าหมาย → Adaptive Sync (probe ทุก 0.03s จนพ้น TooFar) → Burst 0ms ทั้งชุด
--     4. วาร์ปกลับจุดเดิม (savedCF) หลังจบชุด
-- --------------------------------------------------------
local PICKUP_QUOTA_LIMIT = 20
local SHELVE_QUOTA_LIMIT = 14
local QUOTA_WINDOW = 2.15
local pickupTimes: { number } = {}
local shelveTimes: { number } = {}

local function getQuotaAvailable(times: { number }, limit: number): (number, number)
    local now = os.clock()
    local cutoff = now - QUOTA_WINDOW
    while #times > 0 and times[1] <= cutoff do
        table.remove(times, 1)
    end
    local avail = math.max(0, limit - #times)
    local waitNeeded = 0
    if avail == 0 and #times > 0 then
        waitNeeded = math.max(0.01, (times[1] + QUOTA_WINDOW) - now)
    end
    return avail, waitNeeded
end

local function recordQuota(times: { number }, count: number)
    local now = os.clock()
    for _ = 1, count do
        times[#times + 1] = now
    end
end

local function flushZap()
    if Network and type(Network.sendEvents) == "function" then
        pcall(Network.sendEvents)
    end
end

local Window: any = nil
local is3DOffState = false

local function is3DDisabled(): boolean
    return is3DOffState
end

-- ยิง Remote ขนาน n ตัวแล้วรอให้ครบ (กัน Zap queue เกิน 256)
-- เมื่อปิด 3D (เช่น 15 FPS) ใช้ Coroutine Resume ตื่นทันทีที่แพ็กเก็ตครบ ไม่รอเฟรม 66.7ms
local function zapBurst(n: number, fn: (number) -> any): (number, number, number)
    if n <= 0 then return 0, 0, 0 end
    local done, okCount, busyCount, tooFarCount = 0, 0, 0, 0
    local useCoroutine = is3DDisabled()
    local mainCo = useCoroutine and coroutine.running() or nil
    local resumed = false

    for i = 1, n do
        task.spawn(function()
            local ok, res = pcall(fn, i)
            local st = ok and type(res) == "table" and res.status or nil
            if st == "Ok" then
                okCount += 1
            elseif st == "Busy" then
                busyCount += 1
            elseif st == "TooFar" then
                tooFarCount += 1
            end
            done += 1
            if useCoroutine and mainCo and not resumed and done >= n then
                resumed = true
                task.spawn(mainCo)
            end
        end)
    end
    flushZap()

    if useCoroutine and mainCo then
        if done < n then
            task.delay(1.2, function()
                if not resumed then
                    resumed = true
                    task.spawn(mainCo)
                end
            end)
            coroutine.yield()
        end
    else
        local t0 = os.clock()
        while done < n and (os.clock() - t0) < 1.2 do
            task.wait()
        end
    end
    return okCount, busyCount, tooFarCount
end

-- วาร์ปไปยัง targetCF (ถ้าอยู่นอกระยะ) แล้ว probe จนเซิร์ฟเวอร์ซิงค์ตำแหน่งใหม่ (พ้น TooFar)
local function warpAndSync(root: BasePart, targetPos: Vector3, targetCF: CFrame, maxRange: number, probeFn: () -> any): (boolean, string?)
    if maxRange >= 1e6 or (targetPos - root.Position).Magnitude <= math.max(4, maxRange - 3) then
        return false, "InRange"
    end

    root.CFrame = targetCF
    -- รอ 1 จังหวะซิงค์ (~0.14s) ก่อน probe เพื่อไม่ให้ยิง TooFar ทิ้งหลายรอบ
    task.wait(0.14)
    local res = nil
    for _ = 1, 10 do
        if not ScriptInstance.Running or _G.CleanMagic_CurrentToken ~= currentToken then
            return true, "Stopped"
        end
        local ok, r = pcall(probeFn)
        res = ok and type(r) == "table" and r.status or nil
        if res ~= "TooFar" then
            return true, res
        end
        task.wait(0.04)
    end
    return true, res
end

-- --------------------------------------------------------
-- 5.1 PARALLEL 2-WORKER SINGLE-SERIES PIPELINE
--     Worker 1 (Pickup): ล็อกเป้าทีละซีรีส์ 100% ดูดเฉพาะซีรีส์เป้าหมาย (ไม่หยิบซีรีส์อื่นมาทับ)
--     Worker 2 (Shelve): ยิงเข้าตู้พร้อมกันทันทีที่มีของในมือและโควตาว่าง (เต็มเพดาน 14/2s)
-- --------------------------------------------------------
local isWarping = false

local function acquireWarpLock()
    while isWarping and ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait()
    end
    isWarping = true
end

local function releaseWarpLock()
    isWarping = false
end

local function runPickupWorkerStep()
    if not Network or not Network.pickUp then return end
    local root = getRootPart()
    if not root then return end

    local cap = getMaxCapacity()
    local carried = getCarriedBooks()
    if #carried >= cap then
        task.wait()
        return
    end

    local availPickup, waitP = getQuotaAvailable(pickupTimes, PICKUP_QUOTA_LIMIT)
    if availPickup <= 0 then
        task.wait(math.min(waitP, 0.03))
        return
    end

    local targetCopies = getTargetCopies()
    local placedCache = {}
    local booksFolder = Workspace:FindFirstChild("Books")
    local loose = buildLooseSnapshot(booksFolder, targetCopies, placedCache)
    if #loose == 0 then
        task.wait(0.03)
        return
    end

    -- ล็อกเป้าทีละซีรีส์: ถ้ายังมีหนังสือซีรีส์เดิมในมือ หรือตู้ยังไม่เต็ม ให้คงเป้าเดิมไว้
    if currentTargetSeries and isShelfCompleted(currentTargetSeries, targetCopies, placedCache) then
        currentTargetSeries = nil
    end

    if not currentTargetSeries then
        currentTargetSeries = getBestTargetSeries(loose, targetCopies, placedCache)
    end
    local series = currentTargetSeries
    if not series then
        task.wait(0.03)
        return
    end

    local inHandOfSeries = 0
    for _, cb in ipairs(carried) do
        if cb and cb.Parent and cb:GetAttribute("Series") == series then
            inHandOfSeries += 1
        end
    end

    local needLeft = math.max(0, targetCopies - getPlacedForSeries(series, placedCache) - inHandOfSeries)
    if needLeft <= 0 then
        -- มือมีครบสำหรับซีรีส์นี้แล้ว รอ Worker 2 ส่งเข้าตู้ให้จบ (ไม่หยิบซีรีส์อื่นมาทับ!)
        task.wait()
        return
    end

    local limit = math.min(cap - #carried, needLeft, availPickup)
    local batch = {}
    for _, entry in ipairs(loose) do
        if entry.series == series then
            batch[#batch + 1] = entry
            if #batch >= limit then break end
        end
    end

    if #batch == 0 then
        -- ซีรีส์นี้ไม่มีเล่มหลงเหลือในแมพแล้ว: ถ้าไม่มีในมือด้วยค่อยเปลี่ยนซีรีส์
        if inHandOfSeries == 0 then
            currentTargetSeries = nil
        end
        task.wait()
        return
    end

    local reach = getReach()
    local firstBook = batch[1].book
    if not firstBook or not firstBook.Parent then return end

    local needWarp = (reach < 1e6) and ((firstBook.Position - root.Position).Magnitude > math.max(4, reach - 3))
    local savedCF = root.CFrame
    if needWarp then
        acquireWarpLock()
    end

    local okRun, errRun = pcall(function()
        local didWarp, probeStatus = warpAndSync(
            root,
            firstBook.Position,
            CFrame.new(firstBook.Position + Vector3.new(0, 1.2, 0)),
            reach,
            function()
                local r = Network.pickUp.call(firstBook)
                if type(r) == "table" and r.status == "Ok" then
                    recordQuota(pickupTimes, 1)
                end
                return r
            end
        )

        local startIdx = (probeStatus == "InRange") and 1 or 2
        local subBatch = {}
        local curPos = root.Position
        local safeReach = reach >= 1e6 and 1e9 or math.max(4, reach - 3)
        local availNow = getQuotaAvailable(pickupTimes, PICKUP_QUOTA_LIMIT)

        for i = startIdx, #batch do
            if #subBatch >= availNow then break end
            local b = batch[i].book
            if b and b.Parent and (b.Position - curPos).Magnitude <= safeReach then
                subBatch[#subBatch + 1] = b
            end
        end

        if #subBatch > 0 then
            local okCount, busyCount = zapBurst(#subBatch, function(idx)
                return Network.pickUp.call(subBatch[idx])
            end)
            if okCount > 0 then
                recordQuota(pickupTimes, okCount)
            elseif busyCount > 0 then
                task.wait(0.1)
            end
        end

        sweepNearbyGems(25, root)

        if didWarp then
            root.CFrame = savedCF
        end
    end)

    if needWarp then
        releaseWarpLock()
    end
    if not okRun then
        warn("[Clean Magic] PickupWorker error:", errRun)
    end
end

local function runShelveWorkerStep()
    if not Network or not Network.shelve then return end
    local root = getRootPart()
    if not root then return end

    local carried = getCarriedBooks()
    if #carried == 0 then
        task.wait()
        return
    end

    local availShelve, waitS = getQuotaAvailable(shelveTimes, SHELVE_QUOTA_LIMIT)
    if availShelve <= 0 then
        task.wait(math.min(waitS, 0.03))
        return
    end

    local targetCopies = getTargetCopies()
    local placedCache = {}
    local topSeries = carried[1] and carried[1]:GetAttribute("Series")
    if not topSeries or topSeries == "" then
        pcall(function() Network.drop.call() end)
        return
    end

    local shelf = findShelfBySeries(topSeries)
    local placed = getPlacedForSeries(topSeries, placedCache)
    local need = shelf and math.max(0, targetCopies - placed) or 0

    if not shelf or need <= 0 then
        pcall(function() Network.drop.call() end)
        if topSeries == currentTargetSeries then
            currentTargetSeries = nil
        end
        return
    end

    local runBooks = {}
    for _, b in ipairs(carried) do
        if b and b.Parent and b:GetAttribute("Series") == topSeries then
            runBooks[#runBooks + 1] = b
            if #runBooks >= math.min(need, availShelve) then break end
        else
            break
        end
    end
    if #runBooks == 0 then return end

    local shelveRange = getShelveRange()
    local needWarp = (shelveRange < 1e6) and ((shelf.Position - root.Position).Magnitude > math.max(4, shelveRange - 3))
    local savedCF = root.CFrame
    if needWarp then
        acquireWarpLock()
    end

    local okRun, errRun = pcall(function()
        local didWarp, probeStatus = warpAndSync(root, shelf.Position, getShelfFrontCFrame(shelf), shelveRange, function()
            local r = Network.shelve.call(shelf, runBooks[1])
            if type(r) == "table" and r.status == "Ok" then
                recordQuota(shelveTimes, 1)
            end
            return r
        end)

        if probeStatus == "Stopped" or probeStatus == "Nothing" then
            if didWarp then root.CFrame = savedCF end
            return
        elseif probeStatus == "Busy" then
            if didWarp then root.CFrame = savedCF end
            task.wait(0.08)
            return
        end

        local startIdx = (probeStatus == "Ok") and 2 or 1
        local availNow = getQuotaAvailable(shelveTimes, SHELVE_QUOTA_LIMIT)
        local remaining = #runBooks - startIdx + 1
        local burstN = math.min(remaining, availNow)

        if burstN > 0 then
            local offset = startIdx - 1
            local okCount, busyCount = zapBurst(burstN, function(i)
                return Network.shelve.call(shelf, runBooks[offset + i])
            end)
            if okCount > 0 then
                recordQuota(shelveTimes, okCount)
            end
            if busyCount > 0 and okCount == 0 then
                task.wait(0.12)
            end
        end

        if didWarp then
            root.CFrame = savedCF
        end

        if isShelfCompleted(topSeries, targetCopies, nil) then
            print(string.format("[Clean Magic] Shelf %s Completed! 1 Spell Point Earned!", topSeries))
            if currentTargetSeries == topSeries then
                currentTargetSeries = nil
            end
        end
    end)

    if needWarp then
        releaseWarpLock()
    end
    if not okRun then
        warn("[Clean Magic] ShelveWorker error:", errRun)
    end
end

-- ลูปหลักสำหรับ Auto Farm (Books) — 2 Workers ขนานในโหมด Aggressive
task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        if Config.AutoFarm and Config.AggressiveMode then
            pcall(runPickupWorkerStep)
            task.wait()
        elseif Config.AutoFarm then
            pcall(processFarmStep)
            task.wait()
        else
            task.wait(0.2)
        end
    end
end)

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        if Config.AutoFarm and Config.AggressiveMode then
            pcall(runShelveWorkerStep)
            task.wait()
        else
            task.wait(0.2)
        end
    end
end)

-- --------------------------------------------------------
-- 6. DEDICATED AUTO GEMS (ปุ่มเก็บเพชรแยกอิสระ + WarpSync + Quota 10/2s)
-- --------------------------------------------------------
local GEM_QUOTA_LIMIT = 9
local gemTimes: { number } = {}

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        if Config.AutoGems then
            local root = getRootPart()
            local gemsFolder = Workspace:FindFirstChild("Gems")
            local gemList = gemsFolder and gemsFolder:GetChildren() or nil

            if root and gemList and Network and Network.collectGem then
                local availGem, waitG = getQuotaAvailable(gemTimes, GEM_QUOTA_LIMIT)
                if availGem <= 0 then
                    task.wait(math.min(waitG, 0.05))
                    continue
                end

                local bestGem = nil
                local bestDist = math.huge
                local myPos = root.Position
                local now = os.clock()

                for _, gem in ipairs(gemList) do
                    if gem.Parent and gem:IsA("Model") then
                        local last = gemLastTry[gem]
                        if not last or now - last >= GEM_COOLDOWN then
                            local d = (gem:GetPivot().Position - myPos).Magnitude
                            if d < bestDist then
                                bestDist = d
                                bestGem = gem
                            end
                        end
                    end
                end

                if bestGem then
                    local pivotPos = bestGem:GetPivot().Position
                    local gemRange = 14
                    local needWarp = bestDist > (gemRange - 2)
                    -- ถ้า AutoFarm กำลังวาร์ปอยู่ ไม่ต้องแย่ง warp lock ให้รอบหน้ามาเก็บ
                    if needWarp and isWarping then
                        task.wait(0.05)
                        continue
                    end
                    local savedCF = root.CFrame

                    if needWarp then
                        acquireWarpLock()
                    end

                    local okGem = pcall(function()
                        local didWarp, status = warpAndSync(
                            root,
                            pivotPos,
                            CFrame.new(pivotPos + Vector3.new(0, 1.0, 0)),
                            gemRange,
                            function()
                                recordQuota(gemTimes, 1)
                                return Network.collectGem.call(bestGem)
                            end
                        )
                        if status == "InRange" then
                            recordQuota(gemTimes, 1)
                            local ok, res = pcall(function()
                                return Network.collectGem.call(bestGem)
                            end)
                            status = ok and type(res) == "table" and res.status or status
                        end
                        if status == "Ok" or status == "Busy" then
                            gemLastTry[bestGem] = os.clock()
                        end
                        if didWarp then
                            root.CFrame = savedCF
                        end
                    end)

                    if needWarp then
                        releaseWarpLock()
                    end
                    if not okGem then
                        task.wait(0.1)
                    else
                        task.wait(0.03)
                    end
                else
                    task.wait(0.15)
                end
            else
                task.wait(0.2)
            end
        else
            task.wait(0.5)
        end
    end
end)

-- --------------------------------------------------------
-- 7. DYNAMIC BOOK & SHELF ESP (แสดงเฉพาะซีรีส์ของหนังสือในมือล่าสุด)
-- --------------------------------------------------------
local ESP_FOLDER_NAME = "CleanMagic_DynamicESP"
local espFolder = Workspace:FindFirstChild(ESP_FOLDER_NAME) or Instance.new("Folder")
espFolder.Name = ESP_FOLDER_NAME
espFolder.Parent = Workspace

-- เก็บ ESP ที่สร้างไว้แล้วต่อ instance (อัปเดตในที่แทนการ Destroy/สร้างใหม่ทุก 0.25 วิ)
local espCache = {}

local function destroyEspEntry(target: Instance)
    local e = espCache[target]
    if not e then return end
    espCache[target] = nil
    if e.hl then e.hl:Destroy() end
    if e.bb then e.bb:Destroy() end
end

local function clearESP()
    for target, e in pairs(espCache) do
        espCache[target] = nil
        if e.hl then e.hl:Destroy() end
        if e.bb then e.bb:Destroy() end
    end
end

-- เก็บกวาด ESP ที่ค้างจากรอบก่อน (กรณีสคริปต์เดิมถูกฆ่ากลางทาง)
for _, obj in ipairs(espFolder:GetChildren()) do
    obj:Destroy()
end

local function ensureEsp(target: Instance, nameText: string, color: Color3)
    if not target or not target.Parent then return end

    local e = espCache[target]
    if e and e.hl and e.hl.Parent then
        if e.txt and e.txt.Text ~= nameText then
            e.txt.Text = nameText
        end
        if e.hl.FillColor ~= color then
            e.hl.FillColor = color
            if e.txt then e.txt.TextColor3 = color end
        end
        return
    end

    if e then destroyEspEntry(target) end

    local hl = Instance.new("Highlight")
    hl.Name = "ESP_Highlight"
    hl.Adornee = target
    hl.FillColor = color
    hl.FillTransparency = 0.55
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.OutlineTransparency = 0.1
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = espFolder

    local txt = nil
    local bb = nil
    local adornPart = target:IsA("BasePart") and target or (target:IsA("Model") and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart")))
    if adornPart then
        bb = Instance.new("BillboardGui")
        bb.Name = "ESP_Billboard"
        bb.Adornee = adornPart
        bb.Size = UDim2.fromOffset(140, 36)
        bb.StudsOffset = Vector3.new(0, 2.2, 0)
        bb.AlwaysOnTop = true
        bb.Parent = espFolder

        txt = Instance.new("TextLabel")
        txt.Size = UDim2.fromScale(1, 1)
        txt.BackgroundTransparency = 1
        txt.Font = Enum.Font.FredokaOne
        txt.TextSize = 12
        txt.TextColor3 = color
        txt.TextStrokeTransparency = 0.2
        txt.TextStrokeColor3 = Color3.fromRGB(16, 3, 26)
        txt.Text = nameText
        txt.Parent = bb
    end

    espCache[target] = { hl = hl, bb = bb, txt = txt }
end

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait(0.4)
        if not Config.BookESP or is3DDisabled() then
            if next(espCache) ~= nil then
                clearESP()
            end
        else
            local carried = getCarriedBooks()
            local activeSeries = nil

            if #carried > 0 then
                for i = #carried, 1, -1 do
                    local b = carried[i]
                    if b and b.Parent then
                        local s = b:GetAttribute("Series")
                        if s and s ~= "" then
                            activeSeries = s
                            break
                        end
                    end
                end
            end

            if not activeSeries then
                if next(espCache) ~= nil then
                    clearESP()
                end
            else
                local targetCopies = getTargetCopies()
                local placedCache = {}
                local placed = getPlacedForSeries(activeSeries, placedCache)

                -- สร้างชุดเป้าหมายที่ "ควรมี" แล้ว diff กับของเดิม (สร้างเฉพาะที่ขาด, ลบเฉพาะที่เกิน)
                local desired = {}
                local booksFolder = Workspace:FindFirstChild("Books")
                if booksFolder then
                    for _, book in ipairs(booksFolder:GetChildren()) do
                        if isBookAvailable(book, targetCopies, placedCache) and book:GetAttribute("Series") == activeSeries then
                            desired[book] = "📖 " .. activeSeries
                        end
                    end
                end

                local shelf = findShelfBySeries(activeSeries)
                if shelf then
                    desired[shelf] = string.format("📚 SHELF: %s (%d/%d)", activeSeries, placed, targetCopies)
                end

                for target in pairs(espCache) do
                    if not desired[target] then
                        destroyEspEntry(target)
                    end
                end

                for target, text in pairs(desired) do
                    local color = (target == shelf) and Color3.fromRGB(255, 215, 60) or Color3.fromRGB(80, 255, 140)
                    ensureEsp(target, text, color)
                end
            end
        end
    end
    clearESP()
end)

-- --------------------------------------------------------
-- 8. AUTO UPGRADES (FAST BURST SEQUENTIAL CHECKBOX UPGRADE)
-- --------------------------------------------------------
local SpellsState = nil
pcall(function()
    local states = ReplicatedStorage:FindFirstChild("States")
    local spellsMod = states and states:FindFirstChild("Spells")
    if spellsMod then
        SpellsState = require(spellsMod)
    end
end)

local function getEquippedKitSet(): { [string]: boolean }?
    if not Charm or not SpellsState or not SpellsState.Kit then return nil end
    local kit = Charm.peek(SpellsState.Kit)
    if type(kit) ~= "table" then return nil end
    local set = {}
    for _, id in pairs(kit) do
        if type(id) == "string" then
            set[id] = true
        end
    end
    return set
end

local function upgradeFromOrder(orderList: { string }, checkboxMap: { [string]: boolean }, pointAttr: string, labelPrefix: string, requireInKit: boolean?)
    local points = player:GetAttribute(pointAttr) or 0
    if points <= 0 then return end

    local kitSet = requireInKit and getEquippedKitSet() or nil

    for _ = 1, 15 do
        points = player:GetAttribute(pointAttr) or 0
        if points <= 0 or not Config.AutoUpgrade or not ScriptInstance.Running then break end

        local upgradedAny = false
        for _, upgradeId in ipairs(orderList) do
            if checkboxMap[upgradeId] and (not kitSet or kitSet[upgradeId]) then
                local info = UpgradesConfig.ById[upgradeId]
                if info then
                    local currentLevel = player:GetAttribute(UpgradesConfig.LevelAttributePrefix .. upgradeId) or 0
                    local maxLevel = info.MaxLevel or 15
                    if currentLevel < maxLevel then
                        local ok, res = pcall(function()
                            return Network.upgrade.call(upgradeId, false)
                        end)
                        if ok and type(res) == "table" and res.status == "Ok" then
                            print(string.format("[Clean Magic] Upgraded %s: %s (Lv.%d)", labelPrefix, info.Name, currentLevel + 1))
                            upgradedAny = true
                            break
                        elseif ok and type(res) == "table" and (res.status == "NoPoints" or res.status == "Max") then
                            -- ถ้าแต้มหมดแล้วให้หยุดรอบนี้
                            if res.status == "NoPoints" then break end
                        end
                        -- กรณี Busy / Locked: ข้ามไปลองตัวถัดไปแทนการค้าง
                    end
                end
            end
        end
        if not upgradedAny then break end
    end
end

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait(Config.AutoUpgrade and 0.08 or 0.25)
        if Config.AutoUpgrade and Network and Network.upgrade and UpgradesConfig then
            upgradeFromOrder(Config.PowerUpOrder, Config.PowerUpCheckboxes, "UpgradePoints", "Power-Up", false)
            upgradeFromOrder(Config.SpellOrder, Config.SpellCheckboxes, "SpellPoints", "Spell", true)
        end
    end
end)

-- --------------------------------------------------------
-- 8.1 AUTO CLAIM (Pass / Group / Daily) — เซิร์ฟเวอร์ตอบ Busy/NotYet เมื่อยังไม่พร้อม
-- --------------------------------------------------------
task.spawn(function()
    local CLAIM_REMOTES = { "claimPassAll", "claimGroupBonus", "claimDaily" }
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait(2)
        if Config.AggressiveMode and Network then
            for _, name in ipairs(CLAIM_REMOTES) do
                local remote = Network[name]
                if type(remote) == "table" and type(remote.call) == "function" then
                    local ok, res = pcall(function()
                        return remote.call()
                    end)
                    if ok and type(res) == "table" and res.status == "Ok" then
                        print("[Clean Magic] Claimed: " .. name)
                    end
                end
            end
        end
    end
end)

local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

-- ค้นหาและดึงสกิลที่ติดตั้งอยู่ใน Loadout (Slot 1-6)
local function getEquippedSkills(): {{ id: string, name: string, slot: number, isPassive: boolean, btn: GuiButton? }}
    local result = {}
    local seen = {}

    -- วิธีที่ 1 (แม่นยำ 100%): อ่านตรงจาก States.Spells.Kit
    if Charm then
        pcall(function()
            local states = ReplicatedStorage:FindFirstChild("States")
            local spellsMod = states and states:FindFirstChild("Spells")
            local spellsSt = spellsMod and require(spellsMod)
            if spellsSt and spellsSt.Kit then
                local kit = Charm.peek(spellsSt.Kit)
                if type(kit) == "table" then
                    for slot = 1, 6 do
                        local sId = kit[slot]
                        if type(sId) == "string" and not seen[sId] then
                            seen[sId] = true
                            local info = UpgradesConfig and UpgradesConfig.ById[sId]
                            local isPass = (info and (info.Type == "Passive" or info.IsPassive)) or false
                            table.insert(result, {
                                id = sId,
                                name = info and info.Name or sId,
                                slot = slot,
                                isPassive = isPass,
                                btn = nil
                            })
                        end
                    end
                end
            end
        end)
    end

    -- วิธีที่ 2 (Fallback): ตรวจสอบจาก Charm / WizardState
    if #result == 0 and Charm and WizardState then
        pcall(function()
            for _, stateKey in ipairs({"Resolved", "Spells", "Loadout", "Equipped", "Skills"}) do
                local s = WizardState[stateKey]
                if s then
                    local data = Charm.peek(s)
                    if type(data) == "table" then
                        local list = data.Spells or data.Equipped or data.Skills or data.Loadout or data
                        if type(list) == "table" then
                            local slotIdx = 1
                            for k, v in pairs(list) do
                                local sId = (type(v) == "string" and v) or (type(v) == "table" and (v.Id or v.Name or v.SpellId)) or (type(k) == "string" and k)
                                if sId and not seen[sId] then
                                    local info = UpgradesConfig and UpgradesConfig.ById[sId]
                                    if info or table.find(ALL_SPELL_IDS, sId) then
                                        seen[sId] = true
                                        local isPass = (info and (info.Type == "Passive" or info.IsPassive)) or false
                                        table.insert(result, {
                                            id = sId,
                                            name = info and info.Name or sId,
                                            slot = tonumber(k) or slotIdx,
                                            isPassive = isPass,
                                            btn = nil
                                        })
                                        slotIdx += 1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
    end

    -- วิธีที่ 2: ตรวจจับจาก PlayerGui (ตรวจดูปุ่มสกิลบนจอจริง)
    local pGui = player:FindFirstChild("PlayerGui")
    if pGui then
        pcall(function()
            for _, g in ipairs(pGui:GetDescendants()) do
                if g:IsA("GuiButton") and g.Visible and g.Parent and g.Parent.Visible then
                    local lowName = g.Name:lower()
                    local matchedId = nil

                    for _, entry in ipairs(SPELL_LOWER_LIST) do
                        if not seen[entry.id] and lowName:find(entry.lower, 1, true) then
                            matchedId = entry.id
                            break
                        end
                    end

                    if not matchedId then
                        local tl = g:FindFirstChild("TextLabel")
                        if tl and tl:IsA("TextLabel") then
                            local lowText = tl.Text:lower()
                            for _, entry in ipairs(SPELL_LOWER_LIST) do
                                if not seen[entry.id] and lowText:find(entry.lower, 1, true) then
                                    matchedId = entry.id
                                    break
                                end
                            end
                        end
                    end

                    if matchedId then
                        seen[matchedId] = true
                        local info = UpgradesConfig and UpgradesConfig.ById[matchedId]
                        local isPass = (info and (info.Type == "Passive" or info.IsPassive)) or false
                        table.insert(result, {
                            id = matchedId,
                            name = info and info.Name or matchedId,
                            slot = #result + 1,
                            isPassive = isPass,
                            btn = g
                        })
                    end
                end
            end
        end)
    end

    return result
end

-- --------------------------------------------------------
-- 8.1 EQUIPPED SKILL CACHE (สแกน PlayerGui เฉพาะตอนจำเป็น)
-- --------------------------------------------------------
local equippedSkills = {}
local equippedStamp = -math.huge
local skillOrderMap = {}

local function rebuildSkillOrderMap()
    table.clear(skillOrderMap)
    for idx, id in ipairs(Config.AutoSkillOrder or {}) do
        skillOrderMap[id] = idx
    end
end

local function refreshEquippedSkills()
    equippedSkills = getEquippedSkills()
    equippedStamp = os.clock()
end

rebuildSkillOrderMap()

player.CharacterAdded:Connect(function()
    equippedStamp = -math.huge
end)

-- กดปุ่มคีย์บอร์ดจำลองสำหรับใช้สกิล (รองรับทั้ง VirtualInputManager, Mouse Aim Raycast และ Remote)
local function triggerSkillSlot(slot: number, spellId: string?, targetShelf: BasePart?)
    -- 1. พยายามยิงผ่าน Remote ตรงๆ ก่อนหากมี Remote เกี่ยวกับสกิล
    if Network and spellId then
        pcall(function()
            for _, fnName in ipairs({"castSpell", "useSpell", "activateSpell", "spell", "cast", "useCharm"}) do
                if Network[fnName] and typeof(Network[fnName].call) == "function" then
                    if targetShelf then
                        Network[fnName].call(spellId, targetShelf)
                        Network[fnName].call(targetShelf)
                        Network[fnName].call(targetShelf.Position)
                    else
                        Network[fnName].call(spellId)
                    end
                    return
                end
            end
        end)
    end

    -- 2. เล็ง Camera และหันเมาส์เข้าสู่กึ่งกลางตู้ เพื่อให้เกมตรวจจับ Cursor อยู่บนตู้
    local camera = Workspace.CurrentCamera
    if camera and targetShelf then
        pcall(function()
            local targetPos = targetShelf.Position + Vector3.new(0, 1.5, 0)
            local root = getRootPart()
            if root then
                root.CFrame = CFrame.new(root.Position, Vector3.new(targetPos.X, root.Position.Y, targetPos.Z))
            end
            camera.CFrame = CFrame.new(camera.CFrame.Position, targetPos)
            
            -- จำลองตำแหน่งเมาส์ตรงกลางหน้าจอที่เล็งตู้
            if VirtualInputManager then
                local viewport = camera.ViewportSize
                local midX = viewport.X / 2
                local midY = viewport.Y / 2
                VirtualInputManager:SendMouseMoveEvent(midX, midY, game)
            end
        end)
    end

    -- 3. จำลองการกดปุ่มตัวเลข 1-6 (หรือคลิกปุ่มบนหน้าจอ)
    local keyCodes = {
        [1] = Enum.KeyCode.One,
        [2] = Enum.KeyCode.Two,
        [3] = Enum.KeyCode.Three,
        [4] = Enum.KeyCode.Four,
        [5] = Enum.KeyCode.Five,
        [6] = Enum.KeyCode.Six
    }
    local kc = keyCodes[slot]
    if kc and VirtualInputManager then
        pcall(function()
            VirtualInputManager:SendKeyEvent(true, kc, false, game)
            task.wait(0.03)
            VirtualInputManager:SendKeyEvent(false, kc, false, game)
        end)
    end

    -- 4. หากเป็นสกิลที่ต้องคลิกเป้าหมาย (เช่น Shelf Fill Charm) ให้ส่ง Mouse Click ยืนยันที่ตู้ด้วย
    if targetShelf and VirtualInputManager and camera then
        pcall(function()
            task.wait(0.04)
            local viewport = camera.ViewportSize
            local midX = viewport.X / 2
            local midY = viewport.Y / 2
            VirtualInputManager:SendMouseButtonEvent(midX, midY, 0, true, game, 1)
            task.wait(0.03)
            VirtualInputManager:SendMouseButtonEvent(midX, midY, 0, false, game, 1)
        end)
    end
end

-- หาตู้ที่ไม่มีหนังสือ (0 เล่ม) หรือมีหนังสือน้อยที่สุดเสมอ เพื่อเล็งใช้ Shelf Fill Charm
local recentShelfFilled: { [Instance]: number } = setmetatable({}, { __mode = "k" })

local function getLowestShelf(): BasePart?
    local shelves = getShelves()
    local bestShelf = nil
    local minPlaced = math.huge
    local targetCopies = getTargetCopies()
    local placedCache = {}
    local now = os.clock()

    for _, sh in ipairs(shelves) do
        local series = sh:GetAttribute("Series")
        if series then
            local lastFill = recentShelfFilled[sh]
            if not lastFill or (now - lastFill) > 2.0 then
                local placed = getPlacedForSeries(series, placedCache)
                if placed < targetCopies then
                    if placed < minPlaced or (placed == minPlaced and series ~= currentTargetSeries) then
                        minPlaced = placed
                        bestShelf = sh
                    end
                end
            end
        end
    end
    return bestShelf
end

-- --------------------------------------------------------
-- 9. AUTO SKILL ACTIVE THREAD (Direct Network.castSpell.call ขนานขณะฟาร์ม)
-- --------------------------------------------------------
local localSpellReadyAt: { [string]: number } = {}
local castSpellTimes: { number } = {}
local CAST_QUOTA_LIMIT = 4

local function getSpellReadyAt(spellId: string): number
    local ready = localSpellReadyAt[spellId] or 0
    if Charm and SpellsState and SpellsState.ReadyAt then
        local map = Charm.peek(SpellsState.ReadyAt)
        if type(map) == "table" and type(map[spellId]) == "number" then
            ready = math.max(ready, map[spellId])
        end
    end
    return ready
end

local function syncGameReadyAt(spellId: string, readyTime: number?)
    if Charm and SpellsState and SpellsState.ReadyAt then
        pcall(function()
            local cur = Charm.peek(SpellsState.ReadyAt)
            local nextMap = type(cur) == "table" and table.clone(cur) or {}
            nextMap[spellId] = readyTime
            SpellsState.ReadyAt(nextMap)
        end)
    end
end

local function castSpellDirect(spellId: string, pos: Vector3?, target: Instance?): string?
    if not Network or not Network.castSpell or type(Network.castSpell.call) ~= "function" then
        return nil
    end
    local avail = getQuotaAvailable(castSpellTimes, CAST_QUOTA_LIMIT)
    if avail <= 0 then
        return "Quota"
    end
    recordQuota(castSpellTimes, 1)
    local ok, res = pcall(function()
        return Network.castSpell.call(spellId, pos, target)
    end)
    if not ok or type(res) ~= "table" then return nil end
    if res.status == "Cooldown" and type(res.remaining) == "number" then
        local t = os.clock() + res.remaining
        localSpellReadyAt[spellId] = t
        syncGameReadyAt(spellId, t)
    elseif res.status == "Ok" then
        local cd = type(res.cooldown) == "number" and res.cooldown or 1.0
        local t = os.clock() + cd
        if spellId == "Echo" then
            -- Echo รีเซ็ตคูลดาวน์สกิลอื่นทั้งหมดทันที: ล้าง cache คูลดาวน์ของสกิลอื่นเพื่อยิง ShelfFill ซ้ำ 0ms!
            table.clear(localSpellReadyAt)
            localSpellReadyAt["Echo"] = t
            if Charm and SpellsState and SpellsState.ReadyAt then
                pcall(function()
                    SpellsState.ReadyAt({ Echo = t })
                end)
            end
            print(string.format("[Clean Magic] Auto Skill: Echo (Refreshed all cooldowns, CD %.0fs)", cd))
        else
            localSpellReadyAt[spellId] = t
            syncGameReadyAt(spellId, t)
            local targetName = (target and target:GetAttribute("Series")) or ""
            print(string.format("[Clean Magic] Auto Skill: %s %s (CD %.0fs)", spellId, targetName ~= "" and ("-> " .. targetName) or "", cd))
        end
    elseif res.status == "Locked" then
        localSpellReadyAt[spellId] = os.clock() + 2.0
    elseif res.status == "Busy" then
        localSpellReadyAt[spellId] = os.clock() + 0.15
    end
    return res.status
end

local function castShelfFillFast(root: BasePart?): boolean
    local targetShelf = getLowestShelf()
    if not targetShelf then return false end
    local st = castSpellDirect("ShelfFill", targetShelf.Position, targetShelf)
    if st == "Ok" then
        recentShelfFilled[targetShelf] = os.clock()
        return true
    elseif st == "TooFar" and root then
        local savedCF = root.CFrame
        acquireWarpLock()
        local okWarp = false
        pcall(function()
            root.CFrame = getShelfFrontCFrame(targetShelf)
            task.wait(0.14)
            local st2 = castSpellDirect("ShelfFill", targetShelf.Position, targetShelf)
            if st2 == "Ok" then
                recentShelfFilled[targetShelf] = os.clock()
                okWarp = true
            end
            root.CFrame = savedCF
        end)
        releaseWarpLock()
        return okWarp
    end
    return false
end

task.spawn(function()
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait(Config.AutoSkill and 0.03 or 0.25)
        if Config.AutoSkill then
            if os.clock() - equippedStamp > 5 then
                refreshEquippedSkills()
            end

            local equipped = equippedSkills
            if #equipped > 0 then
                table.sort(equipped, function(a, b)
                    return (skillOrderMap[a.id] or 999) < (skillOrderMap[b.id] or 999)
                end)

                local now = os.clock()
                for _, sk in ipairs(equipped) do
                    if not Config.AutoSkill or not ScriptInstance.Running or _G.CleanMagic_CurrentToken ~= currentToken then break end
                    local isChecked = Config.AutoSkillCheckboxes[sk.id]
                    if isChecked and not sk.isPassive and now >= getSpellReadyAt(sk.id) then
                        local root = getRootPart()
                        if sk.id == "ShelfFill" then
                            castShelfFillFast(root)
                        elseif sk.id == "Echo" then
                            local st = castSpellDirect("Echo", root and root.Position or nil, nil)
                            -- หลัง Echo รีเซ็ตคูลดาวน์สำเร็จ ให้ยิง ShelfFill ซ้ำทันที 0ms ในรอบเดียวกัน!
                            if st == "Ok" and Config.AutoSkillCheckboxes["ShelfFill"] then
                                castShelfFillFast(root)
                            end
                        else
                            local st = castSpellDirect(sk.id, root and root.Position or nil, nil)
                            if not st then
                                triggerSkillSlot(sk.slot, sk.id, nil)
                            end
                        end
                    end
                end
            end
        end
    end
end)

-- --------------------------------------------------------
-- 8. CREATE UI WINDOW WITH BEHIND THE DARK LIB
-- --------------------------------------------------------
Window = Library:CreateWindow({
    Title = "CLEAN THE MAGIC",
    Name = GUI_NAME,
    Size = UDim2.fromOffset(660, 480),
    OnUnload = function()
        ScriptInstance.Running = false
        Config.AutoFarm = false
        Config.AutoGems = false
        Config.AutoUpgrade = false
        Config.AutoSkill = false
        configDirty = false
        writeConfigNow()
        pcall(clearESP)
        local root = getRootPart()
        if root then root.Anchored = false end
    end
})

local mainTab = Window:CreateTab("Main")
local extraTab = Window:CreateTab("ESP & Skills")

ScriptInstance.Cleanup = function()
    pcall(function()
        if Window.Gui then Window.Gui:Destroy() end
    end)
    pcall(clearESP)
    configDirty = false
    writeConfigNow()
    local root = getRootPart()
    if root then root.Anchored = false end
end

pcall(function()
    if Window and Window.BlackoutFrame then
        is3DOffState = (Window.BlackoutFrame.Visible == true)
        Window.BlackoutFrame:GetPropertyChangedSignal("Visible"):Connect(function()
            is3DOffState = (Window.BlackoutFrame.Visible == true)
        end)
    end
end)

local leftCol = mainTab:GetColumn("Left")
local rightCol = mainTab:GetColumn("Right")

-- --------------------------------------------------------
-- คอลัมน์ซ้าย: TOGGLES & AUTOMATION CONTROLS
-- --------------------------------------------------------
-- 1. Main Toggle: Auto Books
mainTab:CreateToggle("Left", "Auto Farm (Books)", 0, {
    On = Color3.fromRGB(0, 230, 150),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoFarm, function(enabled)
    Config.AutoFarm = enabled
    saveConfig()
    local root = getRootPart()
    if not enabled and not Config.AutoGems and root then
        root.Anchored = false
    end
    print("[Clean Magic] Auto Books Farm:", enabled and "ON" or "OFF")
end)

-- 2. Toggle: Auto Gems (แยกปุ่มอิสระ)
mainTab:CreateToggle("Left", "Auto Collect Gems", 46, {
    On = Color3.fromRGB(80, 200, 255),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoGems, function(enabled)
    Config.AutoGems = enabled
    saveConfig()
    print("[Clean Magic] Auto Collect Gems:", enabled and "ON" or "OFF")
end)

-- 3. Toggle: Dynamic Book ESP (ถือเล่มไหนขึ้นเฉพาะซีรีส์นั้น)
extraTab:CreateToggle("Left", "Dynamic Book & Shelf ESP", 0, {
    On = Color3.fromRGB(150, 100, 255),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.BookESP, function(enabled)
    Config.BookESP = enabled
    saveConfig()
    if not enabled then
        local ef = Workspace:FindFirstChild("CleanMagic_DynamicESP")
        if ef then ef:ClearAllChildren() end
    end
    print("[Clean Magic] Dynamic Book ESP:", enabled and "ON" or "OFF")
end)

-- 4. Toggle: Auto Upgrade Master
extraTab:CreateToggle("Left", "Auto Upgrade (Points)", 46, {
    On = Color3.fromRGB(255, 170, 40),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoUpgrade, function(enabled)
    Config.AutoUpgrade = enabled
    saveConfig()
    print("[Clean Magic] Auto Upgrade Master:", enabled and "ON" or "OFF")
end)

-- 5. Toggle: Auto Skill (Cast Equipped Skills)
extraTab:CreateToggle("Left", "Auto Use Skills (Equipped)", 92, {
    On = Color3.fromRGB(240, 90, 140),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AutoSkill, function(enabled)
    Config.AutoSkill = enabled
    saveConfig()
    print("[Clean Magic] Auto Use Skills:", enabled and "ON" or "OFF")
end)

-- 6. Toggle: Aggressive Pipeline (ยิง remote ขนาน + ไม่วาร์ป = เร็วสุด)
mainTab:CreateToggle("Left", "Aggressive Pipeline (Fastest)", 92, {
    On = Color3.fromRGB(255, 90, 60),
    Off = Color3.fromRGB(120, 120, 130)
}, Config.AggressiveMode, function(enabled)
    Config.AggressiveMode = enabled
    saveConfig()
    print("[Clean Magic] Aggressive Pipeline:", enabled and "ON" or "OFF")
end)

-- 7. ปุ่มซ้าย-ขวา: Next Run | Lobby (3D Cartoon Style เหมือน BehindTheDarkLib + ขอบเขียว ON / ขอบแดง OFF)
if Config.AfterRunChoice ~= "NextRun" and Config.AfterRunChoice ~= "Lobby" then
    Config.AfterRunChoice = "NextRun"
end

local afterRunRow = Instance.new("Frame")
afterRunRow.Size = UDim2.new(1, 0, 0, 44)
afterRunRow.Position = UDim2.fromOffset(0, 142)
afterRunRow.BackgroundTransparency = 1
afterRunRow.Parent = leftCol

local GREEN_BORDER = Color3.fromRGB(0, 235, 130)
local RED_BORDER = Color3.fromRGB(240, 65, 85)

local function create3DCartoonHalfBtn(name: string, text: string, xScale: number, xOff: number)
    local shadow = Instance.new("Frame")
    shadow.Size = UDim2.new(0.5, -4, 0, 44)
    shadow.Position = UDim2.new(xScale, xOff, 0, 0)
    shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    shadow.BorderSizePixel = 0
    shadow.ZIndex = 10
    shadow.Parent = afterRunRow
    Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 14)

    local rim = Instance.new("Frame")
    rim.Size = UDim2.new(1, 0, 0, 41)
    rim.Position = UDim2.fromOffset(0, 0)
    rim.BackgroundColor3 = Color3.fromRGB(120, 70, 180)
    rim.BorderSizePixel = 0
    rim.ZIndex = 11
    rim.Parent = shadow
    Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 14)

    local rimStroke = Instance.new("UIStroke")
    rimStroke.Thickness = 3
    rimStroke.Color = RED_BORDER
    rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    rimStroke.Parent = rim

    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = UDim2.new(1, -6, 1, -5)
    btn.Position = UDim2.fromOffset(3, 2)
    btn.BackgroundColor3 = Color3.fromRGB(130, 82, 200)
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Text = ""
    btn.ClipsDescendants = true
    btn.ZIndex = 12
    btn.Parent = rim
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 11)

    local gloss = Instance.new("Frame")
    gloss.Size = UDim2.new(1, -8, 0.42, 0)
    gloss.Position = UDim2.fromOffset(4, 2)
    gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    gloss.BackgroundTransparency = 0.74
    gloss.BorderSizePixel = 0
    gloss.ZIndex = 13
    gloss.Parent = btn
    Instance.new("UICorner", gloss).CornerRadius = UDim.new(0, 9)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1, 1)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.FredokaOne
    lbl.TextSize = 13
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.Text = text
    lbl.ZIndex = 14
    lbl.Parent = btn

    local lblStroke = Instance.new("UIStroke")
    lblStroke.Thickness = 2.2
    lblStroke.Color = Color3.fromRGB(22, 5, 36)
    lblStroke.Parent = lbl

    return btn, rim, rimStroke
end

local nextRunBtn, nextRunRim, nextRunStroke = create3DCartoonHalfBtn("AfterRun_NextRun", "Next Run", 0, 0)
local lobbyBtn, lobbyRim, lobbyStroke = create3DCartoonHalfBtn("AfterRun_Lobby", "Lobby", 0.5, 4)

local function updateAfterRunButtons()
    local isNext = Config.AutoAfterRun and Config.AfterRunChoice == "NextRun"
    local isLobby = Config.AutoAfterRun and Config.AfterRunChoice == "Lobby"

    nextRunStroke.Color = isNext and GREEN_BORDER or RED_BORDER
    nextRunRim.BackgroundColor3 = isNext and Color3.fromRGB(30, 130, 85) or Color3.fromRGB(115, 45, 70)
    nextRunBtn.BackgroundColor3 = isNext and Color3.fromRGB(45, 170, 110) or Color3.fromRGB(140, 75, 185)

    lobbyStroke.Color = isLobby and GREEN_BORDER or RED_BORDER
    lobbyRim.BackgroundColor3 = isLobby and Color3.fromRGB(30, 130, 85) or Color3.fromRGB(115, 45, 70)
    lobbyBtn.BackgroundColor3 = isLobby and Color3.fromRGB(45, 170, 110) or Color3.fromRGB(140, 75, 185)
end

nextRunBtn.Activated:Connect(function()
    if Config.AutoAfterRun and Config.AfterRunChoice == "NextRun" then
        Config.AutoAfterRun = false
    else
        Config.AutoAfterRun = true
        Config.AfterRunChoice = "NextRun"
    end
    updateAfterRunButtons()
    saveConfig()
    print("[Clean Magic] Auto After-Run:", Config.AutoAfterRun and "NextRun (ON)" or "OFF")
end)

lobbyBtn.Activated:Connect(function()
    if Config.AutoAfterRun and Config.AfterRunChoice == "Lobby" then
        Config.AutoAfterRun = false
    else
        Config.AutoAfterRun = true
        Config.AfterRunChoice = "Lobby"
    end
    updateAfterRunButtons()
    saveConfig()
    print("[Clean Magic] Auto After-Run:", Config.AutoAfterRun and "Lobby (ON)" or "OFF")
end)

updateAfterRunButtons()

-- ลูปตรวจจับจบแมตช์และส่งคำสั่ง NextRun หรือ Lobby อัตโนมัติ
task.spawn(function()
    local afterRunSent = false
    while ScriptInstance.Running and _G.CleanMagic_CurrentToken == currentToken do
        task.wait(0.5)
        if Charm and LibraryState then
            local phase = LibraryState.Phase and Charm.peek(LibraryState.Phase)
            local finished = LibraryState.FinishedSeconds and Charm.peek(LibraryState.FinishedSeconds)
            local returnAt = LibraryState.ReturnAt and Charm.peek(LibraryState.ReturnAt)

            if phase == "Sorting" and finished == nil and returnAt == nil then
                afterRunSent = false
            elseif Config.AutoAfterRun and not afterRunSent and Network and Network.chooseAfterRun then
                local choice = (Config.AfterRunChoice == "Lobby") and "Lobby" or "NextRun"
                local ok, res = pcall(function()
                    return Network.chooseAfterRun.call(choice)
                end)
                if ok and (res == nil or (type(res) == "table" and (res.status == "Ok" or res.status == "Already"))) then
                    afterRunSent = true
                    print("[Clean Magic] Auto After-Run sent:", choice)
                end
            end
        end
    end
end)


-- --------------------------------------------------------
-- คอลัมน์ขวา: TABBED PANEL (POWER-UPS | SPELLS | AUTO SKILLS)
-- ไม่ล้นขอบจอ + ปรับ Checkbox และเรียงลำดับ ▲/▼ ได้ครบทุกหมวด
-- --------------------------------------------------------
local activeRightTab = "PowerUps" -- "PowerUps" | "Spells" | "Skills"

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, 0, 0, 34)
tabBar.Position = UDim2.fromOffset(0, 0)
tabBar.BackgroundTransparency = 1
tabBar.Parent = rightCol

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabBar

local tabButtons: { [string]: TextButton } = {}
local TAB_DEFS = {
    { id = "PowerUps", label = "Power-Ups", color = Color3.fromRGB(55, 175, 105) },
    { id = "Spells", label = "Spells", color = Color3.fromRGB(220, 145, 45) },
    { id = "Skills", label = "Auto Skills", color = Color3.fromRGB(220, 75, 125) },
}

local subBar = Instance.new("Frame")
subBar.Size = UDim2.new(1, 0, 0, 28)
subBar.Position = UDim2.fromOffset(0, 38)
subBar.BackgroundTransparency = 1
subBar.Parent = rightCol

local subTitle = Instance.new("TextLabel")
subTitle.Size = UDim2.new(1, -134, 1, 0)
subTitle.BackgroundTransparency = 1
subTitle.Font = Enum.Font.FredokaOne
subTitle.TextSize = 11.5
subTitle.TextColor3 = Color3.fromRGB(235, 225, 255)
subTitle.TextXAlignment = Enum.TextXAlignment.Left
subTitle.Text = "Top-Down Sequential Order"
subTitle.Parent = subBar

local function makeHeaderMiniBtn(text: string, xOff: number, bg: Color3, cb: () -> ())
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(62, 24)
    b.Position = UDim2.new(1, xOff, 0.5, -12)
    b.BackgroundColor3 = bg
    b.BorderSizePixel = 0
    b.Font = Enum.Font.FredokaOne
    b.TextSize = 10.5
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Text = text
    b.Parent = subBar
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.Activated:Connect(cb)
    return b
end

local panelScroll = Instance.new("ScrollingFrame")
panelScroll.Size = UDim2.new(1, 0, 1, -72)
panelScroll.Position = UDim2.fromOffset(0, 70)
panelScroll.BackgroundColor3 = Color3.fromRGB(28, 10, 44)
panelScroll.BorderSizePixel = 0
panelScroll.ScrollBarThickness = 5
panelScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
panelScroll.CanvasSize = UDim2.fromOffset(0, 0)
panelScroll.Parent = rightCol
Instance.new("UICorner", panelScroll).CornerRadius = UDim.new(0, 10)

local panelStroke = Instance.new("UIStroke")
panelStroke.Thickness = 2
panelStroke.Color = Color3.fromRGB(60, 24, 96)
panelStroke.Parent = panelScroll

local panelPad = Instance.new("UIPadding")
panelPad.PaddingTop = UDim.new(0, 6)
panelPad.PaddingBottom = UDim.new(0, 6)
panelPad.PaddingLeft = UDim.new(0, 6)
panelPad.PaddingRight = UDim.new(0, 6)
panelPad.Parent = panelScroll

local panelLayout = Instance.new("UIListLayout")
panelLayout.Padding = UDim.new(0, 4)
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.Parent = panelScroll

local renderActiveTab: () -> ()

local function createOrderRow(
    idx: number,
    total: number,
    displayName: string,
    tagText: string,
    checked: boolean,
    accentColor: Color3,
    onToggle: (boolean) -> (),
    onMove: (number) -> ()
)
    local row = Instance.new("Frame")
    row.LayoutOrder = idx
    row.Size = UDim2.new(1, -6, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(48, 22, 74)
    row.BorderSizePixel = 0
    row.Parent = panelScroll
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

    local boxBtn = Instance.new("TextButton")
    boxBtn.Size = UDim2.fromOffset(18, 18)
    boxBtn.Position = UDim2.new(0, 7, 0.5, -9)
    boxBtn.BackgroundColor3 = checked and accentColor or Color3.fromRGB(24, 10, 38)
    boxBtn.BorderSizePixel = 0
    boxBtn.Text = checked and "✓" or ""
    boxBtn.TextColor3 = Color3.fromRGB(16, 3, 26)
    boxBtn.TextSize = 12
    boxBtn.Font = Enum.Font.FredokaOne
    boxBtn.Parent = row
    Instance.new("UICorner", boxBtn).CornerRadius = UDim.new(0, 5)

    local curState = checked
    boxBtn.Activated:Connect(function()
        curState = not curState
        boxBtn.BackgroundColor3 = curState and accentColor or Color3.fromRGB(24, 10, 38)
        boxBtn.Text = curState and "✓" or ""
        onToggle(curState)
    end)

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -80, 1, 0)
    nameLbl.Position = UDim2.fromOffset(30, 0)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Font = Enum.Font.FredokaOne
    nameLbl.TextSize = 11
    nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.Text = string.format("%s %s", displayName, tagText)
    nameLbl.Parent = row

    if idx > 1 then
        local upBtn = Instance.new("TextButton")
        upBtn.Size = UDim2.fromOffset(20, 20)
        upBtn.Position = UDim2.new(1, -46, 0.5, -10)
        upBtn.BackgroundColor3 = Color3.fromRGB(80, 42, 118)
        upBtn.BorderSizePixel = 0
        upBtn.Text = "▲"
        upBtn.TextColor3 = Color3.fromRGB(255, 225, 95)
        upBtn.TextSize = 10
        upBtn.Font = Enum.Font.FredokaOne
        upBtn.Parent = row
        Instance.new("UICorner", upBtn).CornerRadius = UDim.new(0, 4)
        upBtn.Activated:Connect(function() onMove(-1) end)
    end

    if idx < total then
        local downBtn = Instance.new("TextButton")
        downBtn.Size = UDim2.fromOffset(20, 20)
        downBtn.Position = UDim2.new(1, -23, 0.5, -10)
        downBtn.BackgroundColor3 = Color3.fromRGB(80, 42, 118)
        downBtn.BorderSizePixel = 0
        downBtn.Text = "▼"
        downBtn.TextColor3 = Color3.fromRGB(255, 225, 95)
        downBtn.TextSize = 10
        downBtn.Font = Enum.Font.FredokaOne
        downBtn.Parent = row
        Instance.new("UICorner", downBtn).CornerRadius = UDim.new(0, 4)
        downBtn.Activated:Connect(function() onMove(1) end)
    end
end

local function swapOrder(list: { string }, idx: number, delta: number)
    local targetIdx = idx + delta
    if targetIdx >= 1 and targetIdx <= #list then
        list[idx], list[targetIdx] = list[targetIdx], list[idx]
        saveConfig()
        renderActiveTab()
    end
end

local function prepareAutoSkillDefaults(equipped: { any })
    local orderChanged = false
    for _, sk in ipairs(equipped) do
        if Config.AutoSkillCheckboxes[sk.id] == nil then
            Config.AutoSkillCheckboxes[sk.id] = FAST_AUTO_SKILL_DEFAULTS[sk.id] or false
            orderChanged = true
        end
        if not table.find(Config.AutoSkillOrder, sk.id) then
            -- วาง Echo ไว้ล่างสุดเสมอถ้ายังไม่ได้จัดลำดับ
            if sk.id == "Echo" then
                table.insert(Config.AutoSkillOrder, sk.id)
            else
                local echoPos = table.find(Config.AutoSkillOrder, "Echo")
                if echoPos then
                    table.insert(Config.AutoSkillOrder, echoPos, sk.id)
                else
                    table.insert(Config.AutoSkillOrder, sk.id)
                end
            end
            orderChanged = true
        end
    end
    if orderChanged then
        saveConfig()
    end
    rebuildSkillOrderMap()
end

renderActiveTab = function()
    for _, c in ipairs(panelScroll:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end

    for _, def in ipairs(TAB_DEFS) do
        local tb = tabButtons[def.id]
        if tb then
            local isSel = (activeRightTab == def.id)
            tb.BackgroundColor3 = isSel and def.color or Color3.fromRGB(54, 24, 82)
            tb.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(190, 175, 215)
        end
    end

    if activeRightTab == "PowerUps" then
        subTitle.Text = "Power-Ups (Top-Down Max)"
        local list = Config.PowerUpOrder
        for idx, id in ipairs(list) do
            local info = UpgradesConfig and UpgradesConfig.ById[id]
            local name = info and info.Name or id
            local lv = UpgradesConfig and (player:GetAttribute(UpgradesConfig.LevelAttributePrefix .. id) or 0) or 0
            local maxLv = info and info.MaxLevel or 15
            createOrderRow(
                idx, #list, name, string.format("[Lv.%d/%d]", lv, maxLv),
                Config.PowerUpCheckboxes[id] or false,
                Color3.fromRGB(75, 215, 140),
                function(state)
                    Config.PowerUpCheckboxes[id] = state
                    saveConfig()
                end,
                function(delta)
                    swapOrder(list, idx, delta)
                end
            )
        end
    elseif activeRightTab == "Spells" then
        subTitle.Text = "Spells Upgrade (Top-Down)"
        local list = Config.SpellOrder
        for idx, id in ipairs(list) do
            local info = UpgradesConfig and UpgradesConfig.ById[id]
            local name = info and info.Name or id
            local lv = UpgradesConfig and (player:GetAttribute(UpgradesConfig.LevelAttributePrefix .. id) or 0) or 0
            local maxLv = info and info.MaxLevel or 15
            createOrderRow(
                idx, #list, name, string.format("[Lv.%d/%d]", lv, maxLv),
                Config.SpellCheckboxes[id] or false,
                Color3.fromRGB(255, 175, 50),
                function(state)
                    Config.SpellCheckboxes[id] = state
                    saveConfig()
                end,
                function(delta)
                    swapOrder(list, idx, delta)
                end
            )
        end
    else
        subTitle.Text = "Equipped Skills (Cast Order)"
        refreshEquippedSkills()
        local equipped = equippedSkills
        prepareAutoSkillDefaults(equipped)

        table.sort(equipped, function(a, b)
            return (skillOrderMap[a.id] or 999) < (skillOrderMap[b.id] or 999)
        end)

        if #equipped == 0 then
            local emptyLbl = Instance.new("TextLabel")
            emptyLbl.Size = UDim2.new(1, -12, 0, 50)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Font = Enum.Font.FredokaOne
            emptyLbl.TextSize = 11.5
            emptyLbl.TextColor3 = Color3.fromRGB(200, 180, 220)
            emptyLbl.TextWrapped = true
            emptyLbl.Text = "No equipped skills found. Press Refresh when in-match."
            emptyLbl.Parent = panelScroll
            return
        end

        for idx, sk in ipairs(equipped) do
            local tag = sk.isPassive and "[PASSIVE]" or string.format("[Slot %d]", sk.slot)
            createOrderRow(
                idx, #equipped, sk.name, tag,
                Config.AutoSkillCheckboxes[sk.id] or false,
                Color3.fromRGB(240, 90, 140),
                function(state)
                    Config.AutoSkillCheckboxes[sk.id] = state
                    saveConfig()
                end,
                function(delta)
                    local targetIdx = idx + delta
                    if targetIdx >= 1 and targetIdx <= #equipped then
                        local otherId = equipped[targetIdx].id
                        local aIdx = table.find(Config.AutoSkillOrder, sk.id)
                        local bIdx = table.find(Config.AutoSkillOrder, otherId)
                        if aIdx and bIdx then
                            Config.AutoSkillOrder[aIdx], Config.AutoSkillOrder[bIdx] = Config.AutoSkillOrder[bIdx], Config.AutoSkillOrder[aIdx]
                            rebuildSkillOrderMap()
                            saveConfig()
                            renderActiveTab()
                        end
                    end
                end
            )
        end
    end
end

for idx, def in ipairs(TAB_DEFS) do
    local tb = Instance.new("TextButton")
    tb.LayoutOrder = idx
    tb.Size = UDim2.new(0.333, -4, 1, 0)
    tb.BackgroundColor3 = def.color
    tb.BorderSizePixel = 0
    tb.Font = Enum.Font.FredokaOne
    tb.TextSize = 11.5
    tb.TextColor3 = Color3.fromRGB(255, 255, 255)
    tb.Text = def.label
    tb.Parent = tabBar
    Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 8)
    tabButtons[def.id] = tb

    tb.Activated:Connect(function()
        activeRightTab = def.id
        renderActiveTab()
    end)
end

makeHeaderMiniBtn("Best", -128, Color3.fromRGB(130, 85, 215), function()
    if activeRightTab == "PowerUps" then
        Config.PowerUpOrder = table.clone(PURE_POWERUP_DEFAULT)
        for _, id in ipairs(PURE_POWERUP_DEFAULT) do
            Config.PowerUpCheckboxes[id] = true
        end
    elseif activeRightTab == "Spells" then
        Config.SpellOrder = table.clone(ALL_SPELL_IDS)
        for k, v in pairs(DefaultConfig.SpellCheckboxes) do
            Config.SpellCheckboxes[k] = v
        end
    else
        refreshEquippedSkills()
        table.clear(Config.AutoSkillOrder)
        for _, sk in ipairs(equippedSkills) do
            Config.AutoSkillCheckboxes[sk.id] = FAST_AUTO_SKILL_DEFAULTS[sk.id] or false
            if sk.id ~= "Echo" then
                table.insert(Config.AutoSkillOrder, sk.id)
            end
        end
        for _, sk in ipairs(equippedSkills) do
            if sk.id == "Echo" then
                table.insert(Config.AutoSkillOrder, "Echo")
            end
        end
        rebuildSkillOrderMap()
    end
    saveConfig()
    renderActiveTab()
end)

makeHeaderMiniBtn("Refresh", -62, Color3.fromRGB(70, 40, 105), function()
    renderActiveTab()
end)

-- เตรียมค่าเริ่มต้นของ Auto Skill ทันทีที่โหลดสคริปต์ (แม้ยังไม่เปิดแท็บ Skills)
refreshEquippedSkills()
prepareAutoSkillDefaults(equippedSkills)
renderActiveTab()

print("[BehindTheDark] Clean the Magic Library (In-Match Hub) Loaded & Restored.")
