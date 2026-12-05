--// SPEED KIỂU SEEK (code riêng): tốc độ tăng/giảm dần ~20 studs/s tới giá trị thanh kéo
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")

local lp = Players.LocalPlayer

--================= STATE =================--
local S = { Speed = false }
local MX = {}

--================= UI =================--
local parentGui = (gethui and gethui()) or game:GetService("CoreGui")
pcall(function() if parentGui:FindFirstChild("DoorsMenu") then parentGui.DoorsMenu:Destroy() end end)

local gui = Instance.new("ScreenGui")
gui.Name = "TUAN MOD GAME"
gui.ResetOnSpawn = false
gui.Parent = parentGui

local ACCENT = Color3.fromRGB(70, 130, 255)
local BG = Color3.fromRGB(20, 20, 26)
local PANEL = Color3.fromRGB(30, 30, 38)
local BTN_OFF = Color3.fromRGB(42, 42, 52)
local BTN_ON = Color3.fromRGB(34, 110, 70)
local W, H = 450, 250

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.fromOffset(W, H)
frame.Position = UDim2.new(0.03, 0, 0.15, 0)
frame.BackgroundColor3 = BG
frame.BorderSizePixel = 0
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)
do
	local st = Instance.new("UIStroke", frame)
	st.Color = ACCENT
	st.Thickness = 1.2
	st.Transparency = 0.4
end

-- thanh tiêu đề
local bar = Instance.new("Frame", frame)
bar.Size = UDim2.new(1, 0, 0, 30)
bar.BackgroundColor3 = PANEL
bar.BorderSizePixel = 0
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", bar)
title.Size = UDim2.new(1, -50, 1, 0)
title.Position = UDim2.fromOffset(12, 0)
title.BackgroundTransparency = 1
title.Text = "TUAN MOD GAME"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left

local mini = Instance.new("TextButton", bar)
mini.Size = UDim2.fromOffset(28, 22)
mini.Position = UDim2.new(1, -34, 0, 4)
mini.Text = "-"
mini.BackgroundColor3 = BTN_OFF
mini.TextColor3 = Color3.new(1, 1, 1)
mini.Font = Enum.Font.GothamBold
mini.TextSize = 16
Instance.new("UICorner", mini)

-- thanh bên (tab dọc)
local sidebar = Instance.new("Frame", frame)
sidebar.Position = UDim2.fromOffset(8, 38)
sidebar.Size = UDim2.new(0, 100, 1, -46)
sidebar.BackgroundColor3 = PANEL
sidebar.BorderSizePixel = 0
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
do
	local l = Instance.new("UIListLayout", sidebar)
	l.Padding = UDim.new(0, 6)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local p = Instance.new("UIPadding", sidebar)
	p.PaddingTop = UDim.new(0, 8)
end

-- vùng nội dung
local body = Instance.new("Frame", frame)
body.Position = UDim2.fromOffset(116, 38)
body.Size = UDim2.new(1, -124, 1, -46)
body.BackgroundTransparency = 1

local pageLayouts = {}
local function makePage()
	local p = Instance.new("ScrollingFrame", body)
	p.Position = UDim2.fromOffset(0, 0)
	p.Size = UDim2.new(1, 0, 1, 0)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 6
	p.ScrollBarImageColor3 = ACCENT
	p.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	p.ScrollingDirection = Enum.ScrollingDirection.Y
	p.ScrollingEnabled = true
	p.AutomaticCanvasSize = Enum.AutomaticSize.None
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	local g = Instance.new("UIGridLayout", p)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.CellSize = UDim2.new(0.5, -9, 0, 40)
	pageLayouts[p] = g
	local function refresh() p.CanvasSize = UDim2.fromOffset(0, g.AbsoluteContentSize.Y + 8) end
	g:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refresh)
	refresh()
	return p
end

local pageMain = makePage()
local list = pageMain -- trang đang được thêm nút vào

local tabs = {}
local function selectPage(page)
	for _, t in ipairs(tabs) do
		local on = t.page == page
		t.page.Visible = on
		t.btn.BackgroundColor3 = on and ACCENT or BTN_OFF
	end
	task.defer(function()
		local g = pageLayouts[page]
		if g then page.CanvasSize = UDim2.fromOffset(0, g.AbsoluteContentSize.Y + 8) end
	end)
end
local function makeTab(text, page)
	local b = Instance.new("TextButton", sidebar)
	b.Size = UDim2.new(1, -12, 0, 34)
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = BTN_OFF
	Instance.new("UICorner", b)
	tabs[#tabs + 1] = { btn = b, page = page }
	b.MouseButton1Click:Connect(function() selectPage(page) end)
end
makeTab("Tốc độ", pageMain)
selectPage(pageMain)

local minimized = false
mini.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	sidebar.Visible = not minimized
	frame.Size = minimized and UDim2.fromOffset(W, 32) or UDim2.fromOffset(W, H)
	mini.Text = minimized and "+" or "-"
end)

-- kéo menu bằng thanh tiêu đề
do
	local dragging, startPos, startInput
	bar.InputBegan:Connect(function(i)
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


--================= NÚT MỞ MENU (HÌNH) =================--
local LOGO_B64 = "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"
local function b64decode(data)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local map = {}
	for i = 1, #chars do map[chars:sub(i, i)] = i - 1 end
	local out, bits, n = {}, 0, 0
	for i = 1, #data do
		local v = map[data:sub(i, i)]
		if v then
			bits = bits * 64 + v
			n += 6
			if n >= 8 then
				n -= 8
				local byte = math.floor(bits / 2 ^ n) % 256
				out[#out + 1] = string.char(byte)
				bits = bits % (2 ^ n)
			end
		end
	end
	return table.concat(out)
end

local function loadLogo()
	local ok, asset = pcall(function()
		local file = "tuan_preset_logo.jpg"
		if not (isfile and isfile(file)) then writefile(file, b64decode(LOGO_B64)) end
		return (getcustomasset or getsynasset)(file)
	end)
	return ok and asset or nil
end

local openBtn = Instance.new("ImageButton", gui)
openBtn.Name = "OpenMenu"
openBtn.Size = UDim2.fromOffset(52, 52)
openBtn.Position = UDim2.new(0, 10, 0.5, -26)
openBtn.BackgroundColor3 = Color3.fromRGB(10, 10, 16)
openBtn.AutoButtonColor = true
openBtn.ZIndex = 50
Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", openBtn)
	st.Color = Color3.fromRGB(170, 90, 255)
	st.Thickness = 2
	local logo = loadLogo()
	if logo then
		openBtn.Image = logo
		openBtn.ScaleType = Enum.ScaleType.Crop
	else
		-- executor không hỗ trợ ảnh: dùng chữ thay thế
		local t = Instance.new("TextLabel", openBtn)
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "TP"
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Font = Enum.Font.GothamBold
		t.TextSize = 18
	end
end

-- kéo nút được, bấm nhẹ để mở/đóng menu
do
	local dragging, moved, startPos, startInput
	openBtn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, openBtn.Position, i.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				openBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then frame.Visible = not frame.Visible end
		end
	end)
end

local order = 0
local function addToggle(name, key, callback)
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.BackgroundColor3 = BTN_OFF
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 12
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Text = name
	b.AutoButtonColor = true
	Instance.new("UICorner", b)
	local pad = Instance.new("UIPadding", b)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 22)
	local dot = Instance.new("Frame", b)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.AnchorPoint = Vector2.new(1, 0.5)
	dot.Position = UDim2.new(1, 8, 0.5, 0)
	dot.BackgroundColor3 = Color3.fromRGB(120, 120, 130)
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	b.MouseButton1Click:Connect(function()
		S[key] = not S[key]
		b.BackgroundColor3 = S[key] and BTN_ON or BTN_OFF
		dot.BackgroundColor3 = S[key] and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(120, 120, 130)
		callback(S[key])
	end)
end


--================= SPEED =================--
-- Bộ tốc độ lấy nguyên từ main_doors: bật thì đặt thẳng Humanoid.WalkSpeed = giá trị thanh kéo (1-60, mặc định 16),
-- khoá lại bằng GetPropertyChangedSignal("WalkSpeed") + kiểm tra mỗi khung hình (RenderStepped), nhân vật mới (hồi sinh) cũng tự khoá;
-- tắt thì trả về tốc độ gốc của game (Functions.GetCurrentSpeed của main_doors). Tốc độ cao quá có thể bị server kéo lại.
local speedValue = 16        -- giá trị đích (thanh kéo)
local speedCur = 16          -- tốc độ đang áp thật, tăng dần về speedValue
local SPEED_RAMP = 20        -- studs/s, giống lúc Seek rượt
local speedConn
-- = Functions.GetCurrentSpeed của main_doors
MX.baseSpeed = function()
	local sp = 15
	local ch = lp.Character
	if ch then
		sp += tonumber(ch:GetAttribute("SpeedBoost")) or 0
		sp += tonumber(ch:GetAttribute("SpeedBoostBehind")) or 0
		sp += tonumber(ch:GetAttribute("SpeedBoostExtra")) or 0
	end
	local lm = game:GetService("ReplicatedStorage"):FindFirstChild("LiveModifiers")
	if lm then
		sp += (lm:FindFirstChild("PlayerFast") and 3 or 0)
		sp += (lm:FindFirstChild("PlayerFaster") and 6 or 0)
		sp += (lm:FindFirstChild("PlayerFastest") and 20 or 0)
	end
	return sp
end
-- = SecPlayer:AddSlider("Tốc độ") của main_doors: đổi giá trị là áp ngay nếu đang bật
MX.setSpeedValue = function(v)
	speedValue = v -- vòng lặp sẽ tăng/giảm dần tới giá trị này
end
-- Port từ main_doors (chống bị giật về khi bật speed): tắt va chạm của part "Collision" gốc,
-- để bản clone "CollisionClone" lo va chạm thật. Chỉ chạy khi Speed đang bật.
MX.colSetup = function(char)
	local col = char:WaitForChild("Collision", 10)
	if not col then return end
	if MX.colClone then MX.colClone:Destroy() MX.colClone = nil end
	if MX.colPartClone then MX.colPartClone:Destroy() MX.colPartClone = nil end
	MX.colChar = char
	MX.col = col
	MX.colPart = char:FindFirstChild("CollisionPart") or col
	MX.colOldCan = col.CanCollide
	MX.colClone = col:Clone(); MX.colClone.Parent = char; MX.colClone.Name = "CollisionClone"; MX.colClone.Massless = true
	MX.colPartClone = MX.colPart:Clone(); MX.colPartClone.Parent = char; MX.colPartClone.Name = "CollisionPartClone"
	MX.colPartClone.CanCollide = false; MX.colPartClone.Massless = true
end
MX.colStep = function()
	local char = lp.Character
	local col, clone = MX.col, MX.colClone
	if not char or MX.colChar ~= char or not col or not col.Parent or not clone or not clone.Parent then return end
	col.CanCollide = false
	local cc = col:FindFirstChild("CollisionCrouch")
	if cc then cc.CanCollide = false end
	-- Tầng Fools / OldHotel: Collision bám theo RootPart (như main_doors)
	local gd = game:GetService("ReplicatedStorage"):FindFirstChild("GameData")
	local fl = gd and gd:FindFirstChild("Floor")
	local floor = fl and fl.Value
	if floor == "Fools" or floor == "OldHotel" then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then col.Position = root.Position; root.CanCollide = true end
		if floor == "Fools" then
			if cc then cc.CanCollide = false end
			local ccl = clone:FindFirstChild("CollisionCrouch")
			if ccl then ccl.CanCollide = false end
		end
		clone.CollisionGroup = col.CollisionGroup
		return
	end
	local cloneCrouch = clone:FindFirstChild("CollisionCrouch")
	if cloneCrouch then
		local crouching = MX.colPart ~= nil and MX.colPart.CollisionGroup == "PlayerCrouching"
		clone.CanCollide = not crouching
		cloneCrouch.CanCollide = crouching
	end
	clone.CollisionGroup = col.CollisionGroup
	if cloneCrouch and cc then cloneCrouch.CollisionGroup = cc.CollisionGroup end
end
-- Port từ main_doors (BypassHandler): cứ 0.1s gửi trạng thái cúi THẬT của nhân vật lên server qua remote "Crouch".
-- main_doors luôn làm vậy nên server luôn có trạng thái cúi khớp với client; menu cũ thiếu bước này.
MX.crouchLast = 0
MX.crouchStep = function()
	if tick() - MX.crouchLast <= 0.1 then return end
	local rf = game:GetService("ReplicatedStorage"):FindFirstChild("RemotesFolder")
	local rem = rf and rf:FindFirstChild("Crouch")
	if not rem then return end
	MX.crouchLast = tick()
	local crouching = false
	if MX.colPart then
		local gd = game:GetService("ReplicatedStorage"):FindFirstChild("GameData")
		local fl = gd and gd:FindFirstChild("Floor")
		local floor = fl and fl.Value
		if floor == "Fools" or floor == "OldHotel" then
			local ch = lp.Character
			crouching = ch ~= nil and ch:GetAttribute("Crouching") == true
		else
			crouching = MX.colPart.CollisionGroup == "PlayerCrouching"
		end
	end
	pcall(function() rem:FireServer(crouching, true) end)
end
MX.colCleanup = function()
	if MX.colClone then MX.colClone:Destroy() MX.colClone = nil end
	if MX.colPartClone then MX.colPartClone:Destroy() MX.colPartClone = nil end
	if MX.col and MX.col.Parent and MX.colOldCan ~= nil then MX.col.CanCollide = MX.colOldCan end
	MX.col, MX.colChar, MX.colPart = nil, nil, nil
end
-- = SecPlayer:AddSwitch("Bật tốc độ") của main_doors
local function setSpeed(on)
	if speedConn then speedConn:Disconnect() speedConn = nil end
	if MX.speedLock then MX.speedLock:Disconnect() MX.speedLock = nil end
	if MX.speedChar then MX.speedChar:Disconnect() MX.speedChar = nil end
	if not on then
		local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if h then h.WalkSpeed = MX.baseSpeed() end
		MX.colCleanup()
		return
	end
	local function hook(char)
		local h = char:WaitForChild("Humanoid", 10)
		if not h then return end
		MX.colSetup(char)
		if MX.speedLock then MX.speedLock:Disconnect() end
		speedCur = h.WalkSpeed
		MX.speedLock = h:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if S.Speed and h.WalkSpeed ~= speedCur then h.WalkSpeed = speedCur end
		end)
	end
	do local h0 = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid"); if h0 then speedCur = h0.WalkSpeed end end
	if lp.Character then task.spawn(hook, lp.Character) end
	MX.speedChar = lp.CharacterAdded:Connect(function(c) task.spawn(hook, c) end)
	speedConn = RunService.RenderStepped:Connect(function(dt)
		local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if not h then return end
		local step = SPEED_RAMP * dt
		speedCur += math.clamp(speedValue - speedCur, -step, step)
		if h.WalkSpeed ~= speedCur then h.WalkSpeed = speedCur end
		MX.colStep()
		MX.crouchStep()
	end)
end

-- thanh kéo chỉnh giá trị: MX.addSlider(nhãn, hàm_lấy, hàm_đặt, min, max, bước)
MX.addSlider = function(label, getFn, setFn, minV, maxV, step)
	order += 1
	local pg = list
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	row.BackgroundColor3 = BTN_OFF
	Instance.new("UICorner", row)

	local lbl = Instance.new("TextLabel", row)
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, -12, 0, 16)
	lbl.Position = UDim2.fromOffset(8, 3)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 12
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local track = Instance.new("Frame", row)
	track.Position = UDim2.new(0, 12, 1, -13)
	track.Size = UDim2.new(1, -24, 0, 6)
	track.BackgroundColor3 = PANEL
	track.BorderSizePixel = 0
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame", track)
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local knob = Instance.new("Frame", track)
	knob.Size = UDim2.fromOffset(14, 14)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local function refresh()
		local v = getFn()
		local rel = (v - minV) / (maxV - minV)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		lbl.Text = label .. ": " .. tostring(v)
	end
	refresh()

	local function setFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = minV + rel * (maxV - minV)
		setFn(math.clamp(math.floor(v / step + 0.5) * step, minV, maxV))
		refresh()
	end

	-- vùng chạm rộng hơn thanh để dễ kéo trên điện thoại
	local hit = Instance.new("TextButton", row)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Position = UDim2.new(0, 4, 1, -28)
	hit.Size = UDim2.new(1, -8, 0, 28)
	local dragging = false
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			pg.ScrollingEnabled = false -- không cho trang cuộn khi đang kéo
			setFromX(i.Position.X)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			setFromX(i.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			pg.ScrollingEnabled = true
		end
	end)
end


list = pageMain
addToggle("Speed kiểu Seek", "Speed", setSpeed)
MX.addSlider("Tốc độ", function() return speedValue end, MX.setSpeedValue, 1, 60, 1)
