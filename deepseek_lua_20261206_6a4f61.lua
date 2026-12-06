--[[
    Octavius FINAL v4 — Blox Fruits Auto Farm
    Target: Delta executor (mobile/PC)

    Fixes over v3:
      1. Giver captured BEFORE accept (not "nearest after")
      2. get_quest_title reads text even if Quest UI not visible
      3. do_turn_in: 60s travel timeout
      4. is_return_title: adds "Talk to" and "Go back"
      5. accept_quest: fail counter, skips quest after 3 fails
      6. Quest selection: max ±150 level gap
      7. attack_gap cached 2s
      8. Forward declarations for populate_tools/stop/start
      9. Sea progression warning (lv 700+ in Sea 1, lv 1500+ in Sea 2)
      10. Turn-in fail: blacklist giver 60s, clear current_giver
]]

local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local function get_gui_parent()
    local ok, hui = pcall(function() return gethui() end)
    if ok and hui then return hui, "gethui" end
    local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and cg then
        local t = Instance.new("ScreenGui")
        t.Name = "OctTest"
        local tok = pcall(function() t.Parent = cg end)
        t:Destroy()
        if tok then return cg, "CoreGui" end
    end
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then
        local ok3, pg2 = pcall(function() return LP:WaitForChild("PlayerGui", 8) end)
        if ok3 and pg2 then pg = pg2 end
    end
    if pg then return pg, "PlayerGui" end
    return nil, "none"
end

local gui_parent, parent_name = get_gui_parent()

local boot_screen = Instance.new("ScreenGui")
boot_screen.Name = "OctaviusBoot"
boot_screen.ResetOnSpawn = false
boot_screen.IgnoreGuiInset = true
boot_screen.DisplayOrder = 999999
if gui_parent then boot_screen.Parent = gui_parent end

local boot_label = Instance.new("TextLabel")
boot_label.Size = UDim2.new(0, 320, 0, 90)
boot_label.Position = UDim2.new(0.5, -160, 0, 20)
boot_label.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
boot_label.BackgroundTransparency = 0.15
boot_label.BorderSizePixel = 0
boot_label.TextColor3 = Color3.fromRGB(220, 230, 255)
boot_label.Font = Enum.Font.GothamBold
boot_label.TextSize = 13
boot_label.TextWrapped = true
boot_label.Text = "Octavius v4\nجاري التحميل...\nUI parent: " .. tostring(parent_name)
boot_label.Parent = boot_screen
local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(0, 10)
bc.Parent = boot_label

local function boot_err(msg)
    boot_label.Text = "Octavius ERROR:\n" .. tostring(msg)
    boot_label.TextColor3 = Color3.fromRGB(255, 120, 120)
    warn("[Octavius] " .. tostring(msg))
end

if not gui_parent then
    boot_err("Delta لا يسمح بأي GUI parent")
    return
end

local ok_main, main_err = pcall(function()

local RS                  = game:GetService("ReplicatedStorage")
local TweenService        = game:GetService("TweenService")
local UserInputService    = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Stats               = game:GetService("Stats")

local VirtualUser
pcall(function() VirtualUser = game:GetService("VirtualUser") end)

local SEA_IDS = {
    [2753915549] = 1, [85211729168715] = 1,
    [4442272183] = 2, [79091703265657] = 2,
    [7449423635] = 3, [100117331123089] = 3,
}
local CURRENT_SEA = SEA_IDS[game.PlaceId]

local Remotes = RS:FindFirstChild("Remotes")
local CommF = Remotes and Remotes:FindFirstChild("CommF_")

local Net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
local RegisterAttack = Net and (Net:FindFirstChild("RE/RegisterAttack") or Net:FindFirstChild("RegisterAttack"))
local RegisterHit    = Net and (Net:FindFirstChild("RE/RegisterHit") or Net:FindFirstChild("RegisterHit"))

local MAX_ENEMY_DIST = 8000
local ENEMY_FAIL_LIMIT = 15
local TURNIN_FAIL_LIMIT = 5
local TURNIN_TRAVEL_TIMEOUT = 60
local QUEST_ACCEPT_THROTTLE = 3
local TITLE_LOST_TOLERANCE = 8
local ABANDONED_TTL = 600
local ACCEPT_FAIL_LIMIT = 3
local GIVER_BLACKLIST_TIME = 60
local MAX_LEVEL_GAP = 150
local ATTACK_GAP_CACHE = 2

local QUESTS = {
    {min=0,   max=9,   mob="Bandit",             quest="BanditQuest1",    idx=1, aliases={"BanditQuest1"}},
    {min=10,  max=14,  mob="Monkey",             quest="JungleQuest",     idx=1, aliases={"JungleQuest"}},
    {min=15,  max=29,  mob="Gorilla",            quest="JungleQuest",     idx=2, aliases={"JungleQuest"}},
    {min=20,  max=20,  mob="Gorilla King",       quest="JungleQuest",     idx=3, boss=true, aliases={"JungleQuest"}},
    {min=30,  max=39,  mob="Pirate",             quest="PiratePortQuest", idx=1, aliases={"PiratePortQuest","BuggyQuest1"}},
    {min=40,  max=54,  mob="Brute",              quest="PiratePortQuest", idx=2, aliases={"PiratePortQuest","BuggyQuest1"}},
    {min=55,  max=55,  mob="Chef",               quest="PiratePortQuest", idx=3, boss=true, aliases={"PiratePortQuest","BuggyQuest1"}},
    {min=60,  max=74,  mob="Desert Bandit",      quest="DesertQuest",     idx=1, aliases={"DesertQuest"}},
    {min=75,  max=89,  mob="Desert Officer",     quest="DesertQuest",     idx=2, aliases={"DesertQuest"}},
    {min=90,  max=99,  mob="Snow Bandit",        quest="SnowQuest",       idx=1, aliases={"SnowQuest"}},
    {min=100, max=104, mob="Snowman",            quest="SnowQuest",       idx=2, aliases={"SnowQuest"}},
    {min=105, max=105, mob="Yeti",               quest="SnowQuest",       idx=3, boss=true, aliases={"SnowQuest"}},
    {min=120, max=129, mob="Chief Petty Officer",quest="MarineQuest",     idx=1, aliases={"MarineQuest","MarineQuest2"}},
    {min=130, max=130, mob="Vice Admiral",       quest="MarineQuest",     idx=2, boss=true, aliases={"MarineQuest","MarineQuest2"}},
    {min=150, max=174, mob="Sky Bandit",         quest="SkyQuest",        idx=1, aliases={"SkyQuest"}},
    {min=175, max=189, mob="Dark Master",        quest="SkyQuest",        idx=2, aliases={"SkyQuest"}},
    {min=190, max=209, mob="Prisoner",           quest="PrisonQuest",     idx=1, aliases={"PrisonQuest","PrisonerQuest"}},
    {min=210, max=219, mob="Dangerous Prisoner", quest="PrisonQuest",     idx=2, aliases={"PrisonQuest","PrisonerQuest"}},
    {min=220, max=249, mob="Ruthless Prisoner",  quest="PrisonQuest",     idx=3, aliases={"PrisonQuest","PrisonerQuest"}},
    {min=250, max=274, mob="Toga Warrior",       quest="ColosseumQuest",  idx=1, aliases={"ColosseumQuest"}},
    {min=275, max=299, mob="Gladiator",          quest="ColosseumQuest",  idx=2, aliases={"ColosseumQuest"}},
    {min=300, max=324, mob="Military Soldier",   quest="MagmaQuest",      idx=1, aliases={"MagmaQuest"}},
    {min=325, max=349, mob="Military Spy",       quest="MagmaQuest",      idx=2, aliases={"MagmaQuest"}},
    {min=350, max=350, mob="Magma General",      quest="MagmaQuest",      idx=3, boss=true, aliases={"MagmaQuest"}},
    {min=375, max=399, mob="Fishman Warrior",    quest="FishmanQuest",    idx=1, aliases={"FishmanQuest"}},
    {min=400, max=424, mob="Fishman Commando",   quest="FishmanQuest",    idx=2, aliases={"FishmanQuest"}},
    {min=425, max=425, mob="Fishman Lord",       quest="FishmanQuest",    idx=3, boss=true, aliases={"FishmanQuest"}},
    {min=450, max=474, mob="God's Guard",        quest="Sky2Quest",       idx=1, aliases={"Sky2Quest","SkylandsQuest"}},
    {min=475, max=499, mob="Shanda",             quest="Sky2Quest",       idx=2, aliases={"Sky2Quest","SkylandsQuest"}},
    {min=500, max=500, mob="Sky Warlord",        quest="Sky2Quest",       idx=3, boss=true, aliases={"Sky2Quest","SkylandsQuest"}},
    {min=525, max=549, mob="Royal Squad",        quest="Sky3Quest",       idx=1, aliases={"Sky3Quest","UpperSkyQuest"}},
    {min=550, max=574, mob="Royal Soldier",      quest="Sky3Quest",       idx=2, aliases={"Sky3Quest","UpperSkyQuest"}},
    {min=575, max=575, mob="Lightning God",      quest="Sky3Quest",       idx=3, boss=true, aliases={"Sky3Quest","UpperSkyQuest"}},
    {min=625, max=649, mob="Galley Pirate",      quest="FountainQuest",   idx=1, aliases={"FountainQuest","FountainCityQuest"}},
    {min=650, max=674, mob="Galley Captain",     quest="FountainQuest",   idx=2, aliases={"FountainQuest","FountainCityQuest"}},
    {min=675, max=699, mob="Cyborg",             quest="FountainQuest",   idx=3, boss=true, aliases={"FountainQuest","FountainCityQuest"}},
    {min=700, max=724, mob="Raider",             quest="Area1Quest",      idx=1, aliases={"Area1Quest","KingdomQuest1"}},
    {min=725, max=749, mob="Mercenary",          quest="Area1Quest",      idx=2, aliases={"Area1Quest","KingdomQuest1"}},
    {min=750, max=750, mob="Diamond",            quest="Area1Quest",      idx=3, boss=true, aliases={"Area1Quest","KingdomQuest1"}},
    {min=775, max=799, mob="Swan Pirate",        quest="Area2Quest",      idx=1, aliases={"Area2Quest","KingdomQuest2"}},
    {min=800, max=849, mob="Factory Staff",      quest="Area2Quest",      idx=2, aliases={"Area2Quest","KingdomQuest2"}},
    {min=850, max=850, mob="Jeremy",             quest="Area2Quest",      idx=3, boss=true, aliases={"Area2Quest","KingdomQuest2"}},
    {min=875, max=899, mob="Marine Lieutenant",  quest="MarineQuest2",    idx=1, aliases={"MarineQuest2","MarineQuest3"}},
    {min=900, max=924, mob="Marine Captain",     quest="MarineQuest2",    idx=2, aliases={"MarineQuest2","MarineQuest3"}},
    {min=925, max=925, mob="Orbitus",            quest="MarineQuest2",    idx=3, boss=true, aliases={"MarineQuest2","MarineQuest3"}},
    {min=950, max=974, mob="Zombie",             quest="GraveyardQuest",  idx=1, aliases={"GraveyardQuest"}},
    {min=975, max=999, mob="Vampire",            quest="GraveyardQuest",  idx=2, aliases={"GraveyardQuest"}},
    {min=1000,max=1049,mob="Snow Trooper",       quest="SnowMountainQuest",idx=1, aliases={"SnowMountainQuest"}},
    {min=1050,max=1099,mob="Winter Warrior",     quest="SnowMountainQuest",idx=2, aliases={"SnowMountainQuest"}},
    {min=1100,max=1124,mob="Lab Subordinate",    quest="HotColdQuest",    idx=1, aliases={"HotColdQuest"}},
    {min=1125,max=1149,mob="Horned Warrior",     quest="HotColdQuest",    idx=2, aliases={"HotColdQuest"}},
    {min=1150,max=1150,mob="Smoke Admiral",      quest="HotColdQuest",    idx=3, boss=true, aliases={"HotColdQuest"}},
    {min=1175,max=1199,mob="Magma Ninja",        quest="HotColdQuest",    idx=4, aliases={"HotColdQuest"}},
    {min=1200,max=1249,mob="Lava Pirate",        quest="HotColdQuest",    idx=5, aliases={"HotColdQuest"}},
    {min=1250,max=1274,mob="Ship Deckhand",      quest="CursedShipQuest1",idx=1, aliases={"CursedShipQuest1","ShipQuest1"}},
    {min=1275,max=1299,mob="Ship Engineer",      quest="CursedShipQuest1",idx=2, aliases={"CursedShipQuest1","ShipQuest1"}},
    {min=1300,max=1324,mob="Ship Steward",       quest="CursedShipQuest2",idx=1, aliases={"CursedShipQuest2","ShipQuest2"}},
    {min=1325,max=1349,mob="Ship Officer",       quest="CursedShipQuest2",idx=2, aliases={"CursedShipQuest2","ShipQuest2"}},
    {min=1350,max=1374,mob="Arctic Warrior",     quest="FrostQuest",      idx=1, aliases={"FrostQuest","IceQuest"}},
    {min=1375,max=1424,mob="Snow Lurker",        quest="FrostQuest",      idx=2, aliases={"FrostQuest","IceQuest"}},
    {min=1425,max=1449,mob="Sea Soldier",        quest="ForgottenQuest",  idx=1, aliases={"ForgottenQuest"}},
    {min=1450,max=1499,mob="Water Fighter",      quest="ForgottenQuest",  idx=2, aliases={"ForgottenQuest"}},
    {min=1500,max=1524,mob="Pirate Millionaire", quest="PiratePortQuest", idx=1, aliases={"PiratePortQuest","PortQuest"}},
    {min=1525,max=1549,mob="Pistol Billionaire", quest="PiratePortQuest", idx=2, aliases={"PiratePortQuest","PortQuest"}},
    {min=1550,max=1550,mob="Stone",              quest="PiratePortQuest", idx=3, boss=true, aliases={"PiratePortQuest","PortQuest"}},
    {min=1575,max=1599,mob="Dragon Crew Warrior",quest="HydraQuest",      idx=1, aliases={"HydraQuest"}},
    {min=1600,max=1624,mob="Dragon Crew Archer", quest="HydraQuest",      idx=2, aliases={"HydraQuest"}},
    {min=1625,max=1649,mob="Hydra Enforcer",     quest="HydraQuest",      idx=3, aliases={"HydraQuest"}},
    {min=1650,max=1674,mob="Venomous Assailant", quest="HydraQuest",      idx=4, aliases={"HydraQuest"}},
    {min=1675,max=1675,mob="Hydra Leader",       quest="HydraQuest",      idx=5, boss=true, aliases={"HydraQuest"}},
    {min=1700,max=1724,mob="Marine Commodore",   quest="GreatTreeQuest",  idx=1, aliases={"GreatTreeQuest"}},
    {min=1725,max=1749,mob="Marine Rear Admiral",quest="GreatTreeQuest",  idx=2, aliases={"GreatTreeQuest"}},
    {min=1750,max=1750,mob="Kilo Admiral",       quest="GreatTreeQuest",  idx=3, boss=true, aliases={"GreatTreeQuest"}},
    {min=1775,max=1799,mob="Fishman Raider",     quest="TurtleQuest",     idx=1, aliases={"TurtleQuest"}},
    {min=1800,max=1824,mob="Fishman Captain",    quest="TurtleQuest",     idx=2, aliases={"TurtleQuest"}},
    {min=1825,max=1849,mob="Forest Pirate",      quest="TurtleQuest",     idx=3, aliases={"TurtleQuest"}},
    {min=1850,max=1874,mob="Mythological Pirate",quest="TurtleQuest",     idx=4, aliases={"TurtleQuest"}},
    {min=1875,max=1875,mob="Captain Elephant",   quest="TurtleQuest",     idx=5, boss=true, aliases={"TurtleQuest"}},
    {min=1900,max=1924,mob="Jungle Pirate",      quest="TurtleQuest2",    idx=1, aliases={"TurtleQuest2","DeepForestIsland2"}},
    {min=1925,max=1949,mob="Musketeer Pirate",   quest="TurtleQuest2",    idx=2, aliases={"TurtleQuest2","DeepForestIsland2"}},
    {min=1950,max=1950,mob="Beautiful Pirate",   quest="TurtleQuest2",    idx=3, boss=true, aliases={"TurtleQuest2","DeepForestIsland2"}},
    {min=1975,max=1999,mob="Reborn Skeleton",    quest="HauntedQuest1",   idx=1, aliases={"HauntedQuest1"}},
    {min=2000,max=2024,mob="Living Zombie",      quest="HauntedQuest1",   idx=2, aliases={"HauntedQuest1"}},
    {min=2025,max=2049,mob="Demonic Soul",       quest="HauntedQuest1",   idx=3, aliases={"HauntedQuest1"}},
    {min=2050,max=2074,mob="Possessed Mummy",    quest="HauntedQuest1",   idx=4, aliases={"HauntedQuest1"}},
    {min=2075,max=2099,mob="Peanut Scout",       quest="TreatsQuest",     idx=1, aliases={"TreatsQuest"}},
    {min=2100,max=2124,mob="Peanut President",   quest="TreatsQuest",     idx=2, aliases={"TreatsQuest"}},
    {min=2125,max=2149,mob="Ice Cream Chef",     quest="TreatsQuest",     idx=3, aliases={"TreatsQuest"}},
    {min=2150,max=2174,mob="Ice Cream Commander",quest="TreatsQuest",     idx=4, aliases={"TreatsQuest"}},
    {min=2175,max=2175,mob="Cake Queen",         quest="TreatsQuest",     idx=5, boss=true, aliases={"TreatsQuest"}},
    {min=2200,max=2224,mob="Cookie Crafter",     quest="TreatsQuest2",    idx=1, aliases={"TreatsQuest2"}},
    {min=2225,max=2249,mob="Cake Guard",         quest="TreatsQuest2",    idx=2, aliases={"TreatsQuest2"}},
    {min=2250,max=2274,mob="Baking Staff",       quest="TreatsQuest2",    idx=3, aliases={"TreatsQuest2"}},
    {min=2275,max=2299,mob="Head Baker",         quest="TreatsQuest2",    idx=4, aliases={"TreatsQuest2"}},
    {min=2300,max=2324,mob="Cocoa Warrior",      quest="TreatsQuest3",    idx=1, aliases={"TreatsQuest3","ChocQuest1"}},
    {min=2325,max=2349,mob="Chocolate Bar Battler",quest="TreatsQuest3",  idx=2, aliases={"TreatsQuest3","ChocQuest1"}},
    {min=2350,max=2374,mob="Sweet Thief",        quest="TreatsQuest3",    idx=3, aliases={"TreatsQuest3","ChocQuest2"}},
    {min=2375,max=2399,mob="Candy Rebel",        quest="TreatsQuest3",    idx=4, aliases={"TreatsQuest3","ChocQuest2"}},
    {min=2400,max=2424,mob="Candy Pirate",       quest="TreatsQuest3",    idx=5, aliases={"TreatsQuest3"}},
    {min=2425,max=2449,mob="Snow Demon",         quest="TreatsQuest3",    idx=6, aliases={"TreatsQuest3"}},
    {min=2450,max=2474,mob="Isle Outlaw",        quest="TikiQuest1",      idx=1, aliases={"TikiQuest1"}},
    {min=2475,max=2499,mob="Island Boy",         quest="TikiQuest1",      idx=2, aliases={"TikiQuest1"}},
    {min=2500,max=2524,mob="Sun-kissed Warrior", quest="TikiQuest1",      idx=3, aliases={"TikiQuest1"}},
    {min=2525,max=2549,mob="Isle Champion",      quest="TikiQuest2",      idx=1, aliases={"TikiQuest2"}},
    {min=2550,max=2574,mob="Serpent Hunter",     quest="TikiQuest2",      idx=2, aliases={"TikiQuest2"}},
    {min=2575,max=2599,mob="Skull Slayer",       quest="TikiQuest3",      idx=1, aliases={"TikiQuest3"}},
    {min=2600,max=2624,mob="Reef Bandit",        quest="SubmergedQuest",  idx=1, aliases={"SubmergedQuest"}},
    {min=2625,max=2649,mob="Coral Pirate",       quest="SubmergedQuest",  idx=2, aliases={"SubmergedQuest"}},
    {min=2650,max=2674,mob="Sea Chanter",        quest="SubmergedQuest",  idx=3, aliases={"SubmergedQuest"}},
    {min=2675,max=2699,mob="Ocean Prophet",      quest="SubmergedQuest",  idx=4, aliases={"SubmergedQuest"}},
    {min=2700,max=2724,mob="High Disciple",      quest="SubmergedQuest",  idx=5, aliases={"SubmergedQuest"}},
    {min=2725,max=9999,mob="Grand Devotee",      quest="SubmergedQuest",  idx=6, aliases={"SubmergedQuest"}},
}

local S = {
    gen = 0, running = false,
    current_quest = nil, current_giver = nil, current_target = nil,
    selected = nil, items = {}, last_sig = "",
    hover_bp = nil, tween = nil, travel_target = nil,
    tracker = {}, givers = {}, giver_set = {}, shop_set = {},
    abandoned = {}, accept_fails = {}, giver_blacklist = {},
    net_ok = false, last_net_try = 0,
    last_attack = 0, last_skill = 0, last_equip = 0, last_buso = 0,
    last_quest_attempt = 0,
    attack_count = 0,
    cached_enemy = nil, cached_enemy_time = 0, cached_enemy_mob = nil,
    enemy_fail_count = 0, turnin_fail_count = 0,
    turnin_travel_start = nil,
    last_title_lost = nil,
    attack_gap = 0.15,
    cached_attack_gap = 0.15,
    last_gap_calc = 0,
    current_sea = CURRENT_SEA,
    status = "جاهز", mode = "idle", combat_status = "—",
    fast_attack = true, hitbox_expand = false,
    hitbox_originals = {},
    last_level = nil,
    event_conns = {},
}

-- Forward declarations
local populate_tools, stop, start, farm_step

local function get_char() return LP.Character end
local function get_hrp()
    local c = get_char()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function get_hum()
    local c = get_char()
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function get_level()
    local d = LP:FindFirstChild("Data")
    if d and d:FindFirstChild("Level") then
        local lv = d.Level
        if lv:IsA("IntValue") or lv:IsA("NumberValue") then return tonumber(lv.Value) end
    end
    local ls = LP:FindFirstChild("leaderstats")
    if ls and ls:FindFirstChild("Level") then return tonumber(ls.Level.Value) end
    return LP:GetAttribute("Level")
end
local function get_player_gui() return LP:FindFirstChild("PlayerGui") end

-- FIX 2: read quest title even if Quest UI not Visible
local function get_quest_title()
    local pg = get_player_gui()
    if not pg then return "" end
    local main = pg:FindFirstChild("Main")
    if not main then return "" end
    local quest = main:FindFirstChild("Quest")
    if not quest then return "" end
    local container = quest:FindFirstChild("Container")
    if not container then return "" end
    local qt = container:FindFirstChild("QuestTitle")
    if not qt then return "" end
    local title = qt:FindFirstChild("Title")
    if not title then return "" end
    return title.Text or ""
end

local function get_comm()
    if CommF and CommF.Parent then return CommF end
    local remotes = RS:FindFirstChild("Remotes")
    if remotes then
        local c = remotes:FindFirstChild("CommF_")
        if c then CommF = c end
    end
    return CommF
end

local function get_net(force)
    if S.net_ok and not force then return end
    local now = tick()
    if not force and (now - S.last_net_try) < 5 then return end
    S.last_net_try = now
    local mods = RS:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    if net then
        RegisterAttack = net:FindFirstChild("RE/RegisterAttack") or net:FindFirstChild("RegisterAttack")
        RegisterHit = net:FindFirstChild("RE/RegisterHit") or net:FindFirstChild("RegisterHit")
    end
    S.net_ok = (RegisterAttack ~= nil and RegisterHit ~= nil)
    S.combat_status = S.net_ok and "RegisterHit ✓" or "Activate only"
end

local function get_ping()
    local ok, ping = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    return ok and ping or 100
end

local function gauss(base_ms, sd_ms)
    local u1 = math.max(1e-9, math.random())
    local u2 = math.random()
    local z = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
    return math.max(0.03, base_ms / 1000 + z * (sd_ms / 1000))
end

-- FIX 7: attack gap cached 2s
local function get_attack_gap()
    if not S.fast_attack then return 1.4 end
    local now = tick()
    if (now - S.last_gap_calc) < ATTACK_GAP_CACHE and S.cached_attack_gap then
        return S.cached_attack_gap
    end
    S.last_gap_calc = now
    local ping = get_ping()
    local gap
    if ping > 250 then gap = gauss(220, 25)
    elseif ping > 150 then gap = gauss(170, 20)
    elseif ping > 80 then gap = gauss(140, 15)
    else gap = gauss(115, 12) end
    S.cached_attack_gap = gap
    return gap
end

local UI = {}
local function set_status(s)
    S.status = s
    if UI.status_label then UI.status_label.Text = "الحالة: " .. s end
end

local function make_ui()
    local existing = gui_parent:FindFirstChild("OctaviusUI")
    if existing then existing:Destroy() end

    local screen = Instance.new("ScreenGui")
    screen.Name = "OctaviusUI"
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = 999998

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 370, 0, 450)
    main.Position = UDim2.new(0.5, -185, 0.5, -225)
    main.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
    main.BorderSizePixel = 0
    main.Active = true
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 12); corner.Parent = main
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(60, 140, 220); stroke.Thickness = 1.2; stroke.Transparency = 0.35; stroke.Parent = main
    main.Parent = screen

    local title = Instance.new("Frame")
    title.Size = UDim2.new(1, 0, 0, 44)
    title.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    title.BorderSizePixel = 0
    local tcorner = Instance.new("UICorner"); tcorner.CornerRadius = UDim.new(0, 12); tcorner.Parent = title
    title.Parent = main

    local title_text = Instance.new("TextLabel")
    title_text.Size = UDim2.new(1, -110, 1, 0)
    title_text.Position = UDim2.new(0, 14, 0, 0)
    title_text.BackgroundTransparency = 1
    title_text.Text = "⚓  Octavius"
    title_text.TextColor3 = Color3.fromRGB(255, 255, 255)
    title_text.TextXAlignment = Enum.TextXAlignment.Left
    title_text.Font = Enum.Font.GothamBold
    title_text.TextSize = 15
    title_text.Parent = title

    local function mkbtn(text, x, color)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 24, 0, 24)
        b.Position = UDim2.new(1, x, 0, 10)
        b.BackgroundColor3 = color
        b.BorderSizePixel = 0
        b.Text = text
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.AutoButtonColor = false
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = b
        b.Parent = title
        return b
    end
    local btn_hide = mkbtn("✕", -30, Color3.fromRGB(24, 30, 42))
    local btn_min = mkbtn("▁", -58, Color3.fromRGB(45, 120, 220))

    local status_frame = Instance.new("Frame")
    status_frame.Size = UDim2.new(1, -28, 0, 160)
    status_frame.Position = UDim2.new(0, 14, 0, 54)
    status_frame.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
    status_frame.BorderSizePixel = 0
    local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0, 8); sc.Parent = status_frame
    status_frame.Parent = main

    local function mklabel(name, y, color, size)
        local l = Instance.new("TextLabel")
        l.Name = name
        l.Size = UDim2.new(1, -20, 0, size or 22)
        l.Position = UDim2.new(0, 10, 0, y)
        l.BackgroundTransparency = 1
        l.TextColor3 = color or Color3.fromRGB(200, 210, 230)
        l.TextXAlignment = Enum.TextXAlignment.Right
        l.Font = Enum.Font.GothamMedium
        l.TextSize = 12
        l.Parent = status_frame
        return l
    end
    UI.level_label = mklabel("Level", 8, Color3.fromRGB(150, 200, 255))
    UI.status_label = mklabel("Status", 32, Color3.fromRGB(180, 230, 180))
    UI.quest_label = mklabel("Quest", 56, Color3.fromRGB(200, 210, 230))
    UI.mode_label = mklabel("Mode", 80, Color3.fromRGB(230, 200, 80), 20)
    UI.combat_label = mklabel("Combat", 104, Color3.fromRGB(230, 180, 150), 20)
    UI.level_label.Text = "المستوى: —"
    UI.status_label.Text = "الحالة: جاهز"
    UI.quest_label.Text = "المهمة: —"
    UI.mode_label.Text = "الوضع: idle"
    UI.combat_label.Text = "الكومبات: —"

    local diag_label = Instance.new("TextLabel")
    diag_label.Size = UDim2.new(1, -20, 0, 18)
    diag_label.Position = UDim2.new(0, 10, 0, 130)
    diag_label.BackgroundTransparency = 1
    diag_label.TextColor3 = Color3.fromRGB(170, 180, 200)
    diag_label.Font = Enum.Font.Code
    diag_label.TextSize = 9
    diag_label.TextXAlignment = Enum.TextXAlignment.Center
    diag_label.Text = "تشخيص: ..."
    diag_label.Parent = status_frame
    UI.diag_label = diag_label

    local fast_btn = Instance.new("TextButton")
    fast_btn.Size = UDim2.new(1, -28, 0, 28)
    fast_btn.Position = UDim2.new(0, 14, 0, 224)
    fast_btn.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
    fast_btn.BorderSizePixel = 0
    fast_btn.Text = "Fast Attack: ON"
    fast_btn.TextColor3 = Color3.fromRGB(80, 220, 140)
    fast_btn.Font = Enum.Font.GothamBold
    fast_btn.TextSize = 11
    fast_btn.AutoButtonColor = false
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(0, 8); fc.Parent = fast_btn
    fast_btn.Parent = main
    UI.fast_btn = fast_btn

    local hb_btn = Instance.new("TextButton")
    hb_btn.Size = UDim2.new(1, -28, 0, 28)
    hb_btn.Position = UDim2.new(0, 14, 0, 258)
    hb_btn.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
    hb_btn.BorderSizePixel = 0
    hb_btn.Text = "Hitbox Expand: OFF"
    hb_btn.TextColor3 = Color3.fromRGB(200, 210, 230)
    hb_btn.Font = Enum.Font.GothamBold
    hb_btn.TextSize = 11
    hb_btn.AutoButtonColor = false
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0, 8); hc.Parent = hb_btn
    hb_btn.Parent = main
    UI.hitbox_btn = hb_btn

    local sec = Instance.new("TextLabel")
    sec.Text = "اختر السلاح/الفاكهة/الأسلوب"
    sec.Size = UDim2.new(1, -28, 0, 18)
    sec.Position = UDim2.new(0, 14, 0, 292)
    sec.BackgroundTransparency = 1
    sec.TextColor3 = Color3.fromRGB(70, 150, 245)
    sec.Font = Enum.Font.GothamBold
    sec.TextSize = 11
    sec.TextXAlignment = Enum.TextXAlignment.Right
    sec.Parent = main

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -28, 0, 60)
    scroll.Position = UDim2.new(0, 14, 0, 312)
    scroll.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = Color3.fromRGB(45, 120, 220)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    local lc = Instance.new("UICorner"); lc.CornerRadius = UDim.new(0, 8); lc.Parent = scroll
    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0, 3); ll.SortOrder = Enum.SortOrder.LayoutOrder
    ll.Parent = scroll
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
    pad.PaddingLeft = UDim.new(0, 4); pad.PaddingRight = UDim.new(0, 4)
    pad.Parent = scroll
    scroll.Parent = main
    UI.scroll = scroll

    local start_btn = Instance.new("TextButton")
    start_btn.Size = UDim2.new(1, -110, 0, 44)
    start_btn.Position = UDim2.new(0, 14, 1, -56)
    start_btn.BackgroundColor3 = Color3.fromRGB(45, 120, 220)
    start_btn.BorderSizePixel = 0
    start_btn.Text = "ابـدأ التفريم"
    start_btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    start_btn.Font = Enum.Font.GothamBold
    start_btn.TextSize = 15
    start_btn.AutoButtonColor = false
    local stc = Instance.new("UICorner"); stc.CornerRadius = UDim.new(0, 10); stc.Parent = start_btn
    start_btn.Parent = main
    UI.start_btn = start_btn

    local close_btn = Instance.new("TextButton")
    close_btn.Size = UDim2.new(0, 80, 0, 44)
    close_btn.Position = UDim2.new(1, -94, 1, -56)
    close_btn.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    close_btn.BorderSizePixel = 0
    close_btn.Text = "إغلاق"
    close_btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    close_btn.Font = Enum.Font.GothamBold
    close_btn.TextSize = 12
    close_btn.AutoButtonColor = false
    local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(0, 10); cbc.Parent = close_btn
    close_btn.Parent = main
    UI.close_btn = close_btn

    local restore = Instance.new("TextButton")
    restore.Size = UDim2.new(0, 44, 0, 44)
    restore.Position = UDim2.new(0, 16, 0.5, -22)
    restore.BackgroundColor3 = Color3.fromRGB(45, 120, 220)
    restore.BorderSizePixel = 0
    restore.Text = "⊕"
    restore.TextColor3 = Color3.fromRGB(255, 255, 255)
    restore.Font = Enum.Font.GothamBold
    restore.TextSize = 22
    restore.Visible = false
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(1, 0); rc.Parent = restore
    restore.Parent = screen
    UI.restore = restore

    screen.Parent = gui_parent
    UI.screen = screen
    UI.frame = main
    UI.min_hide = {status_frame, fast_btn, hb_btn, sec, scroll, start_btn, close_btn}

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

    btn_hide.MouseButton1Click:Connect(function()
        main.Visible = false
        restore.Visible = true
    end)
    restore.MouseButton1Click:Connect(function()
        main.Visible = true
        restore.Visible = false
    end)

    local minimized = false
    btn_min.MouseButton1Click:Connect(function()
        minimized = not minimized
        for _, c in ipairs(UI.min_hide) do
            pcall(function() c.Visible = not minimized end)
        end
        main.Size = minimized and UDim2.new(0, 370, 0, 44) or UDim2.new(0, 370, 0, 450)
    end)
end

local SHOP_PROMPT_WORDS = {"buy","sell","shop","trade","open","اشتري","بيع","متجر","تاجر"}
local SHOP_MODEL_WORDS = {"dealer","seller","merchant","shop","trader","blacksmith","بائع","تاجر","متجر","حداد"}

local function is_shop_prompt(prompt, model)
    local ptxt = ((prompt.ObjectText or "") .. " " .. (prompt.ActionText or "")):lower()
    for _, w in ipairs(SHOP_PROMPT_WORDS) do if ptxt:find(w, 1, true) then return true end end
    local mn = (model.Name or ""):lower()
    for _, w in ipairs(SHOP_MODEL_WORDS) do if mn:find(w, 1, true) then return true end end
    return false
end

local function has_quest_billboard(model)
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BillboardGui") then
            for _, desc in ipairs(child:GetDescendants()) do
                if desc:IsA("TextLabel") then
                    local txt = desc.Text or ""
                    if txt:find("!", 1, true) or txt:find("?", 1, true) then return true end
                    if txt:lower():find("quest", 1, true) then return true end
                end
            end
        end
    end
    return false
end

local function try_register_giver(prompt)
    if not prompt or not prompt.Parent then return end
    for _, g in ipairs(S.givers) do if g.prompt == prompt then return end end
    local p = prompt.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            local txt = ((prompt.ObjectText or "") .. " " .. (prompt.ActionText or "") .. " " .. p.Name):lower()
            local matches = txt:find("quest") or txt:find("talk") or txt:find("مهمة") or txt:find("dialog") or has_quest_billboard(p)
            if matches and not is_shop_prompt(prompt, p) then
                local gr = p:FindFirstChild("HumanoidRootPart")
                if gr then
                    table.insert(S.givers, {model=p, prompt=prompt, root=gr})
                    S.giver_set[p] = true
                    return
                end
            end
            return
        end
        p = p.Parent
    end
end

local function try_register_shop(prompt)
    if not prompt or not prompt.Parent then return end
    local p = prompt.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            if not S.giver_set[p] and is_shop_prompt(prompt, p) then S.shop_set[p] = true end
            return
        end
        p = p.Parent
    end
end

local function track_humanoid(hum)
    if not hum or not hum.Parent or S.tracker[hum] then return end
    local m = hum.Parent
    if not m:IsA("Model") then return end
    if Players:GetPlayerFromCharacter(m) then return end
    if S.giver_set[m] or S.shop_set[m] then return end
    local root = m:FindFirstChild("HumanoidRootPart")
    if not root then return end
    S.tracker[hum] = {model=m, hum=hum, root=root}
end

local function boot_scan()
    S.givers = {}; S.giver_set = {}; S.shop_set = {}; S.tracker = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            pcall(try_register_giver, d)
            pcall(try_register_shop, d)
        end
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.ClassName == "Humanoid" then pcall(track_humanoid, d) end
    end
end

local function setup_events()
    table.insert(S.event_conns, workspace.DescendantAdded:Connect(function(d)
        if d.ClassName == "Humanoid" then pcall(track_humanoid, d)
        elseif d.ClassName == "ProximityPrompt" then
            pcall(try_register_giver, d)
            pcall(try_register_shop, d)
        end
    end))
    table.insert(S.event_conns, workspace.DescendantRemoving:Connect(function(d)
        if d.ClassName == "Humanoid" then S.tracker[d] = nil end
    end))
end

local function disconnect_events()
    for _, c in ipairs(S.event_conns) do pcall(function() c:Disconnect() end) end
    S.event_conns = {}
end

local function normalize_name(s)
    s = (s or ""):lower()
    s = s:gsub("%s*%[.*%]$", "")
    s = s:gsub("[%.,!?]+$", "")
    s = s:gsub("ies$", "y")
    s = s:gsub("es$", "")
    s = s:gsub("s$", "")
    return s
end

local function name_match(model_name, quest_mob)
    if not model_name or not quest_mob then return false end
    local mn = normalize_name(model_name)
    local qn = normalize_name(quest_mob)
    if mn == qn then return true end
    if mn:find(qn, 1, true) then return true end
    if qn:find(mn, 1, true) then return true end
    local rm = model_name:lower():gsub("%s*%[.*%]$", ""):gsub("[%.,!?]+$", ""):gsub("%s+$", "")
    local rq = quest_mob:lower():gsub("[%.,!?]+$", ""):gsub("%s+$", "")
    if #rm >= 3 and #rq >= 3 then
        if rm:find(rq, 1, true) or rq:find(rm, 1, true) then return true end
    end
    return false
end

local function quest_sea(q)
    if q.min < 700 then return 1 end
    if q.min < 1500 then return 2 end
    return 3
end

-- FIX 6: max ±150 level gap
local function get_quest_for_level(lv)
    if not lv or lv < 1 or not S.current_sea then return nil end
    local best = nil
    for _, q in ipairs(QUESTS) do
        if not q.boss and quest_sea(q) == S.current_sea then
            local key = q.quest .. "_" .. q.idx
            local ab = S.abandoned[key]
            if (not ab or tick() - ab > ABANDONED_TTL) and lv >= q.min and lv <= q.max then
                if not best or q.min > best.min then best = q end
            end
        end
    end
    if best then return best end
    local closest, closest_d = nil, math.huge
    for _, q in ipairs(QUESTS) do
        if not q.boss and quest_sea(q) == S.current_sea then
            local key = q.quest .. "_" .. q.idx
            local ab = S.abandoned[key]
            if not ab or tick() - ab > ABANDONED_TTL then
                local d
                if lv < q.min then d = q.min - lv
                elseif lv > q.max then d = (lv - q.max) * 3
                else d = 0 end
                if d <= MAX_LEVEL_GAP and d < closest_d then closest, closest_d = q, d end
            end
        end
    end
    return closest
end

local function get_mob_from_title(title)
    if not title then return nil end
    local m = title:match("Defeat%s+%d+%s+([%a%s'%-]-)%s+%(")
        or title:match("Defeat%s+%d+%s+([%a%s'%-]+)$")
        or title:match("Kill%s+%d+%s+([%a%s'%-]-)%s+%(")
        or title:match("Kill%s+%d+%s+([%a%s'%-]+)$")
    if m then return (m:gsub("^%s+", ""):gsub("%s+$", "")) end
    return nil
end

local function is_boss_title(title)
    if not title then return false end
    if title:match("^Defeat 1%s") or title:match("^Kill 1%s") then return true end
    return false
end

-- FIX 4: include Talk to / Go back
local function is_return_title(title)
    if not title then return false end
    if title:find("Return to", 1, true) then return true end
    if title:find("Talk to", 1, true) then return true end
    if title:find("Go back", 1, true) then return true end
    local cur, tot = title:match("%((%d+)/(%d+)%)")
    if cur and tot and tonumber(cur) >= tonumber(tot) and tonumber(tot) > 0 then return true end
    return false
end

local function abandon_quest()
    local comm = get_comm()
    if comm then pcall(function() comm:InvokeServer("AbandonQuest") end) end
end

-- FIX 5: accept fail counter
local function accept_quest(q)
    if not q then return false end
    local comm = get_comm()
    if not comm then set_status("CommF_ مش موجود"); return false end
    if tick() - S.last_quest_attempt < QUEST_ACCEPT_THROTTLE then return false end
    S.last_quest_attempt = tick()
    local key = q.quest .. "_" .. q.idx
    abandon_quest()
    task.wait(0.6)
    local aliases = q.aliases or {q.quest}
    for _, alias in ipairs(aliases) do
        if not S.running then return false end
        pcall(function() comm:InvokeServer("StartQuest", alias, q.idx) end)
        task.wait(0.9)
        local t = get_quest_title()
        if t ~= "" and t:find("Defeat", 1, true) then
            if is_boss_title(t) then
                S.abandoned[key] = tick()
                abandon_quest()
                return "boss"
            end
            return true
        end
        pcall(function() comm:InvokeServer("StartQuest", alias) end)
        task.wait(0.7)
        t = get_quest_title()
        if t ~= "" and t:find("Defeat", 1, true) then
            if is_boss_title(t) then
                S.abandoned[key] = tick()
                abandon_quest()
                return "boss"
            end
            return true
        end
    end
    -- FIX 5: increment fail counter, skip after 3
    S.accept_fails[key] = (S.accept_fails[key] or 0) + 1
    if S.accept_fails[key] >= ACCEPT_FAIL_LIMIT then
        S.abandoned[key] = tick()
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
    if S.tween and S.travel_target and (S.travel_target - target_pos).Magnitude < 30 then
        if S.tween.PlaybackState == Enum.PlaybackState.Playing then return end
    end
    cancel_tween()
    local dist = distance or (hrp.Position - target_pos).Magnitude
    if dist < 5 then return end
    local speed = dist > 4000 and 400 or 280
    S.travel_target = target_pos
    S.tween = TweenService:Create(hrp, TweenInfo.new(dist / speed, Enum.EasingStyle.Linear), {CFrame = CFrame.new(target_pos)})
    S.tween:Play()
end

local function find_quest_enemy(mob_name)
    local now = tick()
    if S.cached_enemy and S.cached_enemy_mob == mob_name and (now - S.cached_enemy_time) < 0.4 then
        local m = S.cached_enemy.model
        if m and m.Parent then
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Parent and h.Health > 0 then return S.cached_enemy end
        end
        S.cached_enemy = nil
    end
    local hrp = get_hrp()
    if not hrp then return nil end
    local my_pos = hrp.Position
    local best, best_dist = nil, MAX_ENEMY_DIST
    local ef = workspace:FindFirstChild("Enemies")
    if ef then
        for _, m in ipairs(ef:GetChildren()) do
            if name_match(m.Name, mob_name) then
                local hum = m:FindFirstChildOfClass("Humanoid")
                local root = m:FindFirstChild("HumanoidRootPart")
                local head = m:FindFirstChild("Head")
                if hum and hum.Parent and hum.Health > 0 and root and head then
                    local d = (root.Position - my_pos).Magnitude
                    if d < best_dist then
                        best_dist = d
                        best = {model=m, hum=hum, root=root, head=head}
                    end
                end
            end
        end
    end
    if not best then
        for hum, entry in pairs(S.tracker) do
            if entry.model.Parent and hum.Parent and hum.Health > 0 then
                if name_match(entry.model.Name, mob_name) then
                    local d = (entry.root.Position - my_pos).Magnitude
                    if d < best_dist then
                        best_dist = d
                        best = entry
                    end
                end
            end
        end
    end
    S.cached_enemy = best
    S.cached_enemy_mob = mob_name
    S.cached_enemy_time = now
    return best
end

local function stop_hover()
    if S.hover_bp then
        pcall(function() S.hover_bp:Destroy() end)
        S.hover_bp = nil
    end
end

local function start_hover(target)
    if not target or not target.head or not target.head.Parent then return end
    cancel_tween()
    stop_hover()
    local hrp = get_hrp()
    if not hrp then return end
    local bp = Instance.new("BodyPosition")
    bp.Name = "OctaviusHover"
    bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bp.P = 15000
    bp.D = 500
    bp.Position = target.head.Position + Vector3.new(0, 2.5, 0)
    bp.Parent = hrp
    S.hover_bp = bp
end

local function update_hover()
    if not S.hover_bp or not S.current_target then return end
    local head = S.current_target.head
    if not head or not head.Parent then stop_hover(); return end
    if S.hover_bp.Position.Magnitude < 2 then stop_hover(); return end
    pcall(function()
        S.hover_bp.Position = head.Position + Vector3.new(0, 2.5, 0)
    end)
end

local SKILL_BY_CAT = {
    fruit = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F},
    sword = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C},
    style = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C},
    gun = {Enum.KeyCode.Z},
    other = {Enum.KeyCode.Z},
}

local WEAPON_PRIORITY = {
    ["godhuman"] = 10, ["sanguine art"] = 9, ["superhuman"] = 8,
    ["death step"] = 7, ["sharkman karate"] = 6, ["electric claw"] = 5,
    ["dragon talon"] = 4,
}

local FRUIT_NAMES = {"dough","kitsune","leopard","dragon","venom","shadow","buddha","portal","rumble","light","dark","ice","magma","bomb","spike","flame","falcon","chop","spring","kilo","rocket","spin","blade","smoke","love","spider","sound","phoenix","rubber","barrier","revive","paw","gravity","quake","control","spirit","gas","tiger","yeti","bird","mammoth","pain","creation","earth","blizzard","diamond","eagle","mochi","ghost","string","snow","sand","door","human","fruit"}

local function category_of(t)
    if not t or not t:IsA("Tool") then return nil end
    local n = t.Name:lower()
    local wt = t:GetAttribute("WeaponType") or t:GetAttribute("Type")
    if wt then
        local w = tostring(wt):lower()
        if w:find("sword") or w:find("blade") or w:find("melee") then return "sword" end
        if w:find("gun") or w:find("firearm") then return "gun" end
        if w:find("fruit") or w:find("blox") then return "fruit" end
        if w:find("style") or w:find("combat") or w:find("fighting") then return "style" end
    end
    for _, f in ipairs(FRUIT_NAMES) do if n:find(f, 1, true) then return "fruit" end end
    if n:find("sword") or n:find("blade") or n:find("katana") or n:find("cutlass") or n:find("saber") or n:find("rapier") or n:find("trident") or n:find("axe") or n:find("club") or n:find("spear") or n:find("scythe") or n:find("longsword") or n:find("pole") or n:find("staff") or n:find("kanabo") or n:find("bisento") or n:find("hatchet") or n:find("flail") or n:find("hammer") then return "sword" end
    if n:find("gun") or n:find("pistol") or n:find("rifle") or n:find("revolver") or n:find("bazooka") or n:find("cannon") or n:find("blaster") or n:find("shotgun") or n:find("launcher") or n:find("slingshot") then return "gun" end
    if n:find("combat") or n:find("black") or n:find("step") or n:find("superhuman") or n:find("fishman") or n:find("electric") or n:find("death") or n:find("shark") or n:find("style") then return "style" end
    return "other"
end

local function get_all_tools()
    local list, seen = {}, {}
    local char = get_char()
    if char then
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") then
                local c = category_of(t)
                if c and c ~= "other" then
                    table.insert(list, {tool=t, name=t.Name, category=c, equipped=true})
                    seen[t.Name] = true
                end
            end
        end
    end
    local bp = LP:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not seen[t.Name] then
                local c = category_of(t)
                if c and c ~= "other" then
                    table.insert(list, {tool=t, name=t.Name, category=c, equipped=false})
                    seen[t.Name] = true
                end
            end
        end
    end
    return list
end

local function get_best_weapon()
    local tools = get_all_tools()
    local best, best_pri = nil, -1
    for _, item in ipairs(tools) do
        local pri = WEAPON_PRIORITY[item.name:lower()] or (item.category == "fruit" and 0.8 or (item.category == "sword" and 0.6 or 0.5))
        if pri > best_pri then best, best_pri = item, pri end
    end
    return best
end

local function ensure_equipped(tool)
    local char = get_char()
    if not char or not tool then return false end
    if tool.Parent == char then return true end
    local now = tick()
    if now - S.last_equip < 1.5 then return false end
    S.last_equip = now
    local hum = get_hum()
    if not hum then return false end
    pcall(function() hum:EquipTool(tool) end)
    local deadline = tick() + 0.6
    while tick() < deadline do
        if tool.Parent == char then return true end
        task.wait(0.03)
    end
    return tool.Parent == char
end

local function ensure_buso()
    local now = tick()
    if now - S.last_buso < 30 then return end
    S.last_buso = now
    local char = get_char()
    if not char then return end
    local has = char:GetAttribute("HasBuso") == true
    if not has then
        local bv = char:FindFirstChild("HasBuso")
        if bv and bv:IsA("BoolValue") and bv.Value then has = true end
        if char:FindFirstChild("Buso") then has = true end
    end
    if has then return end
    local comm = get_comm()
    if comm then pcall(function() comm:InvokeServer("Buso") end) end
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

local function virtual_click()
    if not VirtualUser then return end
    pcall(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(center)
        VirtualUser:Button1Up(center)
    end)
end

local function fire_skill(cat)
    local keys = SKILL_BY_CAT[cat] or SKILL_BY_CAT.other
    for _, k in ipairs(keys) do
        if keypress and keyrelease then
            pcall(function() keypress(k); keyrelease(k) end)
        else
            pcall(function() VirtualInputManager:SendKeyEvent(true, k, false, game) end)
            pcall(function() VirtualInputManager:SendKeyEvent(false, k, false, game) end)
        end
    end
end

local function use_skills_if_ready()
    if not S.running then return end
    if not S.current_target or not S.current_target.hum or S.current_target.hum.Health <= 0 then return end
    if UserInputService:GetFocusedTextBox() then return end
    if not S.selected then return end
    local now = tick()
    if now - S.last_skill < 3.5 then return end
    S.last_skill = now
    fire_skill(S.selected.category)
end

local function expand_hitbox(root)
    if not S.hitbox_expand or not root then return end
    if S.hitbox_originals[root] then return end
    S.hitbox_originals[root] = root.Size
    pcall(function() root.Size = Vector3.new(12, 12, 12) end)
end

local function restore_hitbox(root)
    if not root then return end
    local sz = S.hitbox_originals[root]
    if sz then
        pcall(function() root.Size = sz end)
        S.hitbox_originals[root] = nil
    end
end

local function combat_tick()
    if not S.running then return end
    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then return end
    local t = S.current_target
    if not t or not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
    if not t.model or not t.model.Parent then return end
    if not t.root or not t.root.Parent then return end
    local hrp = get_hrp()
    if not hrp then return end
    if (hrp.Position - t.root.Position).Magnitude > 18 then return end
    if not ensure_equipped(S.selected.tool) then return end
    local now = tick()
    if now - S.last_attack < get_attack_gap() then return end
    S.last_attack = now
    S.attack_count = S.attack_count + 1

    expand_hitbox(t.root)
    ensure_buso()
    animation_cancel()

    get_net(false)
    if S.net_ok and RegisterAttack and RegisterAttack.Parent then
        pcall(function() RegisterAttack:FireServer(0.02) end)
    end
    task.delay(0.02, function()
        if not S.running or S.current_target ~= t then return end
        if not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
        if S.net_ok and RegisterHit and RegisterHit.Parent then
            pcall(function() RegisterHit:FireServer(t.hum, {t.root}) end)
        end
        if S.selected and S.selected.tool and S.selected.tool.Parent == get_char() and S.selected.tool.Enabled ~= false then
            pcall(function() S.selected.tool:Activate() end)
            if S.selected.category == "fruit" and S.selected.best_remote and S.selected.best_remote.Parent then
                pcall(function() S.selected.best_remote:FireServer() end)
            end
            virtual_click()
        end
    end)
end

local function find_prompt_near(pos, radius)
    local ok, parts = pcall(function()
        return workspace:GetPartBoundsInRadius(pos, radius)
    end)
    if not ok or not parts then return nil end
    local seen = {}
    for _, part in ipairs(parts) do
        local model = part.Parent
        local depth = 0
        while model and depth < 6 do
            if model:IsA("Model") and not seen[model] then
                seen[model] = true
                if not S.shop_set[model] then
                    local pp = model:FindFirstChildWhichIsA("ProximityPrompt", true)
                    if pp then
                        local at = (pp.ActionText or ""):lower()
                        local ot = (pp.ObjectText or ""):lower()
                        if S.giver_set[model] or (model:FindFirstChildOfClass("Humanoid") and (at:find("talk") or at:find("quest") or ot:find("talk") or ot:find("quest"))) then
                            return pp
                        end
                    end
                end
            end
            model = model.Parent
            depth = depth + 1
        end
    end
    return nil
end

local function try_complete_quest_button()
    local pg = get_player_gui()
    if not pg then return false end
    for _, gui in ipairs(pg:GetChildren()) do
        if gui:IsA("ScreenGui") and gui.Enabled then
            local gname = (gui.Name or ""):lower()
            if not (gname:find("shop") or gname:find("store") or gname:find("inventory")) then
                for _, desc in ipairs(gui:GetDescendants()) do
                    if desc:IsA("TextButton") and desc.Visible then
                        local txt = ((desc.Text or "") .. " " .. (desc.Name or "")):lower()
                        if txt:find("complete") or txt:find("turn in") or txt:find("finish")
                           or txt:find("اتمام") or txt:find("تسليم") or txt:find("إنهاء") or txt:find("انهاء") then
                            if getconnections then
                                local conns = pcall(function() return getconnections(desc.MouseButton1Click) end)
                                if conns then
                                    for _, c in ipairs(conns) do pcall(function() c.Function() end) end
                                    return true
                                end
                            end
                            local abs = desc.AbsolutePosition
                            local size = desc.AbsoluteSize
                            if abs and size then
                                local cx = abs.X + size.X / 2
                                local cy = abs.Y + size.Y / 2
                                pcall(function()
                                    if VirtualUser then
                                        VirtualUser:CaptureController()
                                        VirtualUser:Button1Down(Vector2.new(cx, cy))
                                        task.wait(0.05)
                                        VirtualUser:Button1Up(Vector2.new(cx, cy))
                                    end
                                end)
                                return true
                            end
                        end
                    end
                end
            end
        end
    end
    return false
end

local function is_giver_blacklisted(g)
    if not g or not g.model then return false end
    local until_t = S.giver_blacklist[g.model]
    if not until_t then return false end
    if tick() < until_t then return true end
    S.giver_blacklist[g.model] = nil
    return false
end

local function find_nearest_giver(pos, skip_blacklist)
    local best, best_d = nil, math.huge
    for _, g in ipairs(S.givers) do
        if g.model and g.model.Parent and g.root and g.root.Parent then
            if not skip_blacklist or not is_giver_blacklisted(g) then
                local d = (g.root.Position - pos).Magnitude
                if d < best_d then best, best_d = g, d end
            end
        end
    end
    return best, best_d
end

local function find_nearest_giver_with_quest(pos)
    local best, best_d = nil, math.huge
    for _, g in ipairs(S.givers) do
        if g.model and g.model.Parent and g.root and g.root.Parent then
            if not is_giver_blacklisted(g) and has_quest_billboard(g.model) then
                local d = (g.root.Position - pos).Magnitude
                if d < best_d then best, best_d = g, d end
            end
        end
    end
    return best, best_d
end

local function do_turn_in()
    local hrp = get_hrp()
    if not hrp then return false end
    local target = nil
    if S.current_giver and S.current_giver.model and S.current_giver.model.Parent
       and S.current_giver.root and S.current_giver.root.Parent
       and not is_giver_blacklisted(S.current_giver) then
        target = S.current_giver
    else
        target = find_nearest_giver(hrp.Position, true)
        if not target then return false end
        S.current_giver = target
    end
    local dist = (target.root.Position - hrp.Position).Magnitude
    -- FIX 3: travel timeout 60s
    if dist > 25 then
        if not S.turnin_travel_start then S.turnin_travel_start = tick() end
        if tick() - S.turnin_travel_start > TURNIN_TRAVEL_TIMEOUT then
            S.turnin_travel_start = nil
            S.giver_blacklist[target.model] = tick() + GIVER_BLACKLIST_TIME
            S.current_giver = nil
            return false
        end
        tween_to(target.root.Position, dist)
        set_status("سفر للمسلّم: " .. math.floor(dist) .. " ستود")
        return "traveling"
    end
    S.turnin_travel_start = nil
    cancel_tween()
    set_status("تسليم المهمة")
    if target.prompt and target.prompt.Parent then
        local hold = target.prompt.HoldDuration or 0
        pcall(function()
            if fireproximityprompt then fireproximityprompt(target.prompt) end
        end)
        pcall(function()
            target.prompt:InputHoldBegin()
            task.wait(hold + 0.25)
            target.prompt:InputHoldEnd()
        end)
    end
    task.wait(0.5)
    try_complete_quest_button()
    task.wait(0.7)
    if get_quest_title() == "" then return true end
    return false
end

-- FIX 9: sea progression warning
local function check_sea_progression(lv)
    if lv >= 700 and S.current_sea == 1 then
        set_status("لفلك " .. lv .. " — محتاج Sea 2 (الكويستات مش هتفيدك)")
        return false
    end
    if lv >= 1500 and S.current_sea == 2 then
        set_status("لفلك " .. lv .. " — محتاج Sea 3 (الكويستات مش هتفيدك)")
        return false
    end
    return true
end

farm_step = function()
    if not S.running then return end
    if not S.current_sea then
        set_status("PlaceId مجهول: " .. tostring(game.PlaceId))
        return
    end
    local lv = get_level()
    if not lv or lv < 1 then
        set_status("انتظار تحميل اللفل")
        return
    end
    if UI.level_label then UI.level_label.Text = "المستوى: " .. tostring(lv) end

    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then
        if populate_tools then populate_tools() end
        if not S.selected then
            set_status("لا سلاح — إيقاف")
            if stop then stop() end
            return
        end
    end

    local title = get_quest_title()

    if title == "" then
        if S.current_quest then
            S.last_title_lost = S.last_title_lost or tick()
            if tick() - S.last_title_lost < TITLE_LOST_TOLERANCE then
                S.mode = "wait_title"
                if UI.mode_label then UI.mode_label.Text = "الوضع: wait_title" end
                return
            end
        end
        S.last_title_lost = nil
        S.current_target = nil
        S.current_giver = nil
        S.current_quest = nil
        S.turnin_travel_start = nil
        stop_hover()
        S.cached_enemy = nil

        if not check_sea_progression(lv) then
            task.wait(2)
            return
        end

        local q = get_quest_for_level(lv)
        if not q then set_status("لا كويست للفل " .. lv); return end

        -- FIX 1: capture giver BEFORE accept
        local hrp_pre = get_hrp()
        local giver_candidate = nil
        if hrp_pre then
            local g1 = find_nearest_giver_with_quest(hrp_pre.Position)
            if g1 then
                giver_candidate = g1
            else
                giver_candidate = find_nearest_giver(hrp_pre.Position, true)
            end
        end

        set_status("قبول: " .. q.mob)
        local ok = accept_quest(q)
        if ok == true then
            S.current_quest = q
            S.enemy_fail_count = 0
            S.turnin_fail_count = 0
            if giver_candidate then S.current_giver = giver_candidate end
            if UI.quest_label then UI.quest_label.Text = "المهمة: " .. q.mob end
        elseif ok == "boss" then
            set_status("كويست بوس — تجاهل")
            task.wait(1)
        else
            set_status("فشل القبول — إعادة")
            task.wait(4)
        end
        return
    end

    S.last_title_lost = nil

    if is_boss_title(title) then
        if S.current_quest then
            S.abandoned[S.current_quest.quest .. "_" .. S.current_quest.idx] = tick()
        end
        abandon_quest()
        S.current_quest = nil
        S.current_giver = nil
        S.current_target = nil
        stop_hover()
        set_status("بوس — تم التجاهل")
        task.wait(1)
        return
    end

    if is_return_title(title) then
        S.current_target = nil
        stop_hover()
        S.cached_enemy = nil
        local ok = do_turn_in()
        if ok == true then
            S.current_quest = nil
            S.current_giver = nil
            S.turnin_fail_count = 0
            S.turnin_travel_start = nil
        elseif ok == "traveling" then
            -- don't count as fail
        else
            S.turnin_fail_count = (S.turnin_fail_count or 0) + 1
            -- FIX 10: blacklist current giver, clear it for retry
            if S.current_giver and S.current_giver.model then
                S.giver_blacklist[S.current_giver.model] = tick() + GIVER_BLACKLIST_TIME
            end
            S.current_giver = nil
            if S.turnin_fail_count > TURNIN_FAIL_LIMIT then
                set_status("فشل التسليم — إلغاء")
                abandon_quest()
                S.current_quest = nil
                S.turnin_fail_count = 0
                S.turnin_travel_start = nil
            end
        end
        task.wait(0.5)
        return
    end

    if not S.current_quest then
        S.current_quest = get_quest_for_level(lv)
        if not S.current_quest then set_status("لا كويست"); return end
    end
    local q = S.current_quest
    local mob = get_mob_from_title(title) or q.mob

    if not S.current_target
        or not S.current_target.root or not S.current_target.root.Parent
        or not S.current_target.hum or not S.current_target.hum.Parent
        or S.current_target.hum.Health <= 0 then
        if S.current_target then
            restore_hitbox(S.current_target.root)
            S.current_target = nil
            stop_hover()
        end
        local target = find_quest_enemy(mob)
        if target then
            S.current_target = target
            S.enemy_fail_count = 0
            start_hover(target)
            S.mode = "hunt:" .. mob
            if UI.quest_label then UI.quest_label.Text = "المهمة: " .. mob end
            set_status("قتال: " .. target.model.Name)
        else
            S.enemy_fail_count = (S.enemy_fail_count or 0) + 1
            if S.enemy_fail_count > ENEMY_FAIL_LIMIT then
                set_status("لا يوجد وحش — إلغاء وإعادة")
                abandon_quest()
                S.abandoned[q.quest .. "_" .. q.idx] = tick()
                S.current_quest = nil
                S.current_giver = nil
                S.current_target = nil
                S.cached_enemy = nil
                S.enemy_fail_count = 0
                task.wait(4)
                return
            end
            set_status("بحث: " .. mob .. " (" .. tostring(S.enemy_fail_count) .. ")")
            S.mode = "search:" .. mob
            local hrp = get_hrp()
            if hrp then
                local g = find_nearest_giver(hrp.Position, true)
                if g and (g.root.Position - hrp.Position).Magnitude > 200 then
                    tween_to(g.root.Position, nil)
                end
            end
        end
        return
    end

    if not S.hover_bp then start_hover(S.current_target) end
    update_hover()
end

populate_tools = function()
    local scroll = UI.scroll
    if not scroll then return end
    for _, c in ipairs(scroll:GetChildren()) do
        if c:IsA("TextButton") or c.Name == "NoItems" then c:Destroy() end
    end
    local tools = get_all_tools()
    S.items = tools
    if #tools == 0 then
        local ni = Instance.new("TextLabel")
        ni.Name = "NoItems"
        ni.Text = "لا أدوات — فعّل سلاح/فاكهة/أسلوب"
        ni.Size = UDim2.new(1, -8, 0, 30)
        ni.BackgroundTransparency = 1
        ni.TextColor3 = Color3.fromRGB(170, 180, 200)
        ni.Font = Enum.Font.GothamMedium
        ni.TextSize = 11
        ni.Parent = scroll
        S.selected = nil
        return
    end
    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then
        S.selected = get_best_weapon()
    end
    local buttons = {}
    for i, item in ipairs(tools) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = i
        b.Text = item.name .. (item.equipped and " ●" or "")
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 11
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.BackgroundColor3 = (S.selected and S.selected.name == item.name) and Color3.fromRGB(45, 120, 220) or Color3.fromRGB(24, 30, 42)
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Size = UDim2.new(1, -8, 0, 24)
        b.Parent = scroll
        local bcc = Instance.new("UICorner"); bcc.CornerRadius = UDim.new(0, 6); bcc.Parent = b
        buttons[i] = b
        b.MouseButton1Click:Connect(function()
            for _, bb in ipairs(buttons) do bb.BackgroundColor3 = Color3.fromRGB(24, 30, 42) end
            b.BackgroundColor3 = Color3.fromRGB(45, 120, 220)
            S.selected = item
            if item.category == "fruit" and not item.best_remote then
                local cl = item.tool:FindFirstChild("Client")
                if cl then
                    for _, r in ipairs(cl:GetChildren()) do
                        if r:IsA("RemoteEvent") then item.best_remote = r; break end
                    end
                end
            end
        end)
    end
end

start = function()
    S.gen = S.gen + 1
    S.running = true
    S.last_attack = 0; S.last_buso = 0; S.last_skill = 0
    S.last_quest_attempt = 0
    S.enemy_fail_count = 0; S.turnin_fail_count = 0
    S.last_title_lost = nil
    S.turnin_travel_start = nil
    S.attack_gap = get_attack_gap()
    get_net(true)
    set_status("شغال")
    UI.start_btn.Text = "إيـقـاف"
    UI.start_btn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    UI.combat_label.Text = "الكومبات: " .. S.combat_status

    local my_gen = S.gen

    task.spawn(function()
        while S.running and S.gen == my_gen do
            local ok, err = pcall(farm_step)
            if not ok then warn("[Octavius] farm:", err) end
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
            local ok = pcall(use_skills_if_ready)
            task.wait(0.5)
        end
    end)
    task.spawn(function()
        while S.running and S.gen == my_gen do
            if S.current_target and not S.hover_bp then
                pcall(function() start_hover(S.current_target) end)
            end
            task.wait(0.2)
        end
    end)
    task.spawn(function()
        while S.running and S.gen == my_gen do
            if not S.net_ok then get_net(true) end
            task.wait(10)
        end
    end)
end

stop = function()
    S.gen = S.gen + 1
    S.running = false
    stop_hover()
    cancel_tween()
    for root, _ in pairs(S.hitbox_originals) do
        restore_hitbox(root)
    end
    S.current_target = nil
    S.cached_enemy = nil
    S.enemy_fail_count = 0
    S.turnin_travel_start = nil
    set_status("متوقف")
    UI.start_btn.Text = "ابـدأ التفريم"
    UI.start_btn.BackgroundColor3 = Color3.fromRGB(45, 120, 220)
end

make_ui()
boot_scan()
setup_events()
populate_tools()

if UI.start_btn then
    UI.start_btn.MouseButton1Click:Connect(function()
        if not S.selected then populate_tools() end
        if not S.selected then
            set_status("اختر سلاح أولاً")
            return
        end
        if S.running then stop() else start() end
    end)
end

if UI.close_btn then
    UI.close_btn.MouseButton1Click:Connect(function()
        stop()
        disconnect_events()
        if UI.screen then pcall(function() UI.screen:Destroy() end) end
        if UI.restore then pcall(function() UI.restore:Destroy() end) end
    end)
end

if UI.fast_btn then
    UI.fast_btn.MouseButton1Click:Connect(function()
        S.fast_attack = not S.fast_attack
        UI.fast_btn.Text = "Fast Attack: " .. (S.fast_attack and "ON" or "OFF")
        UI.fast_btn.TextColor3 = S.fast_attack and Color3.fromRGB(80, 220, 140) or Color3.fromRGB(220, 80, 80)
        S.last_gap_calc = 0  -- force recalculation
    end)
end

if UI.hitbox_btn then
    UI.hitbox_btn.MouseButton1Click:Connect(function()
        S.hitbox_expand = not S.hitbox_expand
        UI.hitbox_btn.Text = "Hitbox Expand: " .. (S.hitbox_expand and "ON (12×12)" or "OFF")
        UI.hitbox_btn.TextColor3 = S.hitbox_expand and Color3.fromRGB(80, 220, 140) or Color3.fromRGB(200, 210, 230)
        if not S.hitbox_expand then
            for root, _ in pairs(S.hitbox_originals) do restore_hitbox(root) end
        end
    end)
end

task.spawn(function()
    local t = 0
    while UI.screen and UI.screen.Parent do
        task.wait(0.5); t = t + 0.5
        if t >= 1.5 then
            t = 0
            local lv = get_level()
            if lv and S.last_level and lv >= S.last_level + 50 then
                S.abandoned = {}
                S.accept_fails = {}
                S.giver_blacklist = {}
                S.last_level = lv
            elseif lv then
                S.last_level = lv
            end
            -- periodic cleanup
            for k, v in pairs(S.abandoned) do
                if tick() - v > ABANDONED_TTL then S.abandoned[k] = nil end
            end
            for k, v in pairs(S.giver_blacklist) do
                if tick() >= v then S.giver_blacklist[k] = nil end
            end
            if UI.diag_label then
                local en = 0; for _ in pairs(S.tracker) do en = en + 1 end
                local ab = 0; for _ in pairs(S.abandoned) do ab = ab + 1 end
                UI.diag_label.Text = string.format("Lvl:%s Ping:%d En:%d Gv:%d Ab:%d",
                    lv and tostring(lv) or "?", math.floor(get_ping()), en, #S.givers, ab)
            end
            if UI.mode_label then UI.mode_label.Text = "الوضع: " .. (S.mode or "idle") end
            if not S.running then
                local sig = ""
                for _, it in ipairs(get_all_tools()) do sig = sig .. it.name .. "|" end
                if sig ~= S.last_sig then
                    S.last_sig = sig
                    populate_tools()
                end
            end
        end
    end
end)

LP.CharacterAdded:Connect(function()
    task.wait(1)
    S.current_target = nil
    S.cached_enemy = nil
    S.turnin_travel_start = nil
    stop_hover()
    for root, _ in pairs(S.hitbox_originals) do restore_hitbox(root) end
    S.last_buso = 0
end)

task.spawn(function()
    while UI.screen and UI.screen.Parent do
        task.wait(45)
        if S.running then
            local en = 0; for _ in pairs(S.tracker) do en = en + 1 end
            if en < 3 then pcall(boot_scan) end
        end
    end
end)

pcall(function()
    if getconnections then
        for _, c in ipairs(getconnections(LP.Idled)) do
            pcall(function() c:Disable() end)
        end
    end
end)

set_status(S.current_sea and ("جاهز — Sea " .. tostring(S.current_sea)) or ("PlaceId مجهول: " .. tostring(game.PlaceId)))
if boot_screen then pcall(function() boot_screen:Destroy() end) end

end)

if not ok_main then
    boot_err(main_err)
end

pcall(function()
    local SCRIPT_URL = "PASTE_YOUR_SCRIPT_URL_HERE"
    if SCRIPT_URL == "PASTE_YOUR_SCRIPT_URL_HERE" then return end
    local qot = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if qot then
        qot("loadstring(game:HttpGet('" .. SCRIPT_URL .. "'))()")
    end
end)