-- ========================================================
-- BEHIND THE DARK : CORE UI LIBRARY (FULL EFFECTS & RESTORED 3D)
-- ========================================================
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local StatsService = game:GetService("Stats")

local Library = {}
Library.__index = Library

local SETTINGS_FILE = "BehindTheDark_Settings.json"

Library.Settings = {
    Animations = true,
    MovingPattern = true,
    ClickRipple = true,
    AnimeGlint = true,
    AntiAfk = true,
    UltraLowCPU = false,
    ResourceSaver = false,
    UIScale = 100,
    DiscordWebhook = "",
    WindowPos = nil,
    SelectedStage = nil,
    PlaceIdStageMap = {},
    Configs = {}
}

function Library.PlaySound(_: string)
    -- Sound effects removed per design request
end

function Library.SaveSettings()
    local wf = (type(writefile) == "function" and writefile) or nil
    if wf then
        pcall(function()
            local encoded = HttpService:JSONEncode(Library.Settings)
            wf(SETTINGS_FILE, encoded)
        end)
    end
end

local function loadSavedSettings()
    local rf = (type(readfile) == "function" and readfile) or nil
    if rf then
        local ok, data = pcall(rf, SETTINGS_FILE)
        if ok and data and data ~= "" then
            local decodedOk, parsed = pcall(HttpService.JSONDecode, HttpService, data)
            if decodedOk and type(parsed) == "table" then
                for k, v in pairs(parsed) do
                    if k ~= "AutoChallenge" then
                        Library.Settings[k] = v
                    end
                end
            end
        end
    end
    if Library.Settings.AntiAfk == nil then
        Library.Settings.AntiAfk = true
    end
end

loadSavedSettings()

-- Global Anti-AFK Service (Dual Method: VirtualUser + VirtualInputManager fallback)
local function setupAntiAfk()
    task.spawn(function()
        local player = Players.LocalPlayer
        while not player do
            Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
            player = Players.LocalPlayer
        end

        local virtualUser = nil
        pcall(function()
            virtualUser = game:GetService("VirtualUser")
        end)

        local virtualInputManager = nil
        pcall(function()
            virtualInputManager = game:GetService("VirtualInputManager")
        end)

        player.Idled:Connect(function()
            if not Library.Settings.AntiAfk then return end
            local handled = false
            if virtualUser then
                pcall(function()
                    virtualUser:CaptureController()
                    virtualUser:ClickButton2(Vector2.new())
                    handled = true
                end)
            end
            if not handled and virtualInputManager then
                pcall(function()
                    virtualInputManager:SendKeyEvent(true, Enum.KeyCode.RightControl, false, game)
                    task.wait(0.05)
                    virtualInputManager:SendKeyEvent(false, Enum.KeyCode.RightControl, false, game)
                end)
            end
        end)
    end)
end

setupAntiAfk()

local springBounce = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local pressSquish = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local glintTween = TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local rippleTween = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local toggleSlide = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local windowPopOpen = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local windowSquishClose = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

function Library.ApplyCartoonScrollbar(scroll: ScrollingFrame)
    scroll.ScrollBarThickness = 6
    scroll.ScrollBarImageColor3 = Color3.fromRGB(182, 130, 248)
    scroll.TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png"
    scroll.BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png"
    scroll.MidImage = "rbxasset://textures/ui/Scroll/scroll-middle.png"
end

local function applyCartoonSurface(target: GuiObject, zIndex: number, cornerRad: number, withMovingDots: boolean)
    local grain = Instance.new("ImageLabel")
    grain.Name = "RoughGrain"
    grain.Size = UDim2.fromScale(1, 1)
    grain.BackgroundTransparency = 1
    grain.Image = "rbxassetid://13062441566"
    grain.ImageTransparency = 0.89
    grain.ScaleType = Enum.ScaleType.Tile
    grain.TileSize = UDim2.fromOffset(85, 85)
    grain.ZIndex = zIndex
    grain.Parent = target
    Instance.new("UICorner", grain).CornerRadius = UDim.new(0, cornerRad)

    if withMovingDots then
        local dotsHolder = Instance.new("Frame")
        dotsHolder.Name = "DotsClipper"
        dotsHolder.Size = UDim2.fromScale(1, 1)
        dotsHolder.BackgroundTransparency = 1
        dotsHolder.ClipsDescendants = true
        dotsHolder.ZIndex = zIndex
        dotsHolder.Parent = target
        Instance.new("UICorner", dotsHolder).CornerRadius = UDim.new(0, cornerRad)

        local dots = Instance.new("ImageLabel")
        dots.Name = "LoopingDots"
        dots.Size = UDim2.new(1, 56, 1, 56)
        dots.Position = UDim2.fromOffset(0, 0)
        dots.BackgroundTransparency = 1
        dots.Image = "rbxassetid://6071575925"
        dots.ImageColor3 = Color3.fromRGB(245, 230, 255)
        dots.ImageTransparency = 0.86
        dots.ScaleType = Enum.ScaleType.Tile
        dots.TileSize = UDim2.fromOffset(28, 28)
        dots.ZIndex = zIndex
        dots.Parent = dotsHolder

        task.spawn(function()
            local loopDuration = 5.5
            while dots and dots.Parent do
                if Library.Settings.Animations and Library.Settings.MovingPattern then
                    dots.Position = UDim2.fromOffset(0, 0)
                    local tw = TweenService:Create(dots, TweenInfo.new(loopDuration, Enum.EasingStyle.Linear), {
                        Position = UDim2.fromOffset(-28, -28)
                    })
                    tw:Play()
                    task.wait(loopDuration)
                else
                    task.wait(0.5)
                end
            end
        end)
    end
end
Library.ApplyCartoonSurface = applyCartoonSurface

local function spawnClickRipple(btn: GuiButton, inputPos: Vector3)
    if not (Library.Settings.Animations and Library.Settings.ClickRipple) then return end
    local relX = inputPos.X - btn.AbsolutePosition.X
    local relY = inputPos.Y - btn.AbsolutePosition.Y

    local ripple = Instance.new("Frame")
    ripple.Name = "ClickRipple"
    ripple.AnchorPoint = Vector2.new(0.5, 0.5)
    ripple.Position = UDim2.fromOffset(relX, relY)
    ripple.Size = UDim2.fromOffset(0, 0)
    ripple.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    ripple.BackgroundTransparency = 0.45
    ripple.BorderSizePixel = 0
    ripple.ZIndex = btn.ZIndex + 4
    ripple.Parent = btn
    Instance.new("UICorner", ripple).CornerRadius = UDim.new(1, 0)

    local targetSize = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 2.1
    local tw = TweenService:Create(ripple, rippleTween, {
        Size = UDim2.fromOffset(targetSize, targetSize),
        BackgroundTransparency = 1
    })
    tw:Play()
    tw.Completed:Connect(function()
        ripple:Destroy()
    end)
end

function Library.AttachInteractiveEffects(btn: GuiButton, scaleTarget: any)
    btn.ClipsDescendants = true

    local targetObj: Instance = (typeof(scaleTarget) == "Instance") and scaleTarget or btn
    if targetObj:IsA("GuiObject") and targetObj.AnchorPoint ~= Vector2.new(0.5, 0.5) then
        local curPos = targetObj.Position
        local curSize = targetObj.Size
        targetObj.AnchorPoint = Vector2.new(0.5, 0.5)
        targetObj.Position = UDim2.new(
            curPos.X.Scale + curSize.X.Scale * 0.5,
            curPos.X.Offset + curSize.X.Offset * 0.5,
            curPos.Y.Scale + curSize.Y.Scale * 0.5,
            curPos.Y.Offset + curSize.Y.Offset * 0.5
        )
    end

    local uiScale = targetObj:FindFirstChildOfClass("UIScale")
    if not uiScale then
        uiScale = Instance.new("UIScale")
        uiScale.Scale = 1
        uiScale.Parent = targetObj
    end

    if not btn:GetAttribute("NoDotsPattern") and not btn:FindFirstChild("DotsClipper") then
        local btnCorner = btn:FindFirstChildOfClass("UICorner")
        local radius = btnCorner and btnCorner.CornerRadius.Offset or 10
        applyCartoonSurface(btn, btn.ZIndex + 1, radius, true)
    end

    local glint = Instance.new("Frame")
    glint.Name = "AnimeGlint"
    glint.Size = UDim2.new(0.26, 0, 2.6, 0)
    glint.Position = UDim2.new(-0.7, 0, -0.8, 0)
    glint.Rotation = 22
    glint.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    glint.BackgroundTransparency = 0.52
    glint.BorderSizePixel = 0
    glint.ZIndex = btn.ZIndex + 3
    glint.Parent = btn
    Instance.new("UICorner", glint).CornerRadius = UDim.new(1, 0)

    local sharpLine = Instance.new("Frame")
    sharpLine.Size = UDim2.new(0.2, 0, 1, 0)
    sharpLine.Position = UDim2.new(1.15, 0, 0, 0)
    sharpLine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    sharpLine.BackgroundTransparency = 0.35
    sharpLine.BorderSizePixel = 0
    sharpLine.ZIndex = btn.ZIndex + 3
    sharpLine.Parent = glint

    local isHovered = false

    btn.MouseEnter:Connect(function()
        isHovered = true
        if Library.Settings.Animations then
            TweenService:Create(uiScale, springBounce, { Scale = 1.05 }):Play()
            if Library.Settings.AnimeGlint then
                glint.Position = UDim2.new(-0.7, 0, -0.8, 0)
                glint.BackgroundTransparency = 0.50
                TweenService:Create(glint, glintTween, {
                    Position = UDim2.new(1.5, 0, -0.8, 0),
                    BackgroundTransparency = 0.85
                }):Play()
            end
        end
    end)

    btn.MouseLeave:Connect(function()
        isHovered = false
        if Library.Settings.Animations then
            TweenService:Create(uiScale, springBounce, { Scale = 1 }):Play()
        end
    end)

    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            spawnClickRipple(btn, input.Position)
            if Library.Settings.Animations then
                TweenService:Create(uiScale, pressSquish, { Scale = 0.92 }):Play()
            end
        end
    end)

    btn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if Library.Settings.Animations then
                local targetScale = isHovered and 1.05 or 1
                TweenService:Create(uiScale, springBounce, { Scale = targetScale }):Play()
            end
        end
    end)
end

local wiggleData = {}
function Library.StepWiggle(label: TextLabel)
    if not Library.Settings.Animations then return end
    if not wiggleData[label] then
        wiggleData[label] = {
            BaseSize = label.TextSize,
            Dir = -1,
            TwTilt = nil,
            TwBack = nil
        }
    end
    local data = wiggleData[label]
    data.Dir = -data.Dir

    if data.TwTilt then data.TwTilt:Cancel() end
    if data.TwBack then data.TwBack:Cancel() end

    data.TwTilt = TweenService:Create(label, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Rotation = data.Dir * 14,
        TextSize = data.BaseSize + 3.5
    })
    data.TwTilt:Play()

    task.delay(0.08, function()
        data.TwBack = TweenService:Create(label, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Rotation = 0,
            TextSize = data.BaseSize
        })
        data.TwBack:Play()
    end)
end

function Library.CreateWindow(config: {Title: string, Name: string, Size: UDim2?, OnUnload: (() -> ())?})
    local self = setmetatable({}, Library)
    local width = config.Size and config.Size.X.Offset or 660
    local height = config.Size and config.Size.Y.Offset or 440

    pcall(function()
        local oldB = CoreGui:FindFirstChild("BehindTheDark_Blackout")
        if oldB then oldB:Destroy() end
        local p = Players.LocalPlayer
        if p and p:FindFirstChild("PlayerGui") then
            local oldPB = p.PlayerGui:FindFirstChild("BehindTheDark_Blackout")
            if oldPB then oldPB:Destroy() end
        end
    end)

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = config.Name or "BehindTheDarkHub"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 999999
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local success = pcall(function() screenGui.Parent = CoreGui end)
    if not success then
        local p = Players.LocalPlayer
        screenGui.Parent = p and p:FindFirstChild("PlayerGui")
    end
    self.Gui = screenGui

    local blackoutGui = Instance.new("ScreenGui")
    blackoutGui.Name = "BehindTheDark_Blackout"
    blackoutGui.ResetOnSpawn = false
    blackoutGui.IgnoreGuiInset = true
    blackoutGui.DisplayOrder = 999998
    pcall(function() blackoutGui.Parent = CoreGui end)
    if not blackoutGui.Parent then
        local p = Players.LocalPlayer
        blackoutGui.Parent = p and p:FindFirstChild("PlayerGui")
    end

    local blackout = Instance.new("Frame")
    blackout.Name = "BlackoutFrame"
    blackout.Size = UDim2.fromScale(1, 1)
    blackout.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    blackout.BackgroundTransparency = 0
    blackout.BorderSizePixel = 0
    blackout.ZIndex = 1
    blackout.Visible = false
    blackout.Parent = blackoutGui
    self.BlackoutFrame = blackout

    local defaultPos = UDim2.fromScale(0.5, 0.5)
    if Library.Settings.WindowPos and type(Library.Settings.WindowPos) == "table" then
        defaultPos = UDim2.new(
            Library.Settings.WindowPos.XScale or 0.5,
            Library.Settings.WindowPos.XOffset or 0,
            Library.Settings.WindowPos.YScale or 0.5,
            Library.Settings.WindowPos.YOffset or 0
        )
    end

    local outerBorder = Instance.new("Frame")
    outerBorder.Name = "MainOuterBorder"
    outerBorder.AnchorPoint = Vector2.new(0.5, 0.5)
    outerBorder.Size = UDim2.fromOffset(width, height)
    outerBorder.Position = defaultPos
    outerBorder.BackgroundColor3 = Color3.fromRGB(185, 140, 245)
    outerBorder.BorderSizePixel = 0
    outerBorder.Active = true
    outerBorder.ZIndex = 2
    outerBorder.Parent = screenGui
    Instance.new("UICorner", outerBorder).CornerRadius = UDim.new(0, 26)

    local mainBlackStroke = Instance.new("UIStroke")
    mainBlackStroke.Parent = outerBorder
    mainBlackStroke.Thickness = 4.5
    mainBlackStroke.Color = Color3.fromRGB(24, 6, 38)

    local function getSavedScale(): number
        return math.clamp(tonumber(Library.Settings.UIScale) or 100, 100, 200) / 100
    end

    local windowScale = Instance.new("UIScale")
    windowScale.Scale = getSavedScale()
    windowScale.Parent = outerBorder
    self.WindowScale = windowScale

    local card = Instance.new("Frame")
    card.Name = "MainCard"
    card.Size = UDim2.new(1, -6, 1, -6)
    card.Position = UDim2.fromOffset(3, 3)
    card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    card.BorderSizePixel = 0
    card.ClipsDescendants = true
    card.ZIndex = 2
    card.Active = false
    card.Parent = outerBorder
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 23)

    local bgGradient = Instance.new("UIGradient")
    bgGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(168, 122, 232)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(124, 82, 190)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 48, 142))
    })
    bgGradient.Rotation = 90
    bgGradient.Parent = card

    applyCartoonSurface(card, 2, 23, true)
    self.MainCard = outerBorder
    self.CardInner = card

    local isToggling = false
    function self.ToggleVisibility(_)
        if isToggling then return end
        isToggling = true

        if outerBorder.Visible then
            if Library.Settings.Animations then
                local tw = TweenService:Create(windowScale, windowSquishClose, { Scale = 0.05 })
                tw:Play()
                tw.Completed:Wait()
            end
            outerBorder.Visible = false
            windowScale.Scale = getSavedScale()
        else
            windowScale.Scale = 0.05
            outerBorder.Visible = true
            if Library.Settings.Animations then
                local tw = TweenService:Create(windowScale, windowPopOpen, { Scale = getSavedScale() })
                tw:Play()
                tw.Completed:Wait()
            else
                windowScale.Scale = getSavedScale()
            end
        end
        isToggling = false
    end

    UserInputService.InputBegan:Connect(function(input, gpe)
        if not gpe and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.RightShift then
            self:ToggleVisibility()
        end
    end)

    -- Ghost Drag Frame (เงาลากสีม่วงไล่สีซ้ายไปขวาลูป)
    local ghostFrame = Instance.new("Frame")
    ghostFrame.Name = "GhostDragFrame"
    ghostFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    ghostFrame.Size = UDim2.fromOffset(width, height)
    ghostFrame.Position = defaultPos
    ghostFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    ghostFrame.BackgroundTransparency = 0.65
    ghostFrame.BorderSizePixel = 0
    ghostFrame.ZIndex = 1
    ghostFrame.Visible = false
    ghostFrame.Parent = screenGui
    Instance.new("UICorner", ghostFrame).CornerRadius = UDim.new(0, 26)

    local ghostStroke = Instance.new("UIStroke")
    ghostStroke.Parent = ghostFrame
    ghostStroke.Thickness = 3
    ghostStroke.Color = Color3.fromRGB(215, 175, 255)
    ghostStroke.Transparency = 0.3

    local ghostGrad = Instance.new("UIGradient")
    ghostGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.0, Color3.fromRGB(150, 80, 230)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(220, 160, 255)),
        ColorSequenceKeypoint.new(1.0, Color3.fromRGB(150, 80, 230))
    })
    ghostGrad.Offset = Vector2.new(-1, 0)
    ghostGrad.Parent = ghostFrame

    task.spawn(function()
        while ghostFrame and ghostFrame.Parent do
            if ghostFrame.Visible and Library.Settings.Animations then
                ghostGrad.Offset = Vector2.new(-1, 0)
                local twGrad = TweenService:Create(ghostGrad, TweenInfo.new(1.8, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                twGrad:Play()
                twGrad.Completed:Wait()
            else
                task.wait(0.3)
            end
        end
    end)

    local isDragging = false
    local dragStartMouse = Vector3.new()
    local dragStartPos = UDim2.new()

    UserInputService.InputChanged:Connect(function(input)
        if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStartMouse
            ghostFrame.Position = UDim2.new(dragStartPos.X.Scale, dragStartPos.X.Offset + delta.X, dragStartPos.Y.Scale, dragStartPos.Y.Offset + delta.Y)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if isDragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            isDragging = false
            ghostFrame.Visible = false

            local targetPos = ghostFrame.Position
            if Library.Settings.Animations then
                local twMove = TweenService:Create(outerBorder, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                    Position = targetPos
                })
                twMove:Play()
            else
                outerBorder.Position = targetPos
            end

            Library.Settings.WindowPos = {
                XScale = targetPos.X.Scale,
                XOffset = targetPos.X.Offset,
                YScale = targetPos.Y.Scale,
                YOffset = targetPos.Y.Offset
            }
            Library.SaveSettings()
        end
    end)

    -- แถบ Title Bar
    local titleRim = Instance.new("Frame")
    titleRim.Size = UDim2.new(1, -28, 0, 44)
    titleRim.Position = UDim2.fromOffset(14, 12)
    titleRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
    titleRim.BorderSizePixel = 0
    titleRim.ZIndex = 4
    titleRim.Parent = card
    Instance.new("UICorner", titleRim).CornerRadius = UDim.new(0, 15)
    local tpStroke = Instance.new("UIStroke")
    tpStroke.Parent = titleRim
    tpStroke.Thickness = 3
    tpStroke.Color = Color3.fromRGB(22, 5, 36)

    local titlePlate = Instance.new("Frame")
    titlePlate.Size = UDim2.new(1, -4, 1, -4)
    titlePlate.Position = UDim2.fromOffset(2, 2)
    titlePlate.BackgroundColor3 = Color3.fromRGB(40, 14, 66)
    titlePlate.BorderSizePixel = 0
    titlePlate.ZIndex = 4
    titlePlate.Parent = titleRim
    Instance.new("UICorner", titlePlate).CornerRadius = UDim.new(0, 13)

    titleRim.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isDragging = true
            dragStartMouse = input.Position
            dragStartPos = outerBorder.Position

            ghostFrame.Size = outerBorder.Size
            ghostFrame.Position = outerBorder.Position
            ghostFrame.Visible = true
        end
    end)

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(0, 185, 1, 0)
    titleLabel.Position = UDim2.fromOffset(14, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = config.Title or "BEHIND THE DARK"
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.TextSize = 15.5
    titleLabel.Font = Enum.Font.FredokaOne
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.ZIndex = 6
    titleLabel.Parent = titlePlate

    local rainbowGrad = Instance.new("UIGradient")
    rainbowGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 75, 75)),
        ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 185, 50)),
        ColorSequenceKeypoint.new(0.40, Color3.fromRGB(255, 245, 80)),
        ColorSequenceKeypoint.new(0.60, Color3.fromRGB(80, 240, 125)),
        ColorSequenceKeypoint.new(0.80, Color3.fromRGB(80, 205, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(215, 95, 255))
    })
    rainbowGrad.Parent = titleLabel

    local titleStroke = Instance.new("UIStroke")
    titleStroke.Parent = titleLabel
    titleStroke.Thickness = 3.5
    titleStroke.Color = Color3.fromRGB(22, 5, 36)

    task.spawn(function()
        while titleLabel and titleLabel.Parent do
            if Library.Settings.Animations then
                rainbowGrad.Offset = Vector2.new(-1, 0)
                local tw = TweenService:Create(rainbowGrad, TweenInfo.new(3, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                tw:Play()
                tw.Completed:Wait()
            else
                task.wait(0.5)
            end
        end
    end)

    -- Session start clock for map usage time
    local sessionStartTime = os.clock()

    -- Widget แสดง CPU | GPU | Ping | Memory | Time (โปร่งใส ไม่มีพื้นหลัง สีบอกระดับความอันตราย)
    local perfBadge = Instance.new("Frame")
    perfBadge.Size = UDim2.new(1, -330, 0, 28)
    perfBadge.Position = UDim2.new(0, 205, 0.5, -14)
    perfBadge.BackgroundTransparency = 1
    perfBadge.BorderSizePixel = 0
    perfBadge.ZIndex = 6
    perfBadge.Parent = titlePlate

    local perfLabel = Instance.new("TextLabel")
    perfLabel.Size = UDim2.fromScale(1, 1)
    perfLabel.BackgroundTransparency = 1
    perfLabel.RichText = true
    perfLabel.Text = "CPU: -- | MEM: -- | --ms | 00:00"
    perfLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    perfLabel.TextSize = 11.5
    perfLabel.Font = Enum.Font.FredokaOne
    perfLabel.TextXAlignment = Enum.TextXAlignment.Center
    perfLabel.ZIndex = 7
    perfLabel.Parent = perfBadge

    local function getColoredMetric(label: string, val: number, unit: string, greenMin: number, greenMax: number, yellowMax: number, invert: boolean?): string
        -- invert: true if higher is better (like FPS), false/nil if lower is better (like Ping, Memory)
        local colorHex = "#75f560" -- Green (Safe/Good)
        if invert then
            if val < greenMin then
                colorHex = "#ff4d55" -- Red (Danger)
            elseif val < greenMax then
                colorHex = "#ffe15f" -- Yellow (Medium)
            else
                colorHex = "#75f560" -- Green (Good)
            end
        else
            if val > yellowMax then
                colorHex = "#ff4d55" -- Red (Danger)
            elseif val > greenMax then
                colorHex = "#ffe15f" -- Yellow (Medium)
            else
                colorHex = "#75f560" -- Green (Low/Safe)
            end
        end
        return string.format("%s: <font color=\"%s\">%d%s</font>", label, colorHex, math.floor(val), unit)
    end

    task.spawn(function()
        local frameCount = 0
        local lastTime = os.clock()
        local fps = 60
        RunService.RenderStepped:Connect(function()
            frameCount = frameCount + 1
            local cur = os.clock()
            if cur - lastTime >= 1 then
                fps = frameCount / (cur - lastTime)
                frameCount = 0
                lastTime = cur
            end
        end)

        while perfLabel and perfLabel.Parent do
            local ping = 0
            pcall(function()
                ping = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
            end)
            local mem = math.floor(StatsService:GetTotalMemoryUsageMb())
            local elapsed = math.floor(os.clock() - sessionStartTime)
            local elapsedStr = string.format("%02d:%02d", math.floor(elapsed / 60), elapsed % 60)
            if elapsed >= 3600 then
                elapsedStr = string.format("%02d:%02d:%02d", math.floor(elapsed / 3600), math.floor((elapsed % 3600) / 60), elapsed % 60)
            end

            local fpsStr = getColoredMetric("FPS", fps, "", 30, 50, 0, true)
            local memStr = getColoredMetric("MEM", mem, "M", 0, 700, 1200, false)
            local pingStr = getColoredMetric("PING", ping, "ms", 0, 120, 220, false)
            local timeStr = string.format("<font color=\"#b8a4f8\">%s</font>", elapsedStr)

            perfLabel.Text = string.format("%s | %s | %s | %s", fpsStr, memStr, pingStr, timeStr)
            task.wait(1)
        end
    end)

    -- ปุ่มปิด (ไม่มีข้อความ/ไอคอน)
    local closeBtnRim = Instance.new("Frame")
    closeBtnRim.Size = UDim2.fromOffset(30, 30)
    closeBtnRim.Position = UDim2.new(1, -36, 0.5, -15)
    closeBtnRim.BackgroundColor3 = Color3.fromRGB(255, 130, 140)
    closeBtnRim.BorderSizePixel = 0
    closeBtnRim.ZIndex = 6
    closeBtnRim.Parent = titlePlate
    Instance.new("UICorner", closeBtnRim).CornerRadius = UDim.new(0, 10)
    local cbStroke = Instance.new("UIStroke")
    cbStroke.Parent = closeBtnRim
    cbStroke.Thickness = 2.5
    cbStroke.Color = Color3.fromRGB(22, 5, 36)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(1, -4, 1, -4)
    closeBtn.Position = UDim2.fromOffset(2, 2)
    closeBtn.BackgroundColor3 = Color3.fromRGB(235, 65, 75)
    closeBtn.Text = ""
    closeBtn.BorderSizePixel = 0
    closeBtn.AutoButtonColor = false
    closeBtn.ZIndex = 7
    closeBtn.Parent = closeBtnRim
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
    Library.AttachInteractiveEffects(closeBtn, closeBtnRim)

    closeBtn.Activated:Connect(function()
        if self.LockConnection then
            self.LockConnection:Disconnect()
            self.LockConnection = nil
        end
        if config.OnUnload then pcall(config.OnUnload) end
        blackoutGui:Destroy()
        screenGui:Destroy()
    end)

    -- ปุ่ม Settings (ไม่มีข้อความ/ไอคอน)
    local setBtnRim = Instance.new("Frame")
    setBtnRim.Size = UDim2.fromOffset(30, 30)
    setBtnRim.Position = UDim2.new(1, -72, 0.5, -15)
    setBtnRim.BackgroundColor3 = Color3.fromRGB(255, 235, 130)
    setBtnRim.BorderSizePixel = 0
    setBtnRim.ZIndex = 6
    setBtnRim.Parent = titlePlate
    Instance.new("UICorner", setBtnRim).CornerRadius = UDim.new(0, 10)
    local sbStroke = Instance.new("UIStroke")
    sbStroke.Parent = setBtnRim
    sbStroke.Thickness = 2.5
    sbStroke.Color = Color3.fromRGB(22, 5, 36)

    local settingsBtn = Instance.new("TextButton")
    settingsBtn.Size = UDim2.new(1, -4, 1, -4)
    settingsBtn.Position = UDim2.fromOffset(2, 2)
    settingsBtn.BackgroundColor3 = Color3.fromRGB(250, 195, 45)
    settingsBtn.Text = ""
    settingsBtn.BorderSizePixel = 0
    settingsBtn.AutoButtonColor = false
    settingsBtn.ZIndex = 7
    settingsBtn.Parent = setBtnRim
    Instance.new("UICorner", settingsBtn).CornerRadius = UDim.new(0, 8)
    Library.AttachInteractiveEffects(settingsBtn, setBtnRim)

    -- ปุ่ม 3D (ขนาด 30x30 เท่ากับปุ่มตั้งค่าและปุ่มปิด)
    local btn3DRim = Instance.new("Frame")
    btn3DRim.Size = UDim2.fromOffset(30, 30)
    btn3DRim.Position = UDim2.new(1, -108, 0.5, -15)
    btn3DRim.BackgroundColor3 = Color3.fromRGB(190, 255, 145)
    btn3DRim.BorderSizePixel = 0
    btn3DRim.ZIndex = 6
    btn3DRim.Parent = titlePlate
    Instance.new("UICorner", btn3DRim).CornerRadius = UDim.new(0, 10)
    local b3ds = Instance.new("UIStroke")
    b3ds.Parent = btn3DRim
    b3ds.Thickness = 2.5
    b3ds.Color = Color3.fromRGB(22, 5, 36)

    local btn3D = Instance.new("TextButton")
    btn3D.Size = UDim2.new(1, -4, 1, -4)
    btn3D.Position = UDim2.fromOffset(2, 2)
    btn3D.BackgroundColor3 = Color3.fromRGB(115, 225, 70)
    btn3D.Text = "3D"
    btn3D.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn3D.TextSize = 12
    btn3D.Font = Enum.Font.FredokaOne
    btn3D.BorderSizePixel = 0
    btn3D.AutoButtonColor = false
    btn3D.ZIndex = 7
    btn3D.Parent = btn3DRim
    Instance.new("UICorner", btn3D).CornerRadius = UDim.new(0, 8)
    local b3dts = Instance.new("UIStroke")
    b3dts.Parent = btn3D
    b3dts.Thickness = 2
    b3dts.Color = Color3.fromRGB(22, 5, 36)
    Library.AttachInteractiveEffects(btn3D, btn3DRim)

    local is3DActive = true
    local originalCamType = Enum.CameraType.Custom
    local originalCamCFrame = nil

    local function applyUltraLow(enable: boolean)
        pcall(function()
            if type(setfpscap) == "function" then
                setfpscap(enable and 15 or 60)
            end
            local rend = settings():FindFirstChild("Rendering")
            if rend then
                rend.QualityLevel = enable and 1 or 0
            end
            RunService:Set3dRenderingEnabled(not enable)
        end)
    end

    btn3D.Activated:Connect(function()
        is3DActive = not is3DActive
        local cam = workspace.CurrentCamera

        if not is3DActive then
            pcall(function()
                if cam then
                    originalCamType = cam.CameraType
                    originalCamCFrame = cam.CFrame
                    cam.CameraType = Enum.CameraType.Scriptable
                end
            end)
            self.BlackoutFrame.Visible = true

            if self.LockConnection then self.LockConnection:Disconnect() end
            self.LockConnection = RunService.RenderStepped:Connect(function()
                if not is3DActive then
                    local c = workspace.CurrentCamera
                    if c then
                        c.CameraType = Enum.CameraType.Scriptable
                        c.CFrame = CFrame.new(0, 50000, 0)
                    end
                    if self.BlackoutFrame and not self.BlackoutFrame.Visible then
                        self.BlackoutFrame.Visible = true
                    end
                end
            end)

            applyUltraLow(true)

            btn3DRim.BackgroundColor3 = Color3.fromRGB(160, 160, 170)
            btn3D.BackgroundColor3 = Color3.fromRGB(120, 120, 130)
            btn3D.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            if self.LockConnection then
                self.LockConnection:Disconnect()
                self.LockConnection = nil
            end
            pcall(function()
                if cam then
                    cam.CameraType = originalCamType or Enum.CameraType.Custom
                    if originalCamCFrame then cam.CFrame = originalCamCFrame end
                end
            end)

            applyUltraLow(false)

            self.BlackoutFrame.Visible = false
            btn3DRim.BackgroundColor3 = Color3.fromRGB(190, 255, 145)
            btn3D.BackgroundColor3 = Color3.fromRGB(115, 225, 70)
            btn3D.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
    end)

    local mainView = Instance.new("Frame")
    mainView.Name = "MainView"
    mainView.Size = UDim2.new(1, 0, 1, -64)
    mainView.Position = UDim2.fromOffset(0, 64)
    mainView.BackgroundTransparency = 1
    mainView.ZIndex = 3
    mainView.Parent = card
    self.MainView = mainView

    local function createColumnTray(pos: UDim2, size: UDim2, customParent: Instance?)
        local trayRim = Instance.new("Frame")
        trayRim.Size = size
        trayRim.Position = pos
        trayRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
        trayRim.BorderSizePixel = 0
        trayRim.ZIndex = 3
        trayRim.Parent = customParent or mainView
        Instance.new("UICorner", trayRim).CornerRadius = UDim.new(0, 20)
        
        local trayOuterBlack = Instance.new("UIStroke")
        trayOuterBlack.Parent = trayRim
        trayOuterBlack.Thickness = 3.5
        trayOuterBlack.Color = Color3.fromRGB(22, 5, 36)

        local trayInner = Instance.new("Frame")
        trayInner.Size = UDim2.new(1, -6, 1, -6)
        trayInner.Position = UDim2.fromOffset(3, 3)
        trayInner.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
        trayInner.BorderSizePixel = 0
        trayInner.ZIndex = 3
        trayInner.Parent = trayRim
        Instance.new("UICorner", trayInner).CornerRadius = UDim.new(0, 17)

        applyCartoonSurface(trayInner, 3, 17, true)

        local container = Instance.new("ScrollingFrame")
        container.Size = UDim2.new(1, -12, 1, -16)
        container.Position = UDim2.fromOffset(6, 8)
        container.BackgroundTransparency = 1
        container.BorderSizePixel = 0
        container.ScrollBarThickness = 0
        container.ScrollingDirection = Enum.ScrollingDirection.Y
        container.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
        container.CanvasSize = UDim2.fromOffset(0, 0)
        container.ClipsDescendants = true
        container.ZIndex = 4
        container.Parent = trayInner

        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 4)
        pad.PaddingRight = UDim.new(0, 4)
        pad.PaddingTop = UDim.new(0, 2)
        pad.Parent = container

        local function updateCanvasSize()
            local maxY = 0
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible then
                    local bottom = child.Position.Y.Offset + child.Size.Y.Offset
                    if bottom > maxY then
                        maxY = bottom
                    end
                end
            end
            container.CanvasSize = UDim2.fromOffset(0, maxY + 12)
        end

        container.ChildAdded:Connect(function(child)
            if child:IsA("GuiObject") then
                child:GetPropertyChangedSignal("Position"):Connect(updateCanvasSize)
                child:GetPropertyChangedSignal("Size"):Connect(updateCanvasSize)
                child:GetPropertyChangedSignal("Visible"):Connect(updateCanvasSize)
            end
            task.defer(updateCanvasSize)
        end)
        container.ChildRemoved:Connect(function()
            task.defer(updateCanvasSize)
        end)

        return container, trayRim
    end

    local leftContainer, leftRim = createColumnTray(UDim2.fromOffset(14, 0), UDim2.new(0.5, -20, 1, -12))
    local rightContainer, rightRim = createColumnTray(UDim2.new(0.5, 6, 0, 0), UDim2.new(0.5, -20, 1, -12))
    self.LeftColumn = leftContainer
    self.RightColumn = rightContainer
    self._defaultTrays = { leftRim, rightRim }
    self._createColumnTray = createColumnTray
    self._tabs = {}
    self._activeTab = nil
    self._tabBar = nil

    function self.CreateSubTray(_, pos: UDim2, size: UDim2, customParent: Instance?)
        local c = createColumnTray(pos, size, customParent)
        return c
    end

    -- ========================================================
    -- SETTINGS PAGE (2-COLUMN STANDARD LAYOUT)
    -- ========================================================
    local settingsPage = Instance.new("Frame")
    settingsPage.Name = "SettingsPage"
    settingsPage.Size = UDim2.fromScale(1, 1)
    settingsPage.BackgroundTransparency = 1
    settingsPage.Visible = false
    settingsPage.ZIndex = 3
    settingsPage.Parent = mainView

    local settingsLeft, _ = createColumnTray(UDim2.new(0, 0, 0, 0), UDim2.new(0.5, -5, 1, 0), settingsPage)
    local settingsRight, _ = createColumnTray(UDim2.new(0.5, 5, 0, 0), UDim2.new(0.5, -5, 1, 0), settingsPage)

    local sLeftY = 0
    local function createSettingRow(text: string, settingKey: string, onToggle: ((boolean) -> ())?)
        local rowShadow = Instance.new("Frame")
        rowShadow.Size = UDim2.new(1, 0, 0, 42)
        rowShadow.Position = UDim2.fromOffset(0, sLeftY)
        rowShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
        rowShadow.BorderSizePixel = 0
        rowShadow.ZIndex = 4
        rowShadow.Parent = settingsLeft
        Instance.new("UICorner", rowShadow).CornerRadius = UDim.new(0, 12)
        sLeftY = sLeftY + 48

        local rowRim = Instance.new("Frame")
        rowRim.Size = UDim2.new(1, 0, 0, 39)
        rowRim.Position = UDim2.fromOffset(0, 0)
        rowRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
        rowRim.BorderSizePixel = 0
        rowRim.ZIndex = 5
        rowRim.Parent = rowShadow
        Instance.new("UICorner", rowRim).CornerRadius = UDim.new(0, 12)
        local rs = Instance.new("UIStroke")
        rs.Parent = rowRim
        rs.Thickness = 2.2
        rs.Color = Color3.fromRGB(22, 5, 36)

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -4, 1, -4)
        row.Position = UDim2.fromOffset(2, 2)
        row.BackgroundColor3 = Color3.fromRGB(44, 14, 70)
        row.BorderSizePixel = 0
        row.ZIndex = 6
        row.Parent = rowRim
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 10)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -64, 1, 0)
        lbl.Position = UDim2.fromOffset(10, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(255, 225, 95)
        lbl.TextSize = 12.5
        lbl.Font = Enum.Font.FredokaOne
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.ZIndex = 7
        lbl.Parent = row
        local ls = Instance.new("UIStroke")
        ls.Parent = lbl
        ls.Thickness = 2.2
        ls.Color = Color3.fromRGB(22, 5, 36)

        local switchTrack = Instance.new("TextButton")
        switchTrack.Size = UDim2.fromOffset(44, 22)
        switchTrack.Position = UDim2.new(1, -50, 0.5, -11)
        switchTrack.BackgroundColor3 = Color3.fromRGB(36, 12, 58)
        switchTrack.Text = ""
        switchTrack.BorderSizePixel = 0
        switchTrack.AutoButtonColor = false
        switchTrack.ZIndex = 7
        switchTrack.Parent = row
        Instance.new("UICorner", switchTrack).CornerRadius = UDim.new(1, 0)
        local sts = Instance.new("UIStroke")
        sts.Parent = switchTrack
        sts.Thickness = 2
        sts.Color = Color3.fromRGB(22, 5, 36)

        local thumb = Instance.new("Frame")
        thumb.Size = UDim2.fromOffset(18, 18)
        thumb.Position = Library.Settings[settingKey] and UDim2.fromOffset(23, 2) or UDim2.fromOffset(2, 2)
        thumb.BackgroundColor3 = Library.Settings[settingKey] and Color3.fromRGB(115, 245, 85) or Color3.fromRGB(175, 175, 185)
        thumb.BorderSizePixel = 0
        thumb.ZIndex = 8
        thumb.Parent = switchTrack
        Instance.new("UICorner", thumb).CornerRadius = UDim.new(1, 0)

        Library.AttachInteractiveEffects(switchTrack, rowRim)

        local rowClickBtn = Instance.new("TextButton")
        rowClickBtn.Size = UDim2.fromScale(1, 1)
        rowClickBtn.BackgroundTransparency = 1
        rowClickBtn.Text = ""
        rowClickBtn.AutoButtonColor = false
        rowClickBtn.ZIndex = 6
        rowClickBtn.Parent = row
        Library.AttachInteractiveEffects(rowClickBtn, rowRim)

        local function doToggle()
            Library.Settings[settingKey] = not Library.Settings[settingKey]
            local active = Library.Settings[settingKey]
            Library.SaveSettings()

            TweenService:Create(thumb, toggleSlide, {
                Position = active and UDim2.fromOffset(23, 2) or UDim2.fromOffset(2, 2),
                BackgroundColor3 = active and Color3.fromRGB(115, 245, 85) or Color3.fromRGB(175, 175, 185)
            }):Play()

            if onToggle then onToggle(active) end
        end

        switchTrack.Activated:Connect(doToggle)
        rowClickBtn.Activated:Connect(doToggle)
    end

    local function applyUltraLowCpu(enabled: boolean)
        pcall(function()
            if type(setfpscap) == "function" then
                setfpscap(enabled and 15 or 60)
            end
            local rend = settings():FindFirstChild("Rendering")
            if rend then
                rend.QualityLevel = enabled and 1 or 0
            end
            RunService:Set3dRenderingEnabled(not enabled)
        end)
    end

    if Library.Settings.UltraLowCPU then
        task.spawn(function()
            task.wait(1)
            applyUltraLowCpu(true)
        end)
    end

    createSettingRow("All Animations", "Animations")
    createSettingRow("Looping Pattern", "MovingPattern")
    createSettingRow("Click Ripple", "ClickRipple")
    createSettingRow("Anime Glint", "AnimeGlint")
    createSettingRow("Anti-AFK (Prevent Kick)", "AntiAfk")
    createSettingRow("Ultra Low CPU (15 FPS)", "UltraLowCPU", function(val)
        applyUltraLowCpu(val)
    end)
    createSettingRow("Resource Saver (AFK/Bg)", "ResourceSaver")

    -- Right Column: Window Scale Slider (100% - 200%)
    do
        local scShadow = Instance.new("Frame")
        scShadow.Size = UDim2.new(1, 0, 0, 56)
        scShadow.Position = UDim2.fromOffset(0, 0)
        scShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
        scShadow.BorderSizePixel = 0
        scShadow.ZIndex = 4
        scShadow.Parent = settingsRight
        Instance.new("UICorner", scShadow).CornerRadius = UDim.new(0, 12)

        local scRim = Instance.new("Frame")
        scRim.Size = UDim2.new(1, 0, 0, 53)
        scRim.Position = UDim2.fromOffset(0, 0)
        scRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
        scRim.BorderSizePixel = 0
        scRim.ZIndex = 5
        scRim.Parent = scShadow
        Instance.new("UICorner", scRim).CornerRadius = UDim.new(0, 12)
        local scStroke = Instance.new("UIStroke", scRim)
        scStroke.Thickness = 2.2
        scStroke.Color = Color3.fromRGB(22, 5, 36)

        local scRow = Instance.new("Frame")
        scRow.Size = UDim2.new(1, -4, 1, -4)
        scRow.Position = UDim2.fromOffset(2, 2)
        scRow.BackgroundColor3 = Color3.fromRGB(44, 14, 70)
        scRow.BorderSizePixel = 0
        scRow.ZIndex = 6
        scRow.Parent = scRim
        Instance.new("UICorner", scRow).CornerRadius = UDim.new(0, 10)

        local curScalePct = math.clamp(tonumber(Library.Settings.UIScale) or 100, 100, 200)
        local scLbl = Instance.new("TextLabel")
        scLbl.Size = UDim2.new(1, -16, 0, 22)
        scLbl.Position = UDim2.fromOffset(8, 3)
        scLbl.BackgroundTransparency = 1
        scLbl.Font = Enum.Font.FredokaOne
        scLbl.TextSize = 12.5
        scLbl.Text = string.format("Window Scale: %d%%", curScalePct)
        scLbl.TextColor3 = Color3.fromRGB(255, 225, 95)
        scLbl.TextXAlignment = Enum.TextXAlignment.Left
        scLbl.ZIndex = 7
        scLbl.Parent = scRow
        local scls = Instance.new("UIStroke", scLbl)
        scls.Thickness = 2
        scls.Color = Color3.fromRGB(22, 5, 36)

        local trk = Instance.new("Frame")
        trk.Size = UDim2.new(1, -20, 0, 12)
        trk.Position = UDim2.fromOffset(10, 30)
        trk.BackgroundColor3 = Color3.fromRGB(26, 8, 42)
        trk.BorderSizePixel = 0
        trk.ZIndex = 7
        trk.Parent = scRow
        Instance.new("UICorner", trk).CornerRadius = UDim.new(1, 0)
        local trks = Instance.new("UIStroke", trk)
        trks.Thickness = 1.8
        trks.Color = Color3.fromRGB(22, 5, 36)

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new((curScalePct - 100) / 100, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(115, 245, 85)
        fill.BorderSizePixel = 0
        fill.ZIndex = 8
        fill.Parent = trk
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knb = Instance.new("Frame")
        knb.Size = UDim2.fromOffset(16, 16)
        knb.AnchorPoint = Vector2.new(0.5, 0.5)
        knb.Position = UDim2.new((curScalePct - 100) / 100, 0, 0.5, 0)
        knb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knb.BorderSizePixel = 0
        knb.ZIndex = 9
        knb.Parent = trk
        Instance.new("UICorner", knb).CornerRadius = UDim.new(1, 0)
        local knbs = Instance.new("UIStroke", knb)
        knbs.Thickness = 2
        knbs.Color = Color3.fromRGB(22, 5, 36)

        local hit = Instance.new("TextButton")
        hit.Size = UDim2.new(1, 10, 1, 12)
        hit.Position = UDim2.fromOffset(-5, -6)
        hit.BackgroundTransparency = 1
        hit.Text = ""
        hit.ZIndex = 10
        hit.Parent = trk

        local scDrag = false
        local function applyScaleAlpha(alpha: number, saveIt: boolean)
            alpha = math.clamp(alpha, 0, 1)
            local pct = math.floor(100 + 100 * alpha + 0.5)
            scLbl.Text = string.format("Window Scale: %d%%", pct)
            fill.Size = UDim2.new(alpha, 0, 1, 0)
            knb.Position = UDim2.new(alpha, 0, 0.5, 0)
            windowScale.Scale = pct / 100
            if saveIt then
                Library.Settings.UIScale = pct
                Library.SaveSettings()
            end
        end

        hit.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                scDrag = true
                local ax = trk.AbsolutePosition.X
                local aw = math.max(trk.AbsoluteSize.X, 1)
                applyScaleAlpha((input.Position.X - ax) / aw, false)
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if scDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local ax = trk.AbsolutePosition.X
                local aw = math.max(trk.AbsoluteSize.X, 1)
                applyScaleAlpha((input.Position.X - ax) / aw, false)
            end
        end)
        UserInputService.InputEnded:Connect(function(input)
            if scDrag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                scDrag = false
                local ax = trk.AbsolutePosition.X
                local aw = math.max(trk.AbsoluteSize.X, 1)
                applyScaleAlpha((input.Position.X - ax) / aw, true)
            end
        end)
    end

    -- Right Column: Discord Webhook URL
    local whShadow = Instance.new("Frame")
    whShadow.Size = UDim2.new(1, 0, 0, 48)
    whShadow.Position = UDim2.fromOffset(0, 64)
    whShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    whShadow.BorderSizePixel = 0
    whShadow.ZIndex = 4
    whShadow.Parent = settingsRight
    Instance.new("UICorner", whShadow).CornerRadius = UDim.new(0, 12)

    local whRim = Instance.new("Frame")
    whRim.Size = UDim2.new(1, 0, 0, 45)
    whRim.Position = UDim2.fromOffset(0, 0)
    whRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
    whRim.BorderSizePixel = 0
    whRim.ZIndex = 5
    whRim.Parent = whShadow
    Instance.new("UICorner", whRim).CornerRadius = UDim.new(0, 12)
    local whrs = Instance.new("UIStroke")
    whrs.Parent = whRim
    whrs.Thickness = 2.2
    whrs.Color = Color3.fromRGB(22, 5, 36)

    local whRow = Instance.new("Frame")
    whRow.Size = UDim2.new(1, -4, 1, -4)
    whRow.Position = UDim2.fromOffset(2, 2)
    whRow.BackgroundColor3 = Color3.fromRGB(44, 14, 70)
    whRow.BorderSizePixel = 0
    whRow.ZIndex = 6
    whRow.Parent = whRim
    Instance.new("UICorner", whRow).CornerRadius = UDim.new(0, 10)

    local whInput = Instance.new("TextBox")
    whInput.Size = UDim2.new(1, -16, 1, -10)
    whInput.Position = UDim2.fromOffset(8, 5)
    whInput.BackgroundColor3 = Color3.fromRGB(30, 9, 48)
    whInput.PlaceholderText = "Discord Webhook URL (https://...)"
    whInput.PlaceholderColor3 = Color3.fromRGB(150, 140, 175)
    whInput.Text = Library.Settings.DiscordWebhook or ""
    whInput.TextColor3 = Color3.fromRGB(255, 235, 120)
    whInput.TextSize = 11.5
    whInput.Font = Enum.Font.FredokaOne
    whInput.ClearTextOnFocus = false
    whInput.BorderSizePixel = 0
    whInput.ZIndex = 7
    whInput.Parent = whRow
    Instance.new("UICorner", whInput).CornerRadius = UDim.new(0, 8)
    local whis = Instance.new("UIStroke")
    whis.Parent = whInput
    whis.Thickness = 1.5
    whis.Color = Color3.fromRGB(22, 5, 36)

    whInput.FocusLost:Connect(function()
        local cleanUrl = whInput.Text:gsub("^%s*(.-)%s*$", "%1")
        Library.Settings.DiscordWebhook = cleanUrl
        Library.SaveSettings()
    end)

    -- AFK & Inactive Resource Saver listener
    task.spawn(function()
        local lastActive = os.clock()
        UserInputService.InputBegan:Connect(function()
            lastActive = os.clock()
        end)
        while card and card.Parent do
            task.wait(10)
            if Library.Settings.ResourceSaver then
                local isAfk = (os.clock() - lastActive > 600)
                if isAfk and Library.Settings.Animations then
                    Library.Settings.Animations = false
                elseif not isAfk and not Library.Settings.Animations then
                    Library.Settings.Animations = true
                end
            end
        end
    end)

    local function setSettingsOpen(open: boolean)
        settingsPage.Visible = open
        if self._tabs and #self._tabs > 0 then
            for _, tab in ipairs(self._tabs) do
                local isSel = (not open) and (tab == self._activeTab)
                tab.Page.Visible = isSel
                if tab._setSelectedVisual then
                    tab._setSelectedVisual(isSel)
                end
            end
        elseif self._defaultTrays then
            for _, tray in ipairs(self._defaultTrays) do
                tray.Visible = not open
            end
        end
    end

    self._closeSettings = function()
        if settingsPage.Visible then
            setSettingsOpen(false)
        end
    end

    settingsBtn.Activated:Connect(function()
        setSettingsOpen(not settingsPage.Visible)
    end)

    return self
end

function Library:GetColumn(side: string): Frame
    if side == "Left" then return self.LeftColumn
    elseif side == "Right" then return self.RightColumn
    else return self.LeftColumn end
end

function Library:SelectTab(nameOrTab: any)
    if not self._tabs then return end
    local target = nil
    for _, tab in ipairs(self._tabs) do
        if tab == nameOrTab or tab.Name == nameOrTab then
            target = tab
            break
        end
    end
    if not target then return end

    if self._closeSettings then
        self._closeSettings()
    end
    self._activeTab = target
    for _, tab in ipairs(self._tabs) do
        local isSel = (tab == target)
        tab.Page.Visible = isSel
        if tab._setSelectedVisual then
            tab._setSelectedVisual(isSel)
        end
    end
end

function Library:CreateTab(name: string)
    if not self._tabBar then
        for _, tray in ipairs(self._defaultTrays or {}) do
            tray.Visible = false
        end
        -- Move MainView to the right of the Left Sidebar
        self.MainView.Position = UDim2.fromOffset(136, 62)
        self.MainView.Size = UDim2.new(1, -136, 1, -62)

        -- Left Sidebar Tray
        local sbRim = Instance.new("Frame")
        sbRim.Name = "SidebarTray"
        sbRim.Size = UDim2.new(0, 120, 1, -74)
        sbRim.Position = UDim2.fromOffset(12, 62)
        sbRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
        sbRim.BorderSizePixel = 0
        sbRim.ZIndex = 9
        sbRim.Parent = self.CardInner
        Instance.new("UICorner", sbRim).CornerRadius = UDim.new(0, 16)
        local sbStroke = Instance.new("UIStroke", sbRim)
        sbStroke.Thickness = 3
        sbStroke.Color = Color3.fromRGB(22, 5, 36)

        local sbInner = Instance.new("Frame")
        sbInner.Size = UDim2.new(1, -6, 1, -6)
        sbInner.Position = UDim2.fromOffset(3, 3)
        sbInner.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
        sbInner.BorderSizePixel = 0
        sbInner.ZIndex = 9
        sbInner.Parent = sbRim
        Instance.new("UICorner", sbInner).CornerRadius = UDim.new(0, 13)
        applyCartoonSurface(sbInner, 9, 13, true)

        local tabBar = Instance.new("ScrollingFrame")
        tabBar.Name = "TabSidebar"
        tabBar.Size = UDim2.new(1, -10, 1, -12)
        tabBar.Position = UDim2.fromOffset(5, 6)
        tabBar.BackgroundTransparency = 1
        tabBar.BorderSizePixel = 0
        tabBar.ScrollBarThickness = 0
        tabBar.ScrollingDirection = Enum.ScrollingDirection.Y
        tabBar.AutomaticCanvasSize = Enum.AutomaticSize.Y
        tabBar.CanvasSize = UDim2.fromOffset(0, 0)
        tabBar.ZIndex = 10
        tabBar.Parent = sbInner

        local list = Instance.new("UIListLayout")
        list.FillDirection = Enum.FillDirection.Vertical
        list.HorizontalAlignment = Enum.HorizontalAlignment.Center
        list.Padding = UDim.new(0, 7)
        list.Parent = tabBar

        self._tabBar = tabBar
    end

    local tabShadow = Instance.new("Frame")
    tabShadow.Name = "TabBtn_" .. name
    tabShadow.Size = UDim2.new(1, -4, 0, 36)
    tabShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    tabShadow.BorderSizePixel = 0
    tabShadow.ZIndex = 11
    tabShadow.Parent = self._tabBar
    Instance.new("UICorner", tabShadow).CornerRadius = UDim.new(0, 12)

    local tabRim = Instance.new("Frame")
    tabRim.Size = UDim2.new(1, 0, 0, 33)
    tabRim.Position = UDim2.fromOffset(0, 0)
    tabRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
    tabRim.BorderSizePixel = 0
    tabRim.ZIndex = 12
    tabRim.Parent = tabShadow
    Instance.new("UICorner", tabRim).CornerRadius = UDim.new(0, 12)

    local tabStroke = Instance.new("UIStroke")
    tabStroke.Parent = tabRim
    tabStroke.Thickness = 2.5
    tabStroke.Color = Color3.fromRGB(22, 5, 36)

    local tabBtn = Instance.new("TextButton")
    tabBtn.Size = UDim2.new(1, -4, 1, -4)
    tabBtn.Position = UDim2.fromOffset(2, 2)
    tabBtn.BackgroundColor3 = Color3.fromRGB(62, 24, 98)
    tabBtn.BorderSizePixel = 0
    tabBtn.AutoButtonColor = false
    tabBtn.Text = ""
    tabBtn.ClipsDescendants = true
    tabBtn.ZIndex = 13
    tabBtn.Parent = tabRim
    Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 10)

    local tabLbl = Instance.new("TextLabel")
    tabLbl.Size = UDim2.new(1, -8, 1, 0)
    tabLbl.Position = UDim2.fromOffset(4, 0)
    tabLbl.BackgroundTransparency = 1
    tabLbl.Text = name
    tabLbl.TextColor3 = Color3.fromRGB(220, 200, 245)
    tabLbl.TextSize = 12.5
    tabLbl.TextWrapped = true
    tabLbl.Font = Enum.Font.FredokaOne
    tabLbl.ZIndex = 14
    tabLbl.Parent = tabBtn
    local tls = Instance.new("UIStroke")
    tls.Parent = tabLbl
    tls.Thickness = 2.4
    tls.Color = Color3.fromRGB(22, 5, 36)

    Library.AttachInteractiveEffects(tabBtn, tabShadow)

    local tabPage = Instance.new("Frame")
    tabPage.Name = "TabPage_" .. name
    tabPage.Size = UDim2.fromScale(1, 1)
    tabPage.BackgroundTransparency = 1
    tabPage.Visible = false
    tabPage.ZIndex = 3
    tabPage.Parent = self.MainView

    local leftCol = self._createColumnTray(UDim2.fromOffset(4, 0), UDim2.new(0.5, -10, 1, -12), tabPage)
    local rightCol = self._createColumnTray(UDim2.new(0.5, 2, 0, 0), UDim2.new(0.5, -14, 1, -12), tabPage)

    local libSelf = self
    local tabObj = {
        Name = name,
        Page = tabPage,
        Left = leftCol,
        Right = rightCol,
        _setSelectedVisual = function(active: boolean)
            tabRim.BackgroundColor3 = active and Color3.fromRGB(255, 225, 95) or Color3.fromRGB(98, 52, 148)
            tabBtn.BackgroundColor3 = active and Color3.fromRGB(168, 108, 245) or Color3.fromRGB(62, 24, 98)
            tabLbl.TextColor3 = active and Color3.fromRGB(255, 235, 130) or Color3.fromRGB(220, 200, 245)
        end,
    }

    function tabObj:GetColumn(side: string): Frame
        if side == "Right" then return self.Right end
        return self.Left
    end

    function tabObj:CreateToggle(side: string, text: string, yPos: number, colors: {On: Color3, Off: Color3}, default: boolean, callback: (boolean) -> ())
        return libSelf:CreateToggle(self:GetColumn(side), text, yPos, colors, default, callback)
    end

    function tabObj:CreateActionButton(side: string, text: string, yPos: number, rimColor: Color3, btnColor: Color3, callback: () -> ())
        return libSelf:CreateActionButton(self:GetColumn(side), text, yPos, rimColor, btnColor, callback)
    end

    function tabObj:CreateDropdown(side: string, title: string, yPos: number, options: {any}, default: any, zIndexOffset: number, callback: (any) -> ())
        return libSelf:CreateDropdown(self:GetColumn(side), title, yPos, options, default, zIndexOffset, callback)
    end

    function tabObj:CreateSlider(side: string, title: string, yPos: number, minVal: number, maxVal: number, defaultVal: number, suffix: string?, callback: (number) -> ())
        return libSelf:CreateSlider(self:GetColumn(side), title, yPos, minVal, maxVal, defaultVal, suffix, callback)
    end

    function tabObj:CreateMiniToggle(side: string, text: string, xScale: number, wScale: number, yPos: number, default: boolean, callback: (boolean) -> ())
        return libSelf:CreateMiniToggle(self:GetColumn(side), text, xScale, wScale, yPos, default, callback)
    end

    function tabObj:Show()
        libSelf:SelectTab(self)
    end

    table.insert(self._tabs, tabObj)

    tabBtn.Activated:Connect(function()
        libSelf:SelectTab(tabObj)
    end)

    if #self._tabs == 1 then
        libSelf:SelectTab(tabObj)
        if not self._baseTabsScheduled then
            self._baseTabsScheduled = true
            task.defer(function()
                if self.Gui and self.Gui.Parent then
                    self:_ensureBaseTabs()
                end
            end)
        end
    end

    return tabObj
end

function Library:_hasTab(name: string): boolean
    for _, t in ipairs(self._tabs or {}) do
        if t.Name == name then return true end
    end
    return false
end

function Library:_ensureBaseTabs()
    if self._baseTabsAttached then return end
    self._baseTabsAttached = true

    local toggleColors = {
        On = Color3.fromRGB(115, 245, 85),
        Off = Color3.fromRGB(255, 100, 125),
    }

    local baseState = {
        SpeedEnabled = false,
        WalkSpeed = 36,
        Noclip = false,
        Potato = false,
        InfJump = false,
        Fly = false,
        Might = false,
        InstantInteract = false,
        InteractReach = false,
        InteractReachDist = 50,
        HitboxEnabled = false,
        HitboxTarget = "All",
        HitboxSize = 15,
        HitboxTransparency = 50,
        ClickDeleteEnabled = false,
        ClickDeleteKey = Enum.KeyCode.LeftAlt,
        EspEnabled = false,
        EspLine = true,
        EspBox = true,
        EspDistance = true,
        EspMaxDist = 500,
    }
    self._baseState = baseState

    local savedLighting = {
        Brightness = game:GetService("Lighting").Brightness,
        ClockTime = game:GetService("Lighting").ClockTime,
        FogEnd = game:GetService("Lighting").FogEnd,
        GlobalShadows = game:GetService("Lighting").GlobalShadows,
        Ambient = game:GetService("Lighting").Ambient,
    }

    local potatoBackup = {
        Saved = false,
        GlobalShadows = true,
        Decoration = true,
        QualityLevel = 0,
        Effects = {},
        Parts = {},
    }

    local function applyPotato(enable: boolean)
        local L = game:GetService("Lighting")
        if enable then
            if not potatoBackup.Saved then
                potatoBackup.Saved = true
                potatoBackup.GlobalShadows = L.GlobalShadows
                pcall(function()
                    potatoBackup.Decoration = workspace.Terrain.Decoration
                end)
                pcall(function()
                    local rend = settings():FindFirstChild("Rendering")
                    if rend then potatoBackup.QualityLevel = rend.QualityLevel end
                end)
            end
            L.GlobalShadows = false
            pcall(function() workspace.Terrain.Decoration = false end)
            pcall(function()
                local rend = settings():FindFirstChild("Rendering")
                if rend then rend.QualityLevel = 1 end
            end)
            for _, inst in ipairs(L:GetChildren()) do
                if inst:IsA("PostEffect") then
                    if potatoBackup.Effects[inst] == nil then
                        potatoBackup.Effects[inst] = (inst :: any).Enabled
                    end
                    pcall(function() (inst :: any).Enabled = false end)
                end
            end
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
                    if potatoBackup.Effects[d] == nil then
                        potatoBackup.Effects[d] = (d :: any).Enabled
                    end
                    pcall(function() (d :: any).Enabled = false end)
                elseif d:IsA("BasePart") then
                    if potatoBackup.Parts[d] == nil then
                        potatoBackup.Parts[d] = { CastShadow = d.CastShadow, Material = d.Material }
                    end
                    d.CastShadow = false
                    d.Material = Enum.Material.SmoothPlastic
                end
            end
        elseif potatoBackup.Saved then
            L.GlobalShadows = potatoBackup.GlobalShadows
            pcall(function() workspace.Terrain.Decoration = potatoBackup.Decoration end)
            pcall(function()
                local rend = settings():FindFirstChild("Rendering")
                if rend then rend.QualityLevel = potatoBackup.QualityLevel end
            end)
            for inst, wasEnabled in pairs(potatoBackup.Effects) do
                if inst and inst.Parent then
                    pcall(function() (inst :: any).Enabled = wasEnabled end)
                end
            end
            for part, info in pairs(potatoBackup.Parts) do
                if part and part.Parent then
                    pcall(function()
                        part.CastShadow = info.CastShadow
                        part.Material = info.Material
                    end)
                end
            end
            table.clear(potatoBackup.Effects)
            table.clear(potatoBackup.Parts)
            potatoBackup.Saved = false
        end
    end

    local function stopFly()
        pcall(function()
            local char = Players.LocalPlayer and Players.LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local bv = hrp:FindFirstChild("BTD_BaseFlyVel")
                if bv then bv:Destroy() end
                local bg = hrp:FindFirstChild("BTD_BaseFlyGyro")
                if bg then bg:Destroy() end
            end
        end)
    end

    local function restoreNoclip()
        pcall(function()
            local char = Players.LocalPlayer and Players.LocalPlayer.Character
            if not char then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end)
    end

    local function restoreLighting()
        pcall(function()
            local L = game:GetService("Lighting")
            L.Brightness = savedLighting.Brightness
            L.ClockTime = savedLighting.ClockTime
            L.FogEnd = savedLighting.FogEnd
            L.GlobalShadows = savedLighting.GlobalShadows
            L.Ambient = savedLighting.Ambient
        end)
    end

    local promptHoldBackup = setmetatable({}, { __mode = "k" })
    local reachDistBackup = setmetatable({}, { __mode = "k" })

    local function applyInteractToInstance(inst: Instance)
        if inst:IsA("ProximityPrompt") then
            if baseState.InstantInteract then
                if promptHoldBackup[inst] == nil then
                    promptHoldBackup[inst] = inst.HoldDuration
                end
                inst.HoldDuration = 0
            elseif promptHoldBackup[inst] ~= nil then
                inst.HoldDuration = promptHoldBackup[inst]
                promptHoldBackup[inst] = nil
            end

            if baseState.InteractReach then
                if reachDistBackup[inst] == nil then
                    reachDistBackup[inst] = inst.MaxActivationDistance
                end
                inst.MaxActivationDistance = baseState.InteractReachDist
            elseif reachDistBackup[inst] ~= nil then
                inst.MaxActivationDistance = reachDistBackup[inst]
                reachDistBackup[inst] = nil
            end
        elseif inst:IsA("ClickDetector") then
            if baseState.InteractReach then
                if reachDistBackup[inst] == nil then
                    reachDistBackup[inst] = inst.MaxActivationDistance
                end
                inst.MaxActivationDistance = baseState.InteractReachDist
            elseif reachDistBackup[inst] ~= nil then
                inst.MaxActivationDistance = reachDistBackup[inst]
                reachDistBackup[inst] = nil
            end
        end
    end

    local function syncAllInteract()
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                pcall(applyInteractToInstance, d)
            end
        end
    end

    local hitboxBackup = setmetatable({}, { __mode = "k" })
    local function restoreHitbox(hrp: BasePart)
        local orig = hitboxBackup[hrp]
        if not orig then return end
        pcall(function()
            hrp.Size = orig.Size
            hrp.Transparency = orig.Transparency
            hrp.CanCollide = orig.CanCollide
            hrp.Massless = orig.Massless
        end)
        hitboxBackup[hrp] = nil
    end

    local function restoreAllHitboxes()
        for hrp in pairs(hitboxBackup) do
            if typeof(hrp) == "Instance" and hrp:IsA("BasePart") then
                restoreHitbox(hrp)
            end
        end
        table.clear(hitboxBackup)
    end

    local function getHitboxPlayerList(): {string}
        local list = { "All" }
        local names = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Players.LocalPlayer then
                table.insert(names, plr.Name)
            end
        end
        table.sort(names)
        for _, n in ipairs(names) do
            table.insert(list, n)
        end
        return list
    end

    local undoStack: {{ Obj: Instance, Parent: Instance? }} = {}
    local redoStack: {{ Obj: Instance, Parent: Instance? }} = {}
    local isBindingDeleteKey = false
    local deleteKeyBtn: TextButton? = nil

    if not self:_hasTab("ESP") then
        local espTab = self:CreateTab("ESP")
        espTab:CreateToggle("Left", "Player ESP", 0, toggleColors, baseState.EspEnabled, function(v)
            baseState.EspEnabled = v
        end)
        espTab:CreateMiniToggle("Left", "Line", 0.00, 0.31, 50, baseState.EspLine, function(v)
            baseState.EspLine = v
        end)
        espTab:CreateMiniToggle("Left", "Box", 0.345, 0.31, 50, baseState.EspBox, function(v)
            baseState.EspBox = v
        end)
        espTab:CreateMiniToggle("Left", "Dist", 0.69, 0.31, 50, baseState.EspDistance, function(v)
            baseState.EspDistance = v
        end)
        espTab:CreateSlider("Right", "Max Distance", 0, 50, 1500, baseState.EspMaxDist, "m", function(v)
            baseState.EspMaxDist = v
        end)
    end

    if not self:_hasTab("Player") then
        local playerTab = self:CreateTab("Player")
        playerTab:CreateToggle("Left", "Speed Boost", 0, toggleColors, baseState.SpeedEnabled, function(v)
            baseState.SpeedEnabled = v
            if not v then
                pcall(function()
                    local char = Players.LocalPlayer and Players.LocalPlayer.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hum then hum.WalkSpeed = 16 end
                end)
            end
        end)
        playerTab:CreateSlider("Left", "WalkSpeed", 50, 16, 150, baseState.WalkSpeed, "", function(v)
            baseState.WalkSpeed = v
        end)
        -- 3 Columns: Noclip | Instant E | Potato
        playerTab:CreateMiniToggle("Left", "Noclip", 0.00, 0.31, 114, baseState.Noclip, function(v)
            baseState.Noclip = v
            if not v then restoreNoclip() end
        end)
        playerTab:CreateMiniToggle("Left", "Instant E", 0.345, 0.31, 114, baseState.InstantInteract, function(v)
            baseState.InstantInteract = v
            syncAllInteract()
        end)
        playerTab:CreateMiniToggle("Left", "Potato", 0.69, 0.31, 114, baseState.Potato, function(v)
            baseState.Potato = v
            applyPotato(v)
        end)
        -- 3 Columns: InfJump | Fly | Might
        playerTab:CreateMiniToggle("Left", "InfJump", 0.00, 0.31, 162, baseState.InfJump, function(v)
            baseState.InfJump = v
        end)
        playerTab:CreateMiniToggle("Left", "Fly", 0.345, 0.31, 162, baseState.Fly, function(v)
            baseState.Fly = v
            if not v then stopFly() end
        end)
        playerTab:CreateMiniToggle("Left", "Might", 0.69, 0.31, 162, baseState.Might, function(v)
            baseState.Might = v
            if not v then restoreLighting() end
        end)

        -- Interact Reach + Distance Slider
        playerTab:CreateToggle("Left", "Interact Reach", 210, toggleColors, baseState.InteractReach, function(v)
            baseState.InteractReach = v
            syncAllInteract()
        end)
        playerTab:CreateSlider("Left", "Reach Distance", 260, 10, 200, baseState.InteractReachDist, "m", function(v)
            baseState.InteractReachDist = v
            if baseState.InteractReach then
                syncAllInteract()
            end
        end)

        -- Click-Delete Object + Keybind + Undo/Redo
        playerTab:CreateToggle("Left", "Click-Delete Object", 324, toggleColors, baseState.ClickDeleteEnabled, function(v)
            baseState.ClickDeleteEnabled = v
        end)
        deleteKeyBtn = playerTab:CreateActionButton("Left", "Keybind: " .. baseState.ClickDeleteKey.Name, 374, Color3.fromRGB(98, 52, 148), Color3.fromRGB(154, 102, 224), function()
            isBindingDeleteKey = true
            local lbl = deleteKeyBtn and deleteKeyBtn:FindFirstChildOfClass("TextLabel")
            if lbl then lbl.Text = "Press any key..." end
        end)
        local undoRedoRow = Instance.new("Frame")
        undoRedoRow.Size = UDim2.new(1, 0, 0, 44)
        undoRedoRow.Position = UDim2.fromOffset(0, 428)
        undoRedoRow.BackgroundTransparency = 1
        undoRedoRow.ZIndex = 4
        undoRedoRow.Parent = playerTab:GetColumn("Left")

        local undoSlot = Instance.new("Frame")
        undoSlot.Size = UDim2.new(0.485, 0, 1, 0)
        undoSlot.Position = UDim2.new(0, 0, 0, 0)
        undoSlot.BackgroundTransparency = 1
        undoSlot.ZIndex = 4
        undoSlot.Parent = undoRedoRow

        local redoSlot = Instance.new("Frame")
        redoSlot.Size = UDim2.new(0.485, 0, 1, 0)
        redoSlot.Position = UDim2.new(0.515, 0, 0, 0)
        redoSlot.BackgroundTransparency = 1
        redoSlot.ZIndex = 4
        redoSlot.Parent = undoRedoRow

        self:CreateActionButton(undoSlot, "Undo", 0, Color3.fromRGB(245, 195, 55), Color3.fromRGB(255, 195, 45), function()
            local entry = table.remove(undoStack)
            if entry and entry.Obj then
                pcall(function() entry.Obj.Parent = entry.Parent end)
                table.insert(redoStack, entry)
            end
        end)
        self:CreateActionButton(redoSlot, "Redo", 0, Color3.fromRGB(85, 210, 255), Color3.fromRGB(70, 185, 245), function()
            local entry = table.remove(redoStack)
            if entry and entry.Obj then
                pcall(function() entry.Obj.Parent = nil end)
                table.insert(undoStack, entry)
            end
        end)

        -- Right Column: Hitbox Expander
        playerTab:CreateToggle("Right", "Hitbox Expander", 0, toggleColors, baseState.HitboxEnabled, function(v)
            baseState.HitboxEnabled = v
            if not v then restoreAllHitboxes() end
        end)
        local hitboxDrop = playerTab:CreateDropdown("Right", "Target", 50, getHitboxPlayerList(), baseState.HitboxTarget, 5, function(val)
            baseState.HitboxTarget = tostring(val)
        end)
        playerTab:CreateSlider("Right", "Hitbox Size", 102, 2, 50, baseState.HitboxSize, "", function(v)
            baseState.HitboxSize = v
        end)
        playerTab:CreateSlider("Right", "Transparency", 166, 0, 100, baseState.HitboxTransparency, "%", function(v)
            baseState.HitboxTransparency = v
        end)

        self._hitboxDrop = hitboxDrop
    end

    -- Engine Connections
    local conns = {}
    local espDrawings = {}

    local function clearAllEspDrawings()
        for _, d in pairs(espDrawings) do
            pcall(function() d.Line:Remove() end)
            pcall(function() d.Box:Remove() end)
            pcall(function() d.Text:Remove() end)
        end
        table.clear(espDrawings)
    end

    table.insert(conns, RunService.Heartbeat:Connect(function()
        if not self.Gui or not self.Gui.Parent then return end
        local lp = Players.LocalPlayer
        local char = lp and lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")

        if baseState.SpeedEnabled and hum and not hum.Sit then
            if hum.WalkSpeed ~= baseState.WalkSpeed then
                hum.WalkSpeed = baseState.WalkSpeed
            end
        end

        if baseState.Fly and hrp then
            local cam = workspace.CurrentCamera
            if cam then
                local bv = hrp:FindFirstChild("BTD_BaseFlyVel") :: BodyVelocity?
                if not bv then
                    bv = Instance.new("BodyVelocity")
                    bv.Name = "BTD_BaseFlyVel"
                    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
                    bv.Parent = hrp
                end
                local bg = hrp:FindFirstChild("BTD_BaseFlyGyro") :: BodyGyro?
                if not bg then
                    bg = Instance.new("BodyGyro")
                    bg.Name = "BTD_BaseFlyGyro"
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
                local flySpeed = math.max(baseState.WalkSpeed, 30) * 1.4
                bv.Velocity = (dir.Magnitude > 0) and (dir.Unit * flySpeed) or Vector3.zero
            end
        end

        if baseState.Might then
            local L = game:GetService("Lighting")
            L.Brightness = 2
            L.ClockTime = 14
            L.FogEnd = 100000
            L.GlobalShadows = false
            L.Ambient = Color3.fromRGB(178, 178, 178)
        end

        if baseState.HitboxEnabled then
            local sz = baseState.HitboxSize
            local tr = baseState.HitboxTransparency / 100
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp then
                    local pChar = plr.Character
                    local pHrp = pChar and pChar:FindFirstChild("HumanoidRootPart")
                    if pHrp and pHrp:IsA("BasePart") then
                        local match = (baseState.HitboxTarget == "All") or (plr.Name == baseState.HitboxTarget)
                        if match then
                            if hitboxBackup[pHrp] == nil then
                                hitboxBackup[pHrp] = {
                                    Size = pHrp.Size,
                                    Transparency = pHrp.Transparency,
                                    CanCollide = pHrp.CanCollide,
                                    Massless = pHrp.Massless,
                                }
                            end
                            pHrp.Size = Vector3.new(sz, sz, sz)
                            pHrp.Transparency = tr
                            pHrp.CanCollide = false
                            pHrp.Massless = true
                        elseif hitboxBackup[pHrp] ~= nil then
                            restoreHitbox(pHrp)
                        end
                    end
                end
            end
        end
    end))

    table.insert(conns, workspace.DescendantAdded:Connect(function(d)
        if (baseState.InstantInteract or baseState.InteractReach) and (d:IsA("ProximityPrompt") or d:IsA("ClickDetector")) then
            task.defer(function()
                if d and d.Parent then
                    pcall(applyInteractToInstance, d)
                end
            end)
        end
    end))

    local function refreshHitboxPlayers()
        if self._hitboxDrop and type(self._hitboxDrop.SetOptions) == "function" then
            self._hitboxDrop.SetOptions(getHitboxPlayerList())
        end
    end
    table.insert(conns, Players.PlayerAdded:Connect(refreshHitboxPlayers))
    table.insert(conns, Players.PlayerRemoving:Connect(function()
        task.defer(refreshHitboxPlayers)
    end))

    table.insert(conns, UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if isBindingDeleteKey and input.UserInputType == Enum.UserInputType.Keyboard then
            isBindingDeleteKey = false
            if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Backspace then
                baseState.ClickDeleteKey = input.KeyCode
            end
            local lbl = deleteKeyBtn and deleteKeyBtn:FindFirstChildOfClass("TextLabel")
            if lbl then lbl.Text = "Keybind: " .. baseState.ClickDeleteKey.Name end
            return
        end

        if gameProcessed then return end
        if baseState.ClickDeleteEnabled and input.UserInputType == Enum.UserInputType.MouseButton1 then
            if UserInputService:IsKeyDown(baseState.ClickDeleteKey) then
                local cam = workspace.CurrentCamera
                if not cam then return end
                local mPos = UserInputService:GetMouseLocation()
                local ray = cam:ViewportPointToRay(mPos.X, mPos.Y)
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                local lpChar = Players.LocalPlayer and Players.LocalPlayer.Character
                params.FilterDescendantsInstances = lpChar and { lpChar } or {}
                local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
                local hitInst = res and res.Instance
                if hitInst and hitInst:IsA("BasePart") and hitInst ~= workspace.Terrain then
                    table.insert(undoStack, { Obj = hitInst, Parent = hitInst.Parent })
                    if #undoStack > 100 then
                        table.remove(undoStack, 1)
                    end
                    table.clear(redoStack)
                    hitInst.Parent = nil
                end
            end
        end
    end))

    table.insert(conns, RunService.Stepped:Connect(function()
        if not baseState.Noclip then return end
        local char = Players.LocalPlayer and Players.LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end))

    table.insert(conns, UserInputService.JumpRequest:Connect(function()
        if not baseState.InfJump then return end
        local char = Players.LocalPlayer and Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end))

    local hasDrawing = (type(Drawing) == "table" or type(Drawing) == "userdata") and pcall(function()
        local test = Drawing.new("Line")
        test:Remove()
    end)

    if hasDrawing then
        table.insert(conns, RunService.RenderStepped:Connect(function()
            if not baseState.EspEnabled or not self.Gui or not self.Gui.Parent then
                clearAllEspDrawings()
                return
            end
            local cam = workspace.CurrentCamera
            if not cam then return end
            local lp = Players.LocalPlayer
            local myHrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            local active = {}

            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp then
                    local char = plr.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hrp and hum and hum.Health > 0 then
                        local dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or (hrp.Position - cam.CFrame.Position).Magnitude
                        if dist <= baseState.EspMaxDist then
                            local pos, onScreen = cam:WorldToViewportPoint(hrp.Position)
                            if onScreen and pos.Z > 0 then
                                active[plr] = true
                                local entry = espDrawings[plr]
                                if not entry then
                                    local line = Drawing.new("Line")
                                    line.Thickness = 1.6
                                    line.Color = Color3.fromRGB(115, 245, 85)
                                    local box = Drawing.new("Square")
                                    box.Thickness = 1.6
                                    box.Filled = false
                                    box.Color = Color3.fromRGB(115, 245, 85)
                                    local txt = Drawing.new("Text")
                                    txt.Size = 14
                                    txt.Center = true
                                    txt.Outline = true
                                    txt.Color = Color3.fromRGB(255, 235, 140)
                                    entry = { Line = line, Box = box, Text = txt }
                                    espDrawings[plr] = entry
                                end

                                local topPos = cam:WorldToViewportPoint(hrp.Position + Vector3.new(0, 3, 0))
                                local botPos = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.2, 0))
                                local h = math.max(math.abs(botPos.Y - topPos.Y), 12)
                                local w = h * 0.6

                                entry.Line.Visible = baseState.EspLine
                                if baseState.EspLine then
                                    entry.Line.From = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y)
                                    entry.Line.To = Vector2.new(pos.X, pos.Y)
                                end

                                entry.Box.Visible = baseState.EspBox
                                if baseState.EspBox then
                                    entry.Box.Size = Vector2.new(w, h)
                                    entry.Box.Position = Vector2.new(pos.X - w * 0.5, pos.Y - h * 0.5)
                                end

                                entry.Text.Visible = baseState.EspDistance
                                if baseState.EspDistance then
                                    entry.Text.Text = string.format("%s [%dm]", plr.DisplayName or plr.Name, math.floor(dist))
                                    entry.Text.Position = Vector2.new(pos.X, pos.Y - h * 0.5 - 16)
                                end
                            end
                        end
                    end
                end
            end

            for plr, entry in pairs(espDrawings) do
                if not active[plr] then
                    pcall(function() entry.Line:Remove() end)
                    pcall(function() entry.Box:Remove() end)
                    pcall(function() entry.Text:Remove() end)
                    espDrawings[plr] = nil
                end
            end
        end))
    end

    self.Gui.Destroying:Connect(function()
        for _, c in ipairs(conns) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(conns)
        clearAllEspDrawings()
        stopFly()
        restoreNoclip()
        restoreLighting()
        if baseState.Potato then
            applyPotato(false)
        end
        baseState.InstantInteract = false
        baseState.InteractReach = false
        syncAllInteract()
        restoreAllHitboxes()
        table.clear(undoStack)
        table.clear(redoStack)
    end)
end

function Library:CreatePage(name: string)
    local pageView = Instance.new("Frame")
    pageView.Name = "PageView_" .. name
    pageView.Size = UDim2.new(1, -28, 1, -76)
    pageView.Position = UDim2.fromOffset(14, 64)
    pageView.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
    pageView.BorderSizePixel = 0
    pageView.ZIndex = 5
    pageView.Visible = false
    pageView.Parent = self.CardInner
    Instance.new("UICorner", pageView).CornerRadius = UDim.new(0, 18)

    local stroke = Instance.new("UIStroke")
    stroke.Parent = pageView
    stroke.Thickness = 3.5
    stroke.Color = Color3.fromRGB(22, 5, 36)

    applyCartoonSurface(pageView, 5, 18, false)

    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, -20, 1, -20)
    container.Position = UDim2.fromOffset(10, 10)
    container.BackgroundTransparency = 1
    container.ZIndex = 6
    container.Parent = pageView

    local function showPage()
        self.MainView.Visible = false
        pageView.Visible = true
    end

    local function showMain()
        pageView.Visible = false
        self.MainView.Visible = true
    end

    return {
        Container = container,
        Show = showPage,
        Hide = showMain
    }
end

-- ========================================================
-- 3D LAYERED TOGGLE (พร้อมแสงวาบ ANIME GLINT)
-- ========================================================
function Library:CreateToggle(target: any, text: string, yPos: number, _: {On: Color3, Off: Color3}, default: boolean, callback: (boolean) -> ())
    local parent: Frame = (typeof(target) == "Instance") and target or self:GetColumn(target)
    local state = default or false

    local btnShadow = Instance.new("Frame")
    btnShadow.Name = "Button3DShadow"
    btnShadow.Size = UDim2.new(1, 0, 0, 44)
    btnShadow.Position = UDim2.fromOffset(0, yPos)
    btnShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    btnShadow.BorderSizePixel = 0
    btnShadow.ZIndex = 5
    btnShadow.Parent = parent
    Instance.new("UICorner", btnShadow).CornerRadius = UDim.new(0, 14)

    local btnRim = Instance.new("Frame")
    btnRim.Name = "Button3DRim"
    btnRim.Size = UDim2.new(1, 0, 0, 41)
    btnRim.Position = UDim2.fromOffset(0, 0)
    btnRim.BackgroundColor3 = state and Color3.fromRGB(225, 190, 255) or Color3.fromRGB(195, 150, 250)
    btnRim.BorderSizePixel = 0
    btnRim.ZIndex = 6
    btnRim.Parent = btnShadow
    Instance.new("UICorner", btnRim).CornerRadius = UDim.new(0, 14)

    local outerBlack = Instance.new("UIStroke")
    outerBlack.Parent = btnRim
    outerBlack.Thickness = 3
    outerBlack.Color = Color3.fromRGB(22, 5, 36)

    local onColor = Color3.fromRGB(182, 130, 248)
    local offColor = Color3.fromRGB(154, 102, 224)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 1, -5)
    btn.Position = UDim2.fromOffset(3, 2)
    btn.BackgroundColor3 = state and onColor or offColor
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Text = ""
    btn.ClipsDescendants = true
    btn.ZIndex = 7
    btn.Parent = btnRim
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 11)

    local btnGrad = Instance.new("UIGradient")
    btnGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.0, Color3.fromRGB(188, 138, 255)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(135, 82, 210)),
        ColorSequenceKeypoint.new(1.0, Color3.fromRGB(188, 138, 255))
    })
    btnGrad.Rotation = 0
    btnGrad.Offset = Vector2.new(-1, 0)
    btnGrad.Parent = btn

    task.spawn(function()
        while btn and btn.Parent do
            if Library.Settings.Animations then
                btnGrad.Offset = Vector2.new(-1, 0)
                local tw = TweenService:Create(btnGrad, TweenInfo.new(3.5, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                tw:Play()
                tw.Completed:Wait()
            else
                task.wait(0.5)
            end
        end
    end)

    applyCartoonSurface(btn, 7, 11, true)

    local gloss = Instance.new("Frame")
    gloss.Size = UDim2.new(1, -10, 0.42, 0)
    gloss.Position = UDim2.fromOffset(5, 2)
    gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    gloss.BackgroundTransparency = 0.74
    gloss.BorderSizePixel = 0
    gloss.ZIndex = 8
    gloss.Parent = btn
    Instance.new("UICorner", gloss).CornerRadius = UDim.new(0, 9)

    local LIME_COLOR = Color3.fromRGB(180, 255, 75)
    local OFF_COLOR = Color3.fromRGB(255, 255, 255)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -66, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = state and LIME_COLOR or OFF_COLOR
    label.TextSize = 14
    label.Font = Enum.Font.FredokaOne
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 9
    label.Text = text
    label.Parent = btn
    local ts = Instance.new("UIStroke")
    ts.Parent = label
    ts.Thickness = 3.2
    ts.Color = Color3.fromRGB(24, 5, 38)

    local limeGrad = Instance.new("UIGradient")
    limeGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.0, Color3.fromRGB(175, 255, 65)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(245, 255, 215)),
        ColorSequenceKeypoint.new(1.0, Color3.fromRGB(175, 255, 65))
    })
    limeGrad.Offset = Vector2.new(-1, 0)
    limeGrad.Enabled = state
    limeGrad.Parent = label

    task.spawn(function()
        while label and label.Parent do
            if state and Library.Settings.Animations then
                limeGrad.Offset = Vector2.new(-1, 0)
                local twLime = TweenService:Create(limeGrad, TweenInfo.new(2.4, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                twLime:Play()
                twLime.Completed:Wait()
            else
                task.wait(0.4)
            end
        end
    end)

    local switchTrack = Instance.new("Frame")
    switchTrack.Size = UDim2.fromOffset(42, 22)
    switchTrack.Position = UDim2.new(1, -48, 0.5, -11)
    switchTrack.BackgroundColor3 = Color3.fromRGB(36, 12, 58)
    switchTrack.BorderSizePixel = 0
    switchTrack.ZIndex = 9
    switchTrack.Parent = btn
    Instance.new("UICorner", switchTrack).CornerRadius = UDim.new(1, 0)
    local stStroke = Instance.new("UIStroke")
    stStroke.Parent = switchTrack
    stStroke.Thickness = 2.2
    stStroke.Color = Color3.fromRGB(22, 5, 36)

    local thumb = Instance.new("Frame")
    thumb.Size = UDim2.fromOffset(18, 18)
    thumb.Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)
    thumb.BackgroundColor3 = state and Color3.fromRGB(115, 245, 85) or Color3.fromRGB(175, 175, 185)
    thumb.BorderSizePixel = 0
    thumb.ZIndex = 10
    thumb.Parent = switchTrack
    Instance.new("UICorner", thumb).CornerRadius = UDim.new(1, 0)

    Library.AttachInteractiveEffects(btn, btnShadow)

    local function setVisual(val: boolean)
        state = val
        limeGrad.Enabled = state
        local labelColor = state and LIME_COLOR or OFF_COLOR
        local thumbColor = state and Color3.fromRGB(115, 245, 85) or Color3.fromRGB(175, 175, 185)

        TweenService:Create(label, toggleSlide, { TextColor3 = labelColor }):Play()
        TweenService:Create(thumb, toggleSlide, {
            Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2),
            BackgroundColor3 = thumbColor
        }):Play()
    end

    btn.Activated:Connect(function()
        state = not state
        setVisual(state)
        callback(state)
    end)

    return setVisual
end

-- ========================================================
-- COMPACT MINI TOGGLE (2-3 COLUMNS, GREEN ON / RED OFF)
-- ========================================================
function Library:CreateMiniToggle(target: any, text: string, xScale: number, wScale: number, yPos: number, default: boolean, callback: (boolean) -> ())
    local parent: Frame = (typeof(target) == "Instance") and target or self:GetColumn(target)
    local state = default or false

    local GREEN_RIM = Color3.fromRGB(70, 235, 115)
    local RED_RIM = Color3.fromRGB(235, 65, 85)
    local ON_BODY = Color3.fromRGB(92, 50, 145)
    local OFF_BODY = Color3.fromRGB(54, 20, 88)
    local ON_TEXT = Color3.fromRGB(180, 255, 115)
    local OFF_TEXT = Color3.fromRGB(255, 215, 220)

    local shadow = Instance.new("Frame")
    shadow.Size = UDim2.new(wScale, 0, 0, 40)
    shadow.Position = UDim2.new(xScale, 0, 0, yPos)
    shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    shadow.BorderSizePixel = 0
    shadow.ZIndex = 5
    shadow.Parent = parent
    Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 12)

    local rim = Instance.new("Frame")
    rim.Size = UDim2.new(1, 0, 0, 37)
    rim.BackgroundColor3 = state and GREEN_RIM or RED_RIM
    rim.BorderSizePixel = 0
    rim.ZIndex = 6
    rim.Parent = shadow
    Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 12)
    local rs = Instance.new("UIStroke", rim)
    rs.Thickness = 2.5
    rs.Color = Color3.fromRGB(22, 5, 36)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 1, -5)
    btn.Position = UDim2.fromOffset(3, 2)
    btn.BackgroundColor3 = state and ON_BODY or OFF_BODY
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Text = ""
    btn.ClipsDescendants = true
    btn.ZIndex = 7
    btn.Parent = rim
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -8, 1, 0)
    lbl.Position = UDim2.fromOffset(4, 0)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.FredokaOne
    lbl.TextSize = 12.5
    lbl.Text = text
    lbl.TextColor3 = state and ON_TEXT or OFF_TEXT
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.ZIndex = 8
    lbl.Parent = btn
    local ls = Instance.new("UIStroke", lbl)
    ls.Thickness = 2.4
    ls.Color = Color3.fromRGB(22, 5, 36)

    Library.AttachInteractiveEffects(btn, shadow)

    local function setVisual(val: boolean)
        state = val
        TweenService:Create(rim, toggleSlide, { BackgroundColor3 = state and GREEN_RIM or RED_RIM }):Play()
        TweenService:Create(btn, toggleSlide, { BackgroundColor3 = state and ON_BODY or OFF_BODY }):Play()
        TweenService:Create(lbl, toggleSlide, { TextColor3 = state and ON_TEXT or OFF_TEXT }):Play()
    end

    btn.Activated:Connect(function()
        state = not state
        setVisual(state)
        callback(state)
    end)

    return setVisual
end

-- ========================================================
-- 3D LAYERED DROPDOWN
-- ========================================================
function Library:CreateDropdown(target: any, title: string, yPos: number, options: {any}, default: any, zIndexOffset: number, callback: (any) -> ())
    local parent: Frame = (typeof(target) == "Instance") and target or self:GetColumn(target)
    local selected = default
    local zBase = 15 + (zIndexOffset or 0)

    local dropShadow = Instance.new("Frame")
    dropShadow.Size = UDim2.new(1, 0, 0, 44)
    dropShadow.Position = UDim2.fromOffset(0, yPos)
    dropShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    dropShadow.BorderSizePixel = 0
    dropShadow.ZIndex = zBase
    dropShadow.Parent = parent
    Instance.new("UICorner", dropShadow).CornerRadius = UDim.new(0, 14)

    local dropRim = Instance.new("Frame")
    dropRim.Name = "Dropdown3DRim"
    dropRim.Size = UDim2.new(1, 0, 0, 41)
    dropRim.Position = UDim2.fromOffset(0, 0)
    dropRim.BackgroundColor3 = Color3.fromRGB(195, 150, 250)
    dropRim.BorderSizePixel = 0
    dropRim.ZIndex = zBase + 1
    dropRim.Parent = dropShadow
    Instance.new("UICorner", dropRim).CornerRadius = UDim.new(0, 14)
    local cs = Instance.new("UIStroke")
    cs.Parent = dropRim
    cs.Thickness = 3
    cs.Color = Color3.fromRGB(22, 5, 36)

    local selectBtn = Instance.new("TextButton")
    selectBtn.Size = UDim2.new(1, -6, 1, -5)
    selectBtn.Position = UDim2.fromOffset(3, 2)
    selectBtn.BackgroundColor3 = Color3.fromRGB(154, 102, 224)
    selectBtn.BorderSizePixel = 0
    selectBtn.AutoButtonColor = false
    selectBtn.Text = ""
    selectBtn.ClipsDescendants = true
    selectBtn.ZIndex = zBase + 2
    selectBtn:SetAttribute("NoDotsPattern", true)
    selectBtn.Parent = dropRim
    Instance.new("UICorner", selectBtn).CornerRadius = UDim.new(0, 11)

    -- สันแสงไฮไลท์โค้งการ์ตูนด้านบนปุ่ม (Gloss Highlight)
    local gloss = Instance.new("Frame")
    gloss.Size = UDim2.new(1, -10, 0.42, 0)
    gloss.Position = UDim2.fromOffset(5, 2)
    gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    gloss.BackgroundTransparency = 0.74
    gloss.BorderSizePixel = 0
    gloss.ZIndex = zBase + 3
    gloss.Parent = selectBtn
    Instance.new("UICorner", gloss).CornerRadius = UDim.new(0, 9)

    -- แสงวาบไล่สีซ้ายไปขวาแบบวนลูป (Continuous Light Sweep)
    local selectSweepGrad = Instance.new("UIGradient")
    selectSweepGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.40, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.60, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 255, 255))
    })
    selectSweepGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0.00, 0.95),
        NumberSequenceKeypoint.new(0.40, 0.82),
        NumberSequenceKeypoint.new(0.50, 0.15),
        NumberSequenceKeypoint.new(0.60, 0.82),
        NumberSequenceKeypoint.new(1.00, 0.95)
    })
    selectSweepGrad.Offset = Vector2.new(-1, 0)
    selectSweepGrad.Parent = selectBtn

    task.spawn(function()
        while selectBtn and selectBtn.Parent do
            if Library.Settings.Animations then
                selectSweepGrad.Offset = Vector2.new(-1, 0)
                local twSweep = TweenService:Create(selectSweepGrad, TweenInfo.new(2.8, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                twSweep:Play()
                twSweep.Completed:Wait()
                task.wait(0.3)
            else
                task.wait(0.5)
            end
        end
    end)

    local selectLabel = Instance.new("TextLabel")
    selectLabel.Size = UDim2.new(1, -56, 1, 0)
    selectLabel.Position = UDim2.fromOffset(12, 0)
    selectLabel.BackgroundTransparency = 1
    selectLabel.Text = string.format("%s: %s", title, tostring(selected))
    selectLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    selectLabel.TextSize = 13.5
    selectLabel.Font = Enum.Font.FredokaOne
    selectLabel.TextXAlignment = Enum.TextXAlignment.Left
    selectLabel.ZIndex = zBase + 4
    selectLabel.Parent = selectBtn
    local sls = Instance.new("UIStroke")
    sls.Parent = selectLabel
    sls.Thickness = 2.8
    sls.Color = Color3.fromRGB(22, 5, 36)

    -- ไอคอนลูกศรเปิด/ปิด Dropdown ทางขวามือ
    local arrowBadge = Instance.new("Frame")
    arrowBadge.Size = UDim2.fromOffset(26, 24)
    arrowBadge.Position = UDim2.new(1, -34, 0.5, -12)
    arrowBadge.BackgroundColor3 = Color3.fromRGB(48, 16, 76)
    arrowBadge.BorderSizePixel = 0
    arrowBadge.ZIndex = zBase + 4
    arrowBadge.Parent = selectBtn
    Instance.new("UICorner", arrowBadge).CornerRadius = UDim.new(0, 7)
    local absStroke = Instance.new("UIStroke")
    absStroke.Parent = arrowBadge
    absStroke.Thickness = 2
    absStroke.Color = Color3.fromRGB(22, 5, 36)

    local arrowLabel = Instance.new("TextLabel")
    arrowLabel.Size = UDim2.fromScale(1, 1)
    arrowLabel.BackgroundTransparency = 1
    arrowLabel.Text = "▼"
    arrowLabel.TextColor3 = Color3.fromRGB(255, 225, 95)
    arrowLabel.TextSize = 11
    arrowLabel.Font = Enum.Font.FredokaOne
    arrowLabel.ZIndex = zBase + 5
    arrowLabel.Parent = arrowBadge

    Library.AttachInteractiveEffects(selectBtn, dropShadow)

    -- Dropdown Popup Container (ติดที่ ScreenGui เพื่อไม่ให้โดน ClipsDescendants ตัด และสามารถแสดงเลยขอบ UI ได้)
    local targetScreenGui = self.Gui or dropRim:FindFirstAncestorOfClass("ScreenGui")
    local popupHolder = Instance.new("Frame")
    popupHolder.Name = "DropdownPopup_" .. title
    popupHolder.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    popupHolder.BorderSizePixel = 0
    popupHolder.Visible = false
    popupHolder.ZIndex = 800
    popupHolder.AnchorPoint = Vector2.new(0, 0)
    popupHolder.Parent = targetScreenGui or dropRim
    Instance.new("UICorner", popupHolder).CornerRadius = UDim.new(0, 15)

    local popupRim = Instance.new("Frame")
    popupRim.Name = "PopupRim"
    popupRim.Size = UDim2.new(1, 0, 1, -3)
    popupRim.Position = UDim2.fromOffset(0, 0)
    popupRim.BackgroundColor3 = Color3.fromRGB(98, 52, 148)
    popupRim.BorderSizePixel = 0
    popupRim.ZIndex = 801
    popupRim.Parent = popupHolder
    Instance.new("UICorner", popupRim).CornerRadius = UDim.new(0, 15)
    local prStroke = Instance.new("UIStroke")
    prStroke.Parent = popupRim
    prStroke.Thickness = 3
    prStroke.Color = Color3.fromRGB(22, 5, 36)

    local popupInner = Instance.new("Frame")
    popupInner.Name = "PopupInner"
    popupInner.Size = UDim2.new(1, -6, 1, -6)
    popupInner.Position = UDim2.fromOffset(3, 3)
    popupInner.BackgroundColor3 = Color3.fromRGB(38, 12, 62)
    popupInner.BorderSizePixel = 0
    popupInner.ZIndex = 802
    popupInner.Parent = popupRim
    Instance.new("UICorner", popupInner).CornerRadius = UDim.new(0, 12)
    applyCartoonSurface(popupInner, 802, 12, true)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.fromScale(1, 1)
    scroll.Position = UDim2.fromOffset(0, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ZIndex = 803
    scroll.Parent = popupInner
    Library.ApplyCartoonScrollbar(scroll)

    local list = Instance.new("UIListLayout")
    list.Parent = scroll
    list.Padding = UDim.new(0, 4)

    local listPad = Instance.new("UIPadding")
    listPad.Parent = scroll
    listPad.PaddingTop = UDim.new(0, 5)
    listPad.PaddingBottom = UDim.new(0, 5)
    listPad.PaddingLeft = UDim.new(0, 5)
    listPad.PaddingRight = UDim.new(0, 5)

    local function updatePopupPosition()
        local curGui = popupHolder:FindFirstAncestorOfClass("ScreenGui")
        local isDirectUnderRim = (popupHolder.Parent == dropRim)

        local size = dropRim.AbsoluteSize
        local listH = math.clamp(#options * 34 + 14, 48, 180)

        if isDirectUnderRim then
            popupHolder.Position = UDim2.new(0, 0, 1, 4)
            popupHolder.Size = UDim2.new(1, 0, 0, listH)
        else
            local pos = dropRim.AbsolutePosition
            local insetY = 0
            if curGui and not curGui.IgnoreGuiInset then
                pcall(function()
                    insetY = GuiService:GetGuiInset().Y
                end)
            end
            local targetX = pos.X
            local targetY = pos.Y + size.Y + 4 - insetY
            popupHolder.Size = UDim2.fromOffset(size.X, listH)
            popupHolder.Position = UDim2.fromOffset(targetX, targetY)
        end
    end

    local function populate()
        for _, ch in ipairs(scroll:GetChildren()) do
            if ch:IsA("TextButton") then ch:Destroy() end
        end
        for _, opt in ipairs(options) do
            local isSelected = (selected == opt)
            local optBtn = Instance.new("TextButton")
            optBtn.Size = UDim2.new(1, 0, 0, 30)
            optBtn.BackgroundColor3 = isSelected and Color3.fromRGB(154, 102, 224) or Color3.fromRGB(48, 18, 76)
            optBtn.Text = ""
            optBtn.AutoButtonColor = false
            optBtn.BorderSizePixel = 0
            optBtn.ZIndex = 805
            optBtn.Parent = scroll
            Instance.new("UICorner", optBtn).CornerRadius = UDim.new(0, 8)
            applyCartoonSurface(optBtn, 805, 8, true)

            local optStroke = Instance.new("UIStroke")
            optStroke.Parent = optBtn
            optStroke.Thickness = isSelected and 2 or 1.5
            optStroke.Color = isSelected and Color3.fromRGB(255, 225, 95) or Color3.fromRGB(22, 5, 36)

            local optLbl = Instance.new("TextLabel")
            optLbl.Size = UDim2.new(1, -26, 1, 0)
            optLbl.Position = UDim2.fromOffset(10, 0)
            optLbl.BackgroundTransparency = 1
            optLbl.Text = tostring(opt)
            optLbl.TextColor3 = isSelected and Color3.fromRGB(255, 225, 95) or Color3.fromRGB(242, 230, 255)
            optLbl.TextSize = 13
            optLbl.Font = Enum.Font.FredokaOne
            optLbl.TextXAlignment = Enum.TextXAlignment.Left
            optLbl.ZIndex = 806
            optLbl.Parent = optBtn
            local ols = Instance.new("UIStroke")
            ols.Parent = optLbl
            ols.Thickness = 2.5
            ols.Color = Color3.fromRGB(22, 5, 36)

            if isSelected then
                local checkMark = Instance.new("TextLabel")
                checkMark.Size = UDim2.fromOffset(20, 20)
                checkMark.Position = UDim2.new(1, -24, 0.5, -10)
                checkMark.BackgroundTransparency = 1
                checkMark.Text = "✔"
                checkMark.TextColor3 = Color3.fromRGB(255, 225, 95)
                checkMark.TextSize = 13
                checkMark.Font = Enum.Font.FredokaOne
                checkMark.ZIndex = 806
                checkMark.Parent = optBtn
                local cks = Instance.new("UIStroke")
                cks.Parent = checkMark
                cks.Thickness = 2
                cks.Color = Color3.fromRGB(22, 5, 36)
            end

            Library.AttachInteractiveEffects(optBtn)

            optBtn.Activated:Connect(function()
                selected = opt
                selectLabel.Text = string.format("%s: %s", title, tostring(selected))
                arrowLabel.Text = "▼"
                popupHolder.Visible = false
                callback(selected)
            end)
        end
    end

    selectBtn.Activated:Connect(function()
        local willOpen = not popupHolder.Visible
        if willOpen then
            populate()
            updatePopupPosition()
        end
        popupHolder.Visible = willOpen
        arrowLabel.Text = willOpen and "▲" or "▼"
    end)

    -- Auto close if main card or dropdown is hidden / removed
    dropRim.AncestryChanged:Connect(function(_, newParent)
        if not newParent then
            popupHolder:Destroy()
        end
    end)

    dropRim:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
        if popupHolder.Visible then
            updatePopupPosition()
        end
    end)

    if self.MainCard then
        self.MainCard:GetPropertyChangedSignal("Visible"):Connect(function()
            if not self.MainCard.Visible then
                popupHolder.Visible = false
                arrowLabel.Text = "▼"
            end
        end)
        self.MainCard:GetPropertyChangedSignal("Position"):Connect(function()
            if popupHolder.Visible then
                updatePopupPosition()
            end
        end)
    end

    return {
        Set = function(newVal: any)
            selected = newVal
            selectLabel.Text = string.format("%s: %s", title, tostring(selected))
        end,
        SetOptions = function(newOptions: {any})
            options = newOptions
            if not table.find(options, selected) and #options > 0 then
                selected = options[1]
                selectLabel.Text = string.format("%s: %s", title, tostring(selected))
                callback(selected)
            end
            if popupHolder.Visible then
                populate()
                updatePopupPosition()
            end
        end
    }
end

-- ========================================================
-- ACTION BUTTON (LIGHT SWEEP, MOVING PATTERN, RAINBOW ROTATING HOVER RIM)
-- ========================================================
function Library:CreateActionButton(target: any, text: string, yPos: number, rimColor: Color3, btnColor: Color3, callback: () -> ())
    local parent: Frame = (typeof(target) == "Instance") and target or self:GetColumn(target)

    local shadow = Instance.new("Frame")
    shadow.Size = UDim2.new(1, 0, 0, 44)
    shadow.Position = UDim2.fromOffset(0, yPos)
    shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    shadow.BorderSizePixel = 0
    shadow.ZIndex = 5
    shadow.Parent = parent
    Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 14)

    local rim = Instance.new("Frame")
    rim.Size = UDim2.new(1, 0, 0, 41)
    rim.Position = UDim2.fromOffset(0, 0)
    rim.BackgroundColor3 = rimColor
    rim.BorderSizePixel = 0
    rim.ZIndex = 6
    rim.Parent = shadow
    Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 14)

    -- ลวดลายลูปขยับที่พื้นหลังของตัวปุ่ม (Rim Background)
    applyCartoonSurface(rim, 6, 14, true)

    local rimStroke = Instance.new("UIStroke")
    rimStroke.Parent = rim
    rimStroke.Thickness = 3
    rimStroke.Color = Color3.fromRGB(22, 5, 36)

    -- ขอบสายรุ้งหมุนลูปเวลาชี้เมาส์ (Hover Rainbow Border)
    local rainbowStrokeGrad = Instance.new("UIGradient")
    rainbowStrokeGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 60, 60)),
        ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 175, 40)),
        ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 250, 70)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(70, 245, 120)),
        ColorSequenceKeypoint.new(0.67, Color3.fromRGB(60, 215, 255)),
        ColorSequenceKeypoint.new(0.83, Color3.fromRGB(180, 80, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 60, 60))
    })
    rainbowStrokeGrad.Rotation = 0
    rainbowStrokeGrad.Enabled = false
    rainbowStrokeGrad.Parent = rimStroke

    local isHovered = false
    task.spawn(function()
        while rim and rim.Parent do
            if isHovered and Library.Settings.Animations then
                rainbowStrokeGrad.Rotation = (rainbowStrokeGrad.Rotation + 6) % 360
                task.wait(0.03)
            else
                task.wait(0.1)
            end
        end
    end)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 1, -5)
    btn.Position = UDim2.fromOffset(3, 2)
    btn.BackgroundColor3 = btnColor
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Text = ""
    btn.ClipsDescendants = true
    btn.ZIndex = 7
    btn.Parent = rim
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 11)

    -- ลวดลายลูปขยับ
    applyCartoonSurface(btn, 7, 11, true)

    -- แสงสว่างไล่สีจากซ้ายไปขวาแบบวนลูป (Left-to-Right Light Sweep)
    local sweepGrad = Instance.new("UIGradient")
    sweepGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.40, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.60, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 255, 255))
    })
    sweepGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0.00, 0.95),
        NumberSequenceKeypoint.new(0.40, 0.85),
        NumberSequenceKeypoint.new(0.50, 0.15),
        NumberSequenceKeypoint.new(0.60, 0.85),
        NumberSequenceKeypoint.new(1.00, 0.95)
    })
    sweepGrad.Offset = Vector2.new(-1, 0)
    sweepGrad.Parent = btn

    task.spawn(function()
        while btn and btn.Parent do
            if Library.Settings.Animations then
                sweepGrad.Offset = Vector2.new(-1, 0)
                local twSweep = TweenService:Create(sweepGrad, TweenInfo.new(2.8, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(1, 0)
                })
                twSweep:Play()
                twSweep.Completed:Wait()
                task.wait(0.3)
            else
                task.wait(0.5)
            end
        end
    end)

    local btnLabel = Instance.new("TextLabel")
    btnLabel.Size = UDim2.fromScale(1, 1)
    btnLabel.BackgroundTransparency = 1
    btnLabel.Text = text
    btnLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    btnLabel.TextSize = 13.5
    btnLabel.Font = Enum.Font.FredokaOne
    btnLabel.ZIndex = 8
    btnLabel.Parent = btn
    local bts = Instance.new("UIStroke")
    bts.Parent = btnLabel
    bts.Thickness = 2.8
    bts.Color = Color3.fromRGB(22, 5, 36)

    Library.AttachInteractiveEffects(btn, shadow)

    btn.MouseEnter:Connect(function()
        isHovered = true
        rainbowStrokeGrad.Enabled = true
        rimStroke.Color = Color3.fromRGB(255, 255, 255)
    end)

    btn.MouseLeave:Connect(function()
        isHovered = false
        rainbowStrokeGrad.Enabled = false
        rimStroke.Color = Color3.fromRGB(22, 5, 36)
    end)

    btn.Activated:Connect(callback)
    return btn
end

-- ========================================================
-- 3D CARTOON SLIDER
-- ========================================================
function Library:CreateSlider(target: any, title: string, yPos: number, minVal: number, maxVal: number, defaultVal: number, suffix: string?, callback: (number) -> ())
    local parent: Frame = (typeof(target) == "Instance") and target or self:GetColumn(target)
    local unit = suffix or ""
    local currentVal = math.clamp(defaultVal or minVal, minVal, maxVal)

    local sShadow = Instance.new("Frame")
    sShadow.Name = "Slider3DShadow"
    sShadow.Size = UDim2.new(1, 0, 0, 56)
    sShadow.Position = UDim2.fromOffset(0, yPos)
    sShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
    sShadow.BorderSizePixel = 0
    sShadow.ZIndex = 5
    sShadow.Parent = parent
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
    sLabel.Text = string.format("%s: %d%s", title, currentVal, unit)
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

    local function setFromAlpha(alpha: number, triggerCb: boolean)
        alpha = math.clamp(alpha, 0, 1)
        local val = math.floor(minVal + (maxVal - minVal) * alpha + 0.5)
        currentVal = val
        sLabel.Text = string.format("%s: %d%s", title, val, unit)
        fillBar.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        if triggerCb and callback then
            callback(val)
        end
    end

    local span = math.max(maxVal - minVal, 1)
    setFromAlpha((currentVal - minVal) / span, false)

    local dragging = false
    local function updateFromInput(input)
        local absX = trackBg.AbsolutePosition.X
        local absW = math.max(trackBg.AbsoluteSize.X, 1)
        setFromAlpha((input.Position.X - absX) / absW, true)
    end

    hitBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromInput(input)
        end
    end)

    local moveConn = UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromInput(input)
        end
    end)
    local endConn = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    sShadow.AncestryChanged:Connect(function(_, newParent)
        if not newParent then
            moveConn:Disconnect()
            endConn:Disconnect()
        end
    end)

    return {
        Set = function(v: number)
            setFromAlpha((v - minVal) / span, false)
        end,
        Get = function(): number
            return currentVal
        end,
    }
end

return Library
