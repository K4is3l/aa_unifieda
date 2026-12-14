-- ============================================================================
-- ANIME ADVENTURES: UNIFIED RAYFIELD HUB (v1.5)
-- Modules: Lobby Auto-TP, Summer Event (Summer Hunt Portal + Card Picker),
--          Smart Path-Percentage + Elevated Cliff Detection, Macro Recorder & JSON,
--          Numeric Auto-Captcha, Discord Webhook, Anti-AFK
-- ============================================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local LOBBY_PLACE_ID = 8304191830
local MACRO_FOLDER = "AA_Unified_Hub/Macros"

-- ============================================================================
-- STATE & CONFIGURATION (Persisted via Rayfield ConfigurationSaving)
-- ============================================================================
local Config = {
    -- Lobby & Matchmaking
    LobbyEnabled = false,
    TargetZone = "Story",               -- "Story", "Infinite", "Raid", "Challenge"
    WorldName = "namek",
    ActNumber = "1",
    Difficulty = "Normal",              -- "Normal", "Hard"
    AutoFindTeam = true,
    MinTeamPlayers = 1,
    MaxTeamPlayers = 4,

    -- Summer Event (Update 21: Summer Hunt)
    SummerEnabled = false,
    SummerJoinMode = "Find Match",      -- "Find Match" (Matchmaking) or "Play Here" (Solo/Local Portal)
    AutoSummerCards = true,             -- Auto-vote on Summer Hunt wave cards & weather shifts
    SummerCardStrategy = "Highest SummerPearls %", -- "Highest SummerPearls %", "Safest / Buffs Only", "Avoid Tsunami"

    -- In-Game Macro & Smart Path Auto-Place
    MacroEnabled = false,
    MacroMode = "Auto (JSON -> Path)",  -- "Auto (JSON -> Path)", "Recorded JSON", "Smart Path %"
    SelectedMacroName = "default_macro",
    PathPercent = 50,                   -- 0% = Enemy Spawn, 50% = Mid-Path, 100% = Base
    PathSideOffset = 4.5,               -- Studs offset beside track for ground units
    SmartCliffSearch = true,            -- Auto-detect elevated cliffs for Hill/Air units
    CliffSearchRadius = 28,             -- Max stud radius around path % point to search for cliffs
    MaxUnitsPerSlot = 3,                -- Max copies placed per equipped unit slot in Smart Path mode
    AutoPlace = true,
    AutoUpgrade = true,
    AutoReplay = true,
    MaxUpgradeWave = 15,
    MacroLoopDelay = 1.0,

    -- Security & Captcha
    AutoCaptcha = true,
    CaptchaDelay = 0.5,
    AntiAFK = true,

    -- Discord Webhook
    WebhookEnabled = false,
    WebhookURL = "",
    NotifyMatchEnd = true,
    NotifyCaptcha = true,
    PingUserID = ""
}

-- ============================================================================
-- 1. ANTI-AFK PROTECTION
-- ============================================================================
LocalPlayer.Idled:Connect(function()
    if Config.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end)

-- ============================================================================
-- 2. DISCORD WEBHOOK DISPATCHER
-- ============================================================================
local WebhookStatusLabel = nil

local function updateWebhookStatus(text)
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

local function sendDiscordWebhook(title, description, colorDecimal, fields, pingContent)
    if not Config.WebhookEnabled then return false end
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
            Headers = {
                ["Content-Type"] = "application/json"
            },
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

-- ============================================================================
-- 3. INPUT & GUI INTERACTION HELPERS
-- ============================================================================
local function clickGuiButton(btn)
    if not btn or not btn:IsA("GuiButton") then return end
    if firesignal then
        pcall(function()
            firesignal(btn.MouseButton1Click)
            firesignal(btn.Activated)
        end)
    end
    local pos = btn.AbsolutePosition + (btn.AbsoluteSize / 2)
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
-- 4. NUMERIC AUTO-CAPTCHA SOLVER
-- ============================================================================
local solvingCaptcha = false
local CaptchaStatusLabel = nil

local function updateCaptchaStatus(text)
    if CaptchaStatusLabel then
        pcall(function()
            CaptchaStatusLabel:Set("Captcha Status: " .. text)
        end)
    end
end

local function solveNumericCaptcha(modal)
    if not Config.AutoCaptcha or solvingCaptcha then return end
    solvingCaptcha = true
    updateCaptchaStatus("Detected — Solving...")

    task.wait(Config.CaptchaDelay)

    local fullCode = nil
    local singleDigits = {}
    local inputBox = nil
    local submitBtn = nil

    for _, obj in ipairs(modal:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible then
            local clean = obj.Text:gsub("%s+", "")
            if clean:match("^%d%d%d%d+$") then
                fullCode = clean
            elseif clean:match("^%d$") then
                table.insert(singleDigits, obj)
            end
        elseif obj:IsA("TextBox") and obj.Visible then
            inputBox = obj
        elseif obj:IsA("TextButton") and obj.Visible then
            if obj.Text:lower():find("submit") then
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

    if fullCode and inputBox and submitBtn then
        typeDigits(inputBox, fullCode)
        task.wait(0.25)
        clickGuiButton(submitBtn)
        updateCaptchaStatus("Solved (" .. fullCode .. ")")

        if Config.NotifyCaptcha then
            task.spawn(sendDiscordWebhook,
                "Matchmaking Captcha Solved",
                "The numeric matchmaking captcha was automatically detected and submitted.",
                3066993,
                {
                    { name = "Detected Code", value = "`" .. fullCode .. "`", inline = true },
                    { name = "Solve Delay", value = tostring(Config.CaptchaDelay) .. "s", inline = true }
                }
            )
        end
    else
        updateCaptchaStatus("Failed to parse UI")
        if Config.NotifyCaptcha then
            local mention = (Config.PingUserID ~= "") and ("<@" .. Config.PingUserID:gsub("%D", "") .. ">") or nil
            task.spawn(sendDiscordWebhook,
                "Captcha Parse Failed",
                "A matchmaking captcha appeared, but the digits or input box could not be read automatically.",
                15158332,
                {
                    { name = "Action Required", value = "Manual input may be needed in-game.", inline = false }
                },
                mention
            )
        end
    end

    task.wait(1)
    solvingCaptcha = false
end

local function initCaptchaWatcher()
    local function inspectElement(obj)
        if obj:IsA("TextLabel") and obj.Text:lower():find("enter this text to enter matchmaking") then
            local modal = obj:FindFirstAncestorWhichIsA("Frame") or obj.Parent
            if modal then
                task.spawn(solveNumericCaptcha, modal)
            end
        end
    end

    PlayerGui.DescendantAdded:Connect(inspectElement)

    for _, existing in ipairs(PlayerGui:GetDescendants()) do
        if existing:IsA("TextLabel") and existing.Text:lower():find("enter this text to enter matchmaking") then
            local modal = existing:FindFirstAncestorWhichIsA("Frame") or existing.Parent
            if modal and modal:IsA("GuiObject") then
                modal:GetPropertyChangedSignal("Visible"):Connect(function()
                    if modal.Visible then
                        task.spawn(solveNumericCaptcha, modal)
                    end
                end)
            end
        end
    end
end

-- ============================================================================
-- 5. LOBBY: AUTO-TP TO AREA & AUTO-FIND TEAM
-- ============================================================================
local function getEndpoints()
    local endpoints = ReplicatedStorage:FindFirstChild("endpoints")
    if not endpoints then return nil end
    return endpoints:FindFirstChild("client_to_server")
end

local function findTargetPod(zoneKeyword)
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

local function teleportToPart(targetPart)
    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local hrp = character:WaitForChild("HumanoidRootPart")
    hrp.CFrame = targetPart.CFrame + Vector3.new(0, 3, 0)
end

local function selectStageAndStart()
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

    if startRemote and startRemote:IsA("RemoteFunction") then
        pcall(function()
            startRemote:InvokeServer()
        end)
    end
end

local function runLobbyLoop()
    while true do
        if Config.LobbyEnabled and not Config.SummerEnabled and game.PlaceId == LOBBY_PLACE_ID and not solvingCaptcha then
            local pod = findTargetPod(Config.TargetZone)
            if pod then
                teleportToPart(pod)
                task.wait(0.8)
                selectStageAndStart()
                task.wait(5)
            end
        end
        task.wait(2)
    end
end

-- ============================================================================
-- 5B. SUMMER EVENT (UPDATE 21: SUMMER HUNT PORTAL TP, MATCHMAKING & CARD PICKER)
-- ============================================================================
local SummerStatusLabel = nil

local function updateSummerStatus(text)
    if SummerStatusLabel then
        pcall(function()
            SummerStatusLabel:Set("Summer Status: " .. text)
        end)
    end
end

-- Locates the Summer Event / Summer Hunt portal pad in the lobby or event ship
local function findSummerEventPortal()
    local searchRoots = {
        workspace:FindFirstChild("_LOBBIES"),
        workspace:FindFirstChild("Lobbies"),
        workspace:FindFirstChild("Event"),
        workspace:FindFirstChild("Summer"),
        workspace
    }

    local fallbackPad = nil

    for _, root in ipairs(searchRoots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                local lowerName = obj.Name:lower()

                -- Check object names for summer portal/pad identifiers
                if lowerName:find("summer") and (lowerName:find("portal") or lowerName:find("hunt") or lowerName:find("pad") or lowerName:find("lobby") or lowerName:find("entrance")) then
                    if obj:IsA("BasePart") then
                        return obj
                    elseif obj:IsA("Model") then
                        local pad = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
                        if pad then return pad end
                    end
                end

                -- Check SurfaceGui / BillboardGui signs ("Summer Event", "Summer Hunt")
                if obj:IsA("TextLabel") and obj.Text ~= "" then
                    local txt = obj.Text:lower()
                    if txt:find("summer event") or txt:find("summer hunt") then
                        local container = obj:FindFirstAncestorWhichIsA("Model") or obj:FindFirstAncestorWhichIsA("BasePart")
                        if container then
                            if container:IsA("BasePart") then
                                fallbackPad = container
                            else
                                local pad = container.PrimaryPart or container:FindFirstChildWhichIsA("BasePart", true)
                                if pad then fallbackPad = pad end
                            end
                        end
                    end
                end
            end
        end
    end

    return fallbackPad
end

-- Clicks either "Find Match" or "Play Here" on the Summer Event portal prompt
local function handleSummerPortalPrompt()
    local targetButtonText = Config.SummerJoinMode:lower() -- "find match" or "play here"
    local clicked = false

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextButton") and obj.Visible then
            local btnTxt = obj.Text:lower()
            if btnTxt:find(targetButtonText) then
                clickGuiButton(obj)
                clicked = true
                updateSummerStatus("Clicked '" .. Config.SummerJoinMode .. "'")
                break
            end
        end
    end

    -- Fallback: check if a RemoteEvent/RemoteFunction handles Summer Hunt matchmaking directly
    if not clicked then
        local c2s = getEndpoints()
        if c2s then
            for _, remote in ipairs(c2s:GetChildren()) do
                local rName = remote.Name:lower()
                if rName:find("summer") or rName:find("event") or rName:find("matchmaking") then
                    pcall(function()
                        if remote:IsA("RemoteFunction") then
                            remote:InvokeServer("summer_hunt", Config.SummerJoinMode == "Find Match")
                        elseif remote:IsA("RemoteEvent") then
                            remote:FireServer("summer_hunt", Config.SummerJoinMode == "Find Match")
                        end
                    end)
                end
            end
        end
    end

    return clicked
end

-- Auto-selects Summer Hunt wave cards and weather shifts mid-run
local function handleSummerWaveCards()
    if not Config.AutoSummerCards then return end

    local cardButtons = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and obj.Visible then
            local combinedText = obj.Text:lower()
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and child.Visible then
                    combinedText = combinedText .. " " .. child.Text:lower()
                end
            end

            -- Detect Summer Hunt card / weather voting UI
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

                table.insert(cardButtons, { btn = obj, score = score, label = combinedText:sub(1, 35) })
            end
        end
    end

    if #cardButtons >= 2 then
        table.sort(cardButtons, function(a, b) return a.score > b.score end)
        clickGuiButton(cardButtons[1].btn)
        updateSummerStatus("Picked Card (" .. Config.SummerCardStrategy .. ")")
        task.wait(1.5)
    end
end

local function teleportToSummerPortalOnce()
    local portal = findSummerEventPortal()
    if portal then
        teleportToPart(portal)
        -- Trigger ProximityPrompt if the portal uses one
        for _, desc in ipairs(portal.Parent:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and fireproximityprompt then
                pcall(fireproximityprompt, desc)
            end
        end
        updateSummerStatus("Teleported to Summer Portal")
        return true
    else
        updateSummerStatus("Summer Portal not found in workspace")
        return false
    end
end

local function runSummerEventLoop()
    while true do
        if Config.SummerEnabled and not solvingCaptcha then
            if game.PlaceId == LOBBY_PLACE_ID then
                local found = teleportToSummerPortalOnce()
                if found then
                    task.wait(1.0)
                    handleSummerPortalPrompt()
                    task.wait(4.0)
                end
            else
                handleSummerWaveCards()
            end
        end
        task.wait(1.5)
    end
end

-- ============================================================================
-- 6. MACRO RECORDER, JSON STORAGE & SMART PATH + ELEVATED CLIFF AUTO-PLACE
-- ============================================================================
local isRecording = false
local recordStartTime = 0
local RecordedActions = {}
local PlaybackStepIndex = 1
local PlaybackStartTime = 0
local MatchStartTime = os.clock()
local TotalRunsCompleted = 0
local smartPlacedCounts = {}
local MacroStatusLabel = nil

local function updateMacroStatus(text)
    if MacroStatusLabel then
        pcall(function()
            MacroStatusLabel:Set("Macro Status: " .. text)
        end)
    end
end

local function ensureMacroFolder()
    if makefolder and isfolder then
        if not isfolder("AA_Unified_Hub") then
            makefolder("AA_Unified_Hub")
        end
        if not isfolder(MACRO_FOLDER) then
            makefolder(MACRO_FOLDER)
        end
    end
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

local function getSavedMacroFiles()
    ensureMacroFolder()
    local names = {}
    if listfiles then
        for _, path in ipairs(listfiles(MACRO_FOLDER)) do
            local fileName = path:match("([^/\\]+)%.json$")
            if fileName then
                table.insert(names, fileName)
            end
        end
    end
    if #names == 0 then
        table.insert(names, "default_macro")
    end
    return names
end

local function saveMacroToJSON(macroName)
    if not writefile then
        updateMacroStatus("Executor lacks writefile support")
        return false
    end
    ensureMacroFolder()
    local cleanName = macroName:gsub("[^%w_%-]", "")
    if cleanName == "" then cleanName = "default_macro" end

    local payload = HttpService:JSONEncode(RecordedActions)
    writefile(MACRO_FOLDER .. "/" .. cleanName .. ".json", payload)
    updateMacroStatus("Saved '" .. cleanName .. "' (" .. #RecordedActions .. " steps)")
    return true
end

local function loadMacroFromJSON(macroName)
    if not readfile or not isfile then
        updateMacroStatus("Executor lacks readfile support")
        return false
    end
    local cleanName = macroName:gsub("[^%w_%-]", "")
    local filePath = MACRO_FOLDER .. "/" .. cleanName .. ".json"
    if not isfile(filePath) then
        RecordedActions = {}
        updateMacroStatus("No JSON found — Ready for Smart Path %")
        return false
    end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(filePath))
    end)

    if ok and type(decoded) == "table" then
        RecordedActions = decoded
        PlaybackStepIndex = 1
        updateMacroStatus("Loaded '" .. cleanName .. "' (" .. #RecordedActions .. " steps)")
        return true
    else
        RecordedActions = {}
        updateMacroStatus("Corrupt JSON in " .. cleanName)
        return false
    end
end

local function initMacroRecorderHook()
    if not hookmetamethod or not getnamecallmethod then return end

    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local method = getnamecallmethod()
        local args = { ... }

        if isRecording and not checkcaller() and (method == "InvokeServer" or method == "FireServer") then
            local remoteName = tostring(self.Name):lower()
            local elapsed = math.floor((os.clock() - recordStartTime) * 100) / 100

            if remoteName == "spawn_unit" or remoteName == "request_spawn_unit" then
                local unitUUID = tostring(args[1])
                local cf = typeof(args[2]) == "CFrame" and args[2] or CFrame.new()
                table.insert(RecordedActions, {
                    Action = "Place",
                    Time = elapsed,
                    UnitUUID = unitUUID,
                    CFrame = serializeCFrame(cf)
                })
                task.spawn(updateMacroStatus, "Recording... (" .. #RecordedActions .. " actions)")

            elseif remoteName == "upgrade_unit_ingame" or remoteName == "upgrade_unit" then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local pivot = targetModel:GetPivot()
                    table.insert(RecordedActions, {
                        Action = "Upgrade",
                        Time = elapsed,
                        Position = { pivot.X, pivot.Y, pivot.Z }
                    })
                    task.spawn(updateMacroStatus, "Recording... (" .. #RecordedActions .. " actions)")
                end

            elseif remoteName == "sell_unit_ingame" or remoteName == "sell_unit" then
                local targetModel = args[1]
                if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
                    local pivot = targetModel:GetPivot()
                    table.insert(RecordedActions, {
                        Action = "Sell",
                        Time = elapsed,
                        Position = { pivot.X, pivot.Y, pivot.Z }
                    })
                    task.spawn(updateMacroStatus, "Recording... (" .. #RecordedActions .. " actions)")
                end
            end
        end

        return oldNamecall(self, ...)
    end))
end

-- ============================================================================
-- SMART PATH-PERCENTAGE + ELEVATED CLIFF/HILL SURFACE CALCULATOR
-- ============================================================================
local function getMapPathWaypoints()
    local mapContainer = workspace:FindFirstChild("_MAP") or workspace:FindFirstChild("Map") or workspace
    local pathCandidates = {}

    for _, obj in ipairs(mapContainer:GetDescendants()) do
        if obj:IsA("Folder") or obj:IsA("Model") then
            local n = obj.Name:lower()
            if n == "path" or n == "paths" or n == "waypoints" or n == "nodes" or n:find("path_") then
                local pts = {}
                for _, child in ipairs(obj:GetDescendants()) do
                    if child:IsA("BasePart") then
                        local num = tonumber(child.Name:match("%d+"))
                        if num then
                            table.insert(pts, { index = num, part = child })
                        end
                    end
                end
                if #pts >= 2 then
                    table.sort(pts, function(a, b) return a.index < b.index end)
                    local ordered = {}
                    for _, item in ipairs(pts) do
                        table.insert(ordered, item.part.Position)
                    end
                    table.insert(pathCandidates, ordered)
                end
            end
        end
    end

    if #pathCandidates == 0 then
        local directPts = {}
        for _, obj in ipairs(mapContainer:GetDescendants()) do
            if obj:IsA("BasePart") and (obj.Name:match("^%d+$") or obj.Name:lower():match("^node%d+$") or obj.Name:lower():match("^wp%d+$")) then
                local num = tonumber(obj.Name:match("%d+"))
                if num then
                    table.insert(directPts, { index = num, part = obj })
                end
            end
        end
        if #directPts >= 2 then
            table.sort(directPts, function(a, b) return a.index < b.index end)
            local ordered = {}
            for _, item in ipairs(directPts) do
                table.insert(ordered, item.part.Position)
            end
            table.insert(pathCandidates, ordered)
        end
    end

    table.sort(pathCandidates, function(a, b) return #a > #b end)
    return pathCandidates[1]
end

local function buildPlacementRaycastParams()
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local excludeList = {}
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if unitsFolder then
        table.insert(excludeList, unitsFolder)
    end
    if LocalPlayer.Character then
        table.insert(excludeList, LocalPlayer.Character)
    end
    rayParams.FilterDescendantsInstances = excludeList
    return rayParams
end

local function isPositionOccupiedByUnit(pos, minSpacing)
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if not unitsFolder then return false end
    local spacing = minSpacing or 2.4
    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        if (unitModel:GetPivot().Position - pos).Magnitude < spacing then
            return true
        end
    end
    return false
end

local function findElevatedCliffPosition(centerPos, forwardDir, searchRadius, copyIndex)
    local rayParams = buildPlacementRaycastParams()
    local baseRay = workspace:Raycast(centerPos + Vector3.new(0, 10, 0), Vector3.new(0, -25, 0), rayParams)
    local roadY = baseRay and baseRay.Position.Y or centerPos.Y

    local validCliffSpots = {}
    local minCliffHeight = 3.5
    local maxCliffHeight = 32

    for radius = 4, searchRadius, 4 do
        local angleStep = math.max(15, math.floor(360 / (radius * 1.5)))
        for angleDeg = 0, 345, angleStep do
            local rad = math.rad(angleDeg)
            local sampleXZ = centerPos + Vector3.new(math.cos(rad) * radius, 0, math.sin(rad) * radius)
            local rayOrigin = Vector3.new(sampleXZ.X, roadY + maxCliffHeight, sampleXZ.Z)
            local hit = workspace:Raycast(rayOrigin, Vector3.new(0, -(maxCliffHeight + 10), 0), rayParams)

            if hit and hit.Instance and hit.Instance.CanCollide then
                local heightDiff = hit.Position.Y - roadY
                local isFlatTop = hit.Normal.Y >= 0.90
                local partName = hit.Instance.Name:lower()
                local isExplicitHill = partName:find("hill") or partName:find("cliff") or partName:find("high")

                if isFlatTop and (heightDiff >= minCliffHeight or isExplicitHill) and heightDiff <= maxCliffHeight then
                    if not isPositionOccupiedByUnit(hit.Position, 2.5) then
                        table.insert(validCliffSpots, {
                            pos = hit.Position,
                            dist = (Vector2.new(hit.Position.X, hit.Position.Z) - Vector2.new(centerPos.X, centerPos.Z)).Magnitude,
                            priority = isExplicitHill and 0 or 1
                        })
                    end
                end
            end
        end
    end

    if #validCliffSpots > 0 then
        table.sort(validCliffSpots, function(a, b)
            if a.priority ~= b.priority then
                return a.priority < b.priority
            end
            return a.dist < b.dist
        end)

        local chosenIndex = math.min(copyIndex, #validCliffSpots)
        local chosenPos = validCliffSpots[chosenIndex].pos
        return CFrame.lookAt(chosenPos, chosenPos + forwardDir), true
    end

    return nil, false
end

local function getCFrameAtPathPercentage(waypoints, percent, copyIndex, isHillUnit)
    local pointOnPath
    local forwardDir

    if not waypoints or #waypoints < 2 then
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        pointOnPath = hrp and hrp.Position or Vector3.new(0, 5, 0)
        forwardDir = Vector3.new(0, 0, -1)
    else
        local segmentLengths = {}
        local totalLength = 0
        for i = 1, #waypoints - 1 do
            local dist = (waypoints[i + 1] - waypoints[i]).Magnitude
            segmentLengths[i] = dist
            totalLength += dist
        end

        local clampedPct = math.clamp(percent, 0, 100) / 100
        local targetDistance = totalLength * clampedPct

        local accumulated = 0
        pointOnPath = waypoints[#waypoints]
        forwardDir = (waypoints[#waypoints] - waypoints[#waypoints - 1]).Unit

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
    end

    if isHillUnit and Config.SmartCliffSearch then
        local cliffCFrame, foundCliff = findElevatedCliffPosition(pointOnPath, forwardDir, Config.CliffSearchRadius, copyIndex)
        if foundCliff and cliffCFrame then
            return cliffCFrame, true
        end
    end

    local rightDir = forwardDir:Cross(Vector3.new(0, 1, 0)).Unit
    local sideSign = (copyIndex % 2 == 0) and 1 or -1
    local alongJitter = ((copyIndex - 1) * 1.8) - 2.5

    local placementPos = pointOnPath
        + (rightDir * (Config.PathSideOffset * sideSign))
        + (forwardDir * alongJitter)
        + Vector3.new(0, 1.5, 0)

    local rayParams = buildPlacementRaycastParams()
    local rayResult = workspace:Raycast(placementPos + Vector3.new(0, 15, 0), Vector3.new(0, -30, 0), rayParams)
    if rayResult then
        placementPos = rayResult.Position
    end

    return CFrame.lookAt(placementPos, placementPos + forwardDir), false
end

local function detectUnitPlacementType(slotContainer, unitUUID)
    if slotContainer then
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
        local attrType = slotContainer:GetAttribute("PlacementType") or slotContainer:GetAttribute("UnitType")
        if attrType and (tostring(attrType):lower():find("hill") or tostring(attrType):lower():find("air")) then
            return true
        end
    end

    for _, folderName in ipairs({"Units", "UnitData", "units", "shared"}) do
        local folder = ReplicatedStorage:FindFirstChild(folderName)
        if folder then
            local unitObj = folder:FindFirstChild(unitUUID, true)
            if unitObj then
                local pType = unitObj:GetAttribute("PlacementType") or unitObj:FindFirstChild("PlacementType")
                local val = typeof(pType) == "Instance" and tostring(pType.Value) or tostring(pType or "")
                if val:lower():find("hill") or val:lower():find("air") or val:lower():find("hybrid") then
                    return true
                end
            end
        end
    end

    return false
end

local function getEquippedUnitsInfo()
    local units = {}
    local seen = {}

    local hotbar = PlayerGui:FindFirstChild("Units", true)
        or PlayerGui:FindFirstChild("Loadout", true)
        or PlayerGui:FindFirstChild("Hotbar", true)

    local searchRoot = hotbar or PlayerGui
    for _, obj in ipairs(searchRoot:GetDescendants()) do
        if obj:IsA("StringValue") or obj:IsA("ObjectValue") then
            local val = tostring(obj.Value)
            if val:match("^[%w%-]+$") and #val >= 12 and not seen[val] then
                if obj.Name:lower():find("uuid") or obj.Name:lower():find("unit") or obj.Name:lower():find("id") then
                    seen[val] = true
                    local slotFrame = obj:FindFirstAncestorWhichIsA("Frame") or obj.Parent
                    table.insert(units, {
                        uuid = val,
                        isHill = detectUnitPlacementType(slotFrame, val)
                    })
                end
            end
        elseif (obj:IsA("Frame") or obj:IsA("ImageButton")) and obj.Name:match("^[%w%-]+$") and #obj.Name >= 16 then
            if not seen[obj.Name] then
                seen[obj.Name] = true
                table.insert(units, {
                    uuid = obj.Name,
                    isHill = detectUnitPlacementType(obj, obj.Name)
                })
            end
        end
    end

    return units
end

local function findNearestOwnedUnit(posTable, maxDist)
    local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
    if not unitsFolder or type(posTable) ~= "table" then return nil end

    local targetVec = Vector3.new(posTable[1], posTable[2], posTable[3])
    local closestModel = nil
    local bestDist = maxDist or 4.5

    for _, unitModel in ipairs(unitsFolder:GetChildren()) do
        local owner = unitModel:FindFirstChild("Owner") or unitModel:FindFirstChild("_stats")
        if owner and tostring(owner.Value):find(LocalPlayer.Name) then
            local dist = (unitModel:GetPivot().Position - targetVec).Magnitude
            if dist <= bestDist then
                bestDist = dist
                closestModel = unitModel
            end
        end
    end
    return closestModel
end

local function getCurrentWave()
    local waveGui = PlayerGui:FindFirstChild("Waves", true) or PlayerGui:FindFirstChild("Wave", true)
    if waveGui and waveGui:IsA("TextLabel") then
        local num = waveGui.Text:match("%d+")
        return tonumber(num) or 0
    end
    return 0
end

local function scrapeMatchSummary()
    local outcome = "Match Completed"
    local rewardsList = {}

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible and obj.Text ~= "" then
            local lower = obj.Text:lower()
            if lower == "victory" or lower == "defeat" or lower:find("stage cleared") then
                outcome = obj.Text
            elseif obj.Text:match("^%+%d+") or lower:find("gems") or lower:find("gold") or lower:find("exp") or lower:find("pearl") then
                if #obj.Text <= 40 then
                    table.insert(rewardsList, obj.Text)
                end
            end
        end
    end

    local rewardText = (#rewardsList > 0) and table.concat(rewardsList, ", ") or "Standard Stage Rewards"
    return outcome, rewardText
end

-- Execute Recorded JSON Steps sequentially
local function runRecordedPlayback()
    if #RecordedActions == 0 then return end
    if PlaybackStartTime == 0 then
        PlaybackStartTime = os.clock()
    end

    local c2s = getEndpoints()
    if not c2s then return end

    local step = RecordedActions[PlaybackStepIndex]
    if not step then
        updateMacroStatus("Playback Complete (" .. #RecordedActions .. "/" .. #RecordedActions .. ")")
        return
    end

    local elapsed = os.clock() - PlaybackStartTime
    if elapsed < (step.Time or 0) then return end

    if step.Action == "Place" and Config.AutoPlace then
        local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")
        if spawnRemote then
            local cf = deserializeCFrame(step.CFrame)
            local ok = pcall(function()
                if spawnRemote:IsA("RemoteFunction") then
                    spawnRemote:InvokeServer(step.UnitUUID, cf)
                else
                    spawnRemote:FireServer(step.UnitUUID, cf)
                end
            end)
            if ok then
                updateMacroStatus("Step " .. PlaybackStepIndex .. "/" .. #RecordedActions .. " (Placed)")
                PlaybackStepIndex += 1
            end
        end

    elseif step.Action == "Upgrade" and Config.AutoUpgrade then
        if getCurrentWave() > Config.MaxUpgradeWave then
            PlaybackStepIndex += 1
            return
        end
        local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
        local unitModel = findNearestOwnedUnit(step.Position, 5)
        if upgradeRemote and unitModel then
            local ok = pcall(function()
                if upgradeRemote:IsA("RemoteFunction") then
                    upgradeRemote:InvokeServer(unitModel)
                else
                    upgradeRemote:FireServer(unitModel)
                end
            end)
            if ok then
                updateMacroStatus("Step " .. PlaybackStepIndex .. "/" .. #RecordedActions .. " (Upgraded)")
                PlaybackStepIndex += 1
            end
        end

    elseif step.Action == "Sell" then
        local sellRemote = c2s:FindFirstChild("sell_unit_ingame") or c2s:FindFirstChild("sell_unit")
        local unitModel = findNearestOwnedUnit(step.Position, 5)
        if sellRemote and unitModel then
            pcall(function()
                if sellRemote:IsA("RemoteFunction") then
                    sellRemote:InvokeServer(unitModel)
                else
                    sellRemote:FireServer(unitModel)
                end
            end)
        end
        PlaybackStepIndex += 1
    else
        PlaybackStepIndex += 1
    end
end

-- Smart Path-Percentage + Elevated Cliff Auto-Place & Upgrade
local function runSmartPathPlacement()
    local c2s = getEndpoints()
    if not c2s then return end

    if Config.AutoPlace then
        local spawnRemote = c2s:FindFirstChild("spawn_unit") or c2s:FindFirstChild("request_spawn_unit")
        local equippedUnits = getEquippedUnitsInfo()
        local waypoints = getMapPathWaypoints()

        if spawnRemote and #equippedUnits > 0 then
            for slotIdx, unitInfo in ipairs(equippedUnits) do
                local uuid = unitInfo.uuid
                smartPlacedCounts[uuid] = smartPlacedCounts[uuid] or 0

                if smartPlacedCounts[uuid] < Config.MaxUnitsPerSlot then
                    local copyNum = smartPlacedCounts[uuid] + 1
                    local spawnCFrame, placedOnCliff = getCFrameAtPathPercentage(
                        waypoints,
                        Config.PathPercent,
                        slotIdx + smartPlacedCounts[uuid],
                        unitInfo.isHill
                    )

                    local ok = pcall(function()
                        if spawnRemote:IsA("RemoteFunction") then
                            spawnRemote:InvokeServer(uuid, spawnCFrame)
                        elseif spawnRemote:IsA("RemoteEvent") then
                            spawnRemote:FireServer(uuid, spawnCFrame)
                        end
                    end)

                    if ok then
                        smartPlacedCounts[uuid] = copyNum
                        local surfaceTag = placedOnCliff and "Cliff" or "Ground"
                        updateMacroStatus("Smart Path (" .. Config.PathPercent .. "%) — Slot " .. slotIdx .. " [" .. surfaceTag .. "]")
                        task.wait(0.35)
                    end
                end
            end
        else
            updateMacroStatus("Smart Path (" .. Config.PathPercent .. "%) — Scanning Hotbar...")
        end
    end

    if Config.AutoUpgrade and getCurrentWave() <= Config.MaxUpgradeWave then
        local upgradeRemote = c2s:FindFirstChild("upgrade_unit_ingame") or c2s:FindFirstChild("upgrade_unit")
        local unitsFolder = workspace:FindFirstChild("_UNITS") or workspace:FindFirstChild("Units")
        if upgradeRemote and unitsFolder then
            for _, unitModel in ipairs(unitsFolder:GetChildren()) do
                local owner = unitModel:FindFirstChild("Owner") or unitModel:FindFirstChild("_stats")
                if owner and tostring(owner.Value):find(LocalPlayer.Name) then
                    pcall(function()
                        if upgradeRemote:IsA("RemoteFunction") then
                            upgradeRemote:InvokeServer(unitModel)
                        elseif upgradeRemote:IsA("RemoteEvent") then
                            upgradeRemote:FireServer(unitModel)
                        end
                    end)
                    task.wait(0.2)
                end
            end
        end
    end
end

local function checkReplayScreen()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextButton") and obj.Visible then
            local txt = obj.Text:lower()
            if txt == "replay" or txt:find("play again") then
                TotalRunsCompleted += 1
                local durationSec = math.floor(os.clock() - MatchStartTime)
                local mins = math.floor(durationSec / 60)
                local secs = durationSec % 60
                local waveReached = getCurrentWave()
                local outcome, rewards = scrapeMatchSummary()

                if Config.NotifyMatchEnd then
                    local embedColor = outcome:lower():find("defeat") and 15158332 or 3447003
                    local activeModeInfo = (#RecordedActions > 0 and Config.MacroMode ~= "Smart Path %")
                        and ("JSON: " .. Config.SelectedMacroName)
                        or ("Smart Path (" .. tostring(Config.PathPercent) .. "% • Cliff: " .. (Config.SmartCliffSearch and "ON" or "OFF") .. ")")
                    local stageInfo = Config.SummerEnabled
                        and ("Summer Event — Summer Hunt (" .. Config.SummerJoinMode .. ")")
                        or (Config.WorldName .. " (Act " .. Config.ActNumber .. " • " .. Config.Difficulty .. ")")

                    task.spawn(sendDiscordWebhook,
                        "Anime Adventures — " .. outcome,
                        "Run #" .. tostring(TotalRunsCompleted) .. " has finished.",
                        embedColor,
                        {
                            { name = "Stage / Mode", value = stageInfo, inline = true },
                            { name = "Wave Reached", value = tostring(waveReached), inline = true },
                            { name = "Clear Time", value = string.format("%dm %02ds", mins, secs), inline = true },
                            { name = "Placement Mode", value = activeModeInfo, inline = true },
                            { name = "Detected Rewards", value = rewards, inline = false }
                        }
                    )
                end

                if Config.AutoReplay then
                    smartPlacedCounts = {}
                    PlaybackStepIndex = 1
                    PlaybackStartTime = 0
                    MatchStartTime = os.clock()
                    clickGuiButton(obj)
                end
                task.wait(3)
                break
            end
        end
    end
end

local function runMatchLoop()
    while true do
        if Config.MacroEnabled and not isRecording and game.PlaceId ~= LOBBY_PLACE_ID and not solvingCaptcha then
            if Config.MacroMode == "Recorded JSON" then
                runRecordedPlayback()
            elseif Config.MacroMode == "Smart Path %" then
                runSmartPathPlacement()
            else
                if #RecordedActions > 0 then
                    runRecordedPlayback()
                else
                    runSmartPathPlacement()
                end
            end
            checkReplayScreen()
        end
        task.wait(Config.MacroLoopDelay)
    end
end

-- ============================================================================
-- 7. RAYFIELD UI INITIALIZATION
-- ============================================================================
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Anime Adventures | Unified Hub",
    LoadingTitle = "Anime Adventures Suite",
    LoadingSubtitle = "Auto-TP • Summer Event • Numeric Captcha • Smart Path + Cliff • Webhook",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "AA_Unified_Hub",
        FileName = "MainConfig"
    },
    KeySystem = false
})

-- TAB 1: LOBBY & AUTO-TP
local LobbyTab = Window:CreateTab("Lobby & Auto-TP", 4483362458)

LobbyTab:CreateSection("Matchmaking Controls")

LobbyTab:CreateToggle({
    Name = "Enable Lobby Auto-TP & Queue",
    CurrentValue = Config.LobbyEnabled,
    Flag = "LobbyEnabled",
    Callback = function(Value)
        Config.LobbyEnabled = Value
    end
})

LobbyTab:CreateToggle({
    Name = "Auto-Find Team (Public Pods)",
    CurrentValue = Config.AutoFindTeam,
    Flag = "AutoFindTeam",
    Callback = function(Value)
        Config.AutoFindTeam = Value
    end
})

LobbyTab:CreateSection("Stage Selection")

LobbyTab:CreateDropdown({
    Name = "Target Area / Zone",
    Options = {"Story", "Infinite", "Raid", "Challenge"},
    CurrentOption = {Config.TargetZone},
    MultipleOptions = false,
    Flag = "TargetZone",
    Callback = function(Options)
        Config.TargetZone = Options[1]
    end
})

LobbyTab:CreateInput({
    Name = "World Identifier",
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
    Options = {"1", "2", "3", "4", "5", "6"},
    CurrentOption = {Config.ActNumber},
    MultipleOptions = false,
    Flag = "ActNumber",
    Callback = function(Options)
        Config.ActNumber = Options[1]
    end
})

LobbyTab:CreateDropdown({
    Name = "Difficulty",
    Options = {"Normal", "Hard"},
    CurrentOption = {Config.Difficulty},
    MultipleOptions = false,
    Flag = "Difficulty",
    Callback = function(Options)
        Config.Difficulty = Options[1]
    end
})

-- TAB 2: SUMMER EVENT (UPDATE 21: SUMMER HUNT)
local SummerTab = Window:CreateTab("Summer Event", 4483362458)

SummerTab:CreateSection("Summer Hunt Portal & Queue")

SummerStatusLabel = SummerTab:CreateLabel("Summer Status: Idle")

SummerTab:CreateToggle({
    Name = "Auto-Farm Summer Event (TP & Queue Loop)",
    CurrentValue = Config.SummerEnabled,
    Flag = "SummerEnabled",
    Callback = function(Value)
        Config.SummerEnabled = Value
        if Value then
            Config.LobbyEnabled = false
            updateSummerStatus("Active — Searching for Summer Portal...")
        else
            updateSummerStatus("Idle")
        end
    end
})

SummerTab:CreateDropdown({
    Name = "Summer Portal Queue Mode",
    Options = {"Find Match", "Play Here"},
    CurrentOption = {Config.SummerJoinMode},
    MultipleOptions = false,
    Flag = "SummerJoinMode",
    Callback = function(Options)
        Config.SummerJoinMode = Options[1]
    end
})

SummerTab:CreateButton({
    Name = "Teleport to Summer Event Portal Now",
    Callback = function()
        if teleportToSummerPortalOnce() then
            Rayfield:Notify({
                Title = "Summer Event",
                Content = "Teleported to the Summer Hunt portal!",
                Duration = 3
            })
        else
            Rayfield:Notify({
                Title = "Portal Not Found",
                Content = "Make sure you are in the Lobby (PlaceId 8304191830).",
                Duration = 4
            })
        end
    end
})

SummerTab:CreateSection("Summer Hunt Mid-Run Card & Weather Automation")

SummerTab:CreateToggle({
    Name = "Auto-Pick Summer Hunt Wave Cards & Weather",
    CurrentValue = Config.AutoSummerCards,
    Flag = "AutoSummerCards",
    Callback = function(Value)
        Config.AutoSummerCards = Value
    end
})

SummerTab:CreateDropdown({
    Name = "Card & Weather Priority",
    Options = {"Highest SummerPearls %", "Safest / Buffs Only", "Avoid Tsunami"},
    CurrentOption = {Config.SummerCardStrategy},
    MultipleOptions = false,
    Flag = "SummerCardStrategy",
    Callback = function(Options)
        Config.SummerCardStrategy = Options[1]
    end
})

-- TAB 3: MACRO & FARMING
local MacroTab = Window:CreateTab("Macro & Farming", 4483362458)

MacroTab:CreateSection("Smart Path Auto-Place (Ground & Elevated Cliffs)")

MacroTab:CreateSlider({
    Name = "Path Placement Distance (%)",
    Range = {0, 100},
    Increment = 1,
    Suffix = "% of Path",
    CurrentValue = Config.PathPercent,
    Flag = "PathPercent",
    Callback = function(Value)
        Config.PathPercent = Value
    end
})

MacroTab:CreateToggle({
    Name = "Enable Hill/Cliff High-Ground Search (Air/Ranged Units)",
    CurrentValue = Config.SmartCliffSearch,
    Flag = "SmartCliffSearch",
    Callback = function(Value)
        Config.SmartCliffSearch = Value
    end
})

MacroTab:CreateSlider({
    Name = "Cliff Search Radius",
    Range = {10, 60},
    Increment = 2,
    Suffix = "Studs",
    CurrentValue = Config.CliffSearchRadius,
    Flag = "CliffSearchRadius",
    Callback = function(Value)
        Config.CliffSearchRadius = Value
    end
})

MacroTab:CreateSlider({
    Name = "Max Copies Per Equipped Unit",
    Range = {1, 6},
    Increment = 1,
    Suffix = "Units",
    CurrentValue = Config.MaxUnitsPerSlot,
    Flag = "MaxUnitsPerSlot",
    Callback = function(Value)
        Config.MaxUnitsPerSlot = Value
    end
})

MacroTab:CreateSection("Macro Recorder & JSON Storage")

MacroStatusLabel = MacroTab:CreateLabel("Macro Status: Ready")

MacroTab:CreateInput({
    Name = "Macro File Name",
    CurrentValue = Config.SelectedMacroName,
    PlaceholderText = "e.g. namek_act1_inf",
    RemoveTextAfterFocusLost = false,
    Flag = "SelectedMacroName",
    Callback = function(Text)
        Config.SelectedMacroName = Text
    end
})

local MacroFileDropdown
MacroFileDropdown = MacroTab:CreateDropdown({
    Name = "Saved JSON Macros",
    Options = getSavedMacroFiles(),
    CurrentOption = {Config.SelectedMacroName},
    MultipleOptions = false,
    Flag = "MacroDropdown",
    Callback = function(Options)
        Config.SelectedMacroName = Options[1]
        loadMacroFromJSON(Config.SelectedMacroName)
    end
})

MacroTab:CreateToggle({
    Name = "Record Manual Placements & Upgrades",
    CurrentValue = false,
    Callback = function(Value)
        isRecording = Value
        if isRecording then
            Config.MacroEnabled = false
            RecordedActions = {}
            recordStartTime = os.clock()
            updateMacroStatus("Recording... Place or upgrade units now")
            Rayfield:Notify({
                Title = "Macro Recorder Started",
                Content = "Place and upgrade your units normally. Toggle off when finished.",
                Duration = 4
            })
        else
            updateMacroStatus("Stopped (" .. #RecordedActions .. " actions recorded)")
        end
    end
})

MacroTab:CreateButton({
    Name = "Save Recorded Macro to JSON",
    Callback = function()
        if saveMacroToJSON(Config.SelectedMacroName) then
            MacroFileDropdown:Refresh(getSavedMacroFiles(), true)
            Rayfield:Notify({
                Title = "Macro Saved",
                Content = "Saved to " .. MACRO_FOLDER .. "/" .. Config.SelectedMacroName .. ".json",
                Duration = 3
            })
        end
    end
})

MacroTab:CreateButton({
    Name = "Load Selected JSON Macro",
    Callback = function()
        if loadMacroFromJSON(Config.SelectedMacroName) then
            Rayfield:Notify({
                Title = "Macro Loaded",
                Content = "Loaded " .. #RecordedActions .. " steps from " .. Config.SelectedMacroName .. ".json",
                Duration = 3
            })
        end
    end
})

MacroTab:CreateSection("Wave Playback & Automation")

MacroTab:CreateDropdown({
    Name = "Placement Strategy",
    Options = {"Auto (JSON -> Path)", "Smart Path %", "Recorded JSON"},
    CurrentOption = {Config.MacroMode},
    MultipleOptions = false,
    Flag = "MacroMode",
    Callback = function(Options)
        Config.MacroMode = Options[1]
    end
})

MacroTab:CreateToggle({
    Name = "Enable In-Game Macro / Auto-Place",
    CurrentValue = Config.MacroEnabled,
    Flag = "MacroEnabled",
    Callback = function(Value)
        Config.MacroEnabled = Value
        if Value then
            PlaybackStepIndex = 1
            PlaybackStartTime = 0
            smartPlacedCounts = {}
            MatchStartTime = os.clock()
        end
    end
})

MacroTab:CreateToggle({
    Name = "Auto-Place Units",
    CurrentValue = Config.AutoPlace,
    Flag = "AutoPlace",
    Callback = function(Value)
        Config.AutoPlace = Value
    end
})

MacroTab:CreateToggle({
    Name = "Auto-Upgrade Units",
    CurrentValue = Config.AutoUpgrade,
    Flag = "AutoUpgrade",
    Callback = function(Value)
        Config.AutoUpgrade = Value
    end
})

MacroTab:CreateToggle({
    Name = "Auto-Replay on Match End",
    CurrentValue = Config.AutoReplay,
    Flag = "AutoReplay",
    Callback = function(Value)
        Config.AutoReplay = Value
    end
})

MacroTab:CreateSlider({
    Name = "Max Upgrade Wave",
    Range = {1, 100},
    Increment = 1,
    Suffix = "Wave",
    CurrentValue = Config.MaxUpgradeWave,
    Flag = "MaxUpgradeWave",
    Callback = function(Value)
        Config.MaxUpgradeWave = Value
    end
})

-- TAB 4: SECURITY & CAPTCHA
local SecurityTab = Window:CreateTab("Security & Captcha", 4483362458)

SecurityTab:CreateSection("Numeric Captcha Solver")

CaptchaStatusLabel = SecurityTab:CreateLabel("Captcha Status: Idle / Monitoring")

SecurityTab:CreateToggle({
    Name = "Enable Auto-Captcha Solver",
    CurrentValue = Config.AutoCaptcha,
    Flag = "AutoCaptcha",
    Callback = function(Value)
        Config.AutoCaptcha = Value
    end
})

SecurityTab:CreateSlider({
    Name = "Captcha Solve Delay",
    Range = {0.3, 2.5},
    Increment = 0.1,
    Suffix = "sec",
    CurrentValue = Config.CaptchaDelay,
    Flag = "CaptchaDelay",
    Callback = function(Value)
        Config.CaptchaDelay = Value
    end
})

SecurityTab:CreateSection("Session Protection")

SecurityTab:CreateToggle({
    Name = "Anti-AFK Kick Prevention",
    CurrentValue = Config.AntiAFK,
    Flag = "AntiAFK",
    Callback = function(Value)
        Config.AntiAFK = Value
    end
})

-- TAB 5: DISCORD WEBHOOK
local WebhookTab = Window:CreateTab("Discord Webhook", 4483362458)

WebhookTab:CreateSection("Connection & Alerts")

WebhookStatusLabel = WebhookTab:CreateLabel("Webhook Status: Idle")

WebhookTab:CreateToggle({
    Name = "Enable Discord Webhook Alerts",
    CurrentValue = Config.WebhookEnabled,
    Flag = "WebhookEnabled",
    Callback = function(Value)
        Config.WebhookEnabled = Value
    end
})

WebhookTab:CreateInput({
    Name = "Discord Webhook URL",
    CurrentValue = Config.WebhookURL,
    PlaceholderText = "https://discord.com/api/webhooks/...",
    RemoveTextAfterFocusLost = false,
    Flag = "WebhookURL",
    Callback = function(Text)
        Config.WebhookURL = Text
    end
})

WebhookTab:CreateInput({
    Name = "Discord User ID (Optional Failure Ping)",
    CurrentValue = Config.PingUserID,
    PlaceholderText = "e.g. 123456789012345678",
    RemoveTextAfterFocusLost = false,
    Flag = "PingUserID",
    Callback = function(Text)
        Config.PingUserID = Text
    end
})

WebhookTab:CreateSection("Event Triggers")

WebhookTab:CreateToggle({
    Name = "Send Match Completion & Rewards",
    CurrentValue = Config.NotifyMatchEnd,
    Flag = "NotifyMatchEnd",
    Callback = function(Value)
        Config.NotifyMatchEnd = Value
    end
})

WebhookTab:CreateToggle({
    Name = "Send Captcha Solve & Failure Alerts",
    CurrentValue = Config.NotifyCaptcha,
    Flag = "NotifyCaptcha",
    Callback = function(Value)
        Config.NotifyCaptcha = Value
    end
})

WebhookTab:CreateButton({
    Name = "Send Test Webhook Message",
    Callback = function()
        local sent = sendDiscordWebhook(
            "Anime Adventures — Test Alert",
            "Your Discord Webhook is connected and working properly.",
            5793266,
            {
                { name = "Selected Stage", value = Config.SummerEnabled and "Summer Event (Summer Hunt)" or (Config.WorldName .. " (Act " .. Config.ActNumber .. ")"), inline = true },
                { name = "Path Placement", value = tostring(Config.PathPercent) .. "% (Cliff Search: " .. (Config.SmartCliffSearch and "ON" or "OFF") .. ")", inline = true }
            }
        )
        if sent then
            Rayfield:Notify({
                Title = "Webhook Sent",
                Content = "Check your Discord channel for the test embed.",
                Duration = 3
            })
        else
            Rayfield:Notify({
                Title = "Webhook Failed",
                Content = "Verify your Webhook URL and ensure Enable Discord Webhook Alerts is ON.",
                Duration = 4
            })
        end
    end
})

-- ============================================================================
-- 8. START BACKGROUND WORKERS & LOAD SAVED CONFIG
-- ============================================================================
task.spawn(initCaptchaWatcher)
task.spawn(initMacroRecorderHook)
task.spawn(runLobbyLoop)
task.spawn(runSummerEventLoop)
task.spawn(runMatchLoop)

Rayfield:LoadConfiguration()
loadMacroFromJSON(Config.SelectedMacroName)
