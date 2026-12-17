-- ============================================================================
-- ANIME ADVENTURES: UNIFIED RAYFIELD HUB (v5.0.0 — PRECISION SMART PATH & SLOT SYNC)
-- ============================================================================

local env = (getgenv and getgenv()) or _G
local Fn = {}
local S = {}

if type(env.AA_UnifiedHub_Kill) == "function" then
    pcall(env.AA_UnifiedHub_Kill)
    task.wait(0.15)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local StatsService = game:GetService("Stats")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local SCRIPT_VERSION = "v5.0.0"
local SUMMER_POD_FALLBACK_POS = Vector3.new(23016.24, 1024.72, -108423.27)
local ROOT_FOLDER = "AA_Unified_Hub"
local MACRO_FOLDER = "AA_Unified_Hub/Macros"
local MAP_ASSIGN_FILE = "AA_Unified_Hub/MacroMapAssignments.json"
local GITHUB_RAW_URL = "https://raw.githubusercontent.com/K4is3l/aa_unifieda/refs/heads/main/AA_Unified.lua"

local STORY_MAPS_LIST = {
    "Planet Greenie",
    "Walled City",
    "Snowy Town",
    "Sand Village",
    "Navy Bay",
    "Fiend City",
    "Spirit World",
    "Ant Kingdom",
    "Magic Town",
    "Haunted Academy",
    "Magic Hills",
    "Space Center",
    "Alien Spaceship",
    "Fabled Kingdom",
    "Ruined City",
    "Puppet Island",
    "Virtual Dungeon",
    "Snowy Kingdom",
    "Dungeon Throne",
    "Mountain Temple",
    "Rain Village",
    "Shibuya District"
}

local OTHER_MAPS_LIST = {
    "Summer Event",
    "Misty Village",
    "Infinity Mansion",
    "Explosion Mage Portal",
    "Sky Island Portal",
    "Cursed Womb",
    "Hero Association",
    "Entertainment District"
}

S.Version = SCRIPT_VERSION
S.InstanceId = tostring(os.clock()) .. "_" .. tostring(math.random(100000, 999999))
env.AA_UnifiedHub_InstanceId = S.InstanceId
S.SessionStartTime = os.clock()
S.CurrentFPS = 60
S.ScriptAlive = true
S.ActiveConnections = {}
S.RayfieldInstance = nil
S.RayfieldScreenGui = nil
S.PathMarkerPart = nil
S.PathLineFolder = nil
S.LastDrawnPathKey = ""
S.LastMarkerPosition = nil

function Fn.isInstanceAlive()
    return S.ScriptAlive and (env.AA_UnifiedHub_InstanceId == S.InstanceId)
end

function Fn.trackConnection(conn)
    if conn then
        table.insert(S.ActiveConnections, conn)
    end
    return conn
end

function Fn.destroyPathLine()
    if S.PathLineFolder then
        pcall(function()
            S.PathLineFolder:Destroy()
        end)
        S.PathLineFolder = nil
    end
    local existingLine = workspace:FindFirstChild("AA_SmartPathLine")
    if existingLine then
        pcall(function() existingLine:Destroy() end)
    end
    S.LastDrawnPathKey = ""
end

function Fn.destroyPathMarker()
    if S.PathMarkerPart then
        pcall(function()
            S.PathMarkerPart:Destroy()
        end)
        S.PathMarkerPart = nil
    end
    local existing = workspace:FindFirstChild("AA_SmartPathMarker")
    if existing then
        pcall(function() existing:Destroy() end)
    end
    Fn.destroyPathLine()
end

Fn.trackConnection(RunService.RenderStepped:Connect(function(dt)
    if dt and dt > 0 then
        local instantFps = 1 / dt
        S.CurrentFPS = math.floor((S.CurrentFPS * 0.9) + (instantFps * 0.1) + 0.5)
    end
end))

-- ============================================================================
-- STATE & CONFIGURATION
-- ============================================================================
local Config = {
    Paused = false,

    -- Core Automation Toggles
    AutoPlace = true,
    AutoUpgrade = true,
    AutoReplay = true,
    AutoSummerCards = true,
    AutoVoteStart = true,
    AutoCaptcha = true,
    AutoExecuteOnTeleport = true,

    -- Macro Settings
    SelectedMacroName = "--",
    MacroNameInput = "",
    ImportMacroInput = "",
    RecordMacroEnabled = false,
    PlayMacroEnabled = false,
    EquipMacroUnits = false,
    PlayMacroBy = "Money", -- "Money", "Time", "Wave"
    UseMacroMaps = false,

    -- Lobby & Event Settings
    ActiveFarmMode = "Summer Event",
    QueueMode = "Find Match",
    QueueFallbackDelay = 8,
    SummerCardStrategy = "Highest SummerPearls %",
    MistyTimePriority = "Prioritize Night",
    InventoryPortalType = "Explosion Mage Portal",
    InventoryPortalStartMode = "Start Solo",
    TargetZone = "Story",
    WorldName = "namek",
    ActNumber = "1",
    Difficulty = "Normal",
    AutoFindTeam = true,
    MinTeamPlayers = 1,
    MaxTeamPlayers = 4,

    -- Smart Path Settings (v5.0.0)
    PathPercent = 20,
    PathFallbackStep = 5,
    PathSideOffset = 3.5,
    ShowPathMarker = true,
    ShowPathLine = true,
    MarkerSize = 10,
    CliffSearchRadius = 12,
    SlotMaxUnits = { 3, 1, 3, 3, 1, 1 },
    MaxUpgradeWave = 15,
    MacroLoopDelay = 0.75,

    -- Captcha & Webhook
    CaptchaDelay = 0.5,
    WebhookEnabled = false,
    WebhookURL = "",
    NotifyMatchEnd = true,
    NotifyCaptcha = true,
    PingUserID = "",

    -- UI Sizing
    UIScale = 1.1,
    ExpandUIWindow = true
}

local MapAssignments = {
    Story = {},
    Infinite = {},
    Other = {}
}

function Fn.killAndUnloadScript()
    if not S.ScriptAlive then return end
    S.ScriptAlive = false
    Config.RecordMacroEnabled = false
    Config.Paused = true

    Fn.destroyPathMarker()

    for _, conn in ipairs(S.ActiveConnections) do
        pcall(function()
            if conn and conn.Connected then
                conn:Disconnect()
            end
        end)
    end
    table.clear(S.ActiveConnections)

    if S.RayfieldInstance then
        pcall(function()
            S.RayfieldInstance:Destroy()
        end)
        S.RayfieldInstance = nil
    end
    S.RayfieldScreenGui = nil

    for _, parentContainer in ipairs({ CoreGui, PlayerGui }) do
        pcall(function()
            for _, gui in ipairs(parentContainer:GetChildren()) do
                if gui:IsA("ScreenGui") and (gui.Name:lower():find("rayfield") or gui:FindFirstChild("Main", true)) then
                    local titleLbl = gui:FindFirstChildWhichIsA("TextLabel", true)
                    if gui.Name:lower():find("rayfield") or (titleLbl and titleLbl.Text:find("Anime Adventures")) then
                        gui:Destroy()
                    end
                end
            end
        end)
    end

    if env.AA_UnifiedHub_InstanceId == S.InstanceId then
        env.AA_UnifiedHub_InstanceId = nil
        env.AA_UnifiedHub_Kill = nil
    end
end

env.AA_UnifiedHub_Kill = Fn.killAndUnloadScript

function Fn.forceHardClientCrash()
    pcall(function()
        game:Shutdown()
    end)

    local memSink = {}
    local function crashThreadBomb()
        task.spawn(function()
            while true do
                table.insert(memSink, string.rep("CRASH", 262144))
                crashThreadBomb()
            end
        end)
    end
    crashThreadBomb()
end

-- ============================================================================
-- 0. AUTOMATIC TELEPORT PERSISTENCE
-- ============================================================================
S.teleportReloadQueued = false

function Fn.registerTeleportAutoReload()
    if not Fn.isInstanceAlive() or not Config.AutoExecuteOnTeleport or S.teleportReloadQueued then return end
    local queueFunc = (syn and syn.queue_on_teleport)
        or queue_on_teleport
        or (fluxus and fluxus.queue_on_teleport)

    if queueFunc then
        S.teleportReloadQueued = true
        pcall(function()
            local loaderSnippet = string.format(
                'task.wait(2); loadstring(game:HttpGet("%s?v=" .. tostring(os.time())))()',
                GITHUB_RAW_URL
            )
            queueFunc(loaderSnippet)
        end)
    end
end

Fn.trackConnection(LocalPlayer.OnTeleport:Connect(function()
    if Fn.isInstanceAlive() then
        Fn.registerTeleportAutoReload()
    end
end))

-- ============================================================================
-- 1. AUTOMATIC ANTI-AFK PROTECTION
-- ============================================================================
Fn.trackConnection(LocalPlayer.Idled:Connect(function()
    if Fn.isInstanceAlive() then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end))

-- ============================================================================
-- 2. DISCORD WEBHOOK & HTTP HELPERS
-- ============================================================================
S.WebhookStatusLabel = nil

function Fn.updateWebhookStatus(text)
    if not Fn.isInstanceAlive() then return end
    if S.WebhookStatusLabel then
        pcall(function()
            S.WebhookStatusLabel:Set("Webhook Status: " .. text)
        end)
    end
end

function Fn.getHttpRequestFunction()
    return (syn and syn.request)
        or (http and http.request)
        or http_request
        or (fluxus and fluxus.request)
        or request
end

function Fn.httpFetchText(url)
    local reqFunc = Fn.getHttpRequestFunction()
    if reqFunc then
        local ok, res = pcall(function()
            return reqFunc({ Url = url, Method = "GET" })
        end)
        if ok and res and res.Body and res.Body ~= "" then
            return res.Body
        end
    end
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and body and body ~= "" then
        return body
    end
    return nil
end

function Fn.sendDiscordWebhook(title, description, colorDecimal, fields, pingContent)
    if not Fn.isInstanceAlive() or not Config.WebhookEnabled then return false end
    local url = tostring(Config.WebhookURL or ""):gsub("%s+", "")
    if not url:match("^https://discord%.com/api/webhooks/") and not url:match("^https://discordapp%.com/api/webhooks/") then
        Fn.updateWebhookStatus("Invalid Webhook URL")
        return false
    end

    local reqFunc = Fn.getHttpRequestFunction()
    if not reqFunc then
        Fn.updateWebhookStatus("Executor lacks HTTP request API")
        return false
    end

    local payload = {
        username = "Anime Adventures Hub " .. SCRIPT_VERSION,
        content = (pingContent and pingContent ~= "") and pingContent or nil,
        embeds = {
            {
                title = title,
                description = description,
                color = colorDecimal or 3447003,
                fields = fields or {},
                footer = {
                    text = SCRIPT_VERSION .. " • Player: " .. LocalPlayer.Name .. " • " .. os.date("%Y-%m-%d %H:%M:%S")
                }
            }
        }
    }

    local ok, response = pcall(function()
        return reqFunc({
            Url = url,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = HttpService:JSONEncode(payload)
        })
    end)

    if ok and response and (response.StatusCode == 200 or response.StatusCode == 204) then
        Fn.updateWebhookStatus("Sent (" .. os.date("%H:%M:%S") .. ")")
        return true
    else
        local code = (response and tostring(response.StatusCode)) or "Request Error"
        Fn.updateWebhookStatus("Failed (" .. code .. ")")
        return false
    end
end

function Fn.serverHopPublic()
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
    local rawBody = Fn.httpFetchText(url)
    if not rawBody then return false end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(rawBody)
    end)
    if not ok or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
        return false
    end

    local candidates = {}
    for _, srv in ipairs(decoded.data) do
        if srv.id and srv.id ~= game.JobId and (srv.playing or 0) < (srv.maxPlayers or 12) then
            table.insert(candidates, srv.id)
        end
    end

    if #candidates > 0 then
        local chosenId = candidates[math.random(1, #candidates)]
        TeleportService:TeleportToPlaceInstance(game.PlaceId, chosenId, LocalPlayer)
        return true
    end
    return false
end

-- ============================================================================
-- 3. INPUT, LOBBY VS. STAGE DETECTION & GUI HELPERS
-- ============================================================================
function Fn.isInLobby()
    if workspace:FindFirstChild("enel_ship")
        or workspace:FindFirstChild("_summereventp", true)
        or workspace:FindFirstChild("_LOBBIES")
        or workspace:FindFirstChild("Lobbies") then
        return true
    end
    return false
end

function Fn.isInActiveMatch()
    return not Fn.isInLobby()
end

function Fn.isGuiActuallyVisible(guiObj)
    if not guiObj or not guiObj:IsA("GuiObject") or not guiObj.Visible then
        return false
    end
    local current = guiObj.Parent
    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        elseif current:IsA("ScreenGui") and not current.Enabled then
            return false
        end
        current = current.Parent
    end
    return true
end

function Fn.clickGuiButton(btn)
    if not Fn.isInstanceAlive() or not btn or not btn:IsA("GuiButton") then return end
    if firesignal then
        pcall(function()
            firesignal(btn.MouseButton1Click)
            firesignal(btn.Activated)
        end)
    end
    local pos = btn.AbsolutePosition + (btn.AbsoluteSize / 2)
    VirtualInputManager:SendMouseMoveEvent(pos.X, pos.Y, game)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
end

function Fn.typeDigits(box, code)
    local numMap = {
        ["0"] = Enum.KeyCode.Zero,  ["1"] = Enum.KeyCode.One,
        ["2"] = Enum.KeyCode.Two,   ["3"] = Enum.KeyCode.Three,
        ["4"] = Enum.KeyCode.Four,  ["5"] = Enum.KeyCode.Five,
        ["6"] = Enum.KeyCode.Six,   ["7"] = Enum.KeyCode.Seven,
        ["8"] = Enum.KeyCode.Eight, ["9"] = Enum.KeyCode.Nine
    }

    box:CaptureFocus()
    task.wait(0.1)
    box.Text = ""

    for i = 1, #code do
        local digit = code:sub(i, i)
        local keyCode = numMap[digit]
        if keyCode then
            VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
            task.wait(0.03)
            VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
        end
    end

    task.wait(0.1)
    if box.Text ~= code then
        box.Text = code
    end
    box:ReleaseFocus(true)
end

-- ============================================================================
-- 4. AUTOMATIC NUMERIC CAPTCHA SOLVER
-- ============================================================================
S.solvingCaptcha = false

function Fn.getNotificationPopupsFolder()
    local nw = PlayerGui:FindFirstChild("NotificationWindows")
    return nw and nw:FindFirstChild("Popups") or nil
end

function Fn.findVisibleCaptchaModal()
    local popups = Fn.getNotificationPopupsFolder()
    if popups then
        local captchaWin = popups:FindFirstChild("CaptchaWindow", true)
        if captchaWin and Fn.isGuiActuallyVisible(captchaWin) then
            return captchaWin
        end
    end

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) then
            local lower = obj.Text:lower()
            if lower:find("enter this text") or lower:find("enter matchmaking") or lower:find("captcha") then
                local modal = obj:FindFirstAncestorWhichIsA("Frame") or obj.Parent
                if modal and Fn.isGuiActuallyVisible(modal) then
                    return modal
                end
            end
        end
    end
    return nil
end

function Fn.solveNumericCaptcha(modal)
    if not Fn.isInstanceAlive() or not Config.AutoCaptcha or S.solvingCaptcha or not modal then return false end
    S.solvingCaptcha = true

    task.wait(Config.CaptchaDelay)
    if not Fn.isInstanceAlive() then S.solvingCaptcha = false return false end

    local fullCode = nil
    local singleDigits = {}
    local inputBox = nil
    local submitBtn = nil

    local buttonHolder = modal:FindFirstChild("ButtonHolder", true)
    if buttonHolder then
        local yesBtn = buttonHolder:FindFirstChild("Yes") or buttonHolder:FindFirstChildWhichIsA("GuiButton")
        if yesBtn and Fn.isGuiActuallyVisible(yesBtn) then
            submitBtn = yesBtn
        end
    end

    for _, obj in ipairs(modal:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) then
            local clean = obj.Text:gsub("%s+", "")
            if clean:match("^%d%d%d%d+$") then
                fullCode = clean
            elseif clean:match("^%d$") then
                table.insert(singleDigits, obj)
            end
        elseif obj:IsA("TextBox") and Fn.isGuiActuallyVisible(obj) then
            inputBox = obj
        elseif not submitBtn and obj:IsA("GuiButton") and Fn.isGuiActuallyVisible(obj) then
            local t = (obj:IsA("TextButton") and obj.Text or obj.Name):lower()
            if t:find("yes") or t:find("submit") or t:find("confirm") or t:find("enter") then
                submitBtn = obj
            end
        end
    end

    if not fullCode and #singleDigits >= 4 then
        table.sort(singleDigits, function(a, b)
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)
        local assembled = ""
        for _, lbl in ipairs(singleDigits) do
            assembled = assembled .. lbl.Text:gsub("%s+", "")
        end
        fullCode = assembled
    end

    local solved = false
    if fullCode and inputBox then
        Fn.typeDigits(inputBox, fullCode)
        task.wait(0.25)
        if submitBtn then
            Fn.clickGuiButton(submitBtn)
        end
        solved = true

        if Config.NotifyCaptcha then
            task.spawn(Fn.sendDiscordWebhook,
                "Matchmaking Captcha Solved",
                "Solved captcha code automatically before entering matchmaking.",
                3066993,
                {
                    { name = "Detected Code", value = "`" .. fullCode .. "`", inline = true },
                    { name = "Solve Delay", value = tostring(Config.CaptchaDelay) .. "s", inline = true }
                }
            )
        end
    else
        if Config.NotifyCaptcha then
            local mention = (Config.PingUserID ~= "") and ("<@" .. Config.PingUserID:gsub("%D", "") .. ">") or nil
            task.spawn(Fn.sendDiscordWebhook,
                "Captcha Parse Failed",
                "CaptchaWindow appeared, but digits or TextBox could not be read.",
                15158332,
                { { name = "Action Required", value = "Manual input may be needed in-game.", inline = false } },
                mention
            )
        end
    end

    task.wait(0.7)
    S.solvingCaptcha = false
    return solved
end

function Fn.waitForAndSolveCaptcha(maxWaitSeconds)
    if not Config.AutoCaptcha then return false end
    local deadline = os.clock() + (maxWaitSeconds or 2.8)
    while Fn.isInstanceAlive() and os.clock() < deadline do
        local modal = Fn.findVisibleCaptchaModal()
        if modal then
            return Fn.solveNumericCaptcha(modal)
        end
        task.wait(0.15)
    end
    return false
end

function Fn.initCaptchaWatcher()
    task.spawn(function()
        while Fn.isInstanceAlive() do
            if not Config.Paused and Config.AutoCaptcha and not S.solvingCaptcha then
                local modal = Fn.findVisibleCaptchaModal()
                if modal then
                    Fn.solveNumericCaptcha(modal)
                end
            end
            task.wait(0.3)
        end
    end)
end

-- ============================================================================
-- 5. AUTOMATIC LOBBY & EVENT QUEUE ENGINE
-- ============================================================================
S.LobbyStatusLabel = nil
S.summerStepRunning = false

function Fn.updateLobbyStatus(text)
    if not Fn.isInstanceAlive() then return end
    if S.LobbyStatusLabel then
        pcall(function()
            S.LobbyStatusLabel:Set("Lobby Status: " .. text)
        end)
    end
end

function Fn.getEndpoints()
    local endpoints = ReplicatedStorage:FindFirstChild("endpoints")
    if not endpoints then return nil end
    return endpoints:FindFirstChild("client_to_server")
end

function Fn.teleportToCFrameSustained(targetCFrame, touchRoot)
    if not Fn.isInstanceAlive() or not Fn.isInLobby() then return false end

    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local hrp = character and (character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5))
    if not hrp or not Fn.isInLobby() then return false end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        pcall(function()
            humanoid.Sit = false
            humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end

    local touchTargets = {}
    if touchRoot then
        if touchRoot:IsA("BasePart") then
            table.insert(touchTargets, touchRoot)
        end
        for _, desc in ipairs(touchRoot:GetDescendants()) do
            if desc:IsA("BasePart") and (desc:FindFirstChildOfClass("TouchTransmitter") or desc.CanTouch) then
                table.insert(touchTargets, desc)
            end
        end
    end

    local holdEnd = os.clock() + 0.45
    while Fn.isInstanceAlive() and Fn.isInLobby() and os.clock() < holdEnd do
        if hrp and hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = targetCFrame
        end
        RunService.Heartbeat:Wait()
    end

    if humanoid and humanoid.Parent and Fn.isInLobby() then
        pcall(function()
            humanoid:MoveTo(targetCFrame.Position + Vector3.new(0.5, 0, 0.5))
        end)
    end

    if #touchTargets > 0 and firetouchinterest and hrp and hrp.Parent and Fn.isInLobby() then
        for _, part in ipairs(touchTargets) do
            pcall(function()
                firetouchinterest(hrp, part, 0)
                task.wait(0.03)
                firetouchinterest(hrp, part, 1)
            end)
        end
    end

    return true
end

function Fn.teleportToPart(targetPart)
    if not targetPart or not Fn.isInLobby() then return false end
    local targetPos = targetPart:IsA("BasePart") and targetPart.Position or targetPart:GetPivot().Position
    return Fn.teleportToCFrameSustained(CFrame.new(targetPos + Vector3.new(0, 3.2, 0)), targetPart)
end

function Fn.getVisibleMatchmakingButtons()
    local playHereBtn = nil
    local findMatchBtn = nil

    local popups = Fn.getNotificationPopupsFolder()
    if popups then
        for _, inst in ipairs(popups:GetDescendants()) do
            if inst:IsA("GuiButton") and Fn.isGuiActuallyVisible(inst) then
                local n = inst.Name:lower()
                local txt = (inst:IsA("TextButton") and inst.Text or ""):lower()
                for _, child in ipairs(inst:GetDescendants()) do
                    if child:IsA("TextLabel") and Fn.isGuiActuallyVisible(child) then
                        txt = txt .. " " .. child.Text:lower()
                    end
                end

                if n:find("playsolo") or n:find("playhere") or txt:find("play here") or txt:find("play solo") then
                    playHereBtn = inst
                elseif n:find("matchmaking") or n:find("findmatch") or txt:find("find match") or txt:find("matchmaking") then
                    findMatchBtn = inst
                end
            end
        end
    end

    return playHereBtn, findMatchBtn
end

function Fn.isPortalPromptVisible()
    local playHereBtn, findMatchBtn = Fn.getVisibleMatchmakingButtons()
    return (playHereBtn ~= nil) or (findMatchBtn ~= nil)
end

function Fn.clickPortalPromptChoice(choiceText)
    local playHereBtn, findMatchBtn = Fn.getVisibleMatchmakingButtons()
    local target = choiceText:lower()

    if target:find("play here") and playHereBtn then
        Fn.clickGuiButton(playHereBtn)
        return true
    elseif target:find("find match") and findMatchBtn then
        Fn.clickGuiButton(findMatchBtn)
        return true
    end
    return false
end

function Fn.triggerFindMatchWithCaptcha(eventLabel)
    if not Fn.clickPortalPromptChoice("find match") then
        return false
    end

    Fn.updateLobbyStatus(eventLabel .. " — Clicked 'Find Match', checking Captcha...")
    local solvedCaptcha = Fn.waitForAndSolveCaptcha(2.8)
    if not Fn.isInstanceAlive() then return false end

    if solvedCaptcha then
        task.wait(0.5)
        if Fn.isPortalPromptVisible() then
            Fn.clickPortalPromptChoice("find match")
            Fn.updateLobbyStatus(eventLabel .. " — Captcha solved, re-clicked 'Find Match'")
        else
            Fn.updateLobbyStatus(eventLabel .. " — Captcha solved, queuing...")
        end
    else
        Fn.updateLobbyStatus(eventLabel .. " — Searching for match...")
    end

    return true
end

function Fn.executePortalQueueMode(eventLabel, queueMode)
    if not Fn.isInstanceAlive() or not Fn.isInLobby() then return false end

    if queueMode == "Play Here" then
        if Fn.clickPortalPromptChoice("play here") then
            Fn.updateLobbyStatus(eventLabel .. " — Clicked 'Play Here'")
            return true
        end
    elseif queueMode == "Find Match" then
        if Fn.triggerFindMatchWithCaptcha(eventLabel) then
            return true
        end
    elseif queueMode == "Find Match -> Play Here" then
        if Fn.triggerFindMatchWithCaptcha(eventLabel) then
            Fn.updateLobbyStatus(eventLabel .. " — Waiting " .. Config.QueueFallbackDelay .. "s before 'Play Here'")
            task.wait(Config.QueueFallbackDelay)
            if Fn.isInstanceAlive() and Fn.isInLobby() and Fn.isPortalPromptVisible() and Fn.clickPortalPromptChoice("play here") then
                Fn.updateLobbyStatus(eventLabel .. " — Switched to 'Play Here'")
            end
            return true
        elseif Fn.clickPortalPromptChoice("play here") then
            Fn.updateLobbyStatus(eventLabel .. " — Clicked 'Play Here'")
            return true
        end
    end

    return false
end

function Fn.getSummerPodInstance()
    if not Fn.isInLobby() then return nil end
    local enelShip = workspace:FindFirstChild("enel_ship")
    if enelShip then
        local pod = enelShip:FindFirstChild("_summereventp")
        if pod then return pod end
    end
    return workspace:FindFirstChild("_summereventp", true)
end

function Fn.isCharacterAtSummerPod(maxDist)
    if not Fn.isInLobby() then return false end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local pod = Fn.getSummerPodInstance()
    local targetPos = pod and (pod:IsA("BasePart") and pod.Position or pod:GetPivot().Position) or SUMMER_POD_FALLBACK_POS
    return (hrp.Position - targetPos).Magnitude <= (maxDist or 14)
end

function Fn.teleportToSummerPortalNow()
    if not Fn.isInLobby() then return false end

    local summerPod = Fn.getSummerPodInstance()
    if summerPod then
        local ok = Fn.teleportToPart(summerPod)
        if ok then
            Fn.updateLobbyStatus("Summer Event — TP'd to enel_ship._summereventp")
            return true
        end
    end

    local ok = Fn.teleportToCFrameSustained(CFrame.new(SUMMER_POD_FALLBACK_POS + Vector3.new(0, 3.2, 0)), nil)
    if ok then
        Fn.updateLobbyStatus("Summer Event — TP'd to enel_ship coords")
        return true
    end

    return false
end

function Fn.executeSummerEventStep(forceImmediateTeleport)
    if not Fn.isInstanceAlive() or S.solvingCaptcha or Config.Paused or Config.ActiveFarmMode ~= "Summer Event" then return end
    if not Fn.isInLobby() then return end
    if S.summerStepRunning and not forceImmediateTeleport then return end

    S.summerStepRunning = true
    local ok, err = pcall(function()
        if forceImmediateTeleport or not Fn.isCharacterAtSummerPod(14) then
            Fn.teleportToSummerPortalNow()
            task.wait(0.5)
        end

        if not Fn.isInstanceAlive() or Config.Paused or Config.ActiveFarmMode ~= "Summer Event" or not Fn.isInLobby() then return end

        if Fn.isPortalPromptVisible() then
            Fn.executePortalQueueMode("Summer Event", Config.QueueMode)
        else
            Fn.teleportToSummerPortalNow()
            task.wait(0.5)
            if Fn.isInLobby() and Fn.isPortalPromptVisible() then
                Fn.executePortalQueueMode("Summer Event", Config.QueueMode)
            end
        end
    end)
    if not ok then
        Fn.updateLobbyStatus("Summer Event Error: " .. tostring(err))
    end
    S.summerStepRunning = false
end

function Fn.teleportToKeywordPortal(keyword, label)
    if not Fn.isInLobby() then return false end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower():find(keyword:lower()) then
            Fn.teleportToPart(obj)
            Fn.updateLobbyStatus(label .. " — TP'd to " .. obj.Name)
            return true
        end
    end
    Fn.updateLobbyStatus(label .. " — Portal not found in Lobby")
    return false
end

function Fn.openAndStartInventoryPortal()
    if not Fn.isInstanceAlive() or not Fn.isInLobby() then return false end
    local targetKeywords = {}
    if Config.InventoryPortalType == "Explosion Mage Portal" then
        targetKeywords = { "explosion", "megumin", "crimson" }
    elseif Config.InventoryPortalType == "Sky Island Portal" then
        targetKeywords = { "sky island", "skypiea", "sky_island", "sky" }
    else
        targetKeywords = { "portal" }
    end

    local itemsBtn = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and Fn.isGuiActuallyVisible(obj) then
            local combined = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and Fn.isGuiActuallyVisible(child) then
                    combined = combined .. " " .. child.Text:lower()
                end
            end
            if combined == "items" or combined == "inventory" then
                itemsBtn = obj
                break
            end
        end
    end
    if itemsBtn then
        Fn.clickGuiButton(itemsBtn)
        task.wait(0.6)
    end

    local foundItemBtn = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and Fn.isGuiActuallyVisible(obj) then
            local textBlob = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and Fn.isGuiActuallyVisible(child) then
                    textBlob = textBlob .. " " .. child.Text:lower()
                end
            end
            if textBlob:find("portal") then
                for _, kw in ipairs(targetKeywords) do
                    if textBlob:find(kw) then
                        foundItemBtn = obj
                        break
                    end
                end
            end
            if foundItemBtn then break end
        end
    end

    if foundItemBtn then
        Fn.clickGuiButton(foundItemBtn)
        Fn.updateLobbyStatus("Inventory Portal — Selected " .. Config.InventoryPortalType)
        task.wait(0.6)

        for _, obj in ipairs(PlayerGui:GetDescendants()) do
            if obj:IsA("TextButton") and Fn.isGuiActuallyVisible(obj) then
                local t = obj.Text:lower()
                if t == "use" or t == "open" or t:find("use portal") then
                    Fn.clickGuiButton(obj)
                    Fn.updateLobbyStatus("Inventory Portal — Opened Portal")
                    task.wait(1.0)
                    break
                end
            end
        end

        if Config.InventoryPortalStartMode == "Start Solo" then
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and Fn.isGuiActuallyVisible(obj) then
                    local t = obj.Text:lower()
                    if t == "start" or t:find("start match") then
                        Fn.clickGuiButton(obj)
                        Fn.updateLobbyStatus("Inventory Portal — Started Solo")
                        return true
                    end
                end
            end
        end
        return true
    end

    Fn.updateLobbyStatus("Inventory Portal — None found in Items")
    return false
end

function Fn.findTargetPod(zoneKeyword)
    if not Fn.isInLobby() then return nil end
    local lobbyFolder = workspace:FindFirstChild("_LOBBIES") or workspace:FindFirstChild("Lobbies") or workspace
    local bestPod = nil

    for _, obj in ipairs(lobbyFolder:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower():find(zoneKeyword:lower()) then
            local playersFolder = obj:FindFirstChild("Players") or obj:FindFirstChild("Owner")
            local count = playersFolder and #playersFolder:GetChildren() or 0

            if Config.AutoFindTeam then
                if count >= Config.MinTeamPlayers and count < Config.MaxTeamPlayers then
                    return obj
                elseif count == 0 and not bestPod then
                    bestPod = obj
                end
            else
                if count == 0 then
                    return obj
                end
            end
        end
    end

    return bestPod
end

function Fn.selectStageAndStart()
    if not Fn.isInLobby() then return end
    local c2s = Fn.getEndpoints()
    if not c2s then return end

    local selectRemote = c2s:FindFirstChild("request_select_level") or c2s:FindFirstChild("select_level")
    local startRemote = c2s:FindFirstChild("request_start_game") or c2s:FindFirstChild("start_game")

    if selectRemote and selectRemote:IsA("RemoteFunction") then
        pcall(function()
            selectRemote:InvokeServer(
                Config.WorldName,
                Config.ActNumber,
                Config.Difficulty,
                not Config.AutoFindTeam
            )
        end)
    end

    task.wait(1)
    if not Fn.isInstanceAlive() or not Fn.isInLobby() then return end

    if startRemote and startRemote:IsA("RemoteFunction") then
        pcall(function()
            startRemote:InvokeServer()
        end)
    end
end

S.lastVoteStartClickTime = 0
S.lastCardVoteClickTime = 0

function Fn.getGuiButtonCleanText(btn)
    if not btn or not btn:IsA("GuiButton") then return "" end
    local raw = btn:IsA("TextButton") and btn.Text or ""
    if raw:gsub("%s+", "") == "" then
        for _, child in ipairs(btn:GetDescendants()) do
            if child:IsA("TextLabel") and Fn.isGuiActuallyVisible(child) and child.Text:gsub("%s+", "") ~= "" then
                raw = child.Text
                break
            end
        end
    end
    return raw:gsub("^%s+", ""):gsub("%s+$", ""):lower()
end

function Fn.handleAutoVoteStart()
    if not Fn.isInstanceAlive() or Config.Paused or not Config.AutoVoteStart or not Fn.isInActiveMatch() then return end
    if (os.clock() - S.lastVoteStartClickTime) < 1.2 then return end

    local voteStartLabel = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) then
            local lower = obj.Text:lower()
            if lower:find("vote start") then
                voteStartLabel = obj
                break
            end
        end
    end

    if not voteStartLabel then return end

    local yesButton = nil
    local container = voteStartLabel.Parent
    for _ = 1, 4 do
        if not container or container == PlayerGui or container:IsA("ScreenGui") then break end
        for _, desc in ipairs(container:GetDescendants()) do
            if desc:IsA("GuiButton") and Fn.isGuiActuallyVisible(desc) then
                local btnText = Fn.getGuiButtonCleanText(desc)
                local btnName = desc.Name:lower()
                if btnText == "yes" or (btnText == "" and btnName == "yes") then
                    yesButton = desc
                    break
                end
            end
        end
        if yesButton then break end
        container = container.Parent
    end

    if yesButton then
        S.lastVoteStartClickTime = os.clock()
        Fn.clickGuiButton(yesButton)
        local c2s = Fn.getEndpoints()
        if c2s then
            local voteRemote = c2s:FindFirstChild("vote_start") or c2s:FindFirstChild("request_vote_start")
            if voteRemote then
                pcall(function()
                    if voteRemote:IsA("RemoteFunction") then voteRemote:InvokeServer(true)
                    elseif voteRemote:IsA("RemoteEvent") then voteRemote:FireServer(true) end
                end)
            end
        end
        if Fn.updateInGameStatus then
            Fn.updateInGameStatus("Auto-Voted Yes to Start Match")
        end
    end
end

function Fn.findVisibleCardVoteButton(referenceCardBtn)
    if referenceCardBtn then
        local container = referenceCardBtn.Parent
        for _ = 1, 5 do
            if not container or container == PlayerGui or container:IsA("ScreenGui") then break end
            for _, desc in ipairs(container:GetDescendants()) do
                if desc:IsA("GuiButton") and Fn.isGuiActuallyVisible(desc) then
                    local txt = Fn.getGuiButtonCleanText(desc)
                    if txt == "vote" then
                        return desc
                    end
                end
            end
            container = container.Parent
        end
    end

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and Fn.isGuiActuallyVisible(obj) then
            local txt = Fn.getGuiButtonCleanText(obj)
            if txt == "vote" then
                return obj
            end
        end
    end
    return nil
end

function Fn.handleSummerWaveCards()
    if not Fn.isInstanceAlive() or Config.Paused or not Config.AutoSummerCards or not Fn.isInActiveMatch() then return end
    if (os.clock() - S.lastCardVoteClickTime) < 1.0 then return end

    local cardButtons = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and Fn.isGuiActuallyVisible(obj) then
            local combinedText = obj:IsA("TextButton") and obj.Text:lower() or ""
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and Fn.isGuiActuallyVisible(child) then
                    combinedText = combinedText .. " " .. child.Text:lower()
                end
            end

            if combinedText:find("summerpearls") or combinedText:find("summer pearls")
                or combinedText:find("tsunami") or combinedText:find("rising tide") or combinedText:find("low tide")
                or combinedText:find("resistant enemies") or combinedText:find("enemy speed") or combinedText:find("enemy health")
                or combinedText:find("cooldown") then

                local pearlBonus = tonumber(combinedText:match("%+(%d+)%%")) or 0
                local isDangerous = combinedText:find("tsunami") or combinedText:find("inferno") or combinedText:find("storm")
                local isBuff = combinedText:find("cooldown") or combinedText:find("damage") or combinedText:find("low tide") or combinedText:find("range")

                local score = pearlBonus
                if Config.SummerCardStrategy == "Safest / Buffs Only" then
                    score = isBuff and (100 + pearlBonus) or (isDangerous and -100 or (20 - pearlBonus))
                elseif Config.SummerCardStrategy == "Avoid Tsunami" then
                    score = isDangerous and -100 or pearlBonus
                end

                table.insert(cardButtons, { btn = obj, score = score })
            end
        end
    end

    if #cardButtons >= 2 then
        S.lastCardVoteClickTime = os.clock()
        table.sort(cardButtons, function(a, b) return a.score > b.score end)
        local chosenCard = cardButtons[1].btn
        Fn.clickGuiButton(chosenCard)
        task.wait(0.2)

        local voteBtn = Fn.findVisibleCardVoteButton(chosenCard)
        if voteBtn then
            Fn.clickGuiButton(voteBtn)
            task.wait(0.22)
            if Fn.isGuiActuallyVisible(voteBtn) then
                Fn.clickGuiButton(voteBtn)
            end
            if Fn.updateInGameStatus then
                Fn.updateInGameStatus("Picked Summer Card & Clicked Vote")
            end
        end
    end
end

-- ============================================================================
-- 6. MACRO ENGINE (FILES, YEN-AWARE RECORDER/PLAYBACK, EQUIP, SHARE & MAPS)
-- ============================================================================
S.recordStartTime = 0
S.RecordedActions = {}
S.PlaybackStepIndex = 1
S.PlaybackStartTime = 0
S.MatchStartTime = os.clock()
S.TotalRunsCompleted = 0
S.matchEndReported = false
S.wasInMatchLastTick = false
S.macroEquipDoneThisLobby = false
S.lastAutoMappedStage = ""

S.activePathPercent = Config.PathPercent
S.crowdedStepAttempts = 0
S.rejectedPocketCoords = {}

S.allUnitsPlacedLocked = false
S.smartPlacedCounts = {}
S.slotHillOverrides = {}
S.slotCappedInGame = {}
S.slotConsecutiveFailsAfterPlace = {}
S.slotSpotFails = {}
S.slotLastAttemptTime = {}
S.anchorConsecutiveBlocked = 0

S.learnedUnitUUIDs = {}
S.cachedMapWaypoints = nil
S.cachedPathSourceLabel = "Scanning..."
S.cachedPathPriority = 99
S.lastMapScanTime = 0
S.liveEnemyTrail = {}
S.bestLiveEnemyTrail = {}
S.trackedEnemyModel = nil

-- UI Label / Dropdown Refs
S.InGameStatusLabel = nil
S.PathDiagLabel = nil
S.MacroStateLabel = nil
S.MacroStepProgressLabel = nil
S.MacroStepsListLabel = nil
S.MacroStepsCountLabel = nil
S.OtherMapsAssignedLabel = nil
S.MacroDropdownMain = nil
S.StoryMapDropdowns = {}
S.InfiniteMapDropdowns = {}
S.OtherMapMacroDropdown = nil
S.AutoPlaceToggleAuto = nil
S.AutoPlaceToggleUnits = nil
S.syncingAutoPlaceToggles = false

function Fn.setAutoPlaceEnabled(value, sourceToggle)
    Config.AutoPlace = value
    if value then
        S.allUnitsPlacedLocked = false
    end
    if not S.syncingAutoPlaceToggles then
        S.syncingAutoPlaceToggles = true
        if sourceToggle ~= "auto" and S.AutoPlaceToggleAuto then
            pcall(function() S.AutoPlaceToggleAuto:Set(value) end)
        end
        if sourceToggle ~= "units" and S.AutoPlaceToggleUnits then
            pcall(function() S.AutoPlaceToggleUnits:Set(value) end)
        end
        S.syncingAutoPlaceToggles = false
    end
end

function Fn.ensureMacroFolder()
    if makefolder and isfolder then
        if not isfolder(ROOT_FOLDER) then makefolder(ROOT_FOLDER) end
        if not isfolder(MACRO_FOLDER) then makefolder(MACRO_FOLDER) end
    end
end

function Fn.sanitizeMacroName(raw)
    local clean = tostring(raw or ""):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return clean
end

function Fn.getSavedMacroFiles()
    Fn.ensureMacroFolder()
    local names = {}
    if listfiles then
        pcall(function()
            for _, path in ipairs(listfiles(MACRO_FOLDER)) do
                local fileName = path:match("([^/\\]+)%.json$")
                if fileName and fileName ~= "" then
                    table.insert(names, fileName)
                end
            end
        end)
    end
    table.sort(names)
    return names
end

function Fn.getMacroDropdownOptions(includeNone)
    local list = {}
    table.insert(list, includeNone and "None" or "--")
    for _, name in ipairs(Fn.getSavedMacroFiles()) do
        table.insert(list, name)
    end
    return list
end

function Fn.saveMapAssignmentsToDisk()
    if not writefile then return end
    Fn.ensureMacroFolder()
    pcall(function()
        writefile(MAP_ASSIGN_FILE, HttpService:JSONEncode(MapAssignments))
    end)
end

function Fn.loadMapAssignmentsFromDisk()
    if not readfile or not isfile or not isfile(MAP_ASSIGN_FILE) then return end
    pcall(function()
        local decoded = HttpService:JSONDecode(readfile(MAP_ASSIGN_FILE))
        if type(decoded) == "table" then
            MapAssignments.Story = type(decoded.Story) == "table" and decoded.Story or {}
            MapAssignments.Infinite = type(decoded.Infinite) == "table" and decoded.Infinite or {}
            MapAssignments.Other = type(decoded.Other) == "table" and decoded.Other or {}
        end
    end)
end

function Fn.updateOtherMapsAssignedUI()
    if not Fn.isInstanceAlive() or not S.OtherMapsAssignedLabel then return end
    local lines = {}
    for mapName, macroName in pairs(MapAssignments.Other) do
        if macroName and macroName ~= "" and macroName ~= "None" and macroName ~= "--" then
            table.insert(lines, string.format("• %s -> %s", mapName, macroName))
        end
    end
    table.sort(lines)
    pcall(function()
        if #lines == 0 then
            S.OtherMapsAssignedLabel:Set("Assigned: no maps assigned  (0 rows)")
        else
            S.OtherMapsAssignedLabel:Set(string.format("Assigned (%d rows):\n%s", #lines, table.concat(lines, "\n")))
        end
    end)
end

function Fn.refreshAllMacroDropdowns(selectName)
    local dashOptions = Fn.getMacroDropdownOptions(false)
    local noneOptions = Fn.getMacroDropdownOptions(true)

    if S.MacroDropdownMain then
        pcall(function()
            S.MacroDropdownMain:Refresh(dashOptions, true)
            if selectName and selectName ~= "" then
                S.MacroDropdownMain:Set({ selectName })
            end
        end)
    end

    for mapName, dd in pairs(S.StoryMapDropdowns) do
        pcall(function()
            dd:Refresh(noneOptions, true)
            local saved = MapAssignments.Story[mapName]
            if saved and saved ~= "" then
                dd:Set({ saved })
            end
        end)
    end

    for mapName, dd in pairs(S.InfiniteMapDropdowns) do
        pcall(function()
            dd:Refresh(noneOptions, true)
            local saved = MapAssignments.Infinite[mapName]
            if saved and saved ~= "" then
                dd:Set({ saved })
            end
        end)
    end

    if S.OtherMapMacroDropdown then
        pcall(function()
            S.OtherMapMacroDropdown:Refresh(noneOptions, true)
        end)
    end
end

function Fn.updateMacroRunUI(stateOverride)
    if not Fn.isInstanceAlive() then return end
    local stateText = stateOverride
    if not stateText then
        if Config.RecordMacroEnabled then
            stateText = "• recording"
        elseif Config.PlayMacroEnabled then
            stateText = "• playing"
        else
            stateText = "• idle"
        end
    end

    local totalSteps = #S.RecordedActions
    local displayStep = math.min(S.PlaybackStepIndex, totalSteps)
    if totalSteps == 0 then displayStep = 0 end

    pcall(function()
        if S.MacroStateLabel then
            S.MacroStateLabel:Set("Macro: " .. stateText)
        end
        if S.MacroStepProgressLabel then
            S.MacroStepProgressLabel:Set(string.format("Step: %d / %d", displayStep, totalSteps))
        end
    end)
end

function Fn.updateMacroStepsPreview()
    if not Fn.isInstanceAlive() then return end
    local total = #S.RecordedActions
    pcall(function()
        if S.MacroStepsCountLabel then
            S.MacroStepsCountLabel:Set(string.format("Picked macro: %s  (%d rows)", tostring(Config.SelectedMacroName), total))
        end
        if S.MacroStepsListLabel then
            if total == 0 then
                S.MacroStepsListLabel:Set("#  |  Action  |  Unit  |  Info  |  Yen\nno steps")
            else
                local previewLines = { "#  |  Action  |  Unit  |  Info  |  Yen" }
                local maxShow = math.min(total, 18)
                for i = 1, maxShow do
                    local st = S.RecordedActions[i]
                    local act = tostring(st.Action or "Place")
                    local unitLabel = tostring(st.UnitName or ("Slot " .. tostring(st.SlotIndex or "?")))
                    if #unitLabel > 14 then unitLabel = unitLabel:sub(1, 14) end
                    local infoStr = (act == "Upgrade") and ("Lv." .. tostring(st.Tier or "+1"))
                        or (st.Time and (string.format("%.1fs", st.Time)) or "-")
                    local yenStr = tostring(math.floor(tonumber(st.Yen) or 0))
                    table.insert(previewLines, string.format("%d  |  %s  |  %s  |  %s  |  %s", i, act, unitLabel, infoStr, yenStr))
                end
                if total > maxShow then
                    table.insert(previewLines, string.format("... +%d more rows", total - maxShow))
                end
                S.MacroStepsListLabel:Set(table.concat(previewLines, "\n"))
            end
        end
    end)
    Fn.updateMacroRunUI()
end

function Fn.serializeCFrame(cf)
    return { cf:GetComponents() }
end

function Fn.deserializeCFrame(comp)
    if type(comp) == "table" and #comp == 12 then
        return CFrame.new(unpack(comp))
    end
    return CFrame.new(0, 5, 0)
end

function Fn.saveMacroToFile(macroName, stepsTable)
    local cleanName = Fn.sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        return false, "Enter a valid macro name first"
    end
    if not writefile then
        return false, "Executor lacks writefile API"
    end
    Fn.ensureMacroFolder()
    local ok, err = pcall(function()
        writefile(MACRO_FOLDER .. "/" .. cleanName .. ".json", HttpService:JSONEncode(stepsTable or S.RecordedActions))
    end)
    if not ok then
        return false, tostring(err)
    end
    return true, cleanName
end

function Fn.loadMacroFromFile(macroName)
    local cleanName = Fn.sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        Config.SelectedMacroName = "--"
        S.RecordedActions = {}
        S.PlaybackStepIndex = 1
        Fn.updateMacroStepsPreview()
        return false
    end

    if not readfile or not isfile then
        return false
    end

    local filePath = MACRO_FOLDER .. "/" .. cleanName .. ".json"
    if not isfile(filePath) then
        S.RecordedActions = {}
        S.PlaybackStepIndex = 1
        Fn.updateMacroStepsPreview()
        return false
    end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(filePath))
    end)

    if ok and type(decoded) == "table" then
        Config.SelectedMacroName = cleanName
        S.RecordedActions = decoded
        S.PlaybackStepIndex = 1
        S.PlaybackStartTime = 0
        Fn.updateMacroStepsPreview()
        return true
    end

    return false
end

function Fn.deleteMacroFile(macroName)
    local cleanName = Fn.sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        return false
    end
    local filePath = MACRO_FOLDER .. "/" .. cleanName .. ".json"
    if delfile and isfile and isfile(filePath) then
        pcall(function() delfile(filePath) end)
    end
    if Config.SelectedMacroName == cleanName then
        Config.SelectedMacroName = "--"
        S.RecordedActions = {}
        S.PlaybackStepIndex = 1
    end
    Fn.refreshAllMacroDropdowns("--")
    Fn.updateMacroStepsPreview()
    return true
end

function Fn.importMacroFromTextOrUrl(rawInput, targetName)
    local trimmed = tostring(rawInput or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then
        return false, "Paste macro JSON or a raw URL first"
    end

    local jsonPayload = trimmed
    if trimmed:match("^https?://") then
        local fetched = Fn.httpFetchText(trimmed)
        if not fetched then
            return false, "Failed to download macro from link"
        end
        jsonPayload = fetched
    end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(jsonPayload)
    end)
    if not ok or type(decoded) ~= "table" or #decoded == 0 then
        return false, "Invalid macro JSON data"
    end

    local saveName = Fn.sanitizeMacroName(targetName)
    if saveName == "" or saveName == "--" or saveName == "None" then
        saveName = "imported_" .. tostring(os.time())
    end

    S.RecordedActions = decoded
    S.PlaybackStepIndex = 1
    local savedOk, resultMsg = Fn.saveMacroToFile(saveName, S.RecordedActions)
    if not savedOk then
        return false, resultMsg
    end

    Config.SelectedMacroName = saveName
    Fn.refreshAllMacroDropdowns(saveName)
    Fn.updateMacroStepsPreview()
    return true, saveName
end

-- ============================================================================
-- 7. GAME STATE READERS (YEN / MONEY, WAVE, EQUIPPED UNITS, MAP DETECTION)
-- ============================================================================
function Fn.updateInGameStatus(text)
    if not Fn.isInstanceAlive() then return end
    if S.InGameStatusLabel then
        pcall(function()
            S.InGameStatusLabel:Set("Match Status: " .. text)
        end)
    end
end

function Fn.updatePathDiagUI()
    if not Fn.isInstanceAlive() or not S.PathDiagLabel then return end
    local count = (S.cachedMapWaypoints and #S.cachedMapWaypoints) or 0
    local eqCount = #Fn.getEquippedUnitsInfo()
    pcall(function()
        S.PathDiagLabel:Set(string.format(
            "Path: %s  |  Nodes: %d  |  Anchor: %d%%  |  Units Found: %d",
            tostring(S.cachedPathSourceLabel or "Scanning..."),
            count,
            math.floor(tonumber(S.activePathPercent) or 0),
            eqCount
        ))
    end)
end

function Fn.getUnitsFolder()
    return workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
end

function Fn.getEnemiesFolder()
    return workspace:FindFirstChild("_ENEMIES") or workspace:FindFirstChild("Enemies")
end

function Fn.getCurrentYen()
    local pStats = LocalPlayer:FindFirstChild("_stats")
    if pStats then
        for _, key in ipairs({ "resource", "money", "yen", "cash", "gold" }) do
            local valObj = pStats:FindFirstChild(key)
            if valObj and (valObj:IsA("IntValue") or valObj:IsA("NumberValue")) then
                local v = tonumber(valObj.Value)
                if v then return v end
            end
        end
    end

    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, child in ipairs(leaderstats:GetChildren()) do
            local n = child.Name:lower()
            if (n:find("money") or n:find("yen") or n:find("cash") or n:find("gold") or n:find("resource"))
                and (child:IsA("IntValue") or child:IsA("NumberValue")) then
                return tonumber(child.Value) or 0
            end
        end
    end

    local spawnUnitsGui = PlayerGui:FindFirstChild("spawn_units")
    if spawnUnitsGui then
        local bestYen = nil
        for _, lbl in ipairs(spawnUnitsGui:GetDescendants()) do
            if lbl:IsA("TextLabel") and Fn.isGuiActuallyVisible(lbl) then
                local raw = lbl.Text
                local clean = raw:gsub(",", ""):gsub("%s+", "")
                if clean:find("¥") then
                    local yenNum = clean:match("^¥?(%d+)$") or clean:match("^(%d+)¥$")
                    if yenNum and tonumber(yenNum) then
                        local num = tonumber(yenNum)
                        if not bestYen or num > bestYen then
                            bestYen = num
                        end
                    end
                end
            end
        end
        if bestYen then return bestYen end
    end

    return 0
end

function Fn.getCurrentWave()
    local waveGui = PlayerGui:FindFirstChild("Waves", true) or PlayerGui:FindFirstChild("Wave", true)
    if waveGui and waveGui:IsA("TextLabel") then
        return tonumber(waveGui.Text:match("%d+")) or 0
    end
    return 0
end

function Fn.matchesLocalPlayerValue(obj)
    if not obj then return false end
    if obj:IsA("ObjectValue") then
        return obj.Value == LocalPlayer
    elseif obj:IsA("IntValue") or obj:IsA("NumberValue") then
        return obj.Value == LocalPlayer.UserId
    elseif obj:IsA("StringValue") then
        local v = tostring(obj.Value)
        return v == LocalPlayer.Name or v == LocalPlayer.DisplayName or v == tostring(LocalPlayer.UserId)
    end
    return false
end

function Fn.isOwnedByLocalPlayer(unitModel)
    if not unitModel then return false end

    local statsFolder = unitModel:FindFirstChild("_stats")
    if statsFolder then
        for _, fieldName in ipairs({ "player", "owner", "Player", "Owner", "user_id", "userid" }) do
            local obj = statsFolder:FindFirstChild(fieldName)
            if obj and Fn.matchesLocalPlayerValue(obj) then
                return true
            end
        end
    end

    for _, fieldName in ipairs({ "Owner", "owner", "Player", "player" }) do
        local directObj = unitModel:FindFirstChild(fieldName)
        if directObj and Fn.matchesLocalPlayerValue(directObj) then
            return true
        end
    end

    for _, attrName in ipairs({ "Owner", "owner", "Player", "player", "OwnerId", "owner_id", "UserId" }) do
        local attrVal = unitModel:GetAttribute(attrName)
        if attrVal ~= nil then
            local s = tostring(attrVal)
            if s == LocalPlayer.Name or s == LocalPlayer.DisplayName or s == tostring(LocalPlayer.UserId) then
                return true
            end
        end
    end

    return false
end

function Fn.countMyPlacedUnits()
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder then return 0 end
    local count = 0
    for _, model in ipairs(unitsFolder:GetChildren()) do
        if model:IsA("Model") and Fn.isOwnedByLocalPlayer(model) then
            count += 1
        end
    end
    return count
end

function Fn.countAllPlacedUnits()
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder then return 0 end
    local count = 0
    for _, model in ipairs(unitsFolder:GetChildren()) do
        if model:IsA("Model") then
            count += 1
        end
    end
    return count
end

function Fn.hasNewUnitNearPosition(worldPos, maxRadius, previousModels)
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder or not worldPos then return false end
    for _, model in ipairs(unitsFolder:GetChildren()) do
        if model:IsA("Model") and not previousModels[model] then
            local ok, pivot = pcall(function() return model:GetPivot().Position end)
            if ok and pivot and (pivot - worldPos).Magnitude <= (maxRadius or 7.5) then
                return true
            end
        end
    end
    return false
end

function Fn.isStrictGUID(str)
    if type(str) ~= "string" then return false end
    local clean = str:gsub("[{}]", "")
    return clean:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

function Fn.detectUnitPlacementType(slotContainer)
    if not slotContainer then return false end
    for _, desc in ipairs(slotContainer:GetDescendants()) do
        local n = desc.Name:lower()
        if n:find("hill") or n:find("air") or n:find("cliff") or n:find("ranged") or n:find("hybrid") then
            return true
        end
        if desc:IsA("TextLabel") then
            local t = desc.Text:lower()
            if t == "hill" or t == "air" or t == "hybrid" or t:find("cliff") then
                return true
            end
        end
    end
    return false
end

function Fn.scanSlotMetadata(item, state)
    if item.GetAttributes then
        for k, v in pairs(item:GetAttributes()) do
            local s = tostring(v)
            if Fn.isStrictGUID(s) or (tostring(k):lower():find("uuid") and #s >= 8) then
                state.slotUUID = s
            elseif tostring(k):lower():find("name") and #s >= 2 and not s:find("Slot") then
                state.unitName = s
            end
        end
    end
    if item:IsA("StringValue") then
        local val = tostring(item.Value)
        if Fn.isStrictGUID(val) or (item.Name:lower():find("uuid") and #val >= 8) then
            state.slotUUID = val
        elseif (item.Name:lower():find("unit") or item.Name:lower():find("id")) and #val >= 2 then
            state.unitName = val
        end
    elseif item:IsA("TextLabel") and Fn.isGuiActuallyVisible(item) then
        local num = tonumber((item.Text:gsub(",", ""):match("%d+")))
        if num and num >= 50 and num <= 100000 then
            state.costVal = num
        end
    end
end

function Fn.getEquippedUnitsInfo()
    local units, seen = {}, {}

    local spawnUnitsGui = PlayerGui:FindFirstChild("spawn_units")
    if spawnUnitsGui then
        local slotFrames = {}
        local lives = spawnUnitsGui:FindFirstChild("Lives")
        local frame = lives and lives:FindFirstChild("Frame")
        local unitsContainer = frame and frame:FindFirstChild("Units")

        if unitsContainer then
            for _, child in ipairs(unitsContainer:GetChildren()) do
                if child:IsA("GuiObject") and child.AbsoluteSize.X > 15 and child.AbsoluteSize.Y > 15 then
                    table.insert(slotFrames, child)
                end
            end
        else
            for _, desc in ipairs(spawnUnitsGui:GetDescendants()) do
                if desc:IsA("GuiButton") and Fn.isGuiActuallyVisible(desc) and desc.AbsoluteSize.X > 30 and desc.AbsoluteSize.Y > 30 then
                    table.insert(slotFrames, desc)
                end
            end
        end

        table.sort(slotFrames, function(a, b)
            local orderA = (a.LayoutOrder > 0 and a.LayoutOrder) or tonumber(a.Name:match("%d+")) or 99
            local orderB = (b.LayoutOrder > 0 and b.LayoutOrder) or tonumber(b.Name:match("%d+")) or 99
            if orderA ~= orderB then
                return orderA < orderB
            end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)

        for idx, slotObj in ipairs(slotFrames) do
            local explicitSlot = tonumber(slotObj.Name:match("^Slot[_%s-]*([1-6])$"))
                or ((slotObj.LayoutOrder >= 1 and slotObj.LayoutOrder <= 6) and slotObj.LayoutOrder)
                or idx
            local slotIdx = math.clamp(explicitSlot, 1, 6)

            local meta = { slotUUID = nil, costVal = nil, unitName = nil }
            Fn.scanSlotMetadata(slotObj, meta)
            for _, item in ipairs(slotObj:GetDescendants()) do
                Fn.scanSlotMetadata(item, meta)
            end

            local clickBtn = slotObj:IsA("GuiButton") and slotObj or slotObj:FindFirstChildWhichIsA("GuiButton", true)
            local hasVisual = (slotObj:FindFirstChildWhichIsA("ViewportFrame", true) ~= nil)
                or (slotObj:FindFirstChildWhichIsA("ImageLabel", true) ~= nil)
                or (slotObj:FindFirstChildWhichIsA("ImageButton", true) ~= nil)
            local hasText = false
            for _, lbl in ipairs(slotObj:GetDescendants()) do
                if lbl:IsA("TextLabel") and Fn.isGuiActuallyVisible(lbl) and lbl.Text:gsub("%s+", "") ~= "" then
                    hasText = true
                    break
                end
            end

            -- Include visible frames or slots with UUID/cost so slot 3 isn't dropped when visible
            local hasUnit = (meta.slotUUID ~= nil)
                or (meta.costVal ~= nil)
                or (Fn.isGuiActuallyVisible(slotObj) and (clickBtn ~= nil or hasVisual or hasText))

            if hasUnit then
                local finalUUID = meta.slotUUID or ("SLOT_" .. tostring(slotIdx))
                if not seen[finalUUID] then
                    seen[finalUUID] = true
                    table.insert(units, {
                        uuid = finalUUID,
                        unitName = meta.unitName or ("Slot " .. tostring(slotIdx)),
                        slotIndex = slotIdx,
                        isHill = Fn.detectUnitPlacementType(slotObj) or (S.slotHillOverrides[slotIdx] == true),
                        cost = meta.costVal or 0,
                        hotbarButton = clickBtn,
                        useHotbarKey = (meta.slotUUID == nil)
                    })
                end
            end
        end
    end

    table.sort(units, function(a, b)
        return a.slotIndex < b.slotIndex
    end)

    if #units == 0 then
        for _, uuid in ipairs(S.learnedUnitUUIDs) do
            if not seen[uuid] and #units < 6 then
                seen[uuid] = true
                local idx = #units + 1
                table.insert(units, {
                    uuid = uuid,
                    unitName = "Slot " .. tostring(idx),
                    slotIndex = idx,
                    isHill = (S.slotHillOverrides[idx] == true),
                    cost = 0
                })
            end
        end
    end

    return units
end

function Fn.syncPlacedCountsWithField(equippedUnits)
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder or not equippedUnits or #equippedUnits == 0 then return end

    local fieldCounts = {}
    for _, model in ipairs(unitsFolder:GetChildren()) do
        if model:IsA("Model") and Fn.isOwnedByLocalPlayer(model) then
            local stats = model:FindFirstChild("_stats")
            local modelUUID = nil
            if stats then
                local uuidObj = stats:FindFirstChild("uuid") or stats:FindFirstChild("id")
                if uuidObj and (uuidObj:IsA("StringValue")) then
                    modelUUID = tostring(uuidObj.Value)
                end
            end
            if not modelUUID then
                for _, attr in ipairs({ "uuid", "UUID", "unit_id", "UnitId" }) do
                    local v = model:GetAttribute(attr)
                    if v ~= nil and tostring(v) ~= "" then
                        modelUUID = tostring(v)
                        break
                    end
                end
            end
            local modelNameLower = tostring(model.Name):lower()

            for _, eq in ipairs(equippedUnits) do
                local matched = false
                if modelUUID and eq.uuid and not eq.uuid:match("^SLOT_") and modelUUID == eq.uuid then
                    matched = true
                elseif eq.unitName and not eq.unitName:match("^Slot %d+$") then
                    local eqNameLower = eq.unitName:lower()
                    if modelNameLower == eqNameLower or modelNameLower:find(eqNameLower, 1, true) then
                        matched = true
                    end
                end
                if matched then
                    fieldCounts[eq.slotIndex] = (fieldCounts[eq.slotIndex] or 0) + 1
                    break
                end
            end
        end
    end

    for slotIdx, count in pairs(fieldCounts) do
        local current = S.smartPlacedCounts[slotIdx] or 0
        if count > current then
            S.smartPlacedCounts[slotIdx] = count
        end
    end
end

function Fn.findSlotInfoForUUID(uuid)
    local equipped = Fn.getEquippedUnitsInfo()
    for _, info in ipairs(equipped) do
        if info.uuid == uuid then
            return info
        end
    end
    return nil
end

function Fn.equipMacroUnitsInLobby()
    if not Config.EquipMacroUnits or not Fn.isInLobby() or #S.RecordedActions == 0 then return end
    local c2s = Fn.getEndpoints()
    if not c2s then return end

    local equipRemote = c2s:FindFirstChild("equip_unit") or c2s:FindFirstChild("request_equip_unit")
    local unequipRemote = c2s:FindFirstChild("unequip_all") or c2s:FindFirstChild("request_unequip_all")
    if not equipRemote then return end

    local uniqueUUIDs = {}
    local seen = {}
    for _, step in ipairs(S.RecordedActions) do
        if step.UnitUUID and Fn.isStrictGUID(step.UnitUUID) and not seen[step.UnitUUID] then
            seen[step.UnitUUID] = true
            table.insert(uniqueUUIDs, step.UnitUUID)
            if #uniqueUUIDs >= 6 then break end
        end
    end

    if #uniqueUUIDs == 0 then return end

    if unequipRemote then
        pcall(function()
            if unequipRemote:IsA("RemoteFunction") then unequipRemote:InvokeServer()
            else unequipRemote:FireServer() end
        end)
        task.wait(0.3)
    end

    for _, uuid in ipairs(uniqueUUIDs) do
        pcall(function()
            if equipRemote:IsA("RemoteFunction") then equipRemote:InvokeServer(uuid)
            else equipRemote:FireServer(uuid) end
        end)
        task.wait(0.25)
    end
end

function Fn.detectCurrentStageName()
    local textPool = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) and obj.Text ~= "" and #obj.Text <= 60 then
            table.insert(textPool, obj.Text:lower())
        end
    end
    local mapFolder = workspace:FindFirstChild("_MAP") or workspace:FindFirstChild("Map")
    if mapFolder then
        for _, child in ipairs(mapFolder:GetChildren()) do
            table.insert(textPool, child.Name:lower())
        end
    end

    local joined = table.concat(textPool, " | ")
    local isInfinite = joined:find("infinite") ~= nil

    for _, mapName in ipairs(STORY_MAPS_LIST) do
        if joined:find(mapName:lower(), 1, true) then
            return mapName, isInfinite
        end
    end
    for _, otherName in ipairs(OTHER_MAPS_LIST) do
        if joined:find(otherName:lower(), 1, true) then
            return otherName, false
        end
    end
    if joined:find("summer") then
        return "Summer Event", false
    end
    return nil, isInfinite
end

function Fn.applyMacroMapsForCurrentStage()
    if not Config.UseMacroMaps or not Fn.isInActiveMatch() then return end
    local stageName, isInfinite = Fn.detectCurrentStageName()
    if not stageName then return end

    local stageKey = (isInfinite and "INF_" or "STD_") .. stageName
    if S.lastAutoMappedStage == stageKey then return end
    S.lastAutoMappedStage = stageKey

    local chosenMacro = nil
    if isInfinite and MapAssignments.Infinite[stageName] and MapAssignments.Infinite[stageName] ~= "None" then
        chosenMacro = MapAssignments.Infinite[stageName]
    elseif MapAssignments.Story[stageName] and MapAssignments.Story[stageName] ~= "None" then
        chosenMacro = MapAssignments.Story[stageName]
    elseif MapAssignments.Other[stageName] and MapAssignments.Other[stageName] ~= "None" then
        chosenMacro = MapAssignments.Other[stageName]
    end

    if chosenMacro and chosenMacro ~= "--" then
        if Fn.loadMacroFromFile(chosenMacro) then
            Config.PlayMacroEnabled = true
            S.PlaybackStepIndex = 1
            S.PlaybackStartTime = os.clock()
            Fn.updateInGameStatus(string.format("Macro Maps: Loaded '%s' for %s", chosenMacro, stageName))
        end
    end
end

-- ============================================================================
-- 8. LIVE MACRO RECORDER HOOK (CAPTURES PLACE, UPGRADE, SELL + YEN & WAVE)
-- ============================================================================
function Fn.initMacroRecorderHook()
    if env.AA_UnifiedHub_HookInstalled then return end
    if not hookmetamethod or not getnamecallmethod then return end
    env.AA_UnifiedHub_HookInstalled = true

    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local method = getnamecallmethod()
        local args = { ... }

        if Fn.isInstanceAlive() and not checkcaller() and (method == "InvokeServer" or method == "FireServer") then
            local remoteName = tostring(self.Name):lower()

            if remoteName == "spawn_unit" or remoteName == "request_spawn_unit" then
                local unitUUID = tostring(args[1])
                local cf = typeof(args[2]) == "CFrame" and args[2] or CFrame.new()
                if unitUUID ~= "" and unitUUID ~= "nil" then
                    local alreadyKnown = false
                    for _, u in ipairs(S.learnedUnitUUIDs) do
                        if u == unitUUID then alreadyKnown = true break end
                    end
                    if not alreadyKnown then
                        table.insert(S.learnedUnitUUIDs, unitUUID)
                    end
                end

                if Config.RecordMacroEnabled then
                    local elapsed = math.floor((os.clock() - S.recordStartTime) * 100) / 100
                    local slotInfo = Fn.findSlotInfoForUUID(unitUUID)
                    local yenBefore = Fn.getCurrentYen()
                    local waveNow = Fn.getCurrentWave()

                    local stepEntry = {
                        Action = "Place",
                        Time = elapsed,
                        Wave = waveNow,
                        Yen = (slotInfo and slotInfo.cost) or 0,
                        UnitUUID = unitUUID,
                        UnitName = (slotInfo and slotInfo.unitName) or ("Slot " .. tostring((slotInfo and slotInfo.slotIndex) or 1)),
                        SlotIndex = (slotInfo and slotInfo.slotIndex) or 1,
                        CFrame = Fn.serializeCFrame(cf)
                    }
                    table.insert(S.RecordedActions, stepEntry)
                    task.spawn(Fn.updateMacroStepsPreview)

                    task.delay(0.35, function()
                        if not Fn.isInstanceAlive() then return end
                        local yenAfter = Fn.getCurrentYen()
                        local spentYen = math.max(0, yenBefore - yenAfter)
                        if spentYen > 0 then
                            stepEntry.Yen = spentYen
                            Fn.updateMacroStepsPreview()
                        end
                    end)
                end

            elseif Config.RecordMacroEnabled and (remoteName == "upgrade_unit_ingame" or remoteName == "upgrade_unit") then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local elapsed = math.floor((os.clock() - S.recordStartTime) * 100) / 100
                    local pivot = targetModel:GetPivot()
                    local yenBefore = Fn.getCurrentYen()
                    local waveNow = Fn.getCurrentWave()
                    local unitLabel = targetModel.Name

                    local stepEntry = {
                        Action = "Upgrade",
                        Time = elapsed,
                        Wave = waveNow,
                        Yen = 0,
                        UnitName = unitLabel,
                        Tier = 1,
                        Position = { pivot.X, pivot.Y, pivot.Z }
                    }
                    table.insert(S.RecordedActions, stepEntry)
                    task.spawn(Fn.updateMacroStepsPreview)

                    task.delay(0.35, function()
                        if not Fn.isInstanceAlive() then return end
                        local yenAfter = Fn.getCurrentYen()
                        local spentYen = math.max(0, yenBefore - yenAfter)
                        local tierVal = 1
                        local statsFolder = targetModel:FindFirstChild("_stats")
                        if statsFolder and statsFolder:FindFirstChild("upgrade") then
                            tierVal = tonumber(statsFolder.upgrade.Value) or 1
                        end
                        stepEntry.Yen = spentYen
                        stepEntry.Tier = tierVal
                        Fn.updateMacroStepsPreview()
                    end)
                end

            elseif Config.RecordMacroEnabled and (remoteName == "sell_unit_ingame" or remoteName == "sell_unit") then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local elapsed = math.floor((os.clock() - S.recordStartTime) * 100) / 100
                    local pivot = targetModel:GetPivot()
                    table.insert(S.RecordedActions, {
                        Action = "Sell",
                        Time = elapsed,
                        Wave = Fn.getCurrentWave(),
                        Yen = 0,
                        UnitName = targetModel.Name,
                        Position = { pivot.X, pivot.Y, pivot.Z }
                    })
                    task.spawn(Fn.updateMacroStepsPreview)
                end
            end
        end

        return oldNamecall(self, ...)
    end))
end

-- ============================================================================
-- 9. PLACEMENT EXECUTION, v5.0.0 PRECISION SMART PATH & REPLAY
-- ============================================================================
function Fn.resetSmartPlacementTracking()
    S.allUnitsPlacedLocked = false
    S.smartPlacedCounts = {}
    S.slotCappedInGame = {}
    S.slotConsecutiveFailsAfterPlace = {}
    S.slotSpotFails = {}
    S.slotLastAttemptTime = {}
    S.anchorConsecutiveBlocked = 0
    S.rejectedPocketCoords = {}
    S.activePathPercent = Config.PathPercent
    S.crowdedStepAttempts = 0
    S.matchEndReported = false
    S.lastAutoMappedStage = ""
end

function Fn.stepDownPathPercentOnCrowded()
    local step = math.max(1, math.floor(tonumber(Config.PathFallbackStep) or 5))
    S.crowdedStepAttempts += 1

    if (S.crowdedStepAttempts * step) > 100 then
        S.activePathPercent = Config.PathPercent
        S.crowdedStepAttempts = 0
        S.rejectedPocketCoords = {}
        Fn.updatePathDiagUI()
        return S.activePathPercent
    end

    local nextPct = S.activePathPercent - step
    if nextPct < 0 then
        nextPct = 100
    end
    S.activePathPercent = nextPct
    Fn.updatePathDiagUI()
    return S.activePathPercent
end

function Fn.recordRejectedCoord(pos)
    for _, entry in ipairs(S.rejectedPocketCoords) do
        if (entry.pos - pos).Magnitude < 2.8 then
            entry.fails += 1
            return entry.fails
        end
    end
    table.insert(S.rejectedPocketCoords, { pos = pos, fails = 1 })
    return 1
end

function Fn.isCoordRejected(pos)
    for _, entry in ipairs(S.rejectedPocketCoords) do
        if entry.fails >= 2 and (entry.pos - pos).Magnitude < 2.8 then
            return true
        end
    end
    return false
end

function Fn.didGameShowMaxCapAlert()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) and obj.Text ~= "" then
            local lower = obj.Text:lower()
            if (lower:find("max") and (lower:find("unit") or lower:find("place") or lower:find("limit")))
                or lower:find("placement limit")
                or lower:find("cannot place more") then
                return true
            end
        end
    end
    return false
end

function Fn.isIgnoredPathContainer(inst)
    if not inst then return true end
    local n = inst.Name:lower()
    if n == "aa_smartpathmarker" or n == "aa_smartpathline"
        or n == "_units" or n == "units"
        or n == "_enemies" or n == "enemies"
        or n == "_lobbies" or n == "lobbies"
        or n == "effects" or n == "_effects" or n == "vfx"
        or n == "debris" or n == "camera" or n == "terrain" then
        return true
    end
    if LocalPlayer.Character and (inst == LocalPlayer.Character or inst:IsDescendantOf(LocalPlayer.Character)) then
        return true
    end
    return false
end

function Fn.isInsideIgnoredAncestor(inst)
    local cur = inst
    while cur and cur ~= workspace do
        if Fn.isIgnoredPathContainer(cur) then
            return true
        end
        cur = cur.Parent
    end
    return false
end

function Fn.extractPositionFromInstance(obj)
    if not obj then return nil end
    local ok, pos = pcall(function()
        if obj:IsA("BasePart") then
            return obj.Position
        elseif obj:IsA("Attachment") then
            return obj.WorldPosition
        elseif obj:IsA("Vector3Value") then
            return obj.Value
        elseif obj:IsA("CFrameValue") then
            return obj.Value.Position
        elseif obj:IsA("Model") then
            return obj:GetPivot().Position
        end
        return nil
    end)
    if ok and typeof(pos) == "Vector3" and pos.X == pos.X and pos.Y == pos.Y and pos.Z == pos.Z then
        return pos
    end
    return nil
end

function Fn.getFirstLiveEnemyModel()
    local enemiesFolder = Fn.getEnemiesFolder()
    if not enemiesFolder then return nil end

    local preferredContainers = {}
    local clientSub = enemiesFolder:FindFirstChild("Client")
    local serverSub = enemiesFolder:FindFirstChild("Server")
    if clientSub then table.insert(preferredContainers, clientSub) end
    if serverSub then table.insert(preferredContainers, serverSub) end
    table.insert(preferredContainers, enemiesFolder)

    for _, container in ipairs(preferredContainers) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Model") and child.Parent then
                    local hrp = child:FindFirstChild("HumanoidRootPart") or child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
                    if hrp then
                        return child
                    end
                end
            end
        end
    end
    return nil
end

function Fn.sampleLiveEnemyPath()
    if not Fn.isInActiveMatch() then return end

    if not S.trackedEnemyModel or not S.trackedEnemyModel.Parent then
        if #S.liveEnemyTrail > #S.bestLiveEnemyTrail then
            S.bestLiveEnemyTrail = S.liveEnemyTrail
        end
        S.liveEnemyTrail = {}
        S.trackedEnemyModel = Fn.getFirstLiveEnemyModel()
    end

    if S.trackedEnemyModel and S.trackedEnemyModel.Parent then
        local pos = Fn.extractPositionFromInstance(S.trackedEnemyModel)
        if not pos then return end
        local lastPt = S.liveEnemyTrail[#S.liveEnemyTrail]
        if not lastPt then
            table.insert(S.liveEnemyTrail, pos)
        else
            local stepDist = (pos - lastPt).Magnitude
            if stepDist >= 2.5 and stepDist <= 45 then
                table.insert(S.liveEnemyTrail, pos)
                if #S.liveEnemyTrail > #S.bestLiveEnemyTrail then
                    S.bestLiveEnemyTrail = {}
                    for i, p in ipairs(S.liveEnemyTrail) do
                        S.bestLiveEnemyTrail[i] = p
                    end
                end
            elseif stepDist > 45 then
                S.trackedEnemyModel = nil
                S.liveEnemyTrail = {}
            end
        end
    end
end

function Fn.dedupeAndCleanChain(points)
    local cleaned = {}
    for _, pt in ipairs(points or {}) do
        if typeof(pt) == "Vector3" and pt.X == pt.X and pt.Y == pt.Y and pt.Z == pt.Z then
            local prev = cleaned[#cleaned]
            if not prev or (pt - prev).Magnitude >= 0.75 then
                table.insert(cleaned, pt)
            end
        end
    end
    return cleaned
end

function Fn.getChainLength(points)
    local total = 0
    for i = 1, #points - 1 do
        total += (points[i + 1] - points[i]).Magnitude
    end
    return total
end

function Fn.validateWaypointChain(orderedPoints, playerPos, maxStep)
    if not orderedPoints or #orderedPoints < 2 then return false end
    local stepCap = maxStep or 260

    if playerPos then
        local minDistToPlayer = math.huge
        for _, pt in ipairs(orderedPoints) do
            local d = (pt - playerPos).Magnitude
            if d < minDistToPlayer then minDistToPlayer = d end
        end
        if minDistToPlayer > 650 then
            return false
        end
    end

    for i = 1, #orderedPoints - 1 do
        local stepDist = (orderedPoints[i + 1] - orderedPoints[i]).Magnitude
        if stepDist > stepCap then
            return false
        end
    end

    return true
end

function Fn.computeNameAffinityScore(inst)
    local score = 0
    local cur = inst
    local depth = 0
    while cur and cur ~= workspace and depth < 5 do
        local n = cur.Name:lower()
        if n == "_bases" or n == "bases" or n == "_map_config" then score += 45
        elseif n == "lanes" or n:find("lane") then score += 40
        elseif n:find("waypoint") or n:find("_wp") then score += 40
        elseif n:find("path") then score += 35
        elseif n:find("track") or n:find("route") or n:find("road") then score += 22
        elseif n:find("node") or n:find("pve") then score += 18
        elseif n:find("mob") or n:find("enemy") or n:find("walk") then score += 14
        elseif n:find("decor") or n:find("prop") or n:find("tree") or n:find("building") or n:find("rock") then score -= 50
        elseif n:find("fence") or n:find("rail") or n:find("lamp") or n:find("pillar") or n:find("window") then score -= 45
        end
        cur = cur.Parent
        depth += 1
    end
    return score
end

function Fn.getFullLabel(inst)
    if not inst then return "Unknown" end
    local ok, full = pcall(function() return inst:GetFullName() end)
    if ok and full then
        return full:gsub("^Workspace%.", "")
    end
    return inst.Name
end

function Fn.findSpawnAndBaseParts(playerPos)
    local spawnPos, basePos
    local roots = {}
    for _, name in ipairs({ "_BASES", "_MAP", "Map" }) do
        local r = workspace:FindFirstChild(name)
        if r then table.insert(roots, r) end
    end
    table.insert(roots, workspace)
    for _, root in ipairs(roots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                if obj:IsA("BasePart") and not Fn.isInsideIgnoredAncestor(obj) then
                    local n = obj.Name:lower()
                    if not spawnPos and (n:find("enemyspawn") or n:find("mobspawn") or n == "spawn" or n == "start" or n:find("portal_spawn")) then
                        if not playerPos or (obj.Position - playerPos).Magnitude < 550 then
                            spawnPos = obj.Position
                        end
                    elseif not basePos and (n == "base" or n == "goal" or n == "end" or n == "final" or n:find("nexus") or n:find("crystal") or n:find("core")) then
                        if not playerPos or (obj.Position - playerPos).Magnitude < 550 then
                            basePos = obj.Position
                        end
                    end
                end
            end
            if spawnPos and basePos then break end
        end
    end
    return spawnPos, basePos
end

function Fn.orientChainSpawnToBase(chain, spawnPos, basePos)
    if #chain < 2 then return chain end
    local firstPt, lastPt = chain[1], chain[#chain]
    local shouldReverse = false
    if spawnPos and basePos then
        local normalScore = (firstPt - spawnPos).Magnitude + (lastPt - basePos).Magnitude
        local revScore = (lastPt - spawnPos).Magnitude + (firstPt - basePos).Magnitude
        shouldReverse = (revScore + 5) < normalScore
    elseif spawnPos then
        shouldReverse = (lastPt - spawnPos).Magnitude + 5 < (firstPt - spawnPos).Magnitude
    elseif basePos then
        shouldReverse = (firstPt - basePos).Magnitude + 5 < (lastPt - basePos).Magnitude
    end
    if shouldReverse then
        local rev = {}
        for i = #chain, 1, -1 do
            table.insert(rev, chain[i])
        end
        return rev
    end
    return chain
end

function Fn.collectNumberedWaypoints(container, playerPos)
    local entries = {}
    local startPos, endPos = nil, nil

    for _, child in ipairs(container:GetChildren()) do
        if not Fn.isIgnoredPathContainer(child) then
            local pos = Fn.extractPositionFromInstance(child)
            if pos then
                local rawName = child.Name
                local lower = rawName:lower()
                local numStr = rawName:match("^(%d+)$")
                    or lower:match("^waypoint[%s_%-]*(%d+)$")
                    or lower:match("^wp[%s_%-]*(%d+)$")
                    or lower:match("^node[%s_%-]*(%d+)$")
                    or lower:match("^point[%s_%-]*(%d+)$")
                    or lower:match("^pt[%s_%-]*(%d+)$")
                    or lower:match("^path[%s_%-]*(%d+)$")
                    or lower:match("^lane[%s_%-]*(%d+)$")
                    or lower:match("^turn[%s_%-]*(%d+)$")
                    or lower:match("^corner[%s_%-]*(%d+)$")
                    or lower:match("^step[%s_%-]*(%d+)$")
                    or lower:match("^part[%s_%-]*(%d+)$")
                    or lower:match("^p(%d+)$")
                local idx = tonumber(numStr)
                if idx and idx >= 0 and idx <= 500 then
                    table.insert(entries, { idx = idx, pos = pos })
                elseif lower == "spawn" or lower == "start" or lower == "enemyspawn" then
                    startPos = pos
                elseif lower == "end" or lower == "final" or lower == "goal" or lower == "base" then
                    endPos = pos
                end
            end
        end
    end

    if #entries < 2 then return nil end

    table.sort(entries, function(a, b) return a.idx < b.idx end)

    local uniqueIdx = {}
    local chain = {}
    if startPos then table.insert(chain, startPos) end
    for _, e in ipairs(entries) do
        if not uniqueIdx[e.idx] then
            uniqueIdx[e.idx] = true
            table.insert(chain, e.pos)
        end
    end
    if endPos then table.insert(chain, endPos) end

    chain = Fn.dedupeAndCleanChain(chain)
    if #chain >= 2 and Fn.validateWaypointChain(chain, playerPos, 260) then
        return chain
    end
    return nil
end

function Fn.collectLinkedObjectWaypoints(container, playerPos)
    local allNodes = {}
    local hasIncoming = {}
    local nextMap = {}

    for _, child in ipairs(container:GetChildren()) do
        local pos = Fn.extractPositionFromInstance(child)
        if pos then
            local nextObj = child:FindFirstChild("Next")
                or child:FindFirstChild("NextWaypoint")
                or child:FindFirstChild("NextNode")
                or child:FindFirstChild("Target")
            if nextObj and nextObj:IsA("ObjectValue") and nextObj.Value then
                allNodes[child] = pos
                nextMap[child] = nextObj.Value
                hasIncoming[nextObj.Value] = true
            end
        end
    end

    local head = nil
    for node in pairs(allNodes) do
        if not hasIncoming[node] then
            head = node
            break
        end
    end
    if not head then return nil end

    local chain, visited = {}, {}
    local cur = head
    local safety = 0
    while cur and not visited[cur] and safety < 250 do
        visited[cur] = true
        local p = Fn.extractPositionFromInstance(cur)
        if p then table.insert(chain, p) end
        cur = nextMap[cur]
        safety += 1
    end

    chain = Fn.dedupeAndCleanChain(chain)
    if #chain >= 3 and Fn.validateWaypointChain(chain, playerPos, 260) then
        return chain
    end
    return nil
end

function Fn.collectBeamPathCandidates(playerPos, spawnPos, basePos)
    local beams = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Beam") and obj.Enabled and obj.Attachment0 and obj.Attachment1 then
            if not Fn.isInsideIgnoredAncestor(obj) then
                local p0 = Fn.extractPositionFromInstance(obj.Attachment0)
                local p1 = Fn.extractPositionFromInstance(obj.Attachment1)
                if p0 and p1 then
                    local dist = (p1 - p0).Magnitude
                    local vertDelta = math.abs(p1.Y - p0.Y)
                    if dist >= 2.0 and dist <= 220 and vertDelta <= 28 then
                        local aff = Fn.computeNameAffinityScore(obj)
                        if aff >= -20 then
                            table.insert(beams, {
                                beam = obj,
                                a0 = obj.Attachment0,
                                a1 = obj.Attachment1,
                                p0 = p0,
                                p1 = p1,
                                aff = aff,
                                parent = obj.Parent
                            })
                        end
                    end
                end
            end
        end
    end

    if #beams < 2 then return {} end

    local used = {}
    local candidates = {}

    for i = 1, #beams do
        if not used[i] then
            local comp = {}
            local queue = { i }
            used[i] = true
            while #queue > 0 do
                local idx = table.remove(queue, 1)
                local cur = beams[idx]
                table.insert(comp, cur)
                for j = 1, #beams do
                    if not used[j] then
                        local nxt = beams[j]
                        local connected = (cur.a0 == nxt.a0 or cur.a0 == nxt.a1 or cur.a1 == nxt.a0 or cur.a1 == nxt.a1)
                            or ((cur.p0 - nxt.p0).Magnitude < 3.5)
                            or ((cur.p0 - nxt.p1).Magnitude < 3.5)
                            or ((cur.p1 - nxt.p0).Magnitude < 3.5)
                            or ((cur.p1 - nxt.p1).Magnitude < 3.5)
                        if connected then
                            used[j] = true
                            table.insert(queue, j)
                        end
                    end
                end
            end

            if #comp >= 2 then
                local segUsed = {}
                local degCount = {}
                for k, seg in ipairs(comp) do
                    local d0, d1 = 0, 0
                    for m, other in ipairs(comp) do
                        if k ~= m then
                            if seg.a0 == other.a0 or seg.a0 == other.a1 or (seg.p0 - other.p0).Magnitude < 3.5 or (seg.p0 - other.p1).Magnitude < 3.5 then
                                d0 += 1
                            end
                            if seg.a1 == other.a0 or seg.a1 == other.a1 or (seg.p1 - other.p0).Magnitude < 3.5 or (seg.p1 - other.p1).Magnitude < 3.5 then
                                d1 += 1
                            end
                        end
                    end
                    degCount[k] = { d0 = d0, d1 = d1 }
                end

                local startSegIdx, startAtA1 = 1, false
                for k, deg in pairs(degCount) do
                    if deg.d0 == 0 then
                        startSegIdx, startAtA1 = k, false
                        break
                    elseif deg.d1 == 0 then
                        startSegIdx, startAtA1 = k, true
                        break
                    end
                end

                local chain = {}
                local firstSeg = comp[startSegIdx]
                segUsed[startSegIdx] = true
                if startAtA1 then
                    table.insert(chain, firstSeg.p1)
                    table.insert(chain, firstSeg.p0)
                else
                    table.insert(chain, firstSeg.p0)
                    table.insert(chain, firstSeg.p1)
                end

                local safety = 0
                while safety < 200 do
                    safety += 1
                    local tail = chain[#chain]
                    local bestIdx, bestDist, bestOtherEnd = nil, 4.0, nil
                    for k, seg in ipairs(comp) do
                        if not segUsed[k] then
                            local d0 = (seg.p0 - tail).Magnitude
                            local d1 = (seg.p1 - tail).Magnitude
                            if d0 < bestDist then
                                bestDist, bestIdx, bestOtherEnd = d0, k, seg.p1
                            end
                            if d1 < bestDist then
                                bestDist, bestIdx, bestOtherEnd = d1, k, seg.p0
                            end
                        end
                    end
                    if not bestIdx then break end
                    segUsed[bestIdx] = true
                    table.insert(chain, bestOtherEnd)
                end

                chain = Fn.dedupeAndCleanChain(chain)
                local totalLen = Fn.getChainLength(chain)
                if #chain >= 3 and totalLen >= 25 and Fn.validateWaypointChain(chain, playerPos, 220) then
                    chain = Fn.orientChainSpawnToBase(chain, spawnPos, basePos)
                    local avgAff = 0
                    for _, seg in ipairs(comp) do avgAff += seg.aff end
                    avgAff = avgAff / #comp
                    table.insert(candidates, {
                        points = chain,
                        source = "Beam Line: " .. (comp[1].parent and comp[1].parent.Name or "Unknown"),
                        priority = 2,
                        score = (avgAff * 2) + math.min(totalLen, 400) * 0.25 + (#chain * 4),
                        length = totalLen
                    })
                end
            end
        end
    end

    return candidates
end

function Fn.chainUnnumberedPartsGreedy(partsList, spawnPos, basePos)
    if #partsList < 3 then return nil end

    local startIdx = 1
    if spawnPos then
        local bestD = math.huge
        for i, pt in ipairs(partsList) do
            local d = (pt - spawnPos).Magnitude
            if d < bestD then bestD, startIdx = d, i end
        end
    elseif basePos then
        local bestD = -1
        for i, pt in ipairs(partsList) do
            local d = (pt - basePos).Magnitude
            if d > bestD then bestD, startIdx = d, i end
        end
    else
        local cx, cy, cz = 0, 0, 0
        for _, pt in ipairs(partsList) do
            cx += pt.X; cy += pt.Y; cz += pt.Z
        end
        local centroid = Vector3.new(cx / #partsList, cy / #partsList, cz / #partsList)
        local bestD = -1
        for i, pt in ipairs(partsList) do
            local d = (pt - centroid).Magnitude
            if d > bestD then bestD, startIdx = d, i end
        end
    end

    local used = { [startIdx] = true }
    local chain = { partsList[startIdx] }
    while #chain < #partsList and #chain < 150 do
        local tail = chain[#chain]
        local bestIdx, bestDist = nil, 95
        for i, pt in ipairs(partsList) do
            if not used[i] then
                local d = (pt - tail).Magnitude
                if d >= 1.5 and d < bestDist then
                    bestDist, bestIdx = d, i
                end
            end
        end
        if not bestIdx then break end
        used[bestIdx] = true
        table.insert(chain, partsList[bestIdx])
    end

    return Fn.dedupeAndCleanChain(chain)
end

function Fn.collectNamedVisualPathCandidates(playerPos, spawnPos, basePos)
    local candidates = {}
    local roots = {}
    for _, name in ipairs({ "_BASES", "_MAP", "Map" }) do
        local r = workspace:FindFirstChild(name)
        if r then table.insert(roots, r) end
    end
    local checked = {}

    local function inspectContainer(container)
        if checked[container] or Fn.isInsideIgnoredAncestor(container) then return end
        checked[container] = true

        local n = container.Name:lower()
        local isPathContainer = n:find("path") or n:find("lane") or n:find("road")
            or n:find("waypoint") or n:find("track") or n:find("arrow") or n:find("route")
        if not isPathContainer then return end

        local pts = {}
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("BasePart") or child:IsA("Attachment") then
                local pos = Fn.extractPositionFromInstance(child)
                if pos then table.insert(pts, pos) end
            end
        end
        if #pts >= 3 and #pts <= 200 then
            local chain = Fn.chainUnnumberedPartsGreedy(pts, spawnPos, basePos)
            if chain and #chain >= 3 then
                local totalLen = Fn.getChainLength(chain)
                if totalLen >= 25 and Fn.validateWaypointChain(chain, playerPos, 110) then
                    chain = Fn.orientChainSpawnToBase(chain, spawnPos, basePos)
                    table.insert(candidates, {
                        points = chain,
                        source = "Visual Path: " .. Fn.getFullLabel(container),
                        priority = 3,
                        score = (Fn.computeNameAffinityScore(container) * 1.5) + math.min(totalLen, 350) * 0.2 + (#chain * 3),
                        length = totalLen
                    })
                end
            end
        end
    end

    for _, root in ipairs(roots) do
        if root then
            inspectContainer(root)
            for _, desc in ipairs(root:GetDescendants()) do
                if desc:IsA("Folder") or desc:IsA("Model") then
                    inspectContainer(desc)
                end
            end
        end
    end

    return candidates
end

function Fn.collectAllPathCandidates()
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local playerPos = hrp and hrp.Position or nil
    local spawnPos, basePos = Fn.findSpawnAndBaseParts(playerPos)
    local allCandidates = {}
    local seenContainers = {}

    local searchRoots = {}
    for _, name in ipairs({ "_BASES", "_MAP_CONFIG", "_MAP", "Map" }) do
        local r = workspace:FindFirstChild(name)
        if r then table.insert(searchRoots, r) end
    end
    table.insert(searchRoots, workspace)

    for _, root in ipairs(searchRoots) do
        if root then
            local function checkContainer(container)
                if seenContainers[container] or Fn.isInsideIgnoredAncestor(container) then return end
                seenContainers[container] = true
                local aff = Fn.computeNameAffinityScore(container)

                local chain = Fn.collectNumberedWaypoints(container, playerPos)
                if chain then
                    local totalLen = Fn.getChainLength(chain)
                    if totalLen >= 12 and aff >= -20 then
                        chain = Fn.orientChainSpawnToBase(chain, spawnPos, basePos)
                        table.insert(allCandidates, {
                            points = chain,
                            source = "Nodes: " .. Fn.getFullLabel(container),
                            priority = 1,
                            score = (aff * 2.5) + (root ~= workspace and 40 or 0) + math.min(#chain, 40) * 3 + math.min(totalLen, 400) * 0.1,
                            length = totalLen
                        })
                    end
                end

                local linked = Fn.collectLinkedObjectWaypoints(container, playerPos)
                if linked then
                    local totalLen = Fn.getChainLength(linked)
                    if totalLen >= 12 then
                        linked = Fn.orientChainSpawnToBase(linked, spawnPos, basePos)
                        table.insert(allCandidates, {
                            points = linked,
                            source = "Linked Nodes: " .. Fn.getFullLabel(container),
                            priority = 1,
                            score = (aff * 2.5) + 50 + math.min(#linked, 40) * 3,
                            length = totalLen
                        })
                    end
                end
            end

            checkContainer(root)
            for _, desc in ipairs(root:GetDescendants()) do
                if desc:IsA("Folder") or desc:IsA("Model") then
                    checkContainer(desc)
                end
            end

            local hasStrong = false
            for _, cand in ipairs(allCandidates) do
                if cand.priority == 1 and cand.score >= 85 then
                    hasStrong = true
                    break
                end
            end
            if hasStrong then break end
        end
    end

    local beamCands = Fn.collectBeamPathCandidates(playerPos, spawnPos, basePos)
    for _, cand in ipairs(beamCands) do
        table.insert(allCandidates, cand)
    end

    local visualCands = Fn.collectNamedVisualPathCandidates(playerPos, spawnPos, basePos)
    for _, cand in ipairs(visualCands) do
        table.insert(allCandidates, cand)
    end

    local trailToUse = (#S.bestLiveEnemyTrail >= #S.liveEnemyTrail) and S.bestLiveEnemyTrail or S.liveEnemyTrail
    if #trailToUse >= 3 and Fn.validateWaypointChain(trailToUse, playerPos, 90) then
        local totalLen = Fn.getChainLength(trailToUse)
        if totalLen >= 10 then
            local cleanTrail = Fn.orientChainSpawnToBase(Fn.dedupeAndCleanChain(trailToUse), spawnPos, basePos)
            table.insert(allCandidates, {
                points = cleanTrail,
                source = "Live Enemy Trail",
                priority = 4,
                score = math.min(totalLen, 400) * 0.3 + (#cleanTrail * 2),
                length = totalLen
            })
        end
    end

    if spawnPos and basePos and (spawnPos - basePos).Magnitude > 12 and (spawnPos - basePos).Magnitude < 500 then
        table.insert(allCandidates, {
            points = { spawnPos, basePos },
            source = "Spawn -> Base (Fallback)",
            priority = 5,
            score = 0,
            length = (spawnPos - basePos).Magnitude
        })
    end

    table.sort(allCandidates, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.score > b.score
    end)

    return allCandidates
end

function Fn.discoverStrictMapWaypoints()
    local ok, cands = pcall(Fn.collectAllPathCandidates)
    if ok and cands and cands[1] then
        local best = cands[1]
        return best.points, best.source, best.priority
    end
    return nil, "Waiting for Wave / Path...", 99
end

function Fn.printPathDiagnostics()
    local ok, cands = pcall(Fn.collectAllPathCandidates)
    print(string.format("[AA Unified Hub %s] === Live Path Diagnostics ===", SCRIPT_VERSION))
    if not ok or not cands or #cands == 0 then
        print("[AA Unified Hub] No path candidates found yet. Try waiting for enemies to spawn.")
        return
    end
    local maxShow = math.min(#cands, 8)
    for i = 1, maxShow do
        local c = cands[i]
        print(string.format(
            "  #%d [P%d | score=%.1f] %s — %d pts (%.1f studs)",
            i, c.priority, c.score, c.source, #c.points, c.length or 0
        ))
    end
    print(string.format("  Active Anchor: %d%% | Current Units: %d (All: %d) | Yen: %d",
        S.activePathPercent, Fn.countMyPlacedUnits(), Fn.countAllPlacedUnits(), Fn.getCurrentYen()))
end

function Fn.getActiveMapWaypoints(forceRefresh)
    local now = os.clock()
    local needScan = forceRefresh
        or (not S.cachedMapWaypoints)
        or (#S.cachedMapWaypoints < 2)
        or (S.cachedPathPriority >= 4 and (now - S.lastMapScanTime) > 2.5)
        or ((now - S.lastMapScanTime) > 6.0)

    if needScan then
        local pts, src, prio = Fn.discoverStrictMapWaypoints()
        if pts and #pts >= 2 then
            local shouldAccept = forceRefresh
                or (not S.cachedMapWaypoints)
                or (prio < S.cachedPathPriority)
                or (prio == S.cachedPathPriority and prio ~= 4)
                or (prio == 4 and #pts >= (#S.cachedMapWaypoints + 2))
            if shouldAccept then
                if prio < S.cachedPathPriority then
                    S.activePathPercent = Config.PathPercent
                    S.crowdedStepAttempts = 0
                    S.rejectedPocketCoords = {}
                    S.anchorConsecutiveBlocked = 0
                end
                S.cachedMapWaypoints = pts
                S.cachedPathSourceLabel = src
                S.cachedPathPriority = prio
                Fn.updateSmartPathLine(pts)
                Fn.updatePathDiagUI()
            end
        elseif not S.cachedMapWaypoints then
            S.cachedPathSourceLabel = src
            Fn.updatePathDiagUI()
        end
        S.lastMapScanTime = now
    end

    return S.cachedMapWaypoints, S.cachedPathSourceLabel
end

function Fn.updateSmartPathLine(waypoints)
    if not Fn.isInstanceAlive() or not Config.ShowPathMarker or not Config.ShowPathLine or not Fn.isInActiveMatch() then
        Fn.destroyPathLine()
        return
    end
    if not waypoints or #waypoints < 2 then
        Fn.destroyPathLine()
        return
    end

    local key = string.format("%d|%.1f,%.1f,%.1f|%.1f,%.1f,%.1f",
        #waypoints,
        waypoints[1].X, waypoints[1].Y, waypoints[1].Z,
        waypoints[#waypoints].X, waypoints[#waypoints].Y, waypoints[#waypoints].Z
    )
    if key == S.LastDrawnPathKey and S.PathLineFolder and S.PathLineFolder.Parent then
        return
    end

    Fn.destroyPathLine()
    local folder = Instance.new("Folder")
    folder.Name = "AA_SmartPathLine"
    folder.Parent = workspace
    S.PathLineFolder = folder
    S.LastDrawnPathKey = key

    local maxSegs = math.min(#waypoints - 1, 60)
    local step = math.max(1, (#waypoints - 1) / maxSegs)
    local prevPt = waypoints[1]
    local drawn = 0
    local i = 1 + step
    while drawn < maxSegs do
        local idx = math.min(#waypoints, math.floor(i + 0.5))
        local curPt = waypoints[idx]
        local delta = curPt - prevPt
        local len = delta.Magnitude
        if len >= 0.5 then
            local seg = Instance.new("Part")
            seg.Name = "Seg"
            seg.Anchored = true
            seg.CanCollide = false
            seg.CanTouch = false
            seg.CanQuery = false
            seg.Material = Enum.Material.Neon
            seg.Color = Color3.fromRGB(0, 255, 160)
            seg.Transparency = 0.45
            seg.Size = Vector3.new(0.45, 0.25, len)
            seg.CFrame = CFrame.lookAt(prevPt:Lerp(curPt, 0.5) + Vector3.new(0, 0.45, 0), curPt + Vector3.new(0, 0.45, 0))
            seg.Parent = folder
            prevPt = curPt
            drawn += 1
        end
        if idx >= #waypoints then break end
        i += step
    end
end

function Fn.updateSmartPathMarker(targetPos)
    if targetPos then
        S.LastMarkerPosition = targetPos
    end

    local posToUse = targetPos or S.LastMarkerPosition
    if not Fn.isInstanceAlive() or not Config.ShowPathMarker or not Fn.isInActiveMatch() or not posToUse then
        Fn.destroyPathMarker()
        return
    end

    if Config.ShowPathLine and S.cachedMapWaypoints then
        Fn.updateSmartPathLine(S.cachedMapWaypoints)
    else
        Fn.destroyPathLine()
    end

    local diameter = math.clamp(tonumber(Config.MarkerSize) or 10, 2, 40)

    if not S.PathMarkerPart or not S.PathMarkerPart.Parent then
        local existing = workspace:FindFirstChild("AA_SmartPathMarker")
        if existing then pcall(function() existing:Destroy() end) end
        local marker = Instance.new("Part")
        marker.Name = "AA_SmartPathMarker"
        marker.Shape = Enum.PartType.Cylinder
        marker.Material = Enum.Material.Neon
        marker.Color = Color3.fromRGB(0, 225, 255)
        marker.Transparency = 0.45
        marker.Anchored = true
        marker.CanCollide = false
        marker.CanTouch = false
        marker.CanQuery = false
        marker.Parent = workspace
        S.PathMarkerPart = marker
    end

    S.PathMarkerPart.Size = Vector3.new(0.35, diameter, diameter)
    S.PathMarkerPart.CFrame = CFrame.new(posToUse + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

function Fn.isPathVisualIndicatorPart(part)
    if not part or not part:IsA("BasePart") then return false end
    if not part.CanCollide then return true end
    if part.Transparency >= 0.85 then return true end
    if part.Material == Enum.Material.Neon and part.Size.Y <= 0.75 then
        return true
    end
    local n = part.Name:lower()
    if (n:find("line") or n:find("arrow") or n:find("guide") or n:find("indicator")) and part.Size.Y <= 0.8 then
        return true
    end
    return false
end

function Fn.isDebrisOrDecorativeProp(part)
    if not part or not part:IsA("BasePart") then return true end
    if Fn.isPathVisualIndicatorPart(part) then
        return true
    end
    if part.Size.Magnitude < 4.0 then
        return true
    end

    local current = part.Parent
    while current and current ~= workspace do
        local pn = current.Name:lower()
        if pn == "debris" or pn == "props" or pn == "details" or pn == "foliage"
            or pn == "effects" or pn == "vfx" or pn == "railing" or pn == "railings"
            or pn == "fence" or pn == "fences" or pn == "decor" then
            return true
        end
        current = current.Parent
    end
    return false
end

function Fn.buildPlacementRaycastParams()
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local excludeList = {}
    local unitsFolder = Fn.getUnitsFolder()
    if unitsFolder then table.insert(excludeList, unitsFolder) end
    local enemiesFolder = Fn.getEnemiesFolder()
    if enemiesFolder then table.insert(excludeList, enemiesFolder) end
    if LocalPlayer.Character then table.insert(excludeList, LocalPlayer.Character) end
    if S.PathMarkerPart then table.insert(excludeList, S.PathMarkerPart) end
    if S.PathLineFolder then table.insert(excludeList, S.PathLineFolder) end

    for _, folderName in ipairs({ "Debris", "Effects", "VFX", "_EFFECTS", "Props" }) do
        local f = workspace:FindFirstChild(folderName, true)
        if f then table.insert(excludeList, f) end
    end

    rayParams.FilterDescendantsInstances = excludeList
    return rayParams
end

function Fn.raycastSolidSurface(origin, direction, rayParams)
    local curOrigin = origin
    local remaining = direction.Magnitude
    if remaining < 0.1 then return nil end
    local unitDir = direction.Unit

    for _ = 1, 5 do
        local hit = workspace:Raycast(curOrigin, unitDir * remaining, rayParams)
        if not hit then return nil end
        if not Fn.isPathVisualIndicatorPart(hit.Instance) then
            return hit
        end
        local step = (hit.Position - curOrigin).Magnitude + 0.15
        remaining -= step
        if remaining <= 0.1 then return nil end
        curOrigin = hit.Position + (unitDir * 0.15)
    end
    return nil
end

function Fn.checkUnitObstructionAtPos(pos)
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder then return false, false end

    local blockedByOtherPlayer = false
    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        if unitModel:IsA("Model") then
            local ok, pivot = pcall(function() return unitModel:GetPivot().Position end)
            if ok and pivot then
                local dist = (pivot - pos).Magnitude
                local owned = Fn.isOwnedByLocalPlayer(unitModel)
                local minSpacing = owned and 2.5 or 3.8
                if dist < minSpacing then
                    if not owned then
                        blockedByOtherPlayer = true
                    end
                    return true, blockedByOtherPlayer
                end
            end
        end
    end
    return false, false
end

function Fn.isRoadOrUnbuildablePart(part)
    if not part then return true end
    local n = part.Name:lower()
    if n:find("path") or n:find("road") or n:find("track") or n:find("waypoint")
        or n:find("lava") or n:find("void") or n:find("ocean")
        or n:find("sea") or n:find("river") or n:find("barrier") or n:find("border")
        or n:find("bridge") or n:find("plank") then
        return true
    end
    if part.Parent then
        local pn = part.Parent.Name:lower()
        if pn == "path" or pn == "paths" or pn == "road" or pn == "waypoints" or pn == "bridge" then
            return true
        end
    end
    return false
end

function Fn.hasClearLineToRoad(unitGroundPos, roadPoint, rayParams)
    local fromPos = unitGroundPos + Vector3.new(0, 2.5, 0)
    local toPos = roadPoint + Vector3.new(0, 2.5, 0)
    local dir = toPos - fromPos
    if dir.Magnitude < 0.5 then return true end

    local wallHit = Fn.raycastSolidSurface(fromPos, dir, rayParams)
    if wallHit and wallHit.Instance and not Fn.isDebrisOrDecorativeProp(wallHit.Instance) and not Fn.isRoadOrUnbuildablePart(wallHit.Instance) then
        return false
    end
    return true
end

function Fn.getExactPointAtPathPercent(waypoints, percent)
    if not waypoints or #waypoints < 2 then return nil, nil end

    local segmentLengths = {}
    local totalLength = 0
    for i = 1, #waypoints - 1 do
        local dist = (waypoints[i + 1] - waypoints[i]).Magnitude
        segmentLengths[i] = dist
        totalLength += dist
    end

    if totalLength < 1 then
        return waypoints[1], Vector3.new(0, 0, -1)
    end

    local targetDistance = totalLength * (math.clamp(percent, 0, 100) / 100)
    local accumulated = 0
    local pointOnPath = waypoints[#waypoints]
    local forwardDir = (waypoints[#waypoints] - waypoints[#waypoints - 1]).Unit

    for i = 1, #segmentLengths do
        local segLen = segmentLengths[i]
        if accumulated + segLen >= targetDistance then
            local alpha = (segLen > 0) and ((targetDistance - accumulated) / segLen) or 0
            pointOnPath = waypoints[i]:Lerp(waypoints[i + 1], alpha)
            forwardDir = (waypoints[i + 1] - waypoints[i]).Unit
            break
        end
        accumulated += segLen
    end

    return pointOnPath, forwardDir
end

function Fn.findBestPocketPositionAtPoint(pointOnPath, forwardDir, isHillUnit)
    local rayParams = Fn.buildPlacementRaycastParams()

    local roadFloorHit = Fn.raycastSolidSurface(pointOnPath + Vector3.new(0, 12, 0), Vector3.new(0, -28, 0), rayParams)
    local roadY = roadFloorHit and roadFloorHit.Position.Y or pointOnPath.Y
    local exactRoadAnchor = Vector3.new(pointOnPath.X, roadY, pointOnPath.Z)

    if roadFloorHit and roadFloorHit.Instance then
        local rn = roadFloorHit.Instance.Name:lower()
        if rn:find("bridge") or rn:find("plank") or rn:find("lava") or rn:find("void") then
            return nil, false, "bridge_or_water", exactRoadAnchor
        end
    end

    local flatDir = Vector3.new(forwardDir.X, 0, forwardDir.Z)
    if flatDir.Magnitude < 0.01 then
        flatDir = Vector3.new(0, 0, -1)
    else
        flatDir = flatDir.Unit
    end
    local rightDir = flatDir:Cross(Vector3.new(0, 1, 0)).Unit

    local candidates = {}
    local sawOtherPlayerUnit = false
    local sawDebrisOrWater = false

    local function buildOrientedCFrame(pos)
        local lookTarget = Vector3.new(exactRoadAnchor.X, pos.Y, exactRoadAnchor.Z)
        if (lookTarget - pos).Magnitude > 0.1 then
            return CFrame.lookAt(pos, lookTarget)
        end
        return CFrame.new(pos)
    end

    if isHillUnit then
        local maxCliffR = math.min(Config.CliffSearchRadius or 12, 12)
        for radius = 2, maxCliffR, 1.5 do
            for angleDeg = 0, 340, 20 do
                local rad = math.rad(angleDeg)
                local sampleXZ = exactRoadAnchor + Vector3.new(math.cos(rad) * radius, 0, math.sin(rad) * radius)
                local hit = Fn.raycastSolidSurface(Vector3.new(sampleXZ.X, roadY + 26, sampleXZ.Z), Vector3.new(0, -32, 0), rayParams)

                if hit and hit.Instance and not Fn.isDebrisOrDecorativeProp(hit.Instance) and hit.Normal.Y >= 0.92 and not Fn.isRoadOrUnbuildablePart(hit.Instance) then
                    local heightDiff = hit.Position.Y - roadY
                    if heightDiff >= 3.0 and heightDiff <= 22.0 then
                        local occupied, byOtherPlayer = Fn.checkUnitObstructionAtPos(hit.Position)
                        if byOtherPlayer then sawOtherPlayerUnit = true end
                        if not occupied and not Fn.isCoordRejected(hit.Position) then
                            table.insert(candidates, {
                                pos = hit.Position,
                                dist = (hit.Position - exactRoadAnchor).Magnitude,
                                isCliff = true
                            })
                        end
                    end
                else
                    sawDebrisOrWater = true
                end
            end
        end

        if #candidates > 0 then
            table.sort(candidates, function(a, b) return a.dist < b.dist end)
            return buildOrientedCFrame(candidates[1].pos), true, "none", exactRoadAnchor
        end
    end

    -- Keep tighter inward/circle-hugging distances first so units stay close to the marker ring
    local configuredOffset = math.clamp(tonumber(Config.PathSideOffset) or 3.5, 1.5, 7.5)
    local innerOffset = math.max(1.5, configuredOffset - 1.2)
    local sideDistances = {
        innerOffset,
        configuredOffset,
        configuredOffset + 1.0
    }
    local alongOffsets = { 0, 1.0, -1.0, 2.0, -2.0 }

    for _, along in ipairs(alongOffsets) do
        for _, sideDist in ipairs(sideDistances) do
            for _, sideSign in ipairs({ 1, -1 }) do
                local testXZ = exactRoadAnchor + (rightDir * (sideDist * sideSign)) + (flatDir * along)
                local hit = Fn.raycastSolidSurface(Vector3.new(testXZ.X, roadY + 10, testXZ.Z), Vector3.new(0, -20, 0), rayParams)

                if hit and hit.Instance and not Fn.isDebrisOrDecorativeProp(hit.Instance) and hit.Normal.Y >= 0.92 then
                    local elevDiff = math.abs(hit.Position.Y - roadY)
                    if elevDiff <= 3.5 and not Fn.isRoadOrUnbuildablePart(hit.Instance) then
                        local occupied, byOtherPlayer = Fn.checkUnitObstructionAtPos(hit.Position)
                        if byOtherPlayer then sawOtherPlayerUnit = true end

                        if not occupied and not Fn.isCoordRejected(hit.Position) then
                            if Fn.hasClearLineToRoad(hit.Position, exactRoadAnchor, rayParams) then
                                table.insert(candidates, {
                                    pos = hit.Position,
                                    dist = (hit.Position - exactRoadAnchor).Magnitude,
                                    isCliff = false
                                })
                            else
                                sawDebrisOrWater = true
                            end
                        end
                    else
                        sawDebrisOrWater = true
                    end
                else
                    sawDebrisOrWater = true
                end
            end
        end
    end

    if #candidates > 0 then
        table.sort(candidates, function(a, b) return a.dist < b.dist end)
        return buildOrientedCFrame(candidates[1].pos), false, "none", exactRoadAnchor
    end

    if sawOtherPlayerUnit then
        return nil, false, "other_player", exactRoadAnchor
    elseif sawDebrisOrWater then
        return nil, false, "bridge_or_water", exactRoadAnchor
    end
    return nil, false, "blocked", exactRoadAnchor
end

function Fn.placeViaHotbarAndClick(unitInfo, worldPos)
    local slotIndex = unitInfo.slotIndex or 1
    local keyCodes = {
        Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
        Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six
    }
    local key = keyCodes[slotIndex]
    local cam = workspace.CurrentCamera
    if not key or not cam then return false end

    local prevCamType = cam.CameraType
    local prevCamCFrame = cam.CFrame
    local wasGuiEnabled = S.RayfieldScreenGui and S.RayfieldScreenGui.Enabled

    pcall(function()
        if S.RayfieldScreenGui then
            S.RayfieldScreenGui.Enabled = false
        end

        if unitInfo.hotbarButton and Fn.isGuiActuallyVisible(unitInfo.hotbarButton) then
            Fn.clickGuiButton(unitInfo.hotbarButton)
        else
            VirtualInputManager:SendKeyEvent(true, key, false, game)
            task.wait(0.04)
            VirtualInputManager:SendKeyEvent(false, key, false, game)
        end
        task.wait(0.08)

        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = CFrame.lookAt(worldPos + Vector3.new(0, 22, 0.5), worldPos)
        RunService.RenderStepped:Wait()

        local screenPt = cam:WorldToViewportPoint(worldPos)

        VirtualInputManager:SendMouseMoveEvent(screenPt.X - 2, screenPt.Y - 2, game)
        RunService.RenderStepped:Wait()
        VirtualInputManager:SendMouseMoveEvent(screenPt.X, screenPt.Y, game)
        RunService.RenderStepped:Wait()

        VirtualInputManager:SendMouseButtonEvent(screenPt.X, screenPt.Y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(screenPt.X, screenPt.Y, 0, false, game, 1)
        task.wait(0.09)
    end)

    pcall(function()
        cam.CameraType = prevCamType
        cam.CFrame = prevCamCFrame
        if S.RayfieldScreenGui and wasGuiEnabled ~= nil then
            S.RayfieldScreenGui.Enabled = wasGuiEnabled
        end
    end)

    return true
end

function Fn.checkSpawnReplyReason(res)
    local msg = ""
    if type(res) == "string" then
        msg = res:lower()
    elseif type(res) == "table" then
        msg = tostring(res.message or res.error or res.msg or ""):lower()
    end
    if msg == "" then return nil end
    if msg:find("money") or msg:find("yen") or msg:find("cash") or msg:find("afford") or msg:find("enough") or msg:find("resource") then
        return "insufficient_yen"
    elseif msg:find("max") or msg:find("limit") then
        return "max_cap"
    end
    return nil
end

function Fn.invokeSpawnUnitVerified(spawnRemote, unitInfo, spawnCFrame)
    if not spawnCFrame then return false, "invalid_spot" end

    local uuid = type(unitInfo) == "table" and unitInfo.uuid or tostring(unitInfo)
    local slotIndex = type(unitInfo) == "table" and unitInfo.slotIndex or 1
    local equipped = Fn.getEquippedUnitsInfo()
    local matchedEquipped = nil
    local activeUUID = uuid
    for _, eq in ipairs(equipped) do
        if eq.uuid == uuid then
            matchedEquipped = eq
            break
        end
    end
    if not matchedEquipped and equipped[slotIndex] then
        matchedEquipped = equipped[slotIndex]
        activeUUID = matchedEquipped.uuid
    end

    local beforeYen = Fn.getCurrentYen()
    local slotCost = (matchedEquipped and matchedEquipped.cost) or (type(unitInfo) == "table" and unitInfo.cost) or 0
    if beforeYen > 0 and slotCost > 0 and beforeYen < slotCost then
        return false, "insufficient_yen"
    end

    local beforeOwned = Fn.countMyPlacedUnits()
    local beforeAll = Fn.countAllPlacedUnits()
    local prevModels = {}
    local unitsFolder = Fn.getUnitsFolder()
    if unitsFolder then
        for _, m in ipairs(unitsFolder:GetChildren()) do
            if m:IsA("Model") then prevModels[m] = true end
        end
    end

    local function confirmedPlaced()
        if Fn.countMyPlacedUnits() > beforeOwned then return true end
        local afterYen = Fn.getCurrentYen()
        if beforeYen > 0 and afterYen < beforeYen and Fn.countAllPlacedUnits() > beforeAll then
            return true
        end
        if Fn.hasNewUnitNearPosition(spawnCFrame.Position, 7.5, prevModels) then
            return true
        end
        return false
    end

    local useHotbar = (matchedEquipped and matchedEquipped.useHotbarKey) or activeUUID:match("^SLOT_")

    if not useHotbar and spawnRemote and activeUUID ~= "" and not activeUUID:match("^SLOT_") then
        local ok, res = pcall(function()
            if spawnRemote:IsA("RemoteFunction") then
                return spawnRemote:InvokeServer(activeUUID, spawnCFrame)
            elseif spawnRemote:IsA("RemoteEvent") then
                spawnRemote:FireServer(activeUUID, spawnCFrame)
                return nil
            end
        end)
        task.wait(0.2)
        if confirmedPlaced() then
            return true, "none"
        end
        if ok then
            local reason = Fn.checkSpawnReplyReason(res)
            if reason then return false, reason end
        end

        local ok2, res2 = pcall(function()
            if spawnRemote:IsA("RemoteFunction") then
                return spawnRemote:InvokeServer(activeUUID, spawnCFrame, false)
            elseif spawnRemote:IsA("RemoteEvent") then
                spawnRemote:FireServer(activeUUID, spawnCFrame, false)
                return nil
            end
        end)
        task.wait(0.2)
        if confirmedPlaced() then
            return true, "none"
        end
        if ok2 then
            local reason2 = Fn.checkSpawnReplyReason(res2)
            if reason2 then return false, reason2 end
        end
    end

    local clickTargetInfo = matchedEquipped or { slotIndex = slotIndex }
    Fn.placeViaHotbarAndClick(clickTargetInfo, spawnCFrame.Position)
    task.wait(0.2)
    if confirmedPlaced() then
        return true, "none"
    end

    return false, "invalid_spot"
end

function Fn.findNearestOwnedUnit(posTable, maxDist)
    local unitsFolder = Fn.getUnitsFolder()
    if not unitsFolder or type(posTable) ~= "table" then return nil end
    local targetVec = Vector3.new(posTable[1], posTable[2], posTable[3])
    local closestModel, bestDist = nil, maxDist or 6.5
    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        if unitModel:IsA("Model") and Fn.isOwnedByLocalPlayer(unitModel) then
            local dist = (unitModel:GetPivot().Position - targetVec).Magnitude
            if dist <= bestDist then
                bestDist = dist
                closestModel = unitModel
            end
        end
    end
    return closestModel
end

function Fn.runMacroPlaybackEngine()
    if not Fn.isInstanceAlive() or not Config.PlayMacroEnabled then return end
    if #S.RecordedActions == 0 then
        Fn.updateMacroRunUI("• idle (no steps)")
        return
    end

    if S.PlaybackStartTime == 0 then
        S.PlaybackStartTime = os.clock()
    end

    local c2s = Fn.getEndpoints()
    if not c2s then return end

    local step = S.RecordedActions[S.PlaybackStepIndex]
    if not step then
        Fn.updateMacroRunUI("• complete")
        Fn.updateInGameStatus(string.format("Macro Complete (%d / %d)", #S.RecordedActions, #S.RecordedActions))
        return
    end

    local mode = Config.PlayMacroBy or "Money"
    local requiredYen = tonumber(step.Yen) or 0
    local currentYen = Fn.getCurrentYen()

    if mode == "Money" then
        if requiredYen > 0 and currentYen < requiredYen then
            Fn.updateMacroRunUI(string.format("• waiting Yen (%d/%d)", currentYen, requiredYen))
            Fn.updateInGameStatus(string.format("Macro Step %d/%d — Waiting Yen (%d / %d)", S.PlaybackStepIndex, #S.RecordedActions, currentYen, requiredYen))
            return
        end
    elseif mode == "Time" then
        local elapsed = os.clock() - S.PlaybackStartTime
        local targetTime = tonumber(step.Time) or 0
        if elapsed < targetTime then
            Fn.updateMacroRunUI(string.format("• waiting %.1fs", targetTime - elapsed))
            Fn.updateInGameStatus(string.format("Macro Step %d/%d — Next in %.1fs", S.PlaybackStepIndex, #S.RecordedActions, targetTime - elapsed))
            return
        end
    elseif mode == "Wave" then
        local targetWave = tonumber(step.Wave) or 0
        if Fn.getCurrentWave() < targetWave then
            Fn.updateMacroRunUI(string.format("• waiting Wave %d", targetWave))
            Fn.updateInGameStatus(string.format("Macro Step %d/%d — Waiting Wave %d", S.PlaybackStepIndex, #S.RecordedActions, targetWave))
            return
        end
        if requiredYen > 0 and currentYen < requiredYen then
            Fn.updateMacroRunUI(string.format("• waiting Yen (%d/%d)", currentYen, requiredYen))
            return
        end
    end

    Fn.updateMacroRunUI("• playing")

    if step.Action == "Place" then
        local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")
        local cf = Fn.deserializeCFrame(step.CFrame)
        local placedOk, failKind = Fn.invokeSpawnUnitVerified(spawnRemote, {
            uuid = step.UnitUUID,
            slotIndex = step.SlotIndex or 1
        }, cf)

        if placedOk then
            S.PlaybackStepIndex += 1
            Fn.updateMacroStepsPreview()
            Fn.updateInGameStatus(string.format("Macro Placed Step %d/%d (%s)", S.PlaybackStepIndex - 1, #S.RecordedActions, tostring(step.UnitName or "Unit")))
            task.wait(0.2)
        elseif failKind == "insufficient_yen" then
            Fn.updateMacroRunUI("• waiting for Yen")
        end

    elseif step.Action == "Upgrade" then
        local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
        local unitModel = Fn.findNearestOwnedUnit(step.Position, 7.0)
        if upgradeRemote and unitModel then
            local ok = pcall(function()
                if upgradeRemote:IsA("RemoteFunction") then upgradeRemote:InvokeServer(unitModel)
                else upgradeRemote:FireServer(unitModel) end
            end)
            if ok then
                S.PlaybackStepIndex += 1
                Fn.updateMacroStepsPreview()
                Fn.updateInGameStatus(string.format("Macro Upgraded Step %d/%d", S.PlaybackStepIndex - 1, #S.RecordedActions))
                task.wait(0.25)
            end
        else
            S.PlaybackStepIndex += 1
            Fn.updateMacroStepsPreview()
        end

    elseif step.Action == "Sell" then
        local sellRemote = c2s:FindFirstChild("sell_unit_ingame") or c2s:FindFirstChild("sell_unit")
        local unitModel = Fn.findNearestOwnedUnit(step.Position, 7.0)
        if sellRemote and unitModel then
            pcall(function()
                if sellRemote:IsA("RemoteFunction") then sellRemote:InvokeServer(unitModel)
                else sellRemote:FireServer(unitModel) end
            end)
        end
        S.PlaybackStepIndex += 1
        Fn.updateMacroStepsPreview()
    else
        S.PlaybackStepIndex += 1
        Fn.updateMacroStepsPreview()
    end
end

function Fn.areAllEquippedSlotsFinished(equippedUnits)
    local activeConfiguredSlots = 0
    for _, unitInfo in ipairs(equippedUnits) do
        local slotIdx = unitInfo.slotIndex
        local targetMax = math.floor(tonumber(Config.SlotMaxUnits[slotIdx]) or 0)
        if targetMax > 0 then
            activeConfiguredSlots += 1
            local placed = S.smartPlacedCounts[slotIdx] or 0
            if placed < targetMax and not S.slotCappedInGame[slotIdx] then
                return false
            end
        end
    end
    return activeConfiguredSlots > 0
end

function Fn.lockAllRemainingSlots()
    S.allUnitsPlacedLocked = true
    for i = 1, 6 do
        S.slotCappedInGame[i] = true
    end
end

function Fn.runAutoUpgrades(c2s)
    if not Config.AutoUpgrade or Fn.getCurrentWave() > Config.MaxUpgradeWave then return end
    local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
    local unitsFolder = Fn.getUnitsFolder()
    if upgradeRemote and unitsFolder then
        for _, unitModel in ipairs(unitsFolder:GetChildren()) do
            if not Fn.isInstanceAlive() or Config.Paused or not Config.AutoUpgrade then return end
            if unitModel:IsA("Model") and Fn.isOwnedByLocalPlayer(unitModel) then
                pcall(function()
                    if upgradeRemote:IsA("RemoteFunction") then upgradeRemote:InvokeServer(unitModel)
                    elseif upgradeRemote:IsA("RemoteEvent") then upgradeRemote:FireServer(unitModel) end
                end)
                task.wait(0.15)
            end
        end
    end
end

function Fn.runSmartPathPlacement()
    if not Fn.isInstanceAlive() then return end
    local c2s = Fn.getEndpoints()
    if not c2s then
        Fn.updateInGameStatus("Waiting for stage to load...")
        return
    end

    local waypoints, pathSource = Fn.getActiveMapWaypoints(false)
    if not waypoints or #waypoints < 2 then
        Fn.updateInGameStatus("Scanning map path (" .. tostring(pathSource) .. ")...")
        Fn.updatePathDiagUI()
        return
    end

    local pointOnPath, forwardDir = Fn.getExactPointAtPathPercent(waypoints, S.activePathPercent)
    if not pointOnPath then return end

    local testGroundCFrame, _, testBlockReason, exactRoadAnchor = Fn.findBestPocketPositionAtPoint(pointOnPath, forwardDir, false)
    local testHillCFrame = nil
    if not testGroundCFrame then
        testHillCFrame = Fn.findBestPocketPositionAtPoint(pointOnPath, forwardDir, true)
    end

    Fn.updateSmartPathMarker(exactRoadAnchor or pointOnPath)
    Fn.updatePathDiagUI()

    if not Config.AutoPlace then
        Fn.updateInGameStatus(string.format(
            "Auto-Place OFF — %s",
            Config.AutoUpgrade and "Auto-Upgrade ON" or "Auto-Upgrade OFF"
        ))
        Fn.runAutoUpgrades(c2s)
        return
    end

    local equippedUnits = Fn.getEquippedUnitsInfo()
    Fn.syncPlacedCountsWithField(equippedUnits)

    if S.allUnitsPlacedLocked then
        local onField = Fn.countMyPlacedUnits()
        Fn.updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            onField,
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
        Fn.runAutoUpgrades(c2s)
        return
    end

    if Fn.areAllEquippedSlotsFinished(equippedUnits) then
        S.allUnitsPlacedLocked = true
        Fn.updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            Fn.countMyPlacedUnits(),
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
        Fn.runAutoUpgrades(c2s)
        return
    end

    if not testGroundCFrame and not testHillCFrame then
        S.anchorConsecutiveBlocked += 1
        if S.anchorConsecutiveBlocked >= 2 then
            S.anchorConsecutiveBlocked = 0
            local oldPct = S.activePathPercent
            local newPct = Fn.stepDownPathPercentOnCrowded()
            local reasonLabel = (testBlockReason == "other_player") and "Occupied"
                or ((testBlockReason == "bridge_or_water") and "Bridge/Water" or "Blocked")
            Fn.updateInGameStatus(string.format("%s at %d%% -> %d%%", reasonLabel, oldPct, newPct))
            local newPt = Fn.getExactPointAtPathPercent(waypoints, S.activePathPercent)
            if newPt then
                Fn.updateSmartPathMarker(newPt)
            end
        end
        return
    else
        S.anchorConsecutiveBlocked = 0
    end

    local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")
    local stepDownQueued = false

    for _, unitInfo in ipairs(equippedUnits) do
        if not Fn.isInstanceAlive() or Config.Paused or not Config.AutoPlace or S.allUnitsPlacedLocked then break end

        if Fn.didGameShowMaxCapAlert() and Fn.countMyPlacedUnits() > 0 then
            Fn.lockAllRemainingSlots()
            break
        end

        local slotIdx = unitInfo.slotIndex
        local targetMax = math.floor(tonumber(Config.SlotMaxUnits[slotIdx]) or 0)
        S.smartPlacedCounts[slotIdx] = S.smartPlacedCounts[slotIdx] or 0

        local lastAttempt = S.slotLastAttemptTime[slotIdx] or 0
        local cooldownReady = (os.clock() - lastAttempt) >= 0.45

        if targetMax > 0 and S.smartPlacedCounts[slotIdx] < targetMax and not S.slotCappedInGame[slotIdx] and cooldownReady then
            S.slotLastAttemptTime[slotIdx] = os.clock()

            local wantHill = unitInfo.isHill or (S.slotHillOverrides[slotIdx] == true)
            local spawnCFrame, placedOnCliff = Fn.findBestPocketPositionAtPoint(pointOnPath, forwardDir, wantHill)

            if not spawnCFrame then
                spawnCFrame, placedOnCliff = Fn.findBestPocketPositionAtPoint(pointOnPath, forwardDir, not wantHill)
            end

            if not spawnCFrame then
                stepDownQueued = true
                Fn.updateInGameStatus(string.format("No Spot for Slot %d @ %d%% — trying next", slotIdx, S.activePathPercent))
            else
                Fn.updateInGameStatus(string.format(
                    "%d%% — Slot %d (%d/%d) [%s]",
                    S.activePathPercent,
                    slotIdx,
                    S.smartPlacedCounts[slotIdx] + 1,
                    targetMax,
                    placedOnCliff and "Cliff" or "Ground"
                ))

                local placedOk, failKind = Fn.invokeSpawnUnitVerified(spawnRemote, unitInfo, spawnCFrame)
                if placedOk then
                    S.smartPlacedCounts[slotIdx] += 1
                    S.slotConsecutiveFailsAfterPlace[slotIdx] = 0
                    S.slotSpotFails[slotIdx] = 0
                    S.slotHillOverrides[slotIdx] = placedOnCliff
                    Fn.updateInGameStatus(string.format(
                        "Placed Slot %d (%d/%d) [%s] @ %d%%",
                        slotIdx,
                        S.smartPlacedCounts[slotIdx],
                        targetMax,
                        placedOnCliff and "Cliff" or "Ground",
                        S.activePathPercent
                    ))
                    task.wait(0.2)
                elseif failKind == "insufficient_yen" then
                    Fn.updateInGameStatus(string.format(
                        "Waiting for Yen — Slot %d (%d/%d)",
                        slotIdx,
                        S.smartPlacedCounts[slotIdx],
                        targetMax
                    ))
                elseif failKind == "max_cap" then
                    S.slotCappedInGame[slotIdx] = true
                    Fn.updateInGameStatus(string.format("Slot %d capped (max limit)", slotIdx))
                else
                    local spotFailCount = Fn.recordRejectedCoord(spawnCFrame.Position)
                    S.slotSpotFails[slotIdx] = (S.slotSpotFails[slotIdx] or 0) + 1

                    if S.slotSpotFails[slotIdx] >= 2 then
                        S.slotHillOverrides[slotIdx] = not wantHill
                        S.slotSpotFails[slotIdx] = 0
                    end

                    if spotFailCount >= 2 then
                        stepDownQueued = true
                    end

                    if S.smartPlacedCounts[slotIdx] >= 1 then
                        S.slotConsecutiveFailsAfterPlace[slotIdx] = (S.slotConsecutiveFailsAfterPlace[slotIdx] or 0) + 1
                        if S.slotConsecutiveFailsAfterPlace[slotIdx] >= 5 and Fn.didGameShowMaxCapAlert() then
                            S.slotCappedInGame[slotIdx] = true
                        end
                    end
                end
            end
        end
    end

    if stepDownQueued and not Fn.areAllEquippedSlotsFinished(equippedUnits) then
        local oldPct = S.activePathPercent
        local newPct = Fn.stepDownPathPercentOnCrowded()
        Fn.updateInGameStatus(string.format("Stepped path %d%% -> %d%%", oldPct, newPct))
    end

    if Fn.areAllEquippedSlotsFinished(equippedUnits) then
        S.allUnitsPlacedLocked = true
        Fn.updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            Fn.countMyPlacedUnits(),
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
    end

    Fn.runAutoUpgrades(c2s)
end

function Fn.scrapeMatchSummary()
    local outcome, rewardsList = "Match Completed", {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and Fn.isGuiActuallyVisible(obj) and obj.Text ~= "" then
            local lower = obj.Text:lower()
            if lower == "victory" or lower == "defeat" or lower:find("stage cleared") then
                outcome = obj.Text
            elseif obj.Text:match("^%+%d+") or lower:find("gems") or lower:find("gold") or lower:find("exp") or lower:find("pearl") then
                if #obj.Text <= 40 then table.insert(rewardsList, obj.Text) end
            end
        end
    end
    return outcome, (#rewardsList > 0) and table.concat(rewardsList, ", ") or "Standard Stage Rewards"
end

function Fn.checkReplayScreen()
    if not Fn.isInstanceAlive() then return end
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextButton") and Fn.isGuiActuallyVisible(obj) then
            local txt = obj.Text:lower()
            if txt == "replay" or txt:find("play again") then
                if not S.matchEndReported then
                    S.matchEndReported = true
                    S.TotalRunsCompleted += 1
                    local durationSec = math.floor(os.clock() - S.MatchStartTime)
                    local outcome, rewards = Fn.scrapeMatchSummary()

                    if Config.NotifyMatchEnd then
                        local embedColor = outcome:lower():find("defeat") and 15158332 or 3447003
                        task.spawn(Fn.sendDiscordWebhook,
                            "Anime Adventures — " .. outcome,
                            "Run #" .. tostring(S.TotalRunsCompleted) .. " has finished.",
                            embedColor,
                            {
                                { name = "AFK Mode", value = Config.ActiveFarmMode, inline = true },
                                { name = "Wave Reached", value = tostring(Fn.getCurrentWave()), inline = true },
                                { name = "Clear Time", value = string.format("%dm %02ds", math.floor(durationSec / 60), durationSec % 60), inline = true },
                                { name = "Detected Rewards", value = rewards, inline = false }
                            }
                        )
                    end
                end

                if Config.AutoReplay then
                    Fn.resetSmartPlacementTracking()
                    S.cachedMapWaypoints = nil
                    S.cachedPathPriority = 99
                    S.liveEnemyTrail = {}
                    S.bestLiveEnemyTrail = {}
                    S.trackedEnemyModel = nil
                    Fn.destroyPathLine()
                    S.PlaybackStepIndex = 1
                    S.PlaybackStartTime = 0
                    S.MatchStartTime = os.clock()
                    Fn.updateMacroStepsPreview()
                    Fn.clickGuiButton(obj)
                    task.wait(3)
                else
                    Fn.updateInGameStatus("Match Ended — Auto-Replay OFF")
                end
                break
            end
        end
    end
end

function Fn.runAutoLobbyLoop()
    while Fn.isInstanceAlive() do
        if not Config.Paused and not S.solvingCaptcha then
            local inLobby = Fn.isInLobby()
            local mode = Config.ActiveFarmMode

            if not inLobby then
                S.macroEquipDoneThisLobby = false
                Fn.updateLobbyStatus("In Defense Stage")
            else
                if Config.EquipMacroUnits and not S.macroEquipDoneThisLobby then
                    S.macroEquipDoneThisLobby = true
                    task.spawn(Fn.equipMacroUnitsInLobby)
                end

                if mode == "Summer Event" then
                    Fn.executeSummerEventStep(false)
                    task.wait(2.0)
                elseif mode == "Misty Village" then
                    if Fn.isPortalPromptVisible() then
                        Fn.executePortalQueueMode("Misty Village", Config.QueueMode)
                        task.wait(2.5)
                    elseif Fn.teleportToKeywordPortal("misty", "Misty Village") then
                        task.wait(0.85)
                        Fn.executePortalQueueMode("Misty Village", Config.QueueMode)
                        task.wait(2.5)
                    end
                elseif mode == "Infinity Mansion" then
                    if Fn.isPortalPromptVisible() then
                        Fn.executePortalQueueMode("Infinity Mansion", Config.QueueMode)
                        task.wait(2.5)
                    elseif Fn.teleportToKeywordPortal("mansion", "Infinity Mansion") then
                        task.wait(0.85)
                        Fn.executePortalQueueMode("Infinity Mansion", Config.QueueMode)
                        task.wait(2.5)
                    end
                elseif mode == "Inventory Portal" then
                    Fn.openAndStartInventoryPortal()
                    task.wait(4.0)
                elseif mode == "Standard Lobby" then
                    local pod = Fn.findTargetPod(Config.TargetZone)
                    if pod then
                        Fn.updateLobbyStatus("Standard Lobby — Joining " .. Config.TargetZone)
                        Fn.teleportToPart(pod)
                        task.wait(0.8)
                        if Fn.isInstanceAlive() and Fn.isInLobby() then
                            Fn.selectStageAndStart()
                        end
                        task.wait(5.0)
                    end
                else
                    Fn.updateLobbyStatus("Stage Only Mode — Waiting in Lobby")
                end
            end
        elseif Config.Paused then
            Fn.updateLobbyStatus("PAUSED")
        end
        task.wait(1.0)
    end
end

function Fn.runMatchLoop()
    while Fn.isInstanceAlive() do
        local inMatchNow = Fn.isInActiveMatch()

        if inMatchNow and not S.wasInMatchLastTick then
            Fn.resetSmartPlacementTracking()
            S.cachedMapWaypoints = nil
            S.cachedPathPriority = 99
            S.liveEnemyTrail = {}
            S.bestLiveEnemyTrail = {}
            S.trackedEnemyModel = nil
            Fn.destroyPathLine()
            S.PlaybackStepIndex = 1
            S.PlaybackStartTime = 0
            S.MatchStartTime = os.clock()
            Fn.updateMacroStepsPreview()
        end
        S.wasInMatchLastTick = inMatchNow

        if inMatchNow then
            Fn.sampleLiveEnemyPath()
            Fn.applyMacroMapsForCurrentStage()
        else
            Fn.destroyPathMarker()
        end

        if not Config.Paused and not Config.RecordMacroEnabled and inMatchNow and not S.solvingCaptcha then
            if Config.PlayMacroEnabled and #S.RecordedActions > 0 then
                Fn.runMacroPlaybackEngine()
            else
                Fn.runSmartPathPlacement()
            end
            Fn.checkReplayScreen()
        elseif Config.RecordMacroEnabled and inMatchNow then
            Fn.updateMacroRunUI("• recording")
            Fn.updateInGameStatus(string.format("Recording Macro (%d steps)...", #S.RecordedActions))
        elseif Config.Paused then
            Fn.destroyPathMarker()
            Fn.updateInGameStatus("PAUSED")
        end
        task.wait(Config.MacroLoopDelay)
    end
end

function Fn.runMatchPromptsLoop()
    while Fn.isInstanceAlive() do
        if not Config.Paused and not S.solvingCaptcha and Fn.isInActiveMatch() then
            if Config.AutoVoteStart then
                Fn.handleAutoVoteStart()
            end
            if Config.AutoSummerCards then
                Fn.handleSummerWaveCards()
            end
        end
        task.wait(0.3)
    end
end

-- ============================================================================
-- 10. RAYFIELD UI INITIALIZATION
-- ============================================================================
Fn.loadMapAssignmentsFromDisk()

local Rayfield
do
    local ok1, body1 = pcall(function() return game:HttpGet("https://sirius.menu/rayfield") end)
    if ok1 and type(body1) == "string" and #body1 > 500 then
        local fn1 = loadstring(body1)
        if fn1 then Rayfield = fn1() end
    end
    if not Rayfield then
        local ok2, body2 = pcall(function() return game:HttpGet("https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua") end)
        if ok2 and type(body2) == "string" and #body2 > 500 then
            local fn2 = loadstring(body2)
            if fn2 then Rayfield = fn2() end
        end
    end
    if not Rayfield then
        warn("[AA Unified Hub " .. SCRIPT_VERSION .. "] Failed to fetch Rayfield UI library from both mirrors.")
        return
    end
end
if not Fn.isInstanceAlive() then return end

local Window = Rayfield:CreateWindow({
    Name = "Anime Adventures | Unified Hub " .. SCRIPT_VERSION,
    LoadingTitle = "Anime Adventures Hub " .. SCRIPT_VERSION,
    LoadingSubtitle = SCRIPT_VERSION .. " — Precision Smart Path & Slot Sync...",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = ROOT_FOLDER,
        FileName = "MainConfig"
    },
    KeySystem = false
})
S.RayfieldInstance = Rayfield

for _, container in ipairs({ CoreGui, PlayerGui }) do
    pcall(function()
        for _, gui in ipairs(container:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name:lower():find("rayfield") then
                S.RayfieldScreenGui = gui
                break
            end
        end
    end)
    if S.RayfieldScreenGui then break end
end

S.resizingRayfieldMain = false
function Fn.applyRayfieldWindowScale()
    if not S.RayfieldScreenGui then return end
    local mainFrame = S.RayfieldScreenGui:FindFirstChild("Main")
    if not mainFrame or not mainFrame:IsA("Frame") then return end

    local scaleVal = math.clamp(tonumber(Config.UIScale) or 1.1, 0.8, 1.6)
    local uiScaleObj = mainFrame:FindFirstChild("HubCustomUIScale")
    if not uiScaleObj then
        uiScaleObj = Instance.new("UIScale")
        uiScaleObj.Name = "HubCustomUIScale"
        uiScaleObj.Parent = mainFrame
    end
    uiScaleObj.Scale = scaleVal

    if Config.ExpandUIWindow and mainFrame.Size.Y.Offset >= 220 then
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local maxW = math.max(480, math.floor((vp.X * 0.88) / scaleVal))
        local maxH = math.max(280, math.floor((vp.Y * 0.84) / scaleVal))
        local targetW = math.clamp(620, 480, maxW)
        local targetH = math.clamp(410, 280, maxH)

        if math.abs(mainFrame.Size.X.Offset - targetW) > 4 or math.abs(mainFrame.Size.Y.Offset - targetH) > 4 then
            S.resizingRayfieldMain = true
            mainFrame.Size = UDim2.new(0, targetW, 0, targetH)
            if mainFrame.AnchorPoint.X == 0.5 and mainFrame.AnchorPoint.Y == 0.5 then
                mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
            end
            task.defer(function()
                S.resizingRayfieldMain = false
            end)
        end
    end
end

if S.RayfieldScreenGui then
    local mainFrame = S.RayfieldScreenGui:FindFirstChild("Main")
    if mainFrame and mainFrame:IsA("Frame") then
        Fn.trackConnection(mainFrame:GetPropertyChangedSignal("Size"):Connect(function()
            if S.resizingRayfieldMain then return end
            task.defer(Fn.applyRayfieldWindowScale)
        end))
    end
    local cam = workspace.CurrentCamera
    if cam then
        Fn.trackConnection(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            Fn.applyRayfieldWindowScale()
        end))
    end
    task.defer(Fn.applyRayfieldWindowScale)
    task.delay(0.4, Fn.applyRayfieldWindowScale)
end

-- ============================================================================
-- TAB 1: HOME (STATUS, STATS & QUICK ACTIONS — NO ANNOUNCEMENTS)
-- ============================================================================
local HomeTab = Window:CreateTab("Home", 4483362458)

HomeTab:CreateSection("Status")
S.HomeStatusTopLabel = HomeTab:CreateLabel(SCRIPT_VERSION .. "  |  Session: 0m 00s  |  Features On: 6 / 9  |  State: Running")
S.HomeStatusPerfLabel = HomeTab:CreateLabel("FPS: 60  |  Ping: 0 ms  |  Players: 1 / 12")
S.LobbyStatusLabel = HomeTab:CreateLabel("Lobby Status: Initializing...")
S.InGameStatusLabel = HomeTab:CreateLabel("Match Status: Ready (" .. SCRIPT_VERSION .. ")")

HomeTab:CreateSection("Stats")
S.HomeStatsLabel = HomeTab:CreateLabel("Runs: 0  |  Wave: 0  |  Units Placed: 0  |  Macro Steps: 0")

HomeTab:CreateSection("Quick Actions")

HomeTab:CreateToggle({
    Name = "Pause All Automation",
    CurrentValue = false,
    Callback = function(Value)
        Config.Paused = Value
        if not Value and Fn.isInLobby() and Config.ActiveFarmMode == "Summer Event" then
            task.spawn(Fn.executeSummerEventStep, true)
        end
    end
})

HomeTab:CreateButton({
    Name = "Load Last Config",
    Callback = function()
        pcall(function()
            Rayfield:LoadConfiguration()
        end)
        Fn.loadMapAssignmentsFromDisk()
        Fn.refreshAllMacroDropdowns(Config.SelectedMacroName)
        Fn.updateOtherMapsAssignedUI()
        S.activePathPercent = Config.PathPercent
        Fn.updateInGameStatus("Loaded saved configuration")
    end
})

HomeTab:CreateButton({
    Name = "Unlock / Re-Place Units Now",
    Callback = function()
        S.allUnitsPlacedLocked = false
        S.slotCappedInGame = {}
        S.slotConsecutiveFailsAfterPlace = {}
        S.slotSpotFails = {}
        S.rejectedPocketCoords = {}
        S.anchorConsecutiveBlocked = 0
        Fn.updateInGameStatus("Placement unlocked — re-checking slots")
    end
})

HomeTab:CreateButton({
    Name = "Rejoin Server",
    Callback = function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end
})

HomeTab:CreateButton({
    Name = "Server Hop",
    Callback = function()
        Fn.updateLobbyStatus("Searching for an open server...")
        if not Fn.serverHopPublic() then
            Fn.updateLobbyStatus("No open servers found — try again")
        end
    end
})

HomeTab:CreateButton({
    Name = "Copy Loader Script",
    Callback = function()
        if setclipboard then
            setclipboard(string.format('loadstring(game:HttpGet("%s?v=" .. tostring(os.time())))()', GITHUB_RAW_URL))
            Fn.updateInGameStatus("Copied loader script to clipboard")
        end
    end
})

-- ============================================================================
-- TAB 2: MACRO — RECORD / PLAY (FILES, RUN, STEPS, SHARE)
-- ============================================================================
local MacroTab = Window:CreateTab("Macro: Record / Play", 4483362458)

MacroTab:CreateSection("Files")

S.MacroDropdownMain = MacroTab:CreateDropdown({
    Name = "Macro",
    Options = Fn.getMacroDropdownOptions(false),
    CurrentOption = { Config.SelectedMacroName },
    MultipleOptions = false,
    Callback = function(Options)
        local picked = Options[1]
        Config.SelectedMacroName = picked
        if picked and picked ~= "--" then
            Config.MacroNameInput = picked
            Fn.loadMacroFromFile(picked)
        else
            S.RecordedActions = {}
            S.PlaybackStepIndex = 1
            Fn.updateMacroStepsPreview()
        end
    end
})

MacroTab:CreateInput({
    Name = "Name",
    CurrentValue = Config.MacroNameInput,
    PlaceholderText = "new macro name",
    RemoveTextAfterFocusLost = false,
    Callback = function(Text)
        Config.MacroNameInput = Text
    end
})

MacroTab:CreateButton({
    Name = "Create",
    Callback = function()
        local targetName = Fn.sanitizeMacroName(Config.MacroNameInput)
        if targetName == "" then
            targetName = "macro_" .. tostring(#Fn.getSavedMacroFiles() + 1)
            Config.MacroNameInput = targetName
        end
        local ok, savedName = Fn.saveMacroToFile(targetName, S.RecordedActions)
        if ok then
            Config.SelectedMacroName = savedName
            Fn.refreshAllMacroDropdowns(savedName)
            Fn.updateMacroStepsPreview()
            Fn.updateInGameStatus("Created & saved macro '" .. savedName .. "'")
        end
    end
})

MacroTab:CreateButton({
    Name = "Delete",
    Callback = function()
        local toDelete = (Config.SelectedMacroName ~= "--" and Config.SelectedMacroName) or Config.MacroNameInput
        if Fn.deleteMacroFile(toDelete) then
            Fn.updateInGameStatus("Deleted macro '" .. tostring(toDelete) .. "'")
        end
    end
})

MacroTab:CreateButton({
    Name = "Refresh List",
    Callback = function()
        Fn.refreshAllMacroDropdowns(Config.SelectedMacroName)
        Fn.updateMacroStepsPreview()
        Fn.updateInGameStatus("Refreshed macro list")
    end
})

MacroTab:CreateSection("Run")

MacroTab:CreateToggle({
    Name = "Record Macro",
    CurrentValue = false,
    Callback = function(Value)
        Config.RecordMacroEnabled = Value
        if Value then
            Config.PlayMacroEnabled = false
            S.RecordedActions = {}
            S.PlaybackStepIndex = 1
            S.recordStartTime = os.clock()
            Fn.updateMacroStepsPreview()
            Fn.updateMacroRunUI("• recording")
            Fn.updateInGameStatus("Recording macro actions...")
        else
            Fn.updateMacroRunUI("• idle")
            Fn.updateMacroStepsPreview()
            local autoName = Fn.sanitizeMacroName(Config.MacroNameInput)
            if autoName ~= "" and #S.RecordedActions > 0 then
                Fn.saveMacroToFile(autoName, S.RecordedActions)
                Config.SelectedMacroName = autoName
                Fn.refreshAllMacroDropdowns(autoName)
            end
        end
    end
})

MacroTab:CreateToggle({
    Name = "Play Macro",
    CurrentValue = Config.PlayMacroEnabled,
    Flag = "PlayMacroEnabled",
    Callback = function(Value)
        Config.PlayMacroEnabled = Value
        if Value then
            Config.RecordMacroEnabled = false
            S.PlaybackStepIndex = 1
            S.PlaybackStartTime = os.clock()
            Fn.updateMacroRunUI("• playing")
        else
            Fn.updateMacroRunUI("• idle")
        end
    end
})

MacroTab:CreateToggle({
    Name = "Equip Macro Units",
    CurrentValue = Config.EquipMacroUnits,
    Flag = "EquipMacroUnits",
    Callback = function(Value)
        Config.EquipMacroUnits = Value
        if Value and Fn.isInLobby() then
            task.spawn(Fn.equipMacroUnitsInLobby)
        end
    end
})

MacroTab:CreateDropdown({
    Name = "Play By",
    Options = { "Money", "Time", "Wave" },
    CurrentOption = { Config.PlayMacroBy },
    MultipleOptions = false,
    Flag = "PlayMacroBy",
    Callback = function(Options)
        Config.PlayMacroBy = Options[1]
    end
})

S.MacroStateLabel = MacroTab:CreateLabel("Macro: • idle")
S.MacroStepProgressLabel = MacroTab:CreateLabel("Step: 0 / 0")

MacroTab:CreateSection("Steps")
S.MacroStepsCountLabel = MacroTab:CreateLabel("Picked macro: --  (0 rows)")
S.MacroStepsListLabel = MacroTab:CreateLabel("#  |  Action  |  Unit  |  Info  |  Yen\nno steps")

MacroTab:CreateSection("Share")

MacroTab:CreateInput({
    Name = "Import",
    CurrentValue = "",
    PlaceholderText = "macro JSON or a link",
    RemoveTextAfterFocusLost = false,
    Callback = function(Text)
        Config.ImportMacroInput = Text
    end
})

MacroTab:CreateButton({
    Name = "Import (saves under Name)",
    Callback = function()
        local ok, msg = Fn.importMacroFromTextOrUrl(Config.ImportMacroInput, Config.MacroNameInput)
        if ok then
            Fn.updateInGameStatus("Imported macro '" .. msg .. "' (" .. #S.RecordedActions .. " rows)")
        else
            Fn.updateInGameStatus("Import failed: " .. tostring(msg))
        end
    end
})

MacroTab:CreateButton({
    Name = "Copy Picked Macro",
    Callback = function()
        if setclipboard and #S.RecordedActions > 0 then
            setclipboard(HttpService:JSONEncode(S.RecordedActions))
            Fn.updateInGameStatus("Copied macro JSON to clipboard (" .. #S.RecordedActions .. " rows)")
        else
            Fn.updateInGameStatus("No macro steps to copy")
        end
    end
})

-- ============================================================================
-- TAB 3: MACRO — MACRO MAPS (STORY MAPS, INFINITE MAPS, OTHER MAPS)
-- ============================================================================
local MacroMapsTab = Window:CreateTab("Macro: Maps", 4483362458)

MacroMapsTab:CreateSection("Story Maps")

MacroMapsTab:CreateToggle({
    Name = "Use Macro Maps",
    CurrentValue = Config.UseMacroMaps,
    Flag = "UseMacroMaps",
    Callback = function(Value)
        Config.UseMacroMaps = Value
        if Value and Fn.isInActiveMatch() then
            S.lastAutoMappedStage = ""
            Fn.applyMacroMapsForCurrentStage()
        end
    end
})

S.noneMacroOpts = Fn.getMacroDropdownOptions(true)

for _, mapName in ipairs(STORY_MAPS_LIST) do
    local capturedMap = mapName
    local initialChoice = MapAssignments.Story[capturedMap] or "None"
    S.StoryMapDropdowns[capturedMap] = MacroMapsTab:CreateDropdown({
        Name = capturedMap,
        Options = S.noneMacroOpts,
        CurrentOption = { initialChoice },
        MultipleOptions = false,
        Callback = function(Options)
            MapAssignments.Story[capturedMap] = Options[1]
            Fn.saveMapAssignmentsToDisk()
        end
    })
end

MacroMapsTab:CreateSection("Infinite Maps")

for _, mapName in ipairs(STORY_MAPS_LIST) do
    local capturedInfMap = mapName
    local initialInfChoice = MapAssignments.Infinite[capturedInfMap] or "None"
    S.InfiniteMapDropdowns[capturedInfMap] = MacroMapsTab:CreateDropdown({
        Name = capturedInfMap .. " (Infinite)",
        Options = S.noneMacroOpts,
        CurrentOption = { initialInfChoice },
        MultipleOptions = false,
        Callback = function(Options)
            MapAssignments.Infinite[capturedInfMap] = Options[1]
            Fn.saveMapAssignmentsToDisk()
        end
    })
end

MacroMapsTab:CreateSection("Other Maps")

S.selectedOtherMap = "--"
S.selectedOtherMacro = "None"

S.otherMapOptions = { "--" }
for _, m in ipairs(OTHER_MAPS_LIST) do
    table.insert(S.otherMapOptions, m)
end

MacroMapsTab:CreateDropdown({
    Name = "Map",
    Options = S.otherMapOptions,
    CurrentOption = { "--" },
    MultipleOptions = false,
    Callback = function(Options)
        S.selectedOtherMap = Options[1]
    end
})

S.OtherMapMacroDropdown = MacroMapsTab:CreateDropdown({
    Name = "Macro",
    Options = S.noneMacroOpts,
    CurrentOption = { "None" },
    MultipleOptions = false,
    Callback = function(Options)
        S.selectedOtherMacro = Options[1]
    end
})

MacroMapsTab:CreateButton({
    Name = "Assign",
    Callback = function()
        if S.selectedOtherMap ~= "--" then
            if S.selectedOtherMacro == "None" or S.selectedOtherMacro == "--" then
                MapAssignments.Other[S.selectedOtherMap] = nil
            else
                MapAssignments.Other[S.selectedOtherMap] = S.selectedOtherMacro
            end
            Fn.saveMapAssignmentsToDisk()
            Fn.updateOtherMapsAssignedUI()
        end
    end
})

S.OtherMapsAssignedLabel = MacroMapsTab:CreateLabel("Assigned: no maps assigned  (0 rows)")
Fn.updateOtherMapsAssignedUI()

-- ============================================================================
-- TAB 4: AUTO PLAY & SMART PATH (v5.0.0)
-- ============================================================================
local AutoPlayTab = Window:CreateTab("Auto Play", 4483362458)

AutoPlayTab:CreateSection("Automation Toggles")

S.AutoPlaceToggleAuto = AutoPlayTab:CreateToggle({
    Name = "Auto-Place Units (Smart Path)",
    CurrentValue = Config.AutoPlace,
    Flag = "AutoPlace",
    Callback = function(Value)
        Fn.setAutoPlaceEnabled(Value, "auto")
    end
})

AutoPlayTab:CreateToggle({
    Name = "Auto-Upgrade Units",
    CurrentValue = Config.AutoUpgrade,
    Flag = "AutoUpgrade",
    Callback = function(Value)
        Config.AutoUpgrade = Value
    end
})

AutoPlayTab:CreateToggle({
    Name = "Auto-Replay on Match End",
    CurrentValue = Config.AutoReplay,
    Flag = "AutoReplay",
    Callback = function(Value)
        Config.AutoReplay = Value
    end
})

AutoPlayTab:CreateToggle({
    Name = "Auto-Vote Start Match",
    CurrentValue = Config.AutoVoteStart,
    Flag = "AutoVoteStart",
    Callback = function(Value)
        Config.AutoVoteStart = Value
    end
})

AutoPlayTab:CreateToggle({
    Name = "Auto-Pick Summer Wave Cards",
    CurrentValue = Config.AutoSummerCards,
    Flag = "AutoSummerCards",
    Callback = function(Value)
        Config.AutoSummerCards = Value
    end
})

AutoPlayTab:CreateSection("Per-Slot Max Units (Smart Path | 0 = Skip)")

S.AutoPlaceToggleUnits = AutoPlayTab:CreateToggle({
    Name = "Smart Path Active",
    CurrentValue = Config.AutoPlace,
    Callback = function(Value)
        Fn.setAutoPlaceEnabled(Value, "units")
    end
})

for slotIdx = 1, 6 do
    local capturedSlot = slotIdx
    AutoPlayTab:CreateSlider({
        Name = "Slot " .. tostring(capturedSlot) .. " Max Units",
        Range = { 0, 6 },
        Increment = 1,
        Suffix = "Units",
        CurrentValue = Config.SlotMaxUnits[capturedSlot],
        Callback = function(Value)
            local cleanInt = math.clamp(math.floor((tonumber(Value) or 0) + 0.5), 0, 6)
            Config.SlotMaxUnits[capturedSlot] = cleanInt
            S.slotCappedInGame[capturedSlot] = false
            S.slotConsecutiveFailsAfterPlace[capturedSlot] = 0
            S.slotSpotFails[capturedSlot] = 0
            S.allUnitsPlacedLocked = false
        end
    })
end

AutoPlayTab:CreateSection("Live Path Distance & Marker Settings (v5.0.0)")

S.PathDiagLabel = AutoPlayTab:CreateLabel("Path: Scanning...  |  Nodes: 0  |  Anchor: 20%  |  Units Found: 0")

AutoPlayTab:CreateButton({
    Name = "Re-Scan Live Path Now",
    Callback = function()
        S.cachedMapWaypoints = nil
        S.cachedPathPriority = 99
        S.activePathPercent = Config.PathPercent
        S.rejectedPocketCoords = {}
        S.anchorConsecutiveBlocked = 0
        local pts, src = Fn.getActiveMapWaypoints(true)
        if pts and #pts >= 2 then
            local pt = Fn.getExactPointAtPathPercent(pts, S.activePathPercent)
            if pt then Fn.updateSmartPathMarker(pt) end
            Fn.updateInGameStatus("Locked path: " .. tostring(src))
        else
            Fn.updateInGameStatus("No static path yet — waiting for wave")
        end
        Fn.updatePathDiagUI()
    end
})

AutoPlayTab:CreateButton({
    Name = "Print Path Debug (F9)",
    Callback = function()
        Fn.printPathDiagnostics()
        Fn.updateInGameStatus("Printed live path candidates to F9")
    end
})

AutoPlayTab:CreateSlider({
    Name = "Path Placement Distance (%)",
    Range = { 0, 100 },
    Increment = 1,
    Suffix = "%",
    CurrentValue = Config.PathPercent,
    Callback = function(Value)
        local cleanPct = math.clamp(math.floor((tonumber(Value) or 20) + 0.5), 0, 100)
        Config.PathPercent = cleanPct
        S.activePathPercent = cleanPct
        S.crowdedStepAttempts = 0
        S.rejectedPocketCoords = {}
        S.anchorConsecutiveBlocked = 0
        if not Config.Paused and S.cachedMapWaypoints then
            local pt = Fn.getExactPointAtPathPercent(S.cachedMapWaypoints, S.activePathPercent)
            if pt then Fn.updateSmartPathMarker(pt) end
        end
        Fn.updatePathDiagUI()
    end
})

AutoPlayTab:CreateSlider({
    Name = "Path Side Offset (Studs)",
    Range = { 2.5, 10 },
    Increment = 0.5,
    Suffix = "Studs",
    CurrentValue = Config.PathSideOffset,
    Callback = function(Value)
        Config.PathSideOffset = math.clamp(tonumber(Value) or 3.5, 2.5, 7.5)
        S.rejectedPocketCoords = {}
    end
})

AutoPlayTab:CreateSlider({
    Name = "Obstacle / Bridge Step-Down (%)",
    Range = { 1, 25 },
    Increment = 1,
    Suffix = "%",
    CurrentValue = Config.PathFallbackStep,
    Callback = function(Value)
        Config.PathFallbackStep = math.clamp(math.floor((tonumber(Value) or 5) + 0.5), 1, 25)
    end
})

AutoPlayTab:CreateSlider({
    Name = "Max Upgrade Wave",
    Range = { 1, 100 },
    Increment = 1,
    Suffix = "Wave",
    CurrentValue = Config.MaxUpgradeWave,
    Callback = function(Value)
        Config.MaxUpgradeWave = math.clamp(math.floor((tonumber(Value) or 15) + 0.5), 1, 100)
    end
})

AutoPlayTab:CreateToggle({
    Name = "Show Live 3D Path Marker",
    CurrentValue = Config.ShowPathMarker,
    Flag = "ShowPathMarker",
    Callback = function(Value)
        Config.ShowPathMarker = Value
        if Value then
            Fn.updateSmartPathMarker(S.LastMarkerPosition)
        else
            Fn.destroyPathMarker()
        end
    end
})

AutoPlayTab:CreateToggle({
    Name = "Show Detected Path Line (Green)",
    CurrentValue = Config.ShowPathLine,
    Flag = "ShowPathLine",
    Callback = function(Value)
        Config.ShowPathLine = Value
        if Value and S.cachedMapWaypoints then
            Fn.updateSmartPathLine(S.cachedMapWaypoints)
        else
            Fn.destroyPathLine()
        end
    end
})

AutoPlayTab:CreateSlider({
    Name = "3D Marker Size (Studs)",
    Range = { 2, 40 },
    Increment = 1,
    Suffix = "Studs",
    CurrentValue = Config.MarkerSize,
    Callback = function(Value)
        Config.MarkerSize = math.clamp(math.floor((tonumber(Value) or 10) + 0.5), 2, 40)
        Fn.updateSmartPathMarker(S.LastMarkerPosition)
    end
})

-- ============================================================================
-- TAB 5: LOBBY & JOIN
-- ============================================================================
local LobbyTab = Window:CreateTab("Lobby & Join", 4483362458)

LobbyTab:CreateSection("Event & Farm Mode")

LobbyTab:CreateDropdown({
    Name = "Active AFK Mode",
    Options = {
        "Summer Event",
        "Misty Village",
        "Infinity Mansion",
        "Standard Lobby",
        "Inventory Portal",
        "Stage Only (No Lobby TP)"
    },
    CurrentOption = { Config.ActiveFarmMode },
    MultipleOptions = false,
    Flag = "ActiveFarmMode",
    Callback = function(Options)
        Config.ActiveFarmMode = Options[1]
        if Fn.isInLobby() and not Config.Paused and Config.ActiveFarmMode == "Summer Event" then
            task.spawn(Fn.executeSummerEventStep, true)
        end
    end
})

LobbyTab:CreateDropdown({
    Name = "Event Queue Choice",
    Options = { "Find Match", "Play Here", "Find Match -> Play Here" },
    CurrentOption = { Config.QueueMode },
    MultipleOptions = false,
    Flag = "QueueMode",
    Callback = function(Options)
        Config.QueueMode = Options[1]
    end
})

LobbyTab:CreateDropdown({
    Name = "Summer Wave Card Priority",
    Options = { "Highest SummerPearls %", "Safest / Buffs Only", "Avoid Tsunami" },
    CurrentOption = { Config.SummerCardStrategy },
    MultipleOptions = false,
    Flag = "SummerCardStrategy",
    Callback = function(Options)
        Config.SummerCardStrategy = Options[1]
    end
})

LobbyTab:CreateSection("Inventory Portal & Standard Stage")

LobbyTab:CreateDropdown({
    Name = "Inventory Portal Type",
    Options = { "Explosion Mage Portal", "Sky Island Portal", "Any Event Portal" },
    CurrentOption = { Config.InventoryPortalType },
    MultipleOptions = false,
    Flag = "InventoryPortalType",
    Callback = function(Options)
        Config.InventoryPortalType = Options[1]
    end
})

LobbyTab:CreateDropdown({
    Name = "Standard Lobby Zone",
    Options = { "Story", "Infinite", "Raid", "Challenge" },
    CurrentOption = { Config.TargetZone },
    MultipleOptions = false,
    Flag = "TargetZone",
    Callback = function(Options)
        Config.TargetZone = Options[1]
    end
})

LobbyTab:CreateInput({
    Name = "World ID",
    CurrentValue = Config.WorldName,
    PlaceholderText = "e.g. namek, aot, tokyo_ghoul",
    RemoveTextAfterFocusLost = false,
    Flag = "WorldName",
    Callback = function(Text)
        Config.WorldName = Text
    end
})

LobbyTab:CreateDropdown({
    Name = "Act Number",
    Options = { "1", "2", "3", "4", "5", "6" },
    CurrentOption = { Config.ActNumber },
    MultipleOptions = false,
    Flag = "ActNumber",
    Callback = function(Options)
        Config.ActNumber = Options[1]
    end
})

-- ============================================================================
-- TAB 6: WEBHOOK & SYSTEM
-- ============================================================================
local SystemTab = Window:CreateTab("Webhook & System", 4483362458)

SystemTab:CreateSection("UI Size & Scale")

SystemTab:CreateToggle({
    Name = "Expanded Window Size",
    CurrentValue = Config.ExpandUIWindow,
    Flag = "ExpandUIWindow",
    Callback = function(Value)
        Config.ExpandUIWindow = Value
        if not Value and S.RayfieldScreenGui then
            local mainFrame = S.RayfieldScreenGui:FindFirstChild("Main")
            if mainFrame and mainFrame:IsA("Frame") and mainFrame.Size.Y.Offset >= 220 then
                S.resizingRayfieldMain = true
                mainFrame.Size = UDim2.new(0, 475, 0, 260)
                task.defer(function() S.resizingRayfieldMain = false end)
            end
        else
            Fn.applyRayfieldWindowScale()
        end
    end
})

SystemTab:CreateSlider({
    Name = "UI Scale",
    Range = { 0.8, 1.6 },
    Increment = 0.05,
    Suffix = "x",
    CurrentValue = Config.UIScale,
    Flag = "UIScale",
    Callback = function(Value)
        Config.UIScale = math.clamp(tonumber(Value) or 1.1, 0.8, 1.6)
        Fn.applyRayfieldWindowScale()
    end
})

SystemTab:CreateSection("Discord Webhook")
S.WebhookStatusLabel = SystemTab:CreateLabel("Webhook Status: Idle")

SystemTab:CreateToggle({
    Name = "Enable Discord Webhook Alerts",
    CurrentValue = Config.WebhookEnabled,
    Flag = "WebhookEnabled",
    Callback = function(Value)
        Config.WebhookEnabled = Value
    end
})

SystemTab:CreateInput({
    Name = "Discord Webhook URL",
    CurrentValue = Config.WebhookURL,
    PlaceholderText = "https://discord.com/api/webhooks/...",
    RemoveTextAfterFocusLost = false,
    Flag = "WebhookURL",
    Callback = function(Text)
        Config.WebhookURL = Text
    end
})

SystemTab:CreateInput({
    Name = "Discord User ID (Optional Ping)",
    CurrentValue = Config.PingUserID,
    PlaceholderText = "e.g. 123456789012345678",
    RemoveTextAfterFocusLost = false,
    Flag = "PingUserID",
    Callback = function(Text)
        Config.PingUserID = Text
    end
})

SystemTab:CreateButton({
    Name = "Send Test Webhook",
    Callback = function()
        Fn.sendDiscordWebhook(
            "Anime Adventures — Test Alert",
            "Discord Webhook connected (" .. SCRIPT_VERSION .. ").",
            5793266,
            {
                { name = "Active AFK Mode", value = Config.ActiveFarmMode, inline = true },
                { name = "Script Version", value = SCRIPT_VERSION, inline = true }
            }
        )
    end
})

SystemTab:CreateSection("Captcha & Session")

SystemTab:CreateToggle({
    Name = "Auto-Solve Matchmaking Captcha",
    CurrentValue = Config.AutoCaptcha,
    Flag = "AutoCaptcha",
    Callback = function(Value)
        Config.AutoCaptcha = Value
    end
})

SystemTab:CreateSlider({
    Name = "Captcha Solve Delay",
    Range = { 0.3, 2.5 },
    Increment = 0.1,
    Suffix = "sec",
    CurrentValue = Config.CaptchaDelay,
    Flag = "CaptchaDelay",
    Callback = function(Value)
        Config.CaptchaDelay = Value
    end
})

SystemTab:CreateToggle({
    Name = "Auto-Reload After Teleport",
    CurrentValue = Config.AutoExecuteOnTeleport,
    Flag = "AutoExecuteOnTeleport",
    Callback = function(Value)
        Config.AutoExecuteOnTeleport = Value
        if Value then Fn.registerTeleportAutoReload() end
    end
})

SystemTab:CreateButton({
    Name = "Restart from GitHub",
    Callback = function()
        Fn.killAndUnloadScript()
        task.wait(0.2)
        loadstring(game:HttpGet(GITHUB_RAW_URL .. "?v=" .. tostring(os.time())))()
    end
})

SystemTab:CreateToggle({
    Name = "Kill / Unload Script",
    CurrentValue = false,
    Callback = function(Value)
        if Value then
            Fn.killAndUnloadScript()
        end
    end
})

SystemTab:CreateToggle({
    Name = "Force Hard Client Crash",
    CurrentValue = false,
    Callback = function(Value)
        if Value then
            Fn.forceHardClientCrash()
        end
    end
})

-- ============================================================================
-- LIVE HOME DASHBOARD UPDATER (STATUS & STATS)
-- ============================================================================
function Fn.countActiveFeatures()
    local flags = {
        Config.AutoPlace,
        Config.AutoUpgrade,
        Config.AutoReplay,
        Config.AutoVoteStart,
        Config.AutoSummerCards,
        Config.AutoCaptcha,
        Config.AutoExecuteOnTeleport,
        Config.PlayMacroEnabled,
        Config.UseMacroMaps
    }
    local active = 0
    for _, v in ipairs(flags) do
        if v then active += 1 end
    end
    return active, #flags
end

function Fn.getServerPingMs()
    local ping = 0
    pcall(function()
        local net = StatsService:FindFirstChild("Network")
        local serverStats = net and net:FindFirstChild("ServerStatsItem")
        local dataPing = serverStats and serverStats:FindFirstChild("Data Ping")
        if dataPing then
            ping = math.floor(dataPing:GetValue() + 0.5)
        end
    end)
    return ping
end

task.spawn(function()
    while Fn.isInstanceAlive() do
        local elapsed = math.floor(os.clock() - S.SessionStartTime)
        local mins = math.floor(elapsed / 60)
        local secs = elapsed % 60
        local activeCount, totalCount = Fn.countActiveFeatures()
        local stateText = Config.Paused and "Paused" or (Fn.isInLobby() and "In Lobby" or "In Stage")
        local pingMs = Fn.getServerPingMs()
        local playerCount = #Players:GetPlayers()
        local maxPlayers = Players.MaxPlayers or 12
        local waveNum = Fn.isInActiveMatch() and Fn.getCurrentWave() or 0
        local unitsPlaced = Fn.isInActiveMatch() and Fn.countMyPlacedUnits() or 0

        pcall(function()
            S.HomeStatusTopLabel:Set(string.format(
                "%s  |  Session: %dm %02ds  |  Features On: %d / %d  |  State: %s",
                SCRIPT_VERSION, mins, secs, activeCount, totalCount, stateText
            ))
            S.HomeStatusPerfLabel:Set(string.format(
                "FPS: %d  |  Ping: %d ms  |  Players: %d / %d",
                S.CurrentFPS, pingMs, playerCount, maxPlayers
            ))
            S.HomeStatsLabel:Set(string.format(
                "Runs: %d  |  Wave: %d  |  Units Placed: %d  |  Macro Steps: %d",
                S.TotalRunsCompleted, waveNum, unitsPlaced, #S.RecordedActions
            ))
        end)

        task.wait(1.0)
    end
end)

-- ============================================================================
-- 11. START ALL FULL-AUTO WORKERS IMMEDIATELY
-- ============================================================================
Fn.registerTeleportAutoReload()
task.spawn(Fn.initCaptchaWatcher)
task.spawn(Fn.initMacroRecorderHook)
task.spawn(Fn.runAutoLobbyLoop)
task.spawn(Fn.runMatchLoop)
task.spawn(Fn.runMatchPromptsLoop)

Rayfield:LoadConfiguration()
Fn.applyRayfieldWindowScale()
S.activePathPercent = Config.PathPercent
Fn.setAutoPlaceEnabled(Config.AutoPlace)
Fn.refreshAllMacroDropdowns(Config.SelectedMacroName)
if Config.SelectedMacroName and Config.SelectedMacroName ~= "--" then
    Fn.loadMacroFromFile(Config.SelectedMacroName)
end
Fn.updateOtherMapsAssignedUI()
Fn.updatePathDiagUI()

task.delay(0.8, function()
    if Fn.isInstanceAlive() and not Config.Paused and Config.ActiveFarmMode == "Summer Event" and Fn.isInLobby() then
        Fn.executeSummerEventStep(true)
    end
end)
