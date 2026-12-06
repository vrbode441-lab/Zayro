-- language: lua, target: Blox Fruits / Delta executor
-- Octavius v2 FINAL — reviewed, hardened, ban-conscious
-- ============================================================
-- إصلاحات: target scan مشترك، boss blacklist فعّال، generation token،
-- UI gradient revert، populate signature، teleport jitter، dead-hover guard،
-- keypress fallback، equips selection guard

local Players             = game:GetService("Players")
local TweenService        = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local local_player        = Players.LocalPlayer

-- ====== State ======
local Octavius = {
    running = false,
    gen = 0,
    gui = nil, frame = nil,
    stats = nil, dot = nil, level_lbl = nil,
    start_btn = nil, close_btn = nil, min_btn = nil, close_x = nil,
    scroll = nil, sgrad = nil,
    minimized = false,
    equipped = {},
    selected = nil,
    blacklist = {},
    current_target = nil,
    current_giver = nil,
    kills_since_accept = 0,
    last_kill_time = 0,
    no_enemy_since = nil,
    teleport_cd = 0,
    last_scan = 0,
    last_pop_sig = "",
}

local Shared = { targets = {}, nearest = nil }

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
}

-- ====== Helpers ======
local function category_of(t)
    if not t or not t:IsA("Tool") then return nil end
    local n = t.Name:lower()
    if n:find("fruit") then return "fruit" end
    if n:find("sword") or n:find("blade") or n:find("katana") or n:find("cutlass")
       or n:find("saber") or n:find("rapier") or n:find("trident")
       or n:find("axe") or n:find("club") or n:find("spear") then return "sword" end
    if n:find("gun") or n:find("pistol") or n:find("rifle") or n:find("revolver")
       or n:find("bazooka") or n:find("cannon") or n:find("blaster") then return "gun" end
    return "other"
end

local function get_equipped()
    local char = local_player.Character
    if not char then return {} end
    local list = {}
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            local cat = category_of(t)
            if cat and cat ~= "other" then
                table.insert(list, {tool = t, name = t.Name, category = cat})
            end
        end
    end
    return list
end

local function equipped_signature()
    local list = get_equipped()
    local names = {}
    for _, it in ipairs(list) do table.insert(names, it.name) end
    table.sort(names)
    return table.concat(names, "|")
end

local function get_level()
    local d = local_player:FindFirstChild("Data")
    if d then
        local lv = d:FindFirstChild("Level")
        if lv and lv.Value then return tonumber(lv.Value) or 0 end
    end
    return 0
end

local function send_key(kc)
    if keypress and keyrelease then
        pcall(function() keypress(kc); task.wait(0.03); keyrelease(kc) end)
        return
    end
    pcall(function() VirtualInputManager:SendKeyEvent(true, kc, false, game) end)
    task.wait(0.03)
    pcall(function() VirtualInputManager:SendKeyEvent(false, kc, false, game) end)
end

-- ====== Shared target scan (0.2s throttle) ======
local function refresh_targets()
    local now = os.clock()
    if now - Octavius.last_scan < 0.2 then return end
    Octavius.last_scan = now
    Shared.targets = {}
    Shared.nearest = nil
    local char = local_player.Character
    local my_root = char and char:FindFirstChild("HumanoidRootPart")
    if not my_root then return end
    local my = my_root.Position
    local bn, bd = nil, 500
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Humanoid") and d.Health > 0 then
            local m = d.Parent
            if m and m ~= char and m:FindFirstChild("HumanoidRootPart")
               and not Players:GetPlayerFromCharacter(m) then
                local dist = (m.HumanoidRootPart.Position - my).Magnitude
                if dist < 500 then
                    table.insert(Shared.targets, {model=m, hum=d, root=m.HumanoidRootPart})
                    if dist < bd then
                        bn = {model=m, hum=d, root=m.HumanoidRootPart}
                        bd = dist
                    end
                end
            end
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
        bp.P = 8000
        bp.D = 400
        bp.Parent = root
    end
    return bp
end

local function hover(target)
    if not target or not target.model or not target.model.Parent then return end
    if not target.hum or target.hum.Health <= 0 then return end
    local char = local_player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local bp = ensure_hover_bp(root)
    local off = Vector3.new(
        math.random(-250, 250) / 100,
        math.random(900, 1300) / 100,
        math.random(-250, 250) / 100
    )
    bp.Position = target.root.Position + off
    root.CFrame = CFrame.lookAt(root.Position, target.root.Position)
end

local function unhover()
    local char = local_player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local bp = root:FindFirstChild("__hover")
    if bp then bp:Destroy() end
end

-- ====== Attack ======
local SKILLS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}

local function attack_burst(item)
    if not item or not item.tool then return end
    local tool = item.tool
    if not tool.Parent then return end
    local char = local_player.Character
    if not char then return end
    if tool.Parent ~= char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(tool) end) end
        if tool.Parent ~= char then return end
    end
    local is_f = item.category == "fruit"
    local burst = math.random(10, 18)
    for i = 1, burst do
        if not Octavius.running then return end
        pcall(function() tool:Activate() end)
        if is_f then
            local cl = tool:FindFirstChild("Client")
            if cl then
                for _, r in ipairs(cl:GetChildren()) do
                    if r:IsA("RemoteEvent") then
                        pcall(function() r:FireServer() end)
                    end
                end
            end
        end
        if i % 4 == 0 then
            send_key(SKILLS[math.random(1, #SKILLS)])
        end
        task.wait(math.random(30, 70) / 1000)
    end
end

-- ====== Quest giver ======
local function find_givers()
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

-- ====== Coroutines ======
local function hover_coro(gen)
    task.spawn(function()
        while Octavius.running and Octavius.gen == gen do
            refresh_targets()
            local prev = Octavius.current_target
            local now_target = Shared.nearest
            if prev and prev.model and
               (not prev.model.Parent or not prev.hum or prev.hum.Health <= 0) then
                Octavius.kills_since_accept = Octavius.kills_since_accept + 1
                Octavius.last_kill_time = tick()
            end
            Octavius.current_target = now_target
            if now_target then
                hover(now_target)
            else
                unhover()
            end
            task.wait(math.random(15, 25) / 100)
        end
        unhover()
    end)
end

local function attack_coro(gen)
    task.spawn(function()
        while Octavius.running and Octavius.gen == gen do
            if Octavius.selected and Octavius.current_target
               and Octavius.current_target.hum
               and Octavius.current_target.hum.Health > 0 then
                attack_burst(Octavius.selected)
                task.wait(math.random(40, 100) / 100)
            else
                task.wait(0.1)
            end
        end
    end)
end

local function quest_coro(gen)
    task.spawn(function()
        while Octavius.running and Octavius.gen == gen do
            refresh_targets()
            if Shared.nearest then
                Octavius.no_enemy_since = nil
            else
                Octavius.no_enemy_since = Octavius.no_enemy_since or tick()
                local idle = tick() - Octavius.no_enemy_since

                -- boss detection: idle 8s + kills 1..2 + giver set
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

                if idle > 1 then
                    local char = local_player.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if root then
                        local givers = find_givers()
                        local best, bd = nil, math.huge
                        for _, g in ipairs(givers) do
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
                                    local cd_needed = math.random(70, 110) / 100
                                    if os.clock() - Octavius.teleport_cd > cd_needed then
                                        local jitter = Vector3.new(
                                            math.random(-30, 30) / 10,
                                            math.random(15, 35) / 10,
                                            math.random(30, 70) / 10
                                        )
                                        root.CFrame = CFrame.new(gr.Position + jitter)
                                        Octavius.teleport_cd = os.clock()
                                    end
                                else
                                    if fire_prompt(best.prompt) then
                                        if Octavius.current_giver ~= best.model then
                                            Octavius.current_giver = best.model
                                            Octavius.kills_since_accept = 0
                                            Octavius.last_kill_time = tick()
                                        end
                                        task.wait(1.0)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            task.wait(0.4)
        end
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
    frame.Name = "Main"
    frame.Size = UDim2.new(0, 400, 0, 440)
    frame.Position = UDim2.new(0.5, -200, 0.5, -220)
    frame.BackgroundColor3 = C.bg
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
    local st = Instance.new("UIStroke", frame)
    st.Color = C.border; st.Thickness = 1.2; st.Transparency = 0.35

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 48)
    header.BackgroundColor3 = C.panel2
    header.BorderSizePixel = 0
    header.Parent = frame
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

    local title = Instance.new("TextLabel")
    title.Text = "⚓  أوكتافيوس"
    title.Font = Enum.Font.GothamBold
    title.TextSize = 17
    title.TextColor3 = C.text
    title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, -110, 1, 0)
    title.Position = UDim2.new(0, 16, 0, 0)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local min_btn = Instance.new("TextButton")
    min_btn.Text = "▁"
    min_btn.Font = Enum.Font.GothamBold
    min_btn.TextSize = 16
    min_btn.TextColor3 = C.text
    min_btn.BackgroundColor3 = C.accent
    min_btn.BorderSizePixel = 0
    min_btn.AutoButtonColor = false
    min_btn.Size = UDim2.new(0, 26, 0, 26)
    min_btn.Position = UDim2.new(1, -62, 0, 11)
    min_btn.Parent = header
    Instance.new("UICorner", min_btn).CornerRadius = UDim.new(0, 7)

    local close_x = Instance.new("TextButton")
    close_x.Text = "✕"
    close_x.Font = Enum.Font.GothamBold
    close_x.TextSize = 14
    close_x.TextColor3 = C.text
    close_x.BackgroundColor3 = C.panel2
    close_x.BorderSizePixel = 0
    close_x.AutoButtonColor = false
    close_x.Size = UDim2.new(0, 26, 0, 26)
    close_x.Position = UDim2.new(1, -32, 0, 11)
    close_x.Parent = header
    Instance.new("UICorner", close_x).CornerRadius = UDim.new(0, 7)

    local lvl_f = Instance.new("Frame")
    lvl_f.Size = UDim2.new(1, -32, 0, 40)
    lvl_f.Position = UDim2.new(0, 16, 0, 60)
    lvl_f.BackgroundColor3 = C.panel
    lvl_f.BorderSizePixel = 0
    lvl_f.Parent = frame
    Instance.new("UICorner", lvl_f).CornerRadius = UDim.new(0, 9)

    local lvl_lbl = Instance.new("TextLabel")
    lvl_lbl.Text = "المستوى: ..."
    lvl_lbl.Font = Enum.Font.GothamBold
    lvl_lbl.TextSize = 14
    lvl_lbl.TextColor3 = C.text
    lvl_lbl.BackgroundTransparency = 1
    lvl_lbl.Size = UDim2.new(1, -20, 1, 0)
    lvl_lbl.Position = UDim2.new(0, 10, 0, 0)
    lvl_lbl.TextXAlignment = Enum.TextXAlignment.Right
    lvl_lbl.Parent = lvl_f

    local stat_f = Instance.new("Frame")
    stat_f.Size = UDim2.new(1, -32, 0, 34)
    stat_f.Position = UDim2.new(0, 16, 0, 108)
    stat_f.BackgroundColor3 = C.panel
    stat_f.BorderSizePixel = 0
    stat_f.Parent = frame
    Instance.new("UICorner", stat_f).CornerRadius = UDim.new(0, 9)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 10, 0, 10)
    dot.Position = UDim2.new(0, 12, 0.5, -5)
    dot.BackgroundColor3 = C.disabled
    dot.BorderSizePixel = 0
    dot.Parent = stat_f
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local stats_lbl = Instance.new("TextLabel")
    stats_lbl.Text = "الحالة: متوقف"
    stats_lbl.Font = Enum.Font.GothamMedium
    stats_lbl.TextSize = 13
    stats_lbl.TextColor3 = C.text2
    stats_lbl.BackgroundTransparency = 1
    stats_lbl.Size = UDim2.new(1, -40, 1, 0)
    stats_lbl.Position = UDim2.new(0, 30, 0, 0)
    stats_lbl.TextXAlignment = Enum.TextXAlignment.Right
    stats_lbl.Parent = stat_f

    local sec = Instance.new("TextLabel")
    sec.Text = "الأسلحة المفعلة — اختر واحدة للفرم"
    sec.Font = Enum.Font.GothamBold
    sec.TextSize = 12
    sec.TextColor3 = C.accent_h
    sec.BackgroundTransparency = 1
    sec.Size = UDim2.new(1, -32, 0, 22)
    sec.Position = UDim2.new(0, 16, 0, 150)
    sec.TextXAlignment = Enum.TextXAlignment.Right
    sec.Parent = frame

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -32, 0, 120)
    scroll.Position = UDim2.new(0, 16, 0, 174)
    scroll.BackgroundColor3 = C.panel
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = C.accent
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.Parent = frame
    Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 9)
    local ll = Instance.new("UIListLayout", scroll)
    ll.Padding = UDim.new(0, 4)
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", scroll)
    pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)

    local start_btn = Instance.new("TextButton")
    start_btn.Text = "ابـدأ التفريم"
    start_btn.Font = Enum.Font.GothamBold
    start_btn.TextSize = 18
    start_btn.TextColor3 = C.text
    start_btn.BackgroundColor3 = C.accent
    start_btn.BorderSizePixel = 0
    start_btn.AutoButtonColor = false
    start_btn.Size = UDim2.new(1, -120, 0, 54)
    start_btn.Position = UDim2.new(0, 16, 1, -70)
    start_btn.Parent = frame
    Instance.new("UICorner", start_btn).CornerRadius = UDim.new(0, 12)
    local sgrad = Instance.new("UIGradient", start_btn)
    sgrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.accent_h),
        ColorSequenceKeypoint.new(1, C.accent),
    })
    sgrad.Rotation = 90

    local close_btn = Instance.new("TextButton")
    close_btn.Text = "إغلاق السكريبت"
    close_btn.Font = Enum.Font.GothamBold
    close_btn.TextSize = 13
    close_btn.TextColor3 = C.text
    close_btn.BackgroundColor3 = C.panel2
    close_btn.BorderSizePixel = 0
    close_btn.AutoButtonColor = false
    close_btn.Size = UDim2.new(0, 90, 0, 54)
    close_btn.Position = UDim2.new(1, -106, 1, -70)
    close_btn.Parent = frame
    Instance.new("UICorner", close_btn).CornerRadius = UDim.new(0, 12)
    local cst = Instance.new("UIStroke", close_btn)
    cst.Color = C.border; cst.Thickness = 1; cst.Transparency = 0.4

    Octavius.gui = gui
    Octavius.frame = frame
    Octavius.stats = stats_lbl
    Octavius.dot = dot
    Octavius.level_lbl = lvl_lbl
    Octavius.start_btn = start_btn
    Octavius.close_btn = close_btn
    Octavius.min_btn = min_btn
    Octavius.close_x = close_x
    Octavius.scroll = scroll
    Octavius.sgrad = sgrad
end

-- ====== Populate ======
local function populate()
    local scroll = Octavius.scroll
    if not scroll then return end
    local prev_tool = Octavius.selected and Octavius.selected.tool or nil
    for _, c in ipairs(scroll:GetChildren()) do
        if c:IsA("TextButton") or c.Name == "NoItems" then c:Destroy() end
    end
    Octavius.equipped = get_equipped()
    Octavius.last_pop_sig = equipped_signature()

    if #Octavius.equipped == 0 then
        local ni = Instance.new("TextLabel")
        ni.Name = "NoItems"
        ni.Text = "لا توجد أدوات مفعلة — فعّل سلاح أو فاكهة"
        ni.Font = Enum.Font.GothamMedium
        ni.TextSize = 12
        ni.TextColor3 = C.text2
        ni.BackgroundTransparency = 1
        ni.Size = UDim2.new(1, 0, 0, 30)
        ni.Parent = scroll
        Octavius.selected = nil
        return
    end

    for i, item in ipairs(Octavius.equipped) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = i
        b.Text = ""
        b.BackgroundColor3 = C.panel2
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Size = UDim2.new(1, -12, 0, 32)
        b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        local bs = Instance.new("UIStroke", b)
        bs.Color = C.border; bs.Thickness = 1; bs.Transparency = 0.7

        local tag_lbl = Instance.new("TextLabel")
        tag_lbl.Text = item.category == "fruit" and "فاكهة"
                      or item.category == "sword" and "سيف"
                      or item.category == "gun" and "بندقية" or "أخرى"
        tag_lbl.Font = Enum.Font.Gotham
        tag_lbl.TextSize = 10
        tag_lbl.TextColor3 = C.accent_h
        tag_lbl.BackgroundTransparency = 1
        tag_lbl.Size = UDim2.new(0, 60, 1, 0)
        tag_lbl.Position = UDim2.new(0, 8, 0, 0)
        tag_lbl.TextXAlignment = Enum.TextXAlignment.Left
        tag_lbl.Parent = b

        local name_lbl = Instance.new("TextLabel")
        name_lbl.Text = item.name
        name_lbl.Font = Enum.Font.GothamMedium
        name_lbl.TextSize = 13
        name_lbl.TextColor3 = C.text
        name_lbl.BackgroundTransparency = 1
        name_lbl.Size = UDim2.new(1, -80, 1, 0)
        name_lbl.Position = UDim2.new(0, 70, 0, 0)
        name_lbl.TextXAlignment = Enum.TextXAlignment.Right
        name_lbl.Parent = b

        if prev_tool == item.tool then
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

    if not Octavius.selected then
        -- تحقق: هل الأداة السابقة ما زالت موجودة؟
        for _, item in ipairs(Octavius.equipped) do
            if item.tool == prev_tool then
                Octavius.selected = item
                break
            end
        end
    end
end

-- ====== Binds ======
local function bind()
    Octavius.start_btn.MouseButton1Click:Connect(function()
        if not Octavius.selected then
            Octavius.stats.Text = "اختر سلاح أولاً من القائمة"
            return
        end
        Octavius.running = not Octavius.running
        Octavius.gen = Octavius.gen + 1
        local my_gen = Octavius.gen

        if Octavius.running then
            Octavius.start_btn.Text = "إيـقـاف التفريم"
            Octavius.dot.BackgroundColor3 = C.green
            Octavius.stats.Text = "الحالة: شغال..."
            Octavius.sgrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 90, 90)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 60, 60)),
            })
            Octavius.blacklist = {}
            Octavius.current_giver = nil
            Octavius.kills_since_accept = 0
            Octavius.no_enemy_since = nil
            hover_coro(my_gen)
            attack_coro(my_gen)
            quest_coro(my_gen)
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
        Octavius.running = false
        Octavius.gen = Octavius.gen + 1
        unhover()
        if Octavius.gui then Octavius.gui:Destroy() end
    end

    Octavius.close_btn.MouseButton1Click:Connect(close_all)
    Octavius.close_x.MouseButton1Click:Connect(close_all)

    Octavius.min_btn.MouseButton1Click:Connect(function()
        Octavius.minimized = not Octavius.minimized
        local t = Octavius.minimized and UDim2.new(0, 400, 0, 48) or UDim2.new(0, 400, 0, 440)
        TweenService:Create(Octavius.frame, TweenInfo.new(0.25), {Size = t}):Play()
    end)
end

-- ====== Watchers ======
task.spawn(function()
    while Octavius.gui and Octavius.gui.Parent do
        if Octavius.level_lbl then
            Octavius.level_lbl.Text = "المستوى: " .. tostring(get_level())
        end
        task.wait(1)
    end
end)

task.spawn(function()
    while Octavius.gui and Octavius.gui.Parent do
        task.wait(2)
        if not Octavius.running then
            local s = equipped_signature()
            if s ~= Octavius.last_pop_sig then
                populate()
            end
        end
    end
end)

-- ====== Boot ======
build_ui()
populate()
bind()