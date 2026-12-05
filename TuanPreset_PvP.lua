--[[
    TUAN X PRESET  |  PvP Hub rút gọn
    Chức năng: Aimbot (Silent Aim + dự đoán) • ESP địch • Chạy nhanh • Nhảy cao
    Giao diện: neon tím - xanh, cuộn được, kéo thả được, có nút nổi TP để ẩn/hiện
    Dùng: paste cả file vào executor -> Execute
    Phím: F8 bật/tắt Aimbot • F4 bật/tắt ESP • RightShift / Insert ẩn-hiện menu
]]

local SOURCES = {}
SOURCES["Aimbot"] = [===[
--[[
    ZEN HUB - Aimbot.lua
    Trách nhiệm: Aimbot chuyên dụng cho PvP Blox Fruits (Silent Aim + Face On Cast + Dự đoán chuyển động + FOV/Target Lock).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Aimbot = {}

local CONFIG_PATH = "ZenHub/aimbot_cfg.json"

local AIM_PART = "HumanoidRootPart"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    Enabled = true,
    AimMode = "Khóa liên tục", -- "Khóa liên tục" | "Khi dùng chiêu / Click"
    TargetPriority = "Gần nhất (360°)", -- "Gần nhất (360°)" | "Gần tâm chuột nhất"
    AimRange = 300,
    FOVRadius = 260,
    ShowFOV = false,
    SilentAim = true,
    FaceTargetOnCast = true,
    PredictMovement = true,
    PredictStrength = 1.0,
    IgnoreTeammates = true,
    TargetMode = "Chỉ người chơi",
    ShowTracer = true,
    ShowPredictDot = true,
}

local SKILL_KEYS = {
    [Enum.KeyCode.Z] = true,
    [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true,
    [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
    [Enum.KeyCode.R] = true,
}

local cachedPingSec = 0.06
local lastPingReadAt = 0

local function getLivePingSec()
    local now = os.clock()
    if (now - lastPingReadAt) < 0.50 then
        return cachedPingSec
    end
    lastPingReadAt = now
    local ok, pingMs = pcall(function()
        return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(pingMs) == "number" and pingMs > 0 then
        cachedPingSec = math.clamp(pingMs / 1000, 0.03, 0.16)
    else
        cachedPingSec = 0.06
    end
    return cachedPingSec
end

local function isValidCharacter(model)
    if not model or not model.Parent then
        return false, nil, nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not hum or not root or not root:IsA("BasePart") then
        return false, nil, nil
    end
    if hum.Health <= 0 then
        return false, nil, nil
    end
    return true, hum, root
end

local function isTeammate(localPlr, targetPlr)
    if not localPlr or not targetPlr then
        return false
    end
    local okAlly, isAlly = pcall(function()
        return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
    end)
    if okAlly and isAlly then
        return true
    end
    local t1 = localPlr.Team and localPlr.Team.Name or nil
    local t2 = targetPlr.Team and targetPlr.Team.Name or nil
    if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
        return (t1 == "Marines" and t2 == "Marines")
    end
    if localPlr.Neutral or targetPlr.Neutral then
        return false
    end
    if localPlr.Team ~= nil and targetPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
        return true
    end
    if localPlr.TeamColor ~= nil and targetPlr.TeamColor ~= nil and localPlr.TeamColor == targetPlr.TeamColor then
        return true
    end
    return false
end

local function buildAimCFrame(aimPos, originPos)
    if originPos then
        local dir = aimPos - originPos
        if dir.Magnitude > 0.05 then
            return CFrame.lookAt(aimPos, aimPos + dir.Unit)
        end
    end
    return CFrame.new(aimPos)
end

local function getEquippedTool(char)
    if not char then
        return nil
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

function Aimbot.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end
    if cfg.AimMode == "Always Lock" then
        cfg.AimMode = "Khóa liên tục"
    elseif cfg.AimMode == "On Skill / Click" then
        cfg.AimMode = "Khi dùng chiêu / Click"
    end
    if cfg.TargetPriority == "Closest To Crosshair" then
        cfg.TargetPriority = "Gần tâm chuột nhất"
    elseif cfg.TargetPriority == "Nearest Distance" or cfg.TargetPriority == "Khoảng cách gần nhất" then
        cfg.TargetPriority = "Gần nhất (360°)"
    end
    if cfg.TargetMode == "Players Only" then
        cfg.TargetMode = "Chỉ người chơi"
    elseif cfg.TargetMode == "Players + Enemies (NPC)" then
        cfg.TargetMode = "Người chơi + Quái (NPC)"
    end

    local genv = type(getgenv) == "function" and getgenv() or {}
    genv.__ZEN_SILENT_MOUSE = genv.__ZEN_SILENT_MOUSE or {
        Active = false,
        TargetPos = nil,
        TargetPart = nil,
        OriginPos = nil,
        Owner = nil,
    }
    local silentMouse = genv.__ZEN_SILENT_MOUSE

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local okMouseMod, bfMouseTable = pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("Mouse")
        if mod and mod:IsA("ModuleScript") then
            return require(mod)
        end
        return nil
    end)
    if not okMouseMod or type(bfMouseTable) ~= "table" then
        bfMouseTable = nil
    end

    local motion = {
        Part = nil :: BasePart?,
        PrevVel = Vector3.zero,
        SmoothVel = Vector3.zero,
        Accel = Vector3.zero,
        LastTime = 0,
    }

    local function getPredictedAimPos(targetPart, localRoot)
        local pos = targetPart.Position
        if not cfg.PredictMovement then
            return pos
        end

        local now = os.clock()
        local vel = targetPart.AssemblyLinearVelocity
        if motion.Part ~= targetPart or (now - motion.LastTime) > 0.25 then
            motion.Part = targetPart
            motion.PrevVel = vel
            motion.SmoothVel = vel
            motion.Accel = Vector3.zero
            motion.LastTime = now
        else
            local dt = math.max(0.004, now - motion.LastTime)
            local alpha = math.clamp(dt * 20, 0.18, 0.78)
            local smoothVel = motion.SmoothVel:Lerp(vel, alpha)
            local rawAccel = (smoothVel - motion.PrevVel) / dt
            local horizAccel = Vector3.new(rawAccel.X, 0, rawAccel.Z)
            if horizAccel.Magnitude > 140 then
                horizAccel = horizAccel.Unit * 140
            end
            motion.PrevVel = smoothVel
            motion.SmoothVel = smoothVel
            motion.Accel = horizAccel
            motion.LastTime = now
        end

        local horizSpeed = Vector3.new(motion.SmoothVel.X, 0, motion.SmoothVel.Z).Magnitude
        if horizSpeed <= 1 or motion.SmoothVel.Magnitude >= 280 then
            return pos
        end

        local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 40
        local travelTime = math.clamp(dist / 250, 0, 0.20)
        local strength = math.clamp(tonumber(cfg.PredictStrength) or 1.0, 0.3, 2.0)
        local leadTime = math.clamp((getLivePingSec() + 0.04 + travelTime) * strength, 0.04, 0.34)
        if horizSpeed > 65 then
            leadTime = leadTime * 0.35
        end

        local horizLead = Vector3.new(motion.SmoothVel.X, 0, motion.SmoothVel.Z) * leadTime
            + motion.Accel * (0.28 * leadTime * leadTime)
        local vertLead = math.clamp(motion.SmoothVel.Y * 0.045, -2.5, 2.5)
        return Vector3.new(pos.X + horizLead.X, pos.Y + vertLead, pos.Z + horizLead.Z)
    end

    local lockedTarget = nil
    local lockedDist = nil
    local lastCastAt = 0
    local uiDirty = true

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI AIMBOT", "")

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local function refreshUI()
        local tgtText = "Không có"
        if lockedTarget and lockedTarget.Root and lockedTarget.Root.Parent then
            local hp = lockedTarget.Humanoid and math.floor(lockedTarget.Humanoid.Health) or 0
            local spd = math.floor(lockedTarget.Root.AssemblyLinearVelocity.Magnitude)
            tgtText = string.format("%s (%.1f studs | Máu %d | Tốc độ %d)", tostring(lockedTarget.Name), lockedDist or 0, hp, spd)
        end
        Components.UpdateParagraph(statusCard, Core, string.format("AIMBOT: %s  |  %s", cfg.Enabled and "BẬT (F8)" or "TẮT (F8)", cfg.AimMode), string.format(
            "Mục tiêu đang khóa: %s\nƯu tiên: %s  |  Tầm ngắm: %d  |  FOV: %d",
            tgtText,
            cfg.TargetPriority,
            cfg.AimRange,
            cfg.FOVRadius
        ))
    end

    -- Drawing overlays
    local fovCircle, tracerLine, predictDot = nil, nil, nil
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local okFov, c = pcall(Drawing.new, "Circle")
        if okFov and c then
            c.Color = Color3.fromRGB(0, 229, 255)
            c.Thickness = 1.5
            c.NumSides = 48
            c.Filled = false
            c.Transparency = 0.75
            c.Visible = false
            fovCircle = c
        end
        local okTr, l = pcall(Drawing.new, "Line")
        if okTr and l then
            l.Color = Color3.fromRGB(46, 229, 157)
            l.Thickness = 1.6
            l.Transparency = 0.85
            l.Visible = false
            tracerLine = l
        end
        local okDot, d = pcall(Drawing.new, "Circle")
        if okDot and d then
            d.Color = Color3.fromRGB(255, 80, 120)
            d.Radius = 5
            d.Thickness = 2
            d.Filled = true
            d.Transparency = 0.9
            d.Visible = false
            predictDot = d
        end
    end

    local pinHighlight = nil
    local pinHighlightModel = nil

    local function clearPinHighlight()
        if pinHighlight then
            pcall(function() pinHighlight:Destroy() end)
            pinHighlight = nil
        end
        pinHighlightModel = nil
    end

    local function updatePinHighlight(targetModel)
        if not cfg.Enabled or not cfg.ShowTracer or not targetModel or not targetModel.Parent then
            clearPinHighlight()
            return
        end
        if pinHighlight and pinHighlight.Parent and pinHighlightModel == targetModel then
            return
        end
        clearPinHighlight()
        local okHl, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Name = "ZEN_Aimbot_PinHighlight"
            h.Adornee = targetModel
            h.FillColor = Color3.fromRGB(46, 229, 157)
            h.OutlineColor = Color3.fromRGB(0, 229, 255)
            h.FillTransparency = 0.72
            h.OutlineTransparency = 0.10
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = targetModel
            Core.TrackInstance(h)
            return h
        end)
        if okHl and hl then
            pinHighlight = hl
            pinHighlightModel = targetModel
        end
    end

    local function hideDrawings()
        if fovCircle then pcall(function() fovCircle.Visible = false end) end
        if tracerLine then pcall(function() tracerLine.Visible = false end) end
        if predictDot then pcall(function() predictDot.Visible = false end) end
        clearPinHighlight()
    end

    local function findBestTarget()
        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            return nil, nil
        end

        local cam = Workspace.CurrentCamera
        local mouseLoc = UserInputService:GetMouseLocation()
        local bestScore = math.huge
        local bestData, bestDist = nil, nil

        local function considerModel(model, name, teamName)
            local ok, hum, root = isValidCharacter(model)
            if not ok or not root then
                return
            end
            local aimPart = model:FindFirstChild(AIM_PART) or root
            if not aimPart or not aimPart:IsA("BasePart") then
                aimPart = root
            end
            local dist = (localRoot.Position - root.Position).Magnitude
            if dist > cfg.AimRange then
                return
            end

            local score = dist
            if (cfg.TargetPriority == "Gần tâm chuột nhất" or cfg.TargetPriority == "Closest To Crosshair") and cam then
                local vp, onScreen = cam:WorldToViewportPoint(aimPart.Position)
                if not onScreen or vp.Z <= 0 then
                    return
                end
                local screenDist = (Vector2.new(vp.X, vp.Y) - mouseLoc).Magnitude
                if screenDist > cfg.FOVRadius then
                    return
                end
                score = screenDist + dist * 0.08
            end

            if score < bestScore then
                bestScore = score
                bestDist = dist
                bestData = {
                    Model = model,
                    Name = name,
                    Humanoid = hum,
                    Root = root,
                    AimPart = aimPart,
                    Team = teamName,
                }
            end
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= localPlr then
                if not (cfg.IgnoreTeammates and isTeammate(localPlr, plr)) then
                    considerModel(plr.Character, plr.Name, plr.Team and plr.Team.Name or "Neutral")
                end
            end
        end

        if cfg.TargetMode == "Người chơi + Quái (NPC)" or cfg.TargetMode == "Players + Enemies (NPC)" then
            local enemiesFolder = Workspace:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, npc in ipairs(enemiesFolder:GetChildren()) do
                    if npc:IsA("Model") then
                        considerModel(npc, npc.Name, "EnemyNPC")
                    end
                end
            end
        end

        return bestData, bestDist
    end

    -- UI Controls
    local enableToggle = Components.Toggle(tab, Core, "Bật Aimbot (F8)", "Bật/tắt Aimbot khóa mục tiêu khi đánh tay hoặc PvP", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
            lockedTarget = nil
            lockedDist = nil
            hideDrawings()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Chế độ ngắm", "Khóa liên tục hoặc chỉ khóa ngay lúc bạn bấm chiêu / click", {
        "Khóa liên tục",
        "Khi dùng chiêu / Click",
    }, cfg.AimMode, function(selected)
        cfg.AimMode = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Ưu tiên mục tiêu", "Gần nhất (360°): tự khóa mục tiêu gần nhất trong tầm (không cần FOV) | Gần tâm chuột: trong vòng FOV", {
        "Gần nhất (360°)",
        "Gần tâm chuột nhất",
    }, cfg.TargetPriority, function(selected)
        cfg.TargetPriority = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Tầm ngắm tối đa (studs)", "Khoảng cách tối đa để Aimbot khóa mục tiêu", 30, 500, cfg.AimRange, 10, function(v)
        cfg.AimRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hiện vòng tròn FOV", "Hiện vòng tròn FOV quanh con trỏ chuột", cfg.ShowFOV, function(v)
        cfg.ShowFOV = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Bán kính FOV (px)", "Bán kính vòng tròn tìm mục tiêu quanh con trỏ chuột", 40, 600, cfg.FOVRadius, 10, function(v)
        cfg.FOVRadius = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Silent Aim (Khóa tọa độ)", "Bẻ tọa độ chiêu thẳng vào địch mà không giật camera", cfg.SilentAim, function(v)
        cfg.SilentAim = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Quay mặt về mục tiêu khi đánh", "Tự quay nhân vật về phía địch ngay khi bấm chiêu/M1", cfg.FaceTargetOnCast, function(v)
        cfg.FaceTargetOnCast = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Dự đoán chuyển động", "Đoán trước hướng chạy/lướt theo ping để chiêu không bay sau lưng", cfg.PredictMovement, function(v)
        cfg.PredictMovement = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ mạnh dự đoán", "Độ mạnh đón đầu hướng địch", 0.4, 2.0, cfg.PredictStrength, 0.1, function(v)
        cfg.PredictStrength = v
        saveCfg()
    end)

    Components.Dropdown(tab, Core, "Đối tượng mục tiêu", "Chỉ người chơi đối địch hoặc cả Enemy NPC", {
        "Chỉ người chơi",
        "Người chơi + Quái (NPC)",
    }, cfg.TargetMode, function(selected)
        cfg.TargetMode = selected
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Bỏ qua đồng đội / Đồng minh", "Không khóa mục tiêu đồng đội", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Hiện đường kẻ & ghim mục tiêu", "Hiện đường kẻ, chấm dự đoán và highlight ghim mục tiêu đang khóa", cfg.ShowTracer, function(v)
        cfg.ShowTracer = v
        cfg.ShowPredictDot = v
        if not v then
            clearPinHighlight()
        end
        saveCfg()
    end)

    -- Hotkey F8 & Cast-trigger listener
    Core.Connect(UserInputService.InputBegan, function(input)
        if Core.State.Disposed or UserInputService:GetFocusedTextBox() then
            return
        end
        if input.KeyCode == Enum.KeyCode.F8 then
            cfg.Enabled = not cfg.Enabled
            if enableToggle and type(enableToggle.Set) == "function" then
                pcall(function() enableToggle:Set(cfg.Enabled) end)
            end
            if not cfg.Enabled then
                genv.__ZEN_AIMBOT_ACTIVE = false
                if silentMouse.Owner == "Aimbot" then
                    silentMouse.Active = false
                    silentMouse.TargetPos = nil
                    silentMouse.TargetPart = nil
                    silentMouse.OriginPos = nil
                    silentMouse.Owner = nil
                end
                hideDrawings()
            end
            saveCfg()
            uiDirty = true
            return
        end

        if not cfg.Enabled then
            return
        end

        local isCastInput = SKILL_KEYS[input.KeyCode]
            or input.UserInputType == Enum.UserInputType.MouseButton1
        if isCastInput then
            lastCastAt = os.clock()
            if cfg.FaceTargetOnCast and lockedTarget and lockedTarget.AimPart and lockedTarget.AimPart.Parent then
                local char = localPlr.Character
                local lRoot = char and char:FindFirstChild("HumanoidRootPart")
                if lRoot and lRoot:IsA("BasePart") then
                    local aimPos = getPredictedAimPos(lockedTarget.AimPart, lRoot)
                    local flat = Vector3.new(aimPos.X, lRoot.Position.Y, aimPos.Z)
                    if (flat - lRoot.Position).Magnitude > 0.3 then
                        lRoot.CFrame = CFrame.lookAt(lRoot.Position, flat)
                    end
                end
            end
        end
    end)

    local lastSearchAt = 0
    local lastUiAt = 0

    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed then
            return
        end

        local cam = Workspace.CurrentCamera
        if fovCircle then
            if cfg.Enabled and cfg.ShowFOV and (cfg.TargetPriority == "Gần tâm chuột nhất" or cfg.TargetPriority == "Closest To Crosshair") then
                local mLoc = UserInputService:GetMouseLocation()
                fovCircle.Position = mLoc
                fovCircle.Radius = cfg.FOVRadius
                fovCircle.Visible = true
            else
                fovCircle.Visible = false
            end
        end

        if not cfg.Enabled then
            genv.__ZEN_AIMBOT_ACTIVE = false
            hideDrawings()
            return
        end

        local now = os.clock()
        if (now - lastSearchAt) >= 0.04 then
            lastSearchAt = now
            lockedTarget, lockedDist = findBestTarget()
            uiDirty = true
        end

        local validTgt = lockedTarget
            and lockedTarget.AimPart
            and lockedTarget.AimPart.Parent
            and lockedTarget.Humanoid
            and lockedTarget.Humanoid.Health > 0

        if not validTgt then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
            if tracerLine then tracerLine.Visible = false end
            if predictDot then predictDot.Visible = false end
            clearPinHighlight()
            if uiDirty and (now - lastUiAt) >= 0.20 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        updatePinHighlight(lockedTarget.Model)

        local char = localPlr.Character
        local lRoot = char and char:FindFirstChild("HumanoidRootPart")
        local aimPos = getPredictedAimPos(lockedTarget.AimPart, lRoot)
        local originPos = lRoot and lRoot.Position or nil

        local shouldLockNow = (cfg.AimMode == "Khóa liên tục" or cfg.AimMode == "Always Lock") or ((now - lastCastAt) <= 0.45)

        if shouldLockNow and cfg.SilentAim and not genv.__ZEN_COMBO_RUNNING then
            genv.__ZEN_AIMBOT_ACTIVE = true
            silentMouse.Owner = "Aimbot"
            silentMouse.Active = true
            silentMouse.TargetPos = aimPos
            silentMouse.TargetPart = lockedTarget.AimPart
            silentMouse.OriginPos = originPos
            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(aimPos, originPos)
                bfMouseTable.Target = lockedTarget.AimPart
            end
            local eqTool = getEquippedTool(char)
            local mPosVal = eqTool and eqTool:FindFirstChild("MousePos")
            if mPosVal and mPosVal:IsA("Vector3Value") then
                mPosVal.Value = aimPos
            end
        elseif not genv.__ZEN_COMBO_RUNNING then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
        end

        if cam then
            if tracerLine and cfg.ShowTracer then
                local vp, onScreen = cam:WorldToViewportPoint(lockedTarget.AimPart.Position)
                if onScreen and vp.Z > 0 then
                    local vpSize = cam.ViewportSize
                    tracerLine.From = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.88)
                    tracerLine.To = Vector2.new(vp.X, vp.Y)
                    tracerLine.Visible = true
                else
                    tracerLine.Visible = false
                end
            elseif tracerLine then
                tracerLine.Visible = false
            end

            if predictDot and cfg.ShowPredictDot then
                local pVp, pOn = cam:WorldToViewportPoint(aimPos)
                if pOn and pVp.Z > 0 then
                    predictDot.Position = Vector2.new(pVp.X, pVp.Y)
                    predictDot.Visible = true
                else
                    predictDot.Visible = false
                end
            elseif predictDot then
                predictDot.Visible = false
            end
        end

        if uiDirty and (now - lastUiAt) >= 0.20 then
            uiDirty = false
            lastUiAt = now
            refreshUI()
        end
    end)

    Core.OnCleanup(function()
        genv.__ZEN_AIMBOT_ACTIVE = false
        if silentMouse.Owner == "Aimbot" then
            silentMouse.Active = false
            silentMouse.TargetPos = nil
            silentMouse.TargetPart = nil
            silentMouse.OriginPos = nil
            silentMouse.Owner = nil
        end
        if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
        if tracerLine then pcall(function() tracerLine:Remove() end) tracerLine = nil end
        if predictDot then pcall(function() predictDot:Remove() end) predictDot = nil end
        clearPinHighlight()
    end)

    refreshUI()
    Core.SetModuleStatus("Aimbot", true, "Đã tải v2 (360° Auto-Lock + Trace Ghim)")
end

return Aimbot
]===]
SOURCES["EnemyESP"] = [===[
--[[
    ZEN HUB - EnemyESP.lua
    Trách nhiệm: Định vị người chơi đối địch (ESP / Map Locator) hiển thị Tên, Khoảng cách, Bounty và trạng thái Ken (Haki Quan Sát).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local EnemyESP = {}

local CONFIG_PATH = "ZenHub/enemy_esp_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 1,
    Enabled = false,
    WholeMap = false,
    MaxDistance = 800,
    IgnoreTeammates = true,
    ShowHighlight = true,
    ShowTracer = false,
}

local function isValidCharacter(model)
    if not model or not model.Parent then
        return false, nil, nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not hum or not root or not root:IsA("BasePart") then
        return false, nil, nil
    end
    if hum.Health <= 0 then
        return false, nil, nil
    end
    return true, hum, root
end

local function isTeammate(localPlr, targetPlr)
    if not localPlr or not targetPlr then
        return false
    end
    local okAlly, isAlly = pcall(function()
        return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
    end)
    if okAlly and isAlly then
        return true
    end
    local t1 = localPlr.Team and localPlr.Team.Name or nil
    local t2 = targetPlr.Team and targetPlr.Team.Name or nil
    if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
        return (t1 == "Marines" and t2 == "Marines")
    end
    if localPlr.Neutral or targetPlr.Neutral then
        return false
    end
    if localPlr.Team ~= nil and targetPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
        return true
    end
    if localPlr.TeamColor ~= nil and targetPlr.TeamColor ~= nil and localPlr.TeamColor == targetPlr.TeamColor then
        return true
    end
    return false
end

local function formatBounty(val)
    local num = tonumber(val)
    if not num then
        return "?"
    end
    if num >= 1000000 then
        return string.format("%.1fM", num / 1000000)
    elseif num >= 1000 then
        return string.format("%.0fK", num / 1000)
    end
    return tostring(math.floor(num))
end

local function readPlayerBounty(plr)
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        local stat = ls:FindFirstChild("Bounty/Honor")
            or ls:FindFirstChild("Bounty")
            or ls:FindFirstChild("Honor")
        if stat and stat:IsA("ValueBase") then
            return formatBounty(stat.Value)
        end
    end
    local attr = plr:GetAttribute("Bounty") or plr:GetAttribute("Honor")
    if attr ~= nil then
        return formatBounty(attr)
    end
    return "?"
end

local function readPlayerLevel(plr)
    local data = plr:FindFirstChild("Data")
    if data then
        local lvl = data:FindFirstChild("Level")
        if lvl and lvl:IsA("ValueBase") and tonumber(lvl.Value) then
            return tostring(math.floor(tonumber(lvl.Value)))
        end
    end
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        local lvl = ls:FindFirstChild("Level")
        if lvl and lvl:IsA("ValueBase") and tonumber(lvl.Value) then
            return tostring(math.floor(tonumber(lvl.Value)))
        end
    end
    local attr = plr:GetAttribute("Level")
    if tonumber(attr) then
        return tostring(math.floor(tonumber(attr)))
    end
    return "?"
end

local function readKenStatus(plr, char)
    local kenOn = (plr:GetAttribute("KenActive") == true)
        or (char and char:GetAttribute("KenActive") == true)
        or (plr:GetAttribute("ObservationActive") == true)
        or (char and char:GetAttribute("ObservationActive") == true)
        or (char and char:FindFirstChild("Ken") ~= nil)

    local dodges = plr:GetAttribute("KenDodgesLeft")
        or (char and char:GetAttribute("KenDodgesLeft"))
        or plr:GetAttribute("DodgesLeft")
        or (char and char:GetAttribute("DodgesLeft"))

    local maxDodges = tonumber(
        plr:GetAttribute("KenMaxDodges")
        or (char and char:GetAttribute("KenMaxDodges"))
    ) or 9

    local kenText = kenOn and "KEN ON" or "KEN OFF"
    if dodges ~= nil and tonumber(dodges) ~= nil then
        return kenOn, string.format("%s • %d/%d", kenText, math.max(0, math.floor(tonumber(dodges))), maxDodges)
    end
    return kenOn, string.format("%s • ?/%d", kenText, maxDodges)
end

function EnemyESP.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local hasDrawing = (type(Drawing) == "table" and type(Drawing.new) == "function")
    local tracked = {} -- [Player] = { Character, Root, Billboard, NameLabel, InfoLabel, Highlight, Tracer }
    local activeCount = 0
    local uiDirty = true

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI ĐỊNH VỊ ĐỊCH (ESP)", "")

    local function refreshUI()
        local modeText = cfg.WholeMap and "Toàn Map" or string.format("%d studs", cfg.MaxDistance)
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format("TRẠNG THÁI ESP: %s (F4)", cfg.Enabled and "BẬT" or "TẮT"),
            string.format(
                "Đang theo dõi: %d đối thủ\nPhạm vi: %s  |  Highlight: %s  |  Tracer: %s",
                activeCount,
                modeText,
                cfg.ShowHighlight and "BẬT" or "TẮT",
                cfg.ShowTracer and "BẬT" or "TẮT"
            )
        )
    end

    local function destroyEntry(plr)
        local entry = tracked[plr]
        if not entry then
            return
        end
        tracked[plr] = nil
        if entry.Billboard then
            pcall(function() entry.Billboard:Destroy() end)
        end
        if entry.Highlight then
            pcall(function() entry.Highlight:Destroy() end)
        end
        if entry.Tracer then
            pcall(function() entry.Tracer:Remove() end)
        end
    end

    local function clearAll()
        local list = {}
        for plr in pairs(tracked) do
            table.insert(list, plr)
        end
        for _, plr in ipairs(list) do
            destroyEntry(plr)
        end
        if activeCount ~= 0 then
            activeCount = 0
            uiDirty = true
        end
    end

    local function createBillboard(adornee)
        local bb = Instance.new("BillboardGui")
        bb.Name = "ZEN_EnemyESP_Tag"
        bb.AlwaysOnTop = true
        bb.MaxDistance = math.huge
        bb.Size = UDim2.fromOffset(170, 40)
        bb.StudsOffset = Vector3.new(0, 3.2, 0)
        bb.Adornee = adornee
        bb.Parent = adornee
        Core.TrackInstance(bb)

        local container = Instance.new("Frame")
        container.Name = "Container"
        container.Size = UDim2.fromScale(1, 1)
        container.BackgroundTransparency = 1
        container.BorderSizePixel = 0
        container.Parent = bb

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Name = "NameLabel"
        nameLbl.Size = UDim2.new(1, 0, 0, 14)
        nameLbl.Position = UDim2.fromOffset(0, 0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextScaled = false
        nameLbl.TextSize = 11
        nameLbl.TextColor3 = Color3.fromRGB(245, 243, 255)
        nameLbl.TextStrokeTransparency = 0.15
        nameLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.Text = ""
        nameLbl.Parent = container

        local bountyLbl = Instance.new("TextLabel")
        bountyLbl.Name = "BountyLabel"
        bountyLbl.Size = UDim2.new(1, 0, 0, 12)
        bountyLbl.Position = UDim2.fromOffset(0, 14)
        bountyLbl.BackgroundTransparency = 1
        bountyLbl.Font = Enum.Font.GothamSemibold
        bountyLbl.TextScaled = false
        bountyLbl.TextSize = 10
        bountyLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
        bountyLbl.TextStrokeTransparency = 0.15
        bountyLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        bountyLbl.TextTruncate = Enum.TextTruncate.AtEnd
        bountyLbl.Text = ""
        bountyLbl.Parent = container

        local kenLbl = Instance.new("TextLabel")
        kenLbl.Name = "KenLabel"
        kenLbl.Size = UDim2.new(1, 0, 0, 12)
        kenLbl.Position = UDim2.fromOffset(0, 26)
        kenLbl.BackgroundTransparency = 1
        kenLbl.Font = Enum.Font.GothamSemibold
        kenLbl.TextScaled = false
        kenLbl.TextSize = 10
        kenLbl.TextColor3 = Color3.fromRGB(0, 229, 255)
        kenLbl.TextStrokeTransparency = 0.15
        kenLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        kenLbl.TextTruncate = Enum.TextTruncate.AtEnd
        kenLbl.Text = ""
        kenLbl.Parent = container

        return bb, nameLbl, bountyLbl, kenLbl
    end

    local function createHighlight(char)
        local hl = Instance.new("Highlight")
        hl.Name = "ZEN_EnemyESP_Highlight"
        hl.Adornee = char
        hl.FillColor = Color3.fromRGB(168, 85, 247)
        hl.OutlineColor = Color3.fromRGB(0, 229, 255)
        hl.FillTransparency = 0.72
        hl.OutlineTransparency = 0.15
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = char
        Core.TrackInstance(hl)
        return hl
    end

    local function createTracer()
        if not hasDrawing then
            return nil
        end
        local ok, line = pcall(Drawing.new, "Line")
        if ok and line then
            line.Color = Color3.fromRGB(0, 229, 255)
            line.Thickness = 1.4
            line.Transparency = 0.8
            line.Visible = false
            return line
        end
        return nil
    end

    -- UI Controls
    local enableToggle = Components.Toggle(tab, Core, "Bật Định Vị Địch (ESP)", "Bật/tắt định vị người chơi đối địch trên bản đồ (phím tắt F4)", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            clearAll()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Định Vị Toàn Map", "Hiển thị tất cả đối thủ trên toàn bản đồ, bỏ qua giới hạn khoảng cách", cfg.WholeMap, function(v)
        cfg.WholeMap = v
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Khoảng Cách Định Vị (studs)", "Khoảng cách tối đa hiển thị ESP khi tắt Định Vị Toàn Map", 100, 5000, cfg.MaxDistance, 50, function(v)
        cfg.MaxDistance = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Bỏ Qua Đồng Đội", "Không hiển thị ESP đối với đồng đội / đồng minh", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Hiện Khung Highlight", "Tô sáng viền và thân nhân vật đối thủ xuyên tường", cfg.ShowHighlight, function(v)
        cfg.ShowHighlight = v
        if not v then
            for _, entry in pairs(tracked) do
                if entry.Highlight then
                    pcall(function() entry.Highlight:Destroy() end)
                    entry.Highlight = nil
                end
            end
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hiện Đường Kẻ (Tracer)", "Vẽ đường kẻ từ màn hình tới vị trí đối thủ", cfg.ShowTracer, function(v)
        cfg.ShowTracer = v
        if not v then
            for _, entry in pairs(tracked) do
                if entry.Tracer then
                    pcall(function() entry.Tracer:Remove() end)
                    entry.Tracer = nil
                end
            end
        end
        saveCfg()
        uiDirty = true
    end)

    -- Hotkey F4
    Core.Connect(UserInputService.InputBegan, function(input)
        if Core.State.Disposed or UserInputService:GetFocusedTextBox() then
            return
        end
        if input.KeyCode == Enum.KeyCode.F4 then
            cfg.Enabled = not cfg.Enabled
            if enableToggle and type(enableToggle.Set) == "function" then
                pcall(function() enableToggle:Set(cfg.Enabled) end)
            end
            if not cfg.Enabled then
                clearAll()
            end
            saveCfg()
            uiDirty = true
        end
    end)

    Core.Connect(Players.PlayerRemoving, function(plr)
        destroyEntry(plr)
    end)

    local lastScanAt = 0
    local lastUiAt = 0

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed then
            return
        end

        local now = os.clock()
        if not cfg.Enabled then
            if next(tracked) ~= nil then
                clearAll()
            end
            if uiDirty and (now - lastUiAt) >= 0.25 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        if (now - lastScanAt) >= 0.15 then
            lastScanAt = now

            local _, _, localRoot = isValidCharacter(localPlr.Character)
            local validPlayers = {}
            local count = 0

            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= localPlr then
                    local skipTeam = cfg.IgnoreTeammates and isTeammate(localPlr, plr)
                    if not skipTeam then
                        local char = plr.Character
                        local alive, _, root = isValidCharacter(char)
                        if alive and root then
                            local dist = localRoot and (localRoot.Position - root.Position).Magnitude or 0
                            local inRange = cfg.WholeMap or (not localRoot) or (dist <= cfg.MaxDistance)
                            if inRange then
                                validPlayers[plr] = true
                                count += 1

                                local entry = tracked[plr]
                                if entry and entry.Character ~= char then
                                    destroyEntry(plr)
                                    entry = nil
                                end

                                if not entry then
                                    local adornee = char:FindFirstChild("Head") or root
                                    if not adornee or not adornee:IsA("BasePart") then
                                        adornee = root
                                    end
                                    local bb, nameLbl, bountyLbl, kenLbl = createBillboard(adornee)
                                    entry = {
                                        Character = char,
                                        Root = root,
                                        Billboard = bb,
                                        NameLabel = nameLbl,
                                        BountyLabel = bountyLbl,
                                        KenLabel = kenLbl,
                                        Highlight = cfg.ShowHighlight and createHighlight(char) or nil,
                                        Tracer = cfg.ShowTracer and createTracer() or nil,
                                    }
                                    tracked[plr] = entry
                                end

                                if cfg.ShowHighlight and (not entry.Highlight or not entry.Highlight.Parent) then
                                    entry.Highlight = createHighlight(char)
                                elseif not cfg.ShowHighlight and entry.Highlight then
                                    pcall(function() entry.Highlight:Destroy() end)
                                    entry.Highlight = nil
                                end

                                if cfg.ShowTracer and not entry.Tracer then
                                    entry.Tracer = createTracer()
                                elseif not cfg.ShowTracer and entry.Tracer then
                                    pcall(function() entry.Tracer:Remove() end)
                                    entry.Tracer = nil
                                end

                                local levelStr = readPlayerLevel(plr)
                                local bountyText = readPlayerBounty(plr)
                                local kenOn, kenText = readKenStatus(plr, char)

                                entry.NameLabel.Text = string.format("%s - %dm - Lv %s", plr.Name, math.floor(dist), levelStr)
                                entry.BountyLabel.Text = bountyText
                                entry.KenLabel.Text = kenText
                                entry.KenLabel.TextColor3 = kenOn
                                    and Color3.fromRGB(250, 204, 21)
                                    or Color3.fromRGB(0, 229, 255)
                            end
                        end
                    end
                end
            end

            local toRemove = {}
            for plr in pairs(tracked) do
                if not validPlayers[plr] then
                    table.insert(toRemove, plr)
                end
            end
            for _, plr in ipairs(toRemove) do
                destroyEntry(plr)
            end

            if count ~= activeCount then
                activeCount = count
                uiDirty = true
            end
        end

        if uiDirty and (now - lastUiAt) >= 0.25 then
            uiDirty = false
            lastUiAt = now
            refreshUI()
        end
    end)

    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed or not cfg.Enabled or not cfg.ShowTracer then
            return
        end
        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end
        local vpSize = cam.ViewportSize
        local fromPos = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.92)

        for _, entry in pairs(tracked) do
            local line = entry.Tracer
            local root = entry.Root
            if line and root and root.Parent then
                local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                if onScreen and vp.Z > 0 then
                    line.From = fromPos
                    line.To = Vector2.new(vp.X, vp.Y)
                    line.Visible = true
                else
                    line.Visible = false
                end
            elseif line then
                line.Visible = false
            end
        end
    end)

    Core.OnCleanup(function()
        clearAll()
    end)

    refreshUI()
    Core.SetModuleStatus("EnemyESP", true, "Đã tải v1 (ESP + Bounty + Ken)")
end

return EnemyESP
]===]

--==================================================================--
--  CORE (rút gọn): kết nối, dọn dẹp, đọc/ghi cấu hình
--==================================================================--
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer

-- dọn bản cũ nếu chạy lại script
if type(getgenv) == "function" and type(getgenv().__TUAN_PRESET_CLEANUP) == "function" then
	pcall(getgenv().__TUAN_PRESET_CLEANUP)
end

local Core = {
	Folder = "ZenHub", -- giữ tên thư mục để Aimbot/ESP đọc lại cấu hình cũ
	State = { Disposed = false, Connections = {}, CleanupCallbacks = {}, OwnedInstances = {}, ModuleStatus = {}, Errors = {} },
}

function Core.LogError(src, err)
	table.insert(Core.State.Errors, { source = tostring(src), message = tostring(err) })
	warn("[TuanPreset][" .. tostring(src) .. "] " .. tostring(err))
end

function Core.SafeCall(src, fn, ...)
	local ok, res = pcall(fn, ...)
	if not ok then
		Core.LogError(src, res)
		return false, res
	end
	return true, res
end

function Core.SetModuleStatus(name, ok, detail)
	Core.State.ModuleStatus[name] = { ok = ok, detail = detail }
end

function Core.Connect(signal, fn)
	if Core.State.Disposed then return nil end
	local c = signal:Connect(fn)
	table.insert(Core.State.Connections, c)
	return c
end

function Core.OnCleanup(fn)
	if type(fn) == "function" then
		table.insert(Core.State.CleanupCallbacks, fn)
	end
end

function Core.TrackInstance(inst)
	if typeof(inst) == "Instance" then
		table.insert(Core.State.OwnedInstances, inst)
	end
	return inst
end

function Core.EnsureFolder()
	if type(isfolder) == "function" and type(makefolder) == "function" then
		if not isfolder(Core.Folder) then pcall(makefolder, Core.Folder) end
		return true
	end
	return false
end

function Core.SafeReadJson(path, fallback)
	Core.EnsureFolder()
	if type(isfile) == "function" and type(readfile) == "function" then
		local okF, exists = pcall(isfile, path)
		if okF and exists then
			local okR, raw = pcall(readfile, path)
			if okR and type(raw) == "string" and #raw > 0 then
				local okD, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
				if okD and type(decoded) == "table" then return true, decoded end
			end
		end
	end
	return false, fallback
end

function Core.SafeWriteJson(path, tbl)
	Core.EnsureFolder()
	if type(writefile) ~= "function" then return false end
	local okE, encoded = pcall(function() return HttpService:JSONEncode(tbl) end)
	if not okE then return false end
	return (pcall(writefile, path, encoded))
end

local gui -- ScreenGui chính

function Core.Cleanup()
	if Core.State.Disposed then return end
	Core.State.Disposed = true
	for _, fn in ipairs(Core.State.CleanupCallbacks) do pcall(fn) end
	for _, c in ipairs(Core.State.Connections) do pcall(function() c:Disconnect() end) end
	for _, i in ipairs(Core.State.OwnedInstances) do pcall(function() i:Destroy() end) end
	if gui then pcall(function() gui:Destroy() end) end
	if type(getgenv) == "function" then getgenv().__TUAN_PRESET_CLEANUP = nil end
end

if type(getgenv) == "function" then
	getgenv().__TUAN_PRESET_CLEANUP = function() Core.Cleanup() end
end

--==================================================================--
--  GIAO DIỆN NEON (tím - xanh, cuộn được, kéo thả được)
--==================================================================--
local THEME = {
	BG = Color3.fromRGB(7, 4, 16),
	Panel = Color3.fromRGB(14, 9, 28),
	Card = Color3.fromRGB(22, 15, 44),
	Off = Color3.fromRGB(52, 44, 84),
	Purple = Color3.fromRGB(168, 85, 247),
	Violet = Color3.fromRGB(99, 102, 241),
	Cyan = Color3.fromRGB(34, 211, 238),
	Text = Color3.fromRGB(244, 240, 255),
	Muted = Color3.fromRGB(152, 146, 190),
}

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(p, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, p) end
local function stroke(p, c, t, tr)
	return make("UIStroke", { Color = c, Thickness = t or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end
local function neon(p, rot)
	return make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME.Purple),
			ColorSequenceKeypoint.new(0.55, THEME.Violet),
			ColorSequenceKeypoint.new(1, THEME.Cyan),
		}),
		Rotation = rot or 0,
	}, p)
end
local function pad(p, t, b, l, r)
	return make("UIPadding", {
		PaddingTop = UDim.new(0, t), PaddingBottom = UDim.new(0, b),
		PaddingLeft = UDim.new(0, l), PaddingRight = UDim.new(0, r),
	}, p)
end
local function text(parent, str, size, color, font, order, widthOffset)
	return make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, widthOffset or 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = str,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = font or Enum.Font.GothamMedium,
		TextSize = size,
		TextColor3 = color or THEME.Text,
		LayoutOrder = order or 0,
	}, parent)
end

local function guiRoot()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok and cg then return cg end
	return lp:WaitForChild("PlayerGui")
end

gui = make("ScreenGui", {
	Name = "TuanPresetPvP",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 1000,
	IgnoreGuiInset = true,
})
if type(syn) == "table" and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, gui) end
local okParent = pcall(function() gui.Parent = guiRoot() end)
if not okParent or not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

-- kéo thả: handle là chỗ cầm, target là thứ được di chuyển; chạm nhẹ (không kéo) thì gọi onClick
local function draggable(handle, target, onClick)
	local dragging, moved, dragStart, startPos = false, false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart, startPos = input.Position, target.Position
		end
	end)
	Core.Connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			if d.Magnitude > 6 then moved = true end
			if moved then
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	Core.Connect(UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and onClick then onClick() end
		end
	end)
end

-- ---------- Tab + các widget ----------
local Tab = {}
Tab.__index = Tab

function Tab:_order()
	self._n = (self._n or 0) + 1
	return self._n
end

local function newCard(tab, clickable, bodyWidthOffset)
	local card = make(clickable and "TextButton" or "Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = THEME.Card,
		BorderSizePixel = 0,
		LayoutOrder = tab:_order(),
	}, tab.Page)
	if clickable then
		card.Text = ""
		card.AutoButtonColor = false
	end
	corner(card, 10)
	stroke(card, THEME.Purple, 1, 0.7)
	pad(card, 9, 9, 12, 12)
	local body = make("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, bodyWidthOffset or 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, card)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, body)
	return card, body
end

local function safe(name, fn, ...)
	if type(fn) ~= "function" then return end
	Core.SafeCall(name, fn, ...)
end

function Tab:AddSection(title)
	local row = make("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = self:_order(),
	}, self.Page)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18),
		Text = string.upper(tostring(title)), Font = Enum.Font.GothamBlack, TextSize = 12,
		TextColor3 = THEME.Cyan, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local line = make("Frame", {
		Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = THEME.Purple, BorderSizePixel = 0,
	}, row)
	neon(line, 0)
	return row
end

function Tab:AddDivider()
	return make("Frame", {
		Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = THEME.Off, BorderSizePixel = 0, LayoutOrder = self:_order(),
	}, self.Page)
end

function Tab:AddLabel(str)
	local _, body = newCard(self, false)
	text(body, tostring(str), 13, THEME.Muted, Enum.Font.Gotham, 1)
end

function Tab:AddParagraph(title, desc)
	local _, body = newCard(self, false)
	local t = text(body, tostring(title or ""), 14, THEME.Text, Enum.Font.GothamBold, 1)
	local d = text(body, tostring(desc or ""), 12, THEME.Muted, Enum.Font.Gotham, 2)
	d.Visible = (desc ~= nil and #tostring(desc) > 0)
	local obj = {}
	function obj:Update(newTitle, newDesc)
		t.Text = tostring(newTitle or "")
		d.Text = tostring(newDesc or "")
		d.Visible = #d.Text > 0
	end
	function obj:SetText(s) t.Text = tostring(s) end
	return obj
end

function Tab:AddButton(title, desc, cb)
	local card, body = newCard(self, true)
	local t = text(body, tostring(title), 14, THEME.Text, Enum.Font.GothamBold, 1)
	t.TextXAlignment = Enum.TextXAlignment.Center
	if desc and #tostring(desc) > 0 then
		local d = text(body, tostring(desc), 12, THEME.Muted, Enum.Font.Gotham, 2)
		d.TextXAlignment = Enum.TextXAlignment.Center
	end
	card.MouseButton1Click:Connect(function() safe("Button:" .. tostring(title), cb) end)
	return card
end

function Tab:AddToggle(title, desc, default, cb)
	local card, body = newCard(self, true, -52)
	text(body, tostring(title), 14, THEME.Text, Enum.Font.GothamBold, 1)
	if desc and #tostring(desc) > 0 then
		text(body, tostring(desc), 12, THEME.Muted, Enum.Font.Gotham, 2)
	end
	local pill = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(42, 22), BackgroundColor3 = THEME.Off, BorderSizePixel = 0,
	}, card)
	corner(pill, 11)
	local pg = neon(pill, 0)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	}, pill)
	corner(knob, 8)

	local value = default == true
	local function paint(v)
		pg.Enabled = v
		pill.BackgroundColor3 = v and Color3.new(1, 1, 1) or THEME.Off
		TweenService:Create(knob, TweenInfo.new(0.14), {
			Position = v and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		}):Play()
	end
	paint(value)
	card.MouseButton1Click:Connect(function()
		value = not value
		paint(value)
		safe("Toggle:" .. tostring(title), cb, value)
	end)
	local obj = {}
	function obj:Set(v) value = v == true paint(value) end -- chỉ đổi hình, không gọi lại callback
	function obj:Get() return value end
	return obj
end

function Tab:AddSlider(title, desc, minV, maxV, default, step, cb)
	local _, body = newCard(self, false)
	step = (step and step > 0) and step or 1
	local function fmt(v)
		if step < 1 then return string.format("%.1f", v) end
		return tostring(math.floor(v + 0.5))
	end
	local head = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1 }, body)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -64, 1, 0), Text = tostring(title),
		Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = THEME.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	local valLabel = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 60, 1, 0), Text = "", Font = Enum.Font.GothamBold, TextSize = 14,
		TextColor3 = THEME.Cyan, TextXAlignment = Enum.TextXAlignment.Right,
	}, head)
	if desc and #tostring(desc) > 0 then
		text(body, tostring(desc), 12, THEME.Muted, Enum.Font.Gotham, 2)
	end
	local hit = make("TextButton", {
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 3,
	}, body)
	local track = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = THEME.Off, BorderSizePixel = 0,
	}, hit)
	corner(track, 3)
	local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
	corner(fill, 3)
	neon(fill, 0)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	}, track)
	corner(knob, 8)
	stroke(knob, THEME.Purple, 2, 0)

	local value = math.clamp(tonumber(default) or minV, minV, maxV)
	local function paint(v)
		local t = (v - minV) / (maxV - minV)
		t = math.clamp(t, 0, 1)
		fill.Size = UDim2.new(t, 0, 1, 0)
		knob.Position = UDim2.new(t, 0, 0.5, 0)
		valLabel.Text = fmt(v)
	end
	paint(value)

	local dragging = false
	local page = self.Page
	local function fromX(x)
		local w = track.AbsoluteSize.X
		if w <= 0 then return end
		local t = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
		local v = minV + t * (maxV - minV)
		v = math.floor(v / step + 0.5) * step
		v = math.clamp(v, minV, maxV)
		v = tonumber(string.format("%.4f", v))
		if v ~= value then
			value = v
			paint(value)
			safe("Slider:" .. tostring(title), cb, value)
		end
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			page.ScrollingEnabled = false -- kéo thanh trượt thì không cuộn trang
			fromX(input.Position.X)
		end
	end)
	Core.Connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	Core.Connect(UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			page.ScrollingEnabled = true
		end
	end)
	local obj = {}
	function obj:Set(v) value = math.clamp(tonumber(v) or value, minV, maxV) paint(value) end
	function obj:Get() return value end
	return obj
end

function Tab:AddDropdown(title, desc, values, default, cb)
	local _, body = newCard(self, false)
	values = values or {}
	local current = default
	if current == nil then current = values[1] end
	local head = make("TextButton", {
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1,
	}, body)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -110, 1, 0), Text = tostring(title),
		Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = THEME.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	local valLabel = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 108, 1, 0), Text = tostring(current) .. "  ▾", Font = Enum.Font.GothamBold, TextSize = 12,
		TextColor3 = THEME.Cyan, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	if desc and #tostring(desc) > 0 then
		text(body, tostring(desc), 12, THEME.Muted, Enum.Font.Gotham, 2)
	end
	local list = make("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false, LayoutOrder = 3,
	}, body)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, list)
	pad(list, 4, 0, 0, 0)
	local buttons = {}
	local function refresh()
		valLabel.Text = tostring(current) .. "  ▾"
		for v, b in pairs(buttons) do
			b.TextColor3 = (v == current) and THEME.Cyan or THEME.Text
			b.BackgroundColor3 = (v == current) and THEME.Off or THEME.Panel
		end
	end
	for i, v in ipairs(values) do
		local b = make("TextButton", {
			Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
			Text = tostring(v), Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = THEME.Text,
			AutoButtonColor = false, LayoutOrder = i, TextXAlignment = Enum.TextXAlignment.Left,
		}, list)
		corner(b, 8)
		pad(b, 0, 0, 10, 10)
		buttons[v] = b
		b.MouseButton1Click:Connect(function()
			current = v
			refresh()
			list.Visible = false
			safe("Dropdown:" .. tostring(title), cb, v)
		end)
	end
	refresh()
	head.MouseButton1Click:Connect(function() list.Visible = not list.Visible end)
	local obj = {}
	function obj:Set(v) current = v refresh() end
	function obj:Get() return current end
	return obj
end

-- ---------- Cửa sổ ----------
local Window = { Tabs = {}, Active = nil }

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
local W = math.clamp(vp.X - 40, 300, 480)
local H = math.clamp(vp.Y - 90, 250, 380)

local main = make("Frame", {
	Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(W, H), BackgroundColor3 = THEME.BG, BorderSizePixel = 0, ClipsDescendants = true,
}, gui)
corner(main, 16)
local mainStroke = stroke(main, Color3.new(1, 1, 1), 2, 0)
neon(mainStroke, 45)

-- tiêu đề: logo TUAN ✕ PRESET ✓ giống ảnh
local header = make("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0 }, main)
local headLine = make("Frame", {
	Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
}, header)
neon(headLine, 0)
make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -70, 0, 30),
	RichText = true, Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	Text = '<font color="#F4F0FF">TUAN</font> <font color="#C084FC">✕</font> <font color="#A78BFA">PRESET</font><font color="#22D3EE"> ✓</font>',
}, header)
make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 34), Size = UDim2.new(1, -70, 0, 16),
	Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = THEME.Violet, TextXAlignment = Enum.TextXAlignment.Left,
	Text = "A L I G H T   M O T I O N   •   PvP",
}, header)
local closeBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = THEME.Card, Text = "—", Font = Enum.Font.GothamBlack, TextSize = 16,
	TextColor3 = THEME.Cyan, AutoButtonColor = false, BorderSizePixel = 0,
}, header)
corner(closeBtn, 10)
stroke(closeBtn, THEME.Purple, 1, 0.5)
draggable(header, main)

-- thanh tab (cuộn ngang được)
local tabBar = make("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 64), Size = UDim2.new(1, -20, 0, 36), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
	ScrollingDirection = Enum.ScrollingDirection.X, ElasticBehavior = Enum.ElasticBehavior.Never,
}, main)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center,
}, tabBar)

local content = make("Frame", {
	Position = UDim2.fromOffset(6, 106), Size = UDim2.new(1, -12, 1, -112), BackgroundTransparency = 1, BorderSizePixel = 0,
}, main)

function Window:Select(tab)
	for _, t in ipairs(self.Tabs) do
		local on = (t == tab)
		t.Page.Visible = on
		t.Bg.Visible = on
		t.Btn.TextColor3 = on and THEME.Text or THEME.Muted
	end
	self.Active = tab
end

function Window:AddTab(name)
	local order = #self.Tabs + 1
	local holder = make("Frame", {
		Size = UDim2.new(0, 0, 0, 32), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = THEME.Card, BorderSizePixel = 0, LayoutOrder = order,
	}, tabBar)
	corner(holder, 10)
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false }, holder)
	corner(bg, 10)
	neon(bg, 20)
	local btn = make("TextButton", {
		Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
		Text = tostring(name), Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = THEME.Muted,
		AutoButtonColor = false, ZIndex = 2,
	}, holder)
	pad(btn, 0, 0, 16, 16)

	local page = make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
		ScrollBarThickness = 4, ScrollBarImageColor3 = THEME.Purple, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never, ScrollingEnabled = true,
	}, content)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, page)
	pad(page, 4, 12, 4, 10)

	local tab = setmetatable({ Page = page, Btn = btn, Bg = bg, _n = 0 }, Tab)
	table.insert(self.Tabs, tab)
	btn.MouseButton1Click:Connect(function() self:Select(tab) end)
	if #self.Tabs == 1 then self:Select(tab) end
	return tab
end

-- nút nổi để mở/ẩn menu (kéo được, chạm để mở)
local function toggleMenu() main.Visible = not main.Visible end
local float = make("TextButton", {
	Name = "Float", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.4, 0),
	Size = UDim2.fromOffset(46, 46), BackgroundColor3 = THEME.BG, Text = "TP", Font = Enum.Font.GothamBlack,
	TextSize = 16, TextColor3 = THEME.Cyan, AutoButtonColor = false, BorderSizePixel = 0,
}, gui)
corner(float, 23)
neon(stroke(float, Color3.new(1, 1, 1), 2, 0), 45)
draggable(float, float, toggleMenu)
closeBtn.MouseButton1Click:Connect(function() main.Visible = false end)
Core.Connect(UserInputService.InputBegan, function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.RightShift or input.KeyCode == Enum.KeyCode.Insert then
		toggleMenu()
	end
end)

--==================================================================--
--  Bộ Components (giữ nguyên chữ ký cũ để Aimbot/ESP chạy nguyên bản)
--==================================================================--
local Components = {}
function Components.Notify() end
function Components.Section(tab, _, title) return tab:AddSection(title) end
function Components.Divider(tab) return tab:AddDivider() end
function Components.Label(tab, _, str) return tab:AddLabel(str) end
function Components.Paragraph(tab, _, title, desc) return tab:AddParagraph(title, desc) end
function Components.UpdateParagraph(p, _, title, desc)
	if p and type(p.Update) == "function" then p:Update(title, desc) end
end
function Components.Button(tab, _, title, desc, cb) return tab:AddButton(title, desc, cb) end
function Components.Toggle(tab, _, title, desc, default, cb) return tab:AddToggle(title, desc, default, cb) end
function Components.Dropdown(tab, _, title, desc, values, default, cb) return tab:AddDropdown(title, desc, values, default, cb) end
function Components.Slider(tab, _, title, desc, minV, maxV, default, step, cb)
	return tab:AddSlider(title, desc, minV, maxV, default, step, cb)
end

--==================================================================--
--  Nạp module Aimbot / ESP (nguyên bản)
--==================================================================--
local CACHE = {}
local function loadModule(name)
	if CACHE[name] ~= nil then return CACHE[name] end
	local src = SOURCES[name]
	if not src then return nil end
	if type(loadstring) ~= "function" then
		error("Executor không hỗ trợ loadstring, không nạp được module " .. tostring(name))
	end
	local fn, err = loadstring(src, "@TuanPreset/" .. tostring(name))
	if not fn then error("Lỗi biên dịch [" .. tostring(name) .. "]: " .. tostring(err)) end
	local res = fn()
	CACHE[name] = res
	return res
end


--==================================================================--
--  Hook Silent Aim (trích từ module AutoCombo gốc): bẻ Mouse.Hit/Target về địch khi Aimbot khóa mục tiêu
--==================================================================--
local function installSilentHook()
	local Workspace = game:GetService("Workspace")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local genv = type(getgenv) == "function" and getgenv() or {}
	genv.__ZEN_SILENT_MOUSE = genv.__ZEN_SILENT_MOUSE or {
		Active = false, TargetPos = nil, TargetPart = nil, OriginPos = nil, Owner = nil,
	}
	local silentMouse = genv.__ZEN_SILENT_MOUSE

	local okMouseMod, bfMouseTable = pcall(function()
		local mod = ReplicatedStorage:FindFirstChild("Mouse")
		if mod and mod:IsA("ModuleScript") then return require(mod) end
		return nil
	end)
	if not okMouseMod or type(bfMouseTable) ~= "table" then bfMouseTable = nil end

	local function buildAimCFrame(aimPos, originPos)
		if originPos then
			local dir = aimPos - originPos
			if dir.Magnitude > 0.05 then
				return CFrame.lookAt(aimPos, aimPos + dir.Unit)
			end
		end
		return CFrame.new(aimPos)
	end

	-- hook updateMouse của ReplicatedStorage.Mouse
	if bfMouseTable and not genv.__ZEN_MOUSE_HOOK_INSTALLED and type(filtergc) == "function" and type(hookfunction) == "function" then
		local targetUpdateFn = nil
		local okAll, allFuncs = pcall(filtergc, "function", {}, false)
		if okAll and type(allFuncs) == "table" then
			for _, f in ipairs(allFuncs) do
				if typeof(f) == "function" then
					local info = debug.getinfo(f)
					if info and info.source and tostring(info.source):find("Mouse", 1, true) and type(debug.getupvalues) == "function" then
						for _, u in pairs(debug.getupvalues(f)) do
							if typeof(u) == "function" then
								local uInfo = debug.getinfo(u)
								if uInfo and uInfo.name == "updateMouse" then
									targetUpdateFn = u
									break
								end
							end
						end
					end
				end
				if targetUpdateFn then break end
			end
		end
		if not targetUpdateFn then
			local okFallback, fn = pcall(filtergc, "function", { Name = "updateMouse" }, true)
			if okFallback and type(fn) == "function" then targetUpdateFn = fn end
		end
		if targetUpdateFn then
			if type(isfunctionhooked) == "function" and isfunctionhooked(targetUpdateFn) and type(restorefunction) == "function" then
				pcall(restorefunction, targetUpdateFn)
			end
			local origUpdateMouse
			local okHook = pcall(function()
				origUpdateMouse = hookfunction(targetUpdateFn, function(...)
					origUpdateMouse(...)
					if silentMouse.Active and silentMouse.TargetPos then
						bfMouseTable.Hit = buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
						if silentMouse.TargetPart and silentMouse.TargetPart.Parent then
							bfMouseTable.Target = silentMouse.TargetPart
						end
					end
				end)
			end)
			if okHook then
				genv.__ZEN_MOUSE_HOOK_INSTALLED = true
				genv.__ZEN_MOUSE_HOOK_FN = targetUpdateFn
			end
		end
	end

	if bfMouseTable and genv.__ZEN_BF_MOUSE_PROXY then
		pcall(setmetatable, bfMouseTable, nil)
		genv.__ZEN_BF_MOUSE_PROXY = nil
	end

	-- hook __index của LocalPlayer:GetMouse()
	local localMouse = lp:GetMouse()
	genv.__ZEN_INDEX_HANDLER = function(self, key)
		if not silentMouse.Active or not silentMouse.TargetPos or not rawequal(self, localMouse) then
			return nil
		end
		if key == "Hit" then
			return buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
		elseif key == "Target" and silentMouse.TargetPart and silentMouse.TargetPart.Parent then
			return silentMouse.TargetPart
		elseif key == "Origin" and silentMouse.OriginPos then
			return buildAimCFrame(silentMouse.OriginPos, silentMouse.TargetPos)
		elseif key == "UnitRay" then
			local cam2 = Workspace.CurrentCamera
			local orig = (cam2 and cam2.CFrame.Position) or silentMouse.OriginPos or Vector3.zero
			local dir = silentMouse.TargetPos - orig
			if dir.Magnitude > 0.05 then
				return Ray.new(orig, dir.Unit)
			end
		end
		return nil
	end

	if not genv.__ZEN_MOUSE_METAHOOK_INSTALLED and type(hookmetamethod) == "function" and type(checkcaller) == "function" then
		local origIndex
		local okMeta = pcall(function()
			origIndex = hookmetamethod(game, "__index", function(self, key)
				if silentMouse.Active and not checkcaller() and genv.__ZEN_INDEX_HANDLER then
					local override = genv.__ZEN_INDEX_HANDLER(self, key)
					if override ~= nil then return override end
				end
				return origIndex(self, key)
			end)
		end)
		if okMeta then genv.__ZEN_MOUSE_METAHOOK_INSTALLED = true end
	end

	pcall(function() RunService:UnbindFromRenderStep("ZEN_SilentAimPost") end)
	RunService:BindToRenderStep("ZEN_SilentAimPost", Enum.RenderPriority.Last.Value + 5, function()
		if Core.State.Disposed then return end
		if silentMouse.Active and silentMouse.TargetPos and bfMouseTable then
			bfMouseTable.Hit = buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
			if silentMouse.TargetPart and silentMouse.TargetPart.Parent then
				bfMouseTable.Target = silentMouse.TargetPart
			end
		end
	end)

	Core.OnCleanup(function()
		silentMouse.Active = false
		silentMouse.TargetPos = nil
		silentMouse.TargetPart = nil
		pcall(function() RunService:UnbindFromRenderStep("ZEN_SilentAimPost") end)
	end)
end

local okHook, hookErr = pcall(installSilentHook)
if not okHook then Core.LogError("SilentHook", hookErr) end

local ctx = { Core = Core, Components = Components, Library = nil, Window = Window }

local tabAim = Window:AddTab("Aimbot")
local tabEsp = Window:AddTab("ESP")
local tabMove = Window:AddTab("Chạy / Nhảy")

local okAim, Aimbot = pcall(loadModule, "Aimbot")
if okAim and type(Aimbot) == "table" and type(Aimbot.Build) == "function" then
	Core.SafeCall("Aimbot.Build", Aimbot.Build, tabAim, ctx)
else
	tabAim:AddLabel("Không nạp được Aimbot: " .. tostring(Aimbot))
end

local okEsp, EnemyESP = pcall(loadModule, "EnemyESP")
if okEsp and type(EnemyESP) == "table" and type(EnemyESP.Build) == "function" then
	Core.SafeCall("EnemyESP.Build", EnemyESP.Build, tabEsp, ctx)
else
	tabEsp:AddLabel("Không nạp được ESP: " .. tostring(EnemyESP))
end

--==================================================================--
--  Chạy nhanh + Nhảy cao
--==================================================================--
local Move = { SpeedOn = false, Speed = 50, JumpOn = false, Jump = 100 }
local saved = { hum = nil, walk = nil, jump = nil, useJump = nil }

local function getHum()
	local c = lp.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function restoreSpeed(h)
	if h and saved.hum == h and saved.walk then h.WalkSpeed = saved.walk end
	if saved.hum == h then saved.walk = nil end
end
local function restoreJump(h)
	if h and saved.hum == h and saved.jump then
		pcall(function()
			h.UseJumpPower = saved.useJump ~= false
			h.JumpPower = saved.jump
		end)
	end
	if saved.hum == h then saved.jump, saved.useJump = nil, nil end
end

Core.Connect(RunService.Heartbeat, function()
	local h = getHum()
	if not h then return end
	if saved.hum ~= h then
		saved = { hum = h, walk = nil, jump = nil, useJump = nil } -- nhân vật mới (hồi sinh)
	end
	if Move.SpeedOn then
		if saved.walk == nil then saved.walk = h.WalkSpeed end
		if h.WalkSpeed ~= Move.Speed then h.WalkSpeed = Move.Speed end
	end
	if Move.JumpOn then
		if saved.jump == nil then
			saved.jump = h.JumpPower
			saved.useJump = h.UseJumpPower
		end
		pcall(function()
			if not h.UseJumpPower then h.UseJumpPower = true end
			if h.JumpPower ~= Move.Jump then h.JumpPower = Move.Jump end
		end)
	end
end)

Core.OnCleanup(function()
	local h = getHum()
	restoreSpeed(h)
	restoreJump(h)
end)

Components.Section(tabMove, Core, "Chạy nhanh")
Components.Toggle(tabMove, Core, "Bật chạy nhanh", "Tăng tốc độ di chuyển (WalkSpeed)", false, function(v)
	Move.SpeedOn = v
	if not v then restoreSpeed(getHum()) end
end)
Components.Slider(tabMove, Core, "Tốc độ chạy", "Mặc định của game là khoảng 16. Đặt vừa phải để đỡ bị phát hiện", 16, 300, Move.Speed, 1, function(v)
	Move.Speed = v
end)

Components.Section(tabMove, Core, "Nhảy cao")
Components.Toggle(tabMove, Core, "Bật nhảy cao", "Tăng lực nhảy (JumpPower)", false, function(v)
	Move.JumpOn = v
	if not v then restoreJump(getHum()) end
end)
Components.Slider(tabMove, Core, "Lực nhảy", "Mặc định của game là khoảng 50", 50, 400, Move.Jump, 5, function(v)
	Move.Jump = v
end)

Components.Section(tabMove, Core, "Menu")
Components.Label(tabMove, Core, "Ẩn/hiện menu: nút TP nổi (kéo được) hoặc phím RightShift / Insert.  Aimbot: F8  •  ESP: F4")
Components.Button(tabMove, Core, "Tắt hẳn script", "Dọn dẹp mọi thứ và đóng menu", function()
	Core.Cleanup()
end)

Core.SetModuleStatus("TuanPreset", true, "Đã tải")
return Core
