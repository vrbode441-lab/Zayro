-- language: lua, target: Blox Fruits / Delta executor
-- Octavius v20 — Buso, per-category attack speed, hitbox expand, tween, persistent abandoned
-- ============================================================

local Players             = game:GetService("Players")
local RS                  = game:GetService("ReplicatedStorage")
local TweenService        = game:GetService("TweenService")
local VirtualUser         = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Stats               = game:GetService("Stats")
local RunService          = game:GetService("RunService")
local LP                  = Players.LocalPlayer
local CommF               = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

local S = {
    running = false, gen = 0, level_mode = "auto",
    gui = nil, frame = nil, restore_gui = nil,
    stats = nil, dot = nil, level_lbl = nil, mode_lbl = nil, diag_lbl = nil,
    start_btn = nil, close_btn = nil, min_btn = nil, close_x = nil,
    scroll = nil, sgrad = nil, tweens = {}, min_hide = {}, minimized = false,
    items = {}, selected = nil, last_sig = "",
    current_target = nil, quest = nil,
    abandoned = {},  -- persistent across sessions
    last_teleport = 0, last_skill = 0, skill_cd = {},
    target_hp = nil, target_at = 0,
    char_conn = nil, fast_attack = true,
    hitbox_originals = {},
}

-- ====== Quest Map (same as v19) ======
local QUEST_DATA = {
    {min=1,max=9,mob="Bandit",quest="BanditQuest1",idx=1,npc=CFrame.new(1062,16,1546),mobPos=CFrame.new(1090,20,1560)},
    {min=10,max=14,mob="Monkey",quest="JungleQuest",idx=1,npc=CFrame.new(-1600,36,154),mobPos=CFrame.new(-1447,50,191)},
    {min=15,max=29,mob="Gorilla",quest="JungleQuest",idx=2,npc=CFrame.new(-1600,36,154),mobPos=CFrame.new(-1250,50,300)},
    {min=30,max=39,mob="Pirate",quest="BuggyQuest1",idx=1,npc=CFrame.new(-1140,4,3830),mobPos=CFrame.new(-1100,20,3900)},
    {min=40,max=59,mob="Brute",quest="BuggyQuest1",idx=2,npc=CFrame.new(-1140,4,3830),mobPos=CFrame.new(-900,20,4000)},
    {min=60,max=74,mob="Desert Bandit",quest="DesertQuest",idx=1,npc=CFrame.new(900,5,4390),mobPos=CFrame.new(1100,20,4400)},
    {min=75,max=89,mob="Desert Officer",quest="DesertQuest",idx=2,npc=CFrame.new(900,5,4390),mobPos=CFrame.new(1200,20,4500)},
    {min=90,max=99,mob="Snow Bandit",quest="SnowQuest",idx=1,npc=CFrame.new(1380,-50,1600),mobPos=CFrame.new(1500,-30,1500)},
    {min=100,max=119,mob="Snowman",quest="SnowQuest",idx=2,npc=CFrame.new(1380,-50,1600),mobPos=CFrame.new(1600,-30,1700)},
    {min=120,max=149,mob="Chief Petty Officer",quest="MarineQuest2",idx=1,npc=CFrame.new(-5040,30,4300),mobPos=CFrame.new(-5200,40,4400)},
    {min=150,max=174,mob="Sky Bandit",quest="SkyQuest",idx=1,npc=CFrame.new(-4900,700,710),mobPos=CFrame.new(-4800,720,800)},
    {min=175,max=189,mob="Dark Master",quest="SkyQuest",idx=2,npc=CFrame.new(-4900,700,710),mobPos=CFrame.new(-4700,720,900)},
    {min=875,max=899,mob="Marine Lieutenant",quest="MarineQuest3",idx=1,npc=CFrame.new(-2440,73,-3210),mobPos=CFrame.new(-2500,80,-3300)},
    {min=900,max=924,mob="Marine Captain",quest="MarineQuest3",idx=2,npc=CFrame.new(-2440,73,-3210),mobPos=CFrame.new(-2600,80,-3400)},
    {min=1250,max=1274,mob="Ship Deckhand",quest="ShipQuest1",idx=1,npc=CFrame.new(1200,20,3300),mobPos=CFrame.new(1300,30,3400)},
    {min=1275,max=1299,mob="Ship Engineer",quest="ShipQuest1",idx=2,npc=CFrame.new(1200,20,3300),mobPos=CFrame.new(1400,30,3500)},
    {min=1300,max=1324,mob="Ship Steward",quest="ShipQuest2",idx=1,npc=CFrame.new(1200,20,3300),mobPos=CFrame.new(1500,30,3600)},
    {min=1325,max=1349,mob="Ship Officer",quest="ShipQuest2",idx=2,npc=CFrame.new(1200,20,3300),mobPos=CFrame.new(1600,30,3700)},
    {min=1350,max=1374,mob="Arctic Warrior",quest="FrostQuest",idx=1,npc=CFrame.new(-5900,-30,-6700),mobPos=CFrame.new(-6000,-20,-6800)},
    {min=1375,max=1399,mob="Snow Lurker",quest="FrostQuest",idx=2,npc=CFrame.new(-5900,-30,-6700),mobPos=CFrame.new(-6100,-20,-6900)},
    {min=1425,max=1449,mob="Sea Soldier",quest="ForgottenQuest",idx=1,npc=CFrame.new(-3000,-30,-9500),mobPos=CFrame.new(-3100,-20,-9600)},
    {min=1450,max=1474,mob="Water Fighter",quest="ForgottenQuest",idx=2,npc=CFrame.new(-3000,-30,-9500),mobPos=CFrame.new(-3200,-20,-9700)},
    {min=1500,max=1524,mob="Pirate Millionaire",quest="PiratePortQuest",idx=1,npc=CFrame.new(-290,45,5580),mobPos=CFrame.new(-300,50,5600)},
    {min=1525,max=1549,mob="Pistol Billionaire",quest="PiratePortQuest",idx=2,npc=CFrame.new(-290,45,5580),mobPos=CFrame.new(-400,50,5700)},
    {min=1900,max=1924,mob="Jungle Pirate",quest="DeepForestIsland2",idx=1,npc=CFrame.new(-12680,330,-9900),mobPos=CFrame.new(-12700,340,-10000)},
    {min=2300,max=2324,mob="Cocoa Warrior",quest="ChocQuest1",idx=1,npc=CFrame.new(500,50,500),mobPos=CFrame.new(600,60,600)},
    {min=2325,max=2349,mob="Chocolate Bar Battler",quest="ChocQuest1",idx=2,npc=CFrame.new(500,50,500),mobPos=CFrame.new(700,60,700)},
    {min=2350,max=2374,mob="Sweet Thief",quest="ChocQuest2",idx=1,npc=CFrame.new(500,50,500),mobPos=CFrame.new(800,60,800)},
    {min=2375,max=2399,mob="Candy Rebel",quest="ChocQuest2",idx=2,npc=CFrame.new(500,50,500),mobPos=CFrame.new(900,60,900)},
    {min=2450,max=2474,mob="Isle Outlaw",quest="TikiQuest1",idx=1,npc=CFrame.new(-1200,20,-5000),mobPos=CFrame.new(-1300,30,-5100)},
    {min=2475,max=2524,mob="Island Boy",quest="TikiQuest1",idx=2,npc=CFrame.new(-1200,20,-5000),mobPos=CFrame.new(-1400,30,-5200)},
}

-- ====== Utils ======
local function pr(fn, ...) local ok,r=pcall(fn,...); if ok then return r end; return nil end
local function get_ping() return pr(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end) or 100 end
local function gauss(ms,sd) local u1=math.random(); local u2=math.random(); if u1<1e-9 then u1=1e-9 end; local z=math.sqrt(-2*math.log(u1))*math.cos(2*math.pi*u2); return math.max(0.03, ms/1000 + z*(sd/1000)) end
local function fresh_root() local c=LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function fresh_hum() local c=LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end

local function get_level()
    local d=LP:FindFirstChild("Data"); if not d then return nil end
    local lv=d:FindFirstChild("Level"); if not lv then return nil end
    return tonumber(lv.Value)
end

local function get_quest_title()
    local pg=LP:FindFirstChild("PlayerGui"); if not pg then return nil end
    local main=pg:FindFirstChild("Main"); if not main then return nil end
    local q=main:FindFirstChild("Quest"); if not q then return nil end
    if not q.Visible then return nil end
    local c=q:FindFirstChild("Container"); if not c then return nil end
    local qt=c:FindFirstChild("QuestTitle")
    if qt then local t=qt:FindFirstChild("Title"); if t then return t.Text end end
    return nil
end

local function is_boss_quest(title)
    if not title then return false end
    return title:find("Defeat 1 ", 1, true) ~= nil or title:find("Kill 1 ", 1, true) ~= nil
end

local function get_mob_from_title(title)
    if not title then return nil end
    local m = title:match("Defeat%s+%d+%s+([%w%s]-)%s+%(")
        or title:match("Defeat%s+%d+%s+([%w%s]+)$")
        or title:match("Kill%s+%d+%s+([%w%s]-)%s+%(")
        or title:match("Kill%s+%d+%s+([%w%s]+)$")
    if m then return (m:gsub("%s+$","")) end
    return nil
end

local function get_quest_for_level(lv)
    if not lv then return nil end
    local best=nil
    for _,q in ipairs(QUEST_DATA) do
        local key=q.quest.."_"..q.idx
        local ab=S.abandoned[key]
        if not ab or tick()-ab > 600 then
            if lv >= q.min and lv <= q.max then best=q; break end
        end
    end
    if not best then
        local closest=nil; local diff=math.huge
        for _,q in ipairs(QUEST_DATA) do
            local d=math.abs(lv-q.min); if d<diff then diff=d; closest=q end
        end
        best=closest
    end
    return best
end

-- FIX #4: abandoned map NOT cleared on start
local function start_quest(q)
    if not q then return false end
    local root=fresh_root(); if not root then return false end
    for i=1, 3 do
        pr(function() root.CFrame = q.npc end)
        task.wait(0.35 + i*0.1)
        pr(function() CommF:InvokeServer("StartQuest", q.quest, q.idx) end)
        task.wait(0.4)
        if get_quest_title() then return true end
    end
    return false
end

-- FIX #2: Buso (Haki) — needed for elemental enemies
local function ensure_buso()
    local char=LP.Character; if not char then return end
    if char:FindFirstChild("HasBuso") then return end
    pr(function() CommF:InvokeServer("Buso") end)
end

-- ====== Tools ======
local FRUIT_NAMES = {"dough","kitsune","leopard","dragon","venom","shadow","buddha","portal","rumble","light","dark","ice","magma","bomb","spike","flame","falcon","chop","spring","kilo","rocket","spin","blade","smoke","love","spider","sound","phoenix","rubber","barrier","revive","paw","gravity","quake","control","spirit","gas","tiger","yeti","bird","mammoth","pain","creation","earth","blizzard","diamond","eagle","mochi","ghost","string","snow","sand","door","human","fruit"}

local function category_of(t)
    if not t or not t:IsA("Tool") then return nil end
    local n=t.Name:lower()
    for _,f in ipairs(FRUIT_NAMES) do if n:find(f,1,true) then return "fruit" end end
    if n:find("sword") or n:find("blade") or n:find("katana") or n:find("cutlass") or n:find("saber") or n:find("rapier") or n:find("trident") or n:find("axe") or n:find("club") or n:find("spear") or n:find("scythe") or n:find("longsword") or n:find("pole") or n:find("staff") or n:find("kanabo") or n:find("bisento") or n:find("hatchet") or n:find("flail") or n:find("hammer") then return "sword" end
    if n:find("gun") or n:find("pistol") or n:find("rifle") or n:find("revolver") or n:find("bazooka") or n:find("cannon") or n:find("blaster") or n:find("shotgun") or n:find("launcher") or n:find("slingshot") then return "gun" end
    if n:find("combat") or n:find("black") or n:find("step") or n:find("superhuman") or n:find("fishman") or n:find("electric") or n:find("death") or n:find("shark") or n:find("style") then return "style" end
    return "other"
end

local function get_tools()
    local list,seen={},{}
    local char=LP.Character
    if char then for _,t in ipairs(char:GetChildren()) do if t:IsA("Tool") then local c=category_of(t); if c then table.insert(list,{tool=t,name=t.Name,category=c,equipped=true}); seen[t.Name]=true end end end end
    local bp=LP:FindFirstChild("Backpack")
    if bp then for _,t in ipairs(bp:GetChildren()) do if t:IsA("Tool") and not seen[t.Name] then local c=category_of(t); if c then table.insert(list,{tool=t,name=t.Name,category=c,equipped=false}); seen[t.Name]=true end end end end
    return list
end

-- ====== Hover ======
local function get_hover_bp()
    local root=fresh_root(); if not root then return nil end
    local bp=root:FindFirstChild("__hover")
    if not bp then
        bp=Instance.new("BodyPosition"); bp.Name="__hover"
        bp.MaxForce=Vector3.new(5e4,5e4,5e4); bp.P=3200; bp.D=550
        pr(function() bp.Parent=root end)
    end
    return bp
end

local function hover(t)
    if not t or not t.model then return end
    local head=t.model:FindFirstChild("Head")
    local base = head and head.Position or (t.root and t.root.Position)
    if not base then return end
    local bp=get_hover_bp(); if not bp then return end
    local a=math.random()*math.pi*2; local r=1.8+math.random()*0.6
    pr(function() bp.Position = base + Vector3.new(math.cos(a)*r, 2+math.random()*0.8, math.sin(a)*r) end)
    local root=fresh_root()
    if root and t.root and t.root.Parent then
        pr(function() root.CFrame=CFrame.lookAt(root.Position, t.root.Position) end)
    end
end

local function unhover()
    local root=fresh_root()
    if root then local bp=root:FindFirstChild("__hover"); if bp then pr(function() bp:Destroy() end) end end
end

-- ====== Attack (FIX #1: per-category speed) ======
local SKILL_BY_CAT = {
    fruit={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C,Enum.KeyCode.V,Enum.KeyCode.F},
    sword={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C},
    style={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C},
    gun={Enum.KeyCode.Z},
    other={Enum.KeyCode.Z},
}

local function fire_skill(cat)
    local keys=SKILL_BY_CAT[cat] or SKILL_BY_CAT.other
    local now=tick()
    for _,k in ipairs(keys) do
        if not S.skill_cd[k] or now>=S.skill_cd[k] then
            if keypress and keyrelease then pcall(function() keypress(k); keyrelease(k) end)
            else pcall(function() VirtualInputManager:SendKeyEvent(true,k,false,game) end); pcall(function() VirtualInputManager:SendKeyEvent(false,k,false,game) end) end
            S.skill_cd[k]=now+2.0
            return
        end
    end
end

local function equip_tool(tool)
    local char=LP.Character; if not char or not tool then return false end
    if tool.Parent==char then return true end
    local hum=fresh_hum(); if not hum then return false end
    pr(function() hum:EquipTool(tool) end)
    local dl=tick()+0.6
    while tick()<dl do if tool.Parent==char then return true end; task.wait(0.03) end
    return tool.Parent==char
end

-- FIX #1: sword=1400ms (dash safe), fruit/style=150ms, gun=200ms
local function attack_delay(cat)
    if not S.fast_attack then return 1.4 end
    if cat == "sword" then return 1.4 end  -- dash safe
    if cat == "gun" then return 0.25 end
    return 0.15  -- fruit/style
end

local function fast_attack(item, target)
    if not item or not item.tool or not target then return false end
    local char=LP.Character; if not char then return false end
    if not equip_tool(item.tool) then return false end
    task.wait(0.12)
    ensure_buso()  -- FIX #2
    local delay = attack_delay(item.category)
    for i=1, 4 do
        if not S.running then return false end
        if not target.model or not target.model.Parent then return false end
        if not target.hum or not target.hum.Parent or target.hum.Health<=0 then return false end
        local root=fresh_root()
        if root and target.root and target.root.Parent then
            pr(function() root.CFrame=CFrame.lookAt(root.Position, target.root.Position) end)
        end
        -- FIX #3: hitbox expand
        if target.root and not S.hitbox_originals[target.root] then
            S.hitbox_originals[target.root] = target.root.Size
            pr(function() target.root.Size = Vector3.new(60,60,60) end)
        end
        if item.tool.Enabled ~= false then
            pr(function() item.tool:Activate() end)
            pr(function()
                VirtualUser:CaptureController()
                VirtualUser:Button1Down(Vector2.new(0,0))
                VirtualUser:Button1Up(Vector2.new(0,0))
            end)
        end
        if i%2==0 then fire_skill(item.category) end
        task.wait(delay)
    end
    -- restore hitbox
    if target.root and S.hitbox_originals[target.root] then
        pr(function() target.root.Size = S.hitbox_originals[target.root] end)
        S.hitbox_originals[target.root] = nil
    end
    return true
end

-- ====== Find Mob ======
local function find_mob(mob_name)
    local folder=workspace:FindFirstChild("Enemies")
    if not folder or not mob_name then return nil end
    local my_root=fresh_root(); if not my_root then return nil end
    local best, bd=nil, math.huge
    for _,v in ipairs(folder:GetChildren()) do
        if v.Name:find(mob_name,1,true) then
            local hum=v:FindFirstChildOfClass("Humanoid")
            local root=v:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health>0 then
                local d=(root.Position-my_root.Position).Magnitude
                if d<bd then best={model=v,hum=hum,root=root}; bd=d end
            end
        end
    end
    return best
end

-- ====== Main Loop ======
local function main_loop(gen)
    task.spawn(function()
        while S.running and S.gen==gen do
            local lv = get_level()
            if not lv then
                S.stats.Text = "انتظار تحميل البيانات..."
                task.wait(0.5)
            else
                if S.level_lbl then S.level_lbl.Text = "المستوى: " .. tostring(lv) end
                ensure_buso()  -- keep buso active
                local title = get_quest_title()
                if not title then
                    local q = get_quest_for_level(lv)
                    if not q then
                        S.stats.Text = "لفل " .. lv .. " مش في الخريطة"
                        task.wait(1)
                    else
                        S.stats.Text = "بدء مهمة: " .. q.mob
                        local ok = start_quest(q)
                        if not ok then
                            S.stats.Text = "فشل بدء المهمة — إعادة"
                            task.wait(2)
                        end
                    end
                else
                    if is_boss_quest(title) then
                        local q = get_quest_for_level(lv)
                        if q then S.abandoned[q.quest.."_"..q.idx] = tick() end
                        pr(function() CommF:InvokeServer("AbandonQuest") end)
                        S.stats.Text = "مهمة بوس — تم التجاهل"
                        task.wait(1)
                    else
                        local mob = get_mob_from_title(title)
                        if not mob then
                            local q = get_quest_for_level(lv)
                            mob = q and q.mob
                        end
                        if mob then
                            local t = find_mob(mob)
                            if t then
                                S.current_target = t
                                hover(t)
                                local now=tick()
                                if not S.target_hp or S.current_target~=t or now-S.target_at>8 then
                                    S.target_hp=t.hum.Health; S.target_at=now
                                else
                                    if t.hum.Health >= S.target_hp-5 then
                                        if now-S.target_at>10 then S.current_target=nil; S.target_hp=nil; unhover() end
                                    else S.target_hp=t.hum.Health; S.target_at=now end
                                end
                                if S.current_target and S.selected and S.selected.tool and S.selected.tool.Parent then
                                    fast_attack(S.selected, t)
                                end
                                S.stats.Text = "قتال: "..mob.." | HP: "..math.floor(t.hum.Health)
                            else
                                unhover()
                                local q=get_quest_for_level(lv); local root=fresh_root()
                                if root and q and q.mobPos and tick()-S.last_teleport>1.5 then
                                    pr(function() root.CFrame=q.mobPos end); S.last_teleport=tick()
                                end
                                S.stats.Text = "دور على: "..mob
                            end
                        end
                    end
                end
            end
            task.wait(0.1)
        end
        unhover()
    end)
end

-- ====== UI (min/hide/mode/fast toggle) ======
local function pick_parent()
    if gethui then local ok,h=pcall(gethui); if ok and h then return h end end
    local core=pr(function() return game:GetService("CoreGui") end)
    if core then local test=Instance.new("Folder"); local ok=pcall(function() test.Parent=core end); test:Destroy(); if ok then return core end end
    return LP:WaitForChild("PlayerGui",5)
end

local function build_ui(parent)
    local gui=Instance.new("ScreenGui"); gui.Name="Octavius_UI"; gui.ResetOnSpawn=false; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=parent
    local frame=Instance.new("Frame"); frame.Size=UDim2.new(0,370,0,450); frame.Position=UDim2.new(0.5,-185,0.5,-225)
    frame.BackgroundColor3=Color3.fromRGB(8,10,16); frame.BorderSizePixel=0; frame.Active=true; frame.Draggable=true; frame.ClipsDescendants=true; frame.Parent=gui
    Instance.new("UICorner",frame).CornerRadius=UDim.new(0,12)
    local st=Instance.new("UIStroke",frame); st.Color=Color3.fromRGB(60,140,220); st.Thickness=1.2; st.Transparency=0.35

    local header=Instance.new("Frame"); header.Size=UDim2.new(1,0,0,44); header.BackgroundColor3=Color3.fromRGB(24,30,42); header.BorderSizePixel=0; header.ZIndex=5; header.Parent=frame
    Instance.new("UICorner",header).CornerRadius=UDim.new(0,12)

    local title=Instance.new("TextLabel"); title.Text="⚓  أوكتافيوس v20"; title.Font=Enum.Font.GothamBold; title.TextSize=15; title.TextColor3=Color3.fromRGB(255,255,255); title.BackgroundTransparency=1; title.Size=UDim2.new(1,-100,1,0); title.Position=UDim2.new(0,14,0,0); title.TextXAlignment=Enum.TextXAlignment.Left; title.ZIndex=6; title.Parent=header

    local min_btn=Instance.new("TextButton"); min_btn.Text="▁"; min_btn.Font=Enum.Font.GothamBold; min_btn.TextSize=15; min_btn.TextColor3=Color3.fromRGB(255,255,255); min_btn.BackgroundColor3=Color3.fromRGB(45,120,220); min_btn.BorderSizePixel=0; min_btn.AutoButtonColor=false; min_btn.Size=UDim2.new(0,24,0,24); min_btn.Position=UDim2.new(1,-58,0,10); min_btn.ZIndex=6; min_btn.Parent=header
    Instance.new("UICorner",min_btn).CornerRadius=UDim.new(0,6)

    local close_x=Instance.new("TextButton"); close_x.Text="✕"; close_x.Font=Enum.Font.GothamBold; close_x.TextSize=13; close_x.TextColor3=Color3.fromRGB(255,255,255); close_x.BackgroundColor3=Color3.fromRGB(24,30,42); close_x.BorderSizePixel=0; close_x.AutoButtonColor=false; close_x.Size=UDim2.new(0,24,0,24); close_x.Position=UDim2.new(1,-30,0,10); close_x.ZIndex=6; close_x.Parent=header
    Instance.new("UICorner",close_x).CornerRadius=UDim.new(0,6)

    local lvl_f=Instance.new("Frame"); lvl_f.Size=UDim2.new(1,-28,0,32); lvl_f.Position=UDim2.new(0,14,0,54); lvl_f.BackgroundColor3=Color3.fromRGB(16,20,28); lvl_f.BorderSizePixel=0; lvl_f.Parent=frame
    Instance.new("UICorner",lvl_f).CornerRadius=UDim.new(0,8)
    local lvl_lbl=Instance.new("TextLabel"); lvl_lbl.Text="المستوى: ..."; lvl_lbl.Font=Enum.Font.GothamBold; lvl_lbl.TextSize=12; lvl_lbl.TextColor3=Color3.fromRGB(255,255,255); lvl_lbl.BackgroundTransparency=1; lvl_lbl.Size=UDim2.new(1,-20,1,0); lvl_lbl.Position=UDim2.new(0,10,0,0); lvl_lbl.TextXAlignment=Enum.TextXAlignment.Right; lvl_lbl.Parent=lvl_f

    local stat_f=Instance.new("Frame"); stat_f.Size=UDim2.new(1,-28,0,28); stat_f.Position=UDim2.new(0,14,0,92); stat_f.BackgroundColor3=Color3.fromRGB(16,20,28); stat_f.BorderSizePixel=0; stat_f.Parent=frame
    Instance.new("UICorner",stat_f).CornerRadius=UDim.new(0,8)
    local dot=Instance.new("Frame"); dot.Size=UDim2.new(0,8,0,8); dot.Position=UDim2.new(0,10,0.5,-4); dot.BackgroundColor3=Color3.fromRGB(70,80,100); dot.BorderSizePixel=0; dot.Parent=stat_f
    Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
    local stats_lbl=Instance.new("TextLabel"); stats_lbl.Text="الحالة: متوقف"; stats_lbl.Font=Enum.Font.GothamMedium; stats_lbl.TextSize=12; stats_lbl.TextColor3=Color3.fromRGB(170,180,200); stats_lbl.BackgroundTransparency=1; stats_lbl.Size=UDim2.new(1,-36,1,0); stats_lbl.Position=UDim2.new(0,26,0,0); stats_lbl.TextXAlignment=Enum.TextXAlignment.Right; stats_lbl.Parent=stat_f

    local mode_btn=Instance.new("TextButton"); mode_btn.Text="الوضع: تلقائي"; mode_btn.Font=Enum.Font.GothamBold; mode_btn.TextSize=11; mode_btn.TextColor3=Color3.fromRGB(230,200,80); mode_btn.BackgroundColor3=Color3.fromRGB(16,20,28); mode_btn.BorderSizePixel=0; mode_btn.AutoButtonColor=false; mode_btn.Size=UDim2.new(1,-28,0,26); mode_btn.Position=UDim2.new(0,14,0,126); mode_btn.Parent=frame
    Instance.new("UICorner",mode_btn).CornerRadius=UDim.new(0,8)

    local fast_btn=Instance.new("TextButton"); fast_btn.Text="Fast Attack: ON (سيف آمن)"; fast_btn.Font=Enum.Font.GothamBold; fast_btn.TextSize=10; fast_btn.TextColor3=Color3.fromRGB(80,220,140); fast_btn.BackgroundColor3=Color3.fromRGB(16,20,28); fast_btn.BorderSizePixel=0; fast_btn.AutoButtonColor=false; fast_btn.Size=UDim2.new(1,-28,0,24); fast_btn.Position=UDim2.new(0,14,0,156); fast_btn.Parent=frame
    Instance.new("UICorner",fast_btn).CornerRadius=UDim.new(0,8)

    local sec=Instance.new("TextLabel"); sec.Text="اختر سلاح/فاكهة/أسلوب"; sec.Font=Enum.Font.GothamBold; sec.TextSize=11; sec.TextColor3=Color3.fromRGB(70,150,245); sec.BackgroundTransparency=1; sec.Size=UDim2.new(1,-28,0,18); sec.Position=UDim2.new(0,14,0,184); sec.TextXAlignment=Enum.TextXAlignment.Right; sec.Parent=frame

    local scroll=Instance.new("ScrollingFrame"); scroll.Size=UDim2.new(1,-28,0,100); scroll.Position=UDim2.new(0,14,0,204); scroll.BackgroundColor3=Color3.fromRGB(16,20,28); scroll.BorderSizePixel=0; scroll.ScrollBarThickness=3; scroll.ScrollBarImageColor3=Color3.fromRGB(45,120,220); scroll.CanvasSize=UDim2.new(0,0,0,0); scroll.Parent=frame
    Instance.new("UICorner",scroll).CornerRadius=UDim.new(0,8)
    local ll=Instance.new("UIListLayout",scroll); ll.Padding=UDim.new(0,3); ll.SortOrder=Enum.SortOrder.LayoutOrder
    local pad=Instance.new("UIPadding",scroll); pad.PaddingTop=UDim.new(0,4); pad.PaddingBottom=UDim.new(0,4); pad.PaddingLeft=UDim.new(0,4); pad.PaddingRight=UDim.new(0,4)

    local diag_lbl=Instance.new("TextLabel"); diag_lbl.Text="تشخيص: ..."; diag_lbl.Font=Enum.Font.Code; diag_lbl.TextSize=9; diag_lbl.TextColor3=Color3.fromRGB(170,180,200); diag_lbl.BackgroundTransparency=1; diag_lbl.Size=UDim2.new(1,-28,0,14); diag_lbl.Position=UDim2.new(0,14,0,310); diag_lbl.TextXAlignment=Enum.TextXAlignment.Center; diag_lbl.Parent=frame

    local start_btn=Instance.new("TextButton"); start_btn.Text="ابـدأ التفريم"; start_btn.Font=Enum.Font.GothamBold; start_btn.TextSize=16; start_btn.TextColor3=Color3.fromRGB(255,255,255); start_btn.BackgroundColor3=Color3.fromRGB(45,120,220); start_btn.BorderSizePixel=0; start_btn.AutoButtonColor=false; start_btn.Size=UDim2.new(1,-110,0,44); start_btn.Position=UDim2.new(0,14,1,-56); start_btn.Parent=frame
    Instance.new("UICorner",start_btn).CornerRadius=UDim.new(0,10)
    local sgrad=Instance.new("UIGradient",start_btn); sgrad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(70,150,245)),ColorSequenceKeypoint.new(1,Color3.fromRGB(45,120,220))}); sgrad.Rotation=90

    local close_btn=Instance.new("TextButton"); close_btn.Text="إغلاق"; close_btn.Font=Enum.Font.GothamBold; close_btn.TextSize=11; close_btn.TextColor3=Color3.fromRGB(255,255,255); close_btn.BackgroundColor3=Color3.fromRGB(24,30,42); close_btn.BorderSizePixel=0; close_btn.AutoButtonColor=false; close_btn.Size=UDim2.new(0,80,0,44); close_btn.Position=UDim2.new(1,-94,1,-56); close_btn.Parent=frame
    Instance.new("UICorner",close_btn).CornerRadius=UDim.new(0,10)

    S.gui=gui; S.frame=frame; S.stats=stats_lbl; S.dot=dot; S.level_lbl=lvl_lbl; S.mode_lbl=mode_btn; S.diag_lbl=diag_lbl
    S.start_btn=start_btn; S.close_btn=close_btn; S.min_btn=min_btn; S.close_x=close_x; S.scroll=scroll; S.sgrad=sgrad; S.fast_btn=fast_btn
    S.min_hide={lvl_f, stat_f, mode_btn, fast_btn, sec, scroll, diag_lbl, start_btn, close_btn}
end

local function populate()
    local scroll=S.scroll; if not scroll then return end
    for _,c in ipairs(scroll:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
    S.items = get_tools()
    S.last_sig = ""
    for _,i in ipairs(S.items) do S.last_sig = S.last_sig .. i.name .. "|" end
    if #S.items==0 then
        local ni=Instance.new("TextLabel"); ni.Text="لا توجد أدوات"; ni.Font=Enum.Font.GothamMedium; ni.TextSize=11; ni.TextColor3=Color3.fromRGB(170,180,200); ni.BackgroundTransparency=1; ni.Size=UDim2.new(1,0,0,28); ni.Parent=scroll; S.selected=nil; return
    end
    local buttons = {}
    for i,item in ipairs(S.items) do
        local b=Instance.new("TextButton"); b.LayoutOrder=i; b.Text=item.name .. (item.equipped and " ●" or ""); b.Font=Enum.Font.GothamMedium; b.TextSize=11; b.TextColor3=Color3.fromRGB(255,255,255); b.BackgroundColor3=Color3.fromRGB(24,30,42); b.BorderSizePixel=0; b.AutoButtonColor=false; b.Size=UDim2.new(1,-8,0,26); b.Parent=scroll
        Instance.new("UICorner",b).CornerRadius=UDim.new(0,6)
        buttons[i] = b
        b.MouseButton1Click:Connect(function()
            for _,bb in ipairs(buttons) do bb.BackgroundColor3=Color3.fromRGB(24,30,42) end
            b.BackgroundColor3=Color3.fromRGB(45,120,220); S.selected=item
        end)
    end
    if not S.selected or (S.selected.tool and not S.selected.tool.Parent) then
        if S.items[1] then S.selected=S.items[1]; buttons[1].BackgroundColor3=Color3.fromRGB(45,120,220) end
    end
    update_diag()
end

function update_diag()
    if not S.diag_lbl then return end
    local lv=get_level()
    local ab=0; for _ in pairs(S.abandoned) do ab=ab+1 end
    S.diag_lbl.Text = string.format("Lvl:%s Ping:%d Ab:%d", lv and tostring(lv) or "?", math.floor(get_ping()), ab)
end

local function bind(parent)
    S.start_btn.MouseButton1Click:Connect(function()
        if not S.selected then populate() end
        if not S.selected then S.stats.Text="اختر أداة أولاً"; S.stats.TextColor3=Color3.fromRGB(220,80,80); return end
        S.stats.TextColor3=Color3.fromRGB(170,180,200)
        S.running = not S.running; S.gen = S.gen + 1; local gen=S.gen
        if S.running then
            S.start_btn.Text="إيـقـاف"; S.dot.BackgroundColor3=Color3.fromRGB(80,220,140); S.stats.Text="الحالة: شغال..."
            S.sgrad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(200,90,90)),ColorSequenceKeypoint.new(1,Color3.fromRGB(150,60,60))})
            -- NOTE: abandoned NOT cleared (persistent)
            S.skill_cd={}; S.target_hp=nil
            main_loop(gen)
        else
            S.start_btn.Text="ابـدأ التفريم"; S.dot.BackgroundColor3=Color3.fromRGB(70,80,100); S.stats.Text="الحالة: متوقف"
            S.sgrad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(70,150,245)),ColorSequenceKeypoint.new(1,Color3.fromRGB(45,120,220))})
            unhover()
        end
    end)

    S.mode_lbl.MouseButton1Click:Connect(function()
        S.level_mode = (S.level_mode=="auto") and "manual" or "auto"
        S.mode_lbl.Text = "الوضع: " .. (S.level_mode=="auto" and "تلقائي" or "يدوي")
    end)

    S.fast_btn.MouseButton1Click:Connect(function()
        S.fast_attack = not S.fast_attack
        S.fast_btn.Text = "Fast Attack: " .. (S.fast_attack and "ON (سيف آمن)" or "OFF (1.4s)")
        S.fast_btn.TextColor3 = S.fast_attack and Color3.fromRGB(80,220,140) or Color3.fromRGB(220,80,80)
    end)

    S.close_x.MouseButton1Click:Connect(function()
        if S.gui then S.gui.Enabled=false end
        if S.restore_gui then return end
        local rg=Instance.new("ScreenGui"); rg.Name="Octavius_Restore"; rg.ResetOnSpawn=false; rg.Parent=parent
        local b=Instance.new("TextButton"); b.Size=UDim2.new(0,42,0,42); b.Position=UDim2.new(0,10,0.5,-21); b.Text="⊕"; b.Font=Enum.Font.GothamBold; b.TextSize=26; b.TextColor3=Color3.fromRGB(70,150,245); b.BackgroundColor3=Color3.fromRGB(24,30,42); b.BorderSizePixel=0; b.AutoButtonColor=false; b.Parent=rg
        Instance.new("UICorner",b).CornerRadius=UDim.new(1,0)
        b.MouseButton1Click:Connect(function() if S.gui then S.gui.Enabled=true end; rg:Destroy(); S.restore_gui=nil end)
        S.restore_gui=rg
    end)

    S.close_btn.MouseButton1Click:Connect(function()
        S.running=false; S.gen=S.gen+1; unhover()
        if S.char_conn then pr(function() S.char_conn:Disconnect() end) end
        if S.gui then pr(function() S.gui:Destroy() end); S.gui=nil end
        if S.restore_gui then pr(function() S.restore_gui:Destroy() end); S.restore_gui=nil end
    end)

    S.min_btn.MouseButton1Click:Connect(function()
        S.minimized = not S.minimized
        for _,c in ipairs(S.min_hide) do pr(function() c.Visible = not S.minimized end) end
        local target = S.minimized and UDim2.new(0,370,0,44) or UDim2.new(0,370,0,450)
        for _,tw in pairs(S.tweens) do pr(function() tw:Cancel() end) end
        S.tweens={}
        local tw=TweenService:Create(S.frame,TweenInfo.new(0.22,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{Size=target})
        S.tweens[1]=tw; tw:Play()
    end)

    S.char_conn = LP.CharacterAdded:Connect(function()
        S.current_target=nil; S.target_hp=nil; unhover()
        -- restore hitboxes on respawn
        for root,size in pairs(S.hitbox_originals) do
            if root and root.Parent then pr(function() root.Size = size end) end
        end
        S.hitbox_originals = {}
    end)
end

-- ====== Watchers ======
task.spawn(function()
    local t=0
    while S.gui and S.gui.Parent do
        task.wait(0.5); t=t+0.5
        if t>=1.5 then
            t=0
            local lv=get_level()
            if S.level_lbl then S.level_lbl.Text="المستوى: "..(lv and tostring(lv) or "...") end
            update_diag()
            if not S.running then
                local sig=""
                for _,i in ipairs(get_tools()) do sig=sig..i.name.."|" end
                if sig~=S.last_sig then S.last_sig=sig; populate() end
            end
        end
    end
end)

-- ====== Boot ======
local ok, err = pcall(function()
    local parent = pick_parent()
    if not parent then warn("[Octavius] no UI parent"); return end
    build_ui(parent); populate(); bind(parent)
end)
if not ok then warn("[Octavius] BOOT ERROR: "..tostring(err)) end