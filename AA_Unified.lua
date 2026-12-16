-- ============================================================================
-- ANIME ADVENTURES: UNIFIED RAYFIELD HUB (v4.6 — AUTO VOTE START + CARD VOTE CONFIRM)
-- ============================================================================

local env = (getgenv and getgenv()) or _G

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

local InstanceId = tostring(os.clock()) .. "_" .. tostring(math.random(100000, 999999))
env.AA_UnifiedHub_InstanceId = InstanceId
local SessionStartTime = os.clock()
local CurrentFPS = 60
local ScriptAlive = true
local ActiveConnections = {}
local RayfieldInstance = nil
local RayfieldScreenGui = nil
local PathMarkerPart = nil
local LastMarkerPosition = nil

local function isInstanceAlive()
    return ScriptAlive and (env.AA_UnifiedHub_InstanceId == InstanceId)
end

local function trackConnection(conn)
    if conn then
        table.insert(ActiveConnections, conn)
    end
    return conn
end

local function destroyPathMarker()
    if PathMarkerPart then
        pcall(function()
            PathMarkerPart:Destroy()
        end)
        PathMarkerPart = nil
    end
    local existing = workspace:FindFirstChild("AA_SmartPathMarker")
    if existing then
        pcall(function() existing:Destroy() end)
    end
end

trackConnection(RunService.RenderStepped:Connect(function(dt)
    if dt and dt > 0 then
        local instantFps = 1 / dt
        CurrentFPS = math.floor((CurrentFPS * 0.9) + (instantFps * 0.1) + 0.5)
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

    -- Smart Path Settings
    PathPercent = 20,
    PathFallbackStep = 5,
    PathSideOffset = 4.5,
    ShowPathMarker = true,
    MarkerSize = 10,
    CliffSearchRadius = 20,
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

local function killAndUnloadScript()
    if not ScriptAlive then return end
    ScriptAlive = false
    Config.RecordMacroEnabled = false
    Config.Paused = true

    destroyPathMarker()

    for _, conn in ipairs(ActiveConnections) do
        pcall(function()
            if conn and conn.Connected then
                conn:Disconnect()
            end
        end)
    end
    table.clear(ActiveConnections)

    if RayfieldInstance then
        pcall(function()
            RayfieldInstance:Destroy()
        end)
        RayfieldInstance = nil
    end
    RayfieldScreenGui = nil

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

    if env.AA_UnifiedHub_InstanceId == InstanceId then
        env.AA_UnifiedHub_InstanceId = nil
        env.AA_UnifiedHub_Kill = nil
    end
end

env.AA_UnifiedHub_Kill = killAndUnloadScript

local function forceHardClientCrash()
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
local teleportReloadQueued = false

local function registerTeleportAutoReload()
    if not isInstanceAlive() or not Config.AutoExecuteOnTeleport or teleportReloadQueued then return end
    local queueFunc = (syn and syn.queue_on_teleport)
        or queue_on_teleport
        or (fluxus and fluxus.queue_on_teleport)

    if queueFunc then
        teleportReloadQueued = true
        pcall(function()
            local loaderSnippet = string.format(
                'task.wait(2); loadstring(game:HttpGet("%s?v=" .. tostring(os.time())))()',
                GITHUB_RAW_URL
            )
            queueFunc(loaderSnippet)
        end)
    end
end

trackConnection(LocalPlayer.OnTeleport:Connect(function()
    if isInstanceAlive() then
        registerTeleportAutoReload()
    end
end))

-- ============================================================================
-- 1. AUTOMATIC ANTI-AFK PROTECTION
-- ============================================================================
trackConnection(LocalPlayer.Idled:Connect(function()
    if isInstanceAlive() then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end))

-- ============================================================================
-- 2. DISCORD WEBHOOK & HTTP HELPERS
-- ============================================================================
local WebhookStatusLabel = nil

local function updateWebhookStatus(text)
    if not isInstanceAlive() then return end
    if WebhookStatusLabel then
        pcall(function()
            WebhookStatusLabel:Set("Webhook Status: " .. text)
        end)
    end
end

local function getHttpRequestFunction()
    return (syn and syn.request)
        or (http and http.request)
        or http_request
        or (fluxus and fluxus.request)
        or request
end

local function httpFetchText(url)
    local reqFunc = getHttpRequestFunction()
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

local function sendDiscordWebhook(title, description, colorDecimal, fields, pingContent)
    if not isInstanceAlive() or not Config.WebhookEnabled then return false end
    local url = tostring(Config.WebhookURL or ""):gsub("%s+", "")
    if not url:match("^https://discord%.com/api/webhooks/") and not url:match("^https://discordapp%.com/api/webhooks/") then
        updateWebhookStatus("Invalid Webhook URL")
        return false
    end

    local reqFunc = getHttpRequestFunction()
    if not reqFunc then
        updateWebhookStatus("Executor lacks HTTP request API")
        return false
    end

    local payload = {
        username = "Anime Adventures Hub",
        content = (pingContent and pingContent ~= "") and pingContent or nil,
        embeds = {
            {
                title = title,
                description = description,
                color = colorDecimal or 3447003,
                fields = fields or {},
                footer = {
                    text = "Player: " .. LocalPlayer.Name .. " • " .. os.date("%Y-%m-%d %H:%M:%S")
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
        updateWebhookStatus("Sent (" .. os.date("%H:%M:%S") .. ")")
        return true
    else
        local code = (response and tostring(response.StatusCode)) or "Request Error"
        updateWebhookStatus("Failed (" .. code .. ")")
        return false
    end
end

local function serverHopPublic()
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
    local rawBody = httpFetchText(url)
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
local function isInLobby()
    if workspace:FindFirstChild("enel_ship")
        or workspace:FindFirstChild("_summereventp", true)
        or workspace:FindFirstChild("_LOBBIES")
        or workspace:FindFirstChild("Lobbies") then
        return true
    end
    return false
end

local function isInActiveMatch()
    return not isInLobby()
end

local function isGuiActuallyVisible(guiObj)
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

local function clickGuiButton(btn)
    if not isInstanceAlive() or not btn or not btn:IsA("GuiButton") then return end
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

local function typeDigits(box, code)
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
local solvingCaptcha = false

local function getNotificationPopupsFolder()
    local nw = PlayerGui:FindFirstChild("NotificationWindows")
    return nw and nw:FindFirstChild("Popups") or nil
end

local function findVisibleCaptchaModal()
    local popups = getNotificationPopupsFolder()
    if popups then
        local captchaWin = popups:FindFirstChild("CaptchaWindow", true)
        if captchaWin and isGuiActuallyVisible(captchaWin) then
            return captchaWin
        end
    end

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) then
            local lower = obj.Text:lower()
            if lower:find("enter this text") or lower:find("enter matchmaking") or lower:find("captcha") then
                local modal = obj:FindFirstAncestorWhichIsA("Frame") or obj.Parent
                if modal and isGuiActuallyVisible(modal) then
                    return modal
                end
            end
        end
    end
    return nil
end

local function solveNumericCaptcha(modal)
    if not isInstanceAlive() or not Config.AutoCaptcha or solvingCaptcha or not modal then return false end
    solvingCaptcha = true

    task.wait(Config.CaptchaDelay)
    if not isInstanceAlive() then solvingCaptcha = false return false end

    local fullCode = nil
    local singleDigits = {}
    local inputBox = nil
    local submitBtn = nil

    local buttonHolder = modal:FindFirstChild("ButtonHolder", true)
    if buttonHolder then
        local yesBtn = buttonHolder:FindFirstChild("Yes") or buttonHolder:FindFirstChildWhichIsA("GuiButton")
        if yesBtn and isGuiActuallyVisible(yesBtn) then
            submitBtn = yesBtn
        end
    end

    for _, obj in ipairs(modal:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) then
            local clean = obj.Text:gsub("%s+", "")
            if clean:match("^%d%d%d%d+$") then
                fullCode = clean
            elseif clean:match("^%d$") then
                table.insert(singleDigits, obj)
            end
        elseif obj:IsA("TextBox") and isGuiActuallyVisible(obj) then
            inputBox = obj
        elseif not submitBtn and obj:IsA("GuiButton") and isGuiActuallyVisible(obj) then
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
        typeDigits(inputBox, fullCode)
        task.wait(0.25)
        if submitBtn then
            clickGuiButton(submitBtn)
        end
        solved = true

        if Config.NotifyCaptcha then
            task.spawn(sendDiscordWebhook,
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
            task.spawn(sendDiscordWebhook,
                "Captcha Parse Failed",
                "CaptchaWindow appeared, but digits or TextBox could not be read.",
                15158332,
                { { name = "Action Required", value = "Manual input may be needed in-game.", inline = false } },
                mention
            )
        end
    end

    task.wait(0.7)
    solvingCaptcha = false
    return solved
end

local function waitForAndSolveCaptcha(maxWaitSeconds)
    if not Config.AutoCaptcha then return false end
    local deadline = os.clock() + (maxWaitSeconds or 2.8)
    while isInstanceAlive() and os.clock() < deadline do
        local modal = findVisibleCaptchaModal()
        if modal then
            return solveNumericCaptcha(modal)
        end
        task.wait(0.15)
    end
    return false
end

local function initCaptchaWatcher()
    task.spawn(function()
        while isInstanceAlive() do
            if not Config.Paused and Config.AutoCaptcha and not solvingCaptcha then
                local modal = findVisibleCaptchaModal()
                if modal then
                    solveNumericCaptcha(modal)
                end
            end
            task.wait(0.3)
        end
    end)
end

-- ============================================================================
-- 5. AUTOMATIC LOBBY & EVENT QUEUE ENGINE
-- ============================================================================
local LobbyStatusLabel = nil
local summerStepRunning = false

local function updateLobbyStatus(text)
    if not isInstanceAlive() then return end
    if LobbyStatusLabel then
        pcall(function()
            LobbyStatusLabel:Set("Lobby Status: " .. text)
        end)
    end
end

local function getEndpoints()
    local endpoints = ReplicatedStorage:FindFirstChild("endpoints")
    if not endpoints then return nil end
    return endpoints:FindFirstChild("client_to_server")
end

local function teleportToCFrameSustained(targetCFrame, touchRoot)
    if not isInstanceAlive() or not isInLobby() then return false end

    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local hrp = character and (character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5))
    if not hrp or not isInLobby() then return false end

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
    while isInstanceAlive() and isInLobby() and os.clock() < holdEnd do
        if hrp and hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = targetCFrame
        end
        RunService.Heartbeat:Wait()
    end

    if humanoid and humanoid.Parent and isInLobby() then
        pcall(function()
            humanoid:MoveTo(targetCFrame.Position + Vector3.new(0.5, 0, 0.5))
        end)
    end

    if #touchTargets > 0 and firetouchinterest and hrp and hrp.Parent and isInLobby() then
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

local function teleportToPart(targetPart)
    if not targetPart or not isInLobby() then return false end
    local targetPos = targetPart:IsA("BasePart") and targetPart.Position or targetPart:GetPivot().Position
    return teleportToCFrameSustained(CFrame.new(targetPos + Vector3.new(0, 3.2, 0)), targetPart)
end

local function getVisibleMatchmakingButtons()
    local playHereBtn = nil
    local findMatchBtn = nil

    local popups = getNotificationPopupsFolder()
    if popups then
        for _, inst in ipairs(popups:GetDescendants()) do
            if inst:IsA("GuiButton") and isGuiActuallyVisible(inst) then
                local n = inst.Name:lower()
                local txt = (inst:IsA("TextButton") and inst.Text or ""):lower()
                for _, child in ipairs(inst:GetDescendants()) do
                    if child:IsA("TextLabel") and isGuiActuallyVisible(child) then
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

local function isPortalPromptVisible()
    local playHereBtn, findMatchBtn = getVisibleMatchmakingButtons()
    return (playHereBtn ~= nil) or (findMatchBtn ~= nil)
end

local function clickPortalPromptChoice(choiceText)
    local playHereBtn, findMatchBtn = getVisibleMatchmakingButtons()
    local target = choiceText:lower()

    if target:find("play here") and playHereBtn then
        clickGuiButton(playHereBtn)
        return true
    elseif target:find("find match") and findMatchBtn then
        clickGuiButton(findMatchBtn)
        return true
    end
    return false
end

local function triggerFindMatchWithCaptcha(eventLabel)
    if not clickPortalPromptChoice("find match") then
        return false
    end

    updateLobbyStatus(eventLabel .. " — Clicked 'Find Match', checking Captcha...")
    local solvedCaptcha = waitForAndSolveCaptcha(2.8)
    if not isInstanceAlive() then return false end

    if solvedCaptcha then
        task.wait(0.5)
        if isPortalPromptVisible() then
            clickPortalPromptChoice("find match")
            updateLobbyStatus(eventLabel .. " — Captcha solved, re-clicked 'Find Match'")
        else
            updateLobbyStatus(eventLabel .. " — Captcha solved, queuing...")
        end
    else
        updateLobbyStatus(eventLabel .. " — Searching for match...")
    end

    return true
end

local function executePortalQueueMode(eventLabel, queueMode)
    if not isInstanceAlive() or not isInLobby() then return false end

    if queueMode == "Play Here" then
        if clickPortalPromptChoice("play here") then
            updateLobbyStatus(eventLabel .. " — Clicked 'Play Here'")
            return true
        end
    elseif queueMode == "Find Match" then
        if triggerFindMatchWithCaptcha(eventLabel) then
            return true
        end
    elseif queueMode == "Find Match -> Play Here" then
        if triggerFindMatchWithCaptcha(eventLabel) then
            updateLobbyStatus(eventLabel .. " — Waiting " .. Config.QueueFallbackDelay .. "s before 'Play Here'")
            task.wait(Config.QueueFallbackDelay)
            if isInstanceAlive() and isInLobby() and isPortalPromptVisible() and clickPortalPromptChoice("play here") then
                updateLobbyStatus(eventLabel .. " — Switched to 'Play Here'")
            end
            return true
        elseif clickPortalPromptChoice("play here") then
            updateLobbyStatus(eventLabel .. " — Clicked 'Play Here'")
            return true
        end
    end

    return false
end

local function getSummerPodInstance()
    if not isInLobby() then return nil end
    local enelShip = workspace:FindFirstChild("enel_ship")
    if enelShip then
        local pod = enelShip:FindFirstChild("_summereventp")
        if pod then return pod end
    end
    return workspace:FindFirstChild("_summereventp", true)
end

local function isCharacterAtSummerPod(maxDist)
    if not isInLobby() then return false end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local pod = getSummerPodInstance()
    local targetPos = pod and (pod:IsA("BasePart") and pod.Position or pod:GetPivot().Position) or SUMMER_POD_FALLBACK_POS
    return (hrp.Position - targetPos).Magnitude <= (maxDist or 14)
end

local function teleportToSummerPortalNow()
    if not isInLobby() then return false end

    local summerPod = getSummerPodInstance()
    if summerPod then
        local ok = teleportToPart(summerPod)
        if ok then
            updateLobbyStatus("Summer Event — TP'd to enel_ship._summereventp")
            return true
        end
    end

    local ok = teleportToCFrameSustained(CFrame.new(SUMMER_POD_FALLBACK_POS + Vector3.new(0, 3.2, 0)), nil)
    if ok then
        updateLobbyStatus("Summer Event — TP'd to enel_ship coords")
        return true
    end

    return false
end

local function executeSummerEventStep(forceImmediateTeleport)
    if not isInstanceAlive() or solvingCaptcha or Config.Paused or Config.ActiveFarmMode ~= "Summer Event" then return end
    if not isInLobby() then return end
    if summerStepRunning and not forceImmediateTeleport then return end

    summerStepRunning = true
    local ok, err = pcall(function()
        if forceImmediateTeleport or not isCharacterAtSummerPod(14) then
            teleportToSummerPortalNow()
            task.wait(0.5)
        end

        if not isInstanceAlive() or Config.Paused or Config.ActiveFarmMode ~= "Summer Event" or not isInLobby() then return end

        if isPortalPromptVisible() then
            executePortalQueueMode("Summer Event", Config.QueueMode)
        else
            teleportToSummerPortalNow()
            task.wait(0.5)
            if isInLobby() and isPortalPromptVisible() then
                executePortalQueueMode("Summer Event", Config.QueueMode)
            end
        end
    end)
    if not ok then
        updateLobbyStatus("Summer Event Error: " .. tostring(err))
    end
    summerStepRunning = false
end

local function teleportToKeywordPortal(keyword, label)
    if not isInLobby() then return false end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower():find(keyword:lower()) then
            teleportToPart(obj)
            updateLobbyStatus(label .. " — TP'd to " .. obj.Name)
            return true
        end
    end
    updateLobbyStatus(label .. " — Portal not found in Lobby")
    return false
end

local function openAndStartInventoryPortal()
    if not isInstanceAlive() or not isInLobby() then return false end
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
        if obj:IsA("GuiButton") and isGuiActuallyVisible(obj) then
            local combined = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and isGuiActuallyVisible(child) then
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
        clickGuiButton(itemsBtn)
        task.wait(0.6)
    end

    local foundItemBtn = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and isGuiActuallyVisible(obj) then
            local textBlob = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and isGuiActuallyVisible(child) then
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
        clickGuiButton(foundItemBtn)
        updateLobbyStatus("Inventory Portal — Selected " .. Config.InventoryPortalType)
        task.wait(0.6)

        for _, obj in ipairs(PlayerGui:GetDescendants()) do
            if obj:IsA("TextButton") and isGuiActuallyVisible(obj) then
                local t = obj.Text:lower()
                if t == "use" or t == "open" or t:find("use portal") then
                    clickGuiButton(obj)
                    updateLobbyStatus("Inventory Portal — Opened Portal")
                    task.wait(1.0)
                    break
                end
            end
        end

        if Config.InventoryPortalStartMode == "Start Solo" then
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and isGuiActuallyVisible(obj) then
                    local t = obj.Text:lower()
                    if t == "start" or t:find("start match") then
                        clickGuiButton(obj)
                        updateLobbyStatus("Inventory Portal — Started Solo")
                        return true
                    end
                end
            end
        end
        return true
    end

    updateLobbyStatus("Inventory Portal — None found in Items")
    return false
end

local function findTargetPod(zoneKeyword)
    if not isInLobby() then return nil end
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

local function selectStageAndStart()
    if not isInLobby() then return end
    local c2s = getEndpoints()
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
    if not isInstanceAlive() or not isInLobby() then return end

    if startRemote and startRemote:IsA("RemoteFunction") then
        pcall(function()
            startRemote:InvokeServer()
        end)
    end
end

local lastVoteStartClickTime = 0
local lastCardVoteClickTime = 0

local function getGuiButtonCleanText(btn)
    if not btn or not btn:IsA("GuiButton") then return "" end
    local raw = btn:IsA("TextButton") and btn.Text or ""
    if raw:gsub("%s+", "") == "" then
        for _, child in ipairs(btn:GetDescendants()) do
            if child:IsA("TextLabel") and isGuiActuallyVisible(child) and child.Text:gsub("%s+", "") ~= "" then
                raw = child.Text
                break
            end
        end
    end
    return raw:gsub("^%s+", ""):gsub("%s+$", ""):lower()
end

local function handleAutoVoteStart()
    if not isInstanceAlive() or Config.Paused or not Config.AutoVoteStart or not isInActiveMatch() then return end
    if (os.clock() - lastVoteStartClickTime) < 1.2 then return end

    local voteStartLabel = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) then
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
            if desc:IsA("GuiButton") and isGuiActuallyVisible(desc) then
                local btnText = getGuiButtonCleanText(desc)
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
        lastVoteStartClickTime = os.clock()
        clickGuiButton(yesButton)
        local c2s = getEndpoints()
        if c2s then
            local voteRemote = c2s:FindFirstChild("vote_start") or c2s:FindFirstChild("request_vote_start")
            if voteRemote then
                pcall(function()
                    if voteRemote:IsA("RemoteFunction") then voteRemote:InvokeServer(true)
                    elseif voteRemote:IsA("RemoteEvent") then voteRemote:FireServer(true) end
                end)
            end
        end
        if updateInGameStatus then
            updateInGameStatus("Auto-Voted Yes to Start Match")
        end
    end
end

local function findVisibleCardVoteButton(referenceCardBtn)
    if referenceCardBtn then
        local container = referenceCardBtn.Parent
        for _ = 1, 5 do
            if not container or container == PlayerGui or container:IsA("ScreenGui") then break end
            for _, desc in ipairs(container:GetDescendants()) do
                if desc:IsA("GuiButton") and isGuiActuallyVisible(desc) then
                    local txt = getGuiButtonCleanText(desc)
                    if txt == "vote" then
                        return desc
                    end
                end
            end
            container = container.Parent
        end
    end

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and isGuiActuallyVisible(obj) then
            local txt = getGuiButtonCleanText(obj)
            if txt == "vote" then
                return obj
            end
        end
    end
    return nil
end

local function handleSummerWaveCards()
    if not isInstanceAlive() or Config.Paused or not Config.AutoSummerCards or not isInActiveMatch() then return end
    if (os.clock() - lastCardVoteClickTime) < 1.0 then return end

    local cardButtons = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and isGuiActuallyVisible(obj) then
            local combinedText = obj:IsA("TextButton") and obj.Text:lower() or ""
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and isGuiActuallyVisible(child) then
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
        lastCardVoteClickTime = os.clock()
        table.sort(cardButtons, function(a, b) return a.score > b.score end)
        local chosenCard = cardButtons[1].btn
        clickGuiButton(chosenCard)
        task.wait(0.2)

        local voteBtn = findVisibleCardVoteButton(chosenCard)
        if voteBtn then
            clickGuiButton(voteBtn)
            task.wait(0.22)
            if isGuiActuallyVisible(voteBtn) then
                clickGuiButton(voteBtn)
            end
            if updateInGameStatus then
                updateInGameStatus("Picked Summer Card & Clicked Vote")
            end
        end
    end
end

-- ============================================================================
-- 6. MACRO ENGINE (FILES, YEN-AWARE RECORDER/PLAYBACK, EQUIP, SHARE & MAPS)
-- ============================================================================
local recordStartTime = 0
local RecordedActions = {}
local PlaybackStepIndex = 1
local PlaybackStartTime = 0
local MatchStartTime = os.clock()
local TotalRunsCompleted = 0
local matchEndReported = false
local wasInMatchLastTick = false
local macroEquipDoneThisLobby = false
local lastAutoMappedStage = ""

local activePathPercent = Config.PathPercent
local crowdedStepAttempts = 0
local rejectedPocketCoords = {}

local allUnitsPlacedLocked = false
local smartPlacedCounts = {}
local slotHillOverrides = {}
local slotCappedInGame = {}
local slotConsecutiveFailsAfterPlace = {}
local slotLastAttemptTime = {}

local learnedUnitUUIDs = {}
local cachedMapWaypoints = nil
local cachedPathSourceLabel = "Scanning..."
local lastMapScanTime = 0
local liveEnemyTrail = {}
local trackedEnemyModel = nil

-- UI Label / Dropdown Refs
local InGameStatusLabel = nil
local MacroStateLabel = nil
local MacroStepProgressLabel = nil
local MacroStepsListLabel = nil
local MacroStepsCountLabel = nil
local OtherMapsAssignedLabel = nil
local MacroDropdownMain = nil
local StoryMapDropdowns = {}
local InfiniteMapDropdowns = {}
local OtherMapMacroDropdown = nil
local AutoPlaceToggleAuto = nil
local AutoPlaceToggleUnits = nil
local syncingAutoPlaceToggles = false

local function setAutoPlaceEnabled(value, sourceToggle)
    Config.AutoPlace = value
    if value then
        allUnitsPlacedLocked = false
    end
    if not syncingAutoPlaceToggles then
        syncingAutoPlaceToggles = true
        if sourceToggle ~= "auto" and AutoPlaceToggleAuto then
            pcall(function() AutoPlaceToggleAuto:Set(value) end)
        end
        if sourceToggle ~= "units" and AutoPlaceToggleUnits then
            pcall(function() AutoPlaceToggleUnits:Set(value) end)
        end
        syncingAutoPlaceToggles = false
    end
end

local function ensureMacroFolder()
    if makefolder and isfolder then
        if not isfolder(ROOT_FOLDER) then makefolder(ROOT_FOLDER) end
        if not isfolder(MACRO_FOLDER) then makefolder(MACRO_FOLDER) end
    end
end

local function sanitizeMacroName(raw)
    local clean = tostring(raw or ""):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return clean
end

local function getSavedMacroFiles()
    ensureMacroFolder()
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

local function getMacroDropdownOptions(includeNone)
    local list = {}
    table.insert(list, includeNone and "None" or "--")
    for _, name in ipairs(getSavedMacroFiles()) do
        table.insert(list, name)
    end
    return list
end

local function saveMapAssignmentsToDisk()
    if not writefile then return end
    ensureMacroFolder()
    pcall(function()
        writefile(MAP_ASSIGN_FILE, HttpService:JSONEncode(MapAssignments))
    end)
end

local function loadMapAssignmentsFromDisk()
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

local function updateOtherMapsAssignedUI()
    if not isInstanceAlive() or not OtherMapsAssignedLabel then return end
    local lines = {}
    for mapName, macroName in pairs(MapAssignments.Other) do
        if macroName and macroName ~= "" and macroName ~= "None" and macroName ~= "--" then
            table.insert(lines, string.format("• %s -> %s", mapName, macroName))
        end
    end
    table.sort(lines)
    pcall(function()
        if #lines == 0 then
            OtherMapsAssignedLabel:Set("Assigned: no maps assigned  (0 rows)")
        else
            OtherMapsAssignedLabel:Set(string.format("Assigned (%d rows):\n%s", #lines, table.concat(lines, "\n")))
        end
    end)
end

local function refreshAllMacroDropdowns(selectName)
    local dashOptions = getMacroDropdownOptions(false)
    local noneOptions = getMacroDropdownOptions(true)

    if MacroDropdownMain then
        pcall(function()
            MacroDropdownMain:Refresh(dashOptions, true)
            if selectName and selectName ~= "" then
                MacroDropdownMain:Set({ selectName })
            end
        end)
    end

    for mapName, dd in pairs(StoryMapDropdowns) do
        pcall(function()
            dd:Refresh(noneOptions, true)
            local saved = MapAssignments.Story[mapName]
            if saved and saved ~= "" then
                dd:Set({ saved })
            end
        end)
    end

    for mapName, dd in pairs(InfiniteMapDropdowns) do
        pcall(function()
            dd:Refresh(noneOptions, true)
            local saved = MapAssignments.Infinite[mapName]
            if saved and saved ~= "" then
                dd:Set({ saved })
            end
        end)
    end

    if OtherMapMacroDropdown then
        pcall(function()
            OtherMapMacroDropdown:Refresh(noneOptions, true)
        end)
    end
end

local function updateMacroRunUI(stateOverride)
    if not isInstanceAlive() then return end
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

    local totalSteps = #RecordedActions
    local displayStep = math.min(PlaybackStepIndex, totalSteps)
    if totalSteps == 0 then displayStep = 0 end

    pcall(function()
        if MacroStateLabel then
            MacroStateLabel:Set("Macro: " .. stateText)
        end
        if MacroStepProgressLabel then
            MacroStepProgressLabel:Set(string.format("Step: %d / %d", displayStep, totalSteps))
        end
    end)
end

local function updateMacroStepsPreview()
    if not isInstanceAlive() then return end
    local total = #RecordedActions
    pcall(function()
        if MacroStepsCountLabel then
            MacroStepsCountLabel:Set(string.format("Picked macro: %s  (%d rows)", tostring(Config.SelectedMacroName), total))
        end
        if MacroStepsListLabel then
            if total == 0 then
                MacroStepsListLabel:Set("#  |  Action  |  Unit  |  Tier/Slot  |  Yen\nno steps")
            else
                local previewLines = { "#  |  Action  |  Unit  |  Info  |  Yen" }
                local maxShow = math.min(total, 18)
                for i = 1, maxShow do
                    local st = RecordedActions[i]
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
                MacroStepsListLabel:Set(table.concat(previewLines, "\n"))
            end
        end
    end)
    updateMacroRunUI()
end

local function serializeCFrame(cf)
    return { cf:GetComponents() }
end

local function deserializeCFrame(comp)
    if type(comp) == "table" and #comp == 12 then
        return CFrame.new(unpack(comp))
    end
    return CFrame.new(0, 5, 0)
end

local function saveMacroToFile(macroName, stepsTable)
    local cleanName = sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        return false, "Enter a valid macro name first"
    end
    if not writefile then
        return false, "Executor lacks writefile API"
    end
    ensureMacroFolder()
    local ok, err = pcall(function()
        writefile(MACRO_FOLDER .. "/" .. cleanName .. ".json", HttpService:JSONEncode(stepsTable or RecordedActions))
    end)
    if not ok then
        return false, tostring(err)
    end
    return true, cleanName
end

local function loadMacroFromFile(macroName)
    local cleanName = sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        Config.SelectedMacroName = "--"
        RecordedActions = {}
        PlaybackStepIndex = 1
        updateMacroStepsPreview()
        return false
    end

    if not readfile or not isfile then
        return false
    end

    local filePath = MACRO_FOLDER .. "/" .. cleanName .. ".json"
    if not isfile(filePath) then
        RecordedActions = {}
        PlaybackStepIndex = 1
        updateMacroStepsPreview()
        return false
    end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(filePath))
    end)

    if ok and type(decoded) == "table" then
        Config.SelectedMacroName = cleanName
        RecordedActions = decoded
        PlaybackStepIndex = 1
        PlaybackStartTime = 0
        updateMacroStepsPreview()
        return true
    end

    return false
end

local function deleteMacroFile(macroName)
    local cleanName = sanitizeMacroName(macroName)
    if cleanName == "" or cleanName == "--" or cleanName == "None" then
        return false
    end
    local filePath = MACRO_FOLDER .. "/" .. cleanName .. ".json"
    if delfile and isfile and isfile(filePath) then
        pcall(function() delfile(filePath) end)
    end
    if Config.SelectedMacroName == cleanName then
        Config.SelectedMacroName = "--"
        RecordedActions = {}
        PlaybackStepIndex = 1
    end
    refreshAllMacroDropdowns("--")
    updateMacroStepsPreview()
    return true
end

local function importMacroFromTextOrUrl(rawInput, targetName)
    local trimmed = tostring(rawInput or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then
        return false, "Paste macro JSON or a raw URL first"
    end

    local jsonPayload = trimmed
    if trimmed:match("^https?://") then
        local fetched = httpFetchText(trimmed)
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

    local saveName = sanitizeMacroName(targetName)
    if saveName == "" or saveName == "--" or saveName == "None" then
        saveName = "imported_" .. tostring(os.time())
    end

    RecordedActions = decoded
    PlaybackStepIndex = 1
    local savedOk, resultMsg = saveMacroToFile(saveName, RecordedActions)
    if not savedOk then
        return false, resultMsg
    end

    Config.SelectedMacroName = saveName
    refreshAllMacroDropdowns(saveName)
    updateMacroStepsPreview()
    return true, saveName
end

-- ============================================================================
-- 7. GAME STATE READERS (YEN / MONEY, WAVE, EQUIPPED UNITS, MAP DETECTION)
-- ============================================================================
local function updateInGameStatus(text)
    if not isInstanceAlive() then return end
    if InGameStatusLabel then
        pcall(function()
            InGameStatusLabel:Set("Match Status: " .. text)
        end)
    end
end

local function getCurrentYen()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, child in ipairs(leaderstats:GetChildren()) do
            local n = child.Name:lower()
            if (n:find("money") or n:find("yen") or n:find("cash") or n:find("gold")) and (child:IsA("IntValue") or child:IsA("NumberValue")) then
                return tonumber(child.Value) or 0
            end
        end
    end

    local spawnUnitsGui = PlayerGui:FindFirstChild("spawn_units")
    if spawnUnitsGui then
        for _, lbl in ipairs(spawnUnitsGui:GetDescendants()) do
            if lbl:IsA("TextLabel") and isGuiActuallyVisible(lbl) then
                local clean = lbl.Text:gsub(",", ""):gsub("%s+", "")
                local yenNum = clean:match("^¥?(%d+)$") or clean:match("^(%d+)¥$")
                if yenNum and tonumber(yenNum) then
                    return tonumber(yenNum)
                end
            end
        end
    end

    return 0
end

local function getCurrentWave()
    local waveGui = PlayerGui:FindFirstChild("Waves", true) or PlayerGui:FindFirstChild("Wave", true)
    if waveGui and waveGui:IsA("TextLabel") then
        return tonumber(waveGui.Text:match("%d+")) or 0
    end
    return 0
end

local function isOwnedByLocalPlayer(unitModel)
    if not unitModel then return false end
    local ownerObj = unitModel:FindFirstChild("Owner")
        or (unitModel:FindFirstChild("_stats") and unitModel._stats:FindFirstChild("owner"))
        or unitModel:FindFirstChild("_stats")

    if ownerObj then
        if ownerObj:IsA("ObjectValue") then
            return ownerObj.Value == LocalPlayer
        elseif ownerObj:IsA("IntValue") or ownerObj:IsA("NumberValue") then
            return ownerObj.Value == LocalPlayer.UserId
        elseif ownerObj:IsA("StringValue") then
            return ownerObj.Value == LocalPlayer.Name or ownerObj.Value == tostring(LocalPlayer.UserId)
        end
    end

    local attrOwner = unitModel:GetAttribute("Owner") or unitModel:GetAttribute("owner")
    if attrOwner ~= nil then
        return tostring(attrOwner) == LocalPlayer.Name or tostring(attrOwner) == tostring(LocalPlayer.UserId)
    end
    return false
end

local function countMyPlacedUnits()
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if not unitsFolder then return 0 end
    local count = 0
    for _, model in ipairs(unitsFolder:GetChildren()) do
        if isOwnedByLocalPlayer(model) then
            count += 1
        end
    end
    return count
end

local function isStrictGUID(str)
    if type(str) ~= "string" then return false end
    local clean = str:gsub("[{}]", "")
    return clean:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function detectUnitPlacementType(slotContainer)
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

local function getEquippedUnitsInfo()
    local units, seen = {}, {}

    local spawnUnitsGui = PlayerGui:FindFirstChild("spawn_units")
    if spawnUnitsGui then
        local slotFrames = {}
        local lives = spawnUnitsGui:FindFirstChild("Lives")
        local frame = lives and lives:FindFirstChild("Frame")
        local unitsContainer = frame and frame:FindFirstChild("Units")

        if unitsContainer then
            for _, child in ipairs(unitsContainer:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible then
                    table.insert(slotFrames, child)
                end
            end
        else
            for _, desc in ipairs(spawnUnitsGui:GetDescendants()) do
                if desc:IsA("GuiButton") and isGuiActuallyVisible(desc) then
                    table.insert(slotFrames, desc)
                end
            end
        end

        table.sort(slotFrames, function(a, b)
            if a.LayoutOrder ~= b.LayoutOrder and (a.LayoutOrder > 0 or b.LayoutOrder > 0) then
                return a.LayoutOrder < b.LayoutOrder
            end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)

        for idx, slotObj in ipairs(slotFrames) do
            if idx <= 6 then
                local slotUUID = nil
                local costVal = nil
                local unitName = nil

                for _, item in ipairs({ slotObj, unpack(slotObj:GetDescendants()) }) do
                    if item.GetAttributes then
                        for k, v in pairs(item:GetAttributes()) do
                            local s = tostring(v)
                            if isStrictGUID(s) or (tostring(k):lower():find("uuid") and #s >= 8) then
                                slotUUID = s
                            elseif tostring(k):lower():find("name") and #s >= 2 and not s:find("Slot") then
                                unitName = s
                            end
                        end
                    end
                    if item:IsA("StringValue") then
                        local val = tostring(item.Value)
                        if isStrictGUID(val) or (item.Name:lower():find("uuid") and #val >= 8) then
                            slotUUID = val
                        elseif (item.Name:lower():find("unit") or item.Name:lower():find("id")) and #val >= 2 then
                            unitName = val
                        end
                    elseif item:IsA("TextLabel") and isGuiActuallyVisible(item) then
                        local num = tonumber((item.Text:gsub(",", ""):match("%d+")))
                        if num and num >= 50 and num <= 100000 then
                            costVal = num
                        end
                    end
                end

                local clickBtn = slotObj:IsA("GuiButton") and slotObj or slotObj:FindFirstChildWhichIsA("GuiButton", true)
                local hasUnit = (slotUUID ~= nil) or (costVal ~= nil) or (clickBtn ~= nil and slotObj:FindFirstChildWhichIsA("ViewportFrame", true) ~= nil)

                if hasUnit then
                    local finalUUID = slotUUID or ("SLOT_" .. tostring(idx))
                    if not seen[finalUUID] then
                        seen[finalUUID] = true
                        table.insert(units, {
                            uuid = finalUUID,
                            unitName = unitName or ("Slot " .. tostring(idx)),
                            slotIndex = idx,
                            isHill = detectUnitPlacementType(slotObj) or (slotHillOverrides[idx] == true),
                            cost = costVal or 0,
                            hotbarButton = clickBtn,
                            useHotbarKey = (slotUUID == nil)
                        })
                    end
                end
            end
        end
    end

    if #units == 0 then
        for _, uuid in ipairs(learnedUnitUUIDs) do
            if not seen[uuid] and #units < 6 then
                seen[uuid] = true
                local idx = #units + 1
                table.insert(units, {
                    uuid = uuid,
                    unitName = "Slot " .. tostring(idx),
                    slotIndex = idx,
                    isHill = (slotHillOverrides[idx] == true),
                    cost = 0
                })
            end
        end
    end

    if #units == 0 then
        for slotNum = 1, 6 do
            table.insert(units, {
                uuid = "SLOT_" .. tostring(slotNum),
                unitName = "Slot " .. tostring(slotNum),
                slotIndex = slotNum,
                isHill = (slotHillOverrides[slotNum] == true),
                cost = 0,
                useHotbarKey = true
            })
        end
    end

    return units
end

local function findSlotInfoForUUID(uuid)
    local equipped = getEquippedUnitsInfo()
    for _, info in ipairs(equipped) do
        if info.uuid == uuid then
            return info
        end
    end
    return nil
end

local function equipMacroUnitsInLobby()
    if not Config.EquipMacroUnits or not isInLobby() or #RecordedActions == 0 then return end
    local c2s = getEndpoints()
    if not c2s then return end

    local equipRemote = c2s:FindFirstChild("equip_unit") or c2s:FindFirstChild("request_equip_unit")
    local unequipRemote = c2s:FindFirstChild("unequip_all") or c2s:FindFirstChild("request_unequip_all")
    if not equipRemote then return end

    local uniqueUUIDs = {}
    local seen = {}
    for _, step in ipairs(RecordedActions) do
        if step.UnitUUID and isStrictGUID(step.UnitUUID) and not seen[step.UnitUUID] then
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

local function detectCurrentStageName()
    local textPool = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) and obj.Text ~= "" and #obj.Text <= 60 then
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

local function applyMacroMapsForCurrentStage()
    if not Config.UseMacroMaps or not isInActiveMatch() then return end
    local stageName, isInfinite = detectCurrentStageName()
    if not stageName then return end

    local stageKey = (isInfinite and "INF_" or "STD_") .. stageName
    if lastAutoMappedStage == stageKey then return end
    lastAutoMappedStage = stageKey

    local chosenMacro = nil
    if isInfinite and MapAssignments.Infinite[stageName] and MapAssignments.Infinite[stageName] ~= "None" then
        chosenMacro = MapAssignments.Infinite[stageName]
    elseif MapAssignments.Story[stageName] and MapAssignments.Story[stageName] ~= "None" then
        chosenMacro = MapAssignments.Story[stageName]
    elseif MapAssignments.Other[stageName] and MapAssignments.Other[stageName] ~= "None" then
        chosenMacro = MapAssignments.Other[stageName]
    end

    if chosenMacro and chosenMacro ~= "--" then
        if loadMacroFromFile(chosenMacro) then
            Config.PlayMacroEnabled = true
            PlaybackStepIndex = 1
            PlaybackStartTime = os.clock()
            updateInGameStatus(string.format("Macro Maps: Loaded '%s' for %s", chosenMacro, stageName))
        end
    end
end

-- ============================================================================
-- 8. LIVE MACRO RECORDER HOOK (CAPTURES PLACE, UPGRADE, SELL + YEN & WAVE)
-- ============================================================================
local function initMacroRecorderHook()
    if env.AA_UnifiedHub_HookInstalled then return end
    if not hookmetamethod or not getnamecallmethod then return end
    env.AA_UnifiedHub_HookInstalled = true

    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local method = getnamecallmethod()
        local args = { ... }

        if isInstanceAlive() and not checkcaller() and (method == "InvokeServer" or method == "FireServer") then
            local remoteName = tostring(self.Name):lower()

            if remoteName == "spawn_unit" or remoteName == "request_spawn_unit" then
                local unitUUID = tostring(args[1])
                local cf = typeof(args[2]) == "CFrame" and args[2] or CFrame.new()
                if unitUUID ~= "" and unitUUID ~= "nil" then
                    local alreadyKnown = false
                    for _, u in ipairs(learnedUnitUUIDs) do
                        if u == unitUUID then alreadyKnown = true break end
                    end
                    if not alreadyKnown then
                        table.insert(learnedUnitUUIDs, unitUUID)
                    end
                end

                if Config.RecordMacroEnabled then
                    local elapsed = math.floor((os.clock() - recordStartTime) * 100) / 100
                    local slotInfo = findSlotInfoForUUID(unitUUID)
                    local yenBefore = getCurrentYen()
                    local waveNow = getCurrentWave()

                    local stepEntry = {
                        Action = "Place",
                        Time = elapsed,
                        Wave = waveNow,
                        Yen = (slotInfo and slotInfo.cost) or 0,
                        UnitUUID = unitUUID,
                        UnitName = (slotInfo and slotInfo.unitName) or ("Slot " .. tostring((slotInfo and slotInfo.slotIndex) or 1)),
                        SlotIndex = (slotInfo and slotInfo.slotIndex) or 1,
                        CFrame = serializeCFrame(cf)
                    }
                    table.insert(RecordedActions, stepEntry)
                    task.spawn(updateMacroStepsPreview)

                    task.delay(0.35, function()
                        if not isInstanceAlive() then return end
                        local yenAfter = getCurrentYen()
                        local spentYen = math.max(0, yenBefore - yenAfter)
                        if spentYen > 0 then
                            stepEntry.Yen = spentYen
                            updateMacroStepsPreview()
                        end
                    end)
                end

            elseif Config.RecordMacroEnabled and (remoteName == "upgrade_unit_ingame" or remoteName == "upgrade_unit") then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local elapsed = math.floor((os.clock() - recordStartTime) * 100) / 100
                    local pivot = targetModel:GetPivot()
                    local yenBefore = getCurrentYen()
                    local waveNow = getCurrentWave()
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
                    table.insert(RecordedActions, stepEntry)
                    task.spawn(updateMacroStepsPreview)

                    task.delay(0.35, function()
                        if not isInstanceAlive() then return end
                        local yenAfter = getCurrentYen()
                        local spentYen = math.max(0, yenBefore - yenAfter)
                        local tierVal = 1
                        local statsFolder = targetModel:FindFirstChild("_stats")
                        if statsFolder and statsFolder:FindFirstChild("upgrade") then
                            tierVal = tonumber(statsFolder.upgrade.Value) or 1
                        end
                        stepEntry.Yen = spentYen
                        stepEntry.Tier = tierVal
                        updateMacroStepsPreview()
                    end)
                end

            elseif Config.RecordMacroEnabled and (remoteName == "sell_unit_ingame" or remoteName == "sell_unit") then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local elapsed = math.floor((os.clock() - recordStartTime) * 100) / 100
                    local pivot = targetModel:GetPivot()
                    table.insert(RecordedActions, {
                        Action = "Sell",
                        Time = elapsed,
                        Wave = getCurrentWave(),
                        Yen = 0,
                        UnitName = targetModel.Name,
                        Position = { pivot.X, pivot.Y, pivot.Z }
                    })
                    task.spawn(updateMacroStepsPreview)
                end
            end
        end

        return oldNamecall(self, ...)
    end))
end

-- ============================================================================
-- 9. PLACEMENT EXECUTION, SMART PATH & REPLAY
-- ============================================================================
local function resetSmartPlacementTracking()
    allUnitsPlacedLocked = false
    smartPlacedCounts = {}
    slotCappedInGame = {}
    slotConsecutiveFailsAfterPlace = {}
    slotLastAttemptTime = {}
    rejectedPocketCoords = {}
    activePathPercent = Config.PathPercent
    crowdedStepAttempts = 0
    matchEndReported = false
    lastAutoMappedStage = ""
end

local function stepDownPathPercentOnCrowded()
    local step = math.max(1, math.floor(tonumber(Config.PathFallbackStep) or 5))
    crowdedStepAttempts += 1

    if (crowdedStepAttempts * step) > 100 then
        activePathPercent = Config.PathPercent
        crowdedStepAttempts = 0
        rejectedPocketCoords = {}
        return activePathPercent
    end

    local nextPct = activePathPercent - step
    if nextPct < 0 then
        nextPct = 100
    end
    activePathPercent = nextPct
    return activePathPercent
end

local function recordRejectedCoord(pos)
    for _, entry in ipairs(rejectedPocketCoords) do
        if (entry.pos - pos).Magnitude < 3.0 then
            entry.fails += 1
            return
        end
    end
    table.insert(rejectedPocketCoords, { pos = pos, fails = 1 })
end

local function isCoordRejected(pos)
    for _, entry in ipairs(rejectedPocketCoords) do
        if entry.fails >= 1 and (entry.pos - pos).Magnitude < 3.0 then
            return true
        end
    end
    return false
end

local function didGameShowMaxCapAlert()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) and obj.Text ~= "" then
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

local function sampleLiveEnemyPath()
    if not isInActiveMatch() then return end
    local enemiesFolder = workspace:FindFirstChild("_ENEMIES") or workspace:FindFirstChild("Enemies")
    if not enemiesFolder then return end

    if not trackedEnemyModel or not trackedEnemyModel.Parent then
        local candidates = enemiesFolder:GetChildren()
        if #candidates > 0 then
            trackedEnemyModel = candidates[1]
        end
    end

    if trackedEnemyModel and trackedEnemyModel.Parent then
        local pos = trackedEnemyModel:GetPivot().Position
        local lastPt = liveEnemyTrail[#liveEnemyTrail]
        if not lastPt or (pos - lastPt).Magnitude >= 2.5 then
            if not lastPt or (pos - lastPt).Magnitude < 120 then
                table.insert(liveEnemyTrail, pos)
            end
        end
    end
end

local function validateWaypointChain(orderedPoints, playerPos)
    if not orderedPoints or #orderedPoints < 2 then return false end

    if playerPos then
        local minDistToPlayer = math.huge
        for _, pt in ipairs(orderedPoints) do
            local d = (pt - playerPos).Magnitude
            if d < minDistToPlayer then minDistToPlayer = d end
        end
        if minDistToPlayer > 550 then
            return false
        end
    end

    for i = 1, #orderedPoints - 1 do
        local stepDist = (orderedPoints[i + 1] - orderedPoints[i]).Magnitude
        if stepDist > 260 then
            return false
        end
    end

    return true
end

local function discoverStrictMapWaypoints()
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local playerPos = hrp and hrp.Position or nil

    local searchRoots = {}
    if workspace:FindFirstChild("_MAP") then table.insert(searchRoots, workspace._MAP) end
    if workspace:FindFirstChild("Map") then table.insert(searchRoots, workspace.Map) end
    table.insert(searchRoots, workspace)

    local validChains = {}
    for _, root in ipairs(searchRoots) do
        for _, container in ipairs(root:GetDescendants()) do
            if container:IsA("Folder") or container:IsA("Model") then
                local numbered = {}
                local maxIdx = 0
                for _, child in ipairs(container:GetChildren()) do
                    if child:IsA("BasePart") or child:IsA("Attachment") then
                        local numStr = child.Name:match("^(%d+)$")
                            or child.Name:match("^[Ww]aypoint[%s_%-]*(%d+)$")
                            or child.Name:match("^[Nn]ode[%s_%-]*(%d+)$")
                            or child.Name:match("^[Pp]oint[%s_%-]*(%d+)$")
                        local idx = tonumber(numStr)
                        if idx and idx >= 1 and idx <= 200 then
                            local pos = child:IsA("BasePart") and child.Position or child.WorldPosition
                            numbered[idx] = pos
                            if idx > maxIdx then maxIdx = idx end
                        end
                    end
                end

                if maxIdx >= 3 and numbered[1] and numbered[2] and numbered[3] then
                    local chain = {}
                    for i = 1, maxIdx do
                        if numbered[i] then
                            table.insert(chain, numbered[i])
                        else
                            break
                        end
                    end
                    if #chain >= 3 and validateWaypointChain(chain, playerPos) then
                        table.insert(validChains, chain)
                    end
                end
            end
        end
        if #validChains > 0 then break end
    end

    table.sort(validChains, function(a, b) return #a > #b end)
    if validChains[1] then
        return validChains[1], "Map Nodes (" .. #validChains[1] .. " pts)"
    end

    if #liveEnemyTrail >= 3 and validateWaypointChain(liveEnemyTrail, playerPos) then
        return liveEnemyTrail, "Live Enemy Path (" .. #liveEnemyTrail .. " pts)"
    end

    local spawnPos, basePos
    local mapRoot = workspace:FindFirstChild("_MAP") or workspace:FindFirstChild("Map") or workspace
    for _, obj in ipairs(mapRoot:GetDescendants()) do
        if obj:IsA("BasePart") then
            local n = obj.Name:lower()
            if not spawnPos and (n:find("enemyspawn") or n:find("mobspawn") or n == "spawn" or n:find("portal_spawn")) then
                if not playerPos or (obj.Position - playerPos).Magnitude < 450 then
                    spawnPos = obj.Position
                end
            elseif not basePos and (n == "base" or n == "goal" or n == "end" or n:find("nexus") or n:find("crystal")) then
                if not playerPos or (obj.Position - playerPos).Magnitude < 450 then
                    basePos = obj.Position
                end
            end
        end
    end

    if spawnPos and basePos and (spawnPos - basePos).Magnitude > 10 and (spawnPos - basePos).Magnitude < 450 then
        return { spawnPos, basePos }, "Spawn -> Base"
    end

    return nil, "Waiting for Wave / Path..."
end

local function getActiveMapWaypoints()
    if not cachedMapWaypoints or #cachedMapWaypoints < 2 or (os.clock() - lastMapScanTime) > 3 then
        cachedMapWaypoints, cachedPathSourceLabel = discoverStrictMapWaypoints()
        lastMapScanTime = os.clock()
    end
    return cachedMapWaypoints, cachedPathSourceLabel
end

local function updateSmartPathMarker(targetPos)
    if targetPos then
        LastMarkerPosition = targetPos
    end

    local posToUse = targetPos or LastMarkerPosition
    if not isInstanceAlive() or not Config.ShowPathMarker or not isInActiveMatch() or not posToUse then
        destroyPathMarker()
        return
    end

    local diameter = math.clamp(tonumber(Config.MarkerSize) or 10, 2, 40)

    if not PathMarkerPart or not PathMarkerPart.Parent then
        destroyPathMarker()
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
        PathMarkerPart = marker
    end

    PathMarkerPart.Size = Vector3.new(0.35, diameter, diameter)
    PathMarkerPart.CFrame = CFrame.new(posToUse + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

local function isDebrisOrDecorativeProp(part)
    if not part or not part:IsA("BasePart") then return true end
    if not part.CanCollide or part.Transparency >= 0.95 then
        return true
    end
    if part.Size.Magnitude < 4.5 then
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

local function buildPlacementRaycastParams()
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local excludeList = {}
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if unitsFolder then table.insert(excludeList, unitsFolder) end
    local enemiesFolder = workspace:FindFirstChild("_ENEMIES") or workspace:FindFirstChild("Enemies")
    if enemiesFolder then table.insert(excludeList, enemiesFolder) end
    if LocalPlayer.Character then table.insert(excludeList, LocalPlayer.Character) end
    if PathMarkerPart then table.insert(excludeList, PathMarkerPart) end

    for _, folderName in ipairs({ "Debris", "Effects", "VFX", "_EFFECTS", "Props" }) do
        local f = workspace:FindFirstChild(folderName, true)
        if f then table.insert(excludeList, f) end
    end

    rayParams.FilterDescendantsInstances = excludeList
    return rayParams
end

local function checkUnitObstructionAtPos(pos)
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if not unitsFolder then return false, false end

    local blockedByOtherPlayer = false
    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        local dist = (unitModel:GetPivot().Position - pos).Magnitude
        local owned = isOwnedByLocalPlayer(unitModel)
        local minSpacing = owned and 3.6 or 4.6
        if dist < minSpacing then
            if not owned then
                blockedByOtherPlayer = true
            end
            return true, blockedByOtherPlayer
        end
    end
    return false, false
end

local function isRoadOrUnbuildablePart(part)
    if not part then return true end
    local n = part.Name:lower()
    if n:find("path") or n:find("road") or n:find("track") or n:find("waypoint")
        or n:find("water") or n:find("lava") or n:find("void") or n:find("ocean")
        or n:find("sea") or n:find("river") or n:find("barrier") or n:find("border")
        or n:find("bridge") or n:find("plank") then
        return true
    end
    if part.Parent then
        local pn = part.Parent.Name:lower()
        if pn == "path" or pn == "paths" or pn == "road" or pn == "waypoints" or pn == "water" or pn == "bridge" then
            return true
        end
    end
    return false
end

local function hasClearLineToRoad(unitGroundPos, roadPoint, rayParams)
    local fromPos = unitGroundPos + Vector3.new(0, 2.5, 0)
    local toPos = roadPoint + Vector3.new(0, 2.5, 0)
    local dir = toPos - fromPos
    if dir.Magnitude < 0.5 then return true end

    local wallHit = workspace:Raycast(fromPos, dir, rayParams)
    if wallHit and wallHit.Instance and not isDebrisOrDecorativeProp(wallHit.Instance) and not isRoadOrUnbuildablePart(wallHit.Instance) then
        return false
    end
    return true
end

local function getExactPointAtPathPercent(waypoints, percent)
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

local function findBestPocketPositionAtPoint(pointOnPath, forwardDir, isHillUnit)
    local rayParams = buildPlacementRaycastParams()

    local roadFloorHit = workspace:Raycast(pointOnPath + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), rayParams)
    local roadY = roadFloorHit and roadFloorHit.Position.Y or pointOnPath.Y
    local exactRoadAnchor = Vector3.new(pointOnPath.X, roadY, pointOnPath.Z)

    updateSmartPathMarker(exactRoadAnchor)

    if roadFloorHit and roadFloorHit.Instance then
        local rn = roadFloorHit.Instance.Name:lower()
        if rn:find("bridge") or rn:find("plank") or rn:find("water") then
            return nil, false, "bridge_or_water"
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

    if isHillUnit then
        for radius = 4, Config.CliffSearchRadius, 3 do
            for angleDeg = 0, 340, 20 do
                local rad = math.rad(angleDeg)
                local sampleXZ = exactRoadAnchor + Vector3.new(math.cos(rad) * radius, 0, math.sin(rad) * radius)
                local hit = workspace:Raycast(Vector3.new(sampleXZ.X, roadY + 22, sampleXZ.Z), Vector3.new(0, -26, 0), rayParams)

                if hit and hit.Instance and not isDebrisOrDecorativeProp(hit.Instance) and hit.Normal.Y >= 0.93 and not isRoadOrUnbuildablePart(hit.Instance) then
                    local heightDiff = hit.Position.Y - roadY
                    if heightDiff >= 3.2 and heightDiff <= 20.0 then
                        local occupied, byOtherPlayer = checkUnitObstructionAtPos(hit.Position)
                        if byOtherPlayer then sawOtherPlayerUnit = true end
                        if not occupied and not isCoordRejected(hit.Position) then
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
            return CFrame.new(candidates[1].pos), true, "none"
        end
    end

    local sideDistances = {
        Config.PathSideOffset,
        Config.PathSideOffset + 2.5,
        Config.PathSideOffset + 5.0,
        Config.PathSideOffset + 7.5,
        3.8
    }
    local alongOffsets = { 0, 2.5, -2.5, 5.0, -5.0 }

    for _, along in ipairs(alongOffsets) do
        for _, sideDist in ipairs(sideDistances) do
            for _, sideSign in ipairs({ 1, -1 }) do
                local testXZ = exactRoadAnchor + (rightDir * (sideDist * sideSign)) + (flatDir * along)
                local hit = workspace:Raycast(Vector3.new(testXZ.X, roadY + 7, testXZ.Z), Vector3.new(0, -14, 0), rayParams)

                if hit and hit.Instance and not isDebrisOrDecorativeProp(hit.Instance) and hit.Normal.Y >= 0.94 then
                    local elevDiff = math.abs(hit.Position.Y - roadY)
                    if elevDiff <= 3.0 and not isRoadOrUnbuildablePart(hit.Instance) then
                        local occupied, byOtherPlayer = checkUnitObstructionAtPos(hit.Position)
                        if byOtherPlayer then sawOtherPlayerUnit = true end

                        if not occupied and not isCoordRejected(hit.Position) then
                            if hasClearLineToRoad(hit.Position, exactRoadAnchor, rayParams) then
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
        return CFrame.new(candidates[1].pos), false, "none"
    end

    if sawOtherPlayerUnit then
        return nil, false, "other_player"
    elseif sawDebrisOrWater then
        return nil, false, "bridge_or_water"
    end
    return nil, false, "blocked"
end

local function placeViaHotbarAndClick(unitInfo, worldPos)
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
    local wasGuiEnabled = RayfieldScreenGui and RayfieldScreenGui.Enabled

    pcall(function()
        if RayfieldScreenGui then
            RayfieldScreenGui.Enabled = false
        end

        if unitInfo.hotbarButton and isGuiActuallyVisible(unitInfo.hotbarButton) then
            clickGuiButton(unitInfo.hotbarButton)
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
        if RayfieldScreenGui and wasGuiEnabled ~= nil then
            RayfieldScreenGui.Enabled = wasGuiEnabled
        end
    end)

    return true
end

local function invokeSpawnUnitVerified(spawnRemote, unitInfo, spawnCFrame)
    if not spawnCFrame then return false, "invalid_spot" end

    local beforeCount = countMyPlacedUnits()
    local uuid = type(unitInfo) == "table" and unitInfo.uuid or tostring(unitInfo)
    local slotIndex = type(unitInfo) == "table" and unitInfo.slotIndex or 1

    local activeUUID = uuid
    local equipped = getEquippedUnitsInfo()
    local matchedEquipped = nil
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
        task.wait(0.18)
        if countMyPlacedUnits() > beforeCount then
            return true, "none"
        end

        if ok and type(res) == "string" then
            local msg = res:lower()
            if msg:find("money") or msg:find("yen") or msg:find("cash") or msg:find("afford") or msg:find("enough") then
                return false, "insufficient_yen"
            end
        end

        pcall(function()
            if spawnRemote:IsA("RemoteFunction") then
                spawnRemote:InvokeServer(activeUUID, spawnCFrame, false)
            elseif spawnRemote:IsA("RemoteEvent") then
                spawnRemote:FireServer(activeUUID, spawnCFrame, false)
            end
        end)
        task.wait(0.18)
        if countMyPlacedUnits() > beforeCount then
            return true, "none"
        end
    end

    local clickTargetInfo = matchedEquipped or { slotIndex = slotIndex }
    placeViaHotbarAndClick(clickTargetInfo, spawnCFrame.Position)
    task.wait(0.18)
    if countMyPlacedUnits() > beforeCount then
        return true, "none"
    end

    return false, "invalid_spot"
end

local function findNearestOwnedUnit(posTable, maxDist)
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if not unitsFolder or type(posTable) ~= "table" then return nil end
    local targetVec = Vector3.new(posTable[1], posTable[2], posTable[3])
    local closestModel, bestDist = nil, maxDist or 6.5
    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        if isOwnedByLocalPlayer(unitModel) then
            local dist = (unitModel:GetPivot().Position - targetVec).Magnitude
            if dist <= bestDist then
                bestDist = dist
                closestModel = unitModel
            end
        end
    end
    return closestModel
end

local function runMacroPlaybackEngine()
    if not isInstanceAlive() or not Config.PlayMacroEnabled then return end
    if #RecordedActions == 0 then
        updateMacroRunUI("• idle (no steps)")
        return
    end

    if PlaybackStartTime == 0 then
        PlaybackStartTime = os.clock()
    end

    local c2s = getEndpoints()
    if not c2s then return end

    local step = RecordedActions[PlaybackStepIndex]
    if not step then
        updateMacroRunUI("• complete")
        updateInGameStatus(string.format("Macro Complete (%d / %d)", #RecordedActions, #RecordedActions))
        return
    end

    local mode = Config.PlayMacroBy or "Money"
    local requiredYen = tonumber(step.Yen) or 0
    local currentYen = getCurrentYen()

    if mode == "Money" then
        if requiredYen > 0 and currentYen < requiredYen then
            updateMacroRunUI(string.format("• waiting Yen (%d/%d)", currentYen, requiredYen))
            updateInGameStatus(string.format("Macro Step %d/%d — Waiting Yen (%d / %d)", PlaybackStepIndex, #RecordedActions, currentYen, requiredYen))
            return
        end
    elseif mode == "Time" then
        local elapsed = os.clock() - PlaybackStartTime
        local targetTime = tonumber(step.Time) or 0
        if elapsed < targetTime then
            updateMacroRunUI(string.format("• waiting %.1fs", targetTime - elapsed))
            updateInGameStatus(string.format("Macro Step %d/%d — Next in %.1fs", PlaybackStepIndex, #RecordedActions, targetTime - elapsed))
            return
        end
    elseif mode == "Wave" then
        local targetWave = tonumber(step.Wave) or 0
        if getCurrentWave() < targetWave then
            updateMacroRunUI(string.format("• waiting Wave %d", targetWave))
            updateInGameStatus(string.format("Macro Step %d/%d — Waiting Wave %d", PlaybackStepIndex, #RecordedActions, targetWave))
            return
        end
        if requiredYen > 0 and currentYen < requiredYen then
            updateMacroRunUI(string.format("• waiting Yen (%d/%d)", currentYen, requiredYen))
            return
        end
    end

    updateMacroRunUI("• playing")

    if step.Action == "Place" then
        local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")
        local cf = deserializeCFrame(step.CFrame)
        local placedOk, failKind = invokeSpawnUnitVerified(spawnRemote, {
            uuid = step.UnitUUID,
            slotIndex = step.SlotIndex or 1
        }, cf)

        if placedOk then
            PlaybackStepIndex += 1
            updateMacroStepsPreview()
            updateInGameStatus(string.format("Macro Placed Step %d/%d (%s)", PlaybackStepIndex - 1, #RecordedActions, tostring(step.UnitName or "Unit")))
            task.wait(0.2)
        elseif failKind == "insufficient_yen" then
            updateMacroRunUI("• waiting for Yen")
        end

    elseif step.Action == "Upgrade" then
        local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
        local unitModel = findNearestOwnedUnit(step.Position, 7.0)
        if upgradeRemote and unitModel then
            local ok = pcall(function()
                if upgradeRemote:IsA("RemoteFunction") then upgradeRemote:InvokeServer(unitModel)
                else upgradeRemote:FireServer(unitModel) end
            end)
            if ok then
                PlaybackStepIndex += 1
                updateMacroStepsPreview()
                updateInGameStatus(string.format("Macro Upgraded Step %d/%d", PlaybackStepIndex - 1, #RecordedActions))
                task.wait(0.25)
            end
        else
            PlaybackStepIndex += 1
            updateMacroStepsPreview()
        end

    elseif step.Action == "Sell" then
        local sellRemote = c2s:FindFirstChild("sell_unit_ingame") or c2s:FindFirstChild("sell_unit")
        local unitModel = findNearestOwnedUnit(step.Position, 7.0)
        if sellRemote and unitModel then
            pcall(function()
                if sellRemote:IsA("RemoteFunction") then sellRemote:InvokeServer(unitModel)
                else sellRemote:FireServer(unitModel) end
            end)
        end
        PlaybackStepIndex += 1
        updateMacroStepsPreview()
    else
        PlaybackStepIndex += 1
        updateMacroStepsPreview()
    end
end

local function areAllEquippedSlotsFinished(equippedUnits)
    local activeConfiguredSlots = 0
    for _, unitInfo in ipairs(equippedUnits) do
        local slotIdx = unitInfo.slotIndex
        local targetMax = math.floor(tonumber(Config.SlotMaxUnits[slotIdx]) or 0)
        if targetMax > 0 then
            activeConfiguredSlots += 1
            local placed = smartPlacedCounts[slotIdx] or 0
            if placed < targetMax and not slotCappedInGame[slotIdx] then
                return false
            end
        end
    end
    return activeConfiguredSlots > 0
end

local function lockAllRemainingSlots()
    allUnitsPlacedLocked = true
    for i = 1, 6 do
        slotCappedInGame[i] = true
    end
end

local function runAutoUpgrades(c2s)
    if not Config.AutoUpgrade or getCurrentWave() > Config.MaxUpgradeWave then return end
    local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if upgradeRemote and unitsFolder then
        for _, unitModel in ipairs(unitsFolder:GetChildren()) do
            if not isInstanceAlive() or Config.Paused or not Config.AutoUpgrade then return end
            if isOwnedByLocalPlayer(unitModel) then
                pcall(function()
                    if upgradeRemote:IsA("RemoteFunction") then upgradeRemote:InvokeServer(unitModel)
                    elseif upgradeRemote:IsA("RemoteEvent") then upgradeRemote:FireServer(unitModel) end
                end)
                task.wait(0.15)
            end
        end
    end
end

local function runSmartPathPlacement()
    if not isInstanceAlive() then return end
    local c2s = getEndpoints()
    if not c2s then
        updateInGameStatus("Waiting for stage to load...")
        return
    end

    local waypoints, pathSource = getActiveMapWaypoints()
    if not waypoints or #waypoints < 2 then
        updateInGameStatus("Scanning map path (" .. pathSource .. ")...")
        return
    end

    local pointOnPath, forwardDir = getExactPointAtPathPercent(waypoints, activePathPercent)
    if not pointOnPath then return end

    updateSmartPathMarker(pointOnPath)

    if not Config.AutoPlace then
        updateInGameStatus(string.format(
            "Auto-Place OFF — %s",
            Config.AutoUpgrade and "Auto-Upgrade ON" or "Auto-Upgrade OFF"
        ))
        runAutoUpgrades(c2s)
        return
    end

    if allUnitsPlacedLocked then
        local onField = countMyPlacedUnits()
        updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            onField,
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
        runAutoUpgrades(c2s)
        return
    end

    local equippedUnits = getEquippedUnitsInfo()

    if areAllEquippedSlotsFinished(equippedUnits) then
        allUnitsPlacedLocked = true
        updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            countMyPlacedUnits(),
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
        runAutoUpgrades(c2s)
        return
    end

    local testGroundCFrame, _, testBlockReason = findBestPocketPositionAtPoint(pointOnPath, forwardDir, false)
    local testHillCFrame = findBestPocketPositionAtPoint(pointOnPath, forwardDir, true)

    if not testGroundCFrame and not testHillCFrame then
        local oldPct = activePathPercent
        local newPct = stepDownPathPercentOnCrowded()
        local reasonLabel = (testBlockReason == "other_player") and "Occupied"
            or ((testBlockReason == "bridge_or_water") and "Bridge/Water" or "Blocked")
        updateInGameStatus(string.format("%s at %d%% -> %d%%", reasonLabel, oldPct, newPct))
        local newPt = getExactPointAtPathPercent(waypoints, activePathPercent)
        if newPt then
            updateSmartPathMarker(newPt)
        end
        return
    end

    local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")

    for _, unitInfo in ipairs(equippedUnits) do
        if not isInstanceAlive() or Config.Paused or not Config.AutoPlace or allUnitsPlacedLocked then break end

        if didGameShowMaxCapAlert() and countMyPlacedUnits() > 0 then
            lockAllRemainingSlots()
            break
        end

        local slotIdx = unitInfo.slotIndex
        local targetMax = math.floor(tonumber(Config.SlotMaxUnits[slotIdx]) or 0)
        smartPlacedCounts[slotIdx] = smartPlacedCounts[slotIdx] or 0

        local lastAttempt = slotLastAttemptTime[slotIdx] or 0
        local cooldownReady = (os.clock() - lastAttempt) >= 0.9

        if targetMax > 0 and smartPlacedCounts[slotIdx] < targetMax and not slotCappedInGame[slotIdx] and cooldownReady then
            slotLastAttemptTime[slotIdx] = os.clock()

            local wantHill = unitInfo.isHill or (slotHillOverrides[slotIdx] == true)
            local spawnCFrame, placedOnCliff = findBestPocketPositionAtPoint(pointOnPath, forwardDir, wantHill)

            if not spawnCFrame then
                local oldPct = activePathPercent
                local newPct = stepDownPathPercentOnCrowded()
                updateInGameStatus(string.format("Blocked at %d%% -> %d%%", oldPct, newPct))
                break
            end

            updateInGameStatus(string.format(
                "%d%% — Slot %d (%d/%d)",
                activePathPercent,
                slotIdx,
                smartPlacedCounts[slotIdx] + 1,
                targetMax
            ))

            local placedOk, failKind = invokeSpawnUnitVerified(spawnRemote, unitInfo, spawnCFrame)
            if placedOk then
                smartPlacedCounts[slotIdx] += 1
                slotConsecutiveFailsAfterPlace[slotIdx] = 0
                updateInGameStatus(string.format(
                    "Placed Slot %d (%d/%d) [%s]",
                    slotIdx,
                    smartPlacedCounts[slotIdx],
                    targetMax,
                    placedOnCliff and "Cliff" or "Ground"
                ))
                task.wait(0.2)
            else
                if failKind == "insufficient_yen" then
                    updateInGameStatus(string.format(
                        "Waiting for Yen — Slot %d (%d/%d)",
                        slotIdx,
                        smartPlacedCounts[slotIdx],
                        targetMax
                    ))
                else
                    recordRejectedCoord(spawnCFrame.Position)
                    slotHillOverrides[slotIdx] = not wantHill

                    local altCFrame = findBestPocketPositionAtPoint(pointOnPath, forwardDir, not wantHill)
                    if not altCFrame then
                        local oldPct = activePathPercent
                        local newPct = stepDownPathPercentOnCrowded()
                        updateInGameStatus(string.format("Unplaceable at %d%% -> %d%%", oldPct, newPct))
                        break
                    end

                    if smartPlacedCounts[slotIdx] >= 1 then
                        slotConsecutiveFailsAfterPlace[slotIdx] = (slotConsecutiveFailsAfterPlace[slotIdx] or 0) + 1
                        if slotConsecutiveFailsAfterPlace[slotIdx] >= 5 and didGameShowMaxCapAlert() then
                            slotCappedInGame[slotIdx] = true
                        end
                    end
                end
            end
        end
    end

    if areAllEquippedSlotsFinished(equippedUnits) then
        allUnitsPlacedLocked = true
        updateInGameStatus(string.format(
            "All Units Placed (%d on field) | %s",
            countMyPlacedUnits(),
            Config.AutoUpgrade and "Upgrading..." or "Upgrade OFF"
        ))
    end

    runAutoUpgrades(c2s)
end

local function scrapeMatchSummary()
    local outcome, rewardsList = "Match Completed", {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and isGuiActuallyVisible(obj) and obj.Text ~= "" then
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

local function checkReplayScreen()
    if not isInstanceAlive() then return end
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextButton") and isGuiActuallyVisible(obj) then
            local txt = obj.Text:lower()
            if txt == "replay" or txt:find("play again") then
                if not matchEndReported then
                    matchEndReported = true
                    TotalRunsCompleted += 1
                    local durationSec = math.floor(os.clock() - MatchStartTime)
                    local outcome, rewards = scrapeMatchSummary()

                    if Config.NotifyMatchEnd then
                        local embedColor = outcome:lower():find("defeat") and 15158332 or 3447003
                        task.spawn(sendDiscordWebhook,
                            "Anime Adventures — " .. outcome,
                            "Run #" .. tostring(TotalRunsCompleted) .. " has finished.",
                            embedColor,
                            {
                                { name = "AFK Mode", value = Config.ActiveFarmMode, inline = true },
                                { name = "Wave Reached", value = tostring(getCurrentWave()), inline = true },
                                { name = "Clear Time", value = string.format("%dm %02ds", math.floor(durationSec / 60), durationSec % 60), inline = true },
                                { name = "Detected Rewards", value = rewards, inline = false }
                            }
                        )
                    end
                end

                if Config.AutoReplay then
                    resetSmartPlacementTracking()
                    cachedMapWaypoints = nil
                    liveEnemyTrail = {}
                    trackedEnemyModel = nil
                    PlaybackStepIndex = 1
                    PlaybackStartTime = 0
                    MatchStartTime = os.clock()
                    updateMacroStepsPreview()
                    clickGuiButton(obj)
                    task.wait(3)
                else
                    updateInGameStatus("Match Ended — Auto-Replay OFF")
                end
                break
            end
        end
    end
end

local function runAutoLobbyLoop()
    while isInstanceAlive() do
        if not Config.Paused and not solvingCaptcha then
            local inLobby = isInLobby()
            local mode = Config.ActiveFarmMode

            if not inLobby then
                macroEquipDoneThisLobby = false
                updateLobbyStatus("In Defense Stage")
            else
                if Config.EquipMacroUnits and not macroEquipDoneThisLobby then
                    macroEquipDoneThisLobby = true
                    task.spawn(equipMacroUnitsInLobby)
                end

                if mode == "Summer Event" then
                    executeSummerEventStep(false)
                    task.wait(2.0)
                elseif mode == "Misty Village" then
                    if isPortalPromptVisible() then
                        executePortalQueueMode("Misty Village", Config.QueueMode)
                        task.wait(2.5)
                    elseif teleportToKeywordPortal("misty", "Misty Village") then
                        task.wait(0.85)
                        executePortalQueueMode("Misty Village", Config.QueueMode)
                        task.wait(2.5)
                    end
                elseif mode == "Infinity Mansion" then
                    if isPortalPromptVisible() then
                        executePortalQueueMode("Infinity Mansion", Config.QueueMode)
                        task.wait(2.5)
                    elseif teleportToKeywordPortal("mansion", "Infinity Mansion") then
                        task.wait(0.85)
                        executePortalQueueMode("Infinity Mansion", Config.QueueMode)
                        task.wait(2.5)
                    end
                elseif mode == "Inventory Portal" then
                    openAndStartInventoryPortal()
                    task.wait(4.0)
                elseif mode == "Standard Lobby" then
                    local pod = findTargetPod(Config.TargetZone)
                    if pod then
                        updateLobbyStatus("Standard Lobby — Joining " .. Config.TargetZone)
                        teleportToPart(pod)
                        task.wait(0.8)
                        if isInstanceAlive() and isInLobby() then
                            selectStageAndStart()
                        end
                        task.wait(5.0)
                    end
                else
                    updateLobbyStatus("Stage Only Mode — Waiting in Lobby")
                end
            end
        elseif Config.Paused then
            updateLobbyStatus("PAUSED")
        end
        task.wait(1.0)
    end
end

local function runMatchLoop()
    while isInstanceAlive() do
        local inMatchNow = isInActiveMatch()

        if inMatchNow and not wasInMatchLastTick then
            resetSmartPlacementTracking()
            cachedMapWaypoints = nil
            liveEnemyTrail = {}
            trackedEnemyModel = nil
            PlaybackStepIndex = 1
            PlaybackStartTime = 0
            MatchStartTime = os.clock()
            updateMacroStepsPreview()
        end
        wasInMatchLastTick = inMatchNow

        if inMatchNow then
            sampleLiveEnemyPath()
            applyMacroMapsForCurrentStage()
        else
            destroyPathMarker()
        end

        if not Config.Paused and not Config.RecordMacroEnabled and inMatchNow and not solvingCaptcha then
            if Config.PlayMacroEnabled and #RecordedActions > 0 then
                runMacroPlaybackEngine()
            else
                runSmartPathPlacement()
            end
            checkReplayScreen()
        elseif Config.RecordMacroEnabled and inMatchNow then
            updateMacroRunUI("• recording")
            updateInGameStatus(string.format("Recording Macro (%d steps)...", #RecordedActions))
        elseif Config.Paused then
            destroyPathMarker()
            updateInGameStatus("PAUSED")
        end
        task.wait(Config.MacroLoopDelay)
    end
end

local function runMatchPromptsLoop()
    while isInstanceAlive() do
        if not Config.Paused and not solvingCaptcha and isInActiveMatch() then
            if Config.AutoVoteStart then
                handleAutoVoteStart()
            end
            if Config.AutoSummerCards then
                handleSummerWaveCards()
            end
        end
        task.wait(0.3)
    end
end

-- ============================================================================
-- 10. RAYFIELD UI INITIALIZATION
-- ============================================================================
loadMapAssignmentsFromDisk()

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
if not isInstanceAlive() then return end

local Window = Rayfield:CreateWindow({
    Name = "Anime Adventures | Unified Hub",
    LoadingTitle = "Anime Adventures Hub",
    LoadingSubtitle = "Loading Macro & Automation Suite...",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = ROOT_FOLDER,
        FileName = "MainConfig"
    },
    KeySystem = false
})
RayfieldInstance = Rayfield

for _, container in ipairs({ CoreGui, PlayerGui }) do
    pcall(function()
        for _, gui in ipairs(container:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name:lower():find("rayfield") then
                RayfieldScreenGui = gui
                break
            end
        end
    end)
    if RayfieldScreenGui then break end
end

local resizingRayfieldMain = false
local function applyRayfieldWindowScale()
    if not RayfieldScreenGui then return end
    local mainFrame = RayfieldScreenGui:FindFirstChild("Main")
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
            resizingRayfieldMain = true
            mainFrame.Size = UDim2.new(0, targetW, 0, targetH)
            if mainFrame.AnchorPoint.X == 0.5 and mainFrame.AnchorPoint.Y == 0.5 then
                mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
            end
            task.defer(function()
                resizingRayfieldMain = false
            end)
        end
    end
end

if RayfieldScreenGui then
    local mainFrame = RayfieldScreenGui:FindFirstChild("Main")
    if mainFrame and mainFrame:IsA("Frame") then
        trackConnection(mainFrame:GetPropertyChangedSignal("Size"):Connect(function()
            if resizingRayfieldMain then return end
            task.defer(applyRayfieldWindowScale)
        end))
    end
    local cam = workspace.CurrentCamera
    if cam then
        trackConnection(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            applyRayfieldWindowScale()
        end))
    end
    task.defer(applyRayfieldWindowScale)
    task.delay(0.4, applyRayfieldWindowScale)
end

-- ============================================================================
-- TAB 1: HOME (STATUS, STATS & QUICK ACTIONS — NO ANNOUNCEMENTS)
-- ============================================================================
local HomeTab = Window:CreateTab("Home", 4483362458)

HomeTab:CreateSection("Status")
local HomeStatusTopLabel = HomeTab:CreateLabel("Session: 0m 00s  |  Features On: 6 / 8  |  State: Running")
local HomeStatusPerfLabel = HomeTab:CreateLabel("FPS: 60  |  Ping: 0 ms  |  Players: 1 / 12")
LobbyStatusLabel = HomeTab:CreateLabel("Lobby Status: Initializing...")
InGameStatusLabel = HomeTab:CreateLabel("Match Status: Ready")

HomeTab:CreateSection("Stats")
local HomeStatsLabel = HomeTab:CreateLabel("Runs: 0  |  Wave: 0  |  Units Placed: 0  |  Macro Steps: 0")

HomeTab:CreateSection("Quick Actions")

HomeTab:CreateToggle({
    Name = "Pause All Automation",
    CurrentValue = false,
    Callback = function(Value)
        Config.Paused = Value
        if not Value and isInLobby() and Config.ActiveFarmMode == "Summer Event" then
            task.spawn(executeSummerEventStep, true)
        end
    end
})

HomeTab:CreateButton({
    Name = "Load Last Config",
    Callback = function()
        pcall(function()
            Rayfield:LoadConfiguration()
        end)
        loadMapAssignmentsFromDisk()
        refreshAllMacroDropdowns(Config.SelectedMacroName)
        updateOtherMapsAssignedUI()
        activePathPercent = Config.PathPercent
        updateInGameStatus("Loaded saved configuration")
    end
})

HomeTab:CreateButton({
    Name = "Unlock / Re-Place Units Now",
    Callback = function()
        allUnitsPlacedLocked = false
        slotCappedInGame = {}
        slotConsecutiveFailsAfterPlace = {}
        rejectedPocketCoords = {}
        updateInGameStatus("Placement unlocked — re-checking slots")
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
        updateLobbyStatus("Searching for an open server...")
        if not serverHopPublic() then
            updateLobbyStatus("No open servers found — try again")
        end
    end
})

HomeTab:CreateButton({
    Name = "Copy Loader Script",
    Callback = function()
        if setclipboard then
            setclipboard(string.format('loadstring(game:HttpGet("%s?v=" .. tostring(os.time())))()', GITHUB_RAW_URL))
            updateInGameStatus("Copied loader script to clipboard")
        end
    end
})

-- ============================================================================
-- TAB 2: MACRO — RECORD / PLAY (FILES, RUN, STEPS, SHARE)
-- ============================================================================
local MacroTab = Window:CreateTab("Macro: Record / Play", 4483362458)

MacroTab:CreateSection("Files")

MacroDropdownMain = MacroTab:CreateDropdown({
    Name = "Macro",
    Options = getMacroDropdownOptions(false),
    CurrentOption = { Config.SelectedMacroName },
    MultipleOptions = false,
    Callback = function(Options)
        local picked = Options[1]
        Config.SelectedMacroName = picked
        if picked and picked ~= "--" then
            Config.MacroNameInput = picked
            loadMacroFromFile(picked)
        else
            RecordedActions = {}
            PlaybackStepIndex = 1
            updateMacroStepsPreview()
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
        local targetName = sanitizeMacroName(Config.MacroNameInput)
        if targetName == "" then
            targetName = "macro_" .. tostring(#getSavedMacroFiles() + 1)
            Config.MacroNameInput = targetName
        end
        local ok, savedName = saveMacroToFile(targetName, RecordedActions)
        if ok then
            Config.SelectedMacroName = savedName
            refreshAllMacroDropdowns(savedName)
            updateMacroStepsPreview()
            updateInGameStatus("Created & saved macro '" .. savedName .. "'")
        end
    end
})

MacroTab:CreateButton({
    Name = "Delete",
    Callback = function()
        local toDelete = (Config.SelectedMacroName ~= "--" and Config.SelectedMacroName) or Config.MacroNameInput
        if deleteMacroFile(toDelete) then
            updateInGameStatus("Deleted macro '" .. tostring(toDelete) .. "'")
        end
    end
})

MacroTab:CreateButton({
    Name = "Refresh List",
    Callback = function()
        refreshAllMacroDropdowns(Config.SelectedMacroName)
        updateMacroStepsPreview()
        updateInGameStatus("Refreshed macro list")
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
            RecordedActions = {}
            PlaybackStepIndex = 1
            recordStartTime = os.clock()
            updateMacroStepsPreview()
            updateMacroRunUI("• recording")
            updateInGameStatus("Recording macro actions...")
        else
            updateMacroRunUI("• idle")
            updateMacroStepsPreview()
            local autoName = sanitizeMacroName(Config.MacroNameInput)
            if autoName ~= "" and #RecordedActions > 0 then
                saveMacroToFile(autoName, RecordedActions)
                Config.SelectedMacroName = autoName
                refreshAllMacroDropdowns(autoName)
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
            PlaybackStepIndex = 1
            PlaybackStartTime = os.clock()
            updateMacroRunUI("• playing")
        else
            updateMacroRunUI("• idle")
        end
    end
})

MacroTab:CreateToggle({
    Name = "Equip Macro Units",
    CurrentValue = Config.EquipMacroUnits,
    Flag = "EquipMacroUnits",
    Callback = function(Value)
        Config.EquipMacroUnits = Value
        if Value and isInLobby() then
            task.spawn(equipMacroUnitsInLobby)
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

MacroStateLabel = MacroTab:CreateLabel("Macro: • idle")
MacroStepProgressLabel = MacroTab:CreateLabel("Step: 0 / 0")

MacroTab:CreateSection("Steps")
MacroStepsCountLabel = MacroTab:CreateLabel("Picked macro: --  (0 rows)")
MacroStepsListLabel = MacroTab:CreateLabel("#  |  Action  |  Unit  |  Info  |  Yen\nno steps")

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
        local ok, msg = importMacroFromTextOrUrl(Config.ImportMacroInput, Config.MacroNameInput)
        if ok then
            updateInGameStatus("Imported macro '" .. msg .. "' (" .. #RecordedActions .. " rows)")
        else
            updateInGameStatus("Import failed: " .. tostring(msg))
        end
    end
})

MacroTab:CreateButton({
    Name = "Copy Picked Macro",
    Callback = function()
        if setclipboard and #RecordedActions > 0 then
            setclipboard(HttpService:JSONEncode(RecordedActions))
            updateInGameStatus("Copied macro JSON to clipboard (" .. #RecordedActions .. " rows)")
        else
            updateInGameStatus("No macro steps to copy")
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
        if Value and isInActiveMatch() then
            lastAutoMappedStage = ""
            applyMacroMapsForCurrentStage()
        end
    end
})

local noneMacroOpts = getMacroDropdownOptions(true)

for _, mapName in ipairs(STORY_MAPS_LIST) do
    local capturedMap = mapName
    local initialChoice = MapAssignments.Story[capturedMap] or "None"
    StoryMapDropdowns[capturedMap] = MacroMapsTab:CreateDropdown({
        Name = capturedMap,
        Options = noneMacroOpts,
        CurrentOption = { initialChoice },
        MultipleOptions = false,
        Callback = function(Options)
            MapAssignments.Story[capturedMap] = Options[1]
            saveMapAssignmentsToDisk()
        end
    })
end

MacroMapsTab:CreateSection("Infinite Maps")

for _, mapName in ipairs(STORY_MAPS_LIST) do
    local capturedInfMap = mapName
    local initialInfChoice = MapAssignments.Infinite[capturedInfMap] or "None"
    InfiniteMapDropdowns[capturedInfMap] = MacroMapsTab:CreateDropdown({
        Name = capturedInfMap .. " (Infinite)",
        Options = noneMacroOpts,
        CurrentOption = { initialInfChoice },
        MultipleOptions = false,
        Callback = function(Options)
            MapAssignments.Infinite[capturedInfMap] = Options[1]
            saveMapAssignmentsToDisk()
        end
    })
end

MacroMapsTab:CreateSection("Other Maps")

local selectedOtherMap = "--"
local selectedOtherMacro = "None"

local otherMapOptions = { "--" }
for _, m in ipairs(OTHER_MAPS_LIST) do
    table.insert(otherMapOptions, m)
end

MacroMapsTab:CreateDropdown({
    Name = "Map",
    Options = otherMapOptions,
    CurrentOption = { "--" },
    MultipleOptions = false,
    Callback = function(Options)
        selectedOtherMap = Options[1]
    end
})

OtherMapMacroDropdown = MacroMapsTab:CreateDropdown({
    Name = "Macro",
    Options = noneMacroOpts,
    CurrentOption = { "None" },
    MultipleOptions = false,
    Callback = function(Options)
        selectedOtherMacro = Options[1]
    end
})

MacroMapsTab:CreateButton({
    Name = "Assign",
    Callback = function()
        if selectedOtherMap ~= "--" then
            if selectedOtherMacro == "None" or selectedOtherMacro == "--" then
                MapAssignments.Other[selectedOtherMap] = nil
            else
                MapAssignments.Other[selectedOtherMap] = selectedOtherMacro
            end
            saveMapAssignmentsToDisk()
            updateOtherMapsAssignedUI()
        end
    end
})

OtherMapsAssignedLabel = MacroMapsTab:CreateLabel("Assigned: no maps assigned  (0 rows)")
updateOtherMapsAssignedUI()

-- ============================================================================
-- TAB 4: AUTO PLAY & SMART PATH
-- ============================================================================
local AutoPlayTab = Window:CreateTab("Auto Play", 4483362458)

AutoPlayTab:CreateSection("Automation Toggles")

AutoPlaceToggleAuto = AutoPlayTab:CreateToggle({
    Name = "Auto-Place Units (Smart Path)",
    CurrentValue = Config.AutoPlace,
    Callback = function(Value)
        setAutoPlaceEnabled(Value, "auto")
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

AutoPlaceToggleUnits = AutoPlayTab:CreateToggle({
    Name = "Smart Path Active",
    CurrentValue = Config.AutoPlace,
    Callback = function(Value)
        setAutoPlaceEnabled(Value, "units")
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
            slotCappedInGame[capturedSlot] = false
            slotConsecutiveFailsAfterPlace[capturedSlot] = 0
            allUnitsPlacedLocked = false
        end
    })
end

AutoPlayTab:CreateSection("Path Distance & Marker Settings")

AutoPlayTab:CreateSlider({
    Name = "Path Placement Distance (%)",
    Range = { 0, 100 },
    Increment = 1,
    Suffix = "%",
    CurrentValue = Config.PathPercent,
    Callback = function(Value)
        local cleanPct = math.clamp(math.floor((tonumber(Value) or 20) + 0.5), 0, 100)
        Config.PathPercent = cleanPct
        activePathPercent = cleanPct
        crowdedStepAttempts = 0
        rejectedPocketCoords = {}
        if not Config.Paused and cachedMapWaypoints then
            local pt = getExactPointAtPathPercent(cachedMapWaypoints, activePathPercent)
            if pt then updateSmartPathMarker(pt) end
        end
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
            updateSmartPathMarker(LastMarkerPosition)
        else
            destroyPathMarker()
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
        updateSmartPathMarker(LastMarkerPosition)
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
        if isInLobby() and not Config.Paused and Config.ActiveFarmMode == "Summer Event" then
            task.spawn(executeSummerEventStep, true)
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
        if not Value and RayfieldScreenGui then
            local mainFrame = RayfieldScreenGui:FindFirstChild("Main")
            if mainFrame and mainFrame:IsA("Frame") and mainFrame.Size.Y.Offset >= 220 then
                resizingRayfieldMain = true
                mainFrame.Size = UDim2.new(0, 475, 0, 260)
                task.defer(function() resizingRayfieldMain = false end)
            end
        else
            applyRayfieldWindowScale()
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
        applyRayfieldWindowScale()
    end
})

SystemTab:CreateSection("Discord Webhook")
WebhookStatusLabel = SystemTab:CreateLabel("Webhook Status: Idle")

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
        sendDiscordWebhook(
            "Anime Adventures — Test Alert",
            "Discord Webhook connected.",
            5793266,
            {
                { name = "Active AFK Mode", value = Config.ActiveFarmMode, inline = true }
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
        if Value then registerTeleportAutoReload() end
    end
})

SystemTab:CreateButton({
    Name = "Restart from GitHub",
    Callback = function()
        killAndUnloadScript()
        task.wait(0.2)
        loadstring(game:HttpGet(GITHUB_RAW_URL .. "?v=" .. tostring(os.time())))()
    end
})

SystemTab:CreateToggle({
    Name = "Kill / Unload Script",
    CurrentValue = false,
    Callback = function(Value)
        if Value then
            killAndUnloadScript()
        end
    end
})

SystemTab:CreateToggle({
    Name = "Force Hard Client Crash",
    CurrentValue = false,
    Callback = function(Value)
        if Value then
            forceHardClientCrash()
        end
    end
})

-- ============================================================================
-- LIVE HOME DASHBOARD UPDATER (STATUS & STATS)
-- ============================================================================
local function countActiveFeatures()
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

local function getServerPingMs()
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
    while isInstanceAlive() do
        local elapsed = math.floor(os.clock() - SessionStartTime)
        local mins = math.floor(elapsed / 60)
        local secs = elapsed % 60
        local activeCount, totalCount = countActiveFeatures()
        local stateText = Config.Paused and "Paused" or (isInLobby() and "In Lobby" or "In Stage")
        local pingMs = getServerPingMs()
        local playerCount = #Players:GetPlayers()
        local maxPlayers = Players.MaxPlayers or 12
        local waveNum = isInActiveMatch() and getCurrentWave() or 0
        local unitsPlaced = isInActiveMatch() and countMyPlacedUnits() or 0

        pcall(function()
            HomeStatusTopLabel:Set(string.format(
                "Session: %dm %02ds  |  Features On: %d / %d  |  State: %s",
                mins, secs, activeCount, totalCount, stateText
            ))
            HomeStatusPerfLabel:Set(string.format(
                "FPS: %d  |  Ping: %d ms  |  Players: %d / %d",
                CurrentFPS, pingMs, playerCount, maxPlayers
            ))
            HomeStatsLabel:Set(string.format(
                "Runs: %d  |  Wave: %d  |  Units Placed: %d  |  Macro Steps: %d",
                TotalRunsCompleted, waveNum, unitsPlaced, #RecordedActions
            ))
        end)

        task.wait(1.0)
    end
end)

-- ============================================================================
-- 11. START ALL FULL-AUTO WORKERS IMMEDIATELY
-- ============================================================================
registerTeleportAutoReload()
task.spawn(initCaptchaWatcher)
task.spawn(initMacroRecorderHook)
task.spawn(runAutoLobbyLoop)
task.spawn(runMatchLoop)
task.spawn(runMatchPromptsLoop)

Rayfield:LoadConfiguration()
applyRayfieldWindowScale()
Config.Paused = false
Config.RecordMacroEnabled = false
setAutoPlaceEnabled(true)
activePathPercent = Config.PathPercent
refreshAllMacroDropdowns(Config.SelectedMacroName)
if Config.SelectedMacroName and Config.SelectedMacroName ~= "--" then
    loadMacroFromFile(Config.SelectedMacroName)
end
updateOtherMapsAssignedUI()

task.delay(0.8, function()
    if isInstanceAlive() and not Config.Paused and Config.ActiveFarmMode == "Summer Event" and isInLobby() then
        executeSummerEventStep(true)
    end
end)
