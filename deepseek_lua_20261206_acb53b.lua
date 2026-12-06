-- language: lua, target: Blox Fruits / Delta executor
-- Octavius v4 — PERFORMANCE: event-driven tracking, zero heavy scans
-- ============================================================

local Players             = game:GetService("Players")
local TweenService        = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local RunService          = game:GetService("RunService")
local local_player        = Players.LocalPlayer

-- ====== State ======
local Octavius = {
    running = false, gen = 0,
    gui = nil, frame = nil,
    stats = nil, dot = nil, level_lbl = nil, diag_lbl = nil,
    start_btn = nil, close_btn = nil, min_btn = nil, close_x = nil,
    scroll = nil, sgrad = nil,
    minimized = false,
    items = {}, selected = nil,
    blacklist = {},
    current_target = nil, current_giver = nil,
    kills_since_accept = 0,
    no_enemy_since = nil,
    last_teleport = 0,
    last_giver_scan = 0,
    last_char_cache = 0,
    cached_char = nil, cached_root = nil,
    last_sig = "",
    giver_cache = {},
}

local Shared = { nearest = nil }

-- Tracker — ملوش GetDescendants بعد كده
local Tracker = { map = {} }

-- Remote cache
local RemoteCache = {}

-- ====== Palette ======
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

-- ====== Cache char/root (100ms) ======
local function get_cr()
    local now = os.clock()
    if now - Octavius.last_char_cache < 0.1 then
        return Octavius.cached_char, Octavius.cached_root
    end
    Octavius.last_char_cache = now
    Octavius.cached_char = local_player.Character
    Octavius.cached_root = Octavius.cached_char and Octavius.cached_char:FindFirstChild("HumanoidRootPart")
    return Octavius.cached_char, Octavius.cached_root
end

-- ====== Category ======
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

-- ====== Level ======
local function get_level()
    local p = local_player
    local data = p:FindFirstChild("Data")
    if data then
        local lv = data:FindFirstChild("Level")
        if lv and (lv:IsA("IntValue") or lv:IsA("NumberValue")) then
            return tonumber(lv.Value)
        end
    end
    local ls = p:FindFirstChild("leaderstats")
    if ls then
        local lv = ls:FindFirstChild("Level")
        if lv and (lv:IsA("IntValue") or lv:IsA("NumberValue")) then
            return tonumber(lv.Value)
        end
    end
    local attr = p:GetAttribute("Level")
    if type(attr) == "number" then return attr end
    return nil
end

-- ====== Key ======
local function send_key(kc)
    if keypress and keyrelease then
        pcall(function() keypress(kc); task.wait(0.02); keyrelease(kc) end)
        return
    end
    pcall(function() VirtualInputManager:SendKeyEvent(true, kc, false, game) end)
    task.wait(0.02)
    pcall(function() VirtualInputManager:SendKeyEvent(false, kc, false, game) end)
end

-- ====== Tracker ======
local function track_humanoid(hum)
    if not hum or not hum.Parent or Tracker.map[hum] then return end
    local m = hum.Parent
    local root = m:FindFirstChild("HumanoidRootPart")
    if not root then return end
    if Players:GetPlayerFromCharacter(m) then return end
    if hum.Health <= 0 then return end
    Tracker.map[hum] = {model=m, hum=hum, root=root}
end

local function untrack_humanoid(hum)
    Tracker.map[hum] = nil
end

local function setup_tracker()
    -- initial one-time scan
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.ClassName == "Humanoid" then track_humanoid(d) end
    end
    -- event-driven
    workspace.DescendantAdded:Connect(function(d)
        if d.ClassName == "Humanoid" then track_humanoid(d) end
    end)
    workspace.DescendantRemoving:Connect(function(d)
        if d.ClassName == "Humanoid" then untrack_humanoid(d) end
    end)
    -- reconcile كل 6 ثواني — للأمان بس
    task.spawn(function()
        while Octavius.gui and Octavius.gui.Parent do
            task.wait(6)
            for _, d in ipairs(workspace:GetDescendants()) do
                if d.ClassName == "Humanoid" then track_humanoid(d) end
            end
        end
    end)
end

-- ====== Refresh nearest (light) ======
local function refresh_nearest()
    Shared.nearest = nil
    local char, my_root = get_cr()
    if not my_root then return end
    local my = my_root.Position
    local bn, bd = nil, 500
    for hum, entry in pairs(Tracker.map) do
        if not entry.model.Parent or not entry.root.Parent then
            Tracker.map[hum] = nil
        elseif hum.Health <= 0 then
            Tracker.map[hum] = nil
            if Octavius.current_target and Octavius.current_target.hum == hum then
                Octavius.kills_since_accept = Octavius.kills_since_accept + 1
            end
        else
            local d = (entry.root.Position - my).Magnitude
            if d < bd then bn = entry; bd = d end
        end
    end
    Shared.nearest = bn
end

-- ====== Hover ======
local function ensure_hover_bp(root)
    local bp = root:FindFirstChild("__hover")
    if not bp then
        bp = Instance.new("BodyPosition")
        bp.Name = "__hover"
        bp.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bp.P = 6000; bp.D = 500
        bp.Parent = root
    end
    return bp
end

local function hover(t)
    if not t or not t.model or not t.model.Parent or not t.hum or t.hum.Health <= 0 then return end
    local char, root = get_cr()
    if not root then return end
    local bp = ensure_hover_bp(root)
    bp.Position = t.root.Position + Vector3.new(
        math.random(-200, 200)/100,
        math.random(1000, 1300)/100,
        math.random(-200, 200)/100
    )
    root.CFrame = CFrame.lookAt(root.Position, t.root.Position)
end

local function unhover()
    local _, root = get_cr()
    if root then
        local bp = root:FindFirstChild("__hover")
        if bp then bp:Destroy() end
    end
end

-- ====== Attack ======
local SKILLS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}
local skill_idx = 1

local function get_remotes(tool)
    if RemoteCache[tool] then return RemoteCache[tool] end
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

local function attack_burst(item)
    if not item then return end
    local char = local_player.Character
    if not char then return end

    if item.pseudo or item.category == "skills" then
        for i = 1, math.random(8, 14) do
            if not Octavius.running then return end
            send_key(SKILLS[math.random(1, #SKILLS)])
            task.wait(math.random(50, 90) / 1000)
        end
        return
    end

    local tool = item.tool
    if not tool or not tool.Parent then return end
    if tool.Parent ~= char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(tool) end) end
        if tool.Parent ~= char then return end
    end
    local is_f = item.category == "fruit"
    local remotes = is_f and get_remotes(tool) or nil
    local burst = math.random(8, 14)
    for i = 1, burst do
        if not Octavius.running then return end
        pcall(function() tool:Activate() end)
        if remotes then
            for _, r in ipairs(remotes) do
                if r.Parent then pcall(function() r:FireServer() end) end
            end
        end
        if i % 6 == 0 then
            send_key(SKILLS[skill_idx])
            skill_idx = skill_idx % #SKILLS + 1
        end
        task.wait(math.random(50, 100) / 1000)
    end
end

-- ====== Quest Giver (cached 2s) ======
local function find_givers()
    local now = os.clock()
    if now - Octavius.last_giver_scan < 2 and #Octavius.giver_cache > 0 then
        return Octavius.giver_cache
    end
    Octavius.last_giver_scan = now
    local out = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local p = d.Parent
            while p and p ~= workspace do
                if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
                    local txt = ((d.ObjectText or "") .. " " .. (d.ActionText or "") .. " " .. p.Name):lower()
                    if txt:find("quest") or txt:find("talk") or txt:find("مهمة") then
                        table.insert(out, {model = p, prompt = d})
                    end
                    break
                end
                p = p.Parent
            end
        end
    end
    Octavius.giver_cache = out
    return out
end

local function fire_prompt(prompt)
    if not prompt or not prompt.Parent then return false end
    if fireproximityprompt then
        local ok = pcall(fireproximityprompt, prompt)
        if ok then return true end
    end
    pcall(function()
        prompt:InputHoldBegin()
        task.wait((prompt.HoldDuration or 0) + 0.05)
        prompt:InputHoldEnd()
    end)
    return true
end

-- ====== Main logic loop (single thread) ======
local function main_loop(gen)
    task.spawn(function()
        while Octavius.running and Octavius.gen == gen do
            refresh_nearest()
            local t = Shared.nearest

            -- track kill
            if t then
                Octavius.current_target = t
                Octavius.no_enemy_since = nil
                hover(t)
                if Octavius.selected then
                    attack_burst(Octavius.selected)
                end
            else
                Octavius.current_target = nil
                unhover()
                Octavius.no_enemy_since = Octavius.no_enemy_since or tick()
                local idle = tick() - Octavius.no_enemy_since

                -- boss detection
                if idle > 8 and Octavius.current_giver
                   and Octavius.kills_since_accept >= 1
                   and Octavius.kills_since_accept <= 2 then
                    local already = false
                    for _, bl in ipairs(Octavius.blacklist) do
                        if bl == Octavius.current_giver then already = true; break end
                    end
                    if not already then
                        table.insert(Octavius.blacklist, Octavius.current_giver)
                    end
                    Octavius.current_giver = nil
                end

                -- go to giver
                if idle > 1.5 then
                    local _, root = get_cr()
                    if root then
                        local best, bd = nil, math.huge
                        for _, g in ipairs(find_givers()) do
                            local gr = g.model:FindFirstChild("HumanoidRootPart")
                            if gr then
                                local skip = false
                                for _, bl in ipairs(Octavius.blacklist) do
                                    if bl == g.model then skip = true; break end
                                end
                                if not skip then
                                    local d = (gr.Position - root.Position).Magnitude
                                    if d < bd then best = g; bd = d end
                                end
                            end
                        end
                        if best then
                            local gr = best.model:FindFirstChild("HumanoidRootPart")
                            if gr then
                                if bd > 14 then
                                    unhover()
                                    local need = 0.7 + math.random() * 0.4
                                    if os.clock() - Octavius.last_teleport > need then
                                        root.CFrame = CFrame.new(gr.Position + Vector3.new(
                                            math.random(-30, 30)/10,
                                            math.random(15, 35)/10,
                                            math.random(30, 70)/10
                                        ))
                                        Octavius.last_teleport = os.clock()
                                    end
                                else
                                    if fire_prompt(best.prompt) then
                                        if Octavius.current_giver ~= best.model then
                                            Octavius.current_giver = best.model
                                            Octavius.kills_since_accept = 0
                                        end
                                        task.wait(1.0)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            task.wait(0.08)
        end
        unhover()
    end)
end

-- ====== UI ======
local function build_ui()
    local parent = (gethui and gethui()) or game:GetService("CoreGui")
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
    frame.Active = true; frame.Draggable = true
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
    local st = Instance.new("UIStroke", frame)
    st.Color = C.border; st.Thickness = 1.2; st.Transparency = 0.35

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 48)
    header.BackgroundColor3 = C.panel2
    header.BorderSizePixel = 0; header.Parent = frame
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

    local title = Instance.new("TextLabel")
    title.Text = "⚓  أوكتافيوس"
    title.Font = Enum.Font.GothamBold; title.TextSize = 17
    title.TextColor3 = C.text; title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, -110, 1, 0); title.Position = UDim2.new(0, 16, 0, 0)
    title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = header

    local min_btn = Instance.new("TextButton")
    min_btn.Text = "▁"; min_btn.Font = Enum.Font.GothamBold; min_btn.TextSize = 16
    min_btn.TextColor3 = C.text; min_btn.BackgroundColor3 = C.accent
    min_btn.BorderSizePixel = 0; min_btn.AutoButtonColor = false
    min_btn.Size = UDim2.new(0, 26, 0, 26); min_btn.Position = UDim2.new(1, -62, 0, 11)
    min_btn.Parent = header
    Instance.new("UICorner", min_btn).CornerRadius = UDim.new(0, 7)

    local close_x = Instance.new("TextButton")
    close_x.Text = "✕"; close_x.Font = Enum.Font.GothamBold; close_x.TextSize = 14
    close_x.TextColor3 = C.text; close_x.BackgroundColor3 = C.panel2
    close_x.BorderSizePixel = 0; close_x.AutoButtonColor = false
    close_x.Size = UDim2.new(0, 26, 0, 26); close_x.Position = UDim2.new(1, -32, 0, 11)
    close_x.Parent = header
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
    pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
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

    Octavius.gui = gui; Octavius.frame = frame
    Octavius.stats = stats_lbl; Octavius.dot = dot
    Octavius.level_lbl = lvl_lbl; Octavius.diag_lbl = diag_lbl
    Octavius.start_btn = start_btn; Octavius.close_btn = close_btn
    Octavius.min_btn = min_btn; Octavius.close_x = close_x
    Octavius.scroll = scroll; Octavius.sgrad = sgrad
end

local function update_diagnostics()
    if not Octavius.diag_lbl then return end
    local char = local_player.Character
    local bp = local_player:FindFirstChild("Backpack")
    local lv = get_level()
    local bp_count = bp and #bp:GetChildren() or 0
    local tracked = 0
    for _ in pairs(Tracker.map) do tracked = tracked + 1 end
    Octavius.diag_lbl.Text = string.format(
        "Char:%s BP:%d Lvl:%s أعداء:%d",
        char and "✓" or "✗", bp_count, lv and tostring(lv) or "?", tracked
    )
end

local function populate()
    local scroll = Octavius.scroll
    if not scroll then return end
    for _, c in ipairs(scroll:GetChildren()) do
        if c:IsA("TextButton") or c.Name == "NoItems" then c:Destroy() end
    end
    Octavius.items = get_tools()
    Octavius.last_sig = tools_sig()
    local prev_name = Octavius.selected and Octavius.selected.name or nil

    for i, item in ipairs(Octavius.items) do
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
            Octavius.selected = item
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
            Octavius.selected = item
        end)
    end

    if not Octavius.selected or not Octavius.selected.tool or not Octavius.selected.tool.Parent then
        if Octavius.items[1] then
            Octavius.selected = Octavius.items[1]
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
    Octavius.start_btn.MouseButton1Click:Connect(function()
        if not Octavius.selected then populate() end
        if not Octavius.selected then
            Octavius.stats.Text = "لا توجد أدوات — فعّل سلاح أو فاكهة"
            Octavius.stats.TextColor3 = C.red
            return
        end
        Octavius.stats.TextColor3 = C.text2
        Octavius.running = not Octavius.running
        Octavius.gen = Octavius.gen + 1
        local gen = Octavius.gen
        if Octavius.running then
            Octavius.start_btn.Text = "إيـقـاف التفريم"
            Octavius.dot.BackgroundColor3 = C.green
            Octavius.stats.Text = "الحالة: شغال..."
            Octavius.sgrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 90, 90)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 60, 60)),
            })
            Octavius.blacklist = {}; Octavius.current_giver = nil
            Octavius.kills_since_accept = 0; Octavius.no_enemy_since = nil
            RemoteCache = {}
            main_loop(gen)
        else
            Octavius.start_btn.Text = "ابـدأ التفريم"
            Octavius.dot.BackgroundColor3 = C.disabled
            Octavius.stats.Text = "الحالة: متوقف"
            Octavius.sgrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, C.accent_h),
                ColorSequenceKeypoint.new(1, C.accent),
            })
            unhover()
        end
    end)

    local function close_all()
        Octavius.running = false; Octavius.gen = Octavius.gen + 1
        unhover()
        if Octavius.gui then Octavius.gui:Destroy() end
    end
    Octavius.close_btn.MouseButton1Click:Connect(close_all)
    Octavius.close_x.MouseButton1Click:Connect(close_all)

    Octavius.min_btn.MouseButton1Click:Connect(function()
        Octavius.minimized = not Octavius.minimized
        TweenService:Create(Octavius.frame, TweenInfo.new(0.25), {
            Size = Octavius.minimized and UDim2.new(0, 400, 0, 48) or UDim2.new(0, 400, 0, 470)
        }):Play()
    end)
end

-- ====== Watchers (lighter) ======
task.spawn(function()
    while Octavius.gui and Octavius.gui.Parent do
        if Octavius.level_lbl then
            local lv = get_level()
            Octavius.level_lbl.Text = "المستوى: " .. (lv and tostring(lv) or "...")
        end
        task.wait(1.5)
    end
end)

task.spawn(function()
    while Octavius.gui and Octavius.gui.Parent do
        task.wait(3)
        update_diagnostics()
    end
end)

task.spawn(function()
    while Octavius.gui and Octavius.gui.Parent do
        task.wait(3)
        if not Octavius.running then
            local sig = tools_sig()
            if sig ~= Octavius.last_sig then populate() end
        end
    end
end)

-- ====== Boot ======
local ok, err = pcall(function()
    build_ui()
    setup_tracker()
    populate()
    bind()
end)

if not ok then
    warn("[Octavius] BOOT ERROR: " .. tostring(err))
end