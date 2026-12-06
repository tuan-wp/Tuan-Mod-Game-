
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local comboFloatBtn -- gán bên dưới: nút nổi riêng để chạy Combo nhanh
local runCombo -- gán bên dưới, ở phần AUTO COMBO (nút nổi Combo phía trên gọi hàm này)
local autoComboRepaint -- gán ở tab Combo: sơn lại nút Auto Combo khi bật/tắt bằng phím F6
local genv = (type(getgenv) == "function" and getgenv()) or {}

--================= DỌN BẢN CŨ KHI CHẠY LẠI =================--
if genv.__TUAN_CLEAN then pcall(genv.__TUAN_CLEAN) end
local conns, guis = {}, {}
local function connect(sig, fn) local c = sig:Connect(fn) conns[#conns + 1] = c return c end
genv.__TUAN_CLEAN = function()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, g in ipairs(guis) do pcall(function() g:Destroy() end) end
	pcall(function() RunService:UnbindFromRenderStep("TUAN_CamLock") end)
	pcall(function() RunService:UnbindFromRenderStep("TUAN_SilentPost") end)
	if genv.__TUAN_SILENT then genv.__TUAN_SILENT.Active = false end
	genv.__TUAN_COMBO_RUNNING = false
	if genv.__TUAN_CLEAN_COMBO then pcall(genv.__TUAN_CLEAN_COMBO) end
end

--================= CẤU HÌNH =================--
local CFG = {
	-- Aim
	Aimbot = true, Silent = true, FaceCast = true, FaceAlways = false, CamLock = false,
	Predict = true, PredictStrength = 1.0, IgnoreTeam = true, NPC = false,
	OnlyOnCast = false, Crosshair = false, ShowFov = false, Pin = true,
	Range = 300, Fov = 260,
	-- ESP
	Speed = false, SpeedValue = 60, Jump = false, JumpPower = 100,
	WaterWalk = false,
	Box = true, Line = true, Health = true, NameInfo = true, EspTeam = false, EspRange = 2000,
	-- Auto Combo
	SwordSlot = 1, FruitSlot = 2, GunSlot = 3, ComboDelay = 0.15, ComboHotkey = false,
	JumpAddCount = 1, ComboFloatVisible = true,
	AutoComboOn = false, -- Auto Combo (F6): tự lặp lại chuỗi combo liên tục khi đang khoá mục tiêu
	-- Chuỗi combo tự ghép: mỗi bước là {kind="melee/fruit/sword/gun", key=Enum.KeyCode.X, label="X"} hoặc {kind="jump", count=N}
	-- Mặc định giữ đúng combo cũ: Kiếm Z, Trái Blox Z, Nhảy x2, Súng X, Súng Z, Mele Z, Mele C, Mele X, Kiếm X
	ComboSteps = {
		{ kind = "sword", key = Enum.KeyCode.Z, label = "Z" },
		{ kind = "fruit", key = Enum.KeyCode.Z, label = "Z" },
		{ kind = "jump", count = 2 },
		{ kind = "gun", key = Enum.KeyCode.X, label = "X" },
		{ kind = "gun", key = Enum.KeyCode.Z, label = "Z" },
		{ kind = "melee", key = Enum.KeyCode.Z, label = "Z" },
		{ kind = "melee", key = Enum.KeyCode.C, label = "C" },
		{ kind = "melee", key = Enum.KeyCode.X, label = "X" },
		{ kind = "sword", key = Enum.KeyCode.X, label = "X" },
	},
}

--================= GUI GỐC =================--
local parentGui = (gethui and gethui()) or game:GetService("CoreGui")
for _, n in ipairs({ "TuanMenu", "TuanEsp" }) do
	pcall(function() if parentGui:FindFirstChild(n) then parentGui[n]:Destroy() end end)
end

local espGui = Instance.new("ScreenGui")
espGui.Name = "ESP"
espGui.IgnoreGuiInset = true
espGui.ResetOnSpawn = false
espGui.DisplayOrder = 5
espGui.Parent = parentGui
guis[#guis + 1] = espGui

local gui = Instance.new("ScreenGui")
gui.Name = "TUAN MOD GAME"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = parentGui
guis[#guis + 1] = gui

--================= MENU =================--
local ACCENT = Color3.fromRGB(160, 90, 255)
local BG = Color3.fromRGB(14, 12, 24)
local PANEL = Color3.fromRGB(26, 22, 44)
local BTN_OFF = Color3.fromRGB(40, 36, 62)
local BTN_ON = Color3.fromRGB(70, 50, 150)
local W, H = 470, 260

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.fromOffset(W, H)
frame.Position = UDim2.new(0.03, 0, 0.14, 0)
frame.BackgroundColor3 = BG
frame.BorderSizePixel = 0
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
do
	local st = Instance.new("UIStroke", frame)
	st.Color = ACCENT
	st.Thickness = 1.5
	st.Transparency = 0.2
end

-- ảnh giao diện menu (nhúng sẵn, cần executor có writefile + getcustomasset)
local LOGO_B64 = [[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]]

local function b64decode(data)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, 64 do lookup[chars:sub(i, i)] = i - 1 end
	data = data:gsub("[^%w%+/=]", "")
	local out = {}
	for i = 1, #data, 4 do
		local a = lookup[data:sub(i, i)]
		local b = lookup[data:sub(i + 1, i + 1)]
		local c = lookup[data:sub(i + 2, i + 2)]
		local d = lookup[data:sub(i + 3, i + 3)]
		local n = a * 262144 + b * 4096 + (c or 0) * 64 + (d or 0)
		out[#out + 1] = string.char(math.floor(n / 65536) % 256)
		if c then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
		if d then out[#out + 1] = string.char(n % 256) end
	end
	return table.concat(out)
end

local bgImage = Instance.new("ImageLabel", frame)
bgImage.Size = UDim2.fromScale(1, 1)
bgImage.BackgroundTransparency = 1
bgImage.ImageTransparency = 0.45
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ZIndex = 0
Instance.new("UICorner", bgImage).CornerRadius = UDim.new(0, 12)
task.spawn(function()
	if not (writefile and getcustomasset) then return end
	pcall(function()
		writefile("tuan_pvp_logo.jpg", b64decode(LOGO_B64))
		bgImage.Image = getcustomasset("tuan_pvp_logo.jpg")
	end)
end)

-- thanh tiêu đề + avatar
local bar = Instance.new("Frame", frame)
bar.Size = UDim2.new(1, 0, 0, 34)
bar.BackgroundColor3 = PANEL
bar.BackgroundTransparency = 0.25
bar.BorderSizePixel = 0
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 12)

local THUMB = "rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=150&h=150"
local avatar = Instance.new("ImageLabel", bar)
avatar.Size = UDim2.fromOffset(26, 26)
avatar.Position = UDim2.fromOffset(8, 4)
avatar.BackgroundColor3 = BTN_OFF
avatar.BorderSizePixel = 0
avatar.Image = THUMB
Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", avatar)
	st.Color = ACCENT
	st.Thickness = 1.5
end

local title = Instance.new("TextLabel", bar)
title.Size = UDim2.new(1, -90, 1, 0)
title.Position = UDim2.fromOffset(42, 0)
title.BackgroundTransparency = 1
title.Text = "TUAN MOD GAME •  " .. lp.DisplayName
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextTruncate = Enum.TextTruncate.AtEnd

local mini = Instance.new("TextButton", bar)
mini.Size = UDim2.fromOffset(28, 22)
mini.Position = UDim2.new(1, -34, 0, 6)
mini.Text = "-"
mini.BackgroundColor3 = BTN_OFF
mini.TextColor3 = Color3.new(1, 1, 1)
mini.Font = Enum.Font.GothamBold
mini.TextSize = 16
Instance.new("UICorner", mini)

-- nút avatar nổi: bấm để ẩn/hiện menu, kéo để dời chỗ
local toggleBtn = Instance.new("ImageButton", gui)
toggleBtn.Size = UDim2.fromOffset(46, 46)
toggleBtn.Position = UDim2.new(0, 12, 0.5, -23)
toggleBtn.BackgroundColor3 = BTN_OFF
toggleBtn.Image = THUMB
toggleBtn.AutoButtonColor = false
toggleBtn.ZIndex = 20
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", toggleBtn)
	st.Color = ACCENT
	st.Thickness = 2
end
do
	local dragging, moved, startPos, startInput = false, false, nil, nil
	toggleBtn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, toggleBtn.Position, i.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				toggleBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then frame.Visible = not frame.Visible end
		end
	end)
end

-- nút nổi riêng để chạy Combo nhanh: bấm = chạy combo ngay, kéo = dời chỗ (độc lập với menu, dùng được cả khi đang ẩn menu)
comboFloatBtn = Instance.new("TextButton", gui)
comboFloatBtn.Size = UDim2.fromOffset(52, 52)
comboFloatBtn.Position = UDim2.new(1, -66, 1, -150)
comboFloatBtn.BackgroundColor3 = BTN_ON
comboFloatBtn.Text = "COMBO"
comboFloatBtn.Font = Enum.Font.GothamBlack
comboFloatBtn.TextSize = 11
comboFloatBtn.TextWrapped = true
comboFloatBtn.TextColor3 = Color3.new(1, 1, 1)
comboFloatBtn.AutoButtonColor = false
comboFloatBtn.ZIndex = 20
comboFloatBtn.Visible = CFG.ComboFloatVisible
Instance.new("UICorner", comboFloatBtn).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", comboFloatBtn)
	st.Color = ACCENT
	st.Thickness = 2
end
do
	local dragging, moved, startPos, startInput = false, false, nil, nil
	comboFloatBtn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, comboFloatBtn.Position, i.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				comboFloatBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then runCombo() end
		end
	end)
end

-- thanh bên + nội dung
local sidebar = Instance.new("Frame", frame)
sidebar.Position = UDim2.fromOffset(8, 42)
sidebar.Size = UDim2.new(0, 96, 1, -50)
sidebar.BackgroundColor3 = PANEL
sidebar.BackgroundTransparency = 0.35
sidebar.BorderSizePixel = 0
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
do
	local l = Instance.new("UIListLayout", sidebar)
	l.Padding = UDim.new(0, 6)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	Instance.new("UIPadding", sidebar).PaddingTop = UDim.new(0, 8)
end

local body = Instance.new("Frame", frame)
body.Position = UDim2.fromOffset(112, 42)
body.Size = UDim2.new(1, -120, 1, -50)
body.BackgroundTransparency = 1

local pageLayouts = {}
local function makePage()
	local p = Instance.new("ScrollingFrame", body)
	p.Size = UDim2.new(1, 0, 1, -38)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 6
	p.ScrollBarImageColor3 = ACCENT
	p.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	p.ScrollingDirection = Enum.ScrollingDirection.Y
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

local pageAim, pageEsp, pageMove, pageCombo = makePage(), makePage(), makePage(), makePage()
pageEsp.Visible = false
pageMove.Visible = false
pageCombo.Visible = false
do
	-- Combo dùng danh sách dọc full-width (thay vì lưới 2 cột) để vẽ hàng nút dài, khung hiện combo...
	local oldGrid = pageCombo:FindFirstChildOfClass("UIGridLayout")
	if oldGrid then oldGrid:Destroy() end
	local l = Instance.new("UIListLayout", pageCombo)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 8)
	pageLayouts[pageCombo] = l
	local function refresh() pageCombo.CanvasSize = UDim2.fromOffset(0, l.AbsoluteContentSize.Y + 12) end
	l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refresh)
	refresh()
end
local list = pageAim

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
makeTab("Aim", pageAim)
makeTab("ESP", pageEsp)
makeTab("Di chuyển", pageMove)
makeTab("Combo", pageCombo)
selectPage(pageAim)

local minimized = false
mini.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	sidebar.Visible = not minimized
	frame.Size = minimized and UDim2.fromOffset(W, 34) or UDim2.fromOffset(W, H)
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
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
end

local order = 0
local function addToggle(name, key)
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 12
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Text = name
	b.BackgroundTransparency = 0.15
	Instance.new("UICorner", b)
	local pad = Instance.new("UIPadding", b)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 22)
	local dot = Instance.new("Frame", b)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.AnchorPoint = Vector2.new(1, 0.5)
	dot.Position = UDim2.new(1, 8, 0.5, 0)
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local function paint()
		b.BackgroundColor3 = CFG[key] and BTN_ON or BTN_OFF
		dot.BackgroundColor3 = CFG[key] and Color3.fromRGB(110, 255, 170) or Color3.fromRGB(120, 120, 135)
	end
	paint()
	b.MouseButton1Click:Connect(function() CFG[key] = not CFG[key] paint() end)
end

-- nút bấm 1 lần (không gắn vào CFG), dùng cho "Chạy combo"
local function addButton(name, fn)
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.BackgroundColor3 = ACCENT
	b.BackgroundTransparency = 0.1
	b.Text = name
	Instance.new("UICorner", b)
	local pad = Instance.new("UIPadding", b)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	b.MouseButton1Click:Connect(function() fn() end)
end

-- thanh kéo chỉnh giá trị
local function addSlider(label, key, minV, maxV, step)
	order += 1
	local pg = list
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	row.BackgroundColor3 = BTN_OFF
	row.BackgroundTransparency = 0.15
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
		local rel = (CFG[key] - minV) / (maxV - minV)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		lbl.Text = label .. ": " .. tostring(CFG[key])
	end
	refresh()

	local function setFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = minV + rel * (maxV - minV)
		v = math.floor(v / step + 0.5) * step
		CFG[key] = math.clamp(math.floor(v * 100 + 0.5) / 100, minV, maxV)
		refresh()
	end

	local hit = Instance.new("TextButton", row)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Position = UDim2.new(0, 4, 1, -28)
	hit.Size = UDim2.new(1, -8, 0, 28)
	local dragging = false
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			pg.ScrollingEnabled = false
			setFromX(i.Position.X)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			setFromX(i.Position.X)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			pg.ScrollingEnabled = true
		end
	end)
end

-- khung trạng thái
local dbgLabel = Instance.new("TextLabel", body)
dbgLabel.Position = UDim2.new(0, 0, 1, -34)
dbgLabel.Size = UDim2.new(1, 0, 0, 34)
dbgLabel.BackgroundColor3 = PANEL
dbgLabel.BackgroundTransparency = 0.25
dbgLabel.TextColor3 = Color3.fromRGB(215, 205, 255)
dbgLabel.Font = Enum.Font.Code
dbgLabel.TextSize = 11
dbgLabel.TextWrapped = true
dbgLabel.TextXAlignment = Enum.TextXAlignment.Left
dbgLabel.TextYAlignment = Enum.TextYAlignment.Top
dbgLabel.Text = ""
Instance.new("UICorner", dbgLabel)
do
	local pd = Instance.new("UIPadding", dbgLabel)
	pd.PaddingLeft = UDim.new(0, 8)
	pd.PaddingTop = UDim.new(0, 3)
end

--================= TIỆN ÍCH CHUNG =================--
local cachedPing, lastPingAt = 0.06, 0
local function pingSec()
	local now = os.clock()
	if now - lastPingAt < 0.5 then return cachedPing end
	lastPingAt = now
	local ok, ms = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	cachedPing = (ok and type(ms) == "number" and ms > 0) and math.clamp(ms / 1000, 0.03, 0.16) or 0.06
	return cachedPing
end

local function validChar(model)
	if not model or not model.Parent then return false end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 then return false end
	return true, hum, root
end

-- đồng đội: theo cách của Blox Fruits (tag Ally, phe Marines, team)
local function isTeammate(plr)
	local okAlly, ally = pcall(function()
		return lp:HasTag("Ally" .. plr.Name) and plr:HasTag("Ally" .. lp.Name)
	end)
	if okAlly and ally then return true end
	local t1 = lp.Team and lp.Team.Name or nil
	local t2 = plr.Team and plr.Team.Name or nil
	if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
		return t1 == "Marines" and t2 == "Marines"
	end
	if lp.Neutral or plr.Neutral then return false end
	if lp.Team ~= nil and plr.Team ~= nil and lp.Team == plr.Team then return true end
	return false
end

local function screenCenter(cam)
	if UIS.TouchEnabled and not UIS.MouseEnabled then
		local vp = cam.ViewportSize
		return Vector2.new(vp.X / 2, vp.Y / 2)
	end
	return UIS:GetMouseLocation()
end

--================= ESP: BOX / LINE / MÁU =================--
local esp = {}

local function newEsp()
	local o = {}
	o.box = Instance.new("Frame", espGui)
	o.box.BackgroundTransparency = 1
	o.box.BorderSizePixel = 0
	o.boxStroke = Instance.new("UIStroke", o.box)
	o.boxStroke.Thickness = 1.5

	o.line = Instance.new("Frame", espGui)
	o.line.AnchorPoint = Vector2.new(0.5, 0.5)
	o.line.BorderSizePixel = 0

	o.hpBack = Instance.new("Frame", espGui)
	o.hpBack.BackgroundColor3 = Color3.new(0, 0, 0)
	o.hpBack.BackgroundTransparency = 0.35
	o.hpBack.BorderSizePixel = 0
	o.hpFill = Instance.new("Frame", o.hpBack)
	o.hpFill.AnchorPoint = Vector2.new(0, 1)
	o.hpFill.Position = UDim2.fromScale(0, 1)
	o.hpFill.BorderSizePixel = 0
	o.hpText = Instance.new("TextLabel", espGui)
	o.hpText.BackgroundTransparency = 1
	o.hpText.Font = Enum.Font.GothamBold
	o.hpText.TextSize = 10
	o.hpText.TextColor3 = Color3.new(1, 1, 1)
	o.hpText.TextStrokeTransparency = 0.3
	o.hpText.AnchorPoint = Vector2.new(0.5, 0)
	o.hpText.Size = UDim2.fromOffset(80, 12)

	o.name = Instance.new("TextLabel", espGui)
	o.name.AnchorPoint = Vector2.new(0.5, 1)
	o.name.Size = UDim2.fromOffset(170, 14)
	o.name.BackgroundTransparency = 1
	o.name.Font = Enum.Font.GothamBold
	o.name.TextSize = 12
	o.name.TextStrokeTransparency = 0.3
	return o
end

local function hideEsp(o)
	o.box.Visible = false
	o.line.Visible = false
	o.hpBack.Visible = false
	o.hpText.Visible = false
	o.name.Visible = false
end

local function removeEsp(plr)
	local o = esp[plr]
	if not o then return end
	for _, k in ipairs({ "box", "line", "hpBack", "hpText", "name" }) do pcall(function() o[k]:Destroy() end) end
	esp[plr] = nil
end
connect(Players.PlayerRemoving, removeEsp)

--================= NGẮM: CHỌN MỤC TIÊU + DỰ ĐOÁN =================--
local target = { model = nil, hum = nil, part = nil, pos = nil, dist = 0, score = 0 }
local lastCastAt = 0

local motion = { part = nil, prev = Vector3.zero, smooth = Vector3.zero, accel = Vector3.zero, last = 0 }
local function predicted(part, localRoot)
	local pos = part.Position
	if not CFG.Predict then return pos end
	local now = os.clock()
	local vel = part.AssemblyLinearVelocity
	if motion.part ~= part or (now - motion.last) > 0.25 then
		motion.part, motion.prev, motion.smooth, motion.accel, motion.last = part, vel, vel, Vector3.zero, now
	else
		local dt = math.max(0.004, now - motion.last)
		local alpha = math.clamp(dt * 20, 0.18, 0.78)
		local sv = motion.smooth:Lerp(vel, alpha)
		local ra = (sv - motion.prev) / dt
		local ha = Vector3.new(ra.X, 0, ra.Z)
		if ha.Magnitude > 140 then ha = ha.Unit * 140 end
		motion.prev, motion.smooth, motion.accel, motion.last = sv, sv, ha, now
	end
	local horiz = Vector3.new(motion.smooth.X, 0, motion.smooth.Z).Magnitude
	if horiz <= 1 or motion.smooth.Magnitude >= 280 then return pos end
	local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 40
	local travel = math.clamp(dist / 250, 0, 0.20)
	local lead = math.clamp((pingSec() + 0.04 + travel) * math.clamp(CFG.PredictStrength, 0.3, 2.0), 0.04, 0.34)
	if horiz > 65 then lead = lead * 0.35 end
	local hl = Vector3.new(motion.smooth.X, 0, motion.smooth.Z) * lead + motion.accel * (0.28 * lead * lead)
	local vl = math.clamp(motion.smooth.Y * 0.045, -2.5, 2.5)
	return Vector3.new(pos.X + hl.X, pos.Y + vl, pos.Z + hl.Z)
end

local function findTarget()
	local alive, _, localRoot = validChar(lp.Character)
	if not alive then return nil end
	local cam = Workspace.CurrentCamera
	local center = cam and screenCenter(cam)
	local best, bestScore

	local function consider(model)
		local ok, hum, root = validChar(model)
		if not ok then return end
		local aimPart = model:FindFirstChild("HumanoidRootPart") or root
		local dist = (localRoot.Position - root.Position).Magnitude
		if dist > CFG.Range then return end
		local score = dist
		if CFG.Crosshair and cam then
			local vp, on = cam:WorldToViewportPoint(aimPart.Position)
			if not on or vp.Z <= 0 then return end
			local sd = (Vector2.new(vp.X, vp.Y) - center).Magnitude
			if sd > CFG.Fov then return end
			score = sd + dist * 0.08
		end
		if not bestScore or score < bestScore then
			bestScore = score
			best = { model = model, hum = hum, part = aimPart, dist = dist, score = score }
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and not (CFG.IgnoreTeam and isTeammate(plr)) then consider(plr.Character) end
	end
	if CFG.NPC then
		local enemies = Workspace:FindFirstChild("Enemies")
		if enemies then
			for _, npc in ipairs(enemies:GetChildren()) do
				if npc:IsA("Model") then consider(npc) end
			end
		end
	end
	return best
end

--================= SILENT AIM (theo cách của MarciPvP) =================--
-- Blox Fruits đọc vị trí chuột từ module ReplicatedStorage.Mouse, nên ghi đè Hit/Target ở đó;
-- thêm hook __index cho Mouse và ghi MousePos của vũ khí đang cầm.
genv.__TUAN_SILENT = genv.__TUAN_SILENT or { Active = false, TargetPos = nil, TargetPart = nil, OriginPos = nil }
local silent = genv.__TUAN_SILENT
silent.Active = false

local bfMouse
pcall(function()
	local m = ReplicatedStorage:FindFirstChild("Mouse")
	if m and m:IsA("ModuleScript") then
		local t = require(m)
		if type(t) == "table" then bfMouse = t end
	end
end)

local function aimCFrame(aimPos, originPos)
	if originPos then
		local d = aimPos - originPos
		if d.Magnitude > 0.05 then return CFrame.lookAt(aimPos, aimPos + d.Unit) end
	end
	return CFrame.new(aimPos)
end

-- hook hàm updateMouse của game (cần filtergc + hookfunction)
local hookUpdate = false
if bfMouse and not genv.__TUAN_UPDATE_HOOK and type(filtergc) == "function" and type(hookfunction) == "function" then
	pcall(function()
		local fn = filtergc("function", { Name = "updateMouse" }, true)
		if type(fn) == "function" then
			local orig
			orig = hookfunction(fn, function(...)
				orig(...)
				local s = genv.__TUAN_SILENT
				if s and s.Active and s.TargetPos then
					bfMouse.Hit = aimCFrame(s.TargetPos, s.OriginPos)
					if s.TargetPart and s.TargetPart.Parent then bfMouse.Target = s.TargetPart end
				end
			end)
			genv.__TUAN_UPDATE_HOOK = true
		end
	end)
end
hookUpdate = genv.__TUAN_UPDATE_HOOK == true

-- hook __index của chuột (Hit / Target / Origin / UnitRay)
local localMouse = lp:GetMouse()
genv.__TUAN_INDEX_HANDLER = function(self, key)
	local s = genv.__TUAN_SILENT
	if not s or not s.Active or not s.TargetPos or not rawequal(self, localMouse) then return nil end
	if key == "Hit" then
		return aimCFrame(s.TargetPos, s.OriginPos)
	elseif key == "Target" and s.TargetPart and s.TargetPart.Parent then
		return s.TargetPart
	elseif key == "Origin" and s.OriginPos then
		return aimCFrame(s.OriginPos, s.TargetPos)
	elseif key == "UnitRay" then
		local cam = Workspace.CurrentCamera
		local o = (cam and cam.CFrame.Position) or s.OriginPos or Vector3.zero
		local d = s.TargetPos - o
		if d.Magnitude > 0.05 then return Ray.new(o, d.Unit) end
	end
	return nil
end
if not genv.__TUAN_INDEX_HOOKED and type(hookmetamethod) == "function" and type(checkcaller) == "function" then
	local origIndex
	local ok = pcall(function()
		local fn = function(self, key)
			local s = genv.__TUAN_SILENT
			if s and s.Active and not checkcaller() and genv.__TUAN_INDEX_HANDLER then
				local ov = genv.__TUAN_INDEX_HANDLER(self, key)
				if ov ~= nil then return ov end
			end
			return origIndex(self, key)
		end
		origIndex = hookmetamethod(game, "__index", (type(newcclosure) == "function" and newcclosure(fn)) or fn)
	end)
	if ok then genv.__TUAN_INDEX_HOOKED = true end
end
local hookIndex = genv.__TUAN_INDEX_HOOKED == true

local hookStatus = "Mouse:" .. (bfMouse and "OK" or "không") .. " updateMouse:" .. (hookUpdate and "OK" or "không") .. " __index:" .. (hookIndex and "OK" or "không")
dbgLabel.Text = hookStatus

-- ghi đè sau khi game cập nhật chuột (priority rất muộn)
pcall(function() RunService:UnbindFromRenderStep("TUAN_SilentPost") end)
RunService:BindToRenderStep("TUAN_SilentPost", Enum.RenderPriority.Last.Value + 5, function()
	if silent.Active and silent.TargetPos and bfMouse then
		bfMouse.Hit = aimCFrame(silent.TargetPos, silent.OriginPos)
		if silent.TargetPart and silent.TargetPart.Parent then bfMouse.Target = silent.TargetPart end
	end
end)

local function clearSilent()
	silent.Active = false
	silent.TargetPos, silent.TargetPart, silent.OriginPos = nil, nil, nil
end

-- quay nhân vật về phía mục tiêu khi bấm chiêu (phím Z X C V F R hoặc click) - dành cho PC
local SKILL_KEYS = { [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true, [Enum.KeyCode.C] = true,
	[Enum.KeyCode.V] = true, [Enum.KeyCode.F] = true, [Enum.KeyCode.R] = true }
local function faceTarget()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and target.part and target.part.Parent then
		local p = predicted(target.part, root)
		local flat = Vector3.new(p.X, root.Position.Y, p.Z)
		if (flat - root.Position).Magnitude > 0.3 then root.CFrame = CFrame.lookAt(root.Position, flat) end
	end
end
connect(UIS.InputBegan, function(input)
	if UIS:GetFocusedTextBox() or not CFG.Aimbot then return end
	if SKILL_KEYS[input.KeyCode] or input.UserInputType == Enum.UserInputType.MouseButton1 then
		lastCastAt = os.clock()
		if CFG.FaceCast and target.model then faceTarget() end
	end
end)

--================= VÒNG FOV, ĐƯỜNG KẺ MỤC TIÊU, GHIM =================--

--================= AUTO COMBO =================--
-- Giả lập bấm phím thật (VirtualInputManager): game nhận y như bạn tự bấm, không gửi remote giả.
local VIM = game:GetService("VirtualInputManager")
local function tapKey(keycode)
	pcall(function()
		VIM:SendKeyEvent(true, keycode, false, game)
		task.wait(0.08) -- giữ hơi lâu hơn PC vì màn hình cảm ứng cần thời gian phản ứng
		VIM:SendKeyEvent(false, keycode, false, game)
	end)
end
-- Nhảy: bấm phím Space thật qua VirtualInputManager (để các chiêu/song-jump của fruit nghe được nút nhảy thật,
-- vì nhiều chiêu chỉ phản ứng với việc bạn THỰC SỰ bấm nút nhảy chứ không phải chỉ set thuộc tính Humanoid.Jump),
-- kèm fallback gọi thẳng API phòng khi executor không giả lập được phím.
local function doJump()
	pcall(function()
		VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
		task.wait(0.05)
		VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
	end)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then pcall(function() hum.Jump = true end) end
end
local NUM_KEYS = {
	[1] = Enum.KeyCode.One, [2] = Enum.KeyCode.Two, [3] = Enum.KeyCode.Three,
	[4] = Enum.KeyCode.Four, [5] = Enum.KeyCode.Five, [6] = Enum.KeyCode.Six,
	[7] = Enum.KeyCode.Seven, [8] = Enum.KeyCode.Eight, [9] = Enum.KeyCode.Nine,
}
local function currentToolName(char)
	if not char then return nil end
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Tool") then return c.Name end
	end
	return nil
end
-- "Mele" (tay không) = bỏ vũ khí đang cầm. Các loại còn lại: bấm số để đổi vũ khí rồi CHỜ tới khi đổi xong hẳn
-- (tối đa ~0.4s) mới cho bước kế tiếp bấm chiêu — tránh bấm Z/X trước khi vũ khí kịp đổi (bị lag) làm mất chiêu.
local function equip(kind)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if kind == "melee" then
		if hum then pcall(function() hum:UnequipTools() end) end
		for i = 1, 8 do
			if not (char and currentToolName(char)) then break end
			task.wait(0.05)
		end
		return
	end
	local keyToSend
	if kind == "sword" then keyToSend = NUM_KEYS[CFG.SwordSlot] or Enum.KeyCode.One
	elseif kind == "fruit" then keyToSend = NUM_KEYS[CFG.FruitSlot] or Enum.KeyCode.Two
	elseif kind == "gun" then keyToSend = NUM_KEYS[CFG.GunSlot] or Enum.KeyCode.Three
	end
	if not keyToSend then return end
	local before = currentToolName(char)
	tapKey(keyToSend)
	for i = 1, 8 do
		local now = char and currentToolName(char)
		if now and now ~= before then break end
		task.wait(0.05)
	end
end
-- Phím theo tên hiển thị trên nút, và tên nhóm để hiện trong chuỗi combo
local KEY_BY_LABEL = { Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F }
local GROUP_LABEL = { melee = "Melee", fruit = "Trái Blox", sword = "Kiếm", gun = "Súng" }
local function describeStep(step)
	if step.kind == "jump" then
		return "Nhảy" .. ((step.count and step.count > 1) and ("×" .. step.count) or "")
	end
	return (GROUP_LABEL[step.kind] or step.kind) .. " " .. tostring(step.label or "")
end
-- Combo giờ do người chơi tự ghép ở tab Combo (CFG.ComboSteps); chạy đúng thứ tự đã ghép.
-- Chạy 1 lần (nút/phím G) hoặc Auto Combo (phím F6, lấy từ bản gốc): bật lên là tự lặp lại liên tục
-- khi đang khoá được mục tiêu (Aimbot phải đang BẬT để có target), bấm F6 lần nữa để huỷ ngay.
local comboBusy = false
local function doComboSequence()
	local currentKind = nil -- đang cầm gì: chỉ bấm số đổi vũ khí khi ĐỔI loại, lặp lại cùng loại thì KHÔNG bấm số nữa
	-- (bấm lại số của vũ khí đang cầm sẽ làm Roblox CẤT vũ khí đó đi, khiến chiêu kế tiếp bấm sai/bấm hụt)
	for _, step in ipairs(CFG.ComboSteps) do
		if not comboBusy then break end -- bị huỷ giữa chừng (tắt menu / chết / đổi map / bấm F6 huỷ)
		local char = lp.Character
		if not (char and char.Parent) then break end
		if step.kind == "jump" then
			for i = 1, math.max(step.count or 1, 1) do
				if not comboBusy then break end
				doJump()
				task.wait(0.1) -- chờ thêm cho cú nhảy thật sự diễn ra, nhảy liên tiếp được
			end
			task.wait(math.max(CFG.ComboDelay, 0.05))
		else
			if step.kind ~= currentKind then
				equip(step.kind)
				currentKind = step.kind
				task.wait(math.max(CFG.ComboDelay, 0.05))
			end
			if CFG.FaceCast and target.model then faceTarget() end
			tapKey(step.key)
			lastCastAt = os.clock()
			task.wait(math.max(CFG.ComboDelay, 0.05))
		end
	end
end
function runCombo()
	if comboBusy or #CFG.ComboSteps == 0 then return end
	comboBusy = true
	genv.__TUAN_COMBO_RUNNING = true -- tạm ngưng Silent Aim trong lúc chạy combo, khỏi đè hướng đánh
	task.spawn(function()
		doComboSequence()
		comboBusy = false
		genv.__TUAN_COMBO_RUNNING = false
	end)
end

local autoComboThread = nil
local function stopAutoCombo()
	CFG.AutoComboOn = false
	if autoComboThread then pcall(task.cancel, autoComboThread) autoComboThread = nil end
	comboBusy = false
	genv.__TUAN_COMBO_RUNNING = false
	if autoComboRepaint then autoComboRepaint() end
end
local function startAutoCombo()
	if CFG.AutoComboOn or #CFG.ComboSteps == 0 then return end
	CFG.AutoComboOn = true
	if autoComboRepaint then autoComboRepaint() end
	autoComboThread = task.spawn(function()
		while CFG.AutoComboOn do
			local char = lp.Character
			if char and char.Parent and target.model and not comboBusy then
				comboBusy = true
				genv.__TUAN_COMBO_RUNNING = true
				doComboSequence()
				comboBusy = false
				genv.__TUAN_COMBO_RUNNING = false
			end
			task.wait(0.1) -- chưa có mục tiêu thì chờ rồi kiểm tra lại, không chiếm hết CPU
		end
	end)
end
local function toggleAutoCombo()
	if CFG.AutoComboOn then stopAutoCombo() else startAutoCombo() end
end
connect(UIS.InputBegan, function(input)
	if UIS:GetFocusedTextBox() then return end
	if CFG.ComboHotkey and input.KeyCode == Enum.KeyCode.G then runCombo() end
	if input.KeyCode == Enum.KeyCode.F6 then toggleAutoCombo() end
end)
genv.__TUAN_CLEAN_COMBO = function()
	comboBusy = false
	stopAutoCombo()
end

--================= VÒNG FOV, ĐƯỜNG KẺ MỤC TIÊU, GHIM =================--
local fovFrame = Instance.new("Frame", espGui)
fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovFrame.BackgroundTransparency = 1
fovFrame.Visible = false
Instance.new("UICorner", fovFrame).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", fovFrame)
	st.Color = Color3.fromRGB(190, 140, 255)
	st.Thickness = 1.5
end

local tLine = Instance.new("Frame", espGui)
tLine.AnchorPoint = Vector2.new(0.5, 0.5)
tLine.BorderSizePixel = 0
tLine.BackgroundColor3 = Color3.fromRGB(80, 255, 170)
tLine.Visible = false
local tDot = Instance.new("Frame", espGui)
tDot.AnchorPoint = Vector2.new(0.5, 0.5)
tDot.Size = UDim2.fromOffset(10, 10)
tDot.BackgroundColor3 = Color3.fromRGB(255, 80, 120)
tDot.BorderSizePixel = 0
tDot.Visible = false
Instance.new("UICorner", tDot).CornerRadius = UDim.new(1, 0)

local pin
local function clearPin()
	if pin then pcall(function() pin:Destroy() end) pin = nil end
end
local function setPin(model)
	if not CFG.Pin or not model then clearPin() return end
	if pin and pin.Adornee == model then return end
	clearPin()
	pin = Instance.new("Highlight")
	pin.Adornee = model
	pin.FillColor = Color3.fromRGB(80, 255, 170)
	pin.OutlineColor = Color3.fromRGB(190, 140, 255)
	pin.FillTransparency = 0.72
	pin.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	pin.Parent = espGui
end

local function drawLine(frameObj, from, to, thick)
	local d = to - from
	frameObj.Size = UDim2.fromOffset(d.Magnitude, thick)
	frameObj.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
	frameObj.Rotation = math.deg(math.atan2(d.Y, d.X))
end

--================= VÒNG LẶP CHÍNH =================--
local ENEMY, TEAM = Color3.fromRGB(255, 70, 90), Color3.fromRGB(90, 255, 150)
local lastSearch, nextStatus = 0, 0

connect(RunService.RenderStepped, function()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local now = os.clock()
	local myChar = lp.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	---------------- ESP ----------------
	local anyEsp = CFG.Box or CFG.Line or CFG.Health or CFG.NameInfo
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp then
			local o = esp[plr]
			local ok, hum, root = validChar(plr.Character)
			local team = isTeammate(plr)
			local dist = (ok and myRoot) and (root.Position - myRoot.Position).Magnitude or 0
			if anyEsp and ok and (not team or CFG.EspTeam) and dist <= CFG.EspRange then
				local pos, on = cam:WorldToViewportPoint(root.Position)
				if on and pos.Z > 0 then
					if not o then o = newEsp() esp[plr] = o end
					local color = team and TEAM or ENEMY
					local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 3, 0))
					local bottom = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
					local h = math.max(math.abs(bottom.Y - top.Y), 8)
					local w = h * 0.55
					local left = pos.X - w / 2

					o.box.Visible = CFG.Box
					if CFG.Box then
						o.boxStroke.Color = color
						o.box.Position = UDim2.fromOffset(left, top.Y)
						o.box.Size = UDim2.fromOffset(w, h)
					end

					o.line.Visible = CFG.Line
					if CFG.Line then
						o.line.BackgroundColor3 = color
						drawLine(o.line, Vector2.new(vp.X / 2, vp.Y), Vector2.new(pos.X, bottom.Y), 1.5)
					end

					local hpOn = CFG.Health
					o.hpBack.Visible = hpOn
					o.hpText.Visible = hpOn
					if hpOn then
						local mx = math.max(hum.MaxHealth, 1)
						local ratio = math.clamp(hum.Health / mx, 0, 1)
						o.hpBack.Position = UDim2.fromOffset(left - 6, top.Y)
						o.hpBack.Size = UDim2.fromOffset(3, h)
						o.hpFill.Size = UDim2.fromScale(1, ratio)
						o.hpFill.BackgroundColor3 = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(70, 255, 110), ratio)
						o.hpText.Text = math.floor(hum.Health) .. "/" .. math.floor(mx)
						o.hpText.Position = UDim2.fromOffset(pos.X, top.Y + h + 2)
					end

					o.name.Visible = CFG.NameInfo
					if CFG.NameInfo then
						o.name.TextColor3 = color
						o.name.Text = plr.DisplayName .. " [" .. math.floor(dist) .. "m]"
						o.name.Position = UDim2.fromOffset(pos.X, top.Y - 2)
					end
				elseif o then
					hideEsp(o)
				end
			elseif o then
				hideEsp(o)
			end
		end
	end

	---------------- AIM ----------------
	local crosshairMode = CFG.Crosshair
	fovFrame.Visible = CFG.ShowFov and CFG.Aimbot and crosshairMode
	if fovFrame.Visible then
		local c = screenCenter(cam)
		fovFrame.Position = UDim2.fromOffset(c.X, c.Y)
		fovFrame.Size = UDim2.fromOffset(CFG.Fov * 2, CFG.Fov * 2)
	end

	if not CFG.Aimbot then
		clearSilent()
		target.model, target.part, target.pos = nil, nil, nil
		tLine.Visible, tDot.Visible = false, false
		clearPin()
		return
	end

	if now - lastSearch >= 0.04 then
		lastSearch = now
		local b = findTarget()
		if b then
			target.model, target.hum, target.part, target.dist = b.model, b.hum, b.part, b.dist
		else
			target.model, target.hum, target.part, target.pos = nil, nil, nil, nil
		end
	end

	local valid = target.model and target.part and target.part.Parent and target.hum and target.hum.Health > 0
	if not valid then
		target.model, target.part, target.pos = nil, nil, nil
		clearSilent()
		tLine.Visible, tDot.Visible = false, false
		clearPin()
		if now > nextStatus then nextStatus = now + 0.3 dbgLabel.Text = hookStatus .. "\nMục tiêu: không có" end
		return
	end

	setPin(target.model)
	local aimPos = predicted(target.part, myRoot)
	target.pos = aimPos

	local lockNow = (not CFG.OnlyOnCast) or (now - lastCastAt) <= 0.45
	if lockNow and CFG.Silent and not genv.__TUAN_COMBO_RUNNING then
		silent.Active = true
		silent.TargetPos = aimPos
		silent.TargetPart = target.part
		silent.OriginPos = myRoot and myRoot.Position or nil
		if bfMouse then
			bfMouse.Hit = aimCFrame(aimPos, silent.OriginPos)
			bfMouse.Target = target.part
		end
		local tool = myChar and myChar:FindFirstChildOfClass("Tool")
		local mp = tool and tool:FindFirstChild("MousePos")
		if mp and mp:IsA("Vector3Value") then mp.Value = aimPos end
	else
		clearSilent()
	end

	if CFG.FaceAlways and myRoot then faceTarget() end

	-- đường kẻ và chấm dự đoán
	local sp, on = cam:WorldToViewportPoint(target.part.Position)
	if on and sp.Z > 0 then
		tLine.Visible = true
		drawLine(tLine, Vector2.new(vp.X / 2, vp.Y * 0.88), Vector2.new(sp.X, sp.Y), 1.6)
	else
		tLine.Visible = false
	end
	local pp, pon = cam:WorldToViewportPoint(aimPos)
	tDot.Visible = pon and pp.Z > 0
	if tDot.Visible then tDot.Position = UDim2.fromOffset(pp.X, pp.Y) end

	if now > nextStatus then
		nextStatus = now + 0.3
		dbgLabel.Text = hookStatus .. "\n" .. string.format("Khóa: %s | %.0f studs | máu %d", target.model.Name, target.dist, target.hum.Health)
	end
end)

-- khoá camera (tuỳ chọn): chạy sau camera của game để không bị ghi đè
pcall(function() RunService:UnbindFromRenderStep("TUAN_CamLock") end)
RunService:BindToRenderStep("TUAN_CamLock", Enum.RenderPriority.Camera.Value + 1, function()
	if CFG.Aimbot and CFG.CamLock and target.pos then
		local cam = Workspace.CurrentCamera
		if cam then cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, target.pos), 0.4) end
	end
end)

--================= CHẠY NHANH / NHẢY CAO =================--
-- Blox Fruits liên tục đặt lại WalkSpeed/JumpPower nên không dùng 2 thuộc tính đó:
-- chạy nhanh = dịch chuyển thêm theo hướng đang đi; nhảy cao = bơm vận tốc lên mỗi lần nhảy (nhảy liên tục được)
connect(RunService.Heartbeat, function(dt)
	if not CFG.Speed then return end
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then return end
	local dir = hum.MoveDirection
	if dir.Magnitude > 0.1 then
		local extra = math.max(0, CFG.SpeedValue - hum.WalkSpeed)
		hrp.CFrame = hrp.CFrame + dir.Unit * extra * dt
	end
end)

local lastJump = 0
local function doJump()
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then return end
	local v = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(v.X, CFG.JumpPower, v.Z)
	lastJump = os.clock()
end
connect(UIS.JumpRequest, function()
	if CFG.Jump then doJump() end
end)
connect(RunService.Heartbeat, function()
	if not CFG.Jump then return end
	local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	-- giữ nút nhảy -> lặp lại sau mỗi 0,25 giây
	if hum and hum.Jump and os.clock() - lastJump > 0.25 then doJump() end
end)

--================= ĐI TRÊN MẶT NƯỚC =================--
-- Nước trong Blox Fruits là Terrain (địa hình), không phải 1 Part cố định tên "WaterBase-Plane"
-- (phần đó không có thật nên bản cũ luôn đo được Y=0 -> tấm sàn ảo đặt sai chỗ, không có tác dụng).
-- Cách mới: mỗi khung hình bắn 1 tia thẳng xuống dưới chân để tìm đúng mặt nước Terrain ở vị trí hiện tại,
-- rồi tắt trạng thái Bơi (Swimming) của Humanoid và giữ nhân vật nổi ngay trên mặt nước đó.
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false -- false = tia CÓ dò được mặt nước Terrain
local inWater = false

local function findWaterY(hrp, char)
	waterParams.FilterDescendantsInstances = { char }
	local origin = hrp.Position + Vector3.new(0, 6, 0)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -40, 0), waterParams)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y
	end
	return nil
end

connect(RunService.Heartbeat, function()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then return end
	if not CFG.WaterWalk then
		if inWater then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
			inWater = false
		end
		return
	end
	local waterY = findWaterY(hrp, char)
	-- chỉ nổi khi đang ở sát/trên mặt nước (lặn sâu xuống dưới thì thôi, khỏi kéo ngược lên)
	if waterY and hrp.Position.Y <= waterY + 3 then
		if not inWater then
			inWater = true
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) end)
		end
		if hum:GetState() == Enum.HumanoidStateType.Swimming then
			hum:ChangeState(Enum.HumanoidStateType.Running)
		end
		if hrp.Position.Y < waterY - 0.2 then
			local pos = hrp.Position
			hrp.CFrame = CFrame.new(pos.X, waterY, pos.Z) * (hrp.CFrame - hrp.CFrame.Position)
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0), v.Z)
		end
	elseif inWater then
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
		inWater = false
	end
end)

--================= NÚT TRÊN MENU =================--
list = pageAim
addToggle("Bật Aimbot", "Aimbot")
addToggle("Silent Aim", "Silent")
addToggle("Khoá camera", "CamLock")
addToggle("Dự đoán chuyển động", "Predict")
addSlider("Độ mạnh dự đoán", "PredictStrength", 0.4, 2.0, 0.1)
addToggle("Bỏ qua đồng đội", "IgnoreTeam")
addToggle("Cả quái NPC", "NPC")
addToggle("Chỉ khoá khi bấm chiêu", "OnlyOnCast")
addToggle("Ưu tiên gần tâm (FOV)", "Crosshair")
addToggle("Hiện vòng FOV", "ShowFov")
addToggle("Ghim mục tiêu", "Pin")
addSlider("Tầm ngắm", "Range", 30, 500, 10)
addSlider("Bán kính FOV", "Fov", 40, 600, 10)

list = pageEsp
addToggle("ESP Box", "Box")
addToggle("ESP Line", "Line")
addToggle("ESP Máu", "Health")
addToggle("ESP Tên + khoảng cách", "NameInfo")
addToggle("Hiện cả đồng đội", "EspTeam")
addSlider("Tầm ESP", "EspRange", 100, 5000, 50)

list = pageMove
addToggle("Chạy nhanh", "Speed")
addSlider("Tốc độ", "SpeedValue", 16, 300, 2)
addToggle("Nhảy cao (nhảy liên tục)", "Jump")
addSlider("Lực nhảy", "JumpPower", 50, 300, 5)
addToggle("Đi trên mặt nước", "WaterWalk")

--================= TAB COMBO: tự ghép combo bằng tay =================--
do
	local comboOrder = 0
	local function cOrder() comboOrder += 1 return comboOrder end

	local function sectionLabel(txt)
		local l = Instance.new("TextLabel", pageCombo)
		l.LayoutOrder = cOrder()
		l.Size = UDim2.new(1, 0, 0, 18)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextSize = 12
		l.TextColor3 = ACCENT
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = txt
		return l
	end

	local function comboButton(label, cb)
		local b = Instance.new("TextButton", pageCombo)
		b.LayoutOrder = cOrder()
		b.Size = UDim2.new(1, 0, 0, 32)
		b.BackgroundColor3 = ACCENT
		b.BackgroundTransparency = 0.1
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = label
		b.AutoButtonColor = false
		Instance.new("UICorner", b)
		b.MouseButton1Click:Connect(function() cb() end)
		return b
	end

	local function comboToggle(label, key, onChange)
		local b = Instance.new("TextButton", pageCombo)
		b.LayoutOrder = cOrder()
		b.Size = UDim2.new(1, 0, 0, 32)
		b.BackgroundTransparency = 0.15
		b.Font = Enum.Font.Gotham
		b.TextSize = 12
		b.TextWrapped = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.Text = label
		Instance.new("UICorner", b)
		local pad = Instance.new("UIPadding", b)
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 22)
		local dot = Instance.new("Frame", b)
		dot.Size = UDim2.fromOffset(10, 10)
		dot.AnchorPoint = Vector2.new(1, 0.5)
		dot.Position = UDim2.new(1, -8, 0.5, 0)
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		local function paint()
			b.BackgroundColor3 = CFG[key] and BTN_ON or BTN_OFF
			dot.BackgroundColor3 = CFG[key] and Color3.fromRGB(110, 255, 170) or Color3.fromRGB(120, 120, 135)
		end
		paint()
		b.MouseButton1Click:Connect(function()
			CFG[key] = not CFG[key]
			paint()
			if onChange then onChange(CFG[key]) end
		end)
		return b
	end

	local function comboSlider(label, key, minV, maxV, step)
		local row = Instance.new("Frame", pageCombo)
		row.LayoutOrder = cOrder()
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = BTN_OFF
		row.BackgroundTransparency = 0.15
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
			local rel = (CFG[key] - minV) / (maxV - minV)
			fill.Size = UDim2.new(rel, 0, 1, 0)
			knob.Position = UDim2.new(rel, 0, 0.5, 0)
			lbl.Text = label .. ": " .. tostring(CFG[key])
		end
		refresh()

		local function setFromX(x)
			local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			local v = minV + rel * (maxV - minV)
			v = math.floor(v / step + 0.5) * step
			CFG[key] = math.clamp(math.floor(v * 100 + 0.5) / 100, minV, maxV)
			refresh()
		end

		local hit = Instance.new("TextButton", row)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Position = UDim2.new(0, 4, 1, -28)
		hit.Size = UDim2.new(1, -8, 0, 28)
		local dragging = false
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				pageCombo.ScrollingEnabled = false
				setFromX(i.Position.X)
			end
		end)
		connect(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				setFromX(i.Position.X)
			end
		end)
		connect(UIS.InputEnded, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				pageCombo.ScrollingEnabled = true
			end
		end)
		return { refresh = refresh }
	end

	comboButton("▶  Chạy Combo Ngay (1 lần)", runCombo)

	-- Auto Combo (lấy từ bản gốc MarciPvP): bấm F6 là tự lặp lại combo liên tục khi đang khoá mục tiêu,
	-- bấm F6 lần nữa để huỷ ngay. Khác nút "Chạy Combo Ngay" ở chỗ nó KHÔNG tự tắt sau 1 lần.
	do
		local b = Instance.new("TextButton", pageCombo)
		b.LayoutOrder = cOrder()
		b.Size = UDim2.new(1, 0, 0, 32)
		b.BackgroundTransparency = 0.15
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.TextWrapped = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.Text = "Auto Combo (phím F6): tự lặp liên tục khi đang khoá mục tiêu (cần bật Aimbot)"
		Instance.new("UICorner", b)
		local pad = Instance.new("UIPadding", b)
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 22)
		local dot = Instance.new("Frame", b)
		dot.Size = UDim2.fromOffset(10, 10)
		dot.AnchorPoint = Vector2.new(1, 0.5)
		dot.Position = UDim2.new(1, -8, 0.5, 0)
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		local function paint()
			b.BackgroundColor3 = CFG.AutoComboOn and BTN_ON or BTN_OFF
			dot.BackgroundColor3 = CFG.AutoComboOn and Color3.fromRGB(110, 255, 170) or Color3.fromRGB(120, 120, 135)
		end
		paint()
		autoComboRepaint = paint
		b.MouseButton1Click:Connect(toggleAutoCombo)
	end

	comboToggle("Bật phím tắt G để chạy combo 1 lần", "ComboHotkey")
	comboSlider("Giãn cách giữa bước (giây)", "ComboDelay", 0.05, 0.4, 0.01)
	sectionLabel("Ô vũ khí (phím số để chuyển sang kiếm/trái Blox/súng)")
	comboSlider("Ô kiếm (phím số)", "SwordSlot", 1, 9, 1)
	comboSlider("Ô trái Blox (phím số)", "FruitSlot", 1, 9, 1)
	comboSlider("Ô súng (phím số)", "GunSlot", 1, 9, 1)

	sectionLabel("TỰ GHÉP COMBO — bấm các nút dưới đây theo đúng thứ tự muốn đánh")

	-- khung hiện chuỗi combo đang ghép
	local dispFrame = Instance.new("Frame", pageCombo)
	dispFrame.LayoutOrder = cOrder()
	dispFrame.Size = UDim2.new(1, 0, 0, 56)
	dispFrame.BackgroundColor3 = PANEL
	dispFrame.BackgroundTransparency = 0.1
	dispFrame.ClipsDescendants = false
	Instance.new("UICorner", dispFrame).CornerRadius = UDim.new(0, 8)
	local dispPad = Instance.new("UIPadding", dispFrame)
	dispPad.PaddingTop = UDim.new(0, 6)
	dispPad.PaddingLeft = UDim.new(0, 8)
	dispPad.PaddingRight = UDim.new(0, 8)
	local displayLabel = Instance.new("TextLabel", dispFrame)
	displayLabel.Size = UDim2.new(1, 0, 1, 0)
	displayLabel.BackgroundTransparency = 1
	displayLabel.Font = Enum.Font.Gotham
	displayLabel.TextSize = 12
	displayLabel.TextWrapped = true
	displayLabel.TextColor3 = Color3.new(1, 1, 1)
	displayLabel.TextXAlignment = Enum.TextXAlignment.Left
	displayLabel.TextYAlignment = Enum.TextYAlignment.Top

	local function refreshComboDisplay()
		if #CFG.ComboSteps == 0 then
			displayLabel.Text = "(chưa có bước nào — bấm các nút Z/X/C/V/F bên dưới để thêm)"
			return
		end
		local parts = {}
		for i, st in ipairs(CFG.ComboSteps) do
			parts[#parts + 1] = i .. "." .. describeStep(st)
		end
		displayLabel.Text = table.concat(parts, "  →  ")
	end
	refreshComboDisplay()

	-- một hàng nút Z/X/C/V/F cho một nhóm vũ khí
	local function chipRow(groupLabel, kind, keyLabels)
		sectionLabel(groupLabel)
		local row = Instance.new("Frame", pageCombo)
		row.LayoutOrder = cOrder()
		row.Size = UDim2.new(1, 0, 0, 32)
		row.BackgroundTransparency = 1
		local lay = Instance.new("UIListLayout", row)
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.Padding = UDim.new(0, 6)
		for _, lbl in ipairs(keyLabels) do
			local b = Instance.new("TextButton", row)
			b.Size = UDim2.new(0, 42, 1, 0)
			b.BackgroundColor3 = BTN_OFF
			b.Text = lbl
			b.Font = Enum.Font.GothamBold
			b.TextSize = 13
			b.TextColor3 = Color3.new(1, 1, 1)
			b.AutoButtonColor = false
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
			b.MouseButton1Click:Connect(function()
				table.insert(CFG.ComboSteps, { kind = kind, key = KEY_BY_LABEL[lbl], label = lbl })
				refreshComboDisplay()
			end)
		end
	end

	chipRow("Melee (tay không)", "melee", { "Z", "X", "C" })
	chipRow("Trái Blox", "fruit", { "Z", "X", "C", "V", "F" })
	chipRow("Kiếm", "sword", { "Z", "X" })
	chipRow("Súng", "gun", { "Z", "X" })

	-- nhảy: tự chọn số lần nhảy liên tiếp rồi thêm vào combo
	sectionLabel("Nhảy (chỉnh số lần muốn nhảy rồi bấm Thêm)")
	local jumpSlider = comboSlider("Số lần nhảy khi thêm", "JumpAddCount", 1, 5, 1)
	comboButton("+ Thêm bước Nhảy", function()
		table.insert(CFG.ComboSteps, { kind = "jump", count = CFG.JumpAddCount })
		refreshComboDisplay()
	end)

	-- xoá bước cuối / xoá hết, đặt cạnh nhau
	local ctrlRow = Instance.new("Frame", pageCombo)
	ctrlRow.LayoutOrder = cOrder()
	ctrlRow.Size = UDim2.new(1, 0, 0, 32)
	ctrlRow.BackgroundTransparency = 1
	local ctrlLay = Instance.new("UIListLayout", ctrlRow)
	ctrlLay.FillDirection = Enum.FillDirection.Horizontal
	ctrlLay.Padding = UDim.new(0, 8)
	local function smallBtn(label, cb)
		local b = Instance.new("TextButton", ctrlRow)
		b.Size = UDim2.new(0.5, -4, 1, 0)
		b.BackgroundColor3 = BTN_OFF
		b.Text = label
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.TextColor3 = Color3.new(1, 1, 1)
		b.AutoButtonColor = false
		Instance.new("UICorner", b)
		b.MouseButton1Click:Connect(cb)
	end
	smallBtn("Xoá bước cuối", function()
		table.remove(CFG.ComboSteps)
		refreshComboDisplay()
	end)
	smallBtn("Xoá hết", function()
		table.clear(CFG.ComboSteps)
		refreshComboDisplay()
	end)

	sectionLabel("Mẹo: có thể bấm lặp lại cùng một nút nhiều lần nếu muốn đánh lại chiêu đó")

	-- nút nổi Combo: bấm để chạy combo ngay, kéo để dời chỗ (tạo trước, rồi đồng bộ với toggle ở trên)
	comboToggle("Hiện nút nổi Combo (bấm để chạy combo nhanh)", "ComboFloatVisible", function(v)
		if comboFloatBtn then comboFloatBtn.Visible = v end
	end)
end
