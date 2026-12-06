--[[
    Freedom | Adopt Me hub
    Executeur : Xeno (fonctionne aussi sur Solara, Velocity, Wave)

    Pourquoi ce script est construit comme ca :

    Adopt Me ne paie pas sur un RemoteEvent qu'on pourrait appeler a distance.
    Les besoins apparaissent dans l'interface et se valident en interagissant
    avec un objet du monde (douche, lit, gamelle, piano) ou en restant dans un
    batiment (ecole, hopital, salon, pizzeria, plage, camping). Le serveur
    verifie la distance : il faut etre sur place.

    Le farm ne devine donc aucun remote. Il fait le geste d'un joueur, en plus
    vite : teleportation sur le bon objet, puis declenchement de l'interaction
    reelle (ProximityPrompt / ClickDetector).

    Les objets sont trouves par mot-cle, pas par adresse : si le jeu renomme
    un meuble, la recherche continue de le trouver.
]]

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local UIS         = game:GetService("UserInputService")
local WS          = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")

local LP = Players.LocalPlayer

-- Invite du serveur. Le meme lien est sur le panneau : il est copie et ouvert
-- en un clic, donc personne ne tape une URL a la main.
local DISCORD = "https://discord.gg/6AdUn2cvvq"

local function openDiscord()
    if type(setclipboard) == "function" then
        pcall(setclipboard, DISCORD)
    end
    local hs = game:GetService("GuiService")
    pcall(function() hs:OpenBrowserWindow(DISCORD) end)
end

-- ------------------------------------------------------------------
-- ETAT
-- ------------------------------------------------------------------
local st = {
    farm      = false,
    autoMoney = false,
    antiAfk   = true,
    esp       = false,
    noClip    = false,
    fly       = false,
    flySpeed  = 60,
    walkSpeed = 16,
    reached   = 0,
    last      = "-",
}

local ROUTE = {
    { label = "Shower",   words = { "shower", "bathtub" },                      stay = false },
    { label = "Bed",      words = { "pet bed", "petbed", "crib", "bed" },       stay = false },
    { label = "Food",     words = { "food bowl", "foodbowl", "feeder" },        stay = false },
    { label = "Water",    words = { "water bowl", "waterbowl", "fountain" },    stay = false },
    { label = "Potty",    words = { "litter box", "litterbox", "toilet", "hydrant" }, stay = false },
    { label = "Piano",    words = { "piano" },                                  stay = false },
    { label = "Playground", words = { "playground" },                           stay = true, hold = 20 },
    { label = "School",   words = { "school" },                                 stay = true, hold = 25 },
    { label = "Hospital", words = { "hospital" },                               stay = true, hold = 25 },
    { label = "Salon",    words = { "salon" },                                  stay = true, hold = 25 },
    { label = "Pizza",    words = { "pizza" },                                  stay = true, hold = 25 },
    { label = "Beach",    words = { "beach" },                                  stay = true, hold = 25 },
    { label = "Camp",     words = { "camp" },                                   stay = true, hold = 20 },
}

local routeIndex = 1

-- ------------------------------------------------------------------
-- PERSONNAGE
-- ------------------------------------------------------------------
local function char()
    local c = LP.Character
    if not c then return nil end
    local hrp = c:FindFirstChild("HumanoidRootPart")
    local hum = c:FindFirstChildOfClass("Humanoid")
    if hrp and hum and hum.Health > 0 then return c, hrp, hum end
    return nil
end

local function here()
    local _, hrp = char()
    return hrp and hrp.Position or Vector3.zero
end

local function tp(pos)
    local _, hrp = char()
    if not hrp then return false end
    hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3.5, 0))
    return true
end

-- ------------------------------------------------------------------
-- RECHERCHE DANS LE MONDE
-- ------------------------------------------------------------------
-- Un scan complet coute cher (maisons, vehicules, pets). On le met en cache
-- 15 secondes : les meubles d'une maison changent quand le joueur edite.
local cache = {}

local function matches(inst, words)
    local n = inst.Name:lower()
    for _, w in ipairs(words) do
        if n:find(w, 1, true) then return true end
    end
    return false
end

local function worldPos(inst)
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then
        local ok, cf = pcall(function() return inst:GetBoundingBox() end)
        if ok and cf then return cf.Position end
        local pp = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
        if pp then return pp.Position end
    end
    return nil
end

local function scan(words)
    local key = table.concat(words, "|")
    local hit = cache[key]
    if hit and (os.clock() - hit.t) < 15 then return hit.list end

    local found = {}
    local seen  = 0
    local root  = here()

    local function walk(node, depth)
        if depth > 8 or seen > 24000 then return end
        for _, d in ipairs(node:GetChildren()) do
            seen = seen + 1
            -- on ne descend pas dans les personnages : ils bougent et portent
            -- des noms qui n'ont rien a voir avec le decor
            if not Players:GetPlayerFromCharacter(d) and not d:IsA("Player") then
                if matches(d, words) then
                    local p = worldPos(d)
                    if p then
                        found[#found + 1] = { inst = d, pos = p, dist = (p - root).Magnitude }
                    end
                end
                if d:IsA("Model") or d:IsA("Folder") then
                    walk(d, depth + 1)
                end
            end
        end
    end
    walk(WS, 1)

    table.sort(found, function(a, b) return a.dist < b.dist end)
    cache[key] = { t = os.clock(), list = found }
    return found
end

local function nearest(words)
    local list = scan(words)
    local root = here()
    local best, bestD = nil, math.huge
    for _, e in ipairs(list) do
        if e.inst.Parent then
            local d = (e.pos - root).Magnitude
            if d < bestD then best, bestD = e, d end
        end
    end
    return best
end

-- ------------------------------------------------------------------
-- INTERACTION
-- ------------------------------------------------------------------
local function interact(inst)
    local p = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    if p then
        pcall(function()
            p.MaxActivationDistance = 1e6
            p.HoldDuration = 0
            p.RequiresLineOfSight = false
        end)
        if type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, p)
            return "prompt"
        end
    end
    local cd = inst:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function() cd.MaxActivationDistance = 1e6 end)
        if type(fireclickdetector) == "function" then
            pcall(fireclickdetector, cd)
            return "click"
        end
    end
    return nil
end

-- ------------------------------------------------------------------
-- UNE STATION DE LA ROUTE
-- ------------------------------------------------------------------
local function waitStation(sec)
    local t = 0
    while t < sec do
        task.wait(0.2)
        t = t + 0.2
    end
end

local function stepRoute()
    local entry = ROUTE[routeIndex]
    if not entry then routeIndex = 1; return end

    local hit = nearest(entry.words)
    if not hit then
        routeIndex = routeIndex + 1
        if routeIndex > #ROUTE then routeIndex = 1 end
        return
    end

    tp(hit.pos)
    task.wait(0.35)

    if entry.stay then
        -- besoin de lieu : le jeu valide par presence, on reste dans la zone
        st.last = entry.label .. " (zone)"
        waitStation(entry.hold or 25)
    else
        local root = here()
        local fired = 0
        for _, e in ipairs(scan(entry.words)) do
            if e.inst.Parent and (e.pos - root).Magnitude < 14 then
                if interact(e.inst) then fired = fired + 1 end
            end
        end
        st.last = entry.label .. (fired > 0 and (" x" .. fired) or " (aucun prompt)")
        waitStation(st.farmSpeed)
    end

    st.reached = st.reached + 1
    routeIndex = routeIndex + 1
    if routeIndex > #ROUTE then routeIndex = 1 end
end

-- ------------------------------------------------------------------
-- SACS D'ARGENT
-- ------------------------------------------------------------------
local MONEY = { "money", "cash", "coin", "bucks" }

local function collectMoney()
    local root = here()
    local got = 0
    for _, e in ipairs(scan(MONEY)) do
        if e.inst.Parent and (e.pos - root).Magnitude < 400 then
            tp(e.pos)
            task.wait(0.12)
            if interact(e.inst) then got = got + 1 end
        end
    end
    return got
end

-- ------------------------------------------------------------------
-- BOUCLES
-- ------------------------------------------------------------------
task.spawn(function()
    while true do
        task.wait(0.25)
        if st.farm and char() then pcall(stepRoute) end
    end
end)

task.spawn(function()
    while true do
        task.wait(1.0)
        if st.autoMoney and char() then pcall(collectMoney) end
    end
end)

-- Anti-AFK : le jeu kick au bout de 20 min sans activite.
LP.Idled:Connect(function()
    if not st.antiAfk then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(1, 1))
    end)
end)

-- Noclip
RunService.Stepped:Connect(function()
    if not st.noClip then return end
    local c = LP.Character
    if not c then return end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("BasePart") and d.CanCollide then d.CanCollide = false end
    end
end)

-- Vitesse verrouillee
RunService.Heartbeat:Connect(function()
    if not st.walkSpeed or st.walkSpeed <= 0 then return end
    local _, _, hum = char()
    if hum and hum.WalkSpeed ~= st.walkSpeed then hum.WalkSpeed = st.walkSpeed end
end)

-- Fly
local flyConn, bvMove, bvLift

local function stopFly()
    st.fly = false
    if flyConn then flyConn:Disconnect(); flyConn = nil end
    if bvMove then bvMove:Destroy(); bvMove = nil end
    if bvLift then bvLift:Destroy(); bvLift = nil end
end

local function startFly()
    local _, hrp = char()
    if not hrp then return end
    stopFly()
    st.fly = true

    bvMove = Instance.new("BodyVelocity")
    bvMove.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bvMove.Velocity = Vector3.zero
    bvMove.Parent = hrp

    bvLift = Instance.new("BodyVelocity")
    bvLift.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bvLift.Velocity = Vector3.zero
    bvLift.Parent = hrp

    flyConn = RunService.RenderStepped:Connect(function()
        local cam = WS.CurrentCamera
        if not cam or not bvMove then return end
        local dir = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.yAxis end
        if dir.Magnitude > 0 then dir = dir.Unit * st.flySpeed end
        bvMove.Velocity = dir
        bvLift.Velocity = Vector3.zero
    end)
end

-- ESP joueurs
local espMade = {}

local function clearEsp()
    for _, h in pairs(espMade) do
        if h and h.Parent then h:Destroy() end
    end
    espMade = {}
end

local function espPlayer(plr)
    if plr == LP then return end
    local c = plr.Character
    if not c then return end
    if espMade[plr] and espMade[plr].Parent then return end
    local h = Instance.new("Highlight")
    h.Adornee = c
    h.FillColor = Color3.fromRGB(90, 200, 255)
    h.OutlineColor = Color3.fromRGB(255, 255, 255)
    h.FillTransparency = 0.65
    h.OutlineTransparency = 0
    h.Parent = c
    espMade[plr] = h
end

task.spawn(function()
    while true do
        task.wait(1.0)
        if st.esp then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then pcall(espPlayer, p) end
            end
        elseif next(espMade) then
            clearEsp()
        end
    end
end)

-- ------------------------------------------------------------------
-- INTERFACE
-- ------------------------------------------------------------------
-- Declare avant l'interface : le bouton Discord de la barre de titre ecrit dedans.
local status

local gui = Instance.new("ScreenGui")
gui.Name = "freedom_adoptme"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = (type(gethui) == "function" and gethui()) or LP:WaitForChild("PlayerGui")

local win = Instance.new("Frame")
win.Size = UDim2.fromOffset(300, 440)
win.Position = UDim2.fromOffset(60, 120)
win.BackgroundColor3 = Color3.fromRGB(18, 19, 23)
win.BorderSizePixel = 0
win.Active = true
win.Draggable = true
win.Parent = gui
local wc = Instance.new("UICorner"); wc.CornerRadius = UDim.new(0, 10); wc.Parent = win
local ws = Instance.new("UIStroke"); ws.Color = Color3.fromRGB(48, 52, 62); ws.Parent = win

local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 34)
bar.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
bar.BorderSizePixel = 0
bar.Parent = win
local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 10); bc.Parent = bar

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(12, 0)
title.Size = UDim2.new(1, -104, 1, 0)
title.Font = Enum.Font.GothamBold
title.Text = "Freedom  |  Adopt Me"
title.TextColor3 = Color3.fromRGB(235, 238, 244)
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = bar

-- Bouton Discord dans la barre de titre : toujours visible, meme replie.
local discordBtn = Instance.new("TextButton")
discordBtn.AnchorPoint = Vector2.new(1, 0.5)
discordBtn.Position = UDim2.new(1, -8, 0.5, 0)
discordBtn.Size = UDim2.fromOffset(84, 22)
discordBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
discordBtn.BorderSizePixel = 0
discordBtn.Font = Enum.Font.GothamBold
discordBtn.Text = "Discord"
discordBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
discordBtn.TextSize = 12
discordBtn.Parent = bar
local dbc = Instance.new("UICorner"); dbc.CornerRadius = UDim.new(0, 6); dbc.Parent = discordBtn
discordBtn.MouseButton1Click:Connect(function()
    openDiscord()
    status.Text = "Discord copie et ouvert"
end)

local body = Instance.new("ScrollingFrame")
body.Position = UDim2.fromOffset(0, 34)
body.Size = UDim2.new(1, 0, 1, -66)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 3
body.ScrollBarImageColor3 = Color3.fromRGB(70, 74, 86)
body.CanvasSize = UDim2.new(0, 0, 0, 0)
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.Parent = win
local ll = Instance.new("UIListLayout")
ll.Padding = UDim.new(0, 6)
ll.SortOrder = Enum.SortOrder.LayoutOrder
ll.Parent = body
local up = Instance.new("UIPadding")
up.PaddingTop = UDim.new(0, 8)
up.PaddingLeft = UDim.new(0, 10)
up.PaddingRight = UDim.new(0, 10)
up.Parent = body

status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.new(0, 0, 1, -30)
status.Size = UDim2.new(1, 0, 0, 26)
status.Font = Enum.Font.Code
status.Text = "pret"
status.TextColor3 = Color3.fromRGB(130, 136, 150)
status.TextSize = 12
status.Parent = win

local function section(text)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = UDim2.new(1, 0, 0, 18)
    l.Font = Enum.Font.GothamBold
    l.Text = string.upper(text)
    l.TextColor3 = Color3.fromRGB(96, 102, 116)
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = body
    return l
end

local function row(text, get, set)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 32)
    f.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
    f.BorderSizePixel = 0
    f.Parent = body
    local fcc = Instance.new("UICorner"); fcc.CornerRadius = UDim.new(0, 7); fcc.Parent = f

    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.Size = UDim2.new(1, -80, 1, 0)
    lbl.Font = Enum.Font.Gotham
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(210, 214, 224)
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = f

    local btn = Instance.new("TextButton")
    btn.AnchorPoint = Vector2.new(1, 0.5)
    btn.Position = UDim2.new(1, -8, 0.5, 0)
    btn.Size = UDim2.fromOffset(56, 22)
    btn.BackgroundColor3 = get() and Color3.fromRGB(70, 160, 110) or Color3.fromRGB(42, 45, 54)
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.Text = get() and "ON" or "OFF"
    btn.TextColor3 = Color3.fromRGB(235, 238, 244)
    btn.TextSize = 11
    btn.Parent = f
    local bcc = Instance.new("UICorner"); bcc.CornerRadius = UDim.new(0, 6); bcc.Parent = btn

    btn.MouseButton1Click:Connect(function()
        local v = not get()
        set(v)
        btn.BackgroundColor3 = v and Color3.fromRGB(70, 160, 110) or Color3.fromRGB(42, 45, 54)
        btn.Text = v and "ON" or "OFF"
    end)
end

local function slider(text, min, max, get, set)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 46)
    f.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
    f.BorderSizePixel = 0
    f.Parent = body
    local fcc = Instance.new("UICorner"); fcc.CornerRadius = UDim.new(0, 7); fcc.Parent = f

    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.fromOffset(10, 4)
    lbl.Size = UDim2.new(1, -20, 0, 16)
    lbl.Font = Enum.Font.Gotham
    lbl.Text = text .. "  " .. tostring(get())
    lbl.TextColor3 = Color3.fromRGB(210, 214, 224)
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = f

    local barBg = Instance.new("Frame")
    barBg.Position = UDim2.fromOffset(10, 28)
    barBg.Size = UDim2.new(1, -20, 0, 6)
    barBg.BackgroundColor3 = Color3.fromRGB(42, 45, 54)
    barBg.BorderSizePixel = 0
    barBg.Parent = f
    local bgc = Instance.new("UICorner"); bgc.CornerRadius = UDim.new(1, 0); bgc.Parent = barBg

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(math.clamp((get() - min) / (max - min), 0, 1), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(90, 150, 240)
    fill.BorderSizePixel = 0
    fill.Parent = barBg
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 0, 14)
    hit.Position = UDim2.new(0, 0, 0.5, -7)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Parent = barBg

    local dragging = false
    hit.MouseButton1Down:Connect(function() dragging = true end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    UIS.InputChanged:Connect(function(i)
        if not dragging or i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        local abs = barBg.AbsolutePosition.X
        local w   = math.max(barBg.AbsoluteSize.X, 1)
        local t   = math.clamp((i.Position.X - abs) / w, 0, 1)
        local v   = math.floor(min + t * (max - min) + 0.5)
        set(v)
        fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
        lbl.Text = text .. "  " .. tostring(v)
    end)
end

local function button(text, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 30)
    b.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
    b.BorderSizePixel = 0
    b.Font = Enum.Font.Gotham
    b.Text = text
    b.TextColor3 = Color3.fromRGB(215, 219, 228)
    b.TextSize = 12
    b.Parent = body
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = b
    b.MouseButton1Click:Connect(function() pcall(fn) end)
end

section("farm")
row("Auto tasks",      function() return st.farm end,      function(v) st.farm = v end)
slider("Temps station", 2, 12, function() return st.farmSpeed or 4 end, function(v) st.farmSpeed = v end)
row("Auto money bags", function() return st.autoMoney end, function(v) st.autoMoney = v end)
row("Anti AFK",        function() return st.antiAfk end,   function(v) st.antiAfk = v end)

section("personnage")
slider("WalkSpeed", 16, 120, function() return st.walkSpeed end, function(v) st.walkSpeed = v end)
row("Noclip", function() return st.noClip end, function(v) st.noClip = v end)
row("Fly",    function() return st.fly end,    function(v) if v then startFly() else stopFly() end end)
slider("Fly speed", 20, 200, function() return st.flySpeed end, function(v) st.flySpeed = v end)

section("visuel")
row("Player ESP", function() return st.esp end, function(v) st.esp = v end)

section("teleports")
local DEST = {
    { "Nursery",    { "nursery" } },
    { "School",     { "school" } },
    { "Hospital",   { "hospital" } },
    { "Salon",      { "salon" } },
    { "Pizza",      { "pizza" } },
    { "Beach",      { "beach" } },
    { "Camp",       { "camp" } },
    { "Playground", { "playground" } },
    { "Trading",    { "trading" } },
    { "Ma maison",  { "house", "home" } },
}
for _, d in ipairs(DEST) do
    button("TP " .. d[1], function()
        local hit = nearest(d[2])
        if hit then tp(hit.pos); st.last = "tp " .. d[1] else st.last = d[1] .. " introuvable" end
    end)
end

section("liens")
button("Serveur Discord  —  discord.gg/6AdUn2cvvq", function()
    openDiscord()
    st.last = "discord ouvert"
    status.Text = "Discord copie et ouvert"
end)
button("Copier le lien Discord", function()
    if type(setclipboard) == "function" then
        pcall(setclipboard, DISCORD)
        status.Text = "lien copie : " .. DISCORD
    else
        status.Text = DISCORD
    end
end)

UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.RightShift then
        win.Visible = not win.Visible
    end
end)

st.farmSpeed = st.farmSpeed or 4

task.spawn(function()
    while true do
        task.wait(0.5)
        local _, _, hum = char()
        status.Text = string.format("%s | %s | %d | hp %d",
            st.farm and "farm ON" or "farm off",
            st.last, st.reached,
            hum and math.floor(hum.Health) or 0)
    end
end)

print("[Freedom] Adopt Me hub charge - RightShift pour le panneau")
