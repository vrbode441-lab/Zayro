-- language: lua, target: Blox Fruits / Delta executor
-- Octavius v8 — event-driven, no periodic heavy scans, hardened
-- ============================================================

local Players             = game:GetService("Players")
local TweenService        = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Stats               = game:GetService("Stats")
local local_player        = Players.LocalPlayer

local S = {
    running = false, gen = 0,
    gui = nil, frame = nil,
    stats_lbl = nil, dot = nil, level_lbl = nil, diag_lbl = nil,
    start_btn = nil, close_btn = nil, min_btn = nil, close_x = nil,
    scroll = nil, sgrad = nil, tweens = {},
    min_hide = {},
    minimized = false,
    items = {}, selected = nil,
    blacklist = {},
    current_target = nil, current_giver = nil, hover_bp = nil,
    last_hover_pos = nil, last_lookat = 0,
    kills_since_accept = 0,
    no_enemy_since = nil,
    last_teleport = 0, last_prompt_fire = 0,
    last_char_cache = 0, cached_char = nil, cached_root = nil,
    last_sig = "",
    next_break = 0, break_until = 0,
    char_conn = nil,
    event_conns = {},
}
local Tracker = { map = {} }
local Givers = {}
local GiverSet = {}
local RemoteCache = {}
local skill_idx = 1
local Shared = { nearest = nil }

local C = {
    bg = Color3.fromRGB(8, 10, 16),
    panel = Color3.fromRGB(16, 20, 28),
    panel2 = Color3.fromRGB(24, 30, 42),
    border = Color3.fromRGB(60, 140, 220),
    text = Color3.fromRGB(255, 255, 255),
    text2 = Color3.fromRGB(170, 180, 200),
    accent = Color3.fromRGB(45, 120, 220),
    accent_h = Color3.fromRGB(70, 150, 245),
    disabled = Color3.fromRGB(70, 80, 100),
    green = Color3.fromRGB(80, 220, 140),
    red = Color3.fromRGB(220, 80, 80),
}

-- ====== Utilities ======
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

local function gauss(base, sd)
    local u1 = math.random()
    local u2 = math.random()
    if u1 < 1e-9 then u1 = 1e-9 end
    local z = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
    return math.max(0.015, base + z * sd)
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

local function send_key(kc)
    if keypress and keyrelease then
        pcall(function() keypress(kc); keyrelease(kc) end)
        return
    end
    pcall(function() VirtualInputManager:SendKeyEvent(true, kc, false, game) end)
    pcall(function() VirtualInputManager:SendKeyEvent(false, kc, false, game) end)
end

-- ====== Givers ======
local function try_register_prompt(prompt)
    if not prompt or not prompt.Parent then return end
    for _, g in ipairs(Givers) do
        if g.prompt == prompt then return end
    end
    local p = prompt.Parent
    while p and p ~= workspace do
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            local txt = ((prompt.ObjectText or "") .. " " .. (prompt.ActionText or "") .. " " .. p.Name):lower()
            if txt:find("quest") or txt:find("talk") or txt:find("مهمة")
               or txt:find("citizen") or txt:find("dialog") then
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

local function boot_scan_givers()
    Givers = {}
    GiverSet = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            try_register_prompt(d)
        end
    end
end

-- ====== Enemies ======
local function track_humanoid(hum)
    if not hum or not hum.Parent or Tracker.map[hum] then return end
    local m = hum.Parent
    if not m:IsA("Model") then return end
    if Players:GetPlayerFromCharacter(m) then return end
    if GiverSet[m] then return end
    Tracker.map[hum] = {
        model = m,
        hum = hum,
        root = m:FindFirstChild("HumanoidRootPart"),
    }
end

local function boot_scan_enemies()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.ClassName == "Humanoid" then
            track_humanoid(d)
        end
    end
end

local function refresh_nearest()
    Shared.nearest = nil
    local _, my_root = get_cr()
    if not my_root then return end
    local my = my_root.Position
    local bn, bd = nil, 2500
    local to_remove = nil
    for hum, entry in pairs(Tracker.map) do
        if not entry.model.Parent then
            to_remove = to_remove or {}
            table.insert(to_remove, hum)
        elseif GiverSet[entry.model] then
            to_remove = to_remove or {}
            table.insert(to_remove, hum)
        else
            if not entry.root or not entry.root.Parent then
                entry.root = entry.model:FindFirstChild("HumanoidRootPart")
            end
            if entry.root and hum.Parent and hum.Health > 0 then
                local d = (entry.root.Position - my).Magnitude
                if d < bd then bn = entry; bd = d end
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
        bp.MaxForce = Vector3.new(8e4, 8e4, 8e4)
        bp.P = 3500
        bp.D = 600
        pcall_ret(function() bp.Parent = root end)
    end
    S.hover_bp = bp
    return bp
end

local function start_hover(t)
    if not t or not t.root or not t.root.Parent then return end
    if not t.hum or not t.hum.Parent or t.hum.Health <= 0 then return end
    local bp = get_hover_bp()
    if not bp then return end
    local drift = Vector3.new(
        math.random(-150, 150)/100,
        math.random(950, 1250)/100,
        math.random(-150, 150)/100
    )
    pcall_ret(function() bp.Position = t.root.Position + drift end)
    S.last_hover_pos = t.root.Position
    S.last_lookat = tick()
end

local function update_hover(t)
    if not t or not t.root or not t.root.Parent then return end
    local bp = get_hover_bp()
    if not bp then return end
    if not S.last_hover_pos then S.last_hover_pos = t.root.Position; return end
    if (t.root.Position - S.last_hover_pos).Magnitude > 4 then
        S.last_hover_pos = t.root.Position
        local drift = Vector3.new(
            math.random(-150, 150)/100,
            math.random(950, 1250)/100,
            math.random(-150, 150)/100
        )
        pcall_ret(function() bp.Position = t.root.Position + drift end)
    end
    if tick() - S.last_lookat > 0.5 then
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

-- ====== Attack ======
local SKILLS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}

local function get_remotes(tool)
    if RemoteCache[tool] then
        local valid = true
        for _, r in ipairs(RemoteCache[tool]) do
            if not r.Parent then valid = false; break end
        end
        if valid then return RemoteCache[tool] end
        RemoteCache[tool] = nil
    end
    local list = {}
    local cl = tool:FindFirstChild("Client")
    if cl then
        for _, r in ipairs(cl:GetChildren()) do
            if r:IsA("RemoteEvent") then table.insert(list, r) end
        end
    end
    RemoteCache[tool] = list
    return list
end

local function should_skip_attack()
    local ping = get_ping()
    if ping > 300 then return math.random() < 0.5 end
    if ping > 150 then return math.random() < 0.15 end
    return math.random() < 0.05
end

local function is_valid_target(ct)
    if not ct then return false end
    if not ct.hum or not ct.hum.Parent then return false end
    if ct.hum.Health <= 0 then return false end
    if not ct.root or not ct.root.Parent then return false end
    return true
end

local function attack_burst(item)
    if not item then return end
    local char = local_player.Character
    if not char then return end
    if not is_valid_target(S.current_target) then return end

    if item.pseudo or item.category == "skills" then
        for i = 1, math.random(4, 6) do
            if not S.running then return end
            if not is_valid_target(S.current_target) then return end
            if not should_skip_attack() then
                send_key(SKILLS[math.random(1, #SKILLS)])
            end
            task.wait(gauss(0.08, 0.02))
        end
        return
    end

    local tool = item.tool
    if not tool or not tool.Parent then return end
    if tool.Parent ~= char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall_ret(function() hum:EquipTool(tool) end) end
        if tool.Parent ~= char then return end
    end

    local is_f = item.category == "fruit"
    local remotes = is_f and get_remotes(tool) or nil
    local best_remote = remotes and remotes[1] or nil

    for i = 1, math.random(4, 7) do
        if not S.running then return end
        if not is_valid_target(S.current_target) then return end
        if not tool.Parent or tool.Parent ~= char then return end

        if not should_skip_attack() then
            pcall_ret(function() tool:Activate() end)
            if best_remote and best_remote.Parent then
                pcall_ret(function() best_remote:FireServer() end)
            end
            if i % 4 == 0 then
                send_key(SKILLS[skill_idx])
                skill_idx = skill_idx % #SKILLS + 1
            end
            task.wait(gauss(0.075, 0.02))
        else
            task.wait(gauss(0.05, 0.01))
        end
    end
end

-- ====== Categories / Tools ======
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
    table.insert(list, 1, {category="skills", name="مهارات الفاكهة (Z/X/C/V/F)", pseudo=true})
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

-- ====== Fire prompt ======
local function fire_prompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false end
    if tick() - S.last_prompt_fire < 1.5 then return false end
    S.last_prompt_fire = tick()
    if type(fireproximityprompt) == "function" then
        local ok = pcall(fireproximityprompt, prompt)
        if ok then return true end
    end
    local ok = pcall(function()
        prompt:InputHoldBegin()
        task.wait((prompt.HoldDuration or 0.1) + 0.15)
        prompt:InputHoldEnd()
    end)
    return ok
end

-- ====== Event-based tracking ======
local function setup_events()
    table.insert(S.event_conns, workspace.DescendantAdded:Connect(function(d)
        if d.ClassName == "Humanoid" then
            pcall(track_humanoid, d)
        elseif d.ClassName == "ProximityPrompt" then
            pcall(try_register_prompt, d)
        end
    end))
    table.insert(S.event_conns, workspace.DescendantRemoving:Connect(function(d)
        if d.ClassName == "Humanoid" then
            Tracker.map[d] = nil
        end
    end))
end

local function disconnect_events()
    for _, c in ipairs(S.event_conns) do
        pcall_ret(function() c:Disconnect() end)
    end
    S.event_conns = {}
end

-- ====== Main loop ======
local function main_loop(gen)
    task.spawn(function()
        while S.running and S.gen == gen do
            local skip = false

            if tick() < S.break_until then
                task.wait(0.4)
                skip = true
            end

            if not skip and tick() > S.next_break and S.current_target then
                S.break_until = tick() + math.random(20, 40) / 10
                S.next_break = tick() + math.random(45, 120)
                skip = true
            end

            if not skip then
                local ct = S.current_target
                if ct and ct.hum and ct.hum.Parent and ct.hum.Health <= 0 then
                    S.kills_since_accept = S.kills_since_accept + 1
                    S.current_target = nil
                    S.last_hover_pos = nil
                end

                refresh_nearest()
                local t = Shared.nearest

                if t then
                    S.no_enemy_since = nil
                    if S.current_target ~= t then
                        S.current_target = t
                        start_hover(t)
                    else
                        update_hover(t)
                    end
                    if S.selected then attack_burst(S.selected) end
                else
                    S.current_target = nil
                    S.last_hover_pos = nil
                    unhover()

                    S.no_enemy_since = S.no_enemy_since or tick()
                    local idle = tick() - S.no_enemy_since

                    if idle > 10 and S.current_giver
                       and S.kills_since_accept >= 1
                       and S.kills_since_accept <= 2 then
                        local already = false
                        for _, bl in ipairs(S.blacklist) do
                            if bl == S.current_giver then already = true; break end
                        end
                        if not already then
                            table.insert(S.blacklist, S.current_giver)
                        end
                        S.current_giver = nil
                    end

                    if idle > 1.5 then
                        local _, root = get_cr()
                        if root then
                            local best, bd = nil, math.huge
                            for _, g in ipairs(Givers) do
                                if g.model.Parent and g.root.Parent then
                                    local skipg = false
                                    for _, bl in ipairs(S.blacklist) do
                                        if bl == g.model then skipg = true; break end
                                    end
                                    if not skipg then
                                        local d = (g.root.Position - root.Position).Magnitude
                                        if d < bd then best = g; bd = d end
                                    end
                                end
                            end

                            if best then
                                local max_act = best.prompt.MaxActivationDistance or 10
                                local threshold = math.max(4, max_act - 2)
                                if bd > threshold then
                                    local need = 0.6 + math.random() * 0.4
                                    if os.clock() - S.last_teleport > need then
                                        local dir = root.Position - best.root.Position
                                        if dir.Magnitude < 1 then dir = Vector3.new(1, 0, 0) end
                                        dir = Vector3.new(dir.X, 0, dir.Z)
                                        if dir.Magnitude < 0.1 then dir = Vector3.new(1, 0, 0) end
                                        dir = dir.Unit
                                        local target_pos = best.root.Position + dir * (threshold - 1)
                                        pcall(function() root.CFrame = CFrame.new(target_pos) end)
                                        S.last_teleport = os.clock()
                                    end
                                else
                                    if fire_prompt(best.prompt) then
                                        if S.current_giver ~= best.model then
                                            S.current_giver = best.model
                                            S.kills_since_accept = 0
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            task.wait(0.15)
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
    return local_player:WaitForChild("PlayerGui")
end

local function build_ui()
    local parent = pick_ui_parent()
    local gui = Instance.new("ScreenGui")
    gui.Name = "Octavius_UI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 400, 0, 470)
    frame.Position = UDim2.new(0.5, -200, 0.5, -235)
    frame.BackgroundColor3 = C.bg
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.ClipsDescendants = true
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
    local st = Instance.new("UIStroke", frame)
    st.Color = C.border; st.Thickness = 1.2; st.Transparency = 0.35

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 48)
    header.BackgroundColor3 = C.panel2
    header.BorderSizePixel = 0
    header.ZIndex = 5
    header.Parent = frame
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

    local title = Instance.new("TextLabel")
    title.Text = "⚓  أوكتافيوس"
    title.Font = Enum.Font.GothamBold; title.TextSize = 17
    title.TextColor3 = C.text; title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, -110, 1, 0); title.Position = UDim2.new(0, 16, 0, 0)
    title.TextXAlignment = Enum.TextXAlignment.Left; title.ZIndex = 6
    title.Parent = header

    local min_btn = Instance.new("TextButton")
    min_btn.Text = "▁"; min_btn.Font = Enum.Font.GothamBold; min_btn.TextSize = 16
    min_btn.TextColor3 = C.text; min_btn.BackgroundColor3 = C.accent
    min_btn.BorderSizePixel = 0; min_btn.AutoButtonColor = false
    min_btn.Size = UDim2.new(0, 26, 0, 26); min_btn.Position = UDim2.new(1, -62, 0, 11)
    min_btn.ZIndex = 6; min_btn.Parent = header
    Instance.new("UICorner", min_btn).CornerRadius = UDim.new(0, 7)

    local close_x = Instance.new("TextButton")
    close_x.Text = "✕"; close_x.Font = Enum.Font.GothamBold; close_x.TextSize = 14
    close_x.TextColor3 = C.text; close_x.BackgroundColor3 = C.panel2
    close_x.BorderSizePixel = 0; close_x.AutoButtonColor = false
    close_x.Size = UDim2.new(0, 26, 0, 26); close_x.Position = UDim2.new(1, -32, 0, 11)
    close_x.ZIndex = 6; close_x.Parent = header
    Instance.new("UICorner", close_x).CornerRadius = UDim.new(0, 7)

    local lvl_f = Instance.new("Frame")
    lvl_f.Size = UDim2.new(1, -32, 0, 40); lvl_f.Position = UDim2.new(0, 16, 0, 60)
    lvl_f.BackgroundColor3 = C.panel; lvl_f.BorderSizePixel = 0; lvl_f.Parent = frame
    Instance.new("UICorner", lvl_f).CornerRadius = UDim.new(0, 9)

    local lvl_lbl = Instance.new("TextLabel")
    lvl_lbl.Text = "المستوى: ..."
    lvl_lbl.Font = Enum.Font.GothamBold; lvl_lbl.TextSize = 14
    lvl_lbl.TextColor3 = C.text; lvl_lbl.BackgroundTransparency = 1
    lvl_lbl.Size = UDim2.new(1, -20, 1, 0); lvl_lbl.Position = UDim2.new(0, 10, 0, 0)
    lvl_lbl.TextXAlignment = Enum.TextXAlignment.Right; lvl_lbl.Parent = lvl_f

    local stat_f = Instance.new("Frame")
    stat_f.Size = UDim2.new(1, -32, 0, 34); stat_f.Position = UDim2.new(0, 16, 0, 108)
    stat_f.BackgroundColor3 = C.panel; stat_f.BorderSizePixel = 0; stat_f.Parent = frame
    Instance.new("UICorner", stat_f).CornerRadius = UDim.new(0, 9)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 10, 0, 10); dot.Position = UDim2.new(0, 12, 0.5, -5)
    dot.BackgroundColor3 = C.disabled; dot.BorderSizePixel = 0; dot.Parent = stat_f
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local stats_lbl = Instance.new("TextLabel")
    stats_lbl.Text = "الحالة: متوقف"
    stats_lbl.Font = Enum.Font.GothamMedium; stats_lbl.TextSize = 13
    stats_lbl.TextColor3 = C.text2; stats_lbl.BackgroundTransparency = 1
    stats_lbl.Size = UDim2.new(1, -40, 1, 0); stats_lbl.Position = UDim2.new(0, 30, 0, 0)
    stats_lbl.TextXAlignment = Enum.TextXAlignment.Right; stats_lbl.Parent = stat_f

    local sec = Instance.new("TextLabel")
    sec.Text = "اختر سلاح/فاكهة للفرم"
    sec.Font = Enum.Font.GothamBold; sec.TextSize = 12
    sec.TextColor3 = C.accent_h; sec.BackgroundTransparency = 1
    sec.Size = UDim2.new(1, -32, 0, 22); sec.Position = UDim2.new(0, 16, 0, 150)
    sec.TextXAlignment = Enum.TextXAlignment.Right; sec.Parent = frame

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -32, 0, 150); scroll.Position = UDim2.new(0, 16, 0, 174)
    scroll.BackgroundColor3 = C.panel; scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4; scroll.ScrollBarImageColor3 = C.accent
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    pcall_ret(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    scroll.Parent = frame
    Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 9)
    local ll = Instance.new("UIListLayout", scroll)
    ll.Padding = UDim.new(0, 4); ll.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", scroll)
    pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)

    local diag_lbl = Instance.new("TextLabel")
    diag_lbl.Text = "تشخيص: ..."
    diag_lbl.Font = Enum.Font.Code; diag_lbl.TextSize = 10
    diag_lbl.TextColor3 = C.text2; diag_lbl.BackgroundTransparency = 1
    diag_lbl.Size = UDim2.new(1, -32, 0, 18); diag_lbl.Position = UDim2.new(0, 16, 0, 330)
    diag_lbl.TextXAlignment = Enum.TextXAlignment.Center; diag_lbl.Parent = frame

    local start_btn = Instance.new("TextButton")
    start_btn.Text = "ابـدأ التفريم"
    start_btn.Font = Enum.Font.GothamBold; start_btn.TextSize = 18
    start_btn.TextColor3 = C.text; start_btn.BackgroundColor3 = C.accent
    start_btn.BorderSizePixel = 0; start_btn.AutoButtonColor = false
    start_btn.Size = UDim2.new(1, -120, 0, 54); start_btn.Position = UDim2.new(0, 16, 1, -70)
    start_btn.Parent = frame
    Instance.new("UICorner", start_btn).CornerRadius = UDim.new(0, 12)
    local sgrad = Instance.new("UIGradient", start_btn)
    sgrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.accent_h),
        ColorSequenceKeypoint.new(1, C.accent),
    })
    sgrad.Rotation = 90

    local close_btn = Instance.new("TextButton")
    close_btn.Text = "إغلاق"
    close_btn.Font = Enum.Font.GothamBold; close_btn.TextSize = 13
    close_btn.TextColor3 = C.text; close_btn.BackgroundColor3 = C.panel2
    close_btn.BorderSizePixel = 0; close_btn.AutoButtonColor = false
    close_btn.Size = UDim2.new(0, 90, 0, 54); close_btn.Position = UDim2.new(1, -106, 1, -70)
    close_btn.Parent = frame
    Instance.new("UICorner", close_btn).CornerRadius = UDim.new(0, 12)
    local cst = Instance.new("UIStroke", close_btn)
    cst.Color = C.border; cst.Thickness = 1; cst.Transparency = 0.4

    S.gui = gui; S.frame = frame
    S.stats = stats_lbl; S.dot = dot
    S.level_lbl = lvl_lbl; S.diag_lbl = diag_lbl
    S.start_btn = start_btn; S.close_btn = close_btn
    S.min_btn = min_btn; S.close_x = close_x
    S.scroll = scroll; S.sgrad = sgrad
    S.min_hide = {lvl_f, stat_f, sec, scroll, diag_lbl, start_btn, close_btn}
end

local function update_diagnostics()
    if not S.diag_lbl then return end
    local char = local_player.Character
    local lv = get_level()
    local ecount = 0
    for _ in pairs(Tracker.map) do ecount = ecount + 1 end
    S.diag_lbl.Text = string.format(
        "Char:%s Lvl:%s Ping:%d Enemies:%d Givers:%d",
        char and "✓" or "✗",
        lv and tostring(lv) or "?",
        math.floor(get_ping()),
        ecount, #Givers
    )
end

local function populate()
    local scroll = S.scroll
    if not scroll then return end
    for _, c in ipairs(scroll:GetChildren()) do
        if c:IsA("TextButton") or c.Name == "NoItems" then c:Destroy() end
    end
    S.items = get_tools()
    S.last_sig = tools_sig()
    local prev_name = S.selected and S.selected.name or nil

    for i, item in ipairs(S.items) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = i; b.Text = ""
        b.BackgroundColor3 = item.equipped and C.panel2 or Color3.fromRGB(18, 22, 30)
        b.BorderSizePixel = 0; b.AutoButtonColor = false
        b.Size = UDim2.new(1, -12, 0, 32)
        b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        local bs = Instance.new("UIStroke", b)
        bs.Color = C.border; bs.Thickness = 1; bs.Transparency = 0.7

        local tag = Instance.new("TextLabel")
        tag.Text = item.pseudo and "مهارات"
                 or item.category == "fruit" and "فاكهة"
                 or item.category == "sword" and "سيف"
                 or item.category == "gun" and "بندقية"
                 or item.category == "style" and "أسلوب" or "أخرى"
        tag.Font = Enum.Font.Gotham; tag.TextSize = 10
        tag.TextColor3 = item.equipped and C.accent_h or C.text2
        tag.BackgroundTransparency = 1
        tag.Size = UDim2.new(0, 60, 1, 0); tag.Position = UDim2.new(0, 8, 0, 0)
        tag.TextXAlignment = Enum.TextXAlignment.Left; tag.Parent = b

        local name_lbl = Instance.new("TextLabel")
        name_lbl.Text = item.name .. (item.equipped and " ●" or "")
        name_lbl.Font = Enum.Font.GothamMedium; name_lbl.TextSize = 13
        name_lbl.TextColor3 = C.text; name_lbl.BackgroundTransparency = 1
        name_lbl.Size = UDim2.new(1, -80, 1, 0); name_lbl.Position = UDim2.new(0, 70, 0, 0)
        name_lbl.TextXAlignment = Enum.TextXAlignment.Right; name_lbl.Parent = b

        if prev_name and prev_name == item.name then
            S.selected = item
            b.BackgroundColor3 = C.accent
            bs.Transparency = 0
        end

        b.MouseButton1Click:Connect(function()
            for _, c in ipairs(scroll:GetChildren()) do
                if c:IsA("TextButton") then
                    TweenService:Create(c, TweenInfo.new(0.15), {BackgroundColor3 = C.panel2}):Play()
                    local s = c:FindFirstChildOfClass("UIStroke")
                    if s then s.Transparency = 0.7 end
                end
            end
            TweenService:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = C.accent}):Play()
            bs.Transparency = 0
            S.selected = item
        end)
    end

    if not S.selected or (S.selected.tool and not S.selected.tool.Parent) then
        if S.items[1] then
            S.selected = S.items[1]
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

local function bind()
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
            S.blacklist = {}; S.current_giver = nil
            S.kills_since_accept = 0; S.no_enemy_since = nil
            S.current_target = nil; S.last_hover_pos = nil
            S.next_break = tick() + math.random(30, 90)
            S.break_until = 0
            RemoteCache = {}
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

    local function close_all()
        S.running = false; S.gen = S.gen + 1
        unhover()
        if S.char_conn then pcall_ret(function() S.char_conn:Disconnect() end); S.char_conn = nil end
        disconnect_events()
        if S.gui then pcall_ret(function() S.gui:Destroy() end) end
    end
    S.close_btn.MouseButton1Click:Connect(close_all)
    S.close_x.MouseButton1Click:Connect(close_all)

    S.min_btn.MouseButton1Click:Connect(function()
        S.minimized = not S.minimized
        for _, c in ipairs(S.min_hide) do
            pcall_ret(function() c.Visible = not S.minimized end)
        end
        local target_size = S.minimized and UDim2.new(0, 400, 0, 48) or UDim2.new(0, 400, 0, 470)
        for _, tw in pairs(S.tweens) do pcall_ret(function() tw:Cancel() end) end
        S.tweens = {}
        local tw = TweenService:Create(
            S.frame, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {Size = target_size}
        )
        S.tweens[1] = tw
        tw:Play()
    end)

    S.char_conn = local_player.CharacterAdded:Connect(function()
        S.cached_char = nil
        S.cached_root = nil
        S.last_char_cache = 0
        S.current_target = nil
        S.last_hover_pos = nil
        S.hover_bp = nil
    end)
end

-- ====== Safety net rescan ======
task.spawn(function()
    while S.gui and S.gui.Parent do
        task.wait(60)
        if S.running then
            local count = 0
            for _ in pairs(Tracker.map) do count = count + 1 end
            if count < 3 then
                pcall(boot_scan_enemies)
                pcall(boot_scan_givers)
            end
        end
    end
end)

-- ====== UI watcher ======
task.spawn(function()
    local t = 0
    while S.gui and S.gui.Parent do
        task.wait(0.5)
        t = t + 0.5
        if t >= 2 then
            t = 0
            if S.level_lbl then
                local lv = get_level()
                S.level_lbl.Text = "المستوى: " .. (lv and tostring(lv) or "...")
            end
            update_diagnostics()
            if not S.running then
                local sig = tools_sig()
                if sig ~= S.last_sig then populate() end
            end
        end
    end
end)

-- ====== Boot ======
local ok, err = pcall(function()
    build_ui()
    boot_scan_givers()
    boot_scan_enemies()
    setup_events()
    populate()
    bind()
end)

if not ok then
    warn("[Octavius] BOOT ERROR: " .. tostring(err))
end