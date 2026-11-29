--// DOORS MENU (Delta X friendly) - Fullbright / Door ESP Box / Key ESP / Anti Rush+Ambush
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")

local lp = Players.LocalPlayer

--================= CONFIG =================--
local DANGER_RADIUS = 300   -- studs
local SIDE_OFFSET    = 250   -- lệch sang bên khi né (0 = chỉ bay thẳng lên)
local FLY_HEIGHT    = 150   -- cao hơn vị trí đứng bao nhiêu (nóc nhà)
local MAX_HOLD      = 120   -- giới hạn an toàn ở trên cao
local AFTER_GONE    = 1.5   -- chờ thêm sau khi quái biến mất
local HOLD_TIME     = 10    -- giây ở trên cao
local UP_TIME       = 0.25  -- bay lên (nhanh để kịp né)
local DOWN_TIME     = 1.2   -- bay xuống
local DANGER_NAMES  = { RushMoving = true, AmbushMoving = true }

--================= STATE =================--
local S = { Fullbright = false, DoorESP = false, KeyESP = false, AntiDanger = false, Speed = false, AutoPickup = false, Seek = false, HideFirst = false }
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

local function addToggle(name, key, callback)
	local b = Instance.new("TextButton", list)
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

local function isDoorPart(i)
	return i:IsA("BasePart") and i.Name == "Door" and i.Parent and i.Parent:IsA("Model") and i.Parent.Name == "Door"
		and i.Parent.Parent and i.Parent.Parent.Parent == workspace:FindFirstChild("CurrentRooms")
end

local function scan(inst)
	if S.DoorESP and isDoorPart(inst) then addDoor(inst) end
	if S.KeyESP and inst.Name == "KeyObtain" then addKey(inst) end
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
	if not S.DoorESP and not S.KeyESP and descConn then descConn:Disconnect() descConn = nil end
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

local function findHideSpot(from, tried)
	if not rooms then return end
	local best, bestD
	for _, d in ipairs(rooms:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled and not (tried and tried[d]) and (d.Name == "HidePrompt" or d.ActionText == "Hide") then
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

-- trả về true nếu đã trốn và ra lại thành công, false nếu không trốn được (để dùng bay né)
local function tryHide(char, root, hum)
	local pp, ok
	local tried = {}
	for _ = 1, 3 do
		pp = findHideSpot(root.Position, tried)
		if not pp then break end
		tried[pp] = true
		local pos = hidePos(pp)
		root.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0))
		root.AssemblyLinearVelocity = Vector3.zero
		for _ = 1, 3 do
			task.wait(0.15)
			pcall(function() fireproximityprompt(pp) end)
			task.wait(0.35)
			if isHidden(char, pp) then ok = true break end
		end
		if ok then break end
	end
	if not ok then return false end

	-- ở trong tủ tới khi Rush/Ambush biến mất hẳn
	local t0, goneSince = os.clock(), nil
	while hum.Health > 0 and S.AntiDanger and os.clock() - t0 < MAX_HOLD do
		if anyDanger() then
			goneSince = nil
		else
			goneSince = goneSince or os.clock()
			if os.clock() - goneSince >= AFTER_GONE then break end
		end
		task.wait(0.1)
	end

	-- thoát ra
	for _ = 1, 4 do
		if not (char:GetAttribute("Hiding") == true) and pp.Enabled then break end
		hum.Jump = true
		pcall(function() fireproximityprompt(pp) end)
		task.wait(0.4)
	end
	return true
end

local function escape()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	busy = true

	do
		local done = false
		pcall(function() done = tryHide(char, root, hum) end)
		if done then
			task.wait(0.3)
			busy = false
			return
		end
	end

	local origCF = root.CFrame
	-- lệch sang bên (vuông góc hướng quái chạy) + lên cao, để thoát cả vùng sát thương theo chiều ngang
	local side = Vector3.zero
	do
		local best, bestD
		for _, m in ipairs(workspace:GetChildren()) do
			if DANGER_NAMES[m.Name] and m:IsA("Model") then
				local ok, p = pcall(function() return m:GetPivot().Position end)
				if ok then
					local d = (p - origCF.Position).Magnitude
					if not bestD or d < bestD then best, bestD = p, d end
				end
			end
		end
		local flat = best and Vector3.new(origCF.Position.X - best.X, 0, origCF.Position.Z - best.Z) or Vector3.zero
		if flat.Magnitude < 1 then flat = origCF.LookVector * Vector3.new(1, 0, 1) end
		side = Vector3.new(-flat.Z, 0, flat.X).Unit * SIDE_OFFSET
	end
	local upCF = origCF + Vector3.new(0, FLY_HEIGHT, 0) + side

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
	-- thử nghiệm: đánh dấu đang trốn để game bỏ qua mình (nếu game dùng attribute này)
	pcall(function() char:SetAttribute("Hiding", true) end)

	local t0 = os.clock()
	local interrupted
	repeat
		interrupted = false
		-- 1) bay lên thật nhanh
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
	pcall(function() char:SetAttribute("Hiding", false) end)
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
local SEEK_SPEED = 45
local seekActive = false
local speedConn
local function setSpeed(on)
	if speedConn then speedConn:Disconnect() speedConn = nil end
	if on then
		speedConn = RunService.Heartbeat:Connect(function()
			local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
			if h and not busy then h.WalkSpeed = seekActive and SEEK_SPEED or speedValue end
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

--================= AUTO RUN SEEK =================--
local SEEK_OBSTACLES = { Seek_Arm = true, ChandelierObstruction = true }
local seekLoop

local function getSeek()
	return workspace:FindFirstChild("SeekMovingNewClone") or workspace:FindFirstChild("SeekMoving")
end

local function lastDoorPos()
	if not rooms then return end
	local best, bestN
	for _, r in ipairs(rooms:GetChildren()) do
		local n = tonumber(r.Name)
		if n and (not bestN or n > bestN) then best, bestN = r, n end
	end
	local d = best and best:FindFirstChild("Door")
	local part = d and (d:FindFirstChild("Door") or d.PrimaryPart)
	return part and part.Position
end

local function setSeek(on)
	if seekLoop then seekLoop:Disconnect() seekLoop = nil end
	seekActive = false
	if not on then
		if not S.Speed then
			local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
			if h then h.WalkSpeed = 16 end
		end
		return
	end
	local acc = 0
	seekLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then return end
		acc = 0
		local seek = getSeek()
		if not seek then
			if seekActive then
				seekActive = false
				if not S.Speed then
					local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
					if h then h.WalkSpeed = 16 end
				end
			end
			return
		end
		if busy then return end
		seekActive = true
		local char = lp.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		hum.WalkSpeed = SEEK_SPEED
		-- xoá chướng ngại vật (tay, đèn chùm)
		if rooms then
			for _, d in ipairs(rooms:GetDescendants()) do
				if SEEK_OBSTACLES[d.Name] then pcall(function() d:Destroy() end) end
			end
		end
		-- tự chạy tới cửa cuối
		local target = lastDoorPos()
		if target then hum:MoveTo(target) end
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
addToggle("Anti Rush/Ambush", "AntiDanger", setAnti)

addToggle("Auto Pickup", "AutoPickup", setPickup)
addToggle("Auto Run Seek", "Seek", setSeek)
addToggle("Speed", "Speed", setSpeed)

-- chỉnh tốc độ
do
	local row = Instance.new("Frame", list)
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
