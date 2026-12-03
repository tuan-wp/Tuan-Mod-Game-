--[[
    Zaka Guide Ball v1  |  qua cau bay theo huong Guiding Light + nhin xuyen tuong
    ------------------------------------------------------------------------
    - Tu tim Guiding Light trong map (ten + mau xanh + hieu ung sang)
    - Qua cau neon bay truoc mat theo huong do, thay xuyen qua tuong
      (Highlight DepthMode = AlwaysOnTop + BillboardGui AlwaysOnTop)
    - HOVER : cau bay truoc mat ~14 studs, luon chi huong guiding light
    - FLY   : cau bay thang toi guiding light roi quay lai (kieu dom dom)
    ------------------------------------------------------------------------
    Phim:
      Z          : bat / tat ca qua cau
      X          : bat / tat nhin xuyen tuong
      V          : doi mode HOVER <-> FLY
      RightShift : an / hien panel
    Lenh phu:
      _G.zakaGuideTarget = workspace.TenPart   -- ep bam 1 vat the
      _G.zakaDump()                             -- in danh sach ung vien
]]

pcall(function()
    if _G.zakaBallCleanup then _G.zakaBallCleanup() end
end)

local Players   = game:GetService("Players")
local RunService= game:GetService("RunService")
local UIS       = game:GetService("UserInputService")
local WS        = game:GetService("Workspace")

local LP  = Players.LocalPlayer
local cam = WS.CurrentCamera

local CFG = {
    on        = true,
    through   = true,
    mode      = "HOVER",     -- HOVER | FLY
    dist      = 14,          -- cau bay truoc mat bao xa
    height    = 3.2,         -- do cao so voi nhan vat
    bob       = 0.5,         -- nhap nho len xuong
    smooth    = 9,           -- do muot khi bam huong
    flySpeed  = 65,          -- toc do khi o mode FLY
    scanEvery = 1.2,         -- giay / lan quet lai guiding light
    maxDist   = 2500,
    minDist   = 16,          -- gan hon so nay = rac (skybox, vat dinh camera)
    minScore  = 34,          -- diem toi thieu de coi la guiding light that
    fallbackScore = 16,      -- khong co gi dat thi lay tam ung vien manh nhat
    pickIndex = nil,         -- bam C de chon tay ung vien 1,2,3...
    color     = Color3.fromRGB(80, 255, 160),
}

local orbs        = {}
local gui         = nil
local statusLbl   = nil
local modeLbl     = nil
local pickLbl     = nil
local cyclePick   = function() end
local wallLbl     = nil
local onLbl       = nil
local guide       = nil
local guidePos    = nil
local guideScore  = 0
local bestAge     = 0
local lastFound   = {}
local flyPos      = nil
local conns       = {}

--==================== TU KHOA DOAN TEN ====================
local GOOD = {
    "guiding","guidelight","guide_light","guidelite","lightguide","guidelamp","guidance",
    "guide","beacon","waypoint","objective","portal","funnel","wisp","hint","glow",
}
local SOFT = {
    "light","lamp","orb","sphere","gate","marker","target","effect","sparkle",
}
local BAD = {
    "sky","skybox","atmosphere","cloud","terrain","water","baseplate","camera","lighting",
    "spawn","smoke","fire","sound","gui","text","prompt","seat","wheel","cart","track",
    "sign","decal","billboard","zakaguide","template","collider","invisible","barrier",
    "boundary","doorway","door","wall","debris","ice","rock","snow",
}

local function hasAny(n, list)
    for i = 1, #list do
        if string.find(n, list[i], 1, true) then return true end
    end
    return false
end

--==================== HELPER ====================
local function posOf(obj)
    if not obj or not obj.Parent then return nil end
    local ok, res = pcall(function()
        if obj:IsA("BasePart") then
            return obj.Position
        elseif obj:IsA("Attachment") then
            return obj.WorldPosition
        elseif obj:IsA("Model") then
            return obj:GetPivot().Position
        end
        local par = obj.Parent
        if par and par:IsA("BasePart") then return par.Position end
        return nil
    end)
    if ok then return res end
    return nil
end

local function nameScore(name)
    local n = string.lower(name)
    if hasAny(n, BAD) then return -9999 end
    if hasAny(n, GOOD) then return 45 end
    if hasAny(n, SOFT) then return 16 end
    return 0
end

local function fxScore(part)
    local s = 0
    local ok, kids = pcall(function() return part:GetChildren() end)
    if not ok then return 0 end
    for i = 1, #kids do
        local c = kids[i]
        if c:IsA("ParticleEmitter") then s = s + 18
        elseif c:IsA("Beam") then s = s + 18
        elseif c:IsA("PointLight") then s = s + 16
        elseif c:IsA("SpotLight") then s = s + 10
        elseif c:IsA("Highlight") then s = s + 14
        elseif c:IsA("BillboardGui") then s = s - 25
        end
    end
    return math.min(s, 50)
end

local function colorScore(part)
    local ok, c = pcall(function() return part.Color end)
    if not ok or not c then return 0 end
    local h, sat, v = Color3.toHSV(c)
    local d = math.abs(h - 0.33)
    if d < 0.07 and sat > 0.25 then return 30 end
    if d < 0.16 and sat > 0.2 then return 14 end
    if v > 0.88 and sat < 0.18 then return 10 end
    return 0
end

local function frontBonus(candPos, origin, look)
    if not candPos then return 0 end
    local to = candPos - origin
    to = Vector3.new(to.X, 0, to.Z)
    if to.Magnitude < 1 then return 0 end
    local fwd = Vector3.new(look.X, 0, look.Z)
    if fwd.Magnitude < 1e-3 then return 0 end
    local dot = to.Unit:Dot(fwd.Unit)
    if dot > 0.75 then return 30 elseif dot > 0.2 then return 16 end
    if dot < -0.35 then return -60 end
    return -8
end

-- loc cung: bo qua vat o tren troi / camera / vat khong lo
local function isJunk(inst)
    local ok, full = pcall(function() return inst:GetFullName() end)
    if ok and full then
        local f = string.lower(full)
        if string.find(f, "skybox", 1, true) then return true end
        if string.find(f, "workspace.camera", 1, true) then return true end
        if string.find(f, "workspace.terrain", 1, true) then return true end
    end
    return false
end

local function scoreCandidate(inst, origin, look)
    local p = posOf(inst)
    if not p then return nil, -1e9 end
    local dist = (p - origin).Magnitude
    if dist < CFG.minDist or dist > CFG.maxDist then return nil, -1e9 end
    if isJunk(inst) then return nil, -1e9 end

    local ns = nameScore(inst.Name)
    if ns <= -9000 then return nil, -1e9 end

    local s, fx, col = ns, 0, 0

    if inst:IsA("BasePart") then
        local sz = inst.Size
        local maxSide = math.max(sz.X, sz.Y, sz.Z)
        local minSide = math.min(sz.X, sz.Y, sz.Z)
        if maxSide > 300 then return nil, -1e9 end     -- vat khong lo = troi / tuong / nen
        fx  = fxScore(inst)
        col = colorScore(inst)
        if inst.Transparency > 0.97 and fx == 0 then return nil, -1e9 end
        s = s + fx + col
        if maxSide > 120 and minSide < 2 then s = s - 60 end
        if inst.Transparency > 0.9 then s = s - 10 end
    elseif inst:IsA("Model") then
        local mp = inst.PrimaryPart
        if mp then
            fx  = math.floor(fxScore(mp) * 0.7)
            col = math.floor(colorScore(mp) * 0.5)
            s = s + fx + col
        end
    else
        return nil, -1e9
    end

    -- phai co it nhat 1 dau hieu: ten dung, hoac co hieu ung phat sang, hoac mau xanh
    if ns <= 0 and fx <= 0 and col <= 0 then return nil, -1e9 end

    s = s + frontBonus(p, origin, look)
    s = s - math.floor(dist / 30)
    return p, s
end

--==================== QUET GUIDE ====================
local function scanGuide(origin, look)
    local ok, list = pcall(function() return WS:GetDescendants() end)
    if not ok or not list then return end

    local found, bestS, bestP, bestI = {}, -1e9, nil, nil
    local limit = math.min(#list, 40000)

    for i = 1, limit do
        if i % 4000 == 0 then task.wait() end
        local inst = list[i]
        local cls = inst.ClassName
        if cls == "Part" or cls == "MeshPart" or cls == "UnionOperation" or cls == "Model" then
            local p, s = scoreCandidate(inst, origin, look)
            if p then
                found[#found + 1] = {
                    name = inst.Name, score = s, pos = p, inst = inst,
                    dist = (p - origin).Magnitude,
                }
                if s > bestS then bestS, bestP, bestI = s, p, inst end
            end
        end
    end

    table.sort(found, function(a, b) return a.score > b.score end)
    lastFound = {}
    for i = 1, math.min(#found, 20) do lastFound[i] = found[i] end

    local pick = CFG.pickIndex and lastFound[CFG.pickIndex] or nil
    if pick then
        guide, guidePos, guideScore = pick.inst, pick.pos, pick.score
        bestAge = 0
    elseif bestI and bestS >= CFG.minScore then
        guide, guidePos, guideScore = bestI, bestP, bestS
        bestAge = 0
    elseif lastFound[1] and lastFound[1].score >= CFG.fallbackScore then
        guide, guidePos, guideScore = lastFound[1].inst, lastFound[1].pos, lastFound[1].score
        bestAge = 0
    else
        bestAge = bestAge + CFG.scanEvery
        if bestAge > 8 then guide, guidePos = nil, nil end
    end
end

--==================== TAO QUA CAU ====================
local function unmarkThrough(part, on)
    for _, d in ipairs(part:GetChildren()) do
        if d:IsA("Highlight") then
            d.DepthMode = on and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
        elseif d:IsA("BillboardGui") then
            d.AlwaysOnTop = on
        end
    end
end

local function makeOrb(size, trans, big)
    local p = Instance.new("Part")
    p.Name = "ZakaGuideOrb"
    p.Shape = Enum.PartType.Ball
    p.Material = Enum.Material.Neon
    p.Color = CFG.color
    p.Size = Vector3.new(size, size, size)
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = false
    p.Transparency = trans
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = WS

    local hl = Instance.new("Highlight")
    hl.Adornee = p
    hl.FillColor = CFG.color
    hl.FillTransparency = 0.5
    hl.OutlineColor = Color3.fromRGB(225, 255, 240)
    hl.OutlineTransparency = 0.15
    hl.DepthMode = CFG.through and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
    hl.Parent = p

    local light = Instance.new("PointLight")
    light.Color = CFG.color
    light.Range = 16
    light.Brightness = 2
    light.Parent = p

    if big then
        local bb = Instance.new("BillboardGui")
        bb.Name = "Glow"
        bb.Size = UDim2.fromOffset(170, 170)
        bb.AlwaysOnTop = CFG.through
        bb.LightInfluence = 0
        bb.ResetOnSpawn = false
        bb.Parent = p

        local ring = Instance.new("Frame")
        ring.Size = UDim2.fromScale(1, 1)
        ring.BackgroundColor3 = CFG.color
        ring.BackgroundTransparency = 0.62
        ring.BorderSizePixel = 0
        ring.Parent = bb

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = ring

        local grad = Instance.new("UIGradient")
        grad.Rotation = 90
        grad.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(0.6, 0.55),
            NumberSequenceKeypoint.new(1, 1),
        })
        grad.Parent = ring

        local lbl = Instance.new("TextLabel")
        lbl.Name = "Dist"
        lbl.Size = UDim2.new(1, 0, 0, 26)
        lbl.Position = UDim2.new(0, 0, 1, 2)
        lbl.BackgroundTransparency = 1
        lbl.TextColor3 = Color3.fromRGB(210, 255, 230)
        lbl.TextStrokeTransparency = 0.35
        lbl.Font = Enum.Font.GothamBold
        lbl.TextScaled = true
        lbl.Text = ""
        lbl.Parent = bb
    end

    return p
end

local function buildOrbs()
    orbs = {}
    local conf = {
        {size = 2.6, trans = 0.2,  big = true},
        {size = 1.9, trans = 0.45, big = false},
        {size = 1.4, trans = 0.6,  big = false},
        {size = 1.0, trans = 0.72, big = false},
    }
    for i = 1, #conf do
        local c = conf[i]
        local p = makeOrb(c.size, c.trans, c.big)
        orbs[i] = {part = p, big = c.big}
    end
end

local function destroyOrbs()
    for i = 1, #orbs do
        local o = orbs[i]
        if o and o.part then pcall(function() o.part:Destroy() end) end
    end
    orbs = {}
end

local function setVisible(v)
    for i = 1, #orbs do
        local o = orbs[i]
        if o and o.part then
            o.part.Transparency = v and (i == 1 and 0.2 or 0.5) or 1
            local hl = o.part:FindFirstChildOfClass("Highlight")
            if hl then hl.Enabled = v end
            local bb = o.part:FindFirstChildOfClass("BillboardGui")
            if bb then bb.Enabled = v end
        end
    end
end

--==================== GUI ====================
local function mkBtn(parent, text, y, col, cb)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, 26)
    b.Position = UDim2.new(0, 8, 0, y)
    b.BackgroundColor3 = col
    b.BackgroundTransparency = 0.1
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.TextSize = 13
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = true
    b.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = b
    b.MouseButton1Click:Connect(cb)
    return b
end

local function buildGui()
    local parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
    local sg = Instance.new("ScreenGui")
    sg.Name = "ZakaGuideBallUI"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 600
    sg.Parent = parent

    local f = Instance.new("Frame")
    f.Name = "Panel"
    f.Size = UDim2.fromOffset(236, 230)
    f.Position = UDim2.new(0, 16, 0, 140)
    f.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
    f.BackgroundTransparency = 0.12
    f.BorderSizePixel = 0
    f.Active = true
    f.Parent = sg

    local fc = Instance.new("UICorner")
    fc.CornerRadius = UDim.new(0, 10)
    fc.Parent = f

    local fs = Instance.new("UIStroke")
    fs.Color = CFG.color
    fs.Transparency = 0.55
    fs.Thickness = 1
    fs.Parent = f

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 28)
    title.BackgroundTransparency = 1
    title.Text = "ZAKA GUIDE BALL"
    title.TextColor3 = CFG.color
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 14
    title.Parent = f

    local dragging, dragStart, startPos = false, nil, nil
    title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = f.Position
        end
    end)
    conns[#conns + 1] = UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            f.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    conns[#conns + 1] = UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -16, 0, 34)
    statusLbl.Position = UDim2.new(0, 8, 0, 28)
    statusLbl.BackgroundColor3 = Color3.fromRGB(28, 34, 42)
    statusLbl.BackgroundTransparency = 0.15
    statusLbl.BorderSizePixel = 0
    statusLbl.Text = "dang tim Guiding Light..."
    statusLbl.TextColor3 = Color3.fromRGB(220, 235, 255)
    statusLbl.Font = Enum.Font.Code
    statusLbl.TextSize = 12
    statusLbl.TextWrapped = true
    statusLbl.Parent = f
    local sc = Instance.new("UICorner")
    sc.CornerRadius = UDim.new(0, 6)
    sc.Parent = statusLbl

    onLbl = mkBtn(f, "BALL: ON", 66, Color3.fromRGB(30, 130, 80), function()
        CFG.on = not CFG.on
        onLbl.Text = CFG.on and "BALL: ON" or "BALL: OFF"
        onLbl.BackgroundColor3 = CFG.on and Color3.fromRGB(30, 130, 80) or Color3.fromRGB(120, 40, 40)
        setVisible(CFG.on)
    end)

    wallLbl = mkBtn(f, "XUYEN TUONG: ON", 96, Color3.fromRGB(40, 90, 150), function()
        CFG.through = not CFG.through
        wallLbl.Text = CFG.through and "XUYEN TUONG: ON" or "XUYEN TUONG: OFF"
        wallLbl.BackgroundColor3 = CFG.through and Color3.fromRGB(40, 90, 150) or Color3.fromRGB(60, 60, 70)
        for i = 1, #orbs do
            if orbs[i] and orbs[i].part then unmarkThrough(orbs[i].part, CFG.through) end
        end
    end)

    modeLbl = mkBtn(f, "MODE: HOVER", 126, Color3.fromRGB(90, 60, 150), function()
        CFG.mode = (CFG.mode == "HOVER") and "FLY" or "HOVER"
        modeLbl.Text = "MODE: " .. CFG.mode
        flyPos = nil
    end)

    pickLbl = mkBtn(f, "MUC TIEU: AUTO (C)", 156, Color3.fromRGB(32, 92, 96), function()
        cyclePick()
    end)

    mkBtn(f, "DUMP (in ung vien)", 186, Color3.fromRGB(55, 62, 74), function()
        _G.zakaDump()
    end)

    local hint = Instance.new("TextLabel")
    hint.Size = UDim2.new(1, -16, 0, 14)
    hint.Position = UDim2.new(0, 8, 1, -16)
    hint.BackgroundTransparency = 1
    hint.Text = "Z bat/tat | X xuyen tuong | V mode | C doi muc tieu | RShift panel"
    hint.TextColor3 = Color3.fromRGB(140, 150, 160)
    hint.Font = Enum.Font.Code
    hint.TextSize = 10
    hint.Parent = f

    gui = sg
end

local function setStatus(txt)
    if statusLbl then statusLbl.Text = txt end
end

--==================== VONG LAP CHINH ====================
local function originAndLook()
    if not cam then return Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local origin = root and root.Position or cam.CFrame.Position
    return origin, cam.CFrame.LookVector
end

buildOrbs()
buildGui()

conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
    cam = WS.CurrentCamera or cam

    local origin, look = originAndLook()
    local targetPos, targetName = nil, "-"

    if _G.zakaGuideTarget and typeof(_G.zakaGuideTarget) == "Instance" then
        local ok, p = pcall(function() return _G.zakaGuideTarget.Position end)
        if ok and p then
            targetPos, targetName = p, _G.zakaGuideTarget.Name
        end
    end
    if not targetPos and guidePos then
        targetPos, targetName = guidePos, (guide and guide.Name or "?")
    end

    local dir
    if targetPos then
        local v = targetPos - origin
        local flat = Vector3.new(v.X, 0, v.Z)
        if flat.Magnitude > 0.5 then
            dir = flat.Unit
        else
            local lf = Vector3.new(look.X, 0, look.Z)
            dir = (lf.Magnitude > 0.01) and lf.Unit or Vector3.new(0, 0, -1)
        end
    else
        local lf = Vector3.new(look.X, 0, look.Z)
        dir = (lf.Magnitude > 0.01) and lf.Unit or Vector3.new(0, 0, -1)
    end

    local now = os.clock()
    local goal
    if CFG.mode == "FLY" and targetPos then
        if not flyPos then flyPos = origin + dir * 8 end
        local toT = targetPos - flyPos
        if toT.Magnitude < 8 then
            flyPos = origin + dir * 8
            toT = targetPos - flyPos
        end
        local step = math.min(CFG.flySpeed * dt, toT.Magnitude)
        if toT.Magnitude > 0.01 then
            flyPos = flyPos + toT.Unit * step
        end
        goal = flyPos
    else
        flyPos = nil
        local bobY = math.sin(now * 3) * CFG.bob
        goal = Vector3.new(
            origin.X + dir.X * CFG.dist,
            origin.Y + CFG.height + bobY,
            origin.Z + dir.Z * CFG.dist
        )
    end

    if orbs[1] and orbs[1].part then
        local a = math.clamp(dt * CFG.smooth, 0, 1)
        local cur = orbs[1].part.CFrame.Position
        orbs[1].part.CFrame = CFrame.new(cur:Lerp(goal, a))
    end

    if orbs[1] and orbs[1].part then
        local head = orbs[1].part.CFrame.Position
        for i = 2, #orbs do
            local o = orbs[i]
            if o and o.part then
                local back = -1.9 * (i - 1)
                local up = 0.22 * (i - 1)
                local want = head + dir * back + Vector3.new(0, up, 0)
                o.part.CFrame = o.part.CFrame:Lerp(CFrame.new(want), math.clamp(dt * 10, 0, 1))
            end
        end
    end

    -- goc lech + khoang cach
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude > 0.01 then flatLook = flatLook.Unit else flatLook = dir end
    local ang = math.deg(math.acos(math.clamp(flatLook:Dot(dir), -1, 1)))
    local dist = targetPos and (targetPos - origin).Magnitude or 0

    if targetPos and orbs[1] and orbs[1].part then
        local bb = orbs[1].part:FindFirstChild("Glow")
        if bb then
            local lbl = bb:FindFirstChild("Dist")
            if lbl then lbl.Text = string.format("%d m", math.floor(dist)) end
        end
    end

    if now - (orbs.lastStatus or 0) > 0.2 then
        orbs.lastStatus = now
        if targetPos then
            local tag = CFG.pickIndex and (" [#" .. CFG.pickIndex .. "]") or ""
            setStatus(string.format("%s%s\nlech %d do | xa %d studs | diem %d", targetName, tag, math.floor(ang + 0.5), math.floor(dist + 0.5), math.floor(guideScore or 0)))
        else
            setStatus("KHONG THAY Guiding Light -> go _G.zakaDump()")
        end
    end
end)

-- quet lai guide theo chu ky
task.spawn(function()
    while true do
        local ok, err = pcall(function()
            local origin, look = originAndLook()
            scanGuide(origin, look)
        end)
        if not ok then warn("[zaka] scan loi: " .. tostring(err)) end
        task.wait(CFG.scanEvery)
    end
end)

--==================== DOI MUC TIEU ====================
cyclePick = function()
    local n = #lastFound
    if n == 0 then
        CFG.pickIndex = nil
        if pickLbl then pickLbl.Text = "MUC TIEU: AUTO (C)" end
        return
    end
    local idx = (CFG.pickIndex or 0) + 1
    if idx > n then idx = 0 end
    if idx == 0 then
        CFG.pickIndex = nil
        if pickLbl then pickLbl.Text = "MUC TIEU: AUTO (C)" end
    else
        CFG.pickIndex = idx
        if pickLbl then pickLbl.Text = string.format("MUC TIEU: #%d (C)", idx) end
    end
end

--==================== PHIM TAT ====================
conns[#conns + 1] = UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    local k = input.KeyCode
    if k == Enum.KeyCode.Z then
        CFG.on = not CFG.on
        setVisible(CFG.on)
        if onLbl then
            onLbl.Text = CFG.on and "BALL: ON" or "BALL: OFF"
            onLbl.BackgroundColor3 = CFG.on and Color3.fromRGB(30, 130, 80) or Color3.fromRGB(120, 40, 40)
        end
    elseif k == Enum.KeyCode.X then
        CFG.through = not CFG.through
        for i = 1, #orbs do
            if orbs[i] and orbs[i].part then unmarkThrough(orbs[i].part, CFG.through) end
        end
        if wallLbl then
            wallLbl.Text = CFG.through and "XUYEN TUONG: ON" or "XUYEN TUONG: OFF"
            wallLbl.BackgroundColor3 = CFG.through and Color3.fromRGB(40, 90, 150) or Color3.fromRGB(60, 60, 70)
        end
    elseif k == Enum.KeyCode.C then
        cyclePick()
    elseif k == Enum.KeyCode.V then
        CFG.mode = (CFG.mode == "HOVER") and "FLY" or "HOVER"
        flyPos = nil
        if modeLbl then modeLbl.Text = "MODE: " .. CFG.mode end
    elseif k == Enum.KeyCode.RightShift then
        if gui then
            local p = gui:FindFirstChild("Panel")
            if p then p.Visible = not p.Visible end
        end
    end
end)

--==================== DUMP ====================
_G.zakaDump = function()
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local origin = root and root.Position or (cam and cam.CFrame.Position) or Vector3.new()

    print("=== Ung vien (diem cao truoc) ===")
    if #lastFound == 0 then
        print("(khong co) - ep tay: _G.zakaGuideTarget = workspace.TenPart")
    end
    for i = 1, #lastFound do
        local c = lastFound[i]
        local full = ""
        pcall(function() full = c.inst:GetFullName() end)
        print(string.format("%2d. %-28s diem %d | xa %d | %s | %s",
            i, tostring(c.name), math.floor(c.score), math.floor(c.dist or 0),
            tostring(c.inst and c.inst.ClassName), full))
    end

    print("=== Vat phat sang / to mau xanh trong 300 studs ===")
    local ok, list = pcall(function() return WS:GetDescendants() end)
    if ok and list then
        local glow = {}
        for i = 1, math.min(#list, 40000) do
            local d = list[i]
            if d:IsA("BasePart") then
                local dist = (d.Position - origin).Magnitude
                if dist < 300 then
                    local f = fxScore(d)
                    local col = colorScore(d)
                    if f > 0 or col >= 14 then
                        glow[#glow + 1] = {n = d.Name, d = dist, f = f, c = col, inst = d}
                    end
                end
            end
        end
        table.sort(glow, function(a, b) return (a.f + a.c) > (b.f + b.c) end)
        for i = 1, math.min(#glow, 25) do
            local g = glow[i]
            local full = ""
            pcall(function() full = g.inst:GetFullName() end)
            print(string.format("  %-26s xa %4d | fx %2d | mau %2d | %s", g.n, math.floor(g.d), g.f, g.c, full))
        end
        if #glow == 0 then print("  (khong thay vat nao phat sang / mau xanh)") end
    end
    print("=== het ===")
end

--==================== CLEANUP ====================
_G.zakaBallCleanup = function()
    for i = 1, #conns do pcall(function() conns[i]:Disconnect() end) end
    conns = {}
    if gui then pcall(function() gui:Destroy() end) end
    gui = nil
    destroyOrbs()
    _G.zakaBallCleanup = nil
end

setVisible(true)
setStatus("dang quet Guiding Light...")

print("[Zaka GuideBall v2] ON | Z bat/tat | X xuyen tuong | V mode | C doi muc tieu | RShift panel")
