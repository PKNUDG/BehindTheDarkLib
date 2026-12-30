-- BehindTheDarkLib UI + Drawing Radar
-- Saved at: e:\RobloxFeelLike\คตนท\ns_radar.luau
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.1)
	LocalPlayer = Players.LocalPlayer
end
local Camera = workspace.CurrentCamera

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

local config = {
	showPlayer = true,
	showNPC = true,
	showRubber = true,
	showFruit = true,
	showLine = true,
	showBox = true,
	showDistance = true,
	onlyBestFruit = true,
	maxDist = 100, -- 100..1000m
}

local SIZE_SHORT = {
	FRUIT_SIZE_SMALL = "S",
	FRUIT_SIZE_MEDIUM = "M",
	FRUIT_SIZE_LARGE = "L",
	FRUIT_SIZE_BIG = "Big",
	FRUIT_SIZE_GIANT = "Giant",
	PALM_SIZE_SMALL = "S",
	PALM_SIZE_MEDIUM = "M",
	PALM_SIZE_LARGE = "L",
	SATOR_SIZE_SMALL = "S",
	SATOR_SIZE_LARGE = "L",
}

local SIZE_MULT = {
	FRUIT_SIZE_SMALL = 0.7,
	PALM_SIZE_SMALL = 0.7,
	SATOR_SIZE_SMALL = 0.7,
	FRUIT_SIZE_MEDIUM = 1.0,
	PALM_SIZE_MEDIUM = 1.0,
	FRUIT_SIZE_LARGE = 1.4,
	PALM_SIZE_LARGE = 1.4,
	SATOR_SIZE_LARGE = 1.4,
	FRUIT_SIZE_BIG = 2.0,
	FRUIT_SIZE_GIANT = 3.0,
}

local TYPE_BASE = {
	Durian = 500,
	Palm = 220,
	Sator = 100,
	Coconut = 48,
}

local MUT_MULT = {
	Gold = 3,
	Rainbow = 8,
}

local function computeFruitScore(treeType, sizeKey, mut)
	local base = TYPE_BASE[treeType] or 50
	local sMult = SIZE_MULT[sizeKey] or 1.0
	local mMult = MUT_MULT[mut] or 5
	return base * sMult * mMult
end

local function asciiSafe(str, fallback)
	if not str or str == "" then return fallback end
	local cleaned = str:gsub("[^\32-\126]", "")
	cleaned = cleaned:match("^%s*(.-)%s*$") or ""
	if #cleaned >= 2 then
		return cleaned
	end
	return fallback
end

local allDrawings = {}
local localConnections = {}
local entries = {}
local unloaded = false

-- Tear down any previous standalone run (safe in both normal Execute and live-reload)
do
	local ok, genv = pcall(getgenv)
	if ok and type(genv) == "table" and type(genv.__NS_RADAR_CLEANUP) == "function" then
		pcall(genv.__NS_RADAR_CLEANUP)
	end
end

local function connectSignal(signal, fn)
	if type(STATE) == "table" and type(STATE.connect) == "function" then
		return STATE.connect(signal, fn)
	end
	local conn = signal:Connect(fn)
	table.insert(localConnections, conn)
	return conn
end

local function newText(size, color)
	local t = Drawing.new("Text")
	t.Size = size or 14
	t.Center = true
	t.Outline = true
	t.Color = color or Color3.fromRGB(255, 255, 255)
	t.Visible = false
	table.insert(allDrawings, t)
	return t
end

local function newBox(color)
	local b = Drawing.new("Square")
	b.Thickness = 1.5
	b.Filled = false
	b.Color = color or Color3.fromRGB(255, 255, 255)
	b.Visible = false
	table.insert(allDrawings, b)
	return b
end

local function newLine(color)
	local l = Drawing.new("Line")
	l.Thickness = 1.2
	l.Color = color or Color3.fromRGB(255, 255, 255)
	l.Visible = false
	table.insert(allDrawings, l)
	return l
end

-- HUD bar
local hudText = Drawing.new("Text")
hudText.Size = 14
hudText.Center = false
hudText.Outline = true
hudText.Color = Color3.fromRGB(220, 255, 220)
hudText.Position = Vector2.new(14, 14)
hudText.Visible = true
table.insert(allDrawings, hudText)

local function updateHud()
	hudText.Text = string.format(
		"Radar [%dm] | P:%s N:%s R:%s F:%s | [RShift] Menu",
		config.maxDist,
		config.showPlayer and "ON" or "OFF",
		config.showNPC and "ON" or "OFF",
		config.showRubber and "ON" or "OFF",
		config.showFruit and "ON" or "OFF"
	)
end
updateHud()

local function cleanupAll()
	if unloaded then return end
	unloaded = true
	for _, conn in ipairs(localConnections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(localConnections)
	for _, d in ipairs(allDrawings) do
		pcall(function()
			d.Visible = false
			d:Remove()
		end)
	end
	table.clear(allDrawings)
	table.clear(entries)
end

-- Build BehindTheDarkLib Window
local win = Library.CreateWindow({
	Title = "NS Radar",
	Name = "NS_RadarHub",
	Size = UDim2.fromOffset(620, 430),
	OnUnload = cleanupAll,
})

local espTab = win:CreateTab("ESP")
local miscTab = win:CreateTab("Misc")

local toggleColors = {
	On = Color3.fromRGB(115, 245, 85),
	Off = Color3.fromRGB(175, 175, 185),
}

-- Left Column: 4 category toggles
espTab:CreateToggle("Left", "Player", 4, toggleColors, config.showPlayer, function(val)
	config.showPlayer = val
	updateHud()
end)

espTab:CreateToggle("Left", "NPC", 54, toggleColors, config.showNPC, function(val)
	config.showNPC = val
	updateHud()
end)

espTab:CreateToggle("Left", "Rubber", 104, toggleColors, config.showRubber, function(val)
	config.showRubber = val
	updateHud()
end)

espTab:CreateToggle("Left", "Fruit (Rare)", 154, toggleColors, config.showFruit, function(val)
	config.showFruit = val
	updateHud()
end)

miscTab:CreateActionButton("Left", "Hide / Show (RShift)", 4, Color3.fromRGB(195, 150, 250), Color3.fromRGB(62, 22, 98), function()
	if win.ToggleVisibility then
		win:ToggleVisibility()
	end
end)

-- Right Column: Row 1 (3-column mini toggles: Line | Box | Dist), Row 2 (Best Fruit), Row 3 (100-1000m Slider)
do
	local rightCol = espTab:GetColumn("Right")

	local function createMiniToggle(text, xScale, wScale, yPos, default, callback)
		local state = default
		local shadow = Instance.new("Frame")
		shadow.Size = UDim2.new(wScale, 0, 0, 38)
		shadow.Position = UDim2.new(xScale, 0, 0, yPos)
		shadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
		shadow.BorderSizePixel = 0
		shadow.ZIndex = 5
		shadow.Parent = rightCol
		Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 11)

		local rim = Instance.new("Frame")
		rim.Size = UDim2.new(1, 0, 0, 35)
		rim.BackgroundColor3 = state and Color3.fromRGB(70, 235, 115) or Color3.fromRGB(235, 65, 85)
		rim.BorderSizePixel = 0
		rim.ZIndex = 6
		rim.Parent = shadow
		Instance.new("UICorner", rim).CornerRadius = UDim.new(0, 11)

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = Color3.fromRGB(22, 5, 36)
		stroke.Parent = rim

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 1, -5)
		btn.Position = UDim2.fromOffset(3, 2)
		btn.BackgroundColor3 = state and Color3.fromRGB(92, 50, 145) or Color3.fromRGB(54, 20, 88)
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.FredokaOne
		btn.TextSize = 13
		btn.Text = text
		btn.TextColor3 = state and Color3.fromRGB(180, 255, 115) or Color3.fromRGB(255, 215, 220)
		btn.ZIndex = 7
		btn.Parent = rim
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)

		btn.Activated:Connect(function()
			state = not state
			rim.BackgroundColor3 = state and Color3.fromRGB(70, 235, 115) or Color3.fromRGB(235, 65, 85)
			btn.BackgroundColor3 = state and Color3.fromRGB(92, 50, 145) or Color3.fromRGB(54, 20, 88)
			btn.TextColor3 = state and Color3.fromRGB(180, 255, 115) or Color3.fromRGB(255, 215, 220)
			callback(state)
		end)
	end

	-- Row 1: 3 columns
	createMiniToggle("Line", 0.00, 0.31, 4, config.showLine, function(val)
		config.showLine = val
	end)
	createMiniToggle("Box", 0.345, 0.31, 4, config.showBox, function(val)
		config.showBox = val
	end)
	createMiniToggle("Dist", 0.69, 0.31, 4, config.showDistance, function(val)
		config.showDistance = val
	end)
end

-- Row 2: Best Fruit toggle
espTab:CreateToggle("Right", "Best Fruit", 52, toggleColors, config.onlyBestFruit, function(val)
	config.onlyBestFruit = val
end)

-- Row 3: Custom 3D Cartoon Slider (100m - 1000m) matching BehindTheDarkLib style
do
	local rightCol = espTab:GetColumn("Right")
	local minVal, maxVal = 100, 1000

	local sShadow = Instance.new("Frame")
	sShadow.Name = "Slider3DShadow"
	sShadow.Size = UDim2.new(1, 0, 0, 56)
	sShadow.Position = UDim2.fromOffset(0, 106)
	sShadow.BackgroundColor3 = Color3.fromRGB(16, 3, 26)
	sShadow.BorderSizePixel = 0
	sShadow.ZIndex = 5
	sShadow.Parent = rightCol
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
	sLabel.Text = "Distance: " .. config.maxDist .. "m"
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

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new((config.maxDist - minVal) / (maxVal - minVal), 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(115, 245, 85)
	fill.BorderSizePixel = 0
	fill.ZIndex = 9
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(16, 16)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new((config.maxDist - minVal) / (maxVal - minVal), 0, 0.5, 0)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.ZIndex = 10
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local dragging = false
	local function setFromX(x)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(track.AbsoluteSize.X, 1)
		local alpha = math.clamp((x - absPos) / absSize, 0, 1)
		local val = math.floor((minVal + (maxVal - minVal) * alpha) / 10 + 0.5) * 10
		val = math.clamp(val, minVal, maxVal)
		local norm = (val - minVal) / (maxVal - minVal)
		config.maxDist = val
		fill.Size = UDim2.new(norm, 0, 1, 0)
		knob.Position = UDim2.new(norm, 0, 0.5, 0)
		sLabel.Text = "Distance: " .. val .. "m"
		updateHud()
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)

	connectSignal(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)

	connectSignal(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local function removeEntry(inst)
	local e = entries[inst]
	if not e then return end
	if e.text then e.text.Visible = false; e.text:Remove() end
	if e.box then e.box.Visible = false; e.box:Remove() end
	if e.line then e.line.Visible = false; e.line:Remove() end
	entries[inst] = nil
end

local function getModelPos(inst)
	if not inst or not inst.Parent then return nil end
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local hrp = inst:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then return hrp.Position end
		if inst.PrimaryPart then return inst.PrimaryPart.Position end
		local tip = inst:GetAttribute("Tip")
		if typeof(tip) == "Vector3" then return tip end
		local bp = inst:FindFirstChildWhichIsA("BasePart", true)
		if bp then return bp.Position end
	end
	return nil
end

-- Register Players
local function trackPlayer(plr)
	if plr == LocalPlayer then return end
	if entries[plr] then return end
	local col = Color3.fromRGB(80, 255, 160)
	entries[plr] = {
		kind = "player",
		plr = plr,
		color = col,
		text = newText(14, col),
		box = newBox(col),
		line = newLine(col),
	}
end

for _, p in ipairs(Players:GetPlayers()) do
	trackPlayer(p)
end
connectSignal(Players.PlayerAdded, trackPlayer)
connectSignal(Players.PlayerRemoving, removeEntry)

-- Register NPCs
local function getNpcDisplay(model, folderName)
	local cleanName = asciiSafe(model.Name, "NPC")
	if folderName == "OrchardOwners" then
		if model.Name:sub(1, 3) == "Dog" then
			return "[Dog] " .. cleanName, Color3.fromRGB(255, 90, 90)
		end
		return "[Owner] " .. cleanName, Color3.fromRGB(255, 130, 60)
	elseif folderName == "PoliceNPCs" then
		return "[Police] " .. cleanName, Color3.fromRGB(90, 170, 255)
	else
		return "[NPC] " .. cleanName, Color3.fromRGB(255, 235, 100)
	end
end

local trackedFolders = {}

local function watchFolder(folderName, onChild)
	local function attach(folder)
		if not folder or trackedFolders[folder] then return end
		trackedFolders[folder] = true
		for _, c in ipairs(folder:GetChildren()) do
			onChild(c)
		end
		connectSignal(folder.ChildAdded, onChild)
		connectSignal(folder.ChildRemoved, removeEntry)
	end

	local existing = workspace:FindFirstChild(folderName)
	if existing then
		attach(existing)
	end
	connectSignal(workspace.ChildAdded, function(child)
		if child.Name == folderName then
			attach(child)
		end
	end)
end

local function trackNpcFolder(folderName)
	watchFolder(folderName, function(child)
		if not child:IsA("Model") then return end
		if not child:FindFirstChildOfClass("Humanoid") then return end
		if entries[child] then return end
		local label, color = getNpcDisplay(child, folderName)
		entries[child] = {
			kind = "npc",
			model = child,
			label = label,
			color = color,
			text = newText(13, color),
			box = newBox(color),
			line = newLine(color),
		}
	end)
end

trackNpcFolder("OrchardOwners")
trackNpcFolder("PoliceNPCs")
trackNpcFolder("RoleNPCs")

-- Register OrchardFruit (Non-normal fruits + Rubber)
local function addOrchardFruit(child)
	if entries[child] then return end
	local tt = asciiSafe(tostring(child:GetAttribute("TreeType") or ""), "Fruit")
	if tt == "Rubber" then
		local prompt = child:FindFirstChildWhichIsA("ProximityPrompt", true)
		local col = Color3.fromRGB(230, 245, 255)
		entries[child] = {
			kind = "rubber",
			inst = child,
			prompt = prompt,
			color = col,
			text = newText(13, col),
			box = newBox(col),
			line = newLine(col),
		}
	else
		local mut = tostring(child:GetAttribute("Mutation") or "Normal")
		if mut == "Normal" or mut == "nil" or mut == "" then return end
		local szKey = tostring(child:GetAttribute("SizeKey") or "")
		local sz = SIZE_SHORT[szKey] or ""
		local mutTag = "[" .. mut .. "] "
		local szTag = (sz ~= "") and (" (" .. sz .. ")") or ""
		local color = Color3.fromRGB(255, 140, 255)
		if mut == "Gold" then
			color = Color3.fromRGB(255, 215, 0)
		elseif mut == "Rainbow" then
			color = Color3.fromRGB(255, 90, 255)
		end
		entries[child] = {
			kind = "fruit",
			inst = child,
			label = mutTag .. tt .. szTag,
			score = computeFruitScore(tt, szKey, mut),
			color = color,
			text = newText(15, color),
			box = newBox(color),
			line = newLine(color),
		}
	end
end

watchFolder("OrchardFruit", addOrchardFruit)

-- Register OrchardDropped (Non-normal dropped fruits)
local function addOrchardDropped(child)
	if entries[child] then return end
	local tt = asciiSafe(tostring(child:GetAttribute("TreeType") or "Fruit"), "Fruit")
	local mut = tostring(child:GetAttribute("Mutation") or "Normal")
	if mut == "Normal" or mut == "nil" or mut == "" then return end
	local szKey = tostring(child:GetAttribute("SizeKey") or "")
	local sz = SIZE_SHORT[szKey] or ""
	local mutTag = "[" .. mut .. "] "
	local szTag = (sz ~= "") and (" (" .. sz .. ")") or ""
	local color = Color3.fromRGB(255, 140, 255)
	if mut == "Gold" then
		color = Color3.fromRGB(255, 215, 0)
	elseif mut == "Rainbow" then
		color = Color3.fromRGB(255, 90, 255)
	end
	entries[child] = {
		kind = "fruit",
		inst = child,
		label = "[Drop] " .. mutTag .. tt .. szTag,
		score = computeFruitScore(tt, szKey, mut),
		color = color,
		text = newText(15, color),
		box = newBox(color),
		line = newLine(color),
	}
end

watchFolder("OrchardDropped", addOrchardDropped)

connectSignal(UserInputService.InputBegan, function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if win and win.ToggleVisibility then
			win:ToggleVisibility()
		end
	end
end)

local function hideEntry(e)
	if e.text then e.text.Visible = false end
	if e.box then e.box.Visible = false end
	if e.line then e.line.Visible = false end
end

local function drawTarget(e, baseText, pos, headOffset, boxScale, defaultItemBox)
	local vp, onScreen = Camera:WorldToViewportPoint(pos + Vector3.new(0, headOffset, 0))
	if not onScreen or vp.Z <= 0 then
		hideEntry(e)
		return
	end

	e.text.Text = baseText
	e.text.Position = Vector2.new(vp.X, vp.Y - 16)
	e.text.Visible = true

	local rootVp = Camera:WorldToViewportPoint(pos)
	if config.showBox then
		if boxScale > 0 then
			local h = math.clamp(boxScale / math.max(vp.Z, 1), 14, 160)
			local w = h * 0.6
			e.box.Size = Vector2.new(w, h)
			e.box.Position = Vector2.new(rootVp.X - w / 2, rootVp.Y - h / 2)
		else
			local s = defaultItemBox
			e.box.Size = Vector2.new(s, s)
			e.box.Position = Vector2.new(rootVp.X - s / 2, rootVp.Y - s / 2)
		end
		e.box.Visible = true
	else
		e.box.Visible = false
	end

	if config.showLine then
		local vs = Camera.ViewportSize
		e.line.From = Vector2.new(vs.X / 2, vs.Y)
		e.line.To = Vector2.new(rootVp.X, rootVp.Y)
		e.line.Visible = true
	else
		e.line.Visible = false
	end
end

-- Render loop
connectSignal(RunService.RenderStepped, function()
	if unloaded then return end
	Camera = workspace.CurrentCamera
	if not Camera then return end

	local myChar = LocalPlayer.Character
	local myPos = (myChar and myChar:FindFirstChild("HumanoidRootPart") and myChar.HumanoidRootPart.Position)
		or Camera.CFrame.Position
	local maxDist = config.maxDist

	local bestFruit = nil
	local bestFruitDist = math.huge
	local bestScore = -1

	if config.showFruit and config.onlyBestFruit then
		for _, e in pairs(entries) do
			if e.kind == "fruit" then
				local pos = getModelPos(e.inst)
				if pos then
					local dist = (pos - myPos).Magnitude
					if dist <= maxDist then
						if e.score > bestScore or (e.score == bestScore and dist < bestFruitDist) then
							bestScore = e.score
							bestFruit = e
							bestFruitDist = dist
						end
					end
				end
			end
		end
	end

	for _, e in pairs(entries) do
		if e.kind == "fruit" then
			if not config.showFruit then hideEntry(e); continue end
			if config.onlyBestFruit and e ~= bestFruit then hideEntry(e); continue end
			local pos = getModelPos(e.inst)
			if not pos then hideEntry(e); continue end
			local dist = (pos - myPos).Magnitude
			if dist > maxDist then hideEntry(e); continue end
			local prefix = config.onlyBestFruit and "[BEST] " or ""
			local distStr = config.showDistance and string.format(" [%dm]", math.floor(dist)) or ""
			drawTarget(e, prefix .. e.label .. distStr, pos, 1, 0, 14)

		elseif e.kind == "player" then
			if not config.showPlayer then hideEntry(e); continue end
			local pos = getModelPos(e.plr.Character)
			if not pos then hideEntry(e); continue end
			local dist = (pos - myPos).Magnitude
			if dist > maxDist then hideEntry(e); continue end
			local pname = asciiSafe(e.plr.DisplayName, e.plr.Name)
			local distStr = config.showDistance and string.format(" (%dm)", math.floor(dist)) or ""
			drawTarget(e, pname .. distStr, pos, 3.2, 1800, 0)

		elseif e.kind == "npc" then
			if not config.showNPC then hideEntry(e); continue end
			local pos = getModelPos(e.model)
			if not pos then hideEntry(e); continue end
			local dist = (pos - myPos).Magnitude
			if dist > maxDist then hideEntry(e); continue end
			local distStr = config.showDistance and string.format(" (%dm)", math.floor(dist)) or ""
			drawTarget(e, e.label .. distStr, pos, 3.2, 1600, 0)

		elseif e.kind == "rubber" then
			if not config.showRubber then hideEntry(e); continue end
			if e.prompt and not e.prompt.Enabled then hideEntry(e); continue end
			local pos = getModelPos(e.inst)
			if not pos then hideEntry(e); continue end
			local dist = (pos - myPos).Magnitude
			if dist > maxDist then hideEntry(e); continue end
			local distStr = config.showDistance and string.format(" [%dm]", math.floor(dist)) or ""
			drawTarget(e, "Rubber" .. distStr, pos, 1, 0, 12)
		end
	end
end)

local function fullTeardown()
	cleanupAll()
	pcall(function()
		if win and win.LockConnection then
			win.LockConnection:Disconnect()
			win.LockConnection = nil
		end
		if win and win.Gui then
			win.Gui:Destroy()
		end
		local b = CoreGui:FindFirstChild("BehindTheDark_Blackout")
		if b then b:Destroy() end
	end)
end

do
	local ok, genv = pcall(getgenv)
	if ok and type(genv) == "table" then
		genv.__NS_RADAR_CLEANUP = fullTeardown
	end
end

if type(STATE) == "table" and type(STATE.onCleanup) == "function" then
	STATE.onCleanup(fullTeardown)
end

return "NS Radar saved & loaded"
