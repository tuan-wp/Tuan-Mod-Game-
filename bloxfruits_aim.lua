--// BLOX FRUITS MENU: ESP Box / ESP Line / FOV / Aimbot / Silent Aim  (Delta X)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local lp = Players.LocalPlayer
local mouse = lp:GetMouse()

--================= CẤU HÌNH =================--
local CFG = {
	Box = false, Line = false, Name = false, ShowFov = false,
	Aimbot = false, Silent = false,
	TeamCheck = true, WallCheck = false, Predict = true, Head = true,
	Wide = false,       -- Silent: đổi Vector3 ở MỌI remote (mạnh hơn nhưng dễ lỗi)
	Log = false,        -- ghi lại các remote game gửi lên (để báo lỗi)
	Fov = 150,          -- bán kính vòng FOV (pixel)
	Smooth = 0.35,      -- độ mượt khoá camera (0..1, càng lớn càng gắt)
	PredictTime = 0.1,  -- giây dự đoán vị trí
}
local ENEMY_COLOR = Color3.fromRGB(255, 70, 70)
local TEAM_COLOR = Color3.fromRGB(90, 255, 130)

--================= GUI GỐC =================--
local parentGui = (gethui and gethui()) or game:GetService("CoreGui")
for _, n in ipairs({ "BFMenu", "BFEsp" }) do
	pcall(function() if parentGui:FindFirstChild(n) then parentGui[n]:Destroy() end end)
end

-- lớp vẽ ESP / vòng FOV (phủ toàn màn hình, không bị lệch thanh trên)
local espGui = Instance.new("ScreenGui")
espGui.Name = "BFEsp"
espGui.IgnoreGuiInset = true
espGui.ResetOnSpawn = false
espGui.DisplayOrder = 5
espGui.Parent = parentGui

-- lớp menu
local gui = Instance.new("ScreenGui")
gui.Name = "BFMenu"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = parentGui

--================= MENU =================--
local ACCENT = Color3.fromRGB(255, 120, 60)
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

-- thanh tiêu đề có avatar
local bar = Instance.new("Frame", frame)
bar.Size = UDim2.new(1, 0, 0, 34)
bar.BackgroundColor3 = PANEL
bar.BorderSizePixel = 0
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 10)

local avatar = Instance.new("ImageLabel", bar)
avatar.Size = UDim2.fromOffset(26, 26)
avatar.Position = UDim2.fromOffset(8, 4)
avatar.BackgroundColor3 = BTN_OFF
avatar.BorderSizePixel = 0
Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", avatar)
	st.Color = ACCENT
	st.Thickness = 1.5
end
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
	end)
	if ok then avatar.Image = img end
end)

local title = Instance.new("TextLabel", bar)
title.Size = UDim2.new(1, -90, 1, 0)
title.Position = UDim2.fromOffset(42, 0)
title.BackgroundTransparency = 1
title.Text = "BLOX FRUITS  •  " .. lp.DisplayName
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

-- thanh bên (tab dọc)
local sidebar = Instance.new("Frame", frame)
sidebar.Position = UDim2.fromOffset(8, 42)
sidebar.Size = UDim2.new(0, 100, 1, -50)
sidebar.BackgroundColor3 = PANEL
sidebar.BorderSizePixel = 0
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
do
	local l = Instance.new("UIListLayout", sidebar)
	l.Padding = UDim.new(0, 6)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	Instance.new("UIPadding", sidebar).PaddingTop = UDim.new(0, 8)
end

-- vùng nội dung
local body = Instance.new("Frame", frame)
body.Position = UDim2.fromOffset(116, 42)
body.Size = UDim2.new(1, -124, 1, -50)
body.BackgroundTransparency = 1

local pageLayouts = {}
local function makePage()
	local p = Instance.new("ScrollingFrame", body)
	p.Size = UDim2.new(1, 0, 1, -34)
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

local pageAim, pageEsp = makePage(), makePage()
pageEsp.Visible = false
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
		dot.BackgroundColor3 = CFG[key] and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(120, 120, 130)
	end
	paint()
	b.MouseButton1Click:Connect(function()
		CFG[key] = not CFG[key]
		paint()
	end)
end

-- hàng chỉnh số (- giá trị +)
local function addStepper(label, key, step, minV, maxV)
	order += 1
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	row.BackgroundColor3 = BTN_OFF
	Instance.new("UICorner", row)
	local function btn(txt, anchorX)
		local b = Instance.new("TextButton", row)
		b.Size = UDim2.new(0, 28, 1, -8)
		b.AnchorPoint = Vector2.new(anchorX, 0.5)
		b.Position = UDim2.new(anchorX, anchorX == 0 and 4 or -4, 0.5, 0)
		b.Text = txt
		b.BackgroundColor3 = PANEL
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 16
		Instance.new("UICorner", b)
		return b
	end
	local minus, plus = btn("-", 0), btn("+", 1)
	local lbl = Instance.new("TextLabel", row)
	lbl.Size = UDim2.new(1, -72, 1, 0)
	lbl.Position = UDim2.fromOffset(36, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 12
	local function upd() lbl.Text = label .. ": " .. tostring(CFG[key]) end
	upd()
	minus.MouseButton1Click:Connect(function() CFG[key] = math.floor(math.max(minV, CFG[key] - step) * 100 + 0.5) / 100 upd() end)
	plus.MouseButton1Click:Connect(function() CFG[key] = math.floor(math.min(maxV, CFG[key] + step) * 100 + 0.5) / 100 upd() end)
end

local function addButton(name, callback)
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.BackgroundColor3 = Color3.fromRGB(40, 60, 100)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 12
	b.TextWrapped = true
	b.Text = name
	Instance.new("UICorner", b)
	b.MouseButton1Click:Connect(callback)
end

-- khung trạng thái
local dbgLabel = Instance.new("TextLabel", body)
dbgLabel.Position = UDim2.new(0, 0, 1, -30)
dbgLabel.Size = UDim2.new(1, 0, 0, 30)
dbgLabel.BackgroundColor3 = PANEL
dbgLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
dbgLabel.Font = Enum.Font.Code
dbgLabel.TextSize = 11
dbgLabel.TextWrapped = true
dbgLabel.TextXAlignment = Enum.TextXAlignment.Left
dbgLabel.Text = "Trạng thái: -"
Instance.new("UICorner", dbgLabel)
Instance.new("UIPadding", dbgLabel).PaddingLeft = UDim.new(0, 8)
local function setDebug(t) dbgLabel.Text = "Trạng thái: " .. tostring(t) end

--================= VÒNG FOV =================--
local fovFrame = Instance.new("Frame", espGui)
fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovFrame.Position = UDim2.fromScale(0.5, 0.5)
fovFrame.BackgroundTransparency = 1
fovFrame.Visible = false
Instance.new("UICorner", fovFrame).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", fovFrame)
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 1.5
end

--================= ESP =================--
local objs = {} -- [Player] = {box, line, name}

local function newObjs()
	local o = {}
	o.box = Instance.new("Frame", espGui)
	o.box.BackgroundTransparency = 1
	o.box.BorderSizePixel = 0
	o.boxStroke = Instance.new("UIStroke", o.box)
	o.boxStroke.Thickness = 1.5

	o.line = Instance.new("Frame", espGui)
	o.line.AnchorPoint = Vector2.new(0.5, 0.5)
	o.line.BorderSizePixel = 0

	o.name = Instance.new("TextLabel", espGui)
	o.name.AnchorPoint = Vector2.new(0.5, 1)
	o.name.Size = UDim2.fromOffset(160, 14)
	o.name.BackgroundTransparency = 1
	o.name.Font = Enum.Font.GothamBold
	o.name.TextSize = 12
	o.name.TextStrokeTransparency = 0.3
	return o
end

local function hideObjs(o)
	o.box.Visible = false
	o.line.Visible = false
	o.name.Visible = false
end

local function removeObjs(plr)
	local o = objs[plr]
	if not o then return end
	o.box:Destroy() o.line:Destroy() o.name:Destroy()
	objs[plr] = nil
end
Players.PlayerRemoving:Connect(removeObjs)

--================= CHỌN MỤC TIÊU =================--
local target = { char = nil, part = nil, pos = nil }

local function isTeammate(plr)
	return plr.Team ~= nil and lp.Team ~= nil and plr.Team == lp.Team
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function visible(cam, part, char)
	rayParams.FilterDescendantsInstances = { lp.Character, char }
	local origin = cam.CFrame.Position
	return workspace:Raycast(origin, part.Position - origin, rayParams) == nil
end

local hookStatus = ""
local nextDbg = 0
local silentHits = 0
--================= VÒNG LẶP CHÍNH =================--
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local center = Vector2.new(vp.X / 2, vp.Y / 2)

	fovFrame.Visible = CFG.ShowFov or CFG.Aimbot or CFG.Silent
	fovFrame.Size = UDim2.fromOffset(CFG.Fov * 2, CFG.Fov * 2)

	local best, bestPart, bestDist = nil, nil, math.huge

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp then
			local o = objs[plr]
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")

			if hum and hrp and hum.Health > 0 then
				local pos, onScreen = cam:WorldToViewportPoint(hrp.Position)
				local team = isTeammate(plr)

				-- ESP
				if (CFG.Box or CFG.Line or CFG.Name) and onScreen then
					if not o then o = newObjs() objs[plr] = o end
					local color = team and TEAM_COLOR or ENEMY_COLOR
					local top = cam:WorldToViewportPoint(hrp.Position + Vector3.new(0, 3, 0))
					local bottom = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.2, 0))
					local h = math.abs(bottom.Y - top.Y)
					local w = h * 0.55

					o.box.Visible = CFG.Box
					if CFG.Box then
						o.boxStroke.Color = color
						o.box.Position = UDim2.fromOffset(pos.X - w / 2, top.Y)
						o.box.Size = UDim2.fromOffset(w, h)
					end

					o.line.Visible = CFG.Line
					if CFG.Line then
						local from = Vector2.new(center.X, vp.Y)
						local to = Vector2.new(pos.X, bottom.Y)
						local d = to - from
						o.line.BackgroundColor3 = color
						o.line.Size = UDim2.fromOffset(d.Magnitude, 1.5)
						o.line.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
						o.line.Rotation = math.deg(math.atan2(d.Y, d.X))
					end

					o.name.Visible = CFG.Name
					if CFG.Name then
						local myRoot = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
						local dist = myRoot and math.floor((hrp.Position - myRoot.Position).Magnitude) or 0
						o.name.TextColor3 = color
						o.name.Text = plr.DisplayName .. " [" .. dist .. "m]"
						o.name.Position = UDim2.fromOffset(pos.X, top.Y - 2)
					end
				elseif o then
					hideObjs(o)
				end

				-- chọn mục tiêu trong vòng FOV (gần tâm màn hình nhất)
				if (CFG.Aimbot or CFG.Silent) and onScreen and not (CFG.TeamCheck and team) then
					local part = (CFG.Head and char:FindFirstChild("Head")) or hrp
					local sp = cam:WorldToViewportPoint(part.Position)
					local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
					if d <= CFG.Fov and d < bestDist and (not CFG.WallCheck or visible(cam, part, char)) then
						best, bestPart, bestDist = char, part, d
					end
				end
			elseif o then
				hideObjs(o)
			end
		end
	end

	-- vị trí nhắm (có dự đoán chuyển động)
	if best and bestPart then
		local pos = bestPart.Position
		if CFG.Predict then
			local hrp = best:FindFirstChild("HumanoidRootPart")
			if hrp then pos = pos + hrp.AssemblyLinearVelocity * CFG.PredictTime end
		end
		target.char, target.part, target.pos = best, bestPart, pos
	else
		target.char, target.part, target.pos = nil, nil, nil
	end

	-- hiển thị mục tiêu hiện tại (cập nhật 3 lần/giây)
	if os.clock() > nextDbg then
		nextDbg = os.clock() + 0.33
		if CFG.Aimbot or CFG.Silent then
			local d = target.char and (target.char.Name .. " (" .. math.floor(bestDist) .. "px)") or "không có ai trong vòng FOV"
			setDebug(hookStatus .. " | Đổi: " .. silentHits .. " | Mục tiêu: " .. d)
		end
	end
end)

-- khoá camera: chạy SAU script camera của Roblox/game (nếu không sẽ bị camera ghi đè)
pcall(function() RunService:UnbindFromRenderStep("BFAimLock") end)
RunService:BindToRenderStep("BFAimLock", Enum.RenderPriority.Camera.Value + 1, function()
	if CFG.Aimbot and target.pos then
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, target.pos), CFG.Smooth)
		end
	end
end)

--================= SILENT AIM =================--
-- 2 cách: (1) trả về Mouse.Hit/Target giả, (2) đổi Vector3/CFrame trong remote bắn chiêu
local hookMouse, hookRemote = false, false
local SILENT_REMOTES = { RemoteEvent = true, CommE = true, CommF_ = false }
local logOrder, logCount, logSample = {}, {}, {}

local function logRemote(name, args)
	local types = {}
	for i = 1, args.n do types[i] = typeof(args[i]) end
	local key = name .. "(" .. table.concat(types, ",") .. ")"
	if not logCount[key] then
		if #logOrder >= 40 then return end
		logOrder[#logOrder + 1] = key
		logSample[key] = tostring(args[1]):sub(1, 30)
		logCount[key] = 0
	end
	logCount[key] += 1
end

if hookmetamethod and newcclosure then
	-- (1) Mouse.Hit / Mouse.Target
	local ok1 = pcall(function()
		local old
		old = hookmetamethod(game, "__index", newcclosure(function(self, key)
			if CFG.Silent and target.pos and self == mouse and not (checkcaller and checkcaller()) then
				if key == "Hit" then
					return CFrame.new(target.pos)
				elseif key == "Target" then
					return target.part
				end
			end
			return old(self, key)
		end))
	end)
	hookMouse = ok1

	-- (2) remote bắn chiêu
	local ok2 = pcall(function()
		local old
		old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			local method = getnamecallmethod()
			if method == "FireServer" and not (checkcaller and checkcaller()) then
				local okName, name = pcall(function() return self.Name end)
				name = okName and name or "?"
				if CFG.Log or (CFG.Silent and target.pos) then
					local args = table.pack(...)
					if CFG.Log then logRemote(name, args) end
					if CFG.Silent and target.pos and (CFG.Wide or (name == "RemoteEvent" and typeof(args[1]) == "Vector3") or name == "CommE") then
						local changed = false
						for i = 1, args.n do
							local v = args[i]
							if typeof(v) == "Vector3" then
								args[i] = target.pos
								changed = true
								break
							elseif typeof(v) == "CFrame" then
								args[i] = CFrame.new(target.pos)
								changed = true
								break
							end
						end
						if changed then
							silentHits += 1
							return old(self, table.unpack(args, 1, args.n))
						end
					end
				end
			end
			return old(self, ...)
		end))
	end)
	hookRemote = ok2
end
hookStatus = "Mouse:" .. (hookMouse and "OK" or "LỖI") .. " Remote:" .. (hookRemote and "OK" or "LỖI")
setDebug(hookStatus)

--================= NÚT TRÊN MENU =================--
list = pageAim
addToggle("Aimbot (khoá camera)", "Aimbot")
addToggle("Silent Aim", "Silent")
addToggle("Kiểm tra đội", "TeamCheck")
addToggle("Kiểm tra tường", "WallCheck")
addToggle("Dự đoán di chuyển", "Predict")
addToggle("Nhắm đầu", "Head")
addToggle("Silent: mọi remote", "Wide")
addToggle("Ghi log remote", "Log")
addButton("Copy log remote", function()
	local lines = {}
	for _, k in ipairs(logOrder) do
		lines[#lines + 1] = k .. "  x" .. logCount[k] .. "  arg1=" .. logSample[k]
	end
	local txt = #lines > 0 and table.concat(lines, "\n") or "(chưa có log, bật Ghi log rồi dùng chiêu)"
	if setclipboard then
		setclipboard(txt)
		setDebug("Đã copy " .. #lines .. " loại remote, dán vào chat gửi mình")
	else
		setDebug("Executor không hỗ trợ setclipboard")
	end
end)
addStepper("FOV", "Fov", 10, 40, 400)
addStepper("Mượt", "Smooth", 0.05, 0.05, 1)

list = pageEsp
addToggle("ESP Box", "Box")
addToggle("ESP Line", "Line")
addToggle("ESP Tên/Khoảng cách", "Name")
addToggle("Hiện vòng FOV", "ShowFov")
