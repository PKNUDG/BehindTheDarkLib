-- ========================================================
-- THAI SONG GUESS : BEHIND THE DARK UI
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ลบ Instance เก่า (Safe Reload)
if _G.BehindTheDark_SGInstance then
    pcall(function()
        _G.BehindTheDark_SGInstance.Running = false
        for _, conn in ipairs(_G.BehindTheDark_SGInstance.Connections or {}) do
            pcall(function() conn:Disconnect() end)
        end
        if _G.BehindTheDark_SGInstance.ClearMarks then
            _G.BehindTheDark_SGInstance.ClearMarks()
        end
        if _G.BehindTheDark_SGInstance.Gui then
            _G.BehindTheDark_SGInstance.Gui:Destroy()
        end
    end)
end

local Controller = {
    Running = true,
    Connections = {},
}
_G.BehindTheDark_SGInstance = Controller

pcall(function()
    local old = CoreGui:FindFirstChild("BehindTheDark_SongGuess") or playerGui:FindFirstChild("BehindTheDark_SongGuess")
    if old then old:Destroy() end
end)

-- ========================================================
-- STATES
-- ========================================================
local states = {
    AutoSong = false,
    ShowAnswer = false,
    AutoDelay = 1.0, -- 0.1 ถึง 5.0 วินาที
}

local currentRound = nil -- { roundId, soundId, choices, artists, startsAt, correctIdx, productName, answered }
local activeMarks = {}
local assetCache = {}

local function clearMarks()
    for _, mark in ipairs(activeMarks) do
        pcall(function() mark:Destroy() end)
    end
    activeMarks = {}
end
Controller.ClearMarks = clearMarks

-- ========================================================
-- UI CREATION (BEHIND THE DARK STYLE)
-- ========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BehindTheDark_SongGuess"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 50
Controller.Gui = screenGui

local successParent = pcall(function() screenGui.Parent = CoreGui end)
if not successParent then screenGui.Parent = playerGui end

local mainCard = Instance.new("Frame")
mainCard.Name = "MainCard"
mainCard.Size = UDim2.fromOffset(430, 355)
mainCard.Position = UDim2.new(0.5, -215, 0.5, -177)
mainCard.BackgroundColor3 = Color3.fromRGB(152, 114, 203)
mainCard.BorderSizePixel = 0
mainCard.Active = true
mainCard.Parent = screenGui
Instance.new("UICorner", mainCard).CornerRadius = UDim.new(0, 22)
local mainStroke = Instance.new("UIStroke", mainCard)
mainStroke.Thickness = 5
mainStroke.Color = Color3.fromRGB(42, 12, 70)

-- Dragging
local dragging, dragStart, startPos = false, nil, nil
local sliderDragging = false

table.insert(Controller.Connections, mainCard.InputBegan:Connect(function(input)
    if sliderDragging then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = mainCard.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end))
table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        if dragging and not sliderDragging and dragStart and startPos then
            local delta = input.Position - dragStart
            mainCard.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end
end))

-- Title Bar
local titlePlate = Instance.new("Frame")
titlePlate.Size = UDim2.new(1, -28, 0, 46)
titlePlate.Position = UDim2.fromOffset(14, 14)
titlePlate.BackgroundColor3 = Color3.fromRGB(75, 30, 115)
titlePlate.BorderSizePixel = 0
titlePlate.ZIndex = 2
titlePlate.Parent = mainCard
Instance.new("UICorner", titlePlate).CornerRadius = UDim.new(0, 12)
local tpStroke = Instance.new("UIStroke", titlePlate)
tpStroke.Thickness = 2.5
tpStroke.Color = Color3.fromRGB(42, 12, 70)

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.fromScale(1, 1)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "BEHIND THE DARK"
titleLabel.TextColor3 = Color3.fromRGB(255, 235, 120)
titleLabel.TextSize = 21
titleLabel.Font = Enum.Font.FredokaOne
titleLabel.ZIndex = 3
titleLabel.Parent = titlePlate
local titleStroke = Instance.new("UIStroke", titleLabel)
titleStroke.Thickness = 3
titleStroke.Color = Color3.fromRGB(35, 10, 55)

-- Hotkey Hide/Show (RightShift)
table.insert(Controller.Connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if not gameProcessed and input.UserInputType == Enum.UserInputType.Keyboard then
        if input.KeyCode == Enum.KeyCode.RightShift then
            mainCard.Visible = not mainCard.Visible
        end
    end
end))

-- Content Container
local contentFrame = Instance.new("Frame")
contentFrame.Size = UDim2.new(1, -28, 1, -76)
contentFrame.Position = UDim2.fromOffset(14, 68)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = mainCard

-- ========================================================
-- INTERACTIVE BUTTON ENGINE (FROM BEHIND THE DARK)
-- ========================================================
local tweenInfoFast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function attachInteractiveEffects(btn: GuiButton, originalPos: UDim2?)
    local originalSize = btn.Size
    local origPos = originalPos or btn.Position
    local isHovered = false

    btn.MouseEnter:Connect(function()
        isHovered = true
        TweenService:Create(btn, tweenInfoFast, {
            Size = UDim2.new(originalSize.X.Scale, originalSize.X.Offset * 1.025, originalSize.Y.Scale, originalSize.Y.Offset * 1.025),
            Position = UDim2.new(origPos.X.Scale, origPos.X.Offset, origPos.Y.Scale, origPos.Y.Offset - 1),
        }):Play()
    end)

    btn.MouseLeave:Connect(function()
        isHovered = false
        TweenService:Create(btn, tweenInfoFast, { Size = originalSize, Position = origPos }):Play()
    end)

    btn.MouseButton1Down:Connect(function()
        TweenService:Create(btn, tweenInfoFast, {
            Size = UDim2.new(originalSize.X.Scale, originalSize.X.Offset * 0.96, originalSize.Y.Scale, originalSize.Y.Offset * 0.96),
            Position = UDim2.new(origPos.X.Scale, origPos.X.Offset, origPos.Y.Scale, origPos.Y.Offset + 1.5),
        }):Play()
    end)

    btn.MouseButton1Up:Connect(function()
        local targetSize = isHovered and UDim2.new(originalSize.X.Scale, originalSize.X.Offset * 1.025, originalSize.Y.Scale, originalSize.Y.Offset * 1.025) or originalSize
        local targetPos = isHovered and UDim2.new(origPos.X.Scale, origPos.X.Offset, origPos.Y.Scale, origPos.Y.Offset - 1) or origPos
        TweenService:Create(btn, tweenInfoFast, { Size = targetSize, Position = targetPos }):Play()
    end)
end

local function createSolidCandyButton(parentObj: Frame, getLabel: () -> string, yPos: number, colorPreset: { On: Color3, Off: Color3 }, callback: () -> ())
    local btnBase = Instance.new("Frame")
    btnBase.Size = UDim2.new(1, 0, 0, 46)
    btnBase.Position = UDim2.fromOffset(0, yPos)
    btnBase.BackgroundColor3 = Color3.fromRGB(35, 10, 55)
    btnBase.BorderSizePixel = 0
    btnBase.ZIndex = 2
    btnBase.Parent = parentObj
    Instance.new("UICorner", btnBase).CornerRadius = UDim.new(1, 0)
    local bs = Instance.new("UIStroke", btnBase)
    bs.Thickness = 2.5
    bs.Color = Color3.fromRGB(35, 10, 55)

    local btnTop = Instance.new("TextButton")
    btnTop.Size = UDim2.new(1, -2, 1, -4)
    btnTop.Position = UDim2.fromOffset(1, 1)
    btnTop.BackgroundColor3 = colorPreset.Off
    btnTop.BorderSizePixel = 0
    btnTop.AutoButtonColor = false
    btnTop.Text = ""
    btnTop.ClipsDescendants = true
    btnTop.ZIndex = 3
    btnTop.Parent = btnBase
    Instance.new("UICorner", btnTop).CornerRadius = UDim.new(1, 0)

    local gloss = Instance.new("Frame")
    gloss.Size = UDim2.new(1, -14, 0.45, 0)
    gloss.Position = UDim2.fromOffset(7, 1)
    gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    gloss.BackgroundTransparency = 0.72
    gloss.BorderSizePixel = 0
    gloss.ZIndex = 4
    gloss.Parent = btnTop
    Instance.new("UICorner", gloss).CornerRadius = UDim.new(1, 0)

    local btnText = Instance.new("TextLabel")
    btnText.Size = UDim2.new(1, -24, 1, 0)
    btnText.Position = UDim2.fromOffset(16, 0)
    btnText.BackgroundTransparency = 1
    btnText.TextColor3 = Color3.fromRGB(255, 255, 255)
    btnText.TextSize = 18
    btnText.Font = Enum.Font.FredokaOne
    btnText.TextXAlignment = Enum.TextXAlignment.Left
    btnText.ZIndex = 5
    btnText.Text = getLabel() .. " : OFF"
    btnText.Parent = btnTop
    local ts = Instance.new("UIStroke", btnText)
    ts.Thickness = 2.5
    ts.Color = Color3.fromRGB(40, 10, 60)

    attachInteractiveEffects(btnTop, UDim2.fromOffset(1, 1))

    local currentActive = false
    local function setVisual(active: boolean)
        currentActive = active
        if active then
            btnTop.BackgroundColor3 = colorPreset.On
            btnText.Text = getLabel() .. " : ON"
        else
            btnTop.BackgroundColor3 = colorPreset.Off
            btnText.Text = getLabel() .. " : OFF"
        end
    end

    local function refreshText()
        btnText.Text = getLabel() .. (currentActive and " : ON" or " : OFF")
    end

    btnTop.Activated:Connect(callback)
    return setVisual, refreshText
end

-- ========================================================
-- SPEED SLIDER (0.1s - 5.0s)
-- ========================================================
local sliderCard = Instance.new("Frame")
sliderCard.Size = UDim2.new(1, 0, 0, 56)
sliderCard.Position = UDim2.fromOffset(0, 54)
sliderCard.BackgroundColor3 = Color3.fromRGB(60, 20, 85)
sliderCard.BorderSizePixel = 0
sliderCard.ZIndex = 2
sliderCard.Parent = contentFrame
Instance.new("UICorner", sliderCard).CornerRadius = UDim.new(0, 14)
local slStroke = Instance.new("UIStroke", sliderCard)
slStroke.Thickness = 2
slStroke.Color = Color3.fromRGB(160, 75, 235)

local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, -20, 0, 24)
sliderLabel.Position = UDim2.fromOffset(10, 4)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Text = string.format("ความเร็ว Auto: %.1f วินาที", states.AutoDelay)
sliderLabel.TextColor3 = Color3.fromRGB(255, 235, 120)
sliderLabel.TextSize = 16
sliderLabel.Font = Enum.Font.FredokaOne
sliderLabel.TextXAlignment = Enum.TextXAlignment.Left
sliderLabel.ZIndex = 3
sliderLabel.Parent = sliderCard

local sliderTrack = Instance.new("TextButton")
sliderTrack.Size = UDim2.new(1, -24, 0, 14)
sliderTrack.Position = UDim2.fromOffset(12, 32)
sliderTrack.BackgroundColor3 = Color3.fromRGB(35, 10, 55)
sliderTrack.BorderSizePixel = 0
sliderTrack.AutoButtonColor = false
sliderTrack.Text = ""
sliderTrack.ZIndex = 3
sliderTrack.Parent = sliderCard
Instance.new("UICorner", sliderTrack).CornerRadius = UDim.new(1, 0)

local sliderFill = Instance.new("Frame")
sliderFill.Size = UDim2.fromScale((states.AutoDelay - 0.1) / 4.9, 1)
sliderFill.BackgroundColor3 = Color3.fromRGB(255, 110, 80)
sliderFill.BorderSizePixel = 0
sliderFill.ZIndex = 4
sliderFill.Parent = sliderTrack
Instance.new("UICorner", sliderFill).CornerRadius = UDim.new(1, 0)

local sliderKnob = Instance.new("Frame")
sliderKnob.Size = UDim2.fromOffset(20, 20)
sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
sliderKnob.Position = UDim2.new((states.AutoDelay - 0.1) / 4.9, 0, 0.5, 0)
sliderKnob.BackgroundColor3 = Color3.fromRGB(255, 235, 120)
sliderKnob.BorderSizePixel = 0
sliderKnob.ZIndex = 5
sliderKnob.Parent = sliderTrack
Instance.new("UICorner", sliderKnob).CornerRadius = UDim.new(1, 0)
local knobStroke = Instance.new("UIStroke", sliderKnob)
knobStroke.Thickness = 2
knobStroke.Color = Color3.fromRGB(35, 10, 55)

-- ========================================================
-- STATUS / ANSWER BOX
-- ========================================================
local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, 0, 0, 88)
statusCard.Position = UDim2.fromOffset(0, 172)
statusCard.BackgroundColor3 = Color3.fromRGB(60, 20, 85)
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 2
statusCard.Parent = contentFrame
Instance.new("UICorner", statusCard).CornerRadius = UDim.new(0, 14)
local scStroke = Instance.new("UIStroke", statusCard)
scStroke.Thickness = 2
scStroke.Color = Color3.fromRGB(160, 75, 235)

local statusTitle = Instance.new("TextLabel")
statusTitle.Size = UDim2.new(1, -20, 0, 24)
statusTitle.Position = UDim2.fromOffset(10, 6)
statusTitle.BackgroundTransparency = 1
statusTitle.Text = "คำตอบที่ตรวจพบ:"
statusTitle.TextColor3 = Color3.fromRGB(255, 235, 120)
statusTitle.TextSize = 16
statusTitle.Font = Enum.Font.FredokaOne
statusTitle.TextXAlignment = Enum.TextXAlignment.Left
statusTitle.ZIndex = 3
statusTitle.Parent = statusCard

local statusValue = Instance.new("TextLabel")
statusValue.Size = UDim2.new(1, -20, 0, 52)
statusValue.Position = UDim2.fromOffset(10, 30)
statusValue.BackgroundTransparency = 1
statusValue.Text = "รอเริ่มรอบถัดไป..."
statusValue.TextColor3 = Color3.fromRGB(255, 255, 255)
statusValue.TextSize = 19
statusValue.Font = Enum.Font.GothamBold
statusValue.TextXAlignment = Enum.TextXAlignment.Left
statusValue.TextYAlignment = Enum.TextYAlignment.Top
statusValue.TextWrapped = true
statusValue.ZIndex = 3
statusValue.Parent = statusCard

local hintLabel = Instance.new("TextLabel")
hintLabel.Size = UDim2.new(1, 0, 0, 18)
hintLabel.Position = UDim2.fromOffset(0, 264)
hintLabel.BackgroundTransparency = 1
hintLabel.Text = "กด RightShift เพื่อซ่อน/แสดงเมนู"
hintLabel.TextColor3 = Color3.fromRGB(240, 225, 255)
hintLabel.TextSize = 13
hintLabel.Font = Enum.Font.GothamMedium
hintLabel.ZIndex = 3
hintLabel.Parent = contentFrame

-- ========================================================
-- SONG MATCHING & HIGHLIGHT LOGIC
-- ========================================================
local SongGuess = ReplicatedStorage:WaitForChild("SongGuess")
local Remote = SongGuess:WaitForChild("Remote")

local function getAssetName(soundId: string?): string?
    if not soundId or soundId == "" then return nil end
    local numId = tonumber(tostring(soundId):match("%d+"))
    if not numId then return nil end
    if assetCache[numId] ~= nil then
        return assetCache[numId]
    end
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(numId)
    end)
    if ok and info and info.Name then
        assetCache[numId] = info.Name
        return info.Name
    end
    return nil
end

local function stripBrackets(str: string): string
    local s = str:gsub("%b()", " "):gsub("%b[]", " "):gsub("「[^」]*」", " ")
    s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function findBestChoiceIndex(productName: string?, choices: { string }?, artists: { string }?): number?
    if not productName or not choices then return nil end
    local prodLower = string.lower(productName)
    local prodClean = string.lower(stripBrackets(productName))

    local bestIdx, bestScore = nil, 0
    for i, choice in ipairs(choices) do
        local choiceLower = string.lower(choice)
        local choiceClean = string.lower(stripBrackets(choice))
        local score = 0

        if choiceLower ~= "" and prodLower == choiceLower then
            score = 1000
        elseif choiceClean ~= "" and prodClean == choiceClean then
            score = 900
        elseif choiceLower ~= "" and string.find(prodLower, choiceLower, 1, true) then
            score = 200 + #choiceLower
        elseif choiceClean ~= "" and string.find(prodLower, choiceClean, 1, true) then
            score = 100 + #choiceClean
        elseif choiceClean ~= "" and string.find(prodClean, choiceClean, 1, true) then
            score = 80 + #choiceClean
        end

        if score > 0 and artists and artists[i] and artists[i] ~= "" then
            local artistLower = string.lower(artists[i])
            if string.find(prodLower, artistLower, 1, true) then
                score = score + 30
            end
        end

        if score > bestScore then
            bestScore = score
            bestIdx = i
        end
    end
    return bestIdx
end

local function markCorrectCard(targetTitle: string?)
    clearMarks()
    if not states.ShowAnswer or not targetTitle or targetTitle == "" then return end

    for _, v in ipairs(playerGui:GetDescendants()) do
        if (v:IsA("TextLabel") or v:IsA("TextButton")) and v.Text == targetTitle and v.Visible and not v:IsDescendantOf(screenGui) then
            local targetObj = (v:IsA("GuiButton") and v)
                or v:FindFirstAncestorWhichIsA("GuiButton")
                or (v.Parent and v.Parent:IsA("GuiObject") and v.Parent)
            if targetObj and not targetObj:FindFirstChild("SGHelperMark") then
                -- 1. กรอบสีเขียวนีออนหนาชัด
                local stroke = Instance.new("UIStroke")
                stroke.Name = "SGHelperMark"
                stroke.Color = Color3.fromRGB(0, 255, 120)
                stroke.Thickness = 6
                stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                stroke.Parent = targetObj
                table.insert(activeMarks, stroke)

                -- 2. ไฮไลท์สีเขียวโปร่งแสงทับการ์ด
                local glowOverlay = Instance.new("Frame")
                glowOverlay.Name = "SGHelperGlow"
                glowOverlay.Size = UDim2.fromScale(1, 1)
                glowOverlay.BackgroundColor3 = Color3.fromRGB(0, 255, 120)
                glowOverlay.BackgroundTransparency = 0.72
                glowOverlay.BorderSizePixel = 0
                glowOverlay.ZIndex = 20
                glowOverlay.Parent = targetObj
                Instance.new("UICorner", glowOverlay).CornerRadius = UDim.new(0, 12)
                table.insert(activeMarks, glowOverlay)

                -- 3. ป้ายกำกับ "✅ ถูก" มุมขวาบน
                local badge = Instance.new("TextLabel")
                badge.Name = "SGHelperBadge"
                badge.Size = UDim2.fromOffset(92, 28)
                badge.AnchorPoint = Vector2.new(1, 0)
                badge.Position = UDim2.new(1, -6, 0, 6)
                badge.BackgroundColor3 = Color3.fromRGB(0, 210, 95)
                badge.TextColor3 = Color3.fromRGB(255, 255, 255)
                badge.Font = Enum.Font.FredokaOne
                badge.TextSize = 15
                badge.Text = "✅ ถูก"
                badge.ZIndex = 25
                badge.Parent = targetObj
                Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
                local bStroke = Instance.new("UIStroke", badge)
                bStroke.Thickness = 2
                bStroke.Color = Color3.fromRGB(10, 60, 25)
                table.insert(activeMarks, badge)
            end
        end
    end
end

local function refreshAnswerDisplay()
    if not currentRound then
        clearMarks()
        statusValue.Text = "รอเริ่มรอบถัดไป..."
        return
    end

    if states.ShowAnswer then
        if currentRound.correctIdx and currentRound.choices then
            local title = currentRound.choices[currentRound.correctIdx]
            local prefix = currentRound.answered and "⚡ ตอบแล้ว: " or "✅ "
            statusValue.Text = string.format("%s[%d] %s", prefix, currentRound.correctIdx, title)
            markCorrectCard(title)
        elseif currentRound.productName then
            statusValue.Text = "🎵 " .. currentRound.productName
            clearMarks()
        else
            statusValue.Text = "⏳ กำลังตรวจสอบชื่อเพลง..."
            clearMarks()
        end
    else
        clearMarks()
        if currentRound.answered and currentRound.correctIdx and currentRound.choices then
            statusValue.Text = string.format("⚡ Auto ตอบข้อ [%d] แล้ว", currentRound.correctIdx)
        else
            statusValue.Text = "ซ่อนคำตอบอยู่ (เปิด บอกเพลงที่ถูก เพื่อดู)"
        end
    end
end

local function tryAutoAnswer(roundData)
    if not states.AutoSong or not roundData or roundData.answered then return end
    if not roundData.correctIdx or not roundData.roundId then return end

    task.spawn(function()
        if roundData.startsAt then
            local waitUntilStart = roundData.startsAt - workspace:GetServerTimeNow()
            if waitUntilStart > 0 then
                task.wait(waitUntilStart)
            end
        end

        local waitStart = os.clock()
        while Controller.Running and states.AutoSong and currentRound == roundData and not roundData.answered do
            if os.clock() - waitStart >= states.AutoDelay then
                break
            end
            task.wait(0.05)
        end

        if not Controller.Running or not states.AutoSong then return end
        if currentRound ~= roundData or roundData.answered then return end

        local elapsed = os.clock() - waitStart
        roundData.answered = true
        local now = workspace:GetServerTimeNow()
        Remote:FireServer("Answer", roundData.roundId, roundData.correctIdx, now, elapsed)
        refreshAnswerDisplay()
    end)
end

-- ========================================================
-- TOGGLE BUTTONS & SLIDER LOGIC
-- ========================================================
local autoSongUpdater, refreshAutoLabel
autoSongUpdater, refreshAutoLabel = createSolidCandyButton(contentFrame, function()
    return string.format("Auto เพลง (%.1fs)", states.AutoDelay)
end, 0, {
    On = Color3.fromRGB(255, 110, 80),
    Off = Color3.fromRGB(120, 120, 130),
}, function()
    states.AutoSong = not states.AutoSong
    autoSongUpdater(states.AutoSong)
    if states.AutoSong and currentRound and not currentRound.answered then
        tryAutoAnswer(currentRound)
    end
end)
autoSongUpdater(states.AutoSong)

local function updateSliderFromInput(inputX: number)
    local absPos = sliderTrack.AbsolutePosition.X
    local absSize = sliderTrack.AbsoluteSize.X
    if absSize <= 0 then return end
    local alpha = math.clamp((inputX - absPos) / absSize, 0, 1)
    local rawVal = 0.1 + alpha * 4.9
    local snapped = math.clamp(math.floor(rawVal * 10 + 0.5) / 10, 0.1, 5.0)
    states.AutoDelay = snapped
    local norm = (snapped - 0.1) / 4.9
    sliderFill.Size = UDim2.fromScale(norm, 1)
    sliderKnob.Position = UDim2.new(norm, 0, 0.5, 0)
    sliderLabel.Text = string.format("ความเร็ว Auto: %.1f วินาที", snapped)
    refreshAutoLabel()
end

table.insert(Controller.Connections, sliderTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        updateSliderFromInput(input.Position.X)
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                sliderDragging = false
            end
        end)
    end
end))

table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
    if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSliderFromInput(input.Position.X)
    end
end))

local showAnswerUpdater
showAnswerUpdater = createSolidCandyButton(contentFrame, function()
    return "บอกเพลงที่ถูก"
end, 118, {
    On = Color3.fromRGB(70, 210, 115),
    Off = Color3.fromRGB(120, 120, 130),
}, function()
    states.ShowAnswer = not states.ShowAnswer
    showAnswerUpdater(states.ShowAnswer)
    refreshAnswerDisplay()
end)
showAnswerUpdater(states.ShowAnswer)

-- ========================================================
-- REMOTE LISTENER
-- ========================================================
local ROUND_EVENTS = { Round = true, ElimRound = true, SoloRound = true }
local CLEAR_EVENTS = { Reveal = true, ElimReveal = true, End = true, ElimEnd = true, RaceEnd = true, Lobby = true, SoloReveal = true, SoloEnd = true }

table.insert(Controller.Connections, Remote.OnClientEvent:Connect(function(eventName, data)
    if not Controller.Running then return end

    if ROUND_EVENTS[eventName] and type(data) == "table" then
        local roundData = {
            roundId = data.roundId,
            soundId = data.soundId,
            choices = data.choices,
            artists = data.artists,
            startsAt = data.startsAt,
            correctIdx = nil,
            productName = nil,
            answered = false,
        }
        currentRound = roundData
        refreshAnswerDisplay()

        task.spawn(function()
            local prodName = getAssetName(roundData.soundId)
            if not Controller.Running or currentRound ~= roundData then return end
            roundData.productName = prodName
            roundData.correctIdx = findBestChoiceIndex(prodName, roundData.choices, roundData.artists)
            refreshAnswerDisplay()
            tryAutoAnswer(roundData)
        end)
    elseif CLEAR_EVENTS[eventName] then
        currentRound = nil
        refreshAnswerDisplay()
    end
end))
