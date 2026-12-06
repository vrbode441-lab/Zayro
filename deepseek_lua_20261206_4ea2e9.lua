-- language: lua, target: Blox Fruits / Delta
-- Octavius v6 — direct coords, moves after accept, attacks, turns in, loops
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RS=game:GetService("ReplicatedStorage")
local Stats=game:GetService("Stats")
local VU
pcall(function() VU=game:GetService("VirtualUser") end)
local VIM=game:GetService("VirtualInputManager")

local function gui_parent()
    local ok,h=pcall(gethui); if ok and h then return h end
    local ok2,cg=pcall(function() return game:GetService("CoreGui") end)
    if ok2 and cg then local t=Instance.new("Folder"); local k=pcall(function() t.Parent=cg end); t:Destroy(); if k then return cg end end
    local pg=LP:FindFirstChild("PlayerGui")
    if not pg then local ok3,pg2=pcall(function() return LP:WaitForChild("PlayerGui",5) end); if ok3 then pg=pg2 end end
    return pg
end
local parent=gui_parent()
local boot=Instance.new("ScreenGui"); boot.Name="OctBoot"; boot.ResetOnSpawn=false; boot.DisplayOrder=999999
if parent then boot.Parent=parent end
local bl=Instance.new("TextLabel"); bl.Size=UDim2.new(0,300,0,60); bl.Position=UDim2.new(0.5,-150,0,20)
bl.BackgroundColor3=Color3.fromRGB(18,18,24); bl.TextColor3=Color3.fromRGB(220,230,255)
bl.Font=Enum.Font.GothamBold; bl.TextSize=13; bl.TextWrapped=true
bl.Text="Octavius v6\nجاري التحميل..."; bl.Parent=boot
Instance.new("UICorner",bl).CornerRadius=UDim.new(0,10)
if not parent then bl.Text="ERROR: no GUI parent" return end

local ok_main,err=pcall(function()

local SEA={[2753915549]=1,[85211729168715]=1,[4442272183]=2,[79091703265657]=2,[7449423635]=3,[100117331123089]=3}
local SEA_N=SEA[game.PlaceId]

local Rem=RS:FindFirstChild("Remotes")
local CommF=Rem and Rem:FindFirstChild("CommF_")
local Net=RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
local RA=Net and (Net:FindFirstChild("RE/RegisterAttack") or Net:FindFirstChild("RegisterAttack"))
local RH=Net and (Net:FindFirstChild("RE/RegisterHit") or Net:FindFirstChild("RegisterHit"))

-- Q = {level, mob, questKey, questIdx, npc_x, npc_y, npc_z}
local Q={
-- Sea 1
{0,"Bandit","BanditQuest1",1,1059,15,1550},
{10,"Monkey","JungleQuest",1,-1600,36,154},
{15,"Gorilla","JungleQuest",2,-1600,36,154},
{30,"Pirate","PiratePortQuest",1,-1166,30,3840},
{40,"Brute","PiratePortQuest",2,-1166,30,3840},
{60,"Desert Bandit","DesertQuest",1,896,12,4390},
{75,"Desert Officer","DesertQuest",2,896,12,4390},
{90,"Snow Bandit","SnowQuest",1,1380,87,-1290},
{100,"Snowman","SnowQuest",2,1380,87,-1290},
{120,"Chief Petty Officer","MarineQuest",1,-4510,22,2860},
{150,"Sky Bandit","SkyQuest",1,-4850,717,-1580},
{175,"Dark Master","SkyQuest",2,-4850,717,-1580},
{190,"Prisoner","PrisonQuest",1,5310,21,475},
{210,"Dangerous Prisoner","PrisonQuest",2,5310,21,475},
{220,"Ruthless Prisoner","PrisonQuest",3,5310,21,475},
{250,"Toga Warrior","ColosseumQuest",1,-1440,20,-2980},
{275,"Gladiator","ColosseumQuest",2,-1440,20,-2980},
{300,"Military Soldier","MagmaQuest",1,-5240,21,8500},
{325,"Military Spy","MagmaQuest",2,-5240,21,8500},
{375,"Fishman Warrior","FishmanQuest",1,61163,12,1820},
{400,"Fishman Commando","FishmanQuest",2,61163,12,1820},
{450,"God's Guard","Sky2Quest",1,-7860,5590,-1680},
{475,"Shanda","Sky2Quest",2,-7860,5590,-1680},
{525,"Royal Squad","Sky3Quest",1,-7840,5610,-2240},
{550,"Royal Soldier","Sky3Quest",2,-7840,5610,-2240},
{625,"Galley Pirate","FountainQuest",1,5150,100,4100},
{650,"Galley Captain","FountainQuest",2,5150,100,4100},
-- Sea 2
{700,"Raider","Area1Quest",1,-175,50,4080},
{725,"Mercenary","Area1Quest",2,-175,50,4080},
{775,"Swan Pirate","Area2Quest",1,525,30,1280},
{800,"Factory Staff","Area2Quest",2,525,30,1280},
{875,"Marine Lieutenant","MarineQuest2",1,-2440,73,-3210},
{900,"Marine Captain","MarineQuest2",2,-2440,73,-3210},
{950,"Zombie","GraveyardQuest",1,-5880,96,2240},
{975,"Vampire","GraveyardQuest",2,-5880,96,2240},
{1000,"Snow Trooper","SnowMountainQuest",1,740,70,-2860},
{1050,"Winter Warrior","SnowMountainQuest",2,740,70,-2860},
{1100,"Lab Subordinate","HotColdQuest",1,-5920,15,-2500},
{1125,"Horned Warrior","HotColdQuest",2,-5920,15,-2500},
{1175,"Magma Ninja","HotColdQuest",4,-5920,15,-2500},
{1200,"Lava Pirate","HotColdQuest",5,-5920,15,-2500},
{1250,"Ship Deckhand","CursedShipQuest1",1,923,125,32886},
{1275,"Ship Engineer","CursedShipQuest1",2,923,125,32886},
{1300,"Ship Steward","CursedShipQuest2",1,923,125,32853},
{1325,"Ship Officer","CursedShipQuest2",2,923,125,32853},
{1350,"Arctic Warrior","FrostQuest",1,-6509,89,-133},
{1375,"Snow Lurker","FrostQuest",2,-6509,89,-133},
{1425,"Sea Soldier","ForgottenQuest",1,-3055,240,-10145},
{1450,"Water Fighter","ForgottenQuest",2,-3055,240,-10145},
-- Sea 3
{1500,"Pirate Millionaire","PiratePortQuest",1,-290,22,5550},
{1525,"Pistol Billionaire","PiratePortQuest",2,-290,22,5550},
{1575,"Dragon Crew Warrior","HydraQuest",1,5650,980,-2820},
{1600,"Dragon Crew Archer","HydraQuest",2,5650,980,-2820},
{1625,"Hydra Enforcer","HydraQuest",3,5650,980,-2820},
{1650,"Venomous Assailant","HydraQuest",4,5650,980,-2820},
{1700,"Marine Commodore","GreatTreeQuest",1,2200,870,-6560},
{1725,"Marine Rear Admiral","GreatTreeQuest",2,2200,870,-6560},
{1775,"Fishman Raider","TurtleQuest",1,-1280,200,-14300},
{1800,"Fishman Captain","TurtleQuest",2,-1280,200,-14300},
{1825,"Forest Pirate","TurtleQuest",3,-1280,200,-14300},
{1850,"Mythological Pirate","TurtleQuest",4,-1280,200,-14300},
{1900,"Jungle Pirate","TurtleQuest2",1,-10980,330,-10050},
{1925,"Musketeer Pirate","TurtleQuest2",2,-10980,330,-10050},
{1975,"Reborn Skeleton","HauntedQuest1",1,-9520,140,6070},
{2000,"Living Zombie","HauntedQuest1",2,-9520,140,6070},
{2025,"Demonic Soul","HauntedQuest1",3,-9520,140,6070},
{2050,"Possessed Mummy","HauntedQuest1",4,-9520,140,6070},
{2075,"Peanut Scout","TreatsQuest",1,-1930,40,-10220},
{2100,"Peanut President","TreatsQuest",2,-1930,40,-10220},
{2125,"Ice Cream Chef","TreatsQuest",3,-1930,40,-10220},
{2150,"Ice Cream Commander","TreatsQuest",4,-1930,40,-10220},
{2200,"Cookie Crafter","TreatsQuest2",1,-1920,100,-10700},
{2225,"Cake Guard","TreatsQuest2",2,-1920,100,-10700},
{2250,"Baking Staff","TreatsQuest2",3,-1920,100,-10700},
{2275,"Head Baker","TreatsQuest2",4,-1920,100,-10700},
{2300,"Cocoa Warrior","TreatsQuest3",1,-1920,100,-10700},
{2325,"Chocolate Bar Battler","TreatsQuest3",2,-1920,100,-10700},
{2350,"Sweet Thief","TreatsQuest3",3,-1920,100,-10700},
{2375,"Candy Rebel","TreatsQuest3",4,-1920,100,-10700},
{2400,"Candy Pirate","TreatsQuest3",5,-1920,100,-10700},
{2425,"Snow Demon","TreatsQuest3",6,-1920,100,-10700},
{2450,"Isle Outlaw","TikiQuest1",1,-16500,60,-200},
{2475,"Island Boy","TikiQuest1",2,-16500,60,-200},
{2500,"Sun-kissed Warrior","TikiQuest1",3,-16500,60,-200},
{2525,"Isle Champion","TikiQuest2",1,-16500,60,-200},
{2550,"Serpent Hunter","TikiQuest2",2,-16500,60,-200},
{2575,"Skull Slayer","TikiQuest3",1,-16500,60,-200},
{2600,"Reef Bandit","SubmergedQuest",1,-11000,-200,-12000},
{2625,"Coral Pirate","SubmergedQuest",2,-11000,-200,-12000},
{2650,"Sea Chanter","SubmergedQuest",3,-11000,-200,-12000},
{2675,"Ocean Prophet","SubmergedQuest",4,-11000,-200,-12000},
{2700,"High Disciple","SubmergedQuest",5,-11000,-200,-12000},
{2725,"Grand Devotee","SubmergedQuest",6,-11000,-200,-12000},
}

local S={
    gen=0,running=false,
    cq=nil,target=nil,hover=nil,
    last_atk=0,last_skill=0,last_equip=0,last_buso=0,last_accept=0,
    enemy_fails=0,turnin_fails=0,
    fast=true,status="جاهز",mode="idle",
    selected=nil,cached_t=0,
}

-- Utilities
local function hrp() local c=LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c=LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function chr() return LP.Character end

local function lvl()
    local d=LP:FindFirstChild("Data")
    if d and d:FindFirstChild("Level") then local v=d.Level; if v:IsA("IntValue") or v:IsA("NumberValue") then return tonumber(v.Value) end end
    local ls=LP:FindFirstChild("leaderstats")
    if ls and ls:FindFirstChild("Level") then return tonumber(ls.Level.Value) end
    return LP:GetAttribute("Level")
end

local function title()
    local pg=LP:FindFirstChild("PlayerGui"); if not pg then return "" end
    local m=pg:FindFirstChild("Main"); if not m then return "" end
    local q=m:FindFirstChild("Quest"); if not q then return "" end
    local c=q:FindFirstChild("Container"); if not c then return "" end
    local qt=c:FindFirstChild("QuestTitle"); if not qt then return "" end
    local t=qt:FindFirstChild("Title"); if not t then return "" end
    return t.Text or ""
end

local function ping()
    local ok,p=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    return ok and p or 100
end

local function commute()
    if CommF and CommF.Parent then return CommF end
    local r=RS:FindFirstChild("Remotes"); if r then CommF=r:FindFirstChild("CommF_") end
    return CommF
end

local function net_refresh()
    if RA and RA.Parent and RH and RH.Parent then return true end
    local m=RS:FindFirstChild("Modules"); local n=m and m:FindFirstChild("Net")
    if n then
        RA=n:FindFirstChild("RE/RegisterAttack") or n:FindFirstChild("RegisterAttack")
        RH=n:FindFirstChild("RE/RegisterHit") or n:FindFirstChild("RegisterHit")
    end
    return RA and RH
end

local function norm(s)
    s=(s or ""):lower()
    s=s:gsub("%s*%[.*%]$",""):gsub("[%.,!?]+$","")
    s=s:gsub("ies$","y"):gsub("es$",""):gsub("s$","")
    return s
end

local function match_name(model,qmob)
    if not model or not qmob then return false end
    local mn,qn=norm(model),norm(qmob)
    if mn==qn then return true end
    if mn:find(qn,1,true) then return true end
    if qn:find(mn,1,true) then return true end
    return false
end

local function qsea(q) if q[1]<700 then return 1 elseif q[1]<1500 then return 2 else return 3 end end

local function pick_quest(lv)
    if not lv or not SEA_N then return nil end
    local best=nil; local bd=math.huge
    for _,q in ipairs(Q) do
        if qsea(q)==SEA_N then
            local d
            if lv>=q[1] and lv<=q[1]+24 then d=0
            elseif lv<q[1] then d=q[1]-lv
            else d=(lv-q[1]-24)*2 end
            if d<bd then bd=d; best=q end
        end
    end
    return best
end

local function mob_of(t)
    if not t or t=="" then return nil end
    local m=t:match("Defeat%s+%d+%s+([%a%s'%-]-)%s+%(")
        or t:match("Defeat%s+%d+%s+([%a%s'%-]+)$")
        or t:match("Kill%s+%d+%s+([%a%s'%-]-)%s+%(")
        or t:match("Kill%s+%d+%s+([%a%s'%-]+)$")
    if m then return (m:gsub("^%s+",""):gsub("%s+$","")) end
    return nil
end

local function is_boss(t) return t and (t:match("^Defeat 1%s") or t:match("^Kill 1%s")) end
local function is_return(t)
    if not t then return false end
    if t:find("Return to",1,true) then return true end
    if t:find("Talk to",1,true) then return true end
    if t:find("Go back",1,true) then return true end
    local c,n=t:match("%((%d+)/(%d+)%)")
    return c and n and tonumber(c)>=tonumber(n) and tonumber(n)>0
end

local function abandon()
    local c=commute(); if c then pcall(function() c:InvokeServer("AbandonQuest") end) end
end

local function accept(q)
    local c=commute(); if not c then return false end
    local now=tick()
    if now-S.last_accept<3 then return false end
    S.last_accept=now
    abandon(); task.wait(0.6)
    pcall(function() c:InvokeServer("StartQuest",q[3],q[4]) end)
    task.wait(1.0)
    local t=title()
    if t~="" and t:find("Defeat",1,true) then
        if is_boss(t) then abandon(); return "boss" end
        return true
    end
    pcall(function() c:InvokeServer("StartQuest",q[3]) end)
    task.wait(0.7)
    t=title()
    if t~="" and t:find("Defeat",1,true) then
        if is_boss(t) then abandon(); return "boss" end
        return true
    end
    return false
end

local function teleport_to(x,y,z)
    local r=hrp(); if not r then return end
    pcall(function() r.CFrame=CFrame.new(x,y,z) end)
end

local function find_mob(mob)
    local now=tick()
    if S.target and (now-S.cached_t)<0.4 then
        local t=S.target
        if t.model and t.model.Parent and t.hum and t.hum.Parent and t.hum.Health>0 then return t end
        S.target=nil
    end
    local r=hrp(); if not r then return nil end
    local mp=r.Position
    local ef=workspace:FindFirstChild("Enemies")
    if not ef then return nil end
    local best,bd=nil,8000
    for _,m in ipairs(ef:GetChildren()) do
        if match_name(m.Name,mob) then
            local h=m:FindFirstChildOfClass("Humanoid")
            local rr=m:FindFirstChild("HumanoidRootPart")
            local hd=m:FindFirstChild("Head")
            if h and h.Parent and h.Health>0 and rr and hd then
                local d=(rr.Position-mp).Magnitude
                if d<bd then bd=d; best={model=m,hum=h,root=rr,head=hd} end
            end
        end
    end
    S.target=best; S.cached_t=now
    return best
end

local function stop_hover()
    if S.hover then pcall(function() S.hover:Destroy() end); S.hover=nil end
end

local function start_hover(t)
    if not t or not t.head or not t.head.Parent then return end
    stop_hover()
    local r=hrp(); if not r then return end
    local bp=Instance.new("BodyPosition")
    bp.Name="OctHover"
    bp.MaxForce=Vector3.new(math.huge,math.huge,math.huge)
    bp.P=15000; bp.D=500
    bp.Position=t.head.Position+Vector3.new(0,2.5,0)
    bp.Parent=r
    S.hover=bp
end

local function upd_hover()
    if not S.hover or not S.target then return end
    local h=S.target.head
    if not h or not h.Parent then stop_hover() return end
    if S.hover.Position.Magnitude<2 then stop_hover() return end
    pcall(function() S.hover.Position=h.Position+Vector3.new(0,2.5,0) end)
end

local SK={fruit={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C,Enum.KeyCode.V,Enum.KeyCode.F},
    sword={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C},
    style={Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C},
    gun={Enum.KeyCode.Z},other={Enum.KeyCode.Z}}

local FRUITS={"dough","kitsune","leopard","dragon","venom","shadow","buddha","portal","rumble","light","dark","ice","magma","bomb","spike","flame","falcon","chop","spring","kilo","rocket","spin","blade","smoke","love","spider","sound","phoenix","rubber","barrier","revive","paw","gravity","quake","control","spirit","gas","tiger","yeti","bird","mammoth","pain","creation","earth","blizzard","diamond","eagle","mochi","ghost","string","snow","sand","door","human","fruit"}

local function cat(t)
    if not t or not t:IsA("Tool") then return nil end
    local n=t.Name:lower()
    for _,f in ipairs(FRUITS) do if n:find(f,1,true) then return "fruit" end end
    if n:find("sword") or n:find("blade") or n:find("katana") or n:find("saber") or n:find("axe") or n:find("spear") or n:find("hammer") or n:find("trident") or n:find("scythe") then return "sword" end
    if n:find("gun") or n:find("pistol") or n:find("rifle") or n:find("revolver") then return "gun" end
    if n:find("combat") or n:find("superhuman") or n:find("black") or n:find("step") or n:find("style") or n:find("shark") or n:find("electric") or n:find("death") or n:find("fishman") then return "style" end
    return nil
end

local function all_tools()
    local l,seen={},{}
    local c=chr()
    if c then for _,t in ipairs(c:GetChildren()) do if t:IsA("Tool") then local k=cat(t); if k then table.insert(l,{tool=t,name=t.Name,cat=k}); seen[t.Name]=true end end end end
    local bp=LP:FindFirstChild("Backpack")
    if bp then for _,t in ipairs(bp:GetChildren()) do if t:IsA("Tool") and not seen[t.Name] then local k=cat(t); if k then table.insert(l,{tool=t,name=t.Name,cat=k}); seen[t.Name]=true end end end end
    return l
end

local PRIO={godhuman=10,["sanguine art"]=9,superhuman=8,["death step"]=7,["sharkman karate"]=6,["electric claw"]=5,["dragon talon"]=4}

local function best_tool()
    local ts=all_tools(); local b,bp=nil,-1
    for _,x in ipairs(ts) do
        local p=PRIO[x.name:lower()] or (x.cat=="fruit" and 0.8 or (x.cat=="sword" and 0.6 or 0.5))
        if p>bp then b=x; bp=p end
    end
    return b
end

local function ensure_eq(tool)
    local c=chr(); if not c or not tool then return false end
    if tool.Parent==c then return true end
    local now=tick(); if now-S.last_equip<1.5 then return false end
    S.last_equip=now
    local h=hum(); if not h then return false end
    pcall(function() h:EquipTool(tool) end)
    local dl=tick()+0.6
    while tick()<dl do if tool.Parent==c then return true end task.wait(0.03) end
    return tool.Parent==c
end

local function buso()
    local now=tick(); if now-S.last_buso<25 then return end
    S.last_buso=now
    local c=chr(); if not c then return end
    if c:GetAttribute("HasBuso") or c:FindFirstChild("Buso") then return end
    local cm=commute(); if cm then pcall(function() cm:InvokeServer("Buso") end) end
end

local function anim_cancel()
    local h=hum(); if not h then return end
    local a=h:FindFirstChildOfClass("Animator")
    if a then for _,tr in ipairs(a:GetPlayingAnimationTracks()) do if tr.Priority==Enum.AnimationPriority.Action then pcall(function() tr:Stop() end) end end end
end

local function click()
    if not VU then return end
    pcall(function()
        local cam=workspace.CurrentCamera
        local vp=cam and cam.ViewportSize or Vector2.new(800,600)
        local c=Vector2.new(vp.X/2,vp.Y/2)
        VU:CaptureController(); VU:Button1Down(c); VU:Button1Up(c)
    end)
end

local function fire_skill()
    if not S.selected then return end
    local ks=SK[S.selected.cat] or SK.other
    for _,k in ipairs(ks) do
        if keypress and keyrelease then pcall(function() keypress(k); keyrelease(k) end)
        else pcall(function() VIM:SendKeyEvent(true,k,false,game) end); pcall(function() VIM:SendKeyEvent(false,k,false,game) end) end
    end
end

local function get_gap()
    if not S.fast then return 1.4 end
    local p=ping()
    if p>200 then return 0.22 end
    if p>120 then return 0.16 end
    return 0.12
end

-- Combat runs in own loop
local function combat_tick()
    if not S.running then return end
    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then return end
    local t=S.target
    if not t or not t.hum or not t.hum.Parent or t.hum.Health<=0 then return end
    if not t.root or not t.root.Parent then return end
    local r=hrp(); if not r then return end
    if (r.Position-t.root.Position).Magnitude>18 then return end
    if not ensure_eq(S.selected.tool) then return end
    local now=tick()
    if now-S.last_atk<get_gap() then return end
    S.last_atk=now
    buso(); anim_cancel()
    net_refresh()
    if RA and RA.Parent then pcall(function() RA:FireServer(0.02) end) end
    task.delay(0.02,function()
        if not S.running or S.target~=t then return end
        if not t.hum or not t.hum.Parent or t.hum.Health<=0 then return end
        if RH and RH.Parent then pcall(function() RH:FireServer(t.hum,{t.root}) end) end
        if S.selected and S.selected.tool and S.selected.tool.Parent==chr() and S.selected.tool.Enabled~=false then
            pcall(function() S.selected.tool:Activate() end)
            click()
        end
    end)
end

local function skills_tick()
    if not S.running then return end
    if not S.target or not S.target.hum or S.target.hum.Health<=0 then return end
    if game:GetService("UserInputService"):GetFocusedTextBox() then return end
    local now=tick()
    if now-S.last_skill<2.5 then return end
    S.last_skill=now
    fire_skill()
end

local function prompt_at(pos,rad)
    local ok,parts=pcall(function() return workspace:GetPartBoundsInRadius(pos,rad) end)
    if not ok or not parts then return nil end
    local seen={}
    for _,p in ipairs(parts) do
        local m=p.Parent
        local dep=0
        while m and dep<6 do
            if m:IsA("Model") and not seen[m] then
                seen[m]=true
                local pp=m:FindFirstChildWhichIsA("ProximityPrompt",true)
                if pp and m:FindFirstChildOfClass("Humanoid") then
                    local at=(pp.ActionText or ""):lower()
                    local ot=(pp.ObjectText or ""):lower()
                    if at:find("talk") or at:find("quest") or at:find("accept") or at:find("complete") or ot:find("talk") or ot:find("quest") then
                        return pp
                    end
                end
            end
            m=m.Parent; dep=dep+1
        end
    end
    return nil
end

local function click_complete()
    local pg=LP:FindFirstChild("PlayerGui"); if not pg then return false end
    for _,gui in ipairs(pg:GetChildren()) do
        if gui:IsA("ScreenGui") and gui.Enabled then
            for _,d in ipairs(gui:GetDescendants()) do
                if d:IsA("TextButton") and d.Visible then
                    local txt=((d.Text or "").." "..(d.Name or "")):lower()
                    if txt:find("complete") or txt:find("turn in") or txt:find("finish") then
                        if getconnections then
                            local ok,conns=pcall(function() return getconnections(d.MouseButton1Click) end)
                            if ok and conns then for _,c in ipairs(conns) do pcall(function() c.Function() end) end; return true end
                        end
                        local ap=d.AbsolutePosition; local as=d.AbsoluteSize
                        if ap and as and VU then
                            local cx,cy=ap.X+as.X/2,ap.Y+as.Y/2
                            pcall(function()
                                VU:CaptureController(); VU:Button1Down(Vector2.new(cx,cy)); task.wait(0.05); VU:Button1Up(Vector2.new(cx,cy))
                            end)
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

local function do_turnin(q)
    local r=hrp(); if not r then return false end
    local npc=Vector3.new(q[5],q[6],q[7])
    local d=(npc-r.Position).Magnitude
    if d>25 then
        teleport_to(q[5],q[6],q[7])
        S.mode="travel_turnin"
        task.wait(0.5)
        return "traveling"
    end
    local pp=prompt_at(r.Position,35)
    if pp then
        local hold=pp.HoldDuration or 0
        pcall(function() if fireproximityprompt then fireproximityprompt(pp) end end)
        pcall(function() pp:InputHoldBegin(); task.wait(hold+0.3); pp:InputHoldEnd() end)
    end
    task.wait(0.8)
    click_complete()
    task.wait(0.7)
    return title()==""
end

-- Main farm loop
local function farm_tick()
    if not S.running then return end
    if not SEA_N then S.status="PlaceId مجهول: "..tostring(game.PlaceId) return end
    local lv=lvl()
    if not lv then S.status="انتظار اللفل" return end
    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then
        S.selected=best_tool()
        if not S.selected then S.status="لا سلاح — فعّل سلاح أو فاكهة" return end
    end
    local t=title()

    if t=="" then
        S.cq=nil; S.target=nil; stop_hover()
        local q=pick_quest(lv)
        if not q then S.status="لا كويست للفل "..lv return end
        S.status="قبول: "..q[2]
        local ok=accept(q)
        if ok==true then
            S.cq=q; S.enemy_fails=0; S.turnin_fails=0
            teleport_to(q[5],q[6],q[7])
            S.mode="travel_accept"
            task.wait(0.5)
        elseif ok=="boss" then
            S.status="بوس — تجاهل"; task.wait(1)
        else
            S.status="فشل قبول — إعادة"; task.wait(4)
        end
        return
    end

    if is_boss(t) then
        abandon(); S.cq=nil; S.target=nil; stop_hover()
        S.status="بوس — تجاهل"; task.wait(1); return
    end

    if is_return(t) then
        S.target=nil; stop_hover()
        if not S.cq then S.cq=pick_quest(lv) end
        if not S.cq then task.wait(1); return end
        S.status="تسليم"
        local ok=do_turnin(S.cq)
        if ok==true then
            S.cq=nil; S.turnin_fails=0; S.status="تم التسليم"
        elseif ok=="traveling" then
            -- don't count
        else
            S.turnin_fails=S.turnin_fails+1
            if S.turnin_fails>4 then
                abandon(); S.cq=nil; S.turnin_fails=0
            end
        end
        task.wait(0.4)
        return
    end

    -- Combat
    if not S.cq then S.cq=pick_quest(lv); if not S.cq then return end end
    local q=S.cq
    local mob=mob_of(t) or q[2]
    if not S.target or not S.target.root or not S.target.root.Parent
       or not S.target.hum or not S.target.hum.Parent or S.target.hum.Health<=0 then
        S.target=nil; stop_hover()
        local target=find_mob(mob)
        if target then
            S.target=target; S.enemy_fails=0
            start_hover(target)
            S.mode="hunt:"..mob
            S.status="قتال: "..target.model.Name
        else
            S.enemy_fails=S.enemy_fails+1
            S.mode="search:"..mob
            S.status="بحث: "..mob.." ("..S.enemy_fails..")"
            local r=hrp()
            if r then
                local npc=Vector3.new(q[5],q[6],q[7])
                local d=(npc-r.Position).Magnitude
                if d>150 then teleport_to(q[5],q[6],q[7]) end
            end
            if S.enemy_fails>25 then
                abandon(); S.cq=nil; S.enemy_fails=0
                S.status="لا وحش — إعادة"; task.wait(3)
            end
        end
        return
    end
    if not S.hover then start_hover(S.target) end
    upd_hover()
end

-- UI
local scr=Instance.new("ScreenGui"); scr.Name="OctUI"; scr.ResetOnSpawn=false; scr.DisplayOrder=999998
if parent then scr.Parent=parent end
local frm=Instance.new("Frame"); frm.Size=UDim2.new(0,340,0,300); frm.Position=UDim2.new(0.5,-170,0.5,-150)
frm.BackgroundColor3=Color3.fromRGB(10,12,18); frm.BorderSizePixel=0; frm.Active=true; frm.Parent=scr
Instance.new("UICorner",frm).CornerRadius=UDim.new(0,12)
local stroke=Instance.new("UIStroke",frm); stroke.Color=Color3.fromRGB(60,140,220); stroke.Thickness=1.2

local hd=Instance.new("Frame"); hd.Size=UDim2.new(1,0,0,40); hd.BackgroundColor3=Color3.fromRGB(24,30,42); hd.BorderSizePixel=0; hd.Parent=frm
Instance.new("UICorner",hd).CornerRadius=UDim.new(0,12)
local tt=Instance.new("TextLabel"); tt.Size=UDim2.new(1,-50,1,0); tt.Position=UDim2.new(0,14,0,0); tt.BackgroundTransparency=1
tt.Text="⚓ Octavius v6"; tt.TextColor3=Color3.fromRGB(255,255,255); tt.Font=Enum.Font.GothamBold; tt.TextSize=14; tt.TextXAlignment=Enum.TextXAlignment.Left; tt.Parent=hd

local cxl=Instance.new("TextButton"); cxl.Size=UDim2.new(0,24,0,24); cxl.Position=UDim2.new(1,-30,0,8)
cxl.BackgroundColor3=Color3.fromRGB(40,40,50); cxl.Text="✕"; cxl.TextColor3=Color3.fromRGB(255,255,255); cxl.Font=Enum.Font.GothamBold; cxl.TextSize=12; cxl.BorderSizePixel=0; cxl.AutoButtonColor=false
Instance.new("UICorner",cxl).CornerRadius=UDim.new(0,6); cxl.Parent=hd

local function make_lbl(y,txt,col)
    local l=Instance.new("TextLabel"); l.Size=UDim2.new(1,-28,0,22); l.Position=UDim2.new(0,14,0,y)
    l.BackgroundTransparency=1; l.Text=txt; l.TextColor3=col or Color3.fromRGB(200,210,230)
    l.Font=Enum.Font.GothamMedium; l.TextSize=12; l.TextXAlignment=Enum.TextXAlignment.Right; l.Parent=frm
    return l
end
local l_lv=make_lbl(48,"المستوى: —",Color3.fromRGB(150,200,255))
local l_st=make_lbl(72,"الحالة: جاهز",Color3.fromRGB(180,230,180))
local l_md=make_lbl(96,"الوضع: idle",Color3.fromRGB(230,200,80))
local l_nt=make_lbl(120,"Net: —",Color3.fromRGB(230,180,150))

local fast_btn=Instance.new("TextButton"); fast_btn.Size=UDim2.new(1,-28,0,32); fast_btn.Position=UDim2.new(0,14,0,150)
fast_btn.BackgroundColor3=Color3.fromRGB(16,20,28); fast_btn.Text="Fast Attack: ON"; fast_btn.TextColor3=Color3.fromRGB(80,220,140)
fast_btn.Font=Enum.Font.GothamBold; fast_btn.TextSize=12; fast_btn.BorderSizePixel=0; fast_btn.AutoButtonColor=false
Instance.new("UICorner",fast_btn).CornerRadius=UDim.new(0,8); fast_btn.Parent=frm

local sel_btn=Instance.new("TextButton"); sel_btn.Size=UDim2.new(1,-28,0,32); sel_btn.Position=UDim2.new(0,14,0,192)
sel_btn.BackgroundColor3=Color3.fromRGB(16,20,28); sel_btn.Text="الأداة: auto"; sel_btn.TextColor3=Color3.fromRGB(200,210,230)
sel_btn.Font=Enum.Font.GothamBold; sel_btn.TextSize=11; sel_btn.BorderSizePixel=0; sel_btn.AutoButtonColor=false
Instance.new("UICorner",sel_btn).CornerRadius=UDim.new(0,8); sel_btn.Parent=frm

local start_btn=Instance.new("TextButton"); start_btn.Size=UDim2.new(1,-28,0,50); start_btn.Position=UDim2.new(0,14,1,-64)
start_btn.BackgroundColor3=Color3.fromRGB(45,120,220); start_btn.Text="ابـدأ"; start_btn.TextColor3=Color3.fromRGB(255,255,255)
start_btn.Font=Enum.Font.GothamBold; start_btn.TextSize=16; start_btn.BorderSizePixel=0; start_btn.AutoButtonColor=false
Instance.new("UICorner",start_btn).CornerRadius=UDim.new(0,10); start_btn.Parent=frm

local rsr=Instance.new("TextButton"); rsr.Size=UDim2.new(0,44,0,44); rsr.Position=UDim2.new(0,16,0.5,-22)
rsr.BackgroundColor3=Color3.fromRGB(45,120,220); rsr.Text="⊕"; rsr.TextColor3=Color3.fromRGB(255,255,255)
rsr.Font=Enum.Font.GothamBold; rsr.TextSize=22; rsr.BorderSizePixel=0; rsr.Visible=false
Instance.new("UICorner",rsr).CornerRadius=UDim.new(1,0); rsr.Parent=scr

-- Drag
local dragging,drs,dps=false,nil,nil
hd.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        dragging=true; drs=i.Position; dps=frm.Position
    end
end)
game:GetService("UserInputService").InputChanged:Connect(function(i)
    if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
        local d=i.Position-drs
        frm.Position=UDim2.new(dps.X.Scale,dps.X.Offset+d.X,dps.Y.Scale,dps.Y.Offset+d.Y)
    end
end)
game:GetService("UserInputService").InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=false end
end)

cxl.MouseButton1Click:Connect(function() frm.Visible=false; rsr.Visible=true end)
rsr.MouseButton1Click:Connect(function() frm.Visible=true; rsr.Visible=false end)

fast_btn.MouseButton1Click:Connect(function()
    S.fast=not S.fast
    fast_btn.Text="Fast Attack: "..(S.fast and "ON" or "OFF")
    fast_btn.TextColor3=S.fast and Color3.fromRGB(80,220,140) or Color3.fromRGB(220,80,80)
end)

sel_btn.MouseButton1Click:Connect(function()
    local ts=all_tools()
    if #ts==0 then return end
    local cur=1
    for i,x in ipairs(ts) do if S.selected and S.selected.name==x.name then cur=i break end end
    cur=cur+1
    if cur>#ts then cur=1 end
    S.selected=ts[cur]
    sel_btn.Text="الأداة: "..S.selected.name
end)

local function do_start()
    S.gen=S.gen+1
    local g=S.gen
    S.running=true
    S.last_atk=0; S.last_buso=0; S.last_equip=0; S.last_accept=0
    S.enemy_fails=0; S.turnin_fails=0
    S.target=nil; S.cq=nil; S.mode="starting"; S.status="شغال"
    if not S.selected or not S.selected.tool or not S.selected.tool.Parent then
        S.selected=best_tool()
    end
    net_refresh()
    start_btn.Text="إيـقـاف"; start_btn.BackgroundColor3=Color3.fromRGB(200,60,60)
    l_nt.Text="Net: "..(RA and RH and "OK" or "FALLBACK")
    task.spawn(function()
        while S.running and S.gen==g do
            local ok,er=pcall(farm_tick); if not ok then warn("[Oct] farm:",er) end
            task.wait(0.4)
        end
    end)
    task.spawn(function()
        while S.running and S.gen==g do
            local ok=pcall(combat_tick); task.wait(0.05)
        end
    end)
    task.spawn(function()
        while S.running and S.gen==g do
            pcall(skills_tick); task.wait(0.4)
        end
    end)
    task.spawn(function()
        while S.running and S.gen==g do
            if S.target and not S.hover then pcall(function() start_hover(S.target) end) end
            task.wait(0.2)
        end
    end)
    task.spawn(function()
        while S.running and S.gen==g do
            if not (RA and RH) then net_refresh() end
            task.wait(8)
        end
    end)
end

local function do_stop()
    S.gen=S.gen+1; S.running=false
    stop_hover()
    S.target=nil; S.cq=nil
    S.status="متوقف"; S.mode="idle"
    start_btn.Text="ابـدأ"; start_btn.BackgroundColor3=Color3.fromRGB(45,120,220)
end

start_btn.MouseButton1Click:Connect(function()
    if S.running then do_stop() else do_start() end
end)

-- UI updater
task.spawn(function()
    while scr and scr.Parent do
        task.wait(0.4)
        local lv=lvl()
        l_lv.Text="المستوى: "..(lv and tostring(lv) or "—")
        l_st.Text="الحالة: "..S.status
        l_md.Text="الوضع: "..S.mode
        if RA and RH then
            l_nt.Text="Net: OK"; l_nt.TextColor3=Color3.fromRGB(80,220,140)
        else
            l_nt.Text="Net: FALLBACK"; l_nt.TextColor3=Color3.fromRGB(230,200,80)
        end
    end
end)

LP.CharacterAdded:Connect(function()
    task.wait(1)
    S.target=nil; stop_hover(); S.last_buso=0
end)

pcall(function()
    if getconnections then
        for _,c in ipairs(getconnections(LP.Idled)) do pcall(function() c:Disable() end) end
    end
end)

if boot then pcall(function() boot:Destroy() end) end

end)

if not ok_main then
    bl.Text="ERROR:\n"..tostring(err)
    bl.TextColor3=Color3.fromRGB(255,100,100)
end