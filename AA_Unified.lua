-- ============================================================================
-- ANIME ADVENTURES: UNIFIED RAYFIELD HUB (v1.7)
-- Modules: 3 Events Tab (Summer Event, Misty Village, Infinity Mansion) + Inventory Portals,
--          Lobby Auto-TP, Smart Path-Percentage + Elevated Cliff Detection,
--          Macro Recorder & JSON, Numeric Auto-Captcha, Discord Webhook, Anti-AFK, Auto-Reload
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
local GITHUB_RAW_URL = "https://raw.githubusercontent.com/K4is3l/aa_unifieda/refs/heads/main/AA_Unified.lua"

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

    -- Event 1: Summer Event (Summer Hunt)
    SummerEnabled = false,
    SummerQueueMode = "Find Match",     -- "Find Match", "Play Here", "Find Match -> Play Here"
    AutoSummerCards = true,
    SummerCardStrategy = "Highest SummerPearls %", -- "Highest SummerPearls %", "Safest / Buffs Only", "Avoid Tsunami"

    -- Event 2: Misty Village (Update 21.5)
    MistyEnabled = false,
    MistyQueueMode = "Find Match",      -- "Find Match", "Play Here", "Find Match -> Play Here"
    MistyTimePriority = "Prioritize Night", -- "Prioritize Night", "Day Only", "Night Only", "Any"

    -- Event 3: Infinity Mansion (Rooms 1-100)
    MansionEnabled = false,
    MansionQueueMode = "Find Match",    -- "Find Match", "Play Here", "Find Match -> Play Here"

    -- Inventory Portal Opener (Explosion Mage / Sky Island Portals)
    AutoInventoryPortal = false,
    InventoryPortalType = "Explosion Mage Portal", -- "Explosion Mage Portal", "Sky Island Portal", "Any Event Portal"
    InventoryPortalStartMode = "Start Solo",       -- "Start Solo", "Wait for Players"

    -- Shared Event Queue Settings
    QueueFallbackDelay = 6,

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

    -- Security, Captcha & Teleport Persistence
    AutoCaptcha = true,
    CaptchaDelay = 0.5,
    AntiAFK = true,
    AutoExecuteOnTeleport = true,

    -- Discord Webhook
    WebhookEnabled = false,
    WebhookURL = "",
    NotifyMatchEnd = true,
    NotifyCaptcha = true,
    PingUserID = ""
}

-- ============================================================================
-- 0. TELEPORT PERSISTENCE (QUEUE ON TELEPORT)
-- ============================================================================
local function registerTeleportAutoReload()
    if not Config.AutoExecuteOnTeleport then return end
    local queueFunc = (syn and syn.queue_on_teleport)
        or queue_on_teleport
        or (fluxus and fluxus.queue_on_teleport)

    if queueFunc then
        pcall(function()
            local loaderSnippet = string.format(
                'task.wait(2); loadstring(game:HttpGet("%s?v=" .. tostring(os.time())))()',
                GITHUB_RAW_URL
            )
            queueFunc(loaderSnippet)
        end)
    end
end

LocalPlayer.OnTeleport:Connect(function()
    registerTeleportAutoReload()
end)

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

local function isAnyEventActive()
    return Config.SummerEnabled or Config.MistyEnabled or Config.MansionEnabled or Config.AutoInventoryPortal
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
        if Config.LobbyEnabled and not isAnyEventActive() and game.PlaceId == LOBBY_PLACE_ID and not solvingCaptcha then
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
-- 5B. EVENTS ENGINE: SUMMER EVENT, MISTY VILLAGE, INFINITY MANSION & PORTAL ITEMS
-- ============================================================================
local EventStatusLabel = nil

local function updateEventStatus(text)
    if EventStatusLabel then
        pcall(function()
            EventStatusLabel:Set("Event Status: " .. text)
        end)
    end
end

local function findLobbyPortalByKeywords(keywords, preferNight)
    local searchRoots = {
        workspace:FindFirstChild("_LOBBIES"),
        workspace:FindFirstChild("Lobbies"),
        workspace:FindFirstChild("Event"),
        workspace:FindFirstChild("Portals"),
        workspace
    }

    local candidates = {}

    for _, root in ipairs(searchRoots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                local lowerName = obj.Name:lower()
                local matchedKeyword = false

                for _, kw in ipairs(keywords) do
                    if lowerName:find(kw) then
                        matchedKeyword = true
                        break
                    end
                end

                local signText = ""
                if obj:IsA("TextLabel") and obj.Text ~= "" then
                    local t = obj.Text:lower()
                    for _, kw in ipairs(keywords) do
                        if t:find(kw) then
                            matchedKeyword = true
                            signText = t
                            break
                        end
                    end
                end

                if matchedKeyword then
                    local targetPart = nil
                    if obj:IsA("BasePart") then
                        targetPart = obj
                    elseif obj:IsA("Model") then
                        targetPart = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
                    elseif obj:IsA("TextLabel") then
                        local container = obj:FindFirstAncestorWhichIsA("Model") or obj:FindFirstAncestorWhichIsA("BasePart")
                        if container then
                            targetPart = container:IsA("BasePart") and container or (container.PrimaryPart or container:FindFirstChildWhichIsA("BasePart", true))
                        end
                    end

                    if targetPart then
                        local score = 1
                        local fullContext = (lowerName .. " " .. signText)
                        if fullContext:find("portal") or fullContext:find("entrance") or fullContext:find("pad") or fullContext:find("lobby") then
                            score += 5
                        end
                        if preferNight ~= nil then
                            local isNight = fullContext:find("night") ~= nil
                            local isDay = fullContext:find("day") ~= nil
                            if preferNight == true and isNight then
                                score += 10
                            elseif preferNight == false and isDay then
                                score += 10
                            end
                        end
                        table.insert(candidates, { part = targetPart, score = score, context = fullContext })
                    end
                end
            end
        end
    end

    if #candidates > 0 then
        table.sort(candidates, function(a, b) return a.score > b.score end)
        return candidates[1].part
    end
    return nil
end

local function clickPortalPromptChoice(choiceText)
    local targetLower = choiceText:lower()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and obj.Visible then
            local combined = obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower()
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and child.Visible then
                    combined = combined .. " " .. child.Text:lower()
                end
            end
            if combined:find(targetLower) then
                clickGuiButton(obj)
                return true
            end
        end
    end
    return false
end

local function executePortalQueueMode(eventLabel, queueMode, levelIdentifier)
    if queueMode == "Play Here" then
        if clickPortalPromptChoice("play here") then
            updateEventStatus(eventLabel .. " — Selected 'Play Here'")
            return true
        end
    elseif queueMode == "Find Match" then
        if clickPortalPromptChoice("find match") then
            updateEventStatus(eventLabel .. " — Searching via 'Find Match'...")
            return true
        end
    elseif queueMode == "Find Match -> Play Here" then
        if clickPortalPromptChoice("find match") then
            updateEventStatus(eventLabel .. " — 'Find Match' (Fallback in " .. Config.QueueFallbackDelay .. "s)")
            task.wait(Config.QueueFallbackDelay)
            if game.PlaceId == LOBBY_PLACE_ID and not solvingCaptcha then
                if clickPortalPromptChoice("play here") then
                    updateEventStatus(eventLabel .. " — Switched to 'Play Here'")
                end
            end
            return true
        elseif clickPortalPromptChoice("play here") then
            updateEventStatus(eventLabel .. " — Selected 'Play Here'")
            return true
        end
    end

    local c2s = getEndpoints()
    if c2s and levelIdentifier then
        local mmRemote = c2s:FindFirstChild("request_matchmaking") or c2s:FindFirstChild("request_join_lobby")
        if mmRemote then
            pcall(function()
                if mmRemote:IsA("RemoteFunction") then
                    mmRemote:InvokeServer(levelIdentifier, queueMode ~= "Play Here")
                elseif mmRemote:IsA("RemoteEvent") then
                    mmRemote:FireServer(levelIdentifier, queueMode ~= "Play Here")
                end
            end)
        end
    end

    return false
end

local function teleportAndTriggerPortal(portalPart)
    teleportToPart(portalPart)
    if portalPart.Parent then
        for _, desc in ipairs(portalPart.Parent:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and fireproximityprompt then
                pcall(fireproximityprompt, desc)
            end
        end
    end
end

local function openAndStartInventoryPortal()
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
        if obj:IsA("GuiButton") and obj.Visible then
            local combined = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and child.Visible then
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
        if obj:IsA("GuiButton") and obj.Visible then
            local textBlob = (obj:IsA("TextButton") and obj.Text:lower() or obj.Name:lower())
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and child.Visible then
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
        updateEventStatus("Inventory Portal — Selected " .. Config.InventoryPortalType)
        task.wait(0.6)

        for _, obj in ipairs(PlayerGui:GetDescendants()) do
            if obj:IsA("TextButton") and obj.Visible then
                local t = obj.Text:lower()
                if t == "use" or t == "open" or t:find("use portal") then
                    clickGuiButton(obj)
                    updateEventStatus("Inventory Portal — Opened Portal")
                    task.wait(1.0)
                    break
                end
            end
        end

        if Config.InventoryPortalStartMode == "Start Solo" then
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Visible then
                    local t = obj.Text:lower()
                    if t == "start" or t:find("start match") then
                        clickGuiButton(obj)
                        updateEventStatus("Inventory Portal — Started Solo")
                        return true
                    end
                end
            end
        end
        return true
    end

    updateEventStatus("Inventory Portal — None found in Items")
    return false
end

local function handleSummerWaveCards()
    if not Config.AutoSummerCards then return end

    local cardButtons = {}
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiButton") and obj.Visible then
            local combinedText = obj:IsA("TextButton") and obj.Text:lower() or ""
            for _, child in ipairs(obj:GetDescendants()) do
                if child:IsA("TextLabel") and child.Visible then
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
        table.sort(cardButtons, function(a, b) return a.score > b.score end)
        clickGuiButton(cardButtons[1].btn)
        updateEventStatus("Summer Hunt — Picked Wave Card (" .. Config.SummerCardStrategy .. ")")
        task.wait(1.5)
    end
end

local function teleportToSummerPortalNow()
    local portal = findLobbyPortalByKeywords({"summer event", "summer hunt", "summer_hunt", "summer"}, nil)
    if portal then
        teleportAndTriggerPortal(portal)
        updateEventStatus("Summer Event — Teleported to Portal")
        return true
    end
    updateEventStatus("Summer Event — Portal not found in Lobby")
    return false
end

local function teleportToMistyPortalNow()
    local preferNight = nil
    if Config.MistyTimePriority == "Prioritize Night" or Config.MistyTimePriority == "Night Only" then
        preferNight = true
    elseif Config.MistyTimePriority == "Day Only" then
        preferNight = false
    end
    local portal = findLobbyPortalByKeywords({"misty village", "mist village", "misty", "mist_village"}, preferNight)
    if portal then
        teleportAndTriggerPortal(portal)
        updateEventStatus("Misty Village — Teleported to Portal")
        return true
    end
    updateEventStatus("Misty Village — Portal not found in Lobby")
    return false
end

local function teleportToMansionPortalNow()
    local portal = findLobbyPortalByKeywords({"infinity mansion", "mansion", "infinity_mansion"}, nil)
    if portal then
        teleportAndTriggerPortal(portal)
        updateEventStatus("Infinity Mansion — Teleported to Portal")
        return true
    end
    updateEventStatus("Infinity Mansion — Portal not found in Lobby")
    return false
end

local function runEventsLoop()
    while true do
        if not solvingCaptcha then
            if Config.SummerEnabled then
                if game.PlaceId == LOBBY_PLACE_ID then
                    if teleportToSummerPortalNow() then
                        task.wait(0.9)
                        executePortalQueueMode("Summer Event", Config.SummerQueueMode, "summer_hunt")
                        task.wait(3.5)
                    end
                else
                    handleSummerWaveCards()
                end
            elseif Config.MistyEnabled then
                if game.PlaceId == LOBBY_PLACE_ID then
                    if teleportToMistyPortalNow() then
                        task.wait(0.9)
                        executePortalQueueMode("Misty Village", Config.MistyQueueMode, "misty_village")
                        task.wait(3.5)
                    end
                end
            elseif Config.MansionEnabled then
                if game.PlaceId == LOBBY_PLACE_ID then
                    if teleportToMansionPortalNow() then
                        task.wait(0.9)
                        executePortalQueueMode("Infinity Mansion", Config.MansionQueueMode, "infinity_mansion")
                        task.wait(3.5)
                    end
                end
            elseif Config.AutoInventoryPortal then
                if game.PlaceId == LOBBY_PLACE_ID then
                    openAndStartInventoryPortal()
                    task.wait(4.0)
                end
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
                        and ("Summer Event (" .. Config.SummerQueueMode .. ")")
                        or (Config.MistyEnabled and ("Misty Village (" .. Config.MistyQueueMode .. ")")
                        or (Config.MansionEnabled and ("Infinity Mansion (" .. Config.MansionQueueMode .. ")")
                        or (Config.AutoInventoryPortal and ("Inventory Portal (" .. Config.InventoryPortalType .. ")")
                        or (Config.WorldName .. " (Act " .. Config.ActNumber .. " • " .. Config.Difficulty .. ")"))))

                    task.spawn(sendDiscordWebhook,
                        "Anime Adventures — " .. outcome,
                        "Run #" .. tostring(TotalRunsCompleted) .. " has finished.",
                        embedColor,
                        {
                            { name = "Stage / Event", value = stageInfo, inline = true },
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
    Name = "Anime Adventures | Unified Hub (v1.7)",
    LoadingTitle = "Anime Adventures Suite v1.7",
    LoadingSubtitle = "3 Events + Portals • Smart Path + Cliff • Captcha • Webhook • Auto-Reload",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "AA_Unified_Hub",
        FileName = "MainConfig"
    },
    KeySystem = false
})

-- TAB 1: EVENTS (SUMMER EVENT, MISTY VILLAGE, INFINITY MANSION & PORTALS)
local EventsTab = Window:CreateTab("Events (Summer / 3x)", 4483362458)

EventStatusLabel = EventsTab:CreateLabel("Event Status: Idle")

EventsTab:CreateSection("1. Summer Event (Summer Hunt — Play Here / Find Match)")

EventsTab:CreateToggle({
    Name = "Auto-Join & Farm Summer Event",
    CurrentValue = Config.SummerEnabled,
    Flag = "SummerEnabled",
    Callback = function(Value)
        Config.SummerEnabled = Value
        if Value then
            Config.MistyEnabled = false
            Config.MansionEnabled = false
            Config.AutoInventoryPortal = false
            Config.LobbyEnabled = false
            updateEventStatus("Summer Event Active (" .. Config.SummerQueueMode .. ")")
        end
    end
})

EventsTab:CreateDropdown({
    Name = "Summer Event Portal Choice",
    Options = {"Find Match", "Play Here", "Find Match -> Play Here"},
    CurrentOption = {Config.SummerQueueMode},
    MultipleOptions = false,
    Flag = "SummerQueueMode",
    Callback = function(Options)
        Config.SummerQueueMode = Options[1]
    end
})

EventsTab:CreateButton({
    Name = "TP to Summer Event Portal Now",
    Callback = function()
        if teleportToSummerPortalNow() then
            task.wait(0.8)
            executePortalQueueMode("Summer Event", Config.SummerQueueMode, "summer_hunt")
        end
    end
})

EventsTab:CreateToggle({
    Name = "Auto-Pick Summer Hunt Wave Cards & Weather",
    CurrentValue = Config.AutoSummerCards,
    Flag = "AutoSummerCards",
    Callback = function(Value)
        Config.AutoSummerCards = Value
    end
})

EventsTab:CreateDropdown({
    Name = "Summer Hunt Card Priority",
    Options = {"Highest SummerPearls %", "Safest / Buffs Only", "Avoid Tsunami"},
    CurrentOption = {Config.SummerCardStrategy},
    MultipleOptions = false,
    Flag = "SummerCardStrategy",
    Callback = function(Options)
        Config.SummerCardStrategy = Options[1]
    end
})

EventsTab:CreateSection("2. Misty Village Event (Update 21.5)")

EventsTab:CreateToggle({
    Name = "Auto-Join & Farm Misty Village",
    CurrentValue = Config.MistyEnabled,
    Flag = "MistyEnabled",
    Callback = function(Value)
        Config.MistyEnabled = Value
        if Value then
            Config.SummerEnabled = false
            Config.MansionEnabled = false
            Config.AutoInventoryPortal = false
            Config.LobbyEnabled = false
            updateEventStatus("Misty Village Active (" .. Config.MistyQueueMode .. ")")
        end
    end
})

EventsTab:CreateDropdown({
    Name = "Misty Village Portal Choice",
    Options = {"Find Match", "Play Here", "Find Match -> Play Here"},
    CurrentOption = {Config.MistyQueueMode},
    MultipleOptions = false,
    Flag = "MistyQueueMode",
    Callback = function(Options)
        Config.MistyQueueMode = Options[1]
    end
})

EventsTab:CreateDropdown({
    Name = "Misty Village Day / Night Priority",
    Options = {"Prioritize Night", "Night Only", "Day Only", "Any"},
    CurrentOption = {Config.MistyTimePriority},
    MultipleOptions = false,
    Flag = "MistyTimePriority",
    Callback = function(Options)
        Config.MistyTimePriority = Options[1]
    end
})

EventsTab:CreateButton({
    Name = "TP to Misty Village Portal Now",
    Callback = function()
        if teleportToMistyPortalNow() then
            task.wait(0.8)
            executePortalQueueMode("Misty Village", Config.MistyQueueMode, "misty_village")
        end
    end
})

EventsTab:CreateSection("3. Infinity Mansion (Rooms 1–100)")

EventsTab:CreateToggle({
    Name = "Auto-Join & Farm Infinity Mansion",
    CurrentValue = Config.MansionEnabled,
    Flag = "MansionEnabled",
    Callback = function(Value)
        Config.MansionEnabled = Value
        if Value then
            Config.SummerEnabled = false
            Config.MistyEnabled = false
            Config.AutoInventoryPortal = false
            Config.LobbyEnabled = false
            updateEventStatus("Infinity Mansion Active (" .. Config.MansionQueueMode .. ")")
        end
    end
})

EventsTab:CreateDropdown({
    Name = "Infinity Mansion Portal Choice",
    Options = {"Find Match", "Play Here", "Find Match -> Play Here"},
    CurrentOption = {Config.MansionQueueMode},
    MultipleOptions = false,
    Flag = "MansionQueueMode",
    Callback = function(Options)
        Config.MansionQueueMode = Options[1]
    end
})

EventsTab:CreateButton({
    Name = "TP to Infinity Mansion Now",
    Callback = function()
        if teleportToMansionPortalNow() then
            task.wait(0.8)
            executePortalQueueMode("Infinity Mansion", Config.MansionQueueMode, "infinity_mansion")
        end
    end
})

EventsTab:CreateSection("4. Inventory Event Portals (Explosion Mage / Sky Island)")

EventsTab:CreateToggle({
    Name = "Auto-Open & Start Inventory Portals",
    CurrentValue = Config.AutoInventoryPortal,
    Flag = "AutoInventoryPortal",
    Callback = function(Value)
        Config.AutoInventoryPortal = Value
        if Value then
            Config.SummerEnabled = false
            Config.MistyEnabled = false
            Config.MansionEnabled = false
            Config.LobbyEnabled = false
            updateEventStatus("Inventory Portal Active (" .. Config.InventoryPortalType .. ")")
        end
    end
})

EventsTab:CreateDropdown({
    Name = "Inventory Portal Type",
    Options = {"Explosion Mage Portal", "Sky Island Portal", "Any Event Portal"},
    CurrentOption = {Config.InventoryPortalType},
    MultipleOptions = false,
    Flag = "InventoryPortalType",
    Callback = function(Options)
        Config.InventoryPortalType = Options[1]
    end
})

EventsTab:CreateDropdown({
    Name = "Inventory Portal Start Mode",
    Options = {"Start Solo", "Wait for Players"},
    CurrentOption = {Config.InventoryPortalStartMode},
    MultipleOptions = false,
    Flag = "InventoryPortalStartMode",
    Callback = function(Options)
        Config.InventoryPortalStartMode = Options[1]
    end
})

EventsTab:CreateButton({
    Name = "Open Inventory Portal Now",
    Callback = function()
        openAndStartInventoryPortal()
    end
})

-- TAB 2: LOBBY & AUTO-TP
local LobbyTab = Window:CreateTab("Lobby & Auto-TP", 4483362458)

LobbyTab:CreateSection("Standard Matchmaking Controls")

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
    PlaceholderText = "e.g. summer_hunt_macro",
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

SecurityTab:CreateSection("Session & Hub Controls")

SecurityTab:CreateToggle({
    Name = "Anti-AFK Kick Prevention",
    CurrentValue = Config.AntiAFK,
    Flag = "AntiAFK",
    Callback = function(Value)
        Config.AntiAFK = Value
    end
})

SecurityTab:CreateToggle({
    Name = "Auto-Reload Hub After Teleport (Lobby <-> Stage)",
    CurrentValue = Config.AutoExecuteOnTeleport,
    Flag = "AutoExecuteOnTeleport",
    Callback = function(Value)
        Config.AutoExecuteOnTeleport = Value
        if Value then
            registerTeleportAutoReload()
        end
    end
})

SecurityTab:CreateButton({
    Name = "Reload Latest Version from GitHub",
    Callback = function()
        getgenv().AA_Unified_Loaded = false
        Rayfield:Destroy()
        loadstring(game:HttpGet(GITHUB_RAW_URL .. "?v=" .. tostring(os.time())))()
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
        local activeStage = Config.SummerEnabled and "Summer Event (Summer Hunt)"
            or (Config.MistyEnabled and "Misty Village"
            or (Config.MansionEnabled and "Infinity Mansion"
            or (Config.AutoInventoryPortal and ("Inventory Portal (" .. Config.InventoryPortalType .. ")")
            or (Config.WorldName .. " (Act " .. Config.ActNumber .. ")"))))

        local sent = sendDiscordWebhook(
            "Anime Adventures — Test Alert",
            "Your Discord Webhook is connected and working properly.",
            5793266,
            {
                { name = "Selected Event / Stage", value = activeStage, inline = true },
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
registerTeleportAutoReload()
task.spawn(initCaptchaWatcher)
task.spawn(initMacroRecorderHook)
task.spawn(runLobbyLoop)
task.spawn(runEventsLoop)
task.spawn(runMatchLoop)

Rayfield:LoadConfiguration()
loadMacroFromJSON(Config.SelectedMacroName)
