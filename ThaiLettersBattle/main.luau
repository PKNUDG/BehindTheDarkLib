-- ========================================================
-- THAI LETTERS BATTLE : BEHIND THE DARK UI + AUTO TYPE
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MatchRemote = Remotes:WaitForChild("Match")
local MatchInputRemote = Remotes:WaitForChild("MatchInput")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ThaiText = require(Shared:WaitForChild("ThaiText"))

local PlayerScripts = LocalPlayer:WaitForChild("PlayerScripts")
local ClientFolder = PlayerScripts:WaitForChild("Client")
local State = require(ClientFolder:WaitForChild("State"))
local MatchScreen = require(ClientFolder:WaitForChild("MatchScreen"))

-- Safe Reload / Cleanup old instance
if _G.BehindTheDark_TLBInstance then
    pcall(function()
        _G.BehindTheDark_TLBInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_TLBInstance = Controller

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)
    local cg = game:GetService("CoreGui")
    for _, child in ipairs(cg:GetChildren()) do
        if child.Name == "BehindTheDark_ThaiLettersBattle" then
            pcall(function() child:Destroy() end)
        end
    end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            for _, child in ipairs(hui:GetChildren()) do
                if child.Name == "BehindTheDark_ThaiLettersBattle" then
                    pcall(function() child:Destroy() end)
                end
            end
        end
    end
end
Controller.Cleanup = cleanup

if STATE and type(STATE.onCleanup) == "function" then
    STATE.onCleanup(cleanup)
end

-- Load BehindTheDarkLib
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

-- ========================================================
-- STATE & SETTINGS
-- ========================================================
local MAX_DISPLAY_WORDS = 20
local DICT_URL = "https://raw.githubusercontent.com/PyThaiNLP/pythainlp/dev/pythainlp/corpus/words_th.txt"
local DICT_CACHE_FILE = "BehindTheDark_ThaiWords_Cache.txt"

local states = {
    AutoType = false,
    WordsPerRound = 10, -- 1 to 20
    TypeDelay = 1,      -- 1 to 20 seconds per word
}

local wordList = {}
local dictReady = false
local rejectedWords = {}

local currentMatch = {
    active = false,
    round = 0,
    rounds = 0,
    letters = {},
    candidates = {},     -- up to 20 displayed words
    pool = {},           -- full matching pool for fallback
    acceptedThisRound = 0,
    autoRunningRound = -1,
}

local statusLabelRef = nil
local lettersLabelRef = nil
local wordButtonLabels = {}

local function setStatus(text)
    if statusLabelRef and statusLabelRef.Parent then
        statusLabelRef.Text = text
    end
end

-- ========================================================
-- THAI DICTIONARY LOADER (PyThaiNLP words_th.txt + cache)
-- ========================================================
local function parseWordList(raw)
    local parsed = {}
    local seen = {}
    local maxLen = Config.MaxLen or 24

    for line in string.gmatch(raw, "[^\r\n]+") do
        local cleaned = ThaiText.clean(line)
        if cleaned ~= "" and not seen[cleaned] then
            local len = utf8.len(cleaned)
            if len and len >= 2 and len <= maxLen and ThaiText.isThaiWord(cleaned) then
                seen[cleaned] = true
                table.insert(parsed, cleaned)
            end
        end
    end

    return parsed
end

task.spawn(function()
    setStatus("📚 กำลังโหลดคลังคำภาษาไทย...")
    local raw = nil

    if type(isfile) == "function" and type(readfile) == "function" and isfile(DICT_CACHE_FILE) then
        local ok, cached = pcall(readfile, DICT_CACHE_FILE)
        if ok and type(cached) == "string" and #cached > 10000 then
            raw = cached
        end
    end

    if not raw then
        local ok, body = pcall(function()
            return game:HttpGet(DICT_URL)
        end)
        if ok and type(body) == "string" and #body > 10000 then
            raw = body
            if type(writefile) == "function" then
                pcall(writefile, DICT_CACHE_FILE, body)
            end
        end
    end

    if raw then
        wordList = parseWordList(raw)
        dictReady = #wordList > 0
        if dictReady then
            setStatus(string.format("✅ โหลดคลังคำสำเร็จ (%d คำ)", #wordList))
        else
            setStatus("⚠ โหลดคลังคำไม่สำเร็จ (ข้อมูลว่าง)")
        end
    else
        setStatus("❌ โหลดคลังคำจาก GitHub ไม่ได้")
    end

    if currentMatch.active and #currentMatch.letters > 0 then
        -- Refresh candidates once dictionary finishes loading
        task.defer(function()
            if Controller.Running then
                -- Trigger refresh below via forward-declared function
            end
        end)
    end
end)

-- ========================================================
-- WORD MATCHING & SUBMISSION
-- ========================================================
local function wordContainsAllLetters(word, letters)
    for _, ch in ipairs(letters) do
        if not string.find(word, ch, 1, true) then
            return false
        end
    end
    return true
end

local function findMatchingWords(letters)
    if not dictReady or #letters == 0 then
        return {}
    end

    local matches = {}
    local total = #wordList
    if total == 0 then return matches end

    -- Start from a random offset so we don't always pick the exact same 20 words
    local startIdx = math.random(1, total)
    for offset = 0, total - 1 do
        local idx = ((startIdx + offset - 1) % total) + 1
        local w = wordList[idx]
        if not rejectedWords[w] and not MatchScreen.hasWord(w) and wordContainsAllLetters(w, letters) then
            table.insert(matches, w)
            if #matches >= 200 then
                break
            end
        end
    end

    return matches
end

local function updateLettersHeader()
    if not (lettersLabelRef and lettersLabelRef.Parent) then return end

    if #currentMatch.letters == 0 then
        lettersLabelRef.Text = "กำลังรอตัวอักษรประจำรอบ..."
        return
    end

    local letterStr = table.concat(currentMatch.letters, " · ")
    lettersLabelRef.Text = string.format(
        "ตัวอักษร: %s\nรอบ %d/%d | ส่งได้แล้ว %d/%d คำ",
        letterStr,
        currentMatch.round,
        currentMatch.rounds,
        currentMatch.acceptedThisRound,
        states.WordsPerRound
    )
end

local function refreshWordWindow()
    local pool = findMatchingWords(currentMatch.letters)
    currentMatch.pool = pool
    currentMatch.candidates = {}

    for i = 1, MAX_DISPLAY_WORDS do
        local w = pool[i]
        currentMatch.candidates[i] = w
        local lbl = wordButtonLabels[i]
        if lbl and lbl.Parent then
            if w then
                lbl.Text = string.format("#%d  %s", i, w)
            else
                lbl.Text = string.format("#%d  —", i)
            end
        end
    end

    updateLettersHeader()
end

local function sendWordToMatch(word)
    if type(word) ~= "string" or word == "" then return false end
    if MatchScreen.hasWord(word) or rejectedWords[word] then return false end

    local ok, sent = pcall(function()
        return MatchScreen.sendWord(word)
    end)
    if ok and sent then
        return true
    end

    -- Fallback direct remote if MatchScreen.sendWord returned false during transition
    if State.match and State.match.phase == "play" and not MatchScreen.isStunned() then
        MatchInputRemote:FireServer({ t = "word", text = word })
        return true
    end
    return false
end

local function runAutoTypeForRound(roundNum)
    if currentMatch.autoRunningRound == roundNum then return end
    currentMatch.autoRunningRound = roundNum

    task.spawn(function()
        -- Wait until dictionary is ready and round enters "play" phase
        while Controller.Running and states.AutoType and currentMatch.active and currentMatch.round == roundNum do
            if dictReady and State.match and State.match.phase == "play" and not MatchScreen.isStunned() then
                break
            end
            task.wait(0.1)
        end

        if not Controller.Running or not states.AutoType or not currentMatch.active or currentMatch.round ~= roundNum then
            return
        end

        if #currentMatch.pool == 0 then
            refreshWordWindow()
        end

        if #currentMatch.pool == 0 then
            setStatus("⚠ ไม่พบคำที่มีตัวอักษรครบในคลัง")
            return
        end

        for _, word in ipairs(currentMatch.pool) do
            if not Controller.Running or not states.AutoType or not currentMatch.active or currentMatch.round ~= roundNum then
                return
            end

            if currentMatch.acceptedThisRound >= states.WordsPerRound then
                setStatus(string.format("✔ พิมพ์ครบ %d คำแล้วสำหรับรอบนี้", states.WordsPerRound))
                return
            end

            while Controller.Running and states.AutoType and currentMatch.active and currentMatch.round == roundNum and MatchScreen.isStunned() do
                setStatus("⏳ ติด Stun รอสักครู่...")
                task.wait(0.2)
            end

            if not Controller.Running or not states.AutoType or not currentMatch.active or currentMatch.round ~= roundNum then
                return
            end

            if sendWordToMatch(word) then
                setStatus(string.format("⌨ ส่งคำ (%d/%d): %s (รอ %.1f วิ)", currentMatch.acceptedThisRound + 1, states.WordsPerRound, word, states.TypeDelay))
                local waitEnd = os.clock() + states.TypeDelay
                while os.clock() < waitEnd do
                    if not Controller.Running or not states.AutoType or not currentMatch.active or currentMatch.round ~= roundNum then
                        return
                    end
                    if currentMatch.acceptedThisRound >= states.WordsPerRound then
                        setStatus(string.format("✔ พิมพ์ครบ %d คำแล้วสำหรับรอบนี้", states.WordsPerRound))
                        return
                    end
                    task.wait(0.05)
                end
            end
        end

        if Controller.Running and currentMatch.round == roundNum then
            setStatus(string.format("✅ จบการส่งคำรอบนี้ (%d/%d คำ)", currentMatch.acceptedThisRound, states.WordsPerRound))
        end
    end)
end

-- ========================================================
-- BUILD BEHIND THE DARK UI
-- ========================================================
local Window = Library.CreateWindow({
    Title = "THAI LETTERS BATTLE",
    Name = "BehindTheDark_ThaiLettersBattle",
    Size = UDim2.fromOffset(720, 515),
    OnUnload = cleanup,
})
Controller.Window = Window

local mainTab = Window:CreateTab("Main")
local miscTab = Window:CreateTab("Misc")
local leftCol = mainTab:GetColumn("Left")
local rightCol = mainTab:GetColumn("Right")

miscTab:CreateActionButton("Left", "Hide / Show (RShift)", 0, Color3.fromRGB(195, 150, 250), Color3.fromRGB(62, 22, 98), function()
    if Window.ToggleVisibility then Window:ToggleVisibility() end
end)

-- Left Column: Auto Type Toggle
mainTab:CreateToggle("Left", "Auto พิมพ์คำ (Auto Type)", 0, {
    On = Color3.fromRGB(70, 220, 120),
    Off = Color3.fromRGB(195, 150, 250),
}, false, function(val)
    states.AutoType = val
    if val then
        setStatus(string.format("🤖 Auto พิมพ์คำ: เปิด (%d คำ/รอบ)", states.WordsPerRound))
        if currentMatch.active and currentMatch.round > 0 then
            runAutoTypeForRound(currentMatch.round)
        end
    else
        currentMatch.autoRunningRound = -1
        setStatus("⏸ Auto พิมพ์คำ: ปิดอยู่")
    end
end)

-- Left Column: Words Per Round Slider (1 - 20)
local sliderCard = Instance.new("Frame")
sliderCard.Name = "WordsPerRoundSlider"
sliderCard.Size = UDim2.new(1, 0, 0, 52)
sliderCard.Position = UDim2.fromOffset(0, 50)
sliderCard.BackgroundColor3 = Color3.fromRGB(64, 24, 102)
sliderCard.BorderSizePixel = 0
sliderCard.ZIndex = 6
sliderCard.Parent = leftCol
Instance.new("UICorner", sliderCard).CornerRadius = UDim.new(0, 12)
local scStroke = Instance.new("UIStroke", sliderCard)
scStroke.Thickness = 2.5
scStroke.Color = Color3.fromRGB(22, 5, 36)

local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, -16, 0, 20)
sliderLabel.Position = UDim2.fromOffset(8, 4)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Text = "จำนวนคำต่อรอบ: 10 คำ (1-100)"
sliderLabel.TextColor3 = Color3.fromRGB(255, 240, 160)
sliderLabel.TextSize = 13
sliderLabel.Font = Enum.Font.FredokaOne
sliderLabel.TextXAlignment = Enum.TextXAlignment.Left
sliderLabel.ZIndex = 7
sliderLabel.Parent = sliderCard

local trackBg = Instance.new("TextButton")
trackBg.Size = UDim2.new(1, -20, 0, 14)
trackBg.Position = UDim2.fromOffset(10, 28)
trackBg.BackgroundColor3 = Color3.fromRGB(30, 10, 50)
trackBg.BorderSizePixel = 0
trackBg.AutoButtonColor = false
trackBg.Text = ""
trackBg.ZIndex = 7
trackBg.Parent = sliderCard
Instance.new("UICorner", trackBg).CornerRadius = UDim.new(1, 0)
local tbStroke = Instance.new("UIStroke", trackBg)
tbStroke.Thickness = 2
tbStroke.Color = Color3.fromRGB(16, 3, 26)

local trackFill = Instance.new("Frame")
trackFill.Size = UDim2.fromScale(0, 1)
trackFill.BackgroundColor3 = Color3.fromRGB(255, 205, 65)
trackFill.BorderSizePixel = 0
trackFill.ZIndex = 8
trackFill.Parent = trackBg
Instance.new("UICorner", trackFill).CornerRadius = UDim.new(1, 0)

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(18, 18)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.new(0, 0, 0.5, 0)
knob.BackgroundColor3 = Color3.fromRGB(255, 245, 190)
knob.BorderSizePixel = 0
knob.ZIndex = 9
knob.Parent = trackBg
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local kStroke = Instance.new("UIStroke", knob)
kStroke.Thickness = 2
kStroke.Color = Color3.fromRGB(22, 5, 36)

local sliderDragging = false
local function setSliderFromAlpha(alpha)
    alpha = math.clamp(alpha, 0, 1)
    local val = math.floor(1 + alpha * 99 + 0.5)
    states.WordsPerRound = val
    local snappedAlpha = (val - 1) / 99
    trackFill.Size = UDim2.fromScale(snappedAlpha, 1)
    knob.Position = UDim2.new(snappedAlpha, 0, 0.5, 0)
    sliderLabel.Text = string.format("จำนวนคำต่อรอบ: %d คำ (1-100)", val)
    updateLettersHeader()
end

local function updateSliderFromInput(input)
    local absPos = trackBg.AbsolutePosition.X
    local absSize = math.max(1, trackBg.AbsoluteSize.X)
    setSliderFromAlpha((input.Position.X - absPos) / absSize)
end

table.insert(Controller.Connections, trackBg.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        updateSliderFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
    if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSliderFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = false
    end
end))
setSliderFromAlpha((states.WordsPerRound - 1) / 99)

-- Left Column: Delay Per Word Slider (1 - 20s)
local delayCard = Instance.new("Frame")
delayCard.Name = "TypeDelaySlider"
delayCard.Size = UDim2.new(1, 0, 0, 52)
delayCard.Position = UDim2.fromOffset(0, 108)
delayCard.BackgroundColor3 = Color3.fromRGB(64, 24, 102)
delayCard.BorderSizePixel = 0
delayCard.ZIndex = 6
delayCard.Parent = leftCol
Instance.new("UICorner", delayCard).CornerRadius = UDim.new(0, 12)
local dcStroke = Instance.new("UIStroke", delayCard)
dcStroke.Thickness = 2.5
dcStroke.Color = Color3.fromRGB(22, 5, 36)

local delayLabel = Instance.new("TextLabel")
delayLabel.Size = UDim2.new(1, -16, 0, 20)
delayLabel.Position = UDim2.fromOffset(8, 4)
delayLabel.BackgroundTransparency = 1
delayLabel.Text = "ดีเลย์พิมพ์คำ: 1.0 วิ/คำ (0.1-20)"
delayLabel.TextColor3 = Color3.fromRGB(255, 240, 160)
delayLabel.TextSize = 13
delayLabel.Font = Enum.Font.FredokaOne
delayLabel.TextXAlignment = Enum.TextXAlignment.Left
delayLabel.ZIndex = 7
delayLabel.Parent = delayCard

local delayTrackBg = Instance.new("TextButton")
delayTrackBg.Size = UDim2.new(1, -20, 0, 14)
delayTrackBg.Position = UDim2.fromOffset(10, 28)
delayTrackBg.BackgroundColor3 = Color3.fromRGB(30, 10, 50)
delayTrackBg.BorderSizePixel = 0
delayTrackBg.AutoButtonColor = false
delayTrackBg.Text = ""
delayTrackBg.ZIndex = 7
delayTrackBg.Parent = delayCard
Instance.new("UICorner", delayTrackBg).CornerRadius = UDim.new(1, 0)
local dtbStroke = Instance.new("UIStroke", delayTrackBg)
dtbStroke.Thickness = 2
dtbStroke.Color = Color3.fromRGB(16, 3, 26)

local delayTrackFill = Instance.new("Frame")
delayTrackFill.Size = UDim2.fromScale(0, 1)
delayTrackFill.BackgroundColor3 = Color3.fromRGB(105, 220, 140)
delayTrackFill.BorderSizePixel = 0
delayTrackFill.ZIndex = 8
delayTrackFill.Parent = delayTrackBg
Instance.new("UICorner", delayTrackFill).CornerRadius = UDim.new(1, 0)

local delayKnob = Instance.new("Frame")
delayKnob.Size = UDim2.fromOffset(18, 18)
delayKnob.AnchorPoint = Vector2.new(0.5, 0.5)
delayKnob.Position = UDim2.new(0, 0, 0.5, 0)
delayKnob.BackgroundColor3 = Color3.fromRGB(220, 255, 230)
delayKnob.BorderSizePixel = 0
delayKnob.ZIndex = 9
delayKnob.Parent = delayTrackBg
Instance.new("UICorner", delayKnob).CornerRadius = UDim.new(1, 0)
local dkStroke = Instance.new("UIStroke", delayKnob)
dkStroke.Thickness = 2
dkStroke.Color = Color3.fromRGB(22, 5, 36)

local delayDragging = false
local function setDelayFromAlpha(alpha)
    alpha = math.clamp(alpha, 0, 1)
    local val = math.clamp(math.floor((0.1 + alpha * 19.9) * 10 + 0.5) / 10, 0.1, 20)
    states.TypeDelay = val
    local snappedAlpha = (val - 0.1) / 19.9
    delayTrackFill.Size = UDim2.fromScale(snappedAlpha, 1)
    delayKnob.Position = UDim2.new(snappedAlpha, 0, 0.5, 0)
    delayLabel.Text = string.format("ดีเลย์พิมพ์คำ: %.1f วิ/คำ (0.1-20)", val)
end

local function updateDelayFromInput(input)
    local absPos = delayTrackBg.AbsolutePosition.X
    local absSize = math.max(1, delayTrackBg.AbsoluteSize.X)
    setDelayFromAlpha((input.Position.X - absPos) / absSize)
end

table.insert(Controller.Connections, delayTrackBg.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        delayDragging = true
        updateDelayFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
    if delayDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateDelayFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        delayDragging = false
    end
end))
setDelayFromAlpha((states.TypeDelay - 0.1) / 19.9)

-- Left Column: Action Buttons
mainTab:CreateActionButton("Left", "สุ่มคำใหม่ 20 คำ (Reroll)", 166, Color3.fromRGB(70, 150, 240), Color3.fromRGB(105, 180, 255), function()
    if #currentMatch.letters > 0 then
        refreshWordWindow()
        setStatus("🔄 สุ่มคำชุดใหม่ 20 คำแล้ว")
    else
        setStatus("⚠ ยังไม่มีตัวอักษรในรอบนี้")
    end
end)

mainTab:CreateActionButton("Left", "พิมพ์คำชุดนี้ทันที (Send Now)", 216, Color3.fromRGB(60, 195, 120), Color3.fromRGB(90, 230, 145), function()
    if not currentMatch.active or #currentMatch.letters == 0 then
        setStatus("⚠ ยังไม่อยู่ในรอบที่เล่นได้")
        return
    end
    task.spawn(function()
        for _, word in ipairs(currentMatch.pool) do
            if not Controller.Running or not currentMatch.active then break end
            if currentMatch.acceptedThisRound >= states.WordsPerRound then break end
            if sendWordToMatch(word) then
                setStatus(string.format("⚡ ส่งคำทันที (%d/%d): %s", currentMatch.acceptedThisRound + 1, states.WordsPerRound, word))
                local waitEnd = os.clock() + states.TypeDelay
                while os.clock() < waitEnd do
                    if not Controller.Running or not currentMatch.active or currentMatch.acceptedThisRound >= states.WordsPerRound then
                        break
                    end
                    task.wait(0.05)
                end
            end
        end
    end)
end)

-- Left Column: Status Box
local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, 0, 0, 94)
statusBox.Position = UDim2.fromOffset(0, 266)
statusBox.BackgroundColor3 = Color3.fromRGB(52, 18, 84)
statusBox.BorderSizePixel = 0
statusBox.ZIndex = 6
statusBox.Parent = leftCol
Instance.new("UICorner", statusBox).CornerRadius = UDim.new(0, 12)
local sbStroke = Instance.new("UIStroke", statusBox)
sbStroke.Thickness = 2.5
sbStroke.Color = Color3.fromRGB(22, 5, 36)

statusLabelRef = Instance.new("TextLabel")
statusLabelRef.Size = UDim2.new(1, -16, 1, -12)
statusLabelRef.Position = UDim2.fromOffset(8, 6)
statusLabelRef.BackgroundTransparency = 1
statusLabelRef.Text = "พร้อมใช้งาน · รอเริ่มรอบ..."
statusLabelRef.TextColor3 = Color3.fromRGB(255, 240, 160)
statusLabelRef.TextSize = 14
statusLabelRef.Font = Enum.Font.FredokaOne
statusLabelRef.TextWrapped = true
statusLabelRef.TextXAlignment = Enum.TextXAlignment.Left
statusLabelRef.TextYAlignment = Enum.TextYAlignment.Top
statusLabelRef.ZIndex = 7
statusLabelRef.Parent = statusBox

-- Right Column: Letters Header + 20 Words Display Window
local lettersBox = Instance.new("Frame")
lettersBox.Size = UDim2.new(1, 0, 0, 56)
lettersBox.Position = UDim2.fromOffset(0, 0)
lettersBox.BackgroundColor3 = Color3.fromRGB(64, 24, 102)
lettersBox.BorderSizePixel = 0
lettersBox.ZIndex = 6
lettersBox.Parent = rightCol
Instance.new("UICorner", lettersBox).CornerRadius = UDim.new(0, 12)
local lbStroke = Instance.new("UIStroke", lettersBox)
lbStroke.Thickness = 2.5
lbStroke.Color = Color3.fromRGB(22, 5, 36)

lettersLabelRef = Instance.new("TextLabel")
lettersLabelRef.Size = UDim2.new(1, -16, 1, -10)
lettersLabelRef.Position = UDim2.fromOffset(8, 5)
lettersLabelRef.BackgroundTransparency = 1
lettersLabelRef.Text = "กำลังรอตัวอักษรประจำรอบ..."
lettersLabelRef.TextColor3 = Color3.fromRGB(255, 235, 120)
lettersLabelRef.TextSize = 14
lettersLabelRef.Font = Enum.Font.FredokaOne
lettersLabelRef.TextWrapped = true
lettersLabelRef.TextScaled = true
lettersLabelRef.ZIndex = 7
lettersLabelRef.Parent = lettersBox

local wordsScroll = Instance.new("ScrollingFrame")
wordsScroll.Name = "Words20Scroll"
wordsScroll.Size = UDim2.new(1, 0, 1, -64)
wordsScroll.Position = UDim2.fromOffset(0, 64)
wordsScroll.BackgroundTransparency = 1
wordsScroll.BorderSizePixel = 0
wordsScroll.ScrollBarThickness = 6
wordsScroll.CanvasSize = UDim2.fromOffset(0, MAX_DISPLAY_WORDS * 50 + 6)
wordsScroll.ZIndex = 6
wordsScroll.Parent = rightCol
if Library.ApplyCartoonScrollbar then
    Library.ApplyCartoonScrollbar(wordsScroll)
end

local slotColors = {
    {Color3.fromRGB(235, 170, 30), Color3.fromRGB(255, 205, 65)},
    {Color3.fromRGB(160, 75, 235), Color3.fromRGB(190, 110, 255)},
    {Color3.fromRGB(60, 145, 235), Color3.fromRGB(95, 175, 255)},
    {Color3.fromRGB(70, 185, 110), Color3.fromRGB(105, 220, 140)},
    {Color3.fromRGB(125, 105, 155), Color3.fromRGB(160, 140, 190)},
}

for i = 1, MAX_DISPLAY_WORDS do
    local yPos = (i - 1) * 50
    local c = slotColors[((i - 1) % #slotColors) + 1]
    local btn = Window:CreateActionButton(wordsScroll, string.format("#%d  —", i), yPos, c[1], c[2], function()
        local w = currentMatch.candidates[i]
        if w then
            if sendWordToMatch(w) then
                setStatus("🖱 ส่งคำ: " .. w)
            else
                setStatus("⚠ ส่งคำไม่ได้ตอนนี้: " .. w)
            end
        end
    end)
    local lbl = btn:FindFirstChildWhichIsA("TextLabel")
    if lbl then
        lbl.TextScaled = true
        wordButtonLabels[i] = lbl
    end
end

-- ========================================================
-- MATCH REMOTE & STATE SYNC
-- ========================================================
local myKey = State.myKey or ("u" .. LocalPlayer.UserId)

table.insert(Controller.Connections, MatchRemote.OnClientEvent:Connect(function(data)
    if not Controller.Running or type(data) ~= "table" then return end
    local t = data.t

    if t == "start" then
        currentMatch.active = true
        currentMatch.round = 0
        currentMatch.rounds = data.rounds or 0
        currentMatch.letters = {}
        currentMatch.acceptedThisRound = 0
        currentMatch.autoRunningRound = -1
        refreshWordWindow()
        setStatus("🎮 เริ่มเกมแล้ว · รอสุ่มตัวอักษร")
    elseif t == "round" then
        currentMatch.active = true
        currentMatch.round = data.n or (currentMatch.round + 1)
        currentMatch.rounds = data.rounds or currentMatch.rounds
        currentMatch.letters = data.letters or {}
        currentMatch.acceptedThisRound = 0
        currentMatch.autoRunningRound = -1

        refreshWordWindow()
        setStatus(string.format("📝 รอบ %d/%d · พบ %d คำในคลัง", currentMatch.round, currentMatch.rounds, #currentMatch.pool))

        if states.AutoType then
            runAutoTypeForRound(currentMatch.round)
        end
    elseif t == "found" then
        if data.key == nil or data.key == myKey then
            currentMatch.acceptedThisRound = currentMatch.acceptedThisRound + 1
            updateLettersHeader()
        end
    elseif t == "reject" then
        local w = data.text or data.word
        if type(w) == "string" and w ~= "" then
            rejectedWords[w] = true
        end
    elseif t == "roundEnd" or t == "podium" or t == "abort" then
        if t == "podium" or t == "abort" then
            currentMatch.active = false
            setStatus("🏁 จบเกมแล้ว")
        else
            setStatus("⏳ จบรอบแล้ว · รอรอบถัดไป")
        end
        currentMatch.autoRunningRound = -1
    end
end))

-- Sync immediately if already inside an active match/round
if State.match and State.match.letters and #State.match.letters > 0 then
    currentMatch.active = true
    currentMatch.round = State.match.round or 1
    currentMatch.rounds = State.match.rounds or 1
    currentMatch.letters = State.match.letters
    task.spawn(function()
        while Controller.Running and not dictReady do
            task.wait(0.2)
        end
        if Controller.Running and currentMatch.active then
            refreshWordWindow()
        end
    end)
else
    refreshWordWindow()
end
