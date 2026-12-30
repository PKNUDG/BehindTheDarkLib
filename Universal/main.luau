-- ========================================================
-- UNIVERSAL : BEHIND THE DARK PLAYER & ESP HUB
-- Fallback for unknown maps in loader.luau
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

if _G.BehindTheDark_UniversalInstance then
    pcall(function()
        _G.BehindTheDark_UniversalInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Window = nil,
}
_G.BehindTheDark_UniversalInstance = Controller

local function cleanup()
    Controller.Running = false
    if Controller.Window and Controller.Window.Gui then
        pcall(function() Controller.Window.Gui:Destroy() end)
    end
    if _G.BehindTheDark_UniversalInstance == Controller then
        _G.BehindTheDark_UniversalInstance = nil
    end
    pcall(function()
        local old = CoreGui:FindFirstChild("BehindTheDark_Universal")
        if old then old:Destroy() end
        if type(gethui) == "function" then
            local hui = gethui()
            if hui then
                local oldHui = hui:FindFirstChild("BehindTheDark_Universal")
                if oldHui then oldHui:Destroy() end
            end
        end
    end)
end
Controller.Cleanup = cleanup

if STATE and type(STATE.onCleanup) == "function" then
    STATE.onCleanup(cleanup)
end

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

local win = Library.CreateWindow({
    Title = "BEHIND THE DARK : UNIVERSAL",
    Name = "BehindTheDark_Universal",
    Size = UDim2.fromOffset(640, 350),
    OnUnload = cleanup,
})
Controller.Window = win

if type(win._ensureBaseTabs) == "function" then
    win:_ensureBaseTabs()
    win:SelectTab("Player")
end
