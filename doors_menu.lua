--// DOORS MENU (Delta X friendly) - Fullbright / Door ESP Box / Key ESP / Anti Rush+Ambush
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")

local lp = Players.LocalPlayer

--================= CONFIG =================--
local DANGER_RADIUS = 150   -- studs: Rush/Ambush tới gần mức này mới chui tủ
local FLY_HEIGHT    = 150   -- cao hơn vị trí đứng bao nhiêu (nóc nhà)
local MAX_HOLD      = 120   -- giới hạn an toàn ở trên cao
local AFTER_GONE    = 1.5   -- chờ thêm sau khi quái biến mất
local HOLD_TIME     = 10    -- giây ở trên cao
local UP_TIME       = 2.5   -- bay lên từ từ (giây)
local DOWN_TIME     = 2.5   -- bay xuống từ từ (giây)
local DANGER_NAMES  = { RushMoving = true, AmbushMoving = true }

--================= STATE =================--
local S = { Fullbright = false, DoorESP = false, KeyESP = false, AntiDanger = false, Speed = false, AutoPickup = false, Seek = false, HideFirst = false, AntiEnt = false, LeverESP = false, BookESP = false, FigureESP = false, AutoCode = false }
local conns, espObjs = {}, {}

--================= UI =================--
local parentGui = (gethui and gethui()) or game:GetService("CoreGui")
pcall(function() if parentGui:FindFirstChild("DoorsMenu") then parentGui.DoorsMenu:Destroy() end end)

local gui = Instance.new("ScreenGui")
gui.Name = "DoorsMenu"
gui.ResetOnSpawn = false
gui.Parent = parentGui

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.fromOffset(210, 250)
frame.Position = UDim2.new(0, 20, 0.3, 0)
frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
frame.BorderSizePixel = 0
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel", frame)
title.Size = UDim2.new(1, -40, 0, 30)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "DOORS MENU"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left

local mini = Instance.new("TextButton", frame)
mini.Size = UDim2.fromOffset(30, 26)
mini.Position = UDim2.new(1, -34, 0, 2)
mini.Text = "-"
mini.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
mini.TextColor3 = Color3.new(1, 1, 1)
mini.Font = Enum.Font.GothamBold
mini.TextSize = 16
Instance.new("UICorner", mini)

local list = Instance.new("ScrollingFrame", frame)
list.Size = UDim2.new(1, -16, 1, -40)
list.Position = UDim2.fromOffset(8, 34)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 4
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new(0, 0, 0, 0)
list.ScrollingEnabled = true
local layout = Instance.new("UIListLayout", list)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 6)

local minimized = false
mini.MouseButton1Click:Connect(function()
	minimized = not minimized
	list.Visible = not minimized
	frame.Size = minimized and UDim2.fromOffset(210, 32) or UDim2.fromOffset(210, 250)
	mini.Text = minimized and "+" or "-"
end)

-- drag
do
	local dragging, startPos, startInput
	title.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startPos, startInput = true, frame.Position, i.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
end

local order = 0
local function addToggle(name, key, callback)
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 34)
	b.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 14
	b.Text = name .. ": OFF"
	Instance.new("UICorner", b)
	b.MouseButton1Click:Connect(function()
		S[key] = not S[key]
		b.Text = name .. (S[key] and ": ON" or ": OFF")
		b.BackgroundColor3 = S[key] and Color3.fromRGB(30, 90, 40) or Color3.fromRGB(60, 30, 30)
		callback(S[key])
	end)
end


-- khung hiển thị trạng thái (để báo lỗi)
local dbgLabel = Instance.new("TextLabel", list)
dbgLabel.LayoutOrder = 1000
dbgLabel.Size = UDim2.new(1, 0, 0, 60)
dbgLabel.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
dbgLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
dbgLabel.Font = Enum.Font.Code
dbgLabel.TextSize = 11
dbgLabel.TextWrapped = true
dbgLabel.TextXAlignment = Enum.TextXAlignment.Left
dbgLabel.TextYAlignment = Enum.TextYAlignment.Top
dbgLabel.Text = "Trạng thái: -"
Instance.new("UICorner", dbgLabel)
local function setDebug(t) dbgLabel.Text = "Trạng thái: " .. tostring(t) end

--================= FULLBRIGHT =================--
local origLight = {
	Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
	GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
}
local fbConn
local function setFullbright(on)
	if fbConn then fbConn:Disconnect() fbConn = nil end
	if on then
		fbConn = RunService.RenderStepped:Connect(function()
			Lighting.Brightness = 3
			Lighting.ClockTime = 14
			Lighting.FogEnd = 1e9
			Lighting.FogStart = 1e9
			Lighting.GlobalShadows = false
			Lighting.Ambient = Color3.new(1, 1, 1)
			Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
			for _, v in ipairs(Lighting:GetChildren()) do
				if v:IsA("Atmosphere") then v.Density = 0 end
			end
		end)
	else
		for k, v in pairs(origLight) do Lighting[k] = v end
	end
end

--================= ESP =================--
local function clearESP(kind)
	for inst, data in pairs(espObjs) do
		if data.kind == kind then
			for _, o in ipairs(data.objs) do pcall(function() o:Destroy() end) end
			espObjs[inst] = nil
		end
	end
end

local function makeLabel(adornee, text, color, offset)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = adornee
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(100, 24)
	bb.StudsOffset = offset or Vector3.new(0, 0, 0)
	bb.Parent = gui
	local t = Instance.new("TextLabel", bb)
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Font = Enum.Font.GothamBold
	t.TextSize = 14
	return bb
end

-- Door ESP: box đúng kích thước part "Door" + tên "Door N"
local function addDoor(part)
	if espObjs[part] then return end
	local room = part.Parent and part.Parent.Parent
	local n = room and tonumber(room.Name)
	local box = Instance.new("BoxHandleAdornment")
	box.Adornee = part
	box.Size = part.Size
	box.AlwaysOnTop = true
	box.ZIndex = 5
	box.Transparency = 0.6
	box.Color3 = Color3.fromRGB(0, 170, 255)
	box.Parent = gui
	local lbl = makeLabel(part, "Door " .. tostring(n and n + 1 or "?"), Color3.fromRGB(0, 200, 255), Vector3.new(0, part.Size.Y / 2 + 1, 0))
	espObjs[part] = { kind = "door", objs = { box, lbl } }
	part.AncestryChanged:Connect(function()
		if not part:IsDescendantOf(workspace) and espObjs[part] then
			for _, o in ipairs(espObjs[part].objs) do pcall(function() o:Destroy() end) end
			espObjs[part] = nil
		end
	end)
end

-- Key ESP: chỉ hiện tên "Key", không box
local function addKey(model)
	if espObjs[model] then return end
	local adornee = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart", true)
	if not adornee then return end
	local lbl = makeLabel(adornee, "Key", Color3.fromRGB(255, 220, 0), Vector3.new(0, 1.5, 0))
	espObjs[model] = { kind = "key", objs = { lbl } }
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) and espObjs[model] then
			for _, o in ipairs(espObjs[model].objs) do pcall(function() o:Destroy() end) end
			espObjs[model] = nil
		end
	end)
end

-- ESP chữ đơn giản (cần gạt, sách)
local function addTextESP(inst, kind, text, color)
	if espObjs[inst] then return end
	local adornee = inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
	if not adornee then return end
	local lbl = makeLabel(adornee, text, color, Vector3.new(0, 1.5, 0))
	espObjs[inst] = { kind = kind, objs = { lbl } }
	inst.AncestryChanged:Connect(function()
		if not inst:IsDescendantOf(workspace) and espObjs[inst] then
			for _, o in ipairs(espObjs[inst].objs) do pcall(function() o:Destroy() end) end
			espObjs[inst] = nil
		end
	end)
end

-- ESP Figure: viền sáng + tên + khoảng cách
local function addFigure(m)
	if espObjs[m] then return end
	local root = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if not root then return end
	local red = Color3.fromRGB(255, 60, 60)
	local hl = Instance.new("Highlight")
	hl.Adornee = m
	hl.FillColor = red
	hl.OutlineColor = red
	hl.FillTransparency = 0.6
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gui
	local lbl = makeLabel(root, "Figure", red, Vector3.new(0, 4, 0))
	local tl = lbl:FindFirstChildOfClass("TextLabel")
	espObjs[m] = { kind = "figure", objs = { hl, lbl } }
	task.spawn(function()
		while espObjs[m] and m:IsDescendantOf(workspace) do
			local r = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			if r and tl then tl.Text = "Figure [" .. math.floor((root.Position - r.Position).Magnitude) .. "m]" end
			task.wait(0.2)
		end
	end)
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) and espObjs[m] then
			for _, o in ipairs(espObjs[m].objs) do pcall(function() o:Destroy() end) end
			espObjs[m] = nil
		end
	end)
end

local function isDoorPart(i)
	return i:IsA("BasePart") and i.Name == "Door" and i.Parent and i.Parent:IsA("Model") and i.Parent.Name == "Door"
		and i.Parent.Parent and i.Parent.Parent.Parent == workspace:FindFirstChild("CurrentRooms")
end

local function scan(inst)
	if S.DoorESP and isDoorPart(inst) then addDoor(inst) end
	if S.KeyESP and inst.Name == "KeyObtain" then addKey(inst) end
	if S.LeverESP and inst.Name == "LeverForGate" then addTextESP(inst, "lever", "Lever", Color3.fromRGB(255, 140, 0)) end
	if S.BookESP and inst.Name == "LiveHintBook" then addTextESP(inst, "book", "Book", Color3.fromRGB(120, 255, 120)) end
	if S.FigureESP and inst:IsA("Model") and (inst.Name == "FigureRagdoll" or inst.Name == "Figure") then addFigure(inst) end
end

local rooms = workspace:WaitForChild("CurrentRooms", 30)
local descConn
local function ensureScan()
	if descConn or not rooms then return end
	for _, d in ipairs(rooms:GetDescendants()) do scan(d) end
	descConn = rooms.DescendantAdded:Connect(function(d)
		task.wait(0.2)
		scan(d)
	end)
end
local function maybeStopScan()
	if not S.DoorESP and not S.KeyESP and not S.LeverESP and not S.BookESP and not S.FigureESP and descConn then descConn:Disconnect() descConn = nil end
end

--================= ANTI RUSH / AMBUSH =================--
local busy = false
local noclipConn

local function setNoclip(on)
	if noclipConn then noclipConn:Disconnect() noclipConn = nil end
	if on then
		noclipConn = RunService.Stepped:Connect(function()
			local c = lp.Character
			if c then
				for _, p in ipairs(c:GetDescendants()) do
					if p:IsA("BasePart") then p.CanCollide = false end
				end
			end
		end)
	end
end

local function nearestDanger(pos)
	for _, m in ipairs(workspace:GetChildren()) do
		if DANGER_NAMES[m.Name] and m:IsA("Model") then
			local ok, p = pcall(function() return m:GetPivot().Position end)
			if ok and (p - pos).Magnitude <= DANGER_RADIUS then return m end
		end
	end
end

local function anyDanger()
	for _, m in ipairs(workspace:GetChildren()) do
		if DANGER_NAMES[m.Name] then return true end
	end
	return false
end

-- ===== TRỐN VÀO TỦ / GIƯỜNG =====
local HIDE_SEARCH = 1000 -- tìm chỗ trốn trong toàn bộ các phòng đang tải

local function hidePos(pp)
	local p = pp.Parent
	if p:IsA("Attachment") then return p.WorldPosition end
	if p:IsA("BasePart") then return p.Position end
	local m = pp:FindFirstAncestorOfClass("Model")
	return m and m:GetPivot().Position
end

local function isHidePrompt(d)
	if not d:IsA("ProximityPrompt") then return false end
	local n, a = d.Name:lower(), d.ActionText:lower()
	return n:find("hide") ~= nil or a:find("hide") ~= nil
end

local function findHideSpot(from, tried)
	if not rooms then return end
	local best, bestD
	for _, d in ipairs(rooms:GetDescendants()) do
		if isHidePrompt(d) and d.Enabled and not (tried and tried[d]) then
			local pos = hidePos(d)
			if pos then
				local dist = (pos - from).Magnitude
				if dist <= HIDE_SEARCH and (not bestD or dist < bestD) then best, bestD = d, dist end
			end
		end
	end
	return best
end

local function isHidden(char, pp)
	return char:GetAttribute("Hiding") == true or not pp.Enabled
end

local function fire(pp)
	pcall(function() pp.RequiresLineOfSight = false end)
	pcall(function() pp.MaxActivationDistance = math.max(pp.MaxActivationDistance, 25) end)
	if fireproximityprompt then
		pcall(function() fireproximityprompt(pp) end)
	else
		pcall(function() pp:InputHoldBegin() task.wait(pp.HoldDuration + 0.05) pp:InputHoldEnd() end)
	end
end

-- liệt kê các loại prompt có trong phòng (để biết tên thật của nút trốn)
local function listPrompts()
	local seen, out = {}, {}
	if rooms then
		for _, d in ipairs(rooms:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				local k = d.Name .. "/" .. d.ActionText
				if not seen[k] then seen[k] = true out[#out + 1] = k end
			end
		end
	end
	return table.concat(out, ", ", 1, math.min(#out, 6))
end

-- bay tới tủ/giường gần nhất, bấm trốn, chờ quái biến mất, thoát ra rồi bay về toạ độ cũ
-- trả về true nếu đã trốn được, false nếu không trốn được (để dùng cách dự phòng)
local FLY_SPEED = 70  -- studs/giây khi bay tới tủ (cao quá sẽ bị game kéo giật lại)

local function tryHide(char, root, hum, testMode)
	local origCF = root.CFrame

	local function flyTo(cf)
		local start, t = root.CFrame, 0
		local dist = (cf.Position - start.Position).Magnitude
		local time = math.clamp(dist / FLY_SPEED, 0.3, 8)
		while t < time and root.Parent do
			t += RunService.Heartbeat:Wait()
			root.CFrame = start:Lerp(cf, math.min(t / time, 1))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end
	local function restore()
		hum.PlatformStand = false
		setNoclip(false)
	end

	local pp, ok
	local tried = {}
	for i = 1, 3 do
		pp = findHideSpot(root.Position, tried)
		if not pp then
			if i == 1 then setDebug("KHÔNG thấy chỗ trốn. Prompt có: " .. listPrompts()) end
			break
		end
		tried[pp] = true
		local pos = hidePos(pp)
		local away = Vector3.new(origCF.Position.X - pos.X, 0, origCF.Position.Z - pos.Z)
		away = away.Magnitude > 0.1 and away.Unit * 3 or Vector3.new(0, 0, 3)
		setDebug("bay tới chỗ " .. i .. ": " .. (pp.Parent and pp.Parent.Name or "?") .. " [" .. pp.Name .. "/" .. pp.ActionText .. "]")

		setNoclip(true)
		hum.PlatformStand = true
		flyTo(CFrame.new(pos + away + Vector3.new(0, 0.5, 0), pos))
		hum.PlatformStand = false -- đứng lại bình thường để bấm trốn

		for _ = 1, 3 do
			task.wait(0.15)
			fire(pp)
			task.wait(0.4)
			if isHidden(char, pp) then ok = true break end
		end
		if ok then break end
		setDebug("chỗ " .. i .. " bấm rồi nhưng chưa trốn được (Hiding=" .. tostring(char:GetAttribute("Hiding")) .. ", Enabled=" .. tostring(pp.Enabled) .. ")")
	end
	if not ok then restore() return false end
	setDebug("ĐÃ TRỐN - chờ Rush/Ambush biến mất")

	local t0, goneSince = os.clock(), nil
	while hum.Health > 0 and os.clock() - t0 < MAX_HOLD do
		if testMode then
			if os.clock() - t0 >= 3 then break end
		else
			if not S.AntiDanger then break end
			if anyDanger() then
				goneSince = nil
			else
				goneSince = goneSince or os.clock()
				if os.clock() - goneSince >= AFTER_GONE then break end
			end
		end
		task.wait(0.1)
	end

	-- thoát ra
	for _ = 1, 4 do
		if not (char:GetAttribute("Hiding") == true) and pp.Enabled then break end
		hum.Jump = true
		fire(pp)
		task.wait(0.4)
	end
	task.wait(0.3)

	-- bay về toạ độ ban đầu
	setNoclip(true)
	hum.PlatformStand = true
	flyTo(origCF)
	root.CFrame = origCF
	root.AssemblyLinearVelocity = Vector3.zero
	restore()
	setDebug("đã thoát tủ và về chỗ cũ")
	return true
end

local function escape()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	busy = true

	-- ưu tiên: bay tới tủ/giường gần nhất và bấm trốn
	do
		local done = false
		pcall(function() done = tryHide(char, root, hum) end)
		if done then
			task.wait(0.3)
			busy = false
			return
		end
		hum.PlatformStand = false
	end

	-- dự phòng (không có chỗ trốn): bay lên nóc nhà
	local origCF = root.CFrame
	local upCF = origCF + Vector3.new(0, FLY_HEIGHT, 0)

	local function freeze()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	-- trả về true nếu bị ngắt giữa chừng (abortFn trả về true)
	local function moveTo(cf, time, abortFn)
		local start, t = root.CFrame, 0
		while t < time and root.Parent do
			t += RunService.Heartbeat:Wait()
			root.CFrame = start:Lerp(cf, math.min(t / time, 1))
			freeze()
			if abortFn and abortFn() then return true end
		end
		return false
	end

	setNoclip(true)
	hum.PlatformStand = true

	local t0 = os.clock()
	local interrupted
	repeat
		interrupted = false
		-- 1) bay lên nóc nhà từ từ
		moveTo(upCF, UP_TIME)

		-- 2) chờ trên cao tới khi Rush/Ambush biến mất hoàn toàn
		local goneSince
		while root.Parent and S.AntiDanger and hum.Health > 0 do
			if os.clock() - t0 >= MAX_HOLD then break end
			if anyDanger() then
				goneSince = nil
			else
				goneSince = goneSince or os.clock()
				if os.clock() - goneSince >= AFTER_GONE then break end
			end
			root.CFrame = upCF
			freeze()
			RunService.Heartbeat:Wait()
		end

		-- 3) bay xuống; nếu quái xuất hiện lại trong lúc xuống thì bay lên lại
		if root.Parent and hum.Health > 0 then
			interrupted = moveTo(origCF, DOWN_TIME, anyDanger)
		end
	until not interrupted or not S.AntiDanger or os.clock() - t0 >= MAX_HOLD

	if root.Parent then
		root.CFrame = origCF
		freeze()
	end
	hum.PlatformStand = false
	setNoclip(false)
	task.wait(0.3)
	busy = false
end

local dangerLoop, dangerAdded
local function trigger()
	if busy or not S.AntiDanger then return end
	local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	if root and nearestDanger(root.Position) then
		task.spawn(escape)
	end
end

local function setAnti(on)
	if dangerLoop then dangerLoop:Disconnect() dangerLoop = nil end
	if dangerAdded then dangerAdded:Disconnect() dangerAdded = nil end
	if on then
		-- phản ứng ngay khi quái vừa xuất hiện
		dangerAdded = workspace.ChildAdded:Connect(function(c)
			if DANGER_NAMES[c.Name] then task.wait() trigger() end
		end)
		-- kiểm tra liên tục mỗi frame (dự phòng)
		dangerLoop = RunService.Heartbeat:Connect(trigger)
	end
end

--================= SPEED =================--
local speedValue = 24
local SEEK_SPEED = 20 -- tốc độ tối đa khi chạy Seek (chỉnh bằng nút trên menu)
local seekCurrent = 16 -- tốc độ hiện tại, tăng dần để game không nghi ngờ
local seekActive = false
local speedConn
local function setSpeed(on)
	if speedConn then speedConn:Disconnect() speedConn = nil end
	if on then
		speedConn = RunService.Heartbeat:Connect(function()
			local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
			if h and not busy then h.WalkSpeed = seekActive and seekCurrent or speedValue end
		end)
	else
		local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if h then h.WalkSpeed = 16 end
	end
end

--================= AUTO PICKUP =================--
local PICKUP_RANGE = 20 -- studs
local TAKE_TEXT = { Collect = true, Take = true, ["Pick up"] = true, Grab = true, Loot = true }
local LOOT = {
	KeyObtain = true, GoldPile = true, Lighter = true, Flashlight = true, Vitamins = true, Bandage = true,
	Lockpicks = true, Battery = true, Candle = true, Crucifix = true, SkeletonKey = true, Smoothie = true,
	Candy = true, Compass = true, Shears = true, LiveHintBook = true, LiveBreakerPolePickup = true,
}
local prompts = {}
local pickupScanConn

local function isLoot(pp)
	if not pp.Enabled then return false end
	if TAKE_TEXT[pp.ActionText] then return true end
	local m = pp:FindFirstAncestorOfClass("Model")
	return (m and LOOT[m.Name]) or (pp.Parent and LOOT[pp.Parent.Name]) or false
end

local function promptPos(pp)
	local p = pp.Parent
	if p:IsA("Attachment") then return p.WorldPosition end
	if p:IsA("BasePart") then return p.Position end
	local m = pp:FindFirstAncestorOfClass("Model")
	return m and m:GetPivot().Position
end

local pickupLoop
local function setPickup(on)
	if pickupLoop then pickupLoop:Disconnect() pickupLoop = nil end
	if pickupScanConn then pickupScanConn:Disconnect() pickupScanConn = nil end
	if not on or not rooms then return end

	prompts = {}
	for _, d in ipairs(rooms:GetDescendants()) do
		if d:IsA("ProximityPrompt") then prompts[d] = true end
	end
	pickupScanConn = rooms.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then prompts[d] = true end
	end)

	local acc = 0
	pickupLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.3 or busy then return end
		acc = 0
		local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		for pp in pairs(prompts) do
			if not pp.Parent or not pp:IsDescendantOf(workspace) then
				prompts[pp] = nil
			elseif isLoot(pp) then
				local pos = promptPos(pp)
				if pos and (pos - root.Position).Magnitude <= math.min(PICKUP_RANGE, pp.MaxActivationDistance + 5) then
					pcall(function()
						if fireproximityprompt then
							fireproximityprompt(pp)
						else
							pp:InputHoldBegin() task.wait(pp.HoldDuration + 0.05) pp:InputHoldEnd()
						end
					end)
				end
			end
		end
	end)
end

--================= ANTI SCREECH / HALT =================--
local RS = game:GetService("ReplicatedStorage")
local antiConns = {}

local function handleScreech(m)
	task.wait(0.1)
	-- báo cho server là đã "bắt" được Screech
	pcall(function()
		local rf = RS:FindFirstChild("RemotesFolder")
		local r = rf and rf:FindFirstChild("Screech")
		if r then r:FireServer(true) end
	end)
	task.wait(0.4)
	pcall(function() m:Destroy() end)
	setDebug("Anti Screech: đã xử lý")
end

local function handleHalt(m)
	task.wait()
	pcall(function() m:Destroy() end)
	setDebug("Anti Halt: đã xoá")
end

local function handleEyes(m)
	-- báo server là đang nhìn xuống (không nhìn vào Eyes) rồi xoá Eyes
	for _ = 1, 10 do
		pcall(function()
			local rf = RS:FindFirstChild("RemotesFolder")
			local r = rf and rf:FindFirstChild("MotorReplication")
			if r then r:FireServer(-649, 0, 0, false) end
		end)
		task.wait(0.05)
	end
	pcall(function() m:Destroy() end)
	setDebug("Anti Eyes: đã xử lý")
end

local function isEyes(i)
	return i:IsA("Model") and (i.Name == "Eyes" or i.Name == "Lookman")
end

local function isHalt(i)
	return i:IsA("Model") and (i.Name == "Halt" or i.Name == "Shade")
end

local function setAntiEntities(on)
	for _, c in ipairs(antiConns) do c:Disconnect() end
	antiConns = {}
	if not on then return end

	local function check(i)
		if i.Name == "Screech" then task.spawn(handleScreech, i)
		elseif isEyes(i) then task.spawn(handleEyes, i)
		elseif isHalt(i) then task.spawn(handleHalt, i) end
	end

	table.insert(antiConns, workspace.ChildAdded:Connect(check))
	if rooms then
		table.insert(antiConns, rooms.DescendantAdded:Connect(function(d)
			if isHalt(d) then task.spawn(handleHalt, d)
			elseif isEyes(d) then task.spawn(handleEyes, d) end
		end))
	end
	-- xử lý luôn cái đang tồn tại
	for _, c in ipairs(workspace:GetChildren()) do check(c) end
end

--================= AUTO GIẢI MÃ CỬA 50 =================--
local codeLoop
local codeSolved = {}

local function iconKey(v)
	return tostring(v.Image) .. "|" .. tostring(v.ImageRectOffset) .. "|" .. tostring(v.ImageRectSize)
end

-- đọc gợi ý từ sách và tờ giấy -> trả về chuỗi mã (có "_" nếu còn thiếu)
local function readLibraryCode()
	local pg = lp:FindFirstChild("PlayerGui")
	local perm = pg and pg:FindFirstChild("PermUI")
	local hints = perm and perm:FindFirstChild("Hints")
	if not hints then return nil, "chưa thấy bảng Hints" end

	local map = {}
	for _, v in ipairs(hints:GetChildren()) do
		if v:IsA("ImageLabel") then
			local t = v:FindFirstChildWhichIsA("TextLabel")
			if t and t.Text ~= "" and t.Text ~= "?" then map[iconKey(v)] = t.Text end
		end
	end

	local paper = (lp.Character and lp.Character:FindFirstChild("LibraryHintPaper"))
		or (lp:FindFirstChild("Backpack") and lp.Backpack:FindFirstChild("LibraryHintPaper"))
	local ui = paper and paper:FindFirstChild("UI")
	if not ui then return nil, "chưa có tờ giấy gợi ý (LibraryHintPaper)" end

	local icons = {}
	for _, v in ipairs(ui:GetChildren()) do
		if v:IsA("ImageLabel") then icons[#icons + 1] = v end
	end
	table.sort(icons, function(a, b)
		return (a.Position.X.Scale * 1000 + a.Position.X.Offset) < (b.Position.X.Scale * 1000 + b.Position.X.Offset)
	end)

	local code, found = "", 0
	for _, v in ipairs(icons) do
		local d = map[iconKey(v)]
		if d then code = code .. d found += 1 else code = code .. "_" end
	end
	return code, found .. "/" .. #icons
end

local function setAutoCode(on)
	if codeLoop then codeLoop:Disconnect() codeLoop = nil end
	if not on then return end
	local acc = 0
	codeLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1.5 then return end
		acc = 0
		if not rooms or not rooms:FindFirstChild("50") then return end
		pcall(function()
			local code, info = readLibraryCode()
			if not code then setDebug("Code 50: " .. tostring(info)) return end
			if code:find("_") or #code == 0 then
				setDebug("Code 50: đã có " .. tostring(info) .. " gợi ý (" .. code .. "), cần nhặt thêm sách")
				return
			end
			if codeSolved[code] then return end
			codeSolved[code] = true
			local rf = RS:FindFirstChild("RemotesFolder")
			local pl = rf and rf:FindFirstChild("PL")
			if pl then
				pl:FireServer(code)
				setDebug("Code 50: đã nhập " .. code)
			else
				setDebug("Code 50: mã là " .. code .. " (không thấy remote PL, tự nhập)")
			end
		end)
	end)
end

--================= TOGGLES =================--
addToggle("Fullbright", "Fullbright", setFullbright)
addToggle("Door ESP", "DoorESP", function(on)
	if on then ensureScan() for _, d in ipairs(rooms:GetDescendants()) do scan(d) end else clearESP("door") maybeStopScan() end
end)
addToggle("Key ESP", "KeyESP", function(on)
	if on then ensureScan() for _, d in ipairs(rooms:GetDescendants()) do scan(d) end else clearESP("key") maybeStopScan() end
end)

local function espToggle(name, key, kind)
	addToggle(name, key, function(on)
		if on then
			ensureScan()
			if rooms then for _, d in ipairs(rooms:GetDescendants()) do scan(d) end end
		else
			clearESP(kind)
			maybeStopScan()
		end
	end)
end
espToggle("Lever ESP", "LeverESP", "lever")
espToggle("Book ESP", "BookESP", "book")
espToggle("Figure ESP", "FigureESP", "figure")
addToggle("Auto Code 50", "AutoCode", setAutoCode)
addToggle("Anti Rush/Ambush", "AntiDanger", setAnti)

addToggle("Auto Pickup", "AutoPickup", setPickup)
addToggle("Anti Screech/Halt/Eyes", "AntiEnt", setAntiEntities)
addToggle("Speed", "Speed", setSpeed)

-- chỉnh tốc độ
do
	order += 1
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundTransparency = 1
	local function btn(txt, x)
		local b = Instance.new("TextButton", row)
		b.Size = UDim2.new(0, 40, 1, 0)
		b.Position = UDim2.new(x, x == 0 and 0 or -40, 0, 0)
		b.Text = txt
		b.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 18
		Instance.new("UICorner", b)
		return b
	end
	local minus, plus = btn("-", 0), btn("+", 1)
	local lbl = Instance.new("TextLabel", row)
	lbl.Size = UDim2.new(1, -90, 1, 0)
	lbl.Position = UDim2.fromOffset(45, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 14
	local function upd() lbl.Text = "Speed: " .. speedValue end
	upd()
	minus.MouseButton1Click:Connect(function() speedValue = math.max(16, speedValue - 2) upd() end)
	plus.MouseButton1Click:Connect(function() speedValue = math.min(60, speedValue + 2) upd() end)
end
