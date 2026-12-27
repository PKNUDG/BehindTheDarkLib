-- ========================================================
-- THAI BRAIN BATTLE : BEHIND THE DARK UI + ALL-MINIGAME AUTO
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TableAction = Remotes:WaitForChild("TableAction")
local TableUpdate = Remotes:WaitForChild("TableUpdate")
local MatchEvent = Remotes:WaitForChild("MatchEvent")
local SubmitAnswer = Remotes:WaitForChild("SubmitAnswer")
local FairGame = Remotes:WaitForChild("FairGame")
local QuickJoin = Remotes:WaitForChild("QuickJoin")
local ClientSignal = ReplicatedStorage:FindFirstChild("ClientSignal")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MinigameCatalog = require(Shared:WaitForChild("MinigameCatalog"))

-- Safe Reload / Cleanup
if _G.BehindTheDark_TBBInstance then
    pcall(function()
        _G.BehindTheDark_TBBInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_TBBInstance = Controller

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)

    pcall(function()
        local old = CoreGui:FindFirstChild("BehindTheDark_ThaiBrainBattle")
        if old then old:Destroy() end
    end)
    if type(gethui) == "function" then
        pcall(function()
            local hui = gethui()
            if hui then
                local old = hui:FindFirstChild("BehindTheDark_ThaiBrainBattle")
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
-- STATES & RUNTIME TRACKING
-- ========================================================
local states = {
    AutoMatch = false,     -- Join + Bot + Ready + Vote + IntroReady
    VoteGame = "whack_mole",
    Difficulty = "easy",
    AutoPlay = true,       -- Whack, Maze BFS, Math/Seq, Money, Stopwatch, Fish, Match (100% accurate only)
    StudyHelper = true,
    AutoFairFarm = false,  -- Auto farm FairGame ("shoot") +40 coins every ~3.2s in Lobby
}

local matchState = {
    inTable = false,
    tableId = nil,
    tableState = "Lobby",
    canBot = false,
    hasBot = false,
    isReady = false,
    phase = "Lobby",
    gameId = nil,
    roundId = 0,
    round = 0,
    rounds = 0,
    studyText = "",
}

local statusLabelRef: TextLabel? = nil
local function updateStatus(extra: string?)
    if not statusLabelRef or not statusLabelRef.Parent then return end
    local lines = {
        string.format("Status: %s | Phase: %s", tostring(matchState.tableState), tostring(matchState.phase)),
    }
    if matchState.gameId then
        local g = MinigameCatalog.Games and MinigameCatalog.Games[matchState.gameId]
        local gName = (g and g.name) or tostring(matchState.gameId)
        table.insert(lines, string.format("Game: %s (%d/%d)", gName, matchState.round, matchState.rounds))
    end
    if matchState.studyText ~= "" then
        table.insert(lines, "Memory: " .. matchState.studyText)
    end
    if extra and extra ~= "" then
        table.insert(lines, extra)
    end
    statusLabelRef.Text = table.concat(lines, "\n")
end

-- ========================================================
-- COMPACT BEHIND THE DARK UI (640 x 350 WITH TABS)
-- ========================================================
local win = Library.CreateWindow({
    Title = "THAI BRAIN BATTLE",
    Name = "BehindTheDark_ThaiBrainBattle",
    Size = UDim2.fromOffset(640, 350),
    OnUnload = cleanup,
})
Controller.Window = win

local mainTab = win:CreateTab("Main")
local matchTab = win:CreateTab("Match")

local toggleColors = {
    On = Color3.fromRGB(115, 245, 85),
    Off = Color3.fromRGB(255, 100, 125),
}

-- ─── MATCH TAB : TABLE & VOTING ──────────────────────────
matchTab:CreateToggle("Left", "Auto Match (Join+Bot+Vote)", 0, toggleColors, states.AutoMatch, function(val)
    states.AutoMatch = val
    updateStatus()
end)

local voteGameOptions = {
    "whack_mole",
    "brain_maze",
    "math_battle",
    "number_puzzle",
    "stop_timer",
    "fishing_cup",
    "proverb_match",
    "trivia_rush",
    "thai_map",
    "Random",
}
matchTab:CreateDropdown("Left", "Vote Minigame", 50, voteGameOptions, states.VoteGame, 20, function(val)
    states.VoteGame = tostring(val)
end)

matchTab:CreateDropdown("Right", "Difficulty / Bot", 0, { "easy", "medium", "hard" }, states.Difficulty, 10, function(val)
    states.Difficulty = tostring(val)
end)

matchTab:CreateActionButton("Right", "Leave Table", 56, Color3.fromRGB(150, 35, 55), Color3.fromRGB(230, 70, 95), function()
    TableAction:FireServer("leave")
end)

-- ─── MAIN TAB : ALL-IN-ONE MINIGAME AUTO ─────────────────
mainTab:CreateToggle("Left", "Auto Play All Minigames", 0, toggleColors, states.AutoPlay, function(val)
    states.AutoPlay = val
end)

mainTab:CreateToggle("Left", "Memory / Study Helper", 50, toggleColors, states.StudyHelper, function(val)
    states.StudyHelper = val
end)

mainTab:CreateToggle("Left", "Auto Fair Farm (+40💰/3s)", 100, toggleColors, states.AutoFairFarm, function(val)
    states.AutoFairFarm = val
    updateStatus()
end)

local rightCol = mainTab:GetColumn("Right")
local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, -8, 0, 178)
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
updateStatus("Ready!")

-- ========================================================
-- SOLVERS FOR ALL MINIGAME TYPES
-- ========================================================
local function solveSequence(display: string): number?
    if not display:find("%?") then return nil end
    local tokens = {}
    local qPos = nil
    for part in display:gmatch("[^,%s]+") do
        if part == "?" then
            table.insert(tokens, "?")
            qPos = #tokens
        else
            local num = tonumber((part:gsub("−", "-")))
            if num then table.insert(tokens, num) end
        end
    end
    if not qPos or #tokens < 3 then return nil end

    -- Arithmetic progression
    for i = 1, #tokens - 1 do
        if i ~= qPos and (i + 1) ~= qPos then
            local d = (tokens[i + 1] :: number) - (tokens[i] :: number)
            local base = (tokens[i] :: number) - (i - 1) * d
            local ok = true
            for j = 1, #tokens do
                if j ~= qPos and math.abs((tokens[j] :: number) - (base + (j - 1) * d)) > 1e-6 then
                    ok = false
                    break
                end
            end
            if ok then return math.floor(base + (qPos - 1) * d + 0.5) end
        end
    end

    -- Geometric progression
    for i = 1, #tokens - 1 do
        if i ~= qPos and (i + 1) ~= qPos and (tokens[i] :: number) ~= 0 then
            local r = (tokens[i + 1] :: number) / (tokens[i] :: number)
            local base = (tokens[i] :: number) / (r ^ (i - 1))
            local ok = true
            for j = 1, #tokens do
                if j ~= qPos and math.abs((tokens[j] :: number) - (base * (r ^ (j - 1)))) > 1e-4 then
                    ok = false
                    break
                end
            end
            if ok then return math.floor(base * (r ^ (qPos - 1)) + 0.5) end
        end
    end

    -- Second-order difference
    if #tokens >= 4 and qPos >= 3 and qPos <= #tokens then
        if qPos == #tokens then
            local n = #tokens
            local d1 = (tokens[n - 1] :: number) - (tokens[n - 2] :: number)
            local d0 = (tokens[n - 2] :: number) - (tokens[n - 3] :: number)
            return (tokens[n - 1] :: number) + d1 + (d1 - d0)
        elseif qPos >= 4 then
            local d1 = (tokens[2] :: number) - (tokens[1] :: number)
            local d2 = (tokens[3] :: number) - (tokens[2] :: number)
            local dd = d2 - d1
            local cur = tokens[1] :: number
            local step = d1
            for _ = 2, qPos do
                cur = cur + step
                step = step + dd
            end
            return math.floor(cur + 0.5)
        end
    end

    -- Fibonacci-like
    if #tokens >= 4 and qPos == #tokens then
        return (tokens[qPos - 1] :: number) + (tokens[qPos - 2] :: number)
    end
    return nil
end

local function extractMathExpr(str: string): string?
    if not (str:find("[=%?%+×✕÷−]") or str:find("%d%s*[%*/%-]%s*%d")) then
        return nil
    end
    local cleaned = str
        :gsub("×", "*")
        :gsub("✕", "*")
        :gsub("÷", "/")
        :gsub("−", "-")
        :gsub(",", "")
    local expr = cleaned:match("([%d%.%(%)]+%s*[%+%-%*/]%s*[%d%.%(%)%+%-%*/%s]+)")
    if not expr then return nil end
    expr = expr:gsub("%s+", "")
    if expr:match("^[%d%+%-%*/%(%)%.]+$") and expr:match("[%+%-%*/]") then
        return expr
    end
    return nil
end

local function solveMathExpr(display: string): number?
    local expr = display
        :gsub("×", "*")
        :gsub("✕", "*")
        :gsub("x", "*")
        :gsub("÷", "/")
        :gsub("−", "-")
        :gsub("=", "")
        :gsub("%?", "")
        :gsub("%s+", "")
    if expr == "" or not expr:match("^[%d%+%-%*/%(%)%.]+$") then
        expr = extractMathExpr(display) or ""
    end
    if expr == "" then return nil end
    local fn = loadstring("return " .. expr)
    if not fn then return nil end
    local ok, res = pcall(fn)
    if ok and type(res) == "number" and res == res and math.abs(res) < 1e9 then
        if math.abs(res - math.floor(res + 0.5)) < 1e-6 then
            return math.floor(res + 0.5)
        end
        return res
    end
    return nil
end

local answerCache: {[string]: string} = {}
local lastPromptByRound: {[number]: string} = {}

local function solveSeqItem(item: any): any
    if type(item.prompt) == "string" and answerCache[item.prompt] then
        local cached = answerCache[item.prompt]
        if item.t == "numpad" or item.t == "typed" or item.t == "cross" then
            return cached
        elseif item.t == "choice" and type(item.options) == "table" then
            for idx, opt in ipairs(item.options) do
                if tostring(opt) == cached then return idx end
            end
        end
    end

    if type(item.money) == "table" then
        local total = 0
        for _, v in ipairs(item.money) do
            if type(v) == "number" then total += v end
        end
        if item.t == "numpad" or item.t == "typed" then
            return tostring(total)
        elseif item.t == "choice" and type(item.options) == "table" then
            for idx, opt in ipairs(item.options) do
                if tostring(opt):find(tostring(total), 1, true) then return idx end
            end
        end
    end

    if item.t == "maze" then
        return solveMaze(item)
    end

    for _, src in ipairs({ item.display, item.prompt }) do
        if type(src) == "string" then
            local ans = solveSequence(src) or solveMathExpr(src)
            if ans ~= nil then
                if item.t == "numpad" or item.t == "typed" then
                    return tostring(ans)
                elseif item.t == "choice" and type(item.options) == "table" then
                    local ansStr = tostring(ans)
                    for idx, opt in ipairs(item.options) do
                        if tostring(opt):gsub("%s+", "") == ansStr then return idx end
                    end
                end
            end
        end
    end
    return nil
end

local function bfsMaze(open: {number}, w: number, fromPos: number, toPos: number): string?
    local dirs = {
        { bit = 1, delta = -w, ch = "U" },
        { bit = 2, delta = 1,  ch = "R" },
        { bit = 4, delta = w,  ch = "D" },
        { bit = 8, delta = -1, ch = "L" },
    }
    local queue = { fromPos }
    local visited = { [fromPos] = true }
    local parent = {}
    local moveChar = {}
    local head = 1

    while head <= #queue do
        local cur = queue[head]
        head += 1
        if cur == toPos then
            local path = {}
            local node = toPos
            while node ~= fromPos do
                table.insert(path, 1, moveChar[node])
                node = parent[node]
            end
            return table.concat(path)
        end
        local mask = open[cur] or 0
        for _, d in ipairs(dirs) do
            if bit32.band(mask, d.bit) ~= 0 then
                local nxt = cur + d.delta
                if not visited[nxt] then
                    visited[nxt] = true
                    parent[nxt] = cur
                    moveChar[nxt] = d.ch
                    table.insert(queue, nxt)
                end
            end
        end
    end
    return nil
end

local function solveMaze(item: any): string?
    if type(item.open) ~= "table" or not item.w or not item.start or not item.key or not item.goal then
        return nil
    end
    local p1 = bfsMaze(item.open, item.w, item.start, item.key)
    local p2 = bfsMaze(item.open, item.w, item.key, item.goal)
    if p1 and p2 then
        return p1 .. p2
    end
    return nil
end

local currentSeqToken = 0

local function handleSeqItem(roundId: number, item: any)
    if type(item) ~= "table" then return end
    currentSeqToken += 1
    local myToken = currentSeqToken
    if type(item.prompt) == "string" then
        lastPromptByRound[roundId] = item.prompt
    end

    if states.StudyHelper and item.study and type(item.study.items) == "table" then
        local parts = {}
        for i, v in ipairs(item.study.items) do
            table.insert(parts, i .. ":" .. tostring(v))
        end
        matchState.studyText = table.concat(parts, " | ")
        updateStatus()
        if ClientSignal then
            pcall(function()
                ClientSignal:Fire("Toast", { kind = "info", icon = "🧠", text = matchState.studyText })
            end)
        end
    end

    local studyDelay = (item.study and item.studySeconds) or 0
    local idx = item.index

    if states.AutoPlay then
        if item.t == "fish" then
            task.delay(studyDelay + 0.6, function()
                if Controller.Running and matchState.phase == "play" and matchState.roundId == roundId and currentSeqToken == myToken then
                    SubmitAnswer:FireServer({ a = "answer", v = 1, i = idx, r = roundId })
                end
            end)
            return
        elseif item.t == "stopwatch" and type(item.target) == "number" then
            local targetMs = math.floor(item.target * 1000 + 0.5)
            task.delay(studyDelay + item.target, function()
                if Controller.Running and matchState.phase == "play" and matchState.roundId == roundId and currentSeqToken == myToken then
                    SubmitAnswer:FireServer({ a = "answer", v = targetMs, i = idx, r = roundId })
                end
            end)
            return
        end

        local solved = solveSeqItem(item)
        if solved ~= nil then
            task.delay(studyDelay + 0.3, function()
                if Controller.Running and matchState.phase == "play" and matchState.roundId == roundId and currentSeqToken == myToken then
                    SubmitAnswer:FireServer({ a = "answer", v = solved, i = idx, r = roundId })
                end
            end)
            return
        end
    end
end

local function handleWhackRound(roundId: number, setup: any)
    local spawns = setup and setup.spawns
    if type(spawns) ~= "table" then return end
    local startedAt = os.clock()

    task.spawn(function()
        local fired = {}
        local maxTime = (setup.seconds or 30) + 1
        while Controller.Running and matchState.phase == "play" and matchState.roundId == roundId do
            local elapsed = os.clock() - startedAt
            if elapsed > maxTime then break end

            for idx, sp in ipairs(spawns) do
                if not fired[idx] and sp.k ~= "bomb" and elapsed >= (sp.at or 0) + 0.06 then
                    if elapsed < (sp.at or 0) + (sp.dur or 1) then
                        fired[idx] = true
                        SubmitAnswer:FireServer({ a = "pick", v = idx, r = roundId })
                    else
                        fired[idx] = true
                    end
                end
            end
            task.wait(0.03)
        end
    end)
end

local function handleMatchRound(roundId: number, setup: any)
    if type(setup.left) ~= "table" or type(setup.right) ~= "table" then return end
    task.spawn(function()
        local n = #setup.left
        for l = 1, n do
            for r = 1, #setup.right do
                if not Controller.Running or matchState.phase ~= "play" or matchState.roundId ~= roundId then return end
                SubmitAnswer:FireServer({ a = "pair", v = { l, r }, r = roundId })
                task.wait(0.18)
            end
        end
    end)
end

-- ========================================================
-- GAME EVENT LISTENERS
-- ========================================================
table.insert(Controller.Connections, TableUpdate.OnClientEvent:Connect(function(data)
    if not Controller.Running then return end
    if type(data) ~= "table" or not data.tableId then
        matchState.inTable = false
        matchState.tableId = nil
        matchState.tableState = "Lobby"
        matchState.canBot = false
        matchState.hasBot = false
        matchState.isReady = false
        updateStatus()
        return
    end

    matchState.inTable = true
    matchState.tableId = data.tableId
    matchState.tableState = tostring(data.state or "Waiting")
    matchState.canBot = data.canBot == true
    matchState.hasBot = data.hasBot == true

    local myReady = false
    if type(data.seats) == "table" then
        for _, seat in pairs(data.seats) do
            if type(seat) == "table" and seat.userId == LocalPlayer.UserId then
                myReady = seat.ready == true
                break
            end
        end
    end
    matchState.isReady = myReady
    updateStatus()
end))

table.insert(Controller.Connections, MatchEvent.OnClientEvent:Connect(function(evName, payload)
    if not Controller.Running then return end

    if evName == "session" then
        matchState.phase = "vote"
        matchState.gameId = nil
        matchState.roundId = 0
        matchState.round = 0
        matchState.rounds = 0
        matchState.studyText = ""
        updateStatus()

    elseif evName == "vote" then
        matchState.phase = "vote"
        if states.AutoMatch then
            task.delay(0.35, function()
                if not Controller.Running or matchState.phase ~= "vote" then return end
                local choice = states.VoteGame
                if choice == "Random" then
                    local order = MinigameCatalog.Order
                    choice = (type(order) == "table" and #order > 0) and order[math.random(1, #order)] or "whack_mole"
                end
                SubmitAnswer:FireServer({ a = "vote", v = choice })
            end)
        end
        updateStatus()

    elseif evName == "diffVote" then
        matchState.phase = "diff"
        matchState.gameId = payload and payload.gameId
        if states.AutoMatch then
            task.delay(0.35, function()
                if not Controller.Running or matchState.phase ~= "diff" then return end
                SubmitAnswer:FireServer({ a = "diff", v = states.Difficulty })
            end)
        end
        updateStatus()

    elseif evName == "instructions" then
        matchState.phase = "intro"
        matchState.gameId = payload and payload.gameId
        matchState.rounds = (payload and payload.rounds) or 3
        if states.AutoMatch then
            task.delay(0.3, function()
                if not Controller.Running or matchState.phase ~= "intro" then return end
                SubmitAnswer:FireServer({ a = "introReady" })
            end)
        end
        updateStatus()

    elseif evName == "round" and type(payload) == "table" then
        matchState.phase = "play"
        matchState.gameId = payload.gameId or matchState.gameId
        matchState.roundId = payload.roundId or 0
        matchState.round = payload.round or 0
        matchState.rounds = payload.rounds or matchState.rounds
        matchState.studyText = ""

        local setup = payload.setup
        if type(setup) == "table" then
            if setup.kind == "arcade" and setup.game == "whack" and states.AutoPlay then
                handleWhackRound(matchState.roundId, setup)
            elseif setup.kind == "match" and states.AutoPlay then
                handleMatchRound(matchState.roundId, setup)
            elseif setup.kind == "seq" and type(setup.item) == "table" then
                handleSeqItem(matchState.roundId, setup.item)
            end
        end
        updateStatus()

    elseif evName == "reply" and type(payload) == "table" then
        if payload.r == matchState.roundId and payload.a == "result" then
            if payload.answer ~= nil and lastPromptByRound[payload.r] then
                answerCache[lastPromptByRound[payload.r]] = tostring(payload.answer)
            end
            if type(payload.next) == "table" then
                task.delay(0.55, function()
                    if Controller.Running and matchState.phase == "play" and matchState.roundId == payload.r then
                        handleSeqItem(payload.r, payload.next)
                    end
                end)
            end
        end

    elseif evName == "roundEnd" then
        matchState.phase = "roundEnd"
        updateStatus()

    elseif evName == "results" or evName == "left" then
        matchState.phase = "Lobby"
        matchState.gameId = nil
        matchState.roundId = 0
        matchState.studyText = ""
        updateStatus()
    end
end))

-- ========================================================
-- AUTO MATCH & FAIR FARM LOOPS
-- ========================================================
task.spawn(function()
    while Controller.Running do
        if states.AutoMatch then
            if not matchState.inTable and matchState.phase == "Lobby" then
                pcall(function() QuickJoin:FireServer() end)
                task.wait(2.0)
            elseif matchState.inTable and matchState.tableState == "Waiting" then
                if matchState.canBot and not matchState.hasBot then
                    pcall(function() TableAction:FireServer("bot", states.Difficulty) end)
                    task.wait(0.8)
                end
                if not matchState.isReady then
                    pcall(function() TableAction:FireServer("ready") end)
                    task.wait(1.0)
                end
            end
        end
        task.wait(0.6)
    end
end)

task.spawn(function()
    while Controller.Running do
        if states.AutoFairFarm and not matchState.inTable and matchState.phase == "Lobby" then
            local okStart, startRes = pcall(function()
                return FairGame:InvokeServer("start", "shoot")
            end)
            if okStart and type(startRes) == "table" and startRes.ok ~= false then
                task.wait(3.2)
                if Controller.Running and states.AutoFairFarm then
                    local okFin, finRes = pcall(function()
                        return FairGame:InvokeServer("finish", startRes.token or startRes.session or "shoot", 15)
                    end)
                    if okFin and type(finRes) == "table" and finRes.ok then
                        updateStatus("Fair +40💰 (Total +" .. tostring(finRes.coins or 50) .. ")")
                    end
                end
            else
                pcall(function() FairGame:InvokeServer("cancel") end)
                task.wait(1.5)
            end
        end
        task.wait(0.4)
    end
end)
