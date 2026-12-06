-- language: lua, target: Blox Fruits / Delta executor
-- Octavius v17 — complete, working, fast attack, reliable accept
-- ============================================================

local Players             = game:GetService("Players")
local TweenService        = game:GetService("TweenService")
local VirtualUser         = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Stats               = game:GetService("Stats")
local local_player        = Players.LocalPlayer

local S = {
    running = false, gen = 0,
    gui = nil, frame = nil, restore_gui = nil,
    stats_lbl = nil, dot = nil, level_lbl = nil, diag_lbl = nil, mode_lbl = nil,
    start_btn = nil, close_btn = nil, min_btn = nil, close_x = nil,
    scroll = nil, sgrad = nil, tweens = {}, min_hide = {},
    minimized = false, mode = "idle",
    items = {}, selected = nil,
    boss_blacklist = {}, giver_cooldowns = {}, giver_fails = {},
    current_target = nil, current_giver = nil,
    accepted_at = nil, quest_origin = nil, quest_mob_name = nil,
    quest_name_fail = 0,
    target_hp_start = nil, target_started_at = nil,
    hover_bp = nil, last_hover_pos = nil, last_lookat = 0,
    kills_since_accept = 0, no_enemy_since = nil,
    last_teleport = 0, last_prompt_fire = 0, last_second_accept = 0,
    last_target_scan = 0, last_quest_scan = 0,
    last_char_cache = 0, cached_char = nil, cached_root = nil,
    last_sig = "", last_level = nil,
    char_conn = nil, event_conns = {},
    skill_cd = {},
    nearest_giver_info = nil,
}

local Tracker = { map = {} }
local Givers = {}
local GiverSet = {}
local ShopSet = {}
local Shared = { nearest = nil }

local BOSS_NAMES = {
    "gorilla king", "yeti", "darkbeard", "saber expert",
    "cyborg", "greybeard", "fishman lord", "diamond", "ice admiral",
    "thunder god", "wysper", "longma",
    "rip indra", "cake prince", "dough king", "cursed captain", "soul reaper",
    "karp", "captain elephant", "cake queen", "head chef",
    "cursed skeleton", "dark knight", "don swan", "benjamin", "bobby",
}

local GIVER_LEVEL_MAP = {
    ["bandit"] = {1, 15}, ["brutal"] = {15, 30},
    ["marine captain"] = {20, 35}, ["monkey"] = {20, 30},
    ["pirate"] = {30, 50}, ["brute"] = {50, 75},
    ["desert bandit"] = {75, 100}, ["desert officer"] = {80, 105},
    ["snow bandit"] = {100, 125}, ["snowman"] = {105, 130},
    ["vice admiral"] = {125, 150}, ["god's guard"] = {150, 175},
    ["winged warrior"] = {155, 180}, ["swan pirate"] = {175, 200},
    ["galley pirate"] = {180, 210}, ["pirate captain"] = {200, 225},
    ["raider"] = {210, 240}, ["ghost"] = {225, 250},
    ["living zombie"] = {230, 260}, ["snow trooper"] = {250, 275},
    ["warden"] = {255, 280}, ["goblin"] = {275, 300},
    ["fishman"] = {300, 325}, ["merman"] = {305, 330},
    ["musketeer"] = {325, 350}, ["guardian"] = {330, 360},
    ["vampire"] = {350, 375}, ["demonic soul"] = {355, 380},
    ["candy rebel"] = {375, 400}, ["candy pirate"] = {380, 410},
    ["reborn skeleton"] = {400, 450}, ["brigade"] = {450, 500},
    ["order"] = {455, 510}, ["elite pirate"] = {500, 550},
    ["tiki"] = {550, 600}, ["sphinx guard"] = {600, 650},
    ["sphinx cultist"] = {605, 660}, ["mythological pirate"] = {650, 750},
}

local SHOP_PROMPT_WORDS = {"buy", "sell", "shop", "trade", "open", "اشتري", "بيع", "متجر"}
local SHOP_MODEL_WORDS  = {"dealer", "seller", "merchant", "shop", "trader", "blacksmith",
                            "بائع", "تاجر", "متجر", "حداد"}
local QUEST_BUTTON_TEXTS = {
    "accept", "accept quest", "start", "start quest", "begin", "begin quest",
    "complete", "turn in", "turn-in", "finish", "claim", "ok", "yes", "confirm", "next",
    "قبول", "ابدأ", "بدء", "إتمام", "اتمام", "إنهاء", "انهاء", "تسليم",
    "استلام", "متابعة", "موافق", "نعم", "تأكيد", "تفعيل",
}
local NEGATIVE_GUI_NAMES = {
    "shop", "store", "inventory", "settings", "options",
    "mainmenu", "trademenu", "spawnmenu", "deathscreen",
    "codes", "gift", "premium", "robux", "product", "purchase",
}

-- attack rate SLOWED to actually land (v17: 40ms → 160ms base)
local ATTACK_PROFILE = {
    fruit = {burst = 6, wait_ms = 130, wait_sd = 15, skill_every = 2},
    sword = {burst = 7, wait_ms = 150, wait_sd = 18, skill_every = 3},
    style = {burst = 7, wait_ms = 140, wait_sd = 16, skill_every = 3},
    gun   = {burst = 4, wait_ms = 200, wait_sd = 25, skill_every = 2},
    other = {burst = 5, wait_ms = 170, wait_sd = 20, skill_every = 3},
}

local SKILL_BY_CAT = {
    fruit = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F},
    sword = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C},
    style = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C},
    gun   = {Enum.KeyCode.Z},
    other = {Enum.KeyCode.Z},
}
local SKILL_COOLDOWN = 2.0

local MAX_QUEST_RADIUS = 800
local ACCEPT_VERIFY_TIME = 30
local ACCEPT_FAIL_COOLDOWN = 5   -- retry fast if dialog failed
local ACCEPT_FAIL_COOLDOWN_FINAL = 60  -- 3 fails → long cooldown
local TARGET_STALL_TIME = 10
local TARGET_SCAN_INTERVAL = 0.35
local QUEST_INFO_SCAN_INTERVAL = 2.5
local ACCEPT_GRACE_FRESH = 30    -- no kills yet → patient
local ACCEPT_GRACE_DONE = 8      -- kills done → move on fast
local IDLE_BEFORE_GIVER = 8

local C = {
    bg = Color3.fromRGB(8, 10, 16), panel = Color3.fromRGB(16, 20, 28),
    panel2 = Color3.fromRGB(24, 30, 42), border = Color3.fromRGB(60, 140, 220),
    text = Color3.fromRGB(255, 255, 255), text2 = Color3.fromRGB(170, 180, 200),
    accent = Color3.fromRGB(45, 120, 220), accent_h = Color3.fromRGB(70, 150, 245),
    disabled = Color3.fromRGB(70, 80, 100), green = Color3.fromRGB(80, 220, 140),
    red = Color3.fromRGB(220, 80, 80), yellow = Color3.fromRGB(230, 200, 80),
}

local function pcall_ret(fn, ...)
    local ok, r = pcall(fn, ...)
    if ok then return r end
    return nil
end

local function get_ping()
    return pcall_ret(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end) or 100
end

local function gauss(base_ms, sd_ms)
    local u1 = math.random()
    local u2 = math.random()
    if u1 < 1e-9 then u1 = 1e-9 end
    local z = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
    local v = base_ms / 1000 + z * (sd_ms / 1000)
    return math.max(0.05, v)
end

local function get_cr()
    local now = os.clock()
    if now - S.last_char_cache < 0.12 then
        return S.cached_char, S.cached_root
    end
    S.last_char_cache = now
    S.cached_char = local_player.Character
    S.cached_root = S.cached_char and S.cached_char:FindFirstChild("HumanoidRootPart")
    return S.cached_char, S.cached_root
end

local function fresh_cr()
    local char = local_player.Character
    return char, char and char:FindFirstChild("HumanoidRootPart")
end

local function is_boss_name(name)
    local n = (name or ""):lower()
    for _, b in ipairs(BOSS_NAMES) do
        if n:find(b, 1, true) then return true end
    end
    return false
end

local function giver_level_range(name)
    local n = (name or ""):lower()
    for key, range in pairs(GIVER_LEVEL_MAP) do
        if n:find(key, 1, true) then return range[1], range[2] end
    end
    return nil, nil
end

local function is_level_appropriate(giver, player_level)
    if not player_level then return true end
    local min, max = giver_level_range(giver.model.Name)
    if not min then return true end
    return player_level >= (min - 10) and player_level <= (max + 15)
end

-- ====== Quest mob name extraction (FIXED regex) ======
local function try_extract_quest_mob_name()
    local pg = local_player:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, gui in ipairs(pg:GetChildren()) do
        if gui:IsA("ScreenGui") and gui.Enabled then
            for _, desc in ipairs(gui:GetDescendants()) do
                if desc:IsA("TextLabel") or desc:IsA("TextButton") then
                    local txt = (desc.Text or ""):lower()
                    local m = txt:match("defeat%s+%d+%s+([%w]+)")
                        or txt:match("defeat%s+([%w]+)")
                        or txt:match("kill%s+%d+%s+([%w]+)")
                        or txt:match("kill%s+([%w]+)")
                        or txt:match("hunt%s+%d+%s+([%w]+)")
                        or txt:match("eliminate%s+%d+%s+([%w]+)")
                        or txt:match("(%w+)%s+x%s+%d+")
                        or txt:match("(%w+)%s+%(%d+/%d+%)")
                        or txt:match("(%w+)%s+defeated")
                    if m and #m >= 3 and m ~= "the" and m ~= "and" then
                        return m:lower()
                    end
                end
            end
        end
    end
    return nil
end

-- ====== Billboard detection (FIXED — :find instead of ==) ======
local function has_quest_billboard(model)
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BillboardGui") then
            for _, desc in ipairs(child:GetDescendants()) do
                if desc:IsA("TextLabel") then
                    local txt = desc.Text or ""
                    if txt:find("!", 1, true) or txt:find("?", 1, true) then
                        return true
                    end
                    if txt:lower():find("quest", 1, true) then return true end
                end
            end
        end
    end
    return false
end

-- ====== Shops ======
local function is_shop_prompt(prompt, model)
    local ptxt = ((prompt.ObjectText or "") .. " " .. (prompt.ActionText or "")):lower()
    for _, w in ipairs(SHOP_PROMPT_WORDS) do
        if ptxt:find(w, 1, true) then return true end
    end
    local mname = (model.Name or ""):lower()
    for _, w in ipairs(SHOP_MODEL_WORDS) do
        if mname:find(w, 1, true) then return true end
    end
    return false
end

local function try_register_shop(prompt)
    if not prompt or not prompt.Parent then return end
    local p = prompt.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            if not GiverSet[p] and is_shop_prompt(prompt, p) then ShopSet[p] = true end
            return
        end
        p = p.Parent
    end
end

-- ====== Givers ======
local function try_register_giver(prompt)
    if not prompt or not prompt.Parent then return end
    for _, g in ipairs(Givers) do
        if g.prompt == prompt then return end
    end
    local p = prompt.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            local txt = ((prompt.ObjectText or "") .. " " .. (prompt.ActionText or "") .. " " .. p.Name):lower()
            local matches = txt:find("quest") or txt:find("talk") or txt:find("مهمة")
                         or txt:find("citizen") or txt:find("dialog")
                         or has_quest_billboard(p)
            if matches then
                local gr = p:FindFirstChild("HumanoidRootPart")
                if gr then
                    table.insert(Givers, {model=p, prompt=prompt, root=gr})
                    GiverSet[p] = prompt
                end
            end
            return
        end
        p = p.Parent
    end
end

-- ====== ClickDetector support ======
local function try_register_clickdetector(cd)
    if not cd or not cd.Parent then return end
    local p = cd.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            if not GiverSet[p] and not ShopSet[p] then
                local gr = p:FindFirstChild("HumanoidRootPart")
                if gr and has_quest_billboard(p) then
                    table.insert(Givers, {model=p, prompt=nil, clickdetector=cd, root=gr})
                    GiverSet[p] = cd
                end
            end
            return
        end
        p = p.Parent
    end
end

local function boot_scan_givers_and_shops()
    Givers = {}; GiverSet = {}; ShopSet = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then try_register_giver(d) end
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then try_register_shop(d) end
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ClickDetector") then try_register_clickdetector(d) end
    end
end

local function cleanup_givers()
    local to_remove = {}
    for i, g in ipairs(Givers) do
        if not g.model.Parent or not g.root.Parent then
            table.insert(to_remove, i)
        elseif g.prompt and not g.prompt.Parent then
            table.insert(to_remove, i)
        end
    end
    for i = #to_remove, 1, -1 do
        local g = Givers[to_remove[i]]
        GiverSet[g.model] = nil
        table.remove(Givers, to_remove[i])
    end
end

-- ====== Enemies (FIXED: no boss filter — quest mobs might match boss names) ======
local function track_humanoid(hum)
    if not hum or not hum.Parent or Tracker.map[hum] then return end
    local m = hum.Parent
    if not m:IsA("Model") then return end
    if Players:GetPlayerFromCharacter(m) then return end
    if GiverSet[m] or ShopSet[m] then return end
    local root = m:FindFirstChild("HumanoidRootPart")
    if not root then return end
    if root.Anchored and hum.WalkSpeed == 0 then return end
    Tracker.map[hum] = {model=m, hum=hum, root=root}
end

local function boot_scan_enemies()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.ClassName == "Humanoid" then track_humanoid(d) end
    end
end

-- ====== FIXED name matcher (singular/plural aware) ======
local function normalize_name(s)
    s = (s or ""):lower()
    s = s:gsub("ies$", "y")
    s = s:gsub("es$", "")
    s = s:gsub("s$", "")
    return s
end

local function name_matches_quest(model_name, quest_name)
    if not quest_name or not model_name then return false end
    local mn = normalize_name(model_name)
    local qn = normalize_name(quest_name)
    if mn == qn then return true end
    if mn:find(qn, 1, true) then return true end
    if qn:find(mn, 1, true) then return true end
    if #mn >= 4 and #qn >= 4 and mn:sub(1, 4) == qn:sub(1, 4) then return true end
    return false
end

local function refresh_nearest()
    Shared.nearest = nil
    local _, my_root = get_cr()
    if not my_root then return end
    local my = my_root.Position
    local bn, bd = nil, 1200
    local to_remove = nil
    -- relax name filter after 5 fails
    local use_name_filter = S.quest_mob_name and S.quest_name_fail < 5
    for hum, entry in pairs(Tracker.map) do
        if not entry.model.Parent or GiverSet[entry.model] or ShopSet[entry.model] then
            to_remove = to_remove or {}
            table.insert(to_remove, hum)
        else
            if not entry.root or not entry.root.Parent then
                entry.root = entry.model:FindFirstChild("HumanoidRootPart")
            end
            if entry.root and hum.Parent and hum.Health > 0 then
                local valid = true
                if use_name_filter then
                    if not name_matches_quest(entry.model.Name, S.quest_mob_name) then
                        valid = false
                    end
                end
                if valid and S.quest_origin and S.current_giver then
                    if (entry.root.Position - S.quest_origin).Magnitude > MAX_QUEST_RADIUS then
                        valid = false
                    end
                end
                if valid then
                    local d = (entry.root.Position - my).Magnitude
                    if d < bd then bn = entry; bd = d end
                end
            end
        end
    end
    if to_remove then
        for _, h in ipairs(to_remove) do Tracker.map[h] = nil end
    end
    Shared.nearest = bn
end

-- ====== Hover ======
local function get_hover_bp()
    local _, root = fresh_cr()
    if not root then return nil end
    if S.hover_bp and S.hover_bp.Parent == root then return S.hover_bp end
    local bp = root:FindFirstChild("__hover")
    if not bp then
        bp = Instance.new("BodyPosition")
        bp.Name = "__hover"
        bp.MaxForce = Vector3.new(5e4, 5e4, 5e4)
        bp.P = 3200; bp.D = 550
        pcall_ret(function() bp.Parent = root end)
    end
    S.hover_bp = bp
    return bp
end

local function compute_hover_pos(t)
    if not t or not t.model then return nil end
    local head = t.model:FindFirstChild("Head")
    local origin = head and head.Position or (t.root and t.root.Position)
    if not origin then return nil end
    local angle = math.random() * math.pi * 2
    local radius = 1.8 + math.random() * 0.8
    local vertical = 2 + math.random() * 1.0
    return origin + Vector3.new(math.cos(angle) * radius, vertical, math.sin(angle) * radius)
end

local function start_hover(t)
    if not t or not t.root or not t.root.Parent then return end
    if not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
    local bp = get_hover_bp()
    if not bp then return end
    local pos = compute_hover_pos(t)
    if not pos then return end
    pcall_ret(function() bp.Position = pos end)
    S.last_hover_pos = t.root.Position
    S.last_lookat = tick()
    S.target_hp_start = t.hum.Health
    S.target_started_at = tick()
    local _, root = fresh_cr()
    if root then
        pcall_ret(function() root.CFrame = CFrame.lookAt(root.Position, t.root.Position) end)
    end
end

local function update_hover(t)
    if not t or not t.root or not t.root.Parent then return end
    local bp = get_hover_bp()
    if not bp then return end
    if not S.last_hover_pos then S.last_hover_pos = t.root.Position; return end
    if (t.root.Position - S.last_hover_pos).Magnitude > 3 then
        S.last_hover_pos = t.root.Position
        local pos = compute_hover_pos(t)
        if pos then pcall_ret(function() bp.Position = pos end) end
    end
    if tick() - S.last_lookat > 0.1 then
        local _, root = fresh_cr()
        if root then
            S.last_lookat = tick()
            pcall_ret(function() root.CFrame = CFrame.lookAt(root.Position, t.root.Position) end)
        end
    end
end

local function unhover()
    if S.hover_bp then
        pcall_ret(function() S.hover_bp:Destroy() end)
        S.hover_bp = nil
    end
end

-- ====== Skills ======
local function fire_skill(category)
    local keys = SKILL_BY_CAT[category] or SKILL_BY_CAT.other
    local now = tick()
    for _, key in ipairs(keys) do
        local ready = S.skill_cd[key]
        if not ready or now >= ready then
            if keypress and keyrelease then
                pcall(function() keypress(key); keyrelease(key) end)
            else
                pcall(function() VirtualInputManager:SendKeyEvent(true, key, false, game) end)
                pcall(function() VirtualInputManager:SendKeyEvent(false, key, false, game) end)
            end
            S.skill_cd[key] = now + SKILL_COOLDOWN
            return
        end
    end
end

-- ====== Attack ======
local function is_valid_target(ct)
    if not ct then return false end
    if not ct.hum or not ct.hum.Parent then return false end
    if ct.hum.Health <= 0 then return false end
    if not ct.root or not ct.root.Parent then return false end
    return true
end

local function ensure_equipped(tool, char)
    if not tool or not tool.Parent then return false end
    if tool.Parent == char then return true end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    pcall_ret(function() hum:EquipTool(tool) end)
    local deadline = tick() + 0.6
    while tick() < deadline do
        if tool.Parent == char then return true end
        task.wait(0.03)
    end
    return tool.Parent == char
end

local function attack_burst(item)
    if not item or not item.tool then return end
    if not is_valid_target(S.current_target) then return end
    local char = local_player.Character
    if not char then return end
    if not ensure_equipped(item.tool, char) then return end
    task.wait(0.15)  -- let tool animation start

    local prof = ATTACK_PROFILE[item.category] or ATTACK_PROFILE.other
    for i = 1, prof.burst do
        if not S.running then return end
        if not is_valid_target(S.current_target) then return end
        if not item.tool.Parent or item.tool.Parent ~= char then return end

        local _, root = fresh_cr()
        if root and S.current_target.root and S.current_target.root.Parent then
            pcall_ret(function()
                root.CFrame = CFrame.lookAt(root.Position, S.current_target.root.Position)
            end)
        end

        if item.tool.Enabled ~= false then
            pcall_ret(function() item.tool:Activate() end)
            if item.category == "fruit" and item.best_remote and item.best_remote.Parent then
                pcall_ret(function() item.best_remote:FireServer() end)
            end
        end

        if i % prof.skill_every == 0 then fire_skill(item.category) end
        task.wait(gauss(prof.wait_ms, prof.wait_sd))
    end
end

-- ====== Tools ======
local FRUIT_NAMES = {
    "dough","kitsune","leopard","dragon","venom","shadow","buddha","portal",
    "rumble","light","dark","ice","magma","bomb","spike","flame","falcon",
    "chop","spring","kilo","rocket","spin","blade","smoke","love","spider",
    "sound","phoenix","rubber","barrier","revive","paw","gravity","quake",
    "control","spirit","gas","tiger","yeti","bird","mammoth","pain",
    "creation","earth","blizzard","diamond","eagle","mochi","ghost",
    "string","snow","sand","door","human","eat","fruit",
}

local function category_of(t)
    if not t or not t:IsA("Tool") then return nil end
    local n = t.Name:lower()
    for _, f in ipairs(FRUIT_NAMES) do
        if n:find(f, 1, true) then return "fruit" end
    end
    if n:find("sword") or n:find("blade") or n:find("katana") or n:find("cutlass")
       or n:find("saber") or n:find("rapier") or n:find("trident")
       or n:find("axe") or n:find("club") or n:find("spear")
       or n:find("scythe") or n:find("longsword") or n:find("pole")
       or n:find("staff") or n:find("kanabo") or n:find("bisento")
       or n:find("hatchet") or n:find("flail") or n:find("hammer") then return "sword" end
    if n:find("gun") or n:find("pistol") or n:find("rifle") or n:find("revolver")
       or n:find("bazooka") or n:find("cannon") or n:find("blaster")
       or n:find("shotgun") or n:find("launcher") or n:find("slingshot") then return "gun" end
    if n:find("combat") or n:find("black") or n:find("step") or n:find("superhuman")
       or n:find("fishman") or n:find("electric") or n:find("death")
       or n:find("shark") or n:find("style") then return "style" end
    return "other"
end

local function get_tools()
    local list, seen = {}, {}
    local char = local_player.Character
    if char then
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") then
                local cat = category_of(t)
                if cat then
                    table.insert(list, {tool=t, name=t.Name, category=cat, equipped=true})
                    seen[t.Name] = true
                end
            end
        end
    end
    local bp = local_player:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not seen[t.Name] then
                local cat = category_of(t)
                if cat then
                    table.insert(list, {tool=t, name=t.Name, category=cat, equipped=false})
                    seen[t.Name] = true
                end
            end
        end
    end
    return list
end

local function tools_sig()
    local list = get_tools()
    local n = {}
    for _, i in ipairs(list) do table.insert(n, i.name) end
    table.sort(n)
    return table.concat(n, "|")
end

local function get_level()
    local p = local_player
    local data = p:FindFirstChild("Data")
    if data then
        local lv = data:FindFirstChild("Level")
        if lv and (lv:IsA("IntValue") or lv:IsA("NumberValue")) then return tonumber(lv.Value) end
    end
    local ls = p:FindFirstChild("leaderstats")
    if ls then
        local lv = ls:FindFirstChild("Level")
        if lv and (lv:IsA("IntValue") or lv:IsA("NumberValue")) then return tonumber(lv.Value) end
    end
    local attr = p:GetAttribute("Level")
    if type(attr) == "number" then return attr end
    return nil
end

-- ====== Quest buttons — 5 retries, new-GUI detection ======
local function is_safe_gui(gui)
    local n = (gui.Name or ""):lower()
    for _, bad in ipairs(NEGATIVE_GUI_NAMES) do
        if n:find(bad, 1, true) then return false end
    end
    return true
end

local function count_enabled_guis()
    local pg = local_player:FindFirstChild("PlayerGui")
    if not pg then return 0 end
    local count = 0
    for _, child in ipairs(pg:GetChildren()) do
        if child:IsA("ScreenGui") and child.Enabled then count = count + 1 end
    end
    return count
end

local function fire_click(button)
    if getconnections then
        local conns = pcall_ret(function() return getconnections(button.MouseButton1Click) end)
        if conns and #conns > 0 then
            for _, conn in ipairs(conns) do
                pcall(function() conn.Function() end)
            end
            return true
        end
    end
    local abs = button.AbsolutePosition
    local size = button.AbsoluteSize
    if not abs or not size then return false end
    local x = abs.X + size.X / 2
    local y = abs.Y + size.Y / 2
    pcall_ret(function()
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(Vector2.new(x, y))
    end)
    task.wait(0.05)
    pcall_ret(function()
        VirtualUser:Button1Up(Vector2.new(x, y))
    end)
    return true
end

local function click_quest_button()
    local pg = local_player:FindFirstChild("PlayerGui")
    if not pg then return false end
    local candidates = {}
    for _, gui in ipairs(pg:GetChildren()) do
        if gui:IsA("ScreenGui") and gui.Enabled and is_safe_gui(gui) then
            for _, desc in ipairs(gui:GetDescendants()) do
                if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
                    local txt = ((desc.Text or "") .. " " .. (desc.Name or "")):lower()
                    for _, t in ipairs(QUEST_BUTTON_TEXTS) do
                        if txt:find(t, 1, true) then
                            table.insert(candidates, desc)
                            break
                        end
                    end
                end
            end
        end
    end
    for _, btn in ipairs(candidates) do
        if fire_click(btn) then
            task.wait(0.05)
            return true
        end
    end
    return false
end

local function fire_prompt_and_accept(giver)
    if not giver then return false end
    if tick() - S.last_prompt_fire < 1.2 then return false end

    local before_guis = count_enabled_guis()
    local fired = false

    if giver.prompt and giver.prompt.Parent and giver.prompt.Enabled ~= false then
        if type(fireproximityprompt) == "function" then
            fired = pcall_ret(fireproximityprompt, giver.prompt) ~= nil
        end
        if not fired then
            fired = pcall_ret(function()
                giver.prompt:InputHoldBegin()
                task.wait((giver.prompt.HoldDuration or 0) + 0.15)
                giver.prompt:InputHoldEnd()
                return true
            end) or false
        end
    elseif giver.clickdetector and giver.clickdetector.Parent then
        fired = pcall_ret(function()
            if fireclickdetector then fireclickdetector(giver.clickdetector) return true end
            return false
        end) or false
    end

    if not fired then
        if keypress and keyrelease then
            pcall(function() keypress(Enum.KeyCode.E); keyrelease(Enum.KeyCode.E) end)
            fired = true
        end
    end
    if not fired then return false end

    S.last_prompt_fire = tick()

    -- 5 retries with increasing waits + new-GUI detection
    for attempt = 1, 5 do
        task.wait(0.15 * attempt)
        if click_quest_button() then return true end
        local now_guis = count_enabled_guis()
        if now_guis > before_guis then
            task.wait(0.25)
            if click_quest_button() then return true end
        end
    end
    return false
end

-- ====== Events ======
local function setup_events()
    table.insert(S.event_conns, workspace.DescendantAdded:Connect(function(d)
        if d.ClassName == "Humanoid" then pcall(track_humanoid, d)
        elseif d.ClassName == "ProximityPrompt" then
            pcall(try_register_giver, d)
            pcall(try_register_shop, d)
        elseif d.ClassName == "ClickDetector" then
            pcall(try_register_clickdetector, d)
        end
    end))
    table.insert(S.event_conns, workspace.DescendantRemoving:Connect(function(d)
        if d.ClassName == "Humanoid" then Tracker.map[d] = nil end
    end))
end

local function disconnect_events()
    for _, c in ipairs(S.event_conns) do pcall_ret(function() c:Disconnect() end) end
    S.event_conns = {}
end

-- ====== Giver selection ======
local function find_best_giver(root, player_level)
    cleanup_givers()
    local best, bd = nil, math.huge
    for _, g in ipairs(Givers) do
        if g.model.Parent and g.root.Parent then
            if not S.boss_blacklist[g.model] then
                local cool = S.giver_cooldowns[g.model]
                if not cool or cool < tick() then
                    if is_level_appropriate(g, player_level) then
                        local d = (g.root.Position - root.Position).Magnitude
                        if d < bd then best = g; bd = d end
                    end
                end
            end
        end
    end
    return best, bd
end

local function find_giver_by_model(model)
    for _, g in ipairs(Givers) do
        if g.model == model and g.model.Parent and g.root.Parent then return g end
    end
    return nil
end

local function detect_nearby_giver()
    local _, root = fresh_cr()
    if not root then return false end
    local player_lv = get_level()
    local best, bd = nil, 500
    for _, g in ipairs(Givers) do
        if g.model.Parent and g.root.Parent then
            if is_level_appropriate(g, player_lv) then
                local d = (g.root.Position - root.Position).Magnitude
                if d < bd then best = g; bd = d end
            end
        end
    end
    if best then
        S.current_giver = best.model
        S.quest_origin = best.root.Position
        S.accepted_at = tick()
        S.kills_since_accept = 0
        return true
    end
    return false
end

-- ====== Main loop ======
local function main_loop(gen)
    task.spawn(function()
        while S.running and S.gen == gen do
            if not S.selected or (S.selected.tool and not S.selected.tool.Parent) then
                pcall(populate)
            end

            -- kill detection
            local ct = S.current_target
            if ct and ct.hum and ct.hum.Parent and ct.hum.Health <= 0 then
                S.kills_since_accept = S.kills_since_accept + 1
                S.quest_name_fail = 0  -- reset on kill
                S.current_target = nil; S.last_hover_pos = nil
                S.target_hp_start = nil; S.target_started_at = nil
                unhover()
            end

            -- target stall
            if S.current_target and S.target_hp_start and S.target_started_at
               and (tick() - S.target_started_at > TARGET_STALL_TIME) then
                local hp_now = S.current_target.hum and S.current_target.hum.Health
                if hp_now and hp_now > (S.target_hp_start - 10) then
                    S.current_target = nil; S.last_hover_pos = nil
                    S.target_hp_start = nil; S.target_started_at = nil
                    unhover()
                else
                    S.target_hp_start = hp_now; S.target_started_at = tick()
                end
            end

            -- second accept attempt
            if S.current_giver and S.accepted_at
               and S.kills_since_accept == 0
               and (tick() - S.accepted_at > 12)
               and (tick() - S.last_second_accept > 15) then
                S.last_second_accept = tick()
                local g = find_giver_by_model(S.current_giver)
                if g then pcall(fire_prompt_and_accept, g) end
            end

            -- accept verify
            if S.current_giver and S.accepted_at
               and (tick() - S.accepted_at > ACCEPT_VERIFY_TIME)
               and S.kills_since_accept == 0 then
                local model = S.current_giver
                S.giver_fails[model] = (S.giver_fails[model] or 0) + 1
                if S.giver_fails[model] >= 3 then
                    S.giver_cooldowns[model] = tick() + ACCEPT_FAIL_COOLDOWN_FINAL
                else
                    S.giver_cooldowns[model] = tick() + ACCEPT_FAIL_COOLDOWN
                end
                S.current_giver = nil; S.accepted_at = nil; S.quest_origin = nil
            end

            -- throttled target scan
            if tick() - S.last_target_scan > TARGET_SCAN_INTERVAL then
                refresh_nearest()
                S.last_target_scan = tick()
                if S.quest_mob_name then
                    local any_match = false
                    for hum, entry in pairs(Tracker.map) do
                        if entry.model.Parent and entry.hum.Health > 0 then
                            if name_matches_quest(entry.model.Name, S.quest_mob_name) then
                                any_match = true; break
                            end
                        end
                    end
                    if not any_match then
                        S.quest_name_fail = S.quest_name_fail + 1
                    end
                end
            end
            local t = Shared.nearest

            if t then
                S.no_enemy_since = nil
                S.mode = "hunt:" .. t.model.Name
                if S.current_target ~= t then
                    S.current_target = t
                    start_hover(t)
                else
                    update_hover(t)
                end
                if S.selected and S.selected.tool and S.selected.tool.Parent then
                    attack_burst(S.selected)
                end
            else
                S.current_target = nil; S.last_hover_pos = nil
                S.target_hp_start = nil; S.target_started_at = nil
                unhover()

                S.no_enemy_since = S.no_enemy_since or tick()
                local idle = tick() - S.no_enemy_since

                -- boss detection
                if idle > 20 and S.current_giver and S.accepted_at
                   and S.kills_since_accept >= 1 and S.kills_since_accept <= 2 then
                    S.boss_blacklist[S.current_giver] = true
                    S.current_giver = nil; S.accepted_at = nil; S.quest_origin = nil
                end

                -- grace period: patient if no kills yet
                local grace_time = ACCEPT_GRACE_DONE
                if S.kills_since_accept == 0 and S.current_giver then
                    grace_time = ACCEPT_GRACE_FRESH
                end
                local grace_ok = not S.accepted_at or (tick() - S.accepted_at > grace_time)
                local min_idle = IDLE_BEFORE_GIVER

                if idle > min_idle and grace_ok then
                    S.mode = "seek_giver"
                    local _, root = get_cr()
                    if root then
                        local player_lv = get_level()
                        local giver, bd = nil, math.huge
                        if S.current_giver then
                            local g = find_giver_by_model(S.current_giver)
                            if g and is_level_appropriate(g, player_lv) then
                                giver = g
                                bd = (g.root.Position - root.Position).Magnitude
                            else
                                S.current_giver = nil; S.accepted_at = nil; S.quest_origin = nil
                            end
                        end
                        if not giver then giver, bd = find_best_giver(root, player_lv) end

                        if giver then
                            S.nearest_giver_info = string.format("%s (%.0f st)", giver.model.Name, bd)
                            local max_act = (giver.prompt and giver.prompt.MaxActivationDistance) or 10
                            local fire_dist = max_act * 0.85
                            local tp_dist = max_act * 0.55

                            if bd > fire_dist then
                                S.mode = "teleport_giver"
                                local need = 0.6 + math.random() * 0.4
                                if os.clock() - S.last_teleport > need then
                                    local dir = root.Position - giver.root.Position
                                    if dir.Magnitude < 1 then dir = Vector3.new(1, 0, 0) end
                                    dir = Vector3.new(dir.X, 0, dir.Z)
                                    if dir.Magnitude < 0.1 then dir = Vector3.new(1, 0, 0) end
                                    dir = dir.Unit
                                    local target_pos = giver.root.Position + dir * tp_dist
                                    pcall(function() root.CFrame = CFrame.new(target_pos) end)
                                    S.last_teleport = os.clock()
                                end
                            else
                                S.mode = "accept"
                                local clicked = fire_prompt_and_accept(giver)
                                if clicked then
                                    S.current_giver = giver.model
                                    S.accepted_at = tick()
                                    S.quest_origin = giver.root.Position
                                    S.kills_since_accept = 0
                                    S.quest_name_fail = 0
                                    S.giver_fails[giver.model] = 0
                                    S.no_enemy_since = tick()
                                    -- re-extract quest name
                                    task.wait(0.5)
                                    S.quest_mob_name = try_extract_quest_mob_name()
                                else
                                    S.giver_fails[giver.model] = (S.giver_fails[giver.model] or 0) + 1
                                    if S.giver_fails[giver.model] >= 3 then
                                        S.giver_cooldowns[giver.model] = tick() + ACCEPT_FAIL_COOLDOWN_FINAL
                                    else
                                        S.giver_cooldowns[giver.model] = tick() + ACCEPT_FAIL_COOLDOWN
                                    end
                                end
                            end
                        else
                            S.mode = "no_giver"
                            S.nearest_giver_info = "none"
                        end
                    end
                else
                    S.mode = "idle"
                end
            end
            task.wait(0.08)
        end
        unhover()
    end)
end

-- ====== UI ======
local function pick_ui_parent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local core = pcall_ret(function() return game:GetService("CoreGui") end)
    if core then
        local test = Instance.new("Folder")
        local ok = pcall(function() test.Parent = core end)
        test:Destroy()
        if ok then return core end
    end
    local pg = local_player:FindFirstChild("PlayerGui")
    if pg then return pg end
    local ok, pg2 = pcall(function() return local_player:WaitForChild("PlayerGui", 5) end)
    if ok and pg2 then return pg2 end
    return nil
end

local function build_ui(parent)
    local gui = Instance.new("ScreenGui")
    gui.Name = "Octavius_UI"; gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 370, 0, 380)
    frame.Position = UDim2.new(0.5, -185, 0.5, -190)
    frame.BackgroundColor3 = C.bg; frame.BorderSizePixel = 0
    frame.Active = true; frame.Draggable = true; frame.ClipsDescendants = true
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke", frame)
    st.Color = C.border; st.Thickness = 1.2; st.Transparency = 0.35

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 44); header.BackgroundColor3 = C.panel2
    header.BorderSizePixel = 0; header.ZIndex = 5; header.Parent = frame
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

    local title = Instance.new("TextLabel")
    title.Text = "⚓  أوكتافيوس"; title.Font = Enum.Font.GothamBold
    title.TextSize = 15; title.TextColor3 = C.text; title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, -100, 1, 0); title.Position = UDim2.new(0, 14, 0, 0)
    title.TextXAlignment = Enum.TextXAlignment.Left; title.ZIndex = 6
    title.Parent = header

    local min_btn = Instance.new("TextButton")
    min_btn.Text = "▁"; min_btn.Font = Enum.Font.GothamBold; min_btn.TextSize = 15
    min_btn.TextColor3 = C.text; min_btn.BackgroundColor3 = C.accent
    min_btn.BorderSizePixel = 0; min_btn.AutoButtonColor = false
    min_btn.Size = UDim2.new(0, 24, 0, 24); min_btn.Position = UDim2.new(1, -58, 0, 10)
    min_btn.ZIndex = 6; min_btn.Parent = header
    Instance.new("UICorner", min_btn).CornerRadius = UDim.new(0, 6)

    local close_x = Instance.new("TextButton")
    close_x.Text = "✕"; close_x.Font = Enum.Font.GothamBold; close_x.TextSize = 13
    close_x.TextColor3 = C.text; close_x.BackgroundColor3 = C.panel2
    close_x.BorderSizePixel = 0; close_x.AutoButtonColor = false
    close_x.Size = UDim2.new(0, 24, 0, 24); close_x.Position = UDim2.new(1, -30, 0, 10)
    close_x.ZIndex = 6; close_x.Parent = header
    Instance.new("UICorner", close_x).CornerRadius = UDim.new(0, 6)

    local lvl_f = Instance.new("Frame")
    lvl_f.Size = UDim2.new(1, -28, 0, 32); lvl_f.Position = UDim2.new(0, 14, 0, 54)
    lvl_f.BackgroundColor3 = C.panel; lvl_f.BorderSizePixel = 0; lvl_f.Parent = frame
    Instance.new("UICorner", lvl_f).CornerRadius = UDim.new(0, 8)

    local lvl_lbl = Instance.new("TextLabel")
    lvl_lbl.Text = "المستوى: ..."; lvl_lbl.Font = Enum.Font.GothamBold
    lvl_lbl.TextSize = 12; lvl_lbl.TextColor3 = C.text; lvl_lbl.BackgroundTransparency = 1
    lvl_lbl.Size = UDim2.new(1, -20, 1, 0); lvl_lbl.Position = UDim2.new(0, 10, 0, 0)
    lvl_lbl.TextXAlignment = Enum.TextXAlignment.Right; lvl_lbl.Parent = lvl_f

    local stat_f = Instance.new("Frame")
    stat_f.Size = UDim2.new(1, -28, 0, 28); stat_f.Position = UDim2.new(0, 14, 0, 92)
    stat_f.BackgroundColor3 = C.panel; stat_f.BorderSizePixel = 0; stat_f.Parent = frame
    Instance.new("UICorner", stat_f).CornerRadius = UDim.new(0, 8)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 8, 0, 8); dot.Position = UDim2.new(0, 10, 0.5, -4)
    dot.BackgroundColor3 = C.disabled; dot.BorderSizePixel = 0; dot.Parent = stat_f
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local stats_lbl = Instance.new("TextLabel")
    stats_lbl.Text = "الحالة: متوقف"; stats_lbl.Font = Enum.Font.GothamMedium
    stats_lbl.TextSize = 12; stats_lbl.TextColor3 = C.text2; stats_lbl.BackgroundTransparency = 1
    stats_lbl.Size = UDim2.new(1, -36, 1, 0); stats_lbl.Position = UDim2.new(0, 26, 0, 0)
    stats_lbl.TextXAlignment = Enum.TextXAlignment.Right; stats_lbl.Parent = stat_f

    local mode_f = Instance.new("Frame")
    mode_f.Size = UDim2.new(1, -28, 0, 22); mode_f.Position = UDim2.new(0, 14, 0, 124)
    mode_f.BackgroundColor3 = C.panel; mode_f.BorderSizePixel = 0; mode_f.Parent = frame
    Instance.new("UICorner", mode_f).CornerRadius = UDim.new(0, 8)

    local mode_lbl = Instance.new("TextLabel")
    mode_lbl.Text = "الوضع: idle"; mode_lbl.Font = Enum.Font.Code
    mode_lbl.TextSize = 10; mode_lbl.TextColor3 = C.yellow; mode_lbl.BackgroundTransparency = 1
    mode_lbl.Size = UDim2.new(1, -16, 1, 0); mode_lbl.Position = UDim2.new(0, 8, 0, 0)
    mode_lbl.TextXAlignment = Enum.TextXAlignment.Center; mode_lbl.Parent = mode_f

    local sec = Instance.new("TextLabel")
    sec.Text = "اختر سلاح/فاكهة/أسلوب للفرم"; sec.Font = Enum.Font.GothamBold
    sec.TextSize = 11; sec.TextColor3 = C.accent_h; sec.BackgroundTransparency = 1
    sec.Size = UDim2.new(1, -28, 0, 18); sec.Position = UDim2.new(0, 14, 0, 152)
    sec.TextXAlignment = Enum.TextXAlignment.Right; sec.Parent = frame

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -28, 0, 90); scroll.Position = UDim2.new(0, 14, 0, 172)
    scroll.BackgroundColor3 = C.panel; scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3; scroll.ScrollBarImageColor3 = C.accent
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    pcall_ret(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    scroll.Parent = frame
    Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 8)
    local ll = Instance.new("UIListLayout", scroll)
    ll.Padding = UDim.new(0, 3); ll.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", scroll)
    pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
    pad.PaddingLeft = UDim.new(0, 4); pad.PaddingRight = UDim.new(0, 4)

    local diag_lbl = Instance.new("TextLabel")
    diag_lbl.Text = "تشخيص: ..."; diag_lbl.Font = Enum.Font.Code
    diag_lbl.TextSize = 9; diag_lbl.TextColor3 = C.text2; diag_lbl.BackgroundTransparency = 1
    diag_lbl.Size = UDim2.new(1, -28, 0, 14); diag_lbl.Position = UDim2.new(0, 14, 0, 266)
    diag_lbl.TextXAlignment = Enum.TextXAlignment.Center; diag_lbl.Parent = frame

    local start_btn = Instance.new("TextButton")
    start_btn.Text = "ابـدأ التفريم"; start_btn.Font = Enum.Font.GothamBold
    start_btn.TextSize = 16; start_btn.TextColor3 = C.text; start_btn.BackgroundColor3 = C.accent
    start_btn.BorderSizePixel = 0; start_btn.AutoButtonColor = false
    start_btn.Size = UDim2.new(1, -110, 0, 44); start_btn.Position = UDim2.new(0, 14, 1, -56)
    start_btn.Parent = frame
    Instance.new("UICorner", start_btn).CornerRadius = UDim.new(0, 10)
    local sgrad = Instance.new("UIGradient", start_btn)
    sgrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.accent_h),
        ColorSequenceKeypoint.new(1, C.accent),
    })
    sgrad.Rotation = 90

    local close_btn = Instance.new("TextButton")
    close_btn.Text = "إغلاق"; close_btn.Font = Enum.Font.GothamBold; close_btn.TextSize = 11
    close_btn.TextColor3 = C.text; close_btn.BackgroundColor3 = C.panel2
    close_btn.BorderSizePixel = 0; close_btn.AutoButtonColor = false
    close_btn.Size = UDim2.new(0, 80, 0, 44); close_btn.Position = UDim2.new(1, -94, 1, -56)
    close_btn.Parent = frame
    Instance.new("UICorner", close_btn).CornerRadius = UDim.new(0, 10)
    local cst = Instance.new("UIStroke", close_btn)
    cst.Color = C.border; cst.Thickness = 1; cst.Transparency = 0.4

    S.gui = gui; S.frame = frame
    S.stats = stats_lbl; S.dot = dot
    S.level_lbl = lvl_lbl; S.diag_lbl = diag_lbl; S.mode_lbl = mode_lbl
    S.start_btn = start_btn; S.close_btn = close_btn
    S.min_btn = min_btn; S.close_x = close_x
    S.scroll = scroll; S.sgrad = sgrad
    S.min_hide = {lvl_f, stat_f, mode_f, sec, scroll, diag_lbl, start_btn, close_btn}
end

local function update_diagnostics()
    if not S.diag_lbl then return end
    local lv = get_level()
    local ecount = 0
    for _ in pairs(Tracker.map) do ecount = ecount + 1 end
    local bcount = 0
    for _ in pairs(S.boss_blacklist) do bcount = bcount + 1 end
    local q = S.quest_mob_name or (S.quest_origin and "radius" or "none")
    S.diag_lbl.Text = string.format(
        "Lvl:%s Ping:%d En:%d Gv:%d Bs:%d Q:%s",
        lv and tostring(lv) or "?", math.floor(get_ping()),
        ecount, #Givers, bcount, q
    )
    if S.mode_lbl then
        local m = S.mode or "idle"
        if S.nearest_giver_info and m:find("giver") then
            m = m .. " | " .. S.nearest_giver_info
        end
        S.mode_lbl.Text = "الوضع: " .. m
    end
end

function populate()
    local scroll = S.scroll
    if not scroll then return end
    for _, c in ipairs(scroll:GetChildren()) do
        if c:IsA("TextButton") or c.Name == "NoItems" then c:Destroy() end
    end
    S.items = get_tools()
    S.last_sig = tools_sig()
    local prev_name = S.selected and S.selected.name or nil

    if #S.items == 0 then
        local ni = Instance.new("TextLabel")
        ni.Name = "NoItems"
        ni.Text = "لا توجد أدوات مفعلة — فعّل سلاح أو فاكهة أو أسلوب"
        ni.Font = Enum.Font.GothamMedium; ni.TextSize = 11
        ni.TextColor3 = C.text2; ni.BackgroundTransparency = 1
        ni.Size = UDim2.new(1, 0, 0, 28); ni.Parent = scroll
        S.selected = nil
        return
    end

    for i, item in ipairs(S.items) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = i; b.Text = ""
        b.BackgroundColor3 = item.equipped and C.panel2 or Color3.fromRGB(18, 22, 30)
        b.BorderSizePixel = 0; b.AutoButtonColor = false
        b.Size = UDim2.new(1, -8, 0, 26); b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        local bs = Instance.new("UIStroke", b)
        bs.Color = C.border; bs.Thickness = 1; bs.Transparency = 0.7

        local tag = Instance.new("TextLabel")
        tag.Text = item.category == "fruit" and "فاكهة"
                 or item.category == "sword" and "سيف"
                 or item.category == "gun" and "بندقية"
                 or item.category == "style" and "أسلوب" or "أخرى"
        tag.Font = Enum.Font.Gotham; tag.TextSize = 9
        tag.TextColor3 = item.equipped and C.accent_h or C.text2
        tag.BackgroundTransparency = 1
        tag.Size = UDim2.new(0, 54, 1, 0); tag.Position = UDim2.new(0, 8, 0, 0)
        tag.TextXAlignment = Enum.TextXAlignment.Left; tag.Parent = b

        local name_lbl = Instance.new("TextLabel")
        name_lbl.Text = item.name .. (item.equipped and " ●" or "")
        name_lbl.Font = Enum.Font.GothamMedium; name_lbl.TextSize = 11
        name_lbl.TextColor3 = C.text; name_lbl.BackgroundTransparency = 1
        name_lbl.Size = UDim2.new(1, -70, 1, 0); name_lbl.Position = UDim2.new(0, 62, 0, 0)
        name_lbl.TextXAlignment = Enum.TextXAlignment.Right; name_lbl.Parent = b

        if prev_name and prev_name == item.name then
            S.selected = item
            b.BackgroundColor3 = C.accent
            bs.Transparency = 0
        end

        b.MouseButton1Click:Connect(function()
            for _, c in ipairs(scroll:GetChildren()) do
                if c:IsA("TextButton") then
                    TweenService:Create(c, TweenInfo.new(0.12), {BackgroundColor3 = C.panel2}):Play()
                    local s = c:FindFirstChildOfClass("UIStroke")
                    if s then s.Transparency = 0.7 end
                end
            end
            TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = C.accent}):Play()
            bs.Transparency = 0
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

    if not S.selected or (S.selected.tool and not S.selected.tool.Parent) then
        if S.items[1] then
            S.selected = S.items[1]
            if S.selected.category == "fruit" then
                local cl = S.selected.tool:FindFirstChild("Client")
                if cl then
                    for _, r in ipairs(cl:GetChildren()) do
                        if r:IsA("RemoteEvent") then S.selected.best_remote = r; break end
                    end
                end
            end
            for _, c in ipairs(scroll:GetChildren()) do
                if c:IsA("TextButton") and c.LayoutOrder == 1 then
                    c.BackgroundColor3 = C.accent
                    local s = c:FindFirstChildOfClass("UIStroke")
                    if s then s.Transparency = 0 end
                    break
                end
            end
        end
    end
    update_diagnostics()
end

local function bind(parent)
    S.start_btn.MouseButton1Click:Connect(function()
        if not S.selected then populate() end
        if not S.selected then
            S.stats.Text = "لا توجد أدوات — فعّل سلاح أو فاكهة"
            S.stats.TextColor3 = C.red
            return
        end
        S.stats.TextColor3 = C.text2
        S.running = not S.running
        S.gen = S.gen + 1
        local gen = S.gen
        if S.running then
            S.start_btn.Text = "إيـقـاف التفريم"
            S.dot.BackgroundColor3 = C.green
            S.stats.Text = "الحالة: شغال..."
            S.sgrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 90, 90)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 60, 60)),
            })
            S.boss_blacklist = {}; S.giver_cooldowns = {}; S.giver_fails = {}
            S.current_giver = nil; S.accepted_at = nil
            S.quest_origin = nil; S.quest_mob_name = nil
            S.kills_since_accept = 0; S.no_enemy_since = nil
            S.current_target = nil; S.last_hover_pos = nil
            S.target_hp_start = nil; S.target_started_at = nil
            S.last_prompt_fire = 0; S.skill_cd = {}
            S.last_level = get_level()
            S.quest_name_fail = 0
            S.nearest_giver_info = nil
            pcall(detect_nearby_giver)
            S.quest_mob_name = try_extract_quest_mob_name()
            main_loop(gen)
        else
            S.start_btn.Text = "ابـدأ التفريم"
            S.dot.BackgroundColor3 = C.disabled
            S.stats.Text = "الحالة: متوقف"
            S.sgrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, C.accent_h),
                ColorSequenceKeypoint.new(1, C.accent),
            })
            unhover()
        end
    end)

    S.close_x.MouseButton1Click:Connect(function()
        if S.gui then S.gui.Enabled = false end
        if S.restore_gui then return end
        local rg = Instance.new("ScreenGui")
        rg.Name = "Octavius_Restore"; rg.ResetOnSpawn = false; rg.Parent = parent
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 42, 0, 42); b.Position = UDim2.new(0, 10, 0.5, -21)
        b.Text = "⊕"; b.Font = Enum.Font.GothamBold; b.TextSize = 26
        b.TextColor3 = C.accent_h; b.BackgroundColor3 = C.panel2
        b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Parent = rg
        Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
        local s = Instance.new("UIStroke", b)
        s.Color = C.border; s.Transparency = 0.4
        b.MouseButton1Click:Connect(function()
            if S.gui then S.gui.Enabled = true end
            rg:Destroy(); S.restore_gui = nil
        end)
        S.restore_gui = rg
    end)

    S.close_btn.MouseButton1Click:Connect(function()
        S.running = false; S.gen = S.gen + 1
        unhover()
        if S.char_conn then pcall_ret(function() S.char_conn:Disconnect() end); S.char_conn = nil end
        disconnect_events()
        if S.gui then pcall_ret(function() S.gui:Destroy() end); S.gui = nil end
        if S.restore_gui then pcall_ret(function() S.restore_gui:Destroy() end); S.restore_gui = nil end
    end)

    S.min_btn.MouseButton1Click:Connect(function()
        S.minimized = not S.minimized
        for _, c in ipairs(S.min_hide) do
            pcall_ret(function() c.Visible = not S.minimized end)
        end
        local target_size = S.minimized and UDim2.new(0, 370, 0, 44) or UDim2.new(0, 370, 0, 380)
        for _, tw in pairs(S.tweens) do pcall_ret(function() tw:Cancel() end) end
        S.tweens = {}
        local tw = TweenService:Create(
            S.frame, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {Size = target_size}
        )
        S.tweens[1] = tw; tw:Play()
    end)

    S.char_conn = local_player.CharacterAdded:Connect(function()
        S.cached_char = nil; S.cached_root = nil; S.last_char_cache = 0
        S.current_target = nil; S.last_hover_pos = nil
        S.target_hp_start = nil; S.target_started_at = nil
        unhover()
    end)
end

-- ====== Safety net ======
task.spawn(function()
    while S.gui and S.gui.Parent do
        task.wait(45)
        if S.running then
            local count = 0
            for _ in pairs(Tracker.map) do count = count + 1 end
            if count < 3 then
                pcall(boot_scan_enemies)
            end
            pcall(cleanup_givers)
        end
    end
end)

-- ====== UI watcher (updates level + mode + diag) ======
task.spawn(function()
    local t = 0
    while S.gui and S.gui.Parent do
        task.wait(0.4)
        t = t + 0.4
        if t >= 1.5 then
            t = 0
            local lv = get_level()
            if S.level_lbl then
                S.level_lbl.Text = "المستوى: " .. (lv and tostring(lv) or "...")
            end
            if lv and S.last_level and lv >= S.last_level + 25 then
                S.giver_cooldowns = {}
                S.current_giver = nil; S.accepted_at = nil; S.quest_origin = nil
                S.last_level = lv
            elseif lv and (not S.last_level or lv > S.last_level) then
                S.last_level = lv
            end
            update_diagnostics()
            if not S.running then
                local sig = tools_sig()
                if sig ~= S.last_sig then populate() end
            end
        end
    end
end)

-- ====== Periodic quest name scan ======
task.spawn(function()
    while S.gui and S.gui.Parent do
        task.wait(QUEST_INFO_SCAN_INTERVAL)
        if S.running and not S.quest_mob_name then
            local name = try_extract_quest_mob_name()
            if name then S.quest_mob_name = name end
        end
    end
end)

-- ====== BOOT (complete) ======
local ok, err = pcall(function()
    local parent = pick_ui_parent()
    if not parent then
        warn("[Octavius] No valid UI parent")
        return
    end
    build_ui(parent)
    boot_scan_givers_and_shops()
    boot_scan_enemies()
    setup_events()
    populate()
    bind(parent)
end)

if not ok then
    warn("[Octavius] BOOT ERROR: " .. tostring(err))
end