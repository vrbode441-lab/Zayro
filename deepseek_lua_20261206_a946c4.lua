--[[
    Octavius v29 — Auto Farm for Blox Fruits
    Target: Delta executor on Roblox
    Fixes over v28:
      1.  mob name trimmed after regex extraction (plural matching works)
      2.  accept_quest: no tween, invoke StartQuest directly (CFrame-independent)
      3.  find_prompt_near: uses GetPartBoundsInRadius, finds nested NPCs
      4.  hover restart: if current_target alive but hover_bp nil, re-create
      5.  S.current_quest preserved until turn-in success
      6.  tween_to: skips re-tween if already traveling to same target
      7.  start_hover: cancels active tween first
      8.  get_net: retries every 5s while net_ok is false
      9.  use_skills: skips if any TextBox is focused
      10. farm_step: waits if level == 0 (data not loaded)
      11. turn-in fail counter (3 fails -> abandon, pick new)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")

local MAX_QUEST_RADIUS = 4000
local SKILL_COOLDOWN = 3.5
local EQUIP_THROTTLE = 2.0
local ENEMY_SCAN_THROTTLE = 0.4
local QUEST_ATTEMPT_THROTTLE = 4.0
local ATTACK_RANGE = 18
local HOVER_HEIGHT = 2.5
local ENEMY_FAIL_LIMIT = 10
local BUSO_THROTTLE = 1.5
local NET_RETRY_INTERVAL = 5.0
local TURNIN_FAIL_LIMIT = 3
local TWEEN_RESTART_TOLERANCE = 30

local SEA_IDS = {
    [2753915549] = 1, [85211729168715] = 1,
    [4442272183] = 2, [79091703265657] = 2,
    [7449423635] = 3, [100117331123089] = 3,
}
local CURRENT_SEA = SEA_IDS[game.PlaceId]
if not CURRENT_SEA then
    warn("[Octavius] Unsupported PlaceId:", game.PlaceId)
    return
end

local QUESTS = {
    {0,   "Bandit",             "BanditQuest1", 1, false, CFrame.new(1059, 15, 1550)},
    {10,  "Monkey",             "JungleQuest",   1, false, CFrame.new(-1610, 37, 153)},
    {15,  "Gorilla",            "JungleQuest",   2, false, CFrame.new(-1610, 37, 153)},
    {20,  "Gorilla King",       "JungleQuest",   3, true,  CFrame.new(-1610, 37, 153)},
    {30,  "Pirate",             "PiratePortQuest", 1, false, CFrame.new(-1166, 30, 3840)},
    {40,  "Brute",              "PiratePortQuest", 2, false, CFrame.new(-1166, 30, 3840)},
    {55,  "Chef",               "PiratePortQuest", 3, true,  CFrame.new(-1166, 30, 3840)},
    {60,  "Desert Bandit",      "DesertQuest",   1, false, CFrame.new(896, 12, 4390)},
    {75,  "Desert Officer",     "DesertQuest",   2, false, CFrame.new(896, 12, 4390)},
    {90,  "Snow Bandit",        "SnowQuest",     1, false, CFrame.new(1380, 87, -1290)},
    {100, "Snowman",            "SnowQuest",     2, false, CFrame.new(1380, 87, -1290)},
    {105, "Yeti",               "SnowQuest",     3, true,  CFrame.new(1380, 87, -1290)},
    {120, "Chief Petty Officer","MarineQuest",   1, false, CFrame.new(-4510, 22, 2860)},
    {130, "Vice Admiral",       "MarineQuest",   2, true,  CFrame.new(-4510, 22, 2860)},
    {150, "Sky Bandit",         "SkyQuest",      1, false, CFrame.new(-4850, 717, -1580)},
    {175, "Dark Master",        "SkyQuest",      2, false, CFrame.new(-4850, 717, -1580)},
    {190, "Prisoner",           "PrisonQuest",   1, false, CFrame.new(5310, 21, 475)},
    {210, "Dangerous Prisoner", "PrisonQuest",   2, false, CFrame.new(5310, 21, 475)},
    {220, "Ruthless Prisoner",  "PrisonQuest",   3, false, CFrame.new(5310, 21, 475)},
    {250, "Toga Warrior",       "ColosseumQuest",1, false, CFrame.new(-1440, 20, -2980)},
    {275, "Gladiator",          "ColosseumQuest",2, false, CFrame.new(-1440, 20, -2980)},
    {300, "Military Soldier",   "MagmaQuest",    1, false, CFrame.new(-5240, 21, 8500)},
    {325, "Military Spy",       "MagmaQuest",    2, false, CFrame.new(-5240, 21, 8500)},
    {350, "Magma General",      "MagmaQuest",    3, true,  CFrame.new(-5240, 21, 8500)},
    {375, "Fishman Warrior",    "FishmanQuest",  1, false, CFrame.new(61163, 12, 1820)},
    {400, "Fishman Commando",   "FishmanQuest",  2, false, CFrame.new(61163, 12, 1820)},
    {425, "Fishman Lord",       "FishmanQuest",  3, true,  CFrame.new(61163, 12, 1820)},
    {450, "God's Guard",        "Sky2Quest",     1, false, CFrame.new(-7860, 5590, -1680)},
    {475, "Shanda",             "Sky2Quest",     2, false, CFrame.new(-7860, 5590, -1680)},
    {500, "Sky Warlord",        "Sky2Quest",     3, true,  CFrame.new(-7860, 5590, -1680)},
    {525, "Royal Squad",        "Sky3Quest",     1, false, CFrame.new(-7840, 5610, -2240)},
    {550, "Royal Soldier",      "Sky3Quest",     2, false, CFrame.new(-7840, 5610, -2240)},
    {575, "Lightning God",      "Sky3Quest",     3, true,  CFrame.new(-7840, 5610, -2240)},
    {625, "Galley Pirate",      "FountainQuest", 1, false, CFrame.new(5150, 100, 4100)},
    {650, "Galley Captain",     "FountainQuest", 2, false, CFrame.new(5150, 100, 4100)},
    {675, "Cyborg",             "FountainQuest", 3, true,  CFrame.new(5150, 100, 4100)},
    {700,  "Raider",            "Area1Quest",   1, false, CFrame.new(-175, 50, 4080)},
    {725,  "Mercenary",         "Area1Quest",   2, false, CFrame.new(-175, 50, 4080)},
    {750,  "Diamond",           "Area1Quest",   3, true,  CFrame.new(-175, 50, 4080)},
    {775,  "Swan Pirate",       "Area2Quest",   1, false, CFrame.new(525, 30, 1280)},
    {800,  "Factory Staff",     "Area2Quest",   2, false, CFrame.new(525, 30, 1280)},
    {850,  "Jeremy",            "Area2Quest",   3, true,  CFrame.new(525, 30, 1280)},
    {875,  "Marine Lieutenant", "MarineQuest2", 1, false, CFrame.new(-2440, 73, 4220)},
    {900,  "Marine Captain",    "MarineQuest2", 2, false, CFrame.new(-2440, 73, 4220)},
    {925,  "Orbitus",           "MarineQuest2", 3, true,  CFrame.new(-2440, 73, 4220)},
    {950,  "Zombie",            "GraveyardQuest",1, false, CFrame.new(-5880, 96, 2240)},
    {975,  "Vampire",           "GraveyardQuest",2, false, CFrame.new(-5880, 96, 2240)},
    {1000, "Snow Trooper",      "SnowMountainQuest",1, false, CFrame.new(740, 70, -2860)},
    {1050, "Winter Warrior",    "SnowMountainQuest",2, false, CFrame.new(740, 70, -2860)},
    {1100, "Lab Subordinate",   "HotColdQuest",  1, false, CFrame.new(-5920, 15, -2500)},
    {1125, "Horned Warrior",    "HotColdQuest",  2, false, CFrame.new(-5920, 15, -2500)},
    {1150, "Smoke Admiral",     "HotColdQuest",  3, true,  CFrame.new(-5920, 15, -2500)},
    {1175, "Magma Ninja",       "HotColdQuest",  4, false, CFrame.new(-5920, 15, -2500)},
    {1200, "Lava Pirate",       "HotColdQuest",  5, false, CFrame.new(-5920, 15, -2500)},
    {1250, "Ship Deckhand",     "CursedShipQuest1",1, false, CFrame.new(923, 125, 32886)},
    {1275, "Ship Engineer",     "CursedShipQuest1",2, false, CFrame.new(923, 125, 32886)},
    {1300, "Ship Steward",      "CursedShipQuest2",1, false, CFrame.new(923, 125, 32853)},
    {1325, "Ship Officer",      "CursedShipQuest2",2, false, CFrame.new(923, 125, 32853)},
    {1350, "Arctic Warrior",    "IceQuest",      1, false, CFrame.new(-6509, 89, -133)},
    {1375, "Snow Lurker",       "IceQuest",      2, false, CFrame.new(-6509, 89, -133)},
    {1425, "Sea Soldier",       "ForgottenQuest",1, false, CFrame.new(-3055, 240, -10145)},
    {1450, "Water Fighter",     "ForgottenQuest",2, false, CFrame.new(-3055, 240, -10145)},
    {1500, "Pirate Millionaire","PortQuest",     1, false, CFrame.new(-290, 22, 5550)},
    {1525, "Pistol Billionaire","PortQuest",     2, false, CFrame.new(-290, 22, 5550)},
    {1550, "Stone",             "PortQuest",     3, true,  CFrame.new(-290, 22, 5550)},
    {1575, "Dragon Crew Warrior","HydraQuest",   1, false, CFrame.new(5650, 980, -2820)},
    {1600, "Dragon Crew Archer","HydraQuest",    2, false, CFrame.new(5650, 980, -2820)},
    {1625, "Hydra Enforcer",    "HydraQuest",    3, false, CFrame.new(5650, 980, -2820)},
    {1650, "Venomous Assailant","HydraQuest",    4, false, CFrame.new(5650, 980, -2820)},
    {1675, "Hydra Leader",      "HydraQuest",    5, true,  CFrame.new(5650, 980, -2820)},
    {1700, "Marine Commodore",  "GreatTreeQuest",1, false, CFrame.new(2200, 870, -6560)},
    {1725, "Marine Rear Admiral","GreatTreeQuest",2, false, CFrame.new(2200, 870, -6560)},
    {1750, "Kilo Admiral",      "GreatTreeQuest",3, true,  CFrame.new(2200, 870, -6560)},
    {1775, "Fishman Raider",    "TurtleQuest",   1, false, CFrame.new(-1280, 200, -14300)},
    {1800, "Fishman Captain",   "TurtleQuest",   2, false, CFrame.new(-1280, 200, -14300)},
    {1825, "Forest Pirate",     "TurtleQuest",   3, false, CFrame.new(-1280, 200, -14300)},
    {1850, "Mythological Pirate","TurtleQuest",  4, false, CFrame.new(-1280, 200, -14300)},
    {1875, "Captain Elephant",  "TurtleQuest",   5, true,  CFrame.new(-1280, 200, -14300)},
    {1900, "Jungle Pirate",     "TurtleQuest2",  1, false, CFrame.new(-10980, 330, -10050)},
    {1925, "Musketeer Pirate",  "TurtleQuest2",  2, false, CFrame.new(-10980, 330, -10050)},
    {1950, "Beautiful Pirate",  "TurtleQuest2",  3, true,  CFrame.new(-10980, 330, -10050)},
    {1975, "Reborn Skeleton",   "HauntedQuest1", 1, false, CFrame.new(-9520, 140, 6070)},
    {2000, "Living Zombie",     "HauntedQuest1", 2, false, CFrame.new(-9520, 140, 6070)},
    {2025, "Demonic Soul",      "HauntedQuest1", 3, false, CFrame.new(-9520, 140, 6070)},
    {2050, "Possessed Mummy",   "HauntedQuest1", 4, false, CFrame.new(-9520, 140, 6070)},
    {2075, "Peanut Scout",      "TreatsQuest",   1, false, CFrame.new(-1930, 40, -10220)},
    {2100, "Peanut President",  "TreatsQuest",   2, false, CFrame.new(-1930, 40, -10220)},
    {2125, "Ice Cream Chef",    "TreatsQuest",   3, false, CFrame.new(-1930, 40, -10220)},
    {2150, "Ice Cream Commander","TreatsQuest",  4, false, CFrame.new(-1930, 40, -10220)},
    {2175, "Cake Queen",        "TreatsQuest",   5, true,  CFrame.new(-1930, 40, -10220)},
    {2200, "Cookie Crafter",    "TreatsQuest2",  1, false, CFrame.new(-1920, 100, -10700)},
    {2225, "Cake Guard",        "TreatsQuest2",  2, false, CFrame.new(-1920, 100, -10700)},
    {2250, "Baking Staff",      "TreatsQuest2",  3, false, CFrame.new(-1920, 100, -10700)},
    {2275, "Head Baker",        "TreatsQuest2",  4, false, CFrame.new(-1920, 100, -10700)},
    {2300, "Cocoa Warrior",     "TreatsQuest3",  1, false, CFrame.new(-1920, 100, -10700)},
    {2325, "Chocolate Bar Battler","TreatsQuest3",2, false, CFrame.new(-1920, 100, -10700)},
    {2350, "Sweet Thief",       "TreatsQuest3",  3, false, CFrame.new(-1920, 100, -10700)},
    {2375, "Candy Rebel",       "TreatsQuest3",  4, false, CFrame.new(-1920, 100, -10700)},
    {2400, "Candy Pirate",      "TreatsQuest3",  5, false, CFrame.new(-1920, 100, -10700)},
    {2425, "Snow Demon",        "TreatsQuest3",  6, false, CFrame.new(-1920, 100, -10700)},
    {2450, "Isle Outlaw",       "TikiQuest1",    1, false, CFrame.new(-16500, 60, -200)},
    {2475, "Island Boy",        "TikiQuest1",    2, false, CFrame.new(-16500, 60, -200)},
    {2500, "Sun-kissed Warrior","TikiQuest1",    3, false, CFrame.new(-16500, 60, -200)},
    {2525, "Isle Champion",     "TikiQuest2",    1, false, CFrame.new(-16500, 60, -200)},
    {2550, "Serpent Hunter",    "TikiQuest2",    2, false, CFrame.new(-16500, 60, -200)},
    {2575, "Skull Slayer",      "TikiQuest3",    1, false, CFrame.new(-16500, 60, -200)},
    {2600, "Reef Bandit",       "SubmergedQuest",1, false, CFrame.new(-11000, -200, -12000)},
    {2625, "Coral Pirate",      "SubmergedQuest",2, false, CFrame.new(-11000, -200, -12000)},
    {2650, "Sea Chanter",       "SubmergedQuest",3, false, CFrame.new(-11000, -200, -12000)},
    {2675, "Ocean Prophet",     "SubmergedQuest",4, false, CFrame.new(-11000, -200, -12000)},
    {2700, "High Disciple",     "SubmergedQuest",5, false, CFrame.new(-11000, -200, -12000)},
    {2725, "Grand Devotee",     "SubmergedQuest",6, false, CFrame.new(-11000, -200, -12000)},
}

local S = {
    gen = 0,
    running = false,
    current_quest = nil,
    current_target = nil,
    hover_bp = nil,
    tween = nil,
    travel_target = nil,
    net_attack = nil,
    net_hit = nil,
    net_comm = nil,
    net_ok = false,
    last_net_try = 0,
    last_attack = 0,
    last_equip = 0,
    last_buso = 0,
    cached_enemy = nil,
    cached_enemy_time = 0,
    enemy_fail_count = 0,
    turnin_fail_count = 0,
    attack_gap = 0.15,
    current_sea = CURRENT_SEA,
    status = "جاهز",
    combat_status = "—",
}

local function get_char() return player.Character end
local function get_hrp()
    local c = get_char()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function get_hum()
    local c = get_char()
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function get_level()
    local d = player:FindFirstChild("Data")
    if d and d:FindFirstChild("Level") then return d.Level.Value end
    local ls = player:FindFirstChild("leaderstats")
    if ls and ls:FindFirstChild("Level") then return ls.Level.Value end
    return player:GetAttribute("Level") or 0
end
local function get_quest_title()
    local main = PlayerGui:FindFirstChild("Main")
    if not main then return "" end
    local quest = main:FindFirstChild("Quest")
    if not quest then return "" end
    local container = quest:FindFirstChild("Container")
    if not container then return "" end
    local qt = container:FindFirstChild("QuestTitle")
    if not qt then return "" end
    local title = qt:FindFirstChild("Title")
    return title and title.Text or ""
end
local function get_comm()
    if S.net_comm and S.net_comm.Parent then return S.net_comm end
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if remotes then
        local c = remotes:FindFirstChild("CommF_")
        if c then S.net_comm = c end
    end
    return S.net_comm
end
local function get_net(force)
    if S.net_ok and not force then return end
    local now = tick()
    if not force and (now - S.last_net_try) < NET_RETRY_INTERVAL then return end
    S.last_net_try = now
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    if net then
        S.net_attack = net:FindFirstChild("RE/RegisterAttack") or net:FindFirstChild("RegisterAttack")
        S.net_hit = net:FindFirstChild("RE/RegisterHit") or net:FindFirstChild("RegisterHit")
    end
    S.net_ok = S.net_attack ~= nil and S.net_hit ~= nil
    S.combat_status = S.net_ok and "RegisterHit ✓" or "Activate only"
end
local function get_ping()
    local ok, ping = pcall(function()
        return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    return ok and ping or 100
end

local UI = {}
local function set_status(s)
    S.status = s
    if UI.status_label then UI.status_label.Text = "الحالة: " .. s end
end

-- ===== UI =====
local function make_ui()
    local existing = PlayerGui:FindFirstChild("OctaviusUI")
    if existing then existing:Destroy() end
    local screen = Instance.new("ScreenGui")
    screen.Name = "OctaviusUI"
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 370, 0, 440)
    main.Position = UDim2.new(0.5, -185, 0.5, -220)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    main.BorderSizePixel = 0
    main.Active = true
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 12); corner.Parent = main
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(40, 100, 220); stroke.Thickness = 1; stroke.Transparency = 0.5; stroke.Parent = main

    local title = Instance.new("Frame")
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    title.BorderSizePixel = 0
    local tcorner = Instance.new("UICorner"); tcorner.CornerRadius = UDim.new(0, 12); tcorner.Parent = title
    title.Parent = main

    local title_text = Instance.new("TextLabel")
    title_text.Size = UDim2.new(1, -110, 1, 0)
    title_text.Position = UDim2.new(0, 16, 0, 0)
    title_text.BackgroundTransparency = 1
    title_text.Text = "Octavius — Auto Farm"
    title_text.TextColor3 = Color3.fromRGB(220, 230, 255)
    title_text.TextXAlignment = Enum.TextXAlignment.Left
    title_text.Font = Enum.Font.GothamBold
    title_text.TextSize = 16
    title_text.Parent = title

    local function mkbtn(text, x, color)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 26, 0, 26)
        b.Position = UDim2.new(1, x, 0, 7)
        b.BackgroundColor3 = color
        b.BorderSizePixel = 0
        b.Text = text
        b.TextColor3 = Color3.fromRGB(240, 240, 245)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = b
        b.Parent = title
        return b
    end
    local btn_hide = mkbtn("X", -34, Color3.fromRGB(200, 60, 60))
    local btn_min = mkbtn("−", -66, Color3.fromRGB(60, 60, 80))

    local status = Instance.new("Frame")
    status.Size = UDim2.new(1, -32, 0, 140)
    status.Position = UDim2.new(0, 16, 0, 52)
    status.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
    status.BorderSizePixel = 0
    local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0, 8); sc.Parent = status
    status.Parent = main

    local function mklabel(name, y, color)
        local l = Instance.new("TextLabel")
        l.Name = name
        l.Size = UDim2.new(1, -24, 0, 22)
        l.Position = UDim2.new(0, 12, 0, y)
        l.BackgroundTransparency = 1
        l.TextColor3 = color or Color3.fromRGB(200, 210, 230)
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Font = Enum.Font.Gotham
        l.TextSize = 14
        l.Parent = status
        return l
    end
    UI.level_label = mklabel("Level", 8, Color3.fromRGB(150, 200, 255))
    UI.quest_label = mklabel("Quest", 34, Color3.fromRGB(200, 210, 230))
    UI.status_label = mklabel("Status", 60, Color3.fromRGB(180, 230, 180))
    UI.combat_label = mklabel("Combat", 86, Color3.fromRGB(230, 180, 150))
    UI.level_label.Text = "المستوى: —"
    UI.quest_label.Text = "المهمة: —"
    UI.status_label.Text = "الحالة: جاهز"
    UI.combat_label.Text = "الكومبات: —"

    local mainbtn = Instance.new("TextButton")
    mainbtn.Size = UDim2.new(1, -32, 0, 54)
    mainbtn.Position = UDim2.new(0, 16, 0, 204)
    mainbtn.BackgroundColor3 = Color3.fromRGB(40, 180, 100)
    mainbtn.BorderSizePixel = 0
    mainbtn.Text = "بدء"
    mainbtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    mainbtn.Font = Enum.Font.GothamBold
    mainbtn.TextSize = 20
    local mc = Instance.new("UICorner"); mc.CornerRadius = UDim.new(0, 8); mc.Parent = mainbtn
    mainbtn.Parent = main
    UI.main_btn = mainbtn

    local diag = Instance.new("TextButton")
    diag.Size = UDim2.new(1, -32, 0, 36)
    diag.Position = UDim2.new(0, 16, 0, 268)
    diag.BackgroundColor3 = Color3.fromRGB(40, 60, 120)
    diag.BorderSizePixel = 0
    diag.Text = "تشخيص"
    diag.TextColor3 = Color3.fromRGB(220, 230, 255)
    diag.Font = Enum.Font.GothamBold
    diag.TextSize = 14
    local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(0, 8); dc.Parent = diag
    diag.Parent = main

    local footer = Instance.new("TextLabel")
    footer.Size = UDim2.new(1, -32, 0, 30)
    footer.Position = UDim2.new(0, 16, 1, -42)
    footer.BackgroundTransparency = 1
    footer.Text = "Octavius v29 — Delta"
    footer.TextColor3 = Color3.fromRGB(100, 110, 140)
    footer.Font = Enum.Font.Gotham
    footer.TextSize = 11
    footer.TextXAlignment = Enum.TextXAlignment.Center
    footer.Parent = main

    local restore = Instance.new("TextButton")
    restore.Size = UDim2.new(0, 44, 0, 44)
    restore.Position = UDim2.new(0, 16, 0.5, -22)
    restore.BackgroundColor3 = Color3.fromRGB(40, 100, 220)
    restore.BorderSizePixel = 0
    restore.Text = "⊕"
    restore.TextColor3 = Color3.fromRGB(255, 255, 255)
    restore.Font = Enum.Font.GothamBold
    restore.TextSize = 22
    restore.Visible = false
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 22); rc.Parent = restore
    restore.Parent = screen

    screen.Parent = PlayerGui
    UI.frame = main
    UI.restore = restore

    local dragging, drag_start, start_pos = false, nil, nil
    title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; drag_start = input.Position; start_pos = main.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - drag_start
            main.Position = UDim2.new(start_pos.X.Scale, start_pos.X.Offset + delta.X, start_pos.Y.Scale, start_pos.Y.Offset + delta.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    btn_hide.MouseButton1Click:Connect(function() main.Visible = false; restore.Visible = true end)
    restore.MouseButton1Click:Connect(function() main.Visible = true; restore.Visible = false end)

    local minimized = false
    btn_min.MouseButton1Click:Connect(function()
        minimized = not minimized
        status.Visible = not minimized
        mainbtn.Visible = not minimized
        diag.Visible = not minimized
        footer.Visible = not minimized
        main.Size = minimized and UDim2.new(0, 370, 0, 40) or UDim2.new(0, 370, 0, 440)
    end)

    diag.MouseButton1Click:Connect(function()
        get_net(true)
        UI.combat_label.Text = string.format(
            "Sea:%d Lv:%d Net:%s Tgt:%s",
            S.current_sea, get_level(),
            S.net_ok and "OK" or "FALLBACK",
            S.current_target and S.current_target.model.Name or "none"
        )
    end)
end

-- ===== QUEST LOGIC =====
local function quest_sea(q)
    if q[1] < 700 then return 1 end
    if q[1] < 1500 then return 2 end
    return 3
end

local function get_quest_for_level()
    local lvl = get_level()
    if lvl < 1 then return nil end
    local best = nil
    for _, q in ipairs(QUESTS) do
        if q[1] <= lvl and not q[5] and quest_sea(q) == S.current_sea then
            if not best or q[1] > best[1] then best = q end
        end
    end
    return best
end

local function abandon_quest()
    local comm = get_comm()
    if comm then pcall(function() comm:InvokeServer("AbandonQuest") end) end
end

local function wait_near(pos, radius, timeout)
    local t0 = tick()
    while tick() - t0 < timeout do
        if not S.running then return false end
        local hrp = get_hrp()
        if hrp and (hrp.Position - pos).Magnitude < radius then return true end
        task.wait(0.1)
    end
    return false
end

local function cancel_tween()
    if S.tween then pcall(function() S.tween:Cancel() end) S.tween = nil end
    S.travel_target = nil
end

local function tween_to(target_pos, distance)
    local hrp = get_hrp()
    if not hrp then return end
    if S.tween and S.travel_target and (S.travel_target - target_pos).Magnitude < TWEEN_RESTART_TOLERANCE then
        local state = S.tween.PlaybackState
        if state == Enum.PlaybackState.Playing then return end
    end
    cancel_tween()
    local dist = distance or (hrp.Position - target_pos).Magnitude
    if dist < 5 then return end
    local speed = dist > 4000 and 400 or 280
    S.travel_target = target_pos
    S.tween = TweenService:Create(hrp, TweenInfo.new(dist / speed, Enum.EasingStyle.Linear), {CFrame = CFrame.new(target_pos)})
    S.tween:Play()
end

local function request_entrance(pos)
    local comm = get_comm()
    if comm then pcall(function() comm:InvokeServer("requestEntrance", pos) end) end
end

local function accept_quest(q)
    if not q then return false end
    local comm = get_comm()
    if not comm then set_status("CommF_ مش موجود"); return false end
    abandon_quest()
    task.wait(0.7)
    for attempt = 1, 2 do
        if not S.running then return false end
        pcall(function() comm:InvokeServer("StartQuest", q[3], q[4]) end)
        task.wait(0.9)
        local after = get_quest_title()
        if after ~= "" and after:find("Defeat", 1, true) and not after:find("Defeat 1 ", 1, true) then
            return true
        end
        task.wait(0.4)
    end
    return false
end

-- ===== TRACKER =====
local function name_matches(model_name, target)
    local mn = model_name:lower()
    local tn = target:lower()
    if mn:find(tn, 1, true) then return true end
    if tn:sub(-1) == "s" then
        if mn:find(tn:sub(1, -2), 1, true) then return true end
    else
        if mn:find(tn .. "s", 1, true) then return true end
    end
    return false
end

local function find_quest_enemy(mob_name)
    local now = tick()
    if S.cached_enemy and (now - S.cached_enemy_time) < ENEMY_SCAN_THROTTLE then
        local m = S.cached_enemy.model
        if m and m.Parent and name_matches(m.Name, mob_name) then
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Parent and h.Health > 0 then return S.cached_enemy end
        end
        S.cached_enemy = nil
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local hrp = get_hrp()
    if not hrp then return nil end
    local best, best_dist = nil, math.huge
    for _, model in ipairs(enemies:GetChildren()) do
        if name_matches(model.Name, mob_name) then
            local hum = model:FindFirstChildOfClass("Humanoid")
            local root = model:FindFirstChild("HumanoidRootPart")
            local head = model:FindFirstChild("Head")
            if hum and hum.Parent and hum.Health > 0 and root and head then
                local d = (root.Position - hrp.Position).Magnitude
                if d < best_dist and d < MAX_QUEST_RADIUS then
                    best_dist = d
                    best = {model = model, hum = hum, root = root, head = head}
                end
            end
        end
    end
    S.cached_enemy = best
    S.cached_enemy_time = now
    return best
end

-- ===== HOVER =====
local function stop_hover()
    if S.hover_bp then
        pcall(function() S.hover_bp:Destroy() end)
        S.hover_bp = nil
    end
end

local function start_hover(target)
    cancel_tween()
    stop_hover()
    if not target or not target.root or not target.head then return end
    local hrp = get_hrp()
    if not hrp then return end
    local bp = Instance.new("BodyPosition")
    bp.Name = "OctaviusHover"
    bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bp.P = 15000
    bp.D = 500
    bp.Position = target.head.Position + Vector3.new(0, HOVER_HEIGHT, 0)
    bp.Parent = hrp
    S.hover_bp = bp
end

local function update_hover()
    if not S.hover_bp or not S.current_target then return end
    local head = S.current_target.head
    if not head or not head.Parent then stop_hover(); return end
    if S.hover_bp.Position.Magnitude < 2 then stop_hover(); return end
    S.hover_bp.Position = head.Position + Vector3.new(0, HOVER_HEIGHT, 0)
end

-- ===== COMBAT =====
local WEAPON_PRIORITY = {
    ["godhuman"] = 10, ["sanguine art"] = 9, ["superhuman"] = 8,
    ["death step"] = 7, ["sharkman karate"] = 6, ["electric claw"] = 5,
    ["dragon talon"] = 4, ["combat"] = 1,
}

local function is_melee(tool)
    if not tool or not tool:IsA("Tool") then return false end
    local n = tool.Name:lower()
    if WEAPON_PRIORITY[n] then return true end
    local wt = tostring(tool:GetAttribute("WeaponType") or tool.ToolTip or ""):lower()
    return wt == "melee" or wt == "fighting style" or wt:find("sword", 1, true) ~= nil or wt:find("blade", 1, true) ~= nil
end

local function get_best_weapon()
    local char = get_char()
    if not char then return nil end
    local backpack = player:FindFirstChild("Backpack")
    local pool = {}
    for _, c in ipairs(char:GetChildren()) do if c:IsA("Tool") then table.insert(pool, c) end end
    if backpack then
        for _, c in ipairs(backpack:GetChildren()) do if c:IsA("Tool") then table.insert(pool, c) end end
    end
    local best, best_pri = nil, 0
    for _, t in ipairs(pool) do
        if is_melee(t) then
            local p = WEAPON_PRIORITY[t.Name:lower()] or 0.5
            if p > best_pri then best, best_pri = t, p end
        end
    end
    return best
end

local function equip_weapon()
    local now = tick()
    if now - S.last_equip < EQUIP_THROTTLE then return end
    local hum = get_hum()
    local char = get_char()
    if not hum or not char then return end
    local current = char:FindFirstChildOfClass("Tool")
    local best = get_best_weapon()
    if not best then return end
    if current == best then return end
    S.last_equip = now
    local was_equipped = (best.Parent == char)
    pcall(function() hum:EquipTool(best) end)
    if not was_equipped then
        S.last_attack = math.max(S.last_attack, now + 0.08)
    end
end

local function ensure_buso()
    local now = tick()
    if now - S.last_buso < BUSO_THROTTLE then return end
    S.last_buso = now
    local comm = get_comm()
    if comm then pcall(function() comm:InvokeServer("Buso") end) end
end

local function register_attack()
    if not S.net_attack then return end
    pcall(function() S.net_attack:FireServer(0.02) end)
end
local function register_hit(t)
    if not S.net_hit or not t then return end
    pcall(function() S.net_hit:FireServer(t.hum, {t.root}) end)
end
local function activate_tool()
    local char = get_char()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
end
local function virtual_click()
    pcall(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(center)
        VirtualUser:Button1Up(center)
    end)
end
local function animation_cancel()
    local hum = get_hum()
    if not hum then return end
    local animator = hum:FindFirstChildOfClass("Animator")
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if track.Priority == Enum.AnimationPriority.Action then
                pcall(function() track:Stop() end)
            end
        end
    end
end
local function use_skills()
    if UserInputService:GetFocusedTextBox() then return end
    for _, key in ipairs({"z", "x", "c", "v", "f"}) do
        if not S.running then return end
        pcall(function() keypress(key) end)
        task.wait(0.03)
        pcall(function() keyrelease(key) end)
        task.wait(0.02)
    end
end

local function combat_tick()
    if not S.running or not S.current_target then return end
    local t = S.current_target
    if not t.root or not t.root.Parent or not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
    local hrp = get_hrp()
    if not hrp then return end
    if (hrp.Position - t.root.Position).Magnitude > ATTACK_RANGE then return end
    local now = tick()
    if now - S.last_attack < S.attack_gap then return end
    S.last_attack = now

    equip_weapon()
    ensure_buso()
    animation_cancel()
    register_attack()
    task.delay(0.02, function()
        if not S.running then return end
        if S.current_target ~= t then return end
        if not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
        register_hit(t)
        activate_tool()
        virtual_click()
    end)
end

-- ===== PROMPT SEARCH =====
local function find_prompt_near(pos, radius)
    local ok, parts = pcall(function()
        return workspace:GetPartBoundsInRadius(pos, radius)
    end)
    if not ok or not parts then return nil end
    local seen = {}
    for _, part in ipairs(parts) do
        local model = part.Parent
        local depth = 0
        while model and depth < 5 do
            if model:IsA("Model") and not seen[model] then
                seen[model] = true
                local pp = model:FindFirstChildWhichIsA("ProximityPrompt", false)
                if not pp then
                    for _, pname in ipairs({"Head", "HumanoidRootPart", "Torso", "UpperTorso"}) do
                        local p = model:FindFirstChild(pname)
                        if p then
                            pp = p:FindFirstChildWhichIsA("ProximityPrompt", false)
                            if pp then break end
                        end
                    end
                end
                if pp then
                    local at = string.lower(pp.ActionText or "")
                    local ot = string.lower(pp.ObjectText or "")
                    if model:FindFirstChildOfClass("Humanoid") or at:find("talk") or at:find("quest") or ot:find("talk") or ot:find("quest") then
                        return pp
                    end
                end
            end
            model = model.Parent
            depth = depth + 1
        end
    end
    return nil
end

-- ===== MAIN FARM STEP =====
local function farm_step()
    if not S.running then return end
    local lvl = get_level()
    if UI.level_label then UI.level_label.Text = "المستوى: " .. tostring(lvl) end
    if lvl < 1 then
        set_status("انتظار تحميل اللفل")
        return
    end

    local title = get_quest_title()
    local is_boss = title:find("Defeat 1 ", 1, true) ~= nil

    if title == "" or is_boss then
        S.current_target = nil
        S.cached_enemy = nil
        stop_hover()
        local q = get_quest_for_level()
        if not q then
            set_status("مفيش كويست مناسب — غيّر Sea")
            return
        end
        set_status("قبول مهمة: " .. q[2])
        if not accept_quest(q) then
            set_status("فشل القبول — إعادة")
            task.wait(QUEST_ATTEMPT_THROTTLE)
            return
        end
        S.current_quest = q
        S.enemy_fail_count = 0
        S.turnin_fail_count = 0
        if UI.quest_label then UI.quest_label.Text = "المهمة: " .. q[2] end
        task.wait(0.4)
        return
    end

    if title:find("Return to", 1, true) then
        if not S.current_quest then
            set_status("مهمة مكتملة — إعادة اختيار")
            S.turnin_fail_count = S.turnin_fail_count + 1
            if S.turnin_fail_count > TURNIN_FAIL_LIMIT then
                set_status("turn-in فشل 3 مرات — إلغاء")
                abandon_quest()
                S.turnin_fail_count = 0
            end
            return
        end
        set_status("تسليم المهمة")
        stop_hover()
        S.current_target = nil
        S.cached_enemy = nil
        local q = S.current_quest
        tween_to(q[6].Position, nil)
        wait_near(q[6].Position, 30, 6)
        local hrp = get_hrp()
        local prompted = false
        if hrp then
            local pp = find_prompt_near(hrp.Position, 40)
            if pp then
                pcall(function()
                    pp:InputHoldBegin()
                    task.wait(0.35)
                    pp:InputHoldEnd()
                end)
                prompted = true
            end
        end
        task.wait(1.5)
        if prompted then
            S.current_quest = nil
            S.turnin_fail_count = 0
        else
            S.turnin_fail_count = S.turnin_fail_count + 1
            if S.turnin_fail_count > TURNIN_FAIL_LIMIT then
                set_status("prompt مش موجود — إلغاء")
                abandon_quest()
                S.current_quest = nil
                S.turnin_fail_count = 0
            end
        end
        return
    end

    if not S.current_target
        or not S.current_target.root or not S.current_target.root.Parent
        or not S.current_target.hum or not S.current_target.hum.Parent
        or S.current_target.hum.Health <= 0 then
        if S.current_target then
            S.current_target = nil
            stop_hover()
        end
        local q = S.current_quest
        if not q then return end
        local mob_raw = title:match("Defeat %d+ ([%a%s'%-]+) %(")
        local mob = mob_raw and mob_raw:match("^%s*(.-)%s*$") or q[2]
        local target = find_quest_enemy(mob)
        if target then
            S.current_target = target
            S.enemy_fail_count = 0
            start_hover(target)
            set_status("قتال: " .. target.model.Name)
        else
            S.enemy_fail_count = (S.enemy_fail_count or 0) + 1
            if S.enemy_fail_count > ENEMY_FAIL_LIMIT then
                set_status("لا يوجد وحش — إلغاء وإعادة")
                abandon_quest()
                S.current_quest = nil
                S.current_target = nil
                S.cached_enemy = nil
                S.enemy_fail_count = 0
                task.wait(QUEST_ATTEMPT_THROTTLE)
                return
            end
            set_status("التوجه لمنطقة المهمة")
            local hrp = get_hrp()
            if hrp and q then
                local dist = (hrp.Position - q[6].Position).Magnitude
                if dist > 10000 then
                    request_entrance(q[6].Position)
                    task.wait(1.2)
                end
                tween_to(q[6].Position, dist)
            end
        end
        return
    end

    if not S.hover_bp then
        start_hover(S.current_target)
    end
    update_hover()
end

-- ===== START / STOP =====
local function start()
    S.gen = S.gen + 1
    S.running = true
    S.last_attack = 0
    S.last_buso = 0
    S.enemy_fail_count = 0
    S.turnin_fail_count = 0
    S.attack_gap = math.clamp(get_ping() / 1000 * 2, 0.11, 0.3)
    get_net(true)
    ensure_buso()
    set_status("شغال")
    UI.main_btn.Text = "إيقاف"
    UI.main_btn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    UI.combat_label.Text = "الكومبات: " .. S.combat_status

    local my_gen = S.gen

    task.spawn(function()
        while S.running and S.gen == my_gen do
            local ok, err = pcall(farm_step)
            if not ok then warn("[Octavius] farm_step:", err) end
            task.wait(0.5)
        end
    end)

    task.spawn(function()
        while S.running and S.gen == my_gen do
            local ok, err = pcall(combat_tick)
            if not ok then warn("[Octavius] combat:", err) end
            task.wait(0.05)
        end
    end)

    task.spawn(function()
        while S.running and S.gen == my_gen do
            if S.current_target and S.current_target.hum and S.current_target.hum.Health > 0 then
                pcall(use_skills)
            end
            task.wait(SKILL_COOLDOWN)
        end
    end)

    task.spawn(function()
        while S.running and S.gen == my_gen do
            if not S.net_ok then get_net(true) end
            task.wait(NET_RETRY_INTERVAL)
        end
    end)
end

local function stop()
    S.gen = S.gen + 1
    S.running = false
    stop_hover()
    cancel_tween()
    S.current_target = nil
    S.cached_enemy = nil
    S.enemy_fail_count = 0
    set_status("متوقف")
    UI.main_btn.Text = "بدء"
    UI.main_btn.BackgroundColor3 = Color3.fromRGB(40, 180, 100)
end

-- ===== BOOT =====
make_ui()
get_net(true)
get_comm()

UI.main_btn.MouseButton1Click:Connect(function()
    if S.running then stop() else start() end
end)

RunService.RenderStepped:Connect(function()
    if S.running and S.current_target then
        if not S.hover_bp then
            pcall(function() start_hover(S.current_target) end)
        else
            local ok = pcall(update_hover)
            if not ok then stop_hover() end
        end
    end
end)

player.CharacterAdded:Connect(function()
    task.wait(1)
    S.current_target = nil
    S.cached_enemy = nil
    stop_hover()
    cancel_tween()
end)

set_status("جاهز — Sea " .. tostring(S.current_sea))