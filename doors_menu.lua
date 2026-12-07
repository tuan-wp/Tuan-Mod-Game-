--// DOORS MENU (Delta X friendly) - Fullbright / Door ESP Box / Key ESP
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")

local lp = Players.LocalPlayer

--================= CONFIG =================--
local DANGER_RADIUS = 200   -- studs: Rush/Ambush tới gần mức này mới chui tủ
local FLY_HEIGHT    = 150   -- cao hơn vị trí đứng bao nhiêu (nóc nhà)
local MAX_HOLD      = 120   -- giới hạn an toàn ở trên cao
local AFTER_GONE    = 1.5   -- chờ thêm sau khi quái biến mất
local HOLD_TIME     = 10    -- giây ở trên cao
local UP_TIME       = 2.5   -- bay lên từ từ (giây)
local DOWN_TIME     = 2.5   -- bay xuống từ từ (giây)
local DANGER_NAMES  = { RushMoving = true, AmbushMoving = true }
local AFTER_GONE_AMBUSH = 7 -- Ambush quay lại nhiều lần, chờ lâu hơn sau khi nó biến mất

--================= STATE =================--
local S = { BrambleESP = false, WallPass = false, WPBtn = false, AMandrake = false, MonumentESP = false, VineLeverESP = false, Fullbright = false, DoorESP = false, KeyESP = false, AntiDanger = false, Speed = false, Seek = false, HideFirst = false, AntiEnt = false, LeverESP = false, BookESP = false, FigureESP = false, AutoCode = false, Notify = false, ItemESP = false, FuseESP = false, LowGfx = false, PlayerESP = false, FastDoor = false, AutoSeek = false, EntityESP = false, AntiMine = false, MineESP = false, MineAuto = false, GiggleESP = false, AutoSeekMines = false, GrumbleESP = false, ThirdPerson = false, AnchorPress = false, SeekPath = false, EyePath = false, AutoMinecart = false, AntiSeek = false, NoFall = false, Fly = false, FlyBtn = false, CanJump = false, JumpBtn = false, InfJump = false }
local MX = { keys = setmetatable({}, { __mode = "k" }), cd = setmetatable({}, { __mode = "k" }) }
-- Số cửa thật: tầng 2 (The Mines) đánh số phòng lại từ đầu nên tên phòng chỉ là 0,1,2... trong khi cửa hiển thị là 100,101,...
MX.floorOffset = function()
	local gd = game:GetService("ReplicatedStorage"):FindFirstChild("GameData")
	local fl = gd and gd:FindFirstChild("Floor")
	if fl and tostring(fl.Value):lower():find("mine", 1, true) then return 100 end
	return 0
end
MX.doorNum = function(part)
	-- ưu tiên số in trên biển cửa (đúng với số người chơi thấy)
	local root = (part.Parent and part.Parent:IsA("Model")) and part.Parent or part
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = tostring(d.Text):gsub("%s", "")
			if t:match("^%d+$") then
				local n = tonumber(t)
				if n and n > 0 then return n end
			end
		end
	end
	local room = part.Parent and part.Parent.Parent
	local n = room and tonumber(room.Name)
	if n then return n + 1 + MX.floorOffset() end
end
local conns, espObjs = {}, {}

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
	l.Padding = UDim.new(0, 4)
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
	p.Size = UDim2.new(1, 0, 1, -48)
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

local pageMain, pageEsp, pageTools, pageMines = makePage(), makePage(), makePage(), makePage()
MX.pageAnti = makePage()
MX.pageOut = makePage()
MX.pageOut.Visible = false
MX.pageSet = pageTools -- tab Tùy chỉnh đã gộp vào Tiện ích
pageEsp.Visible = false
pageTools.Visible = false
pageMines.Visible = false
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
	b.Size = UDim2.new(1, -12, 0, 28)
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = BTN_OFF
	Instance.new("UICorner", b)
	tabs[#tabs + 1] = { btn = b, page = page }
	b.MouseButton1Click:Connect(function() selectPage(page) end)
end
makeTab("Chính", pageMain)
makeTab("Anti", MX.pageAnti)
makeTab("ESP", pageEsp)
makeTab("The Mines", pageMines)
makeTab("The Outdoors", MX.pageOut)
makeTab("Tiện ích", pageTools)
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
local LOGO_B64 = "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wAARCACAAIADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD5UooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigByIzsAoyTxiur0v4feJtSjElro14ynkZjIJ+gPJrA0+/k09xJbALN/z07j6en1610Ol+K9VtblZMxSc5Kywo4P1yDWkYp7nLiJ1kv3aXzMnW/Dmp6LcGDU7K4tZhyUmjKH8jWQykdq+sfDc1n488I28GpwbbaadbFo2Jf7HPID5U0LHJVCwKtHnHcV81+JNMfT9UntWUiSN2QgeoOK0dHsYYTGuq+Sa1MHFJV61066upRHbQySsf4UUsf0rXk8I6jbxCW/8As9mh6C4nVW/75GW/Sqhg6s9YxZ6saVSavFaHN4o2n0Na5sLeLObu2fH+zJj+QqaA2UZBms0nQdfKmZT+uar6m18TS/ryMZtw/pGFg0EEV3ml6Noet4j02/a0vm4W3vsBXPosg4z/ALwFUNb8K3VhPJBNbvb3cf3oGH3h6r/h+VTLCySutTjjmFJz9nLSXZ6f0vNaHI0VYnt3jJ3Dp1qCuZxaO1NPVCUUUUhhSigVLFH5nAPNXCPM9A3HW6bnGQcDk4r3D4baF4L1XwbLBq1xFYeIvO3Ca6neKNoSBgKQrDOeoIryHRoHe6jVdvmHgBuhH+NelWugSJaW0oiIz94c/MfSvbwWVyxEeaJX9l1sdFqk7WPWNHn0bQrC103Rpvt8cNxHe3NwilUkePJiijB5I3Eksfc15n4m0nTrC5e819zNfTsZBZw/eck5yx7Dn/8AX1rVbUP7C0xpLG3N5qUhKxRoN4T1kfH6L3rzafTvE/ifVrqzsrC7ur45knjClpmz3cdQORx05Fd9SlSwK196R0Uspo5W7y9+f4L/AIJHq/iWQI0Ns62lsOBBYAIP+BSck/hmuRuLnzGJRFX6ksfxJrU1/wAOapomqx6dr0JsLwqreVNwyKehI7Z9/rXpUP7O3jJtOkvp/sEVukJnz9pVyyhd3y7c5yOnNeJiMRVrvX8yKtWpVd5M8ZLZ5NKrEHIJrp/hz4UXxn4xs/D63bWst2zLHMYi6japbkDnoOvau7+MfwVf4b6Dp2qDUjqcU9wbeXbCYxG23cvc5zhvTp71xJPqznaPIo52VgwPNeiQ+Jn1/wAGS2uoNu1HRwkttcfxmAsFKE99pKkexNd58TvhH4c+Hvw3i11pLy71W5aGKOC4KhEdl3NkAZOAD3HavEdAivLye5tdMtZrm5uojAkMKF2bcwOABz0FbUpuL73OPFYZVktNU019/wCq0JLm5jmmO5R+8Qg+xPP6MDU3hLwlqfim8e30uHf5amSWRjtSJB1Zm6ACt7wx8NPE2ueJ7fRpNLurWdhlhOhjCIOrMSOAPX8BzXqvxQ1zQ/hV4WHgzwk8c+tTAfb7sAZQ/wCPoP4evWumnTi3zVv69f61OzD0Ut9j5z1K3FpdyW4YOY2KlgCN2D1weRVSpZpGkdmcksTk57mo68+rZybjsMBU1vJ5bbgMgcmo0AyCavWdo104Cj5e5HatcPTlJrl3KhFt6HuHwn1zwbZWSWesacNT1q6uY7a1gERYRLhRuY5Ayzsx78AV7L8VfE3h74W6ZYSt4c0+9mu5HjSKONEK7QCWyytxyBXzX8F7JH+JGm3F25e204NcNkZxsX5f/HitbP7TfiMax4m063jBEdva7uRgkuxOfyC11YiU3NuTfpf5HVOUrXZ7v8Cdbj1m08WeMpITaWt9eZjhyMRxQxDI4AHfGR6VwX7Kvma1428Z+K7vJlnYRK7H+KWQu3P0UUulXN3o3wFj0jSYhJfXGnkbVcBi85y3XjhXPftWZ8LtSb4ffD/UFvRHDdhpLybLBtp2hY1yDjJIHH+1XJL3n6mL1aOfTSj8Tf2iNZujEZtMtrxpZz2MURCIv/AioH0zX0/oPiS31p9f0yArt02QWLsD1dossPoC2PwNeGfDC6tvhx8PrzVtUDpe3e25u3C7nGT+7jAPf5s4Pcn0qz4C8XaFeWt5qGiWr6ZAbvNwZGVDK5AYufmOevc0VF0X9f1sNq2hxf7KmngfEu71CYfJp1nKQT2d2EY/TfX0L4xuNI8e+G9S0hpl/wBH1BYmZv4ZYJEY/gRkf8Cr59+FOtab4TbXZr28s4nur8qN1ygPlRlucZyclj9cVlfDX4i22nXviNtbuWgjvro3sblGbEjE7lwoPUFf++azlq7oyujuP2vvE6X1v4f0q3YbN0104H1CL/J68L8BaFq2v+ILa00MSLcE7jKjFPLUdWLD7oHrWv8AFDX4PFniyCa0mJs0hSFJHRh0yWO3GcZY9u1a2m+P7fwhoL6Z4Nt2W/uABPfzKN5PsvPTsDwOuCea6sPTT96bskJLeVz3nxJ8U9O+GNlpehX17e69qiKBdOZv3kaHuSe/op5xyTXhfxh0Pw5Ja2XifwjqD3FlqEjLJDK5aSKQYJBzz378/XINcXrHhvxFFpkev6vp98tjeSELeTqcSucnqeSTg898Go9E0bUdWdbLToJrqSRg3lRqWwfXA/nWrlduLjuYVKytzc2nUw2XHamGvT9a+FGq6V4ZudUuruzMluA8tokm50UnGSR8vccZzXmcg2nFctajKnuiMPiqWJTdKV7aaDBWlZT7fl5CdDjis0VatZAkgJYp/tKMmnhpuMjrg7M9I8MaxaeGLK5vbrTb2Y3UapG6SLEoAOWByCeoH4CsS/sNc+IetXuqaJo1zJFuSMqjB1jwgAG447DNc3dSvPHuHmEDqzsWNem+GLi30r4cJZT6k+lPfy+c1xHxIeR8q45ztUfn716kqf1ubUdEld7fm7dTvjFYiXKtElfp+ZW07T/iHbXlhoDWkMc7ws9ubtYWxGnUbzkccDB5GQPSk8aeEfG1roT6vrOo2M9rYurmG2uFyjFgAwVVCkgke/NdDZeM4bnVr3WUMgsdOtfssTnO45O+RgDzn5UHNZmp3cdkmkeGNNtnXTri6+2XEjvvaTY24g+ucKc/SqeWpQ5oyv2++y+931HLCQjFyi79vyX43H694FaGONPGvxJt7eSVBObeYSzN9dpYd8jPqDVXRvAHh2Dwto+p+M9eu7OPUGAt47a2UiNWOQZJDnGQQcngA96f8RdT1PULC+Mlnpi2rLGhvZMGfbuUkDuBuJGPTNauhatcaAIbSXX4bnQkhKFLsIWGM42kfwdODn0AqZYDlqyp62XV6det2rrTdHBiLU27EHhT4eeEL3W/E0i3eoaxomnRxG1e0dVeZyhZkBAwxGMDGOTWH4hm8HaP4j0mJfA+rxRpvkuLTUL1lkugy4jHH3QGyeOT0rT0fxFpVvoeppZarBpB1C8luFMGN8K7wFATt8q/hurjbu9sD48sL2bVb3VLSJopZbmeMl2287QOpAwB+dclWjCEIOLV35rq/vOH2rcndPT1PW/H2naFa39l4U8JeDdEbWdVtHPnzSEG16jKlzjIwxz7dK5P4ZeAYrLWNQ1Txqi2uk6K7CZXPEsi9VBHVenI65AHXjkPF/iibU/HMOsWErxGDyvs8kg2kFeckdgWyfoa1/iF49ufEtrBbBBbWqHe8InWTzJOxO3+Bew9TWsXSjOUk9nocElipRhBfaWr6r+tvLqdjq3iaL4kXd/f6z9oi0DSWSOy0uFginO75nI6HC8kDgcAjHLtK1y1Dvp1tJDo9kqFmgsxtL45yzn72ADnJzXl/hTV5NE1eLdI6WkzKlyucb4yckNn9RWtqE2j6c4luNRS+I5jitYyD+LNwv4Zr1cJOjGnztK63bPVhgqc6Fo287nXadrBOpPA1u13ZvPs8vyxMtzHuz0xg9Ac8dBjvXlnjXR/7D1+4svtFvOBhw0BJVQwzt55BHQg+lWtQ8YajNC9vYkWFqwwUhJDOP8Aabqf5e1c1I7SHLsSfevKzDE06y5Y6+Zw4TByoVHK+j6fqMHWnA4po60oryoux6Re86e5jSNj+6T1O0Y/HitnVLq81y3ijt7ZpFtQEi+yxNtAwASxyecKPbrXPxSrGQdgkb/a6D8K6TSdcuLrZYahdzR6Y/yvFbkJgeoA6kdeevSvXwso1b05yfvf0tf+HOqjNO8JSev9f1uZBudQtdNksT5iWzktImBhjx1OM9h37Uk99qT+XJLdzFo48xkzHKqflwMHjoOPQVt+IPBt3paJPG63VjLzDdRcpIP6H1U8iuWkhZHKsCMetZYihWo+7K9umpNVVab5Z3RO2+babi8Q5cqS7M2MfxfSq7bVClJNzHOcLjHpzTSpBwKBE5/hNcLUnpY52WnFopYJPcOBFlfkC/P6denvTVa2MgJjmZQUyN4yR/F279vSprDSby9cLbW08pPZIyf1rrdL8FFGB1K7ghc8iCBxNKfY7chfxP4VtChOb0Rx18VSoL35a/j+By5+zzxzRWthtd5d6SGQsY0/u46H61di0790Jvs8AjA+Zn3HH6969JisPDOiWm/UGU46W6Hc7n/aI6/Tp9K4PxTryajKUtoVt7VP9WiY/X/AfrXTKhGkryep59DHTxU+WlFqPdmJPcDcyJFAB2Kxj+tUHYbye30xn8qWR8jGenSoT1rkqTbPZhGyFJzTTS0hrnkywHWlptLSQxRT0cqcimUVpGbjqhHU+H/F9/o6NDHIJLZ/vwSrvjf6g1rTaz4a1Ybr7TprSU/xWzBlz/utyPwNcBRk16NLNasY8krSXmddPGVIR5Hquz1OpurDQGJa01iSP/Zmt2GPyzVLyYIGzHq0Lj1VXH/stYm5j3NG4+tRPGwk7qml6X/zMalSM/sJff8A5nQDUYoxhpHuQOzFiPyNFx4jvGj8q3YQR9NsYxXP5PqaTJrCWJb20OJ4anJ3aLklzI+WkkZieuTUDvk81FmisXNs2UEthSaSiiouUFIaWkqWMSlFJS0rgLRSZop3AWkpKKVwFzRSUUXAXNGaSii4C0tNpc07gLSUUlFwFNJRRSA//9k="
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
MX.reg = {}      -- [key] = hàm đặt trạng thái nút (dùng cho Lưu/Tải cài đặt)
MX.sliders = {}  -- [nhãn] = { get, set }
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
	local function setState(v)
		S[key] = v
		b.BackgroundColor3 = S[key] and BTN_ON or BTN_OFF
		dot.BackgroundColor3 = S[key] and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(120, 120, 130)
		callback(S[key])
	end
	b.MouseButton1Click:Connect(function() setState(not S[key]) end)
	MX.reg[key] = function(v) setState(v and true or false) end
end

-- khung trạng thái (cố định ở đáy vùng nội dung)
local dbgLabel = Instance.new("TextLabel", body)
dbgLabel.Position = UDim2.new(0, 0, 1, -44)
dbgLabel.Size = UDim2.new(1, 0, 0, 44)
dbgLabel.BackgroundColor3 = PANEL
dbgLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
dbgLabel.Font = Enum.Font.Code
dbgLabel.TextSize = 11
dbgLabel.TextWrapped = true
dbgLabel.TextXAlignment = Enum.TextXAlignment.Left
dbgLabel.TextYAlignment = Enum.TextYAlignment.Top
dbgLabel.Text = "Trạng thái: -"
Instance.new("UICorner", dbgLabel)
do
	local pd = Instance.new("UIPadding", dbgLabel)
	pd.PaddingLeft = UDim.new(0, 8)
	pd.PaddingTop = UDim.new(0, 4)
end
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
		local atmAcc = 0
		local white = Color3.new(1, 1, 1)
		fbConn = RunService.RenderStepped:Connect(function(dt)
			if Lighting.Brightness ~= 3 then Lighting.Brightness = 3 end
			if Lighting.ClockTime ~= 14 then Lighting.ClockTime = 14 end
			if Lighting.FogEnd ~= 1e9 then Lighting.FogEnd = 1e9 end
			if Lighting.FogStart ~= 1e9 then Lighting.FogStart = 1e9 end
			if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
			if Lighting.Ambient ~= white then Lighting.Ambient = white end
			if Lighting.OutdoorAmbient ~= white then Lighting.OutdoorAmbient = white end
			atmAcc += dt
			if atmAcc >= 0.5 then
				atmAcc = 0
				for _, v in ipairs(Lighting:GetChildren()) do
					if v:IsA("Atmosphere") and v.Density ~= 0 then v.Density = 0 end
				end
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
	bb.MaxDistance = 400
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
	local n = MX.doorNum(part)
	if espObjs[part] then
		local lbl = espObjs[part].objs[2]
		local tl = lbl and lbl:FindFirstChildOfClass("TextLabel")
		if tl and n then tl.Text = "Cửa " .. n end
		return
	end
	local box = Instance.new("BoxHandleAdornment")
	box.Adornee = part
	box.Size = part.Size
	box.AlwaysOnTop = true
	box.ZIndex = 5
	box.Transparency = 0.6
	box.Color3 = Color3.fromRGB(0, 170, 255)
	box.Parent = gui
	local lbl = makeLabel(part, "Cửa " .. tostring(n or "?"), Color3.fromRGB(0, 200, 255), Vector3.new(0, part.Size.Y / 2 + 1, 0))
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
	local lbl = makeLabel(adornee, "Chìa khoá", Color3.fromRGB(255, 220, 0), Vector3.new(0, 1.5, 0))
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

-- ESP Rush / Ambush: viền đỏ + tên + khoảng cách
local ENTITY_ESP_NAMES = { RushMoving = "RUSH", AmbushMoving = "AMBUSH" }
local function addEntityESP(m, text)
	if espObjs[m] then return end
	local root = m:IsA("BasePart") and m or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if not root then return end
	local red = Color3.fromRGB(255, 0, 0)
	local hl = Instance.new("Highlight")
	hl.Adornee = m
	hl.FillColor = red
	hl.OutlineColor = red
	hl.FillTransparency = 0.4
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gui
	local lbl = makeLabel(root, text, red, Vector3.new(0, 4, 0))
	local tl = lbl:FindFirstChildOfClass("TextLabel")
	espObjs[m] = { kind = "entity", objs = { hl, lbl } }
	task.spawn(function()
		while espObjs[m] and m:IsDescendantOf(workspace) do
			local r = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			if r and tl and root.Parent then tl.Text = text .. " [" .. math.floor((root.Position - r.Position).Magnitude) .. "m]" end
			task.wait(0.1)
		end
	end)
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) and espObjs[m] then
			for _, o in ipairs(espObjs[m].objs) do pcall(function() o:Destroy() end) end
			espObjs[m] = nil
		end
	end)
end

-- tên vật phẩm trong game -> tên hiển thị
local ITEM_NAMES = {
	Lighter = "Bật lửa", Flashlight = "Đèn pin", Vitamins = "Vitamin",
	Candle = "Nến", Bandage = "Băng gạc", Smoothie = "Sinh tố",
	Crucifix = "Thánh giá", SkeletonKey = "Chìa khoá đầu lâu",
	Screwdriver = "Tua vít",
}

-- vật phẩm chỉ có 1 cái: có rồi thì không ESP nữa
local UNIQUE_ITEMS = { Lighter = true, Flashlight = true }
local function ownsTool(name)
	return (lp:FindFirstChild("Backpack") and lp.Backpack:FindFirstChild(name))
		or (lp.Character and lp.Character:FindFirstChild(name))
end

-- model phải có ít nhất 1 phần nhìn thấy được (không phải vật giữ chỗ vô hình)
local function hasVisiblePart(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.9 then return true end
	end
	return m:IsA("BasePart") and m.Transparency < 0.9
end

-- những thứ KHÔNG tính là vật phẩm (có ESP riêng hoặc bị bỏ): vàng, chìa khoá, sách, cần gạt
local ITEM_EXCLUDE = { GoldPile = true, Gold = true, KeyObtain = true, LiveHintBook = true, LeverForGate = true, Battery = true }
local ITEM_TAKE = { Collect = true, Take = true, ["Pick up"] = true, Pickup = true, Grab = true, Loot = true, Equip = true }

local function isExcludedName(n)
	return ITEM_EXCLUDE[n] or n:lower():find("gold") ~= nil
end

-- nơi chứa đồ (tủ, ngăn kéo, rương...) không phải vật phẩm
local CONTAINER_WORDS = { "drawer", "chest", "locker", "wardrobe", "container", "box", "dresser", "cabinet",
	"crate", "bed", "closet", "toolbox", "table", "shelf", "bookcase", "desk", "door", "lever", "locked", "sink", "trunk" }
local function isContainerName(n)
	n = n:lower()
	for _, w in ipairs(CONTAINER_WORDS) do
		if n:find(w, 1, true) then return true end
	end
	return false
end

-- tìm model vật phẩm chứa nút nhặt (ProximityPrompt) này
-- nhận cả vật phẩm MỚI chưa có trong ITEM_NAMES (dựa vào ActionText), loại vàng
local function itemModelOfPrompt(pp)
	local cr = workspace:FindFirstChild("CurrentRooms")
	-- bỏ nếu nằm trong chuỗi cha có tên bị loại (vàng...)
	local a = pp
	for _ = 1, 4 do
		if not a or a == workspace then break end
		if isExcludedName(a.Name) then return end
		a = a.Parent
	end
	-- 1) tên đã biết
	local m = pp.Parent
	for _ = 1, 4 do
		if not m or m == workspace or m == cr then break end
		if ITEM_NAMES[m.Name] then return m end
		m = m.Parent
	end
end

local function itemLabel(m)
	return ITEM_NAMES[m.Name] or ("Vật phẩm: " .. m.Name)
end

local function isDoorPart(i)
	return i:IsA("BasePart") and i.Name == "Door" and i.Parent and i.Parent:IsA("Model") and i.Parent.Name == "Door"
		and i.Parent.Parent and i.Parent.Parent.Parent == workspace:FindFirstChild("CurrentRooms")
end

local function scan(inst)
	if S.DoorESP then
		if isDoorPart(inst) then
			addDoor(inst)
		elseif inst:IsA("Model") and inst.Name == "Door" and inst.Parent and inst.Parent.Parent == workspace:FindFirstChild("CurrentRooms") then
			local p = inst:FindFirstChild("Door")
			if not (p and p:IsA("BasePart")) then
				p = nil
				for _, d in ipairs(inst:GetDescendants()) do
					if d:IsA("BasePart") and (not p or d.Size.Magnitude > p.Size.Magnitude) then p = d end
				end
			end
			if p then addDoor(p) end
		end
	end
	if S.KeyESP and inst.Name == "KeyObtain" then addKey(inst) end
	if S.LeverESP and inst.Name == "LeverForGate" then addTextESP(inst, "lever", "Cần gạt", Color3.fromRGB(255, 140, 0)) end
	if S.ItemESP and inst:IsA("ProximityPrompt") and inst.Enabled then
		local m = itemModelOfPrompt(inst)
		if m and hasVisiblePart(m) and not (UNIQUE_ITEMS[m.Name] and ownsTool(m.Name)) then
			addTextESP(m, "item", itemLabel(m), Color3.fromRGB(255, 255, 120))
		end
	end
	if S.FuseESP and (inst:IsA("ProximityPrompt") or inst:IsA("Model")) then
		local m = inst
		for _ = 1, 4 do
			if not m or m == workspace then break end
			local ln = m.Name:lower()
			if ln:find("fuse", 1, true) then
				if not (ln:find("holder", 1, true) or ln:find("box", 1, true) or ln:find("slot", 1, true) or ln:find("generator", 1, true)) then
					-- bỏ qua nếu model cha đã có ESP cầu chì (tránh nhãn trùng)
					local dup, p = false, m.Parent
					while p and p ~= workspace do
						if espObjs[p] and espObjs[p].kind == "fuse" then dup = true break end
						p = p.Parent
					end
					if not dup then addTextESP(m, "fuse", "Cầu chì", Color3.fromRGB(255, 170, 40)) end
				end
				break
			end
			m = m.Parent
		end
	end
	if S.BookESP and inst.Name == "LiveHintBook" then addTextESP(inst, "book", "Sách", Color3.fromRGB(120, 255, 120)) end
end

local rooms = workspace:WaitForChild("CurrentRooms", 30)
-- chỉ quét 2 phòng mới nhất thay vì cả CurrentRooms (đỡ lag)
local function scanRecent()
	if not rooms then return end
	local a, b
	for _, r in ipairs(rooms:GetChildren()) do
		local n = tonumber(r.Name) or -1
		if not a or n > a.n then b = a a = { n = n, r = r }
		elseif not b or n > b.n then b = { n = n, r = r } end
	end
	for _, e in ipairs({ a, b }) do
		if e then
			for _, d in ipairs(e.r:GetDescendants()) do
				if d:IsA("ProximityPrompt") or (S.DoorESP and d.Name == "Door") then scan(d) end
			end
		end
	end
end
local descConn
local function ensureScan()
	if descConn or not rooms then return end
	for _, d in ipairs(rooms:GetDescendants()) do scan(d) end
	descConn = rooms.DescendantAdded:Connect(function(d)
		local n = d.Name
		if not (d:IsA("ProximityPrompt") or n == "Door" or n == "KeyObtain" or n == "LeverForGate" or n == "LiveHintBook" or (S.FuseESP and n:lower():find("fuse", 1, true))) then return end
		task.wait(0.2)
		scan(d)
	end)
end
local function maybeStopScan()
	if not S.DoorESP and not S.KeyESP and not S.LeverESP and not S.BookESP and not S.ItemESP and not S.FuseESP and descConn then descConn:Disconnect() descConn = nil end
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
	local origCF = root.CFrame -- chỉ dùng để tính hướng đứng trước tủ

	local function flyTo(cf)
		-- neo root + tắt va chạm để bay xuyên tường/sàn, không bị kẹt hay đẩy lại
		root.Anchored = true
		local ch = root.Parent
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") then p.CanCollide = false end
			end
		end
		local start, t = root.CFrame, 0
		local dist = (cf.Position - start.Position).Magnitude
		local time = math.clamp(dist / FLY_SPEED, 0.3, 8)
		while t < time and root.Parent do
			t += RunService.Heartbeat:Wait()
			root.CFrame = start:Lerp(cf, math.min(t / time, 1))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		root.CFrame = cf
		root.Anchored = false
	end
	local function restore()
		root.Anchored = false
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
	local sawAmbush = false
	while hum.Health > 0 and os.clock() - t0 < MAX_HOLD do
		if testMode then
			if os.clock() - t0 >= 3 then break end
		else
			if not S.AntiDanger then break end
			if anyDanger() then
				goneSince = nil
				if workspace:FindFirstChild("AmbushMoving") then sawAmbush = true end
			else
				goneSince = goneSince or os.clock()
				-- Ambush biến mất rồi quay lại nhiều lần: chờ lâu hơn mới ra
				local wait_ = sawAmbush and AFTER_GONE_AMBUSH or AFTER_GONE
				if os.clock() - goneSince >= wait_ then break end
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

	-- có đợt Rush/Ambush mới ngay lúc vừa ra: trốn lại
	if not testMode and S.AntiDanger and hum.Health > 0 and nearestDanger(root.Position) then
		restore()
		return true, true
	end

	restore()
	setDebug("đã thoát tủ")
	return true
end

local function escape()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	busy = true

	-- ưu tiên: bay tới tủ/giường gần nhất và bấm trốn
	for _ = 1, 40 do
		local done, again = false, false
		pcall(function() done, again = tryHide(char, root, hum, false) end)
		if not done then
			pcall(function() root.Anchored = false end)
			hum.PlatformStand = false
			setNoclip(false)
			-- quái còn đó: thử lại ngay (tủ vừa ra có thể chưa bấm lại được)
			if S.AntiDanger and hum.Health > 0 and nearestDanger(root.Position) then
				setDebug("Chưa trốn được, thử lại...")
				task.wait(0.3)
			else
				setDebug("Không có chỗ trốn")
				break
			end
		elseif not again then
			break
		else
			task.wait(0.1)
		end
	end
	task.wait(0.3)
	busy = false
end

local dangerLoop, dangerAdded
local function trigger()
	if busy or not S.AntiDanger then return end
	local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	-- Rush/Ambush tới trong DANGER_RADIUS (200 studs) thì chui tủ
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
local speedValue = 16        
local speedCur = 16         
MX.speedRamp = 0             
local SEEK_SPEED = 20        
local seekCurrent = 16
local seekActive = false     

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
-- Công tắc chỉ bật/tắt việc đặt WalkSpeed. Collision clone + gửi Crouch chạy NỀN từ lúc nạp script (giống main_doors).
local function setSpeed(on)
	local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	if not on then
		if h then h.WalkSpeed = MX.baseSpeed() end
		return
	end
	if h then speedCur = h.WalkSpeed end
end

MX.hookChar = function(char)
	local h = char:WaitForChild("Humanoid", 30)
	if not h then return end
	MX.colSetup(char)
	if MX.speedLock then MX.speedLock:Disconnect() end
	speedCur = h.WalkSpeed
	MX.speedLock = h:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if S.Speed and h.WalkSpeed ~= speedCur then h.WalkSpeed = speedCur end
	end)
end
if lp.Character then task.spawn(MX.hookChar, lp.Character) end
lp.CharacterAdded:Connect(function(c) task.wait(0.5) MX.hookChar(c) end)

RunService.RenderStepped:Connect(function(dt)
	local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	if h and S.Speed then
		if MX.speedRamp > 0 then
			local step = MX.speedRamp * dt
			speedCur += math.clamp(speedValue - speedCur, -step, step)
		else
			speedCur = speedValue
		end
		if h.WalkSpeed ~= speedCur then h.WalkSpeed = speedCur end
	end
	MX.colStep()
	MX.crouchStep()
end)

--================= ANTI + TỰ ĐỘNG (port từ main_doors) =================--
-- Anti Giggle, Dupe, Eyes, Lookman, Gloombat, Killbricks, Snare, Vacuum, Banana, Jeff, A-90/Surge (Screech/Halt dùng code cũ ở phần ANTI SCREECH / HALT)
-- + Tự mở khoá thư viện, Tự giải cầu giao, Auto Minigame. Đặt trong do-end để không tốn slot local.
do
	local RS2 = game:GetService("ReplicatedStorage")
	local function remotes() return RS2:FindFirstChild("RemotesFolder") end
	local function floorName()
		local gd = RS2:FindFirstChild("GameData")
		local fl = gd and gd:FindFirstChild("Floor")
		return fl and tostring(fl.Value) or ""
	end
	local function isFools() local f = floorName() return f == "Fools" or f == "OldHotel" end

	--------- hook namecall (1 lần): chặn remote Minigame ---------
	local hooked = false
	function MX.ensureHook()
		if hooked then return end
		if not (hookmetamethod and newcclosure) then
			setDebug("Executor không có hookmetamethod: Auto Minigame không hoạt động")
			return
		end
		hooked = true
		pcall(function()
			local old
			old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
				if getnamecallmethod() == "FireServer" then
					local ok, nm = pcall(function() return self.Name end)
					if ok then
						if S.AutoMini and (nm == "ClutchHeartbeat" or nm == "HideMonster") then return end
					end
				end
				return old(self, ...)
			end))
		end)
	end

	--------- Giggle / Dupe / Gloombat / Killbricks / Snare / Vacuum / Banana / Jeff ---------
	local function eachPart(o, fn)
		for _, d in ipairs(o:GetDescendants()) do if d:IsA("BasePart") then fn(d) end end
	end
	local function touchAll(o, on) eachPart(o, function(p) p.CanTouch = not on end) end
	local SPEC = {
		GiggleCeiling = { "AGiggle", function(o, on)
			for _, d in ipairs(o:GetDescendants()) do
				if d.Name == "Hitbox" and d:IsA("BasePart") then d.CanTouch = not on end
			end
		end, true },
		DoorFake = { "ADupe", function(o, on)
			local h = o:FindFirstChild("Hidden")
			if h then h.CanTouch = not on end
			local lk = o:FindFirstChild("Lock")
			local up = lk and lk:FindFirstChild("UnlockPrompt")
			if up then up.Enabled = not on end
		end },
		GloomPile = { "AGloom", touchAll, true },
		Lava = { "AKill", function(o, on) if o:IsA("BasePart") then o.CanTouch = not on end end },
		Snare = { "ASnare", touchAll, true },
		-- Mandrake: không xoá được sát thương (do server), nên tự nhặt rồi trồng lại như cách chơi đúng (xem khối ANTI MANDRAKE)
		Mandrake = { "AMandrake", function(o, on) if on then task.spawn(MX.mandrakeSolve, o) end end },
		SideroomSpace = { "AVac", function(o, on)
			local c = o:FindFirstChild("Collision") or (on and o:WaitForChild("Collision", 10))
			if c then c.CanCollide = on; c.CanTouch = not on end
		end },
		BananaPeel = { "ABanana", function(o, on) o.CanTouch = not on end },
		JeffTheKiller = { "AJeff", function(o, on)
			eachPart(o, function(p) p.CanCollide = not on; p.CanTouch = not on end)
			local hum = o:FindFirstChild("Humanoid")
			if on and hum then hum.Health = 0 end
		end, true },
	}
	SPEC.FakeDoor = SPEC.DoorFake

	local watched = setmetatable({}, { __mode = "k" })
	local function applyObj(o, spec)
		pcall(spec[2], o, S[spec[1]] == true)
		if spec[3] and not watched[o] then
			watched[o] = true
			o.DescendantAdded:Connect(function()
				if S[spec[1]] then pcall(spec[2], o, true) end
			end)
		end
	end
	local function onAdded(o)
		local spec = SPEC[o.Name]
		if spec and S[spec[1]] then
			task.spawn(function()
				task.wait(0.2)
				if o.Parent then applyObj(o, spec) end
			end)
		end
	end
	function MX.antiScan(key)
		local function visit(o)
			local spec = SPEC[o.Name]
			if spec and spec[1] == key then task.spawn(applyObj, o, spec) end
		end
		if rooms then for _, d in ipairs(rooms:GetDescendants()) do visit(d) end end
		for _, c in ipairs(workspace:GetChildren()) do visit(c) end
	end
	if rooms then rooms.DescendantAdded:Connect(onAdded) end
	workspace.ChildAdded:Connect(onAdded)

	--------- Anti Eyes / Lookman ---------
	local function fireEyes()
		local rf = remotes()
		local mr = rf and rf:FindFirstChild("MotorReplication")
		if not mr then return end
		if isFools() then pcall(function() mr:FireServer(0, 65, 0, false) end)
		else pcall(function() mr:FireServer(-650) end) end
	end
	MX.fireEyes = fireEyes
	RunService.Heartbeat:Connect(function()
		if not (S.AEyes or S.ALook) then return end
		local eyes = S.AEyes and workspace:FindFirstChild("Eyes")
		local look = S.ALook and (workspace:FindFirstChild("Lookman") or workspace:FindFirstChild("BackdoorLookman"))
		if eyes or look then fireEyes() end
	end)

	--------- Anti A-90/Surge: đổi remote sát thương bằng remote giả + hồi máu ---------
	local fake, real = {}, {}
	local REMOTE_NAME = { Screech = "Screech", Shade = "ShadeResult", A90 = "A90", Surge = "SurgeRemote" }
	function MX.swapRemotes(keys, on)
		local rf = remotes()
		if not rf then return end
		for _, k in ipairs(keys) do
			local nm = REMOTE_NAME[k]
			local f = fake[k]
			if not f then f = Instance.new("RemoteEvent"); f.Name = nm; fake[k] = f end
			real[k] = real[k] or rf:FindFirstChild(nm)
			if real[k] then
				if on then f.Parent = rf; real[k].Parent = nil
				else real[k].Parent = rf; f.Parent = nil end
			end
		end
	end
	local function reapplyRemotes()
		if S.AA90 then MX.swapRemotes({ "A90", "Surge" }, true) end
	end
	local healConn
	local function hookHeal(char)
		local hum = char:WaitForChild("Humanoid", 30)
		if not hum then return end
		if healConn then healConn:Disconnect() end
		local last = hum.Health
		healConn = hum.HealthChanged:Connect(function(nh)
			if nh >= last then last = nh return end
			local d = last - nh
			last = nh
			local th = S.AA90 and 5 or 0
			if th > 0 and d <= th and hum.Health + d <= hum.MaxHealth then hum.Health = hum.Health + d end
		end)
	end
	if lp.Character then task.spawn(hookHeal, lp.Character) end
	lp.CharacterAdded:Connect(function(c)
		task.spawn(hookHeal, c)
		task.delay(1, reapplyRemotes)
	end)

	--------- Tự mở khoá thư viện ---------
	MX.libDist = 10
	local function libCode()
		local fools = floorName() == "Fools"
		local len = fools and 10 or 5
		local blank = string.rep("_", len)
		local ch = lp.Character
		if not ch then return blank end
		local paper = ch:FindFirstChild("LibraryHintPaper") or ch:FindFirstChild("LibraryHintPaperHard")
			or lp.Backpack:FindFirstChild("LibraryHintPaper") or lp.Backpack:FindFirstChild("LibraryHintPaperHard")
		local ui = paper and paper:FindFirstChild("UI")
		if not ui then return blank end
		local code = {}
		for i = 1, len do code[i] = "_" end
		local pg = lp:FindFirstChild("PlayerGui")
		local pu = pg and pg:FindFirstChild("PermUI")
		local hints = pu and pu:FindFirstChild("Hints")
		if not hints then return table.concat(code) end
		for _, h in ipairs(hints:GetChildren()) do
			for _, u in ipairs(ui:GetChildren()) do
				local idx = tonumber(u.Name)
				if h:IsA("ImageLabel") and u:IsA("ImageLabel") and idx and code[idx]
					and h.ImageRectOffset == u.ImageRectOffset and h:FindFirstChild("TextLabel") then
					code[idx] = h.TextLabel.Text
				end
			end
		end
		return table.concat(code)
	end
	local libLoop
	function MX.setAutoLib(on)
		if libLoop then libLoop:Disconnect() libLoop = nil end
		if not on then return end
		local last = 0
		libLoop = RunService.Heartbeat:Connect(function()
			if tick() - last < 0.25 then return end
			last = tick()
			local rf = remotes()
			local pl = rf and rf:FindFirstChild("PL")
			if not pl or not rooms then return end
			local pad = rooms:FindFirstChild("Padlock", true)
			if not pad then return end
			local part = pad:IsA("BasePart") and pad or pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart", true)
			if not part then return end
			if lp:DistanceFromCharacter(part.Position) >= MX.libDist then return end
			local ok, code = pcall(libCode)
			if ok and tonumber(code) then
				pcall(function() pl:FireServer(code) end)
			end
		end)
	end

	--------- Tự giải cầu giao ---------
	MX.brk = { inter = false, conn = nil }
	local function hookBreaker(o)
		task.spawn(function()
			local sg = o:WaitForChild("SurfaceGui", 10)
			local fr = sg and sg:WaitForChild("Frame", 5)
			local code = fr and fr:WaitForChild("Code", 5)
			if not code then return end
			if MX.brk.conn then MX.brk.conn:Disconnect() end
			MX.brk.conn = code:GetPropertyChangedSignal("Text"):Connect(function()
				MX.brk.inter = true
				if S.AutoBreaker then
					local rf = remotes()
					local e = rf and rf:FindFirstChild("EBF")
					if e then pcall(function() e:FireServer() end) end
				end
			end)
		end)
	end
	if rooms then
		local b = rooms:FindFirstChild("ElevatorBreaker", true)
		if b then hookBreaker(b) end
		rooms.DescendantAdded:Connect(function(d)
			if d.Name == "ElevatorBreaker" then hookBreaker(d) end
		end)
	end
	function MX.setAutoBreaker(on)
		if not on then return end
		local b = rooms and rooms:FindFirstChild("ElevatorBreaker", true)
		if b and MX.brk.inter then
			local rf = remotes()
			local e = rf and rf:FindFirstChild("EBF")
			if e then pcall(function() e:FireServer() end) end
		end
		setDebug("Tự giải cầu giao: bật (tự chạy sau khi bạn chạm vào cầu giao)")
	end

	--------- Auto Minigame (beta): chặn remote ClutchHeartbeat/HideMonster ---------
	function MX.setAutoMini(on)
		if on then MX.ensureHook() end
	end
end

--================= (đã xoá Auto nhặt đồ; giữ lại promptPos vì phần khác còn dùng) =================--
local function promptPos(pp)
	local p = pp.Parent
	if p:IsA("Attachment") then return p.WorldPosition end
	if p:IsA("BasePart") then return p.Position end
	local m = pp:FindFirstAncestorOfClass("Model")
	return m and m:GetPivot().Position
end

local toast
--================= ANTI SCREECH / HALT =================--
local RS = game:GetService("ReplicatedStorage")
local antiConns = {}
-- Halt: xoá model sau khi nó xuất hiện là quá muộn nên vẫn chết. Vô hiệu hoá luôn hàm xử lý phía client của module Shade/Halt
local haltPatch = { modules = {}, noop = function() end }

-- liệt kê ModuleScript có tên chứa một trong các từ khoá (ReplicatedStorage / PlayerScripts / PlayerGui)
haltPatch.find = function(patterns)
	local found = {}
	local roots = { RS, lp:FindFirstChild("PlayerScripts"), lp:FindFirstChild("PlayerGui") }
	for _, root in ipairs(roots) do
		if root then
			for _, c in ipairs(root:GetDescendants()) do
				if c:IsA("ModuleScript") then
					local n = c.Name:lower()
					for _, p in ipairs(patterns) do
						if n:find(p, 1, true) then found[#found + 1] = c break end
					end
				end
			end
		end
	end
	return found
end

-- vô hiệu hoá MỌI hàm trong các module tìm được (tên hàm có thể khác nhau giữa các bản game)
haltPatch.patch = function(patterns)
	local mods, fns = 0, 0
	for _, mod in ipairs(haltPatch.find(patterns)) do
		local ok, m = pcall(require, mod)
		if ok and type(m) == "table" then
			local store = haltPatch.modules[m] or {}
			for k, v in pairs(m) do
				if type(v) == "function" then
					if v ~= haltPatch.noop then
						store[k] = v
						m[k] = haltPatch.noop
					end
					fns += 1
				end
			end
			haltPatch.modules[m] = store
			mods += 1
		end
	end
	return mods, fns
end

haltPatch.report = function(label, mods, fns)
	local msg
	if mods > 0 then
		msg = label .. ": đã vô hiệu hoá " .. mods .. " module (" .. fns .. " hàm)"
	else
		local cm = RS:FindFirstChild("ClientModules")
		local names = {}
		if cm then for _, c in ipairs(cm:GetChildren()) do names[#names + 1] = c.Name end end
		msg = label .. ": không thấy module. ClientModules có: " .. table.concat(names, ", ", 1, math.min(#names, 12))
	end
	setDebug(msg)
	if toast then toast(msg, mods > 0 and Color3.fromRGB(30, 110, 50) or Color3.fromRGB(170, 30, 30)) end
end

haltPatch.HALT = { "shade", "halt" }
haltPatch.SCREECH = { "screech" }

-- tắt các hàm xử lý sự kiện Screech từ server gửi xuống: Screech sẽ không bao giờ được tạo ở máy bạn
haltPatch.killScreechEvents = function()
	local n = 0
	if not getconnections then return 0 end
	local rf = RS:FindFirstChild("RemotesFolder")
	if not rf then return 0 end
	for _, r in ipairs(rf:GetDescendants()) do
		if r:IsA("RemoteEvent") and r.Name:lower():find("screech", 1, true) then
			local ok, conns = pcall(getconnections, r.OnClientEvent)
			if ok and conns then
				for _, c in ipairs(conns) do
					if pcall(function() c:Disable() end) then n += 1 end
				end
			end
		end
	end
	return n
end

haltPatch.apply = function(on)
	if haltPatch.loop then haltPatch.loop:Disconnect() haltPatch.loop = nil end
	if on then
		local m1, f1 = haltPatch.patch(haltPatch.HALT)
		haltPatch.report("Anti Halt", m1, f1)
		local m2, f2 = haltPatch.patch(haltPatch.SCREECH)
		local c2 = haltPatch.killScreechEvents()
		local msg2 = "Anti Screech: " .. m2 .. " module, " .. c2 .. " sự kiện bị tắt" .. (getconnections and "" or " (executor không có getconnections)")
		setDebug(msg2)
		if toast then toast(msg2, (m2 + c2 > 0) and Color3.fromRGB(30, 110, 50) or Color3.fromRGB(170, 120, 20)) end
		-- game có thể nạp lại module -> áp lại mỗi 2 giây
		local acc = 0
		haltPatch.loop = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 2 then return end
			acc = 0
			pcall(haltPatch.patch, haltPatch.HALT)
			pcall(haltPatch.patch, haltPatch.SCREECH)
			pcall(haltPatch.killScreechEvents)
		end)
	else
		for m, store in pairs(haltPatch.modules) do
			for k, f in pairs(store) do m[k] = f end
		end
		haltPatch.modules = {}
	end
end

-- Screech: (1) khi game báo "bị cắn" (Screech:FireServer(false)) thì đổi thành "đã bắt" (true)
-- (2) cứ 0.1 giây báo "đã bắt" một lần nên không cần quay đầu lại
haltPatch.screech = function(on)
	if haltPatch.scLoop then haltPatch.scLoop:Disconnect() haltPatch.scLoop = nil end
	if haltPatch.scConns then for _, c in ipairs(haltPatch.scConns) do c:Disconnect() end haltPatch.scConns = {} end
	if not on then return end
	if not haltPatch.scHooked and hookmetamethod and newcclosure then
		haltPatch.scHooked = true
		pcall(function()
			local old
			old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
				if S.AntiEnt and getnamecallmethod() == "FireServer" then
					local ok, nm = pcall(function() return self.Name end)
					if ok and tostring(nm):lower():find("screech", 1, true) then
						local a = table.pack(...)
						if a[1] == false then
							a[1] = true
							return old(self, table.unpack(a, 1, a.n))
						end
					end
				end
				return old(self, ...)
			end))
		end)
	end
	-- xoá mọi thứ tên có "screech" xuất hiện trong camera / workspace / PlayerGui (âm thanh, hiệu ứng, giao diện)
	haltPatch.scConns = haltPatch.scConns or {}
	for _, c in ipairs(haltPatch.scConns) do c:Disconnect() end
	haltPatch.scConns = {}
	local function sweep(d)
		if d.Name:lower():find("screech", 1, true) and not d:IsA("Model") then
			task.defer(function() pcall(function() d:Destroy() end) end)
		end
	end
	table.insert(haltPatch.scConns, workspace.DescendantAdded:Connect(sweep))
	local pg = lp:FindFirstChild("PlayerGui")
	if pg then table.insert(haltPatch.scConns, pg.DescendantAdded:Connect(sweep)) end

	local acc = 0
	haltPatch.scLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		pcall(function()
			local rf = RS:FindFirstChild("RemotesFolder")
			local r = rf and rf:FindFirstChild("Screech")
			if r then r:FireServer(true) end
		end)
	end)
end

local screechBusy = setmetatable({}, { __mode = "k" })
local function handleScreech(m)
	if screechBusy[m] then return end
	screechBusy[m] = true
	local t0 = os.clock()
	local function pos()
		local ok, p = pcall(function() return m:GetPivot().Position end)
		return ok and p or nil
	end
	local function fire()
		pcall(function()
			local rf = RS:FindFirstChild("RemotesFolder")
			local r = rf and rf:FindFirstChild("Screech")
			if r then r:FireServer(true) end
		end)
	end

	-- (1) bấm giả vào Screech (nếu nó có ClickDetector / ProximityPrompt)
	pcall(function()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ClickDetector") and fireclickdetector then fireclickdetector(d)
			elseif d:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(d) end
		end
	end)

	-- (2) xoá Screech sau 0.25 giây (đủ để bấm giả chạy xong)
	task.delay(0.25, function() pcall(function() m:Destroy() end) end)

	-- (3) báo "đã bắt" dồn dập trong 3 giây (nền còn báo liên tục mỗi 0.1 giây)
	local n = 0
	repeat
		fire()
		n += 1
		task.wait(0.03)
	until os.clock() - t0 > 3 or not S.AntiEnt

	setDebug("Anti Screech: đã xoá và báo bắt (" .. n .. " lần)")
	if toast then toast("Screech: đã xoá", Color3.fromRGB(30, 110, 50)) end
end

local function handleHalt(m)
	task.wait()
	pcall(function() m:Destroy() end)
	setDebug("Anti Halt: đã xoá")
end

local eyesActive = setmetatable({}, { __mode = "k" })

-- Eyes gây sát thương theo hướng nhìn mà server nhận được, nên KHÔNG xoá model mà
-- liên tục báo cho server là đang nhìn xuống đất suốt thời gian Eyes còn tồn tại
local function handleEyes(m)
	if eyesActive[m] then return end
	eyesActive[m] = true
	setDebug("Anti Eyes: đang giữ ánh nhìn xuống đất")
	local t0 = os.clock()
	while m:IsDescendantOf(workspace) and os.clock() - t0 < 90 and S.AntiEnt do
		pcall(function()
			local rf = RS:FindFirstChild("RemotesFolder")
			local r = rf and rf:FindFirstChild("MotorReplication")
			if r then r:FireServer(-649) end
		end)
		RunService.Heartbeat:Wait()
	end
	setDebug("Anti Eyes: Eyes đã biến mất")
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
	haltPatch.apply(on)
	haltPatch.screech(on)
	if not on then return end

	local function check(i)
		if i.Name == "Screech" then task.spawn(handleScreech, i)
		elseif isEyes(i) then task.spawn(handleEyes, i)
		elseif isHalt(i) then task.spawn(handleHalt, i) end
	end

	table.insert(antiConns, workspace.ChildAdded:Connect(check))
	-- Screech xuất hiện trong CurrentCamera, không phải workspace
	local function hookCam(cam)
		if not cam then return end
		table.insert(antiConns, cam.ChildAdded:Connect(function(i)
			if i.Name == "Screech" then task.spawn(handleScreech, i) end
		end))
		for _, c in ipairs(cam:GetChildren()) do
			if c.Name == "Screech" then task.spawn(handleScreech, c) end
		end
	end
	hookCam(workspace.CurrentCamera)
	table.insert(antiConns, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hookCam(workspace.CurrentCamera)
	end))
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

-- đọc gợi ý: bảng Hints (hàng "Icon": hình + số) khớp với 5 ô trên tờ giấy (UI.1 ... UI.5)
-- hai bên dùng chung ImageRectOffset.X cho cùng một hình
local function readLibraryCode()
	local pg = lp:FindFirstChild("PlayerGui")
	local perm = pg and pg:FindFirstChild("PermUI")
	local hints = perm and perm:FindFirstChild("Hints")
	if not hints then return nil, "chưa thấy bảng Hints" end

	local map, n = {}, 0
	for _, c in ipairs(hints:GetChildren()) do
		if c:IsA("ImageLabel") and c.Name ~= "Template" then
			local t = c:FindFirstChild("TextLabel")
			local d = t and t.Text:match("^%s*(%d)%s*$")
			if d then map[c.ImageRectOffset.X] = d n += 1 end
		end
	end

	local paper = (lp.Character and lp.Character:FindFirstChild("LibraryHintPaper"))
		or (lp:FindFirstChild("Backpack") and lp.Backpack:FindFirstChild("LibraryHintPaper"))
	local ui = paper and paper:FindFirstChild("UI")
	if not ui then return nil, "chưa có tờ giấy gợi ý (LibraryHintPaper)" end

	local slots = {}
	for _, v in ipairs(ui:GetChildren()) do
		local i = tonumber(v.Name)
		if i and v:IsA("ImageLabel") then slots[i] = v end
	end

	local code = ""
	for i = 1, 5 do
		local v = slots[i]
		code = code .. ((v and map[v.ImageRectOffset.X]) or "_")
	end
	return code, n .. " gợi ý đã có"
end

-- chỉ hiển thị mã lên màn hình, tự nhập tay vào ổ khoá
local codeLabel = Instance.new("TextLabel", gui)
codeLabel.Name = "CodeLabel"
codeLabel.AnchorPoint = Vector2.new(1, 0.5)
codeLabel.Position = UDim2.new(1, -10, 0.5, 0)
codeLabel.Size = UDim2.fromOffset(190, 48)
codeLabel.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
codeLabel.BackgroundTransparency = 0.2
codeLabel.TextColor3 = Color3.fromRGB(255, 220, 60)
codeLabel.Font = Enum.Font.GothamBold
codeLabel.TextSize = 24
codeLabel.Visible = false
Instance.new("UICorner", codeLabel)

local function setAutoCode(on)
	if codeLoop then codeLoop:Disconnect() codeLoop = nil end
	codeLabel.Visible = false
	if not on then return end
	local acc = 0
	codeLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 then return end
		acc = 0
		pcall(function()
			local code, info = readLibraryCode()
			if not code then
				codeLabel.Visible = false
				setDebug("Code: " .. tostring(info))
				return
			end
			local spaced = code:gsub(".", "%0 "):gsub("%s+$", "")
			local complete = not code:find("_")
			codeLabel.Text = "MÃ: " .. spaced
			codeLabel.TextColor3 = complete and Color3.fromRGB(90, 255, 120) or Color3.fromRGB(255, 220, 60)
			codeLabel.Visible = true
			setDebug(complete and ("Mã đầy đủ: " .. code) or ("Mã " .. code .. " (" .. tostring(info) .. "), cần nhặt thêm sách"))
		end)
	end)
end

--================= THÔNG BÁO NGUY HIỂM =================--
local TweenService2 = game:GetService("TweenService")
local toastHolder = Instance.new("Frame", gui)
toastHolder.Name = "Toasts"
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 10)
toastHolder.Size = UDim2.fromOffset(300, 200)
toastHolder.BackgroundTransparency = 1
do
	local l = Instance.new("UIListLayout", toastHolder)
	l.Padding = UDim.new(0, 4)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
end

local toastOrder = 0
toast = function(text, color)
	toastOrder += 1
	local t = Instance.new("TextLabel", toastHolder)
	t.LayoutOrder = toastOrder
	t.Size = UDim2.fromOffset(280, 34)
	t.BackgroundColor3 = color or Color3.fromRGB(170, 30, 30)
	t.BackgroundTransparency = 0.15
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextSize = 15
	t.Text = text
	Instance.new("UICorner", t)
	task.delay(4, function()
		pcall(function()
			local tw = TweenService2:Create(t, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 })
			tw:Play()
			tw.Completed:Wait()
			t:Destroy()
		end)
	end)
end

-- tên object trong game -> tên hiển thị
local DANGER_INFO = {
	RushMoving = "RUSH", AmbushMoving = "AMBUSH",
	SeekMoving = "SEEK", SeekMovingNewClone = "SEEK",
	Screech = "SCREECH", Eyes = "EYES", Lookman = "EYES",
	Halt = "HALT", Shade = "HALT",
	FigureRagdoll = "FIGURE", FigureRig = "FIGURE", A60 = "A-60", A120 = "A-120",
}
local notifyConns = {}
local notified = setmetatable({}, { __mode = "k" })
local lastByName = {}

local function dangerDistance(inst)
	local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local ok, pos = pcall(function()
		if inst:IsA("Model") then return inst:GetPivot().Position end
		if inst:IsA("BasePart") then return inst.Position end
	end)
	if ok and pos then return math.floor((pos - root.Position).Magnitude) end
end

local function notifyDanger(inst)
	local label = DANGER_INFO[inst.Name]
	if not label or notified[inst] then return end
	if lastByName[label] and os.clock() - lastByName[label] < 3 then return end
	notified[inst] = true
	lastByName[label] = os.clock()
	task.wait(0.1)
	local d = dangerDistance(inst)
	toast("⚠ " .. label .. (label == "SCREECH" and " xuất hiện!" or label == "FIGURE" and " có trong phòng này!" or " đang tới!") .. (d and (" [" .. d .. "m]") or ""))
end

local function setNotify(on)
	for _, c in ipairs(notifyConns) do c:Disconnect() end
	notifyConns = {}
	if not on then return end
	table.insert(notifyConns, workspace.ChildAdded:Connect(function(c)
		if DANGER_INFO[c.Name] then task.spawn(notifyDanger, c) end
	end))
	if rooms then
		table.insert(notifyConns, rooms.DescendantAdded:Connect(function(d)
			if DANGER_INFO[d.Name] and (d:IsA("Model") or d:IsA("BasePart")) then task.spawn(notifyDanger, d) end
		end))
	end
	toast("Đã bật thông báo nguy hiểm", Color3.fromRGB(30, 110, 50))
end

--================= ESP NGƯỜI CHƠI =================--
local playerConns = {}

local function applyPlayerESP(plr, char)
	local hrp = char:WaitForChild("HumanoidRootPart", 5)
	if not hrp or espObjs[char] then return end
	local c = Color3.fromRGB(80, 200, 255)
	local hl = Instance.new("Highlight")
	hl.Adornee = char
	hl.FillColor = c
	hl.OutlineColor = c
	hl.FillTransparency = 0.7
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gui
	local lbl = makeLabel(hrp, plr.DisplayName, c, Vector3.new(0, 3.5, 0))
	espObjs[char] = { kind = "player", objs = { hl, lbl }, plr = plr, root = hrp, tl = lbl:FindFirstChildOfClass("TextLabel") }
	char.AncestryChanged:Connect(function()
		if not char:IsDescendantOf(workspace) and espObjs[char] then
			for _, o in ipairs(espObjs[char].objs) do pcall(function() o:Destroy() end) end
			espObjs[char] = nil
		end
	end)
end

local function trackPlayer(plr)
	if plr == lp then return end
	if plr.Character then task.spawn(applyPlayerESP, plr, plr.Character) end
	table.insert(playerConns, plr.CharacterAdded:Connect(function(ch) applyPlayerESP(plr, ch) end))
end

local function setPlayerESP(on)
	for _, c in ipairs(playerConns) do c:Disconnect() end
	playerConns = {}
	clearESP("player")
	if not on then return end
	for _, p in ipairs(Players:GetPlayers()) do trackPlayer(p) end
	table.insert(playerConns, Players.PlayerAdded:Connect(trackPlayer))
	-- cập nhật khoảng cách
	local acc = 0
	table.insert(playerConns, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then return end
		acc = 0
		local me = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if not me then return end
		for _, d in pairs(espObjs) do
			if d.kind == "player" and d.root and d.root.Parent and d.tl then
				d.tl.Text = d.plr.DisplayName .. " [" .. math.floor((d.root.Position - me.Position).Magnitude) .. "m]"
			end
		end
	end))
end

--================= MỞ CỬA NHANH =================--
local doorPrompts = {}
local lastDoorFire = {}
local doorLoop, doorAdded

local function isDoorOpenPrompt(pp)
	if not pp.Enabled or pp.ActionText ~= "Open" then return false end
	local m = pp:FindFirstAncestorOfClass("Model")
	while m do
		if m.Name == "Door" then return true end
		m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function setFastDoor(on)
	if doorLoop then doorLoop:Disconnect() doorLoop = nil end
	if doorAdded then doorAdded:Disconnect() doorAdded = nil end
	if not on or not rooms then return end
	doorPrompts = {}
	local function reg(d)
		if d:IsA("ProximityPrompt") then
			doorPrompts[d] = true
			pcall(function() d.HoldDuration = 0 end) -- bấm là mở ngay, không phải giữ
		end
	end
	for _, d in ipairs(rooms:GetDescendants()) do reg(d) end
	doorAdded = rooms.DescendantAdded:Connect(reg)

	local acc = 0
	doorLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then return end
		acc = 0
		local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if not root or busy then return end
		for pp in pairs(doorPrompts) do
			if not pp.Parent or not pp:IsDescendantOf(workspace) then
				doorPrompts[pp] = nil
			elseif isDoorOpenPrompt(pp) and (not lastDoorFire[pp] or os.clock() - lastDoorFire[pp] > 2) then
				local pos = promptPos(pp)
				if pos and (pos - root.Position).Magnitude <= 14 then
					lastDoorFire[pp] = os.clock()
					fire(pp)
					setDebug("Mở cửa nhanh: đã mở")
				end
			end
		end
	end)
end

--================= HỖ TRỢ SEEK =================--
-- cửa của phòng mới nhất (đích của Seek)
local function latestDoorPart()
	if not rooms then return end
	local best, bn
	for _, r in ipairs(rooms:GetChildren()) do
		local n = tonumber(r.Name)
		if n and (not bn or n > bn) then best, bn = r, n end
	end
	local d = best and best:FindFirstChild("Door")
	if not d then return end
	return (d:IsA("BasePart") and d) or d:FindFirstChild("Door") or d:FindFirstChildWhichIsA("BasePart", true)
end

local PathfindingService = game:GetService("PathfindingService")

--================= TOGGLES =================--
--================= FIX LAG: GIẢM ĐỒ HỌA =================--
local setLowGfx
do -- gói trong do-end để không tốn thêm slot local (giới hạn 200)
local gfxOrig = setmetatable({}, { __mode = "k" }) -- lưu giá trị gốc để khôi phục
local gfxConn, gfxToken = nil, 0
local gfxSaved = {}
local PART_PROPS = { "Material", "Reflectance", "CastShadow" }
local KILL_CLASSES = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true }
local FX_CLASSES = { BloomEffect = true, BlurEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true }

local function gfxSet(inst, prop, val)
	local t = gfxOrig[inst]
	if not t then t = {} gfxOrig[inst] = t end
	if t[prop] == nil then t[prop] = inst[prop] end
	inst[prop] = val
end

local function gfxApply(d)
	if d:IsDescendantOf(gui) then return end
	pcall(function()
		if d:IsA("BasePart") then
			gfxSet(d, "Material", Enum.Material.SmoothPlastic)
			gfxSet(d, "Reflectance", 0)
			gfxSet(d, "CastShadow", false)
			if d:IsA("MeshPart") then gfxSet(d, "RenderFidelity", Enum.RenderFidelity.Performance) end
		elseif d:IsA("Decal") or d:IsA("Texture") then
			gfxSet(d, "Transparency", 1)
		elseif d:IsA("SurfaceAppearance") then
			-- bỏ qua: không sửa được an toàn, vật liệu SmoothPlastic đã giảm tải phần lớn
		elseif KILL_CLASSES[d.ClassName] then
			gfxSet(d, "Enabled", false)
		end
	end)
end

function setLowGfx(on)
	gfxToken += 1
	local token = gfxToken
	if gfxConn then gfxConn:Disconnect() gfxConn = nil end

	if on then
		-- cài đặt hệ thống + ánh sáng
		pcall(function()
			gfxSaved.Quality = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)
		gfxSaved.Shadows = Lighting.GlobalShadows
		Lighting.GlobalShadows = false
		for _, v in ipairs(Lighting:GetDescendants()) do
			if FX_CLASSES[v.ClassName] then gfxSet(v, "Enabled", false) end
		end
		pcall(function()
			local terr = workspace:FindFirstChildOfClass("Terrain")
			if terr then
				gfxSaved.Water = { terr.WaterWaveSize, terr.WaterReflectance }
				terr.WaterWaveSize = 0
				terr.WaterReflectance = 0
			end
		end)

		-- đồ vật mới sinh ra cũng được giảm
		gfxConn = workspace.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") or KILL_CLASSES[d.ClassName] then
				gfxApply(d)
			end
		end)

		-- xử lý đồ có sẵn, chia nhỏ từng đợt để không đứng hình
		task.spawn(function()
			local n = 0
			for _, d in ipairs(workspace:GetDescendants()) do
				if token ~= gfxToken then return end
				gfxApply(d)
				n += 1
				if n % 250 == 0 then task.wait() end
			end
		end)
	else
		-- khôi phục
		pcall(function()
			if gfxSaved.Quality then settings().Rendering.QualityLevel = gfxSaved.Quality end
		end)
		if gfxSaved.Shadows ~= nil then Lighting.GlobalShadows = gfxSaved.Shadows end
		pcall(function()
			local terr = workspace:FindFirstChildOfClass("Terrain")
			if terr and gfxSaved.Water then
				terr.WaterWaveSize, terr.WaterReflectance = gfxSaved.Water[1], gfxSaved.Water[2]
			end
		end)
		gfxSaved = {}
		task.spawn(function()
			local n = 0
			for inst, props in pairs(gfxOrig) do
				if token ~= gfxToken then return end
				if inst.Parent then
					for prop, val in pairs(props) do pcall(function() inst[prop] = val end) end
				end
				gfxOrig[inst] = nil
				n += 1
				if n % 250 == 0 then task.wait() end
			end
		end)
	end
end
end


local setAntiMine, setMineESP, setGiggleESP
do
--================= FLOOR 2: THE MINES =================--
-- Lưu ý: tên object lấy theo tên thường gặp của game, nếu game đổi tên thì chỉnh trong MINE_* bên dưới
local MINE_HAZARD = { "giggle", "gloombat", "gloomegg", "gloompile" }   -- Giggle (trần nhà), Gloombat (trứng/dơi)
local MINE_TARGET = { "anchor", "antenna", "satellite" }                           -- Anchor, Antenna (đã bỏ ESP Generator)
local MINE_PROMPT = { "generator", "fuse" }                   -- nút cần bấm khi auto

local function nameHasAny(inst, words)
	local n = inst.Name:lower()
	for _, w in ipairs(words) do
		if n:find(w, 1, true) then return true end
	end
	return false
end

local function isMineHazard(i)
	return i:IsA("Model") and nameHasAny(i, MINE_HAZARD)
end

-- vô hiệu va chạm: quái không chạm được người chơi (giữ nguyên model để game khỏi lỗi)
local mineDone = setmetatable({}, { __mode = "k" })
local function disarmHazard(m)
	if mineDone[m] then return end
	mineDone[m] = true
	task.wait(0.2)
	local n = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			pcall(function() d.CanTouch = false end)
			n += 1
		elseif d:IsA("TouchTransmitter") then
			pcall(function() d:Destroy() end)
		end
	end
	setDebug("Anti " .. m.Name .. ": tắt va chạm " .. n .. " phần")
end

local mineConns = {}
function setAntiMine(on)
	for _, c in ipairs(mineConns) do c:Disconnect() end
	mineConns = {}
	if not on then return end
	local function check(i)
		if isMineHazard(i) then task.spawn(disarmHazard, i) end
	end
	table.insert(mineConns, workspace.ChildAdded:Connect(check))
	if rooms then
		table.insert(mineConns, rooms.DescendantAdded:Connect(check))
		for _, d in ipairs(rooms:GetDescendants()) do check(d) end
	end
	for _, c in ipairs(workspace:GetChildren()) do check(c) end
end

-- ESP Anchor + Antenna (quét 2 phòng mới nhất mỗi 2 giây)
local mineEspLoop
local function mineLabel(m)
	local n = m.Name:lower()
	if n:find("antenna", 1, true) or n:find("satellite", 1, true) then
		return "Antenna (chỉ hướng Anchor)", Color3.fromRGB(180, 255, 120)
	end
	if n:find("anchor", 1, true) then
		local text, isTarget = MX.anchorText(m)
		return text, isTarget and Color3.fromRGB(255, 230, 90) or Color3.fromRGB(120, 200, 255)
	end
	return "Máy phát điện", Color3.fromRGB(255, 230, 90)
end

local function scanMineEsp()
	if not rooms then return end
	pcall(function() MX.tgtLetter, MX.tgtCode = MX.readTarget() end)
	local a, b
	for _, r in ipairs(rooms:GetChildren()) do
		local n = tonumber(r.Name) or -1
		if not a or n > a.n then b = a a = { n = n, r = r }
		elseif not b or n > b.n then b = { n = n, r = r } end
	end
	for _, e in ipairs({ a, b }) do
		if e then
			for _, d in ipairs(e.r:GetDescendants()) do
				if (d:IsA("Model") or (d:IsA("BasePart") and nameHasAny(d, { "antenna", "satellite" }))) and nameHasAny(d, MINE_TARGET) and not nameHasAny(d, { "hint", "paper", "holder", "slot" }) and hasVisiblePart(d) and (not nameHasAny(d, { "anchor" }) or (MX.topAnchor(d) and MX.anchorLetter(d))) then
					if espObjs[d] then
						-- cập nhật chữ Anchor nếu bảng đổi
						local data = espObjs[d]
						local lbl = data.objs[1]
						local tl = lbl and lbl:FindFirstChildOfClass("TextLabel")
						if tl then tl.Text = (mineLabel(d)) end
					else
						local text, color = mineLabel(d)
						addTextESP(d, "mine", text, color)
					end
				end
			end
		end
	end
end

function setMineESP(on)
	if mineEspLoop then mineEspLoop:Disconnect() mineEspLoop = nil end
	if not on then clearESP("mine") return end
	scanMineEsp()
	local acc = 0
	mineEspLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 2 then return end
		acc = 0
		scanMineEsp()
	end)
end

-- ESP Giggle: viền đỏ + nhãn, quét phòng mới sinh và 2 phòng mới nhất mỗi 2 giây
local giggleLoop, giggleConn
local function addGiggleESP(m)
	if espObjs[m] then return end
	addTextESP(m, "giggle", "GIGGLE", Color3.fromRGB(255, 70, 70))
	local data = espObjs[m]
	if not data then return end
	local hl = Instance.new("Highlight")
	hl.Adornee = m
	hl.FillColor = Color3.fromRGB(255, 70, 70)
	hl.OutlineColor = Color3.fromRGB(255, 70, 70)
	hl.FillTransparency = 0.6
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gui
	table.insert(data.objs, hl)
end

local function scanGiggleIn(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Model") and d.Name:lower():find("giggle", 1, true) then addGiggleESP(d) end
	end
end

function setGiggleESP(on)
	if giggleLoop then giggleLoop:Disconnect() giggleLoop = nil end
	if giggleConn then giggleConn:Disconnect() giggleConn = nil end
	if not on then clearESP("giggle") return end
	if rooms then
		scanGiggleIn(rooms)
		giggleConn = rooms.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and d.Name:lower():find("giggle", 1, true) then
				task.wait(0.3)
				if d.Parent then addGiggleESP(d) end
			end
		end)
	end
	local acc = 0
	giggleLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 2 then return end
		acc = 0
		if rooms then
			local a, b
			for _, r in ipairs(rooms:GetChildren()) do
				local n = tonumber(r.Name) or -1
				if not a or n > a.n then b = a a = { n = n, r = r }
				elseif not b or n > b.n then b = { n = n, r = r } end
			end
			for _, e in ipairs({ a, b }) do if e then scanGiggleIn(e.r) end end
		end
	end)
end
-- ESP Grumble: viền cam + nhãn, quét model mới sinh trong workspace
MX.isGrumble = function(d)
	if not d:IsA("Model") then return false end
	local n = d.Name:lower()
	return n:find("grumble", 1, true) ~= nil and not n:find("setup", 1, true)
end
MX.addGrumble = function(m)
	if espObjs[m] or not hasVisiblePart(m) then return end
	addTextESP(m, "grumble", "GRUMBLE", Color3.fromRGB(255, 120, 40))
	local data = espObjs[m]
	if not data then return end
	local hl = Instance.new("Highlight")
	hl.Adornee = m
	hl.FillColor = Color3.fromRGB(255, 120, 40)
	hl.OutlineColor = Color3.fromRGB(255, 120, 40)
	hl.FillTransparency = 0.6
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = gui
	table.insert(data.objs, hl)
end
MX.setGrumble = function(on)
	if MX.grumbleConn then MX.grumbleConn:Disconnect() MX.grumbleConn = nil end
	if not on then clearESP("grumble") return end
	for _, d in ipairs(workspace:GetDescendants()) do
		if MX.isGrumble(d) then MX.addGrumble(d) end
	end
	MX.grumbleConn = workspace.DescendantAdded:Connect(function(d)
		if MX.isGrumble(d) then
			task.wait(0.3)
			if d.Parent then MX.addGrumble(d) end
		end
	end)
end

-- No Fall: đứng/đi trên hố vẫn KHÔNG rơi. Khi dưới chân không còn nền (trong vòng NOFALL_STEP studs), dựng một sàn vô hình
-- ở đúng độ cao nền cuối cùng bạn đứng và dời theo bạn, nên đi ngang qua hố/vực như đi trên đất. Có nền thật trở lại thì sàn tự biến mất.
-- Đồng thời không bị ngã/ragdoll; nếu lỡ rơi sâu quá NOFALL_DEPTH thì kéo về chỗ đứng cũ.
MX.NOFALL_STEP = 3   -- nền cách chân quá số studs này coi như là hố
MX.NOFALL_DEPTH = 14
MX.NOFALL_HOVER = false -- false: rơi xuống đáp lên sàn ảo đúng độ cao nền (true: lơ lửng tại độ cao đang nhảy, dễ lệch độ cao so với nền)
MX.NOFALL_HOLE = 25  -- dưới chân có nền thật trong số studs này thì KHÔNG coi là hố (cho rơi bình thường)
MX.noFallConn = nil
MX.noFallPart = nil
MX.setNoFall = function(on)
	if MX.noFallConn then MX.noFallConn:Disconnect() MX.noFallConn = nil end
	if MX.noFallPart then pcall(function() MX.noFallPart:Destroy() end) MX.noFallPart = nil end
	if MX.noFallJump then MX.noFallJump:Disconnect() MX.noFallJump = nil end
	if MX.noFallForce then pcall(function() MX.noFallForce:Destroy() end) MX.noFallForce = nil end
	local function states(enable)
		local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if not h then return end
		pcall(function()
			h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, enable)
			h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, enable)
		end)
	end
	states(not on)
	if not on then return end

	local plat = Instance.new("Part")
	plat.Name = "NoFallPlat"
	plat.Anchored = true
	plat.CanCollide = true
	plat.CanTouch = false
	plat.CanQuery = false
	plat.Transparency = 1
	plat.Size = Vector3.new(60, 4, 60) -- dày 4 studs để chạy nhanh/speed boost cũng không xuyên qua
	MX.noFallPart = plat

	-- lơ lửng: lực nâng triệt tiêu trọng lực khi đang ở trên không và không đi lên (nhảy lên tới đỉnh thì đứng yên ở đó)
	local UIS = game:GetService("UserInputService")
	local att, force
	local function ensureForce(root)
		if force and force.Parent and att and att.Parent == root then return end
		if att then pcall(function() att:Destroy() end) end
		if force then pcall(function() force:Destroy() end) end
		att = Instance.new("Attachment")
		att.Name = "NoFallAtt"
		att.Parent = root
		force = Instance.new("VectorForce")
		force.Name = "NoFallForce"
		force.Attachment0 = att
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Force = Vector3.zero
		force.Parent = root
		MX.noFallForce = force
	end
	-- nhảy tiếp khi đang lơ lửng để bay lên cao hơn
	MX.noFallJump = UIS.JumpRequest:Connect(function()
		if not MX.NOFALL_HOVER then return end
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if root and h and h.Health > 0 and h.FloorMaterial == Enum.Material.Air then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(h.JumpPower, 50), v.Z)
		end
	end)

	-- Sàn "thật" = phần ANCHORED có va chạm. Mảnh gỗ/thùng trôi nổi (không anchored) bị bỏ qua vì chúng trôi/rơi theo,
	-- nếu lấy làm mốc thì sàn vô hình sẽ tụt theo và bạn rơi xuống hố đen như trong video.
	local function realFloor(from, len, char)
		local ex = { char, plat }
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		for _ = 1, 6 do
			params.FilterDescendantsInstances = ex
			local hit = workspace:Raycast(from, Vector3.new(0, -len, 0), params)
			if not hit then return nil end
			local part = hit.Instance
			if part.Anchored then return hit end
			ex[#ex + 1] = part
		end
		return nil
	end

	local stableY, lastCF, lastRescue, lastMsg, onPlat = nil, nil, 0, 0, false
	local standOff = nil -- khoảng cách thật từ RootPart xuống mặt nền khi đang đứng (đo trực tiếp)
	MX.noFallConn = RunService.Stepped:Connect(function(_, dt)
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not h or h.Health <= 0 then
			stableY, lastCF, standOff = nil, nil, nil
			plat.Parent = nil
			return
		end
		states(false) -- áp lại sau khi hồi sinh
		local st = h:GetState()
		if st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Ragdoll then
			pcall(function() h:ChangeState(Enum.HumanoidStateType.GettingUp) end)
		end

		-- lơ lửng khi ở trên không
		if MX.NOFALL_HOVER then
			ensureForce(root)
			local vv = root.AssemblyLinearVelocity
			local air = h.FloorMaterial == Enum.Material.Air
			if air and vv.Y <= 0.5 then
				if vv.Y < 0 then root.AssemblyLinearVelocity = Vector3.new(vv.X, 0, vv.Z) end
				force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
			else
				force.Force = Vector3.zero
			end
		end

		local toFeet = standOff or (h.HipHeight + root.Size.Y / 2)
		local len = toFeet + MX.NOFALL_STEP
		local p = root.Position
		local vel = root.AssemblyLinearVelocity
		local md = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z)
		local hitUnder = realFloor(p, len, char)
		-- nhìn trước theo hướng chạy: thấy hố phía trước thì dựng sàn trước khi tới mép
		local hitAhead = hitUnder
		if md.Magnitude > 0.1 then
			hitAhead = realFloor(p + md.Unit * 8, len, char)
		end
		if hitUnder then
			-- chỉ nhớ độ cao nền thật khi đang thực sự đứng trên nền (không phải lúc nhảy)
			if h.FloorMaterial ~= Enum.Material.Air then
				stableY = hitUnder.Position.Y
				standOff = math.clamp(p.Y - hitUnder.Position.Y, 1, 10)
				lastCF = root.CFrame
			elseif not stableY then
				stableY = hitUnder.Position.Y
			end
		end
		-- không có nền sát chân (đang nhảy / bước xuống bậc cao) nhưng bên dưới vẫn có nền THẬT trong NOFALL_HOLE studs:
		-- đây không phải hố nên gỡ sàn vô hình để rơi/đáp xuống nền đó bình thường (bản cũ giữ sàn ở độ cao cũ nên trông như đi trên không)
		if not hitUnder and realFloor(p, toFeet + MX.NOFALL_HOLE, char) then
			if plat.Parent then plat.Parent = nil end
			onPlat = false
			return
		end
		if hitUnder and hitAhead then
			-- nền thật cả dưới chân lẫn phía trước: gỡ sàn vô hình
			if plat.Parent then plat.Parent = nil end
			onPlat = false
			return
		end
		if not stableY then return end

		-- có hố: dựng sàn vô hình (mặt trên = độ cao nền cuối cùng), bám theo người chơi, dự đoán trước theo vận tốc
		local lead = Vector3.new(vel.X, 0, vel.Z) * math.max(dt, 1 / 60) * 3
		plat.CFrame = CFrame.new(p.X + lead.X, stableY - plat.Size.Y / 2, p.Z + lead.Z)
		plat.Parent = workspace

		-- nếu đã lọt xuống thấp hơn sàn thì nâng lên đứng trên sàn (chỉ khi đang rơi, tránh kéo người đứng trên nền thấp thật)
		local feetY = p.Y - toFeet
		if not hitUnder and feetY < stableY - 0.3 and feetY > stableY - MX.NOFALL_DEPTH
			and (st == Enum.HumanoidStateType.Freefall or h.FloorMaterial == Enum.Material.Air) then
			root.AssemblyLinearVelocity = Vector3.new(vel.X, 0, vel.Z)
			root.CFrame = CFrame.new(p.X, stableY + toFeet + 0.1, p.Z) * (root.CFrame - root.CFrame.Position)
		end
		if not onPlat then
			onPlat = true
			if os.clock() - lastMsg > 2 then
				lastMsg = os.clock()
				setDebug("No Fall: đang đi trên hố (sàn vô hình)")
			end
		end

		-- dự phòng: nếu vẫn lọt xuống sâu thì kéo về chỗ đứng cũ
		local v = root.AssemblyLinearVelocity
		if v.Y < -40 then root.AssemblyLinearVelocity = Vector3.new(v.X, -40, v.Z) end
		if lastCF and feetY < stableY - MX.NOFALL_DEPTH and os.clock() - lastRescue > 0.4 then
			lastRescue = os.clock()
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = lastCF + Vector3.new(0, 3, 0)
		end
	end)
end

-- Ẩn xe mỏ: mọi xe goòng (tên chứa cart/minecart/trolley/wagon/tram/xe...) bị ẩn hẳn; tắt thì trả lại như cũ.
-- Dùng cả Transparency lẫn LocalTransparencyModifier và ép lại mỗi khung hình, vì game có thể tự đặt lại độ trong suốt.
-- Chỉ đổi phía mình (client), không đổi va chạm. Xe mới xuất hiện cũng tự xử lý.
MX.CART_WORDS = { "cart", "trolley", "wagon", "tram", "minecar", "mine_car", "railcar", "truck" }
MX.cartConn, MX.cartLoop = nil, nil
MX.cartParts = {}      -- [inst] = Transparency gốc
MX.cartLast = ""
MX.isCartName = function(inst)
	local n = inst.Name:lower()
	for _, w in ipairs(MX.CART_WORDS) do
		if n:find(w, 1, true) then return true end
	end
	return false
end
MX.cartHide = function(d)
	if not (d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture")) then return end
	if lp.Character and d:IsDescendantOf(lp.Character) then return end
	if MX.cartParts[d] == nil then MX.cartParts[d] = d.Transparency end
	pcall(function()
		d.Transparency = 1
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end)
end
MX.cartApply = function(root)
	MX.cartHide(root)
	for _, d in ipairs(root:GetDescendants()) do MX.cartHide(d) end
end
MX.cartUnder = function(d)
	local a = d
	while a and a ~= workspace do
		if MX.isCartName(a) then return a end
		a = a.Parent
	end
end
MX.setCart = function(on)
	if MX.cartConn then MX.cartConn:Disconnect() MX.cartConn = nil end
	if MX.cartLoop then MX.cartLoop:Disconnect() MX.cartLoop = nil end
	if not on then
		for inst, orig in pairs(MX.cartParts) do
			if inst.Parent then
				pcall(function()
					inst.Transparency = orig
					if inst:IsA("BasePart") then inst.LocalTransparencyModifier = 0 end
				end)
			end
		end
		MX.cartParts = {}
		setDebug("Ẩn xe mỏ: đã tắt")
		return
	end
	local count, names = 0, {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if (d:IsA("Model") or d:IsA("BasePart")) and MX.isCartName(d) then
			MX.cartApply(d)
			count += 1
			if #names < 3 then names[#names + 1] = d.Name end
		end
	end
	MX.cartConn = workspace.DescendantAdded:Connect(function(d)
		task.defer(function()
			if d.Parent and MX.cartUnder(d) then MX.cartApply(d) end
		end)
	end)
	-- ép lại mỗi khung hình nếu game đặt lại độ trong suốt
	MX.cartLoop = RunService.RenderStepped:Connect(function()
		for inst in pairs(MX.cartParts) do
			if inst.Parent then
				if inst.Transparency < 1 then pcall(function() inst.Transparency = 1 end) end
				if inst:IsA("BasePart") and inst.LocalTransparencyModifier < 1 then pcall(function() inst.LocalTransparencyModifier = 1 end) end
			end
		end
	end)
	if count == 0 then
		setDebug("Ẩn xe mỏ: đã bật nhưng chưa thấy vật nào tên cart/trolley/wagon... (xe xuất hiện sau sẽ tự ẩn)")
	else
		setDebug("Ẩn xe mỏ: đã bật (" .. count .. " vật: " .. table.concat(names, ", ") .. ")")
	end
end

-- ===== Đường Seek / Đường Eyestalk / Tự lái Minecart =====
-- Dựa trên dữ liệu của chính game: chặng Seek có thư mục "PathLights" chứa các đèn "SeekGuidingLight" nối thành đường;
-- chặng xe mỏ có thư mục "RunnerNodes" chứa các mốc "MinecartNode<số>" (mốc ForceConnect là ngã rẽ) và ván "DuckBoard";
-- phòng Eyestalk có thuộc tính RawName chứa "Eyestalk" cùng RoomEntrance/RoomExit.
MX.SK_COLOR = Color3.fromRGB(0, 255, 0)
MX.EY_COLOR = Color3.fromRGB(0, 120, 255)
MX.vizObjs = { seek = {}, eye = {} }
MX.vizFolder = function()
	if not MX.pFolder or not MX.pFolder.Parent then
		MX.pFolder = Instance.new("Folder")
		MX.pFolder.Name = "PathViz"
		MX.pFolder.Parent = workspace
	end
	return MX.pFolder
end
MX.clearViz = function(kind)
	for _, o in ipairs(MX.vizObjs[kind]) do pcall(function() o:Destroy() end) end
	MX.vizObjs[kind] = {}
	if #MX.vizObjs.seek == 0 and #MX.vizObjs.eye == 0 and MX.pFolder then
		pcall(function() MX.pFolder:Destroy() end)
		MX.pFolder = nil
	end
end
MX.vizNode = function(kind, cf, name)
	local n = Instance.new("Part")
	n.Name = name
	n.Size = Vector3.one
	n.Transparency = 1
	n.Anchored = true
	n.CanCollide = false
	n.CanQuery = false
	n.CanTouch = false
	n.CFrame = cf
	n.Parent = MX.vizFolder()
	table.insert(MX.vizObjs[kind], n)
	return n
end
MX.vizBeam = function(kind, a, b, color)
	local beam = Instance.new("Beam")
	beam.Color = ColorSequence.new(color)
	beam.FaceCamera = true
	beam.Width0 = 0.35
	beam.Width1 = 0.35
	beam.Brightness = 10
	beam.LightInfluence = 0
	beam.LightEmission = 0
	beam.Attachment0 = Instance.new("Attachment", a)
	beam.Attachment1 = Instance.new("Attachment", b)
	beam.Parent = MX.vizFolder()
	table.insert(MX.vizObjs[kind], beam)
end

-- Đường Seek: nối các đèn SeekGuidingLight theo thứ tự xuất hiện (đây chính là vệt Guiding Light của chặng Seek).
-- Quét cả workspace (không chỉ CurrentRooms) vì game xử lý mọi vật mới xuất hiện trong workspace. Đường chỉ có khi chặng Seek bắt đầu.
MX.skConns = {}
MX.setSeekPath = function(on)
	for _, c in ipairs(MX.skConns) do c:Disconnect() end
	MX.skConns = {}
	MX.skGen = (MX.skGen or 0) + 1
	local gen = MX.skGen
	MX.clearViz("seek")
	if not on then return end
	local seen = setmetatable({}, { __mode = "k" })
	local count = 0
	local function handleLights(folder)
		if seen[folder] then return end
		seen[folder] = true
		local queue, prevNode = {}, nil
		for _, c in ipairs(folder:GetChildren()) do queue[#queue + 1] = c end
		table.insert(MX.skConns, folder.ChildAdded:Connect(function(c) queue[#queue + 1] = c end))
		task.spawn(function()
			while MX.skGen == gen and folder.Parent do
				local light = table.remove(queue, 1)
				if light and light.Name == "SeekGuidingLight" and light:IsA("BasePart") then
					local node = MX.vizNode("seek", light.CFrame, "SeekLightNode")
					MX.vizBeam("seek", node, prevNode or node, MX.SK_COLOR)
					prevNode = node
					count += 1
				end
				task.wait()
			end
		end)
	end
	local function consider(d)
		if d.Name == "PathLights" then
			handleLights(d)
		elseif d.Name == "SeekGuidingLight" and d.Parent then
			handleLights(d.Parent)
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do consider(d) end
	table.insert(MX.skConns, workspace.DescendantAdded:Connect(function(d)
		task.defer(function()
			if d.Parent then consider(d) end
		end)
	end))
	-- hết chặng Seek (SeekMovingNewClone bị huỷ) thì xoá đường
	table.insert(MX.skConns, workspace.ChildAdded:Connect(function(c)
		if c.Name == "SeekMovingNewClone" then
			c.Destroying:Connect(function()
				if MX.skGen == gen then
					MX.clearViz("seek")
					seen = setmetatable({}, { __mode = "k" })
					count = 0
				end
			end)
		end
	end))
	setDebug("Đường Seek: đã bật. Đường chỉ hiện khi chặng Seek rượt bắt đầu (chưa thấy đèn Seek nào)")
	task.spawn(function()
		local last = 0
		while MX.skGen == gen do
			if count ~= last then
				last = count
				setDebug("Đường Seek: đã nối " .. count .. " đèn Seek")
			end
			task.wait(1)
		end
	end)
end

-- Đường Eyestalk: ở phòng Eyestalk, dò đường đi bộ từ chỗ bạn đứng tới RoomExit rồi vẽ
MX.eySeen = setmetatable({}, { __mode = "k" })
MX.setEyePath = function(on)
	if MX.eyeConn then MX.eyeConn:Disconnect() MX.eyeConn = nil end
	MX.eyGen = (MX.eyGen or 0) + 1
	local gen = MX.eyGen
	MX.clearViz("eye")
	MX.eySeen = setmetatable({}, { __mode = "k" })
	if not on then return end
	local function handleRoom(room)
		if MX.eySeen[room] then return end
		local raw = room:GetAttribute("RawName")
		if not raw or not string.find(raw, "Eyestalk") then return end
		MX.eySeen[room] = true
		task.spawn(function()
			local exit = room:WaitForChild("RoomExit", 30)
			if not exit then return end
			while MX.eyGen == gen and room.Parent do
				local char = lp.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root then
					local ok, path = pcall(function()
						local p = PathfindingService:CreatePath({ AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 2, AgentRadius = 1, AgentHeight = 1 })
						p:ComputeAsync(root.Position, exit.Position)
						return p
					end)
					if ok and path and path.Status == Enum.PathStatus.Success then
						local prev
						for _, wp in ipairs(path:GetWaypoints()) do
							if MX.eyGen ~= gen then return end
							local node = MX.vizNode("eye", CFrame.new(wp.Position), "EyestalkNode")
							MX.vizBeam("eye", node, prev or node, MX.EY_COLOR)
							prev = node
							task.wait()
						end
						setDebug("Đường Eyestalk: đã vẽ đường tới lối ra")
						return
					end
				end
				task.wait(0.25)
			end
		end)
	end
	if rooms then
		for _, r in ipairs(rooms:GetChildren()) do handleRoom(r) end
		MX.eyeConn = rooms.ChildAdded:Connect(function(r)
			task.defer(function() handleRoom(r) end)
		end)
	end
	setDebug("Đường Eyestalk: đã bật (đường hiện khi vào phòng Eyestalk)")
end

-- Tự lái Minecart: xe tự chạy, script đọc hướng rẽ của từng ngã rẽ (mốc MinecartNode có ForceConnect) rồi bẻ lái đúng hướng;
-- gặp ván DuckBoard thì tự cúi. Nhận ra đang ngồi xe khi camera có "MinecartRig".
MX.mcNodes = {}
MX.mcTurn = setmetatable({}, { __mode = "k" })
MX.mcDuck = {}
MX.mcConns = {}
MX.mcBehind = function(p1, p2)
	local a = (p1.CFrame + p1.CFrame.LookVector).Position
	local b = (p1.CFrame + p1.CFrame.LookVector * -1).Position
	return (a - p2.Position).Magnitude > (b - p2.Position).Magnitude
end
MX.mcDirection = function(p1, p2)
	local rd = p1.CFrame.RightVector:Dot(p1.Position - p2.Position)
	if rd > 0.5 then return MX.mcBehind(p1, p2) and "Right" or "Left" end
	if rd < -0.5 then return MX.mcBehind(p1, p2) and "Left" or "Right" end
	return "Straight"
end
MX.mcRegisterFolder = function(folder, gen)
	task.spawn(function()
		local black = {}
		for _, node in ipairs(folder:GetChildren()) do
			local nid = tonumber(node.Name:match("MinecartNode(%d+)"))
			if node:GetAttribute("DeathType") then black[node] = true end
			for i = 1, 20 do
				local nx = nid and folder:FindFirstChild("MinecartNode" .. (nid + i))
				if nx and nx:GetAttribute("DeathType") ~= nil then black[node] = true end
			end
			local pv = nid and folder:FindFirstChild("MinecartNode" .. (nid - 1))
			if pv and pv:GetAttribute("ForceConnect") then black[node] = nil end
			task.wait()
		end
		local registered = {}
		local function register()
			for _, node in ipairs(folder:GetChildren()) do
				if not registered[node] and node:GetAttribute("ForceConnect") then
					local nid = tonumber(node.Name:match("MinecartNode(%d+)"))
					local best, bd
					for _, other in ipairs(folder:GetChildren()) do
						local oid = tonumber(other.Name:match("MinecartNode(%d+)"))
						if other ~= node and oid and nid and oid > nid and not black[other] then
							local d = (node.Position - other.Position).Magnitude
							if not bd or d < bd then best, bd = other, d end
						end
					end
					if best then
						registered[node] = true
						MX.mcTurn[node] = MX.mcDirection(node, best)
						MX.mcNodes[#MX.mcNodes + 1] = node
					end
				end
			end
		end
		register()
		while MX.mcGen == gen and folder.Parent do
			task.wait(1)
			register()
		end
	end)
end
MX.mcMG = function()
	if MX.mcMGCache then return MX.mcMGCache end
	local pg = lp:FindFirstChild("PlayerGui")
	local ui = pg and pg:FindFirstChild("MainUI")
	local init = ui and ui:FindFirstChild("Initiator")
	local mgo = init and init:FindFirstChild("Main_Game")
	if mgo and mgo:IsA("ModuleScript") then
		local ok, mod = pcall(require, mgo)
		if ok and type(mod) == "table" then
			MX.mcMGCache = mod
			return mod
		end
	end
	return nil
end
MX.setMinecart = function(on)
	if MX.mcLoop then MX.mcLoop:Disconnect() MX.mcLoop = nil end
	for _, c in ipairs(MX.mcConns) do c:Disconnect() end
	MX.mcConns = {}
	MX.mcGen = (MX.mcGen or 0) + 1
	local gen = MX.mcGen
	MX.mcSteer = nil
	if MX.mcControls then
		pcall(function() MX.mcControls.GetMoveVector = MX.mcOrig end)
		MX.mcControls = nil
	end
	if MX.mcDucked then
		local mg = MX.mcMG()
		if mg and type(mg.crouch) == "function" then pcall(mg.crouch, false) end
		MX.mcDucked = false
	end
	if not on then return end
	MX.mcNodes, MX.mcDuck = {}, {}
	local seenF = setmetatable({}, { __mode = "k" })
	local function consider(d)
		if d.Name == "RunnerNodes" and not seenF[d] then
			seenF[d] = true
			MX.mcRegisterFolder(d, gen)
		elseif d.Name == "DuckBoard" then
			table.insert(MX.mcDuck, d)
		end
	end
	if rooms then
		for _, d in ipairs(rooms:GetDescendants()) do consider(d) end
		table.insert(MX.mcConns, rooms.DescendantAdded:Connect(consider))
	end
	-- ghi đè vector di chuyển của PlayerModule khi đang rẽ (game đọc cần lái qua đây)
	task.spawn(function()
		local ps = lp:WaitForChild("PlayerScripts", 10)
		local pm = ps and ps:WaitForChild("PlayerModule", 10)
		if not pm or MX.mcGen ~= gen then return end
		local ok, controls = pcall(function() return require(pm):GetControls() end)
		if not ok or not controls then
			setDebug("Tự lái Minecart: không hook được PlayerModule")
			return
		end
		local orig = controls.GetMoveVector
		MX.mcControls, MX.mcOrig = controls, orig
		controls.GetMoveVector = function(...)
			local steer = MX.mcSteer
			if steer ~= nil then return steer end
			return orig(...)
		end
	end)
	local lastMsg = 0
	MX.mcLoop = RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if not (cam and cam:FindFirstChild("MinecartRig")) then
			MX.mcSteer = nil
			if MX.mcDucked then
				local mg = MX.mcMG()
				if mg and type(mg.crouch) == "function" then pcall(mg.crouch, false) end
				MX.mcDucked = false
			end
			return
		end
		-- mốc rẽ gần nhất trong 30 studs
		local best, bd
		for _, node in ipairs(MX.mcNodes) do
			if node.Parent then
				local d = lp:DistanceFromCharacter(node.Position)
				if d < 30 and (not bd or d < bd) then best, bd = node, d end
			end
		end
		local mg = MX.mcMG()
		local ax = mg and tonumber(mg.ax) or 0
		if best then
			local t = MX.mcTurn[best]
			local dir = (t == "Left" and -1) or (t == "Right" and 1) or 0
			MX.mcSteer = dir == 0 and Vector3.zero or CFrame.Angles(0, -math.rad(ax), 0):VectorToWorldSpace(Vector3.new(dir, 0, 0))
			if os.clock() - lastMsg > 1 then
				lastMsg = os.clock()
				setDebug("Tự lái Minecart: rẽ " .. (t == "Left" and "TRÁI" or t == "Right" and "PHẢI" or "thẳng") .. " (mốc cách " .. math.floor(bd) .. "m)")
			end
		else
			MX.mcSteer = nil
		end
		-- ván DuckBoard: cúi khi tới gần
		local nearDuck = false
		for _, b in ipairs(MX.mcDuck) do
			if b.Parent and b.PrimaryPart and lp:DistanceFromCharacter(b.PrimaryPart.Position) < 15 then nearDuck = true break end
		end
		if mg and type(mg.crouch) == "function" then
			if nearDuck and not MX.mcDucked then
				pcall(mg.crouch, true)
				MX.mcDucked = true
			elseif not nearDuck and MX.mcDucked then
				pcall(mg.crouch, false)
				MX.mcDucked = false
			end
		end
	end)
	setDebug("Tự lái Minecart: đã bật (hoạt động khi bạn ngồi xe mỏ)")
end

-- Góc nhìn thứ 3: sau khi camera của game cập nhật xong, dời camera ra sau lưng (có raycast để không xuyên tường) và hiện thân mình
MX.setThird = function(on)
	pcall(function() RunService:UnbindFromRenderStep("MXThirdPerson") end)
	if not on then return end
	RunService:BindToRenderStep("MXThirdPerson", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		local char = lp.Character
		if not cam or not char then return end
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = 0 end
		end
		local cf = cam.CFrame
		local back = -cf.LookVector * 12 + Vector3.new(0, 1.5, 0)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local hit = workspace:Raycast(cf.Position, back, params)
		local pos = hit and (hit.Position - back.Unit * 0.5) or (cf.Position + back)
		cam.CFrame = CFrame.lookAt(pos, pos + cf.LookVector)
	end)
end

-- Giải mã Anchor (phòng 150 The Nest): đọc mã đang cần ở góc trái dưới, cộng/trừ theo sticky note ở Anchor (từng chữ số, vòng 0-9),
-- hiện mã cần nhập trên nhãn ESP; phần tự nhập nằm ở nút "Auto giải mã khi bấm vào máy Anchor"
MX.clean = function(t)
	return (tostring(t or ""):gsub("<[^>]+>", ""):gsub("\226\136\146", "-"))
end
MX.parse = function(t)
	t = MX.clean(t)
	local l, c = t:match("([A-E])%s*[:%-]?%s*(%d%d%d%d?)%s*$")
	if not l then l, c = t:match("[Aa]nchor%s*([A-E])%D+(%d+)") end
	return l, c
end
-- HUD góc trái dưới hiện chữ Anchor và mã ở 2 ô riêng (vd "C" và "524") nên ghép 2 ô gần nhau;
-- chỉ nhận chữ A-E để không đọc nhầm chữ/số khác trên màn hình (bản cũ từng đọc ra "S 3000")
-- nhãn có thật sự đang hiện trên màn hình không (bản cũ chỉ xét Visible của chính nhãn nên đọc nhầm cặp chữ/số ẩn của GUI khác, ra mã sai)
MX.shown = function(l)
	if not l.Visible or l.TextTransparency >= 1 then return false end
	local a = l.Parent
	while a do
		if a:IsA("GuiObject") and not a.Visible then return false end
		if a:IsA("LayerCollector") and not a.Enabled then return false end
		a = a.Parent
	end
	return true
end
MX.readTarget = function()
	local pr = MX.guiPair
	if pr and pr.l.Parent and pr.n.Parent and MX.shown(pr.l) and MX.shown(pr.n) then
		local l = MX.clean(pr.l.Text):match("^%s*([A-E])%s*$")
		local c = MX.clean(pr.n.Text):match("^%s*(%d%d%d%d?)%s*$")
		if l and c then return l, c end
	end
	MX.guiPair = nil
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	-- gom mọi cặp (chữ A-E, mã 3-4 số) đang hiện, chọn cặp nằm gần góc trái dưới nhất (đúng vị trí HUD của game)
	local cam = workspace.CurrentCamera
	local vh = cam and cam.ViewportSize.Y or 1000
	local best, bestScore, bl, bc
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextLabel") and not d:IsDescendantOf(gui) and MX.shown(d) then
			local l = MX.clean(d.Text):match("^%s*([A-E])%s*$")
			if l then
				local a = d.Parent
				for _ = 1, 3 do
					if not a or a == pg then break end
					for _, n in ipairs(a:GetDescendants()) do
						if n ~= d and n:IsA("TextLabel") and MX.shown(n) then
							local c = MX.clean(n.Text):match("^%s*(%d%d%d%d?)%s*$")
							if c and (d.AbsolutePosition - n.AbsolutePosition).Magnitude < 400 then
								local score = d.AbsolutePosition.X + (vh - d.AbsolutePosition.Y)
								if not best or score < bestScore then
									best, bestScore, bl, bc = { l = d, n = n }, score, l, c
								end
							end
						end
					end
					a = a.Parent
				end
			end
		end
	end
	if best then
		MX.guiPair = best
		return bl, bc
	end
	-- cách cũ: cả chữ và mã nằm chung một chuỗi
	local lb = MX.guiLabel
	if lb and lb.Parent then
		local l, c = MX.parse(lb.Text)
		if l then return l, c end
	end
	MX.guiLabel = nil
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextLabel") and d.Visible and d.Text ~= "" and not d:IsDescendantOf(gui) then
			local l, c = MX.parse(d.Text)
			if l then MX.guiLabel = d return l, c end
		end
	end
end
-- chỉ lấy model Anchor ngoài cùng (bỏ các phần con cũng có chữ "anchor" trong tên)
MX.topAnchor = function(d)
	local p = d.Parent
	while p and p ~= workspace and p ~= rooms do
		if p:IsA("Model") and p.Name:lower():find("anchor", 1, true) then return false end
		p = p.Parent
	end
	return true
end
MX.anchors = function()
	local out = {}
	if not rooms then return out end
	local a, b
	for _, r in ipairs(rooms:GetChildren()) do
		local n = tonumber(r.Name) or -1
		if not a or n > a.n then b = a a = { n = n, r = r }
		elseif not b or n > b.n then b = { n = n, r = r } end
	end
	for _, e in ipairs({ a, b }) do
		if e then
			for _, d in ipairs(e.r:GetDescendants()) do
				if d:IsA("Model") and d.Name:lower():find("anchor", 1, true) and not nameHasAny(d, { "hint", "paper", "holder", "slot" }) and MX.topAnchor(d) then
					out[#out + 1] = d
				end
			end
		end
	end
	return out
end
MX.letter = function(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = MX.clean(d.Text):match("^%s*([A-E])%s*$") -- chỉ nhận A-E (bản cũ nhận cả chữ "X" của nút đóng/ô khác nên báo nhầm "đây là Anchor X")
			if t then return t end
		end
	end
end
MX.anchorLetter = function(m)
	return MX.letter(m) or m.Name:match("[Aa]nchor[%s_%-]*([A-E])$")
end
MX.sticky = function(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("TextLabel") then
			local sg, n = MX.clean(d.Text):match("^%s*([%+%-])%s*(%d+)%s*$")
			if sg then return sg, tonumber(n) end
		end
	end
end
-- nút GUI có đang hiện thật trên màn hình không (ImageButton không có TextTransparency nên không dùng MX.shown)
MX.vis = function(d)
	local a = d
	while a do
		if a:IsA("GuiObject") and not a.Visible then return false end
		if a:IsA("LayerCollector") and not a.Enabled then return false end
		a = a.Parent
	end
	return true
end
-- bấm nút GUI: bắn đúng 1 tín hiệu mà game đang nối (Activated/Click/Down/Up); không có thì nhấp chuột ảo
MX.pressGui = function(b)
	if firesignal then
		local sigs = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" }
		if getconnections then
			for _, sn in ipairs(sigs) do
				local ok, cs = pcall(getconnections, b[sn])
				if ok and cs and #cs > 0 then
					pcall(firesignal, b[sn])
					return true
				end
			end
		else
			pcall(firesignal, b.Activated)
			pcall(firesignal, b.MouseButton1Click)
			return true
		end
	end
	pcall(function()
		local vim = game:GetService("VirtualInputManager")
		local c = b.AbsolutePosition + b.AbsoluteSize / 2
		local sg = b:FindFirstAncestorOfClass("ScreenGui")
		local iy = (sg and sg.IgnoreGuiInset) and 0 or game:GetService("GuiService"):GetGuiInset().Y
		vim:SendMouseButtonEvent(c.X, c.Y + iy, 0, true, game, 0)
		task.wait(0.05)
		vim:SendMouseButtonEvent(c.X, c.Y + iy, 0, false, game, 0)
	end)
	return true
end
MX.click = function(inst)
	if inst:IsA("ProximityPrompt") then
		pcall(fire, inst)
	elseif inst:IsA("ClickDetector") then
		pcall(function() fireclickdetector(inst) end)
	elseif inst:IsA("GuiButton") then
		MX.pressGui(inst)
	end
end
MX.say = function(msg)
	setDebug(msg)
	pcall(toast, msg, Color3.fromRGB(60, 90, 170))
end
-- chữ số mà một nút GUI đại diện: chữ của chính nó, TextLabel con, hoặc (khi byName) tên nút
MX.btnDigit = function(d, byName)
	if d:IsA("TextButton") then
		local x = MX.clean(d.Text):match("^%s*(%d)%s*$")
		if x then return x end
	end
	for _, c in ipairs(d:GetDescendants()) do
		if c:IsA("TextLabel") or c:IsA("TextButton") then
			local x = MX.clean(c.Text):match("^%s*(%d)%s*$")
			if x then return x end
		end
	end
	if byName then
		local nm = d.Name
		return nm:match("^%s*(%d)%s*$") or ((#nm <= 9 and not nm:match("%d%d$")) and nm:match("(%d)$") or nil)
	end
end
MX.findDigit = function(target, ch)
	-- 1) ngay trong model Anchor: nút GUI / ClickDetector / ProximityPrompt
	for _, d in ipairs(target:GetDescendants()) do
		if d:IsA("GuiButton") then
			if MX.btnDigit(d, true) == ch then return d end
		elseif d:IsA("ClickDetector") or d:IsA("ProximityPrompt") then
			local p = d.Parent
			if p then
				local nm = p.Name
				if nm == ch or (#nm <= 9 and nm:match("(%d)$") == ch and not nm:match("%d%d$")) then return d end
				local tl = p:FindFirstChildWhichIsA("TextLabel", true)
				if tl and MX.clean(tl.Text):match("^%s*(%d)%s*$") == ch then return d end
			end
		end
	end
	-- 2) bàn phím trên màn hình (TextButton hoặc ImageButton): chọn nhóm nút có nhiều chữ số nhất để khỏi nhầm với nút khác
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	local groups = {}
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("GuiButton") and not d:IsDescendantOf(gui) and MX.vis(d) then
			local x = MX.btnDigit(d, false)
			if x then
				local g = groups[d.Parent]
				if not g then g = { n = 0, map = {} } groups[d.Parent] = g end
				if not g.map[x] then g.map[x] = d g.n += 1 end
			end
		end
	end
	local best, bestN
	for _, g in pairs(groups) do
		if g.map[ch] and (not best or g.n > bestN) then best, bestN = g.map[ch], g.n end
	end
	return best
end
-- liệt kê nút đang hiện trên màn hình (để biết tên thật khi không tìm thấy bàn phím)
MX.listBtns = function()
	local out, seen = {}, {}
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, d in ipairs(pg:GetDescendants()) do
			if d:IsA("GuiButton") and not d:IsDescendantOf(gui) and MX.vis(d) then
				local tx = d:IsA("TextButton") and MX.clean(d.Text) or ""
				local k = d.Name .. (tx ~= "" and ("=" .. tx) or "")
				if not seen[k] then seen[k] = true out[#out + 1] = k end
				if #out >= 14 then break end
			end
		end
	end
	return table.concat(out, ", ")
end
MX.findLever = function(target)
	for _, d in ipairs(target:GetDescendants()) do
		if d:IsA("ClickDetector") or d:IsA("ProximityPrompt") then
			local pn = d.Parent and d.Parent.Name:lower() or ""
			local at = d:IsA("ProximityPrompt") and (d.ActionText or ""):lower() or ""
			if pn:find("lever", 1, true) or at:find("lever", 1, true) or at:find("pull", 1, true) then return d end
		end
	end
end
MX.enter = function(target, keys, keystr, skipOpen)
	if MX.busy then return end
	MX.busy = true
	local ok, err = pcall(function()
		local opened = false
		if not skipOpen then for _, d in ipairs(target:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				local at = (d.ActionText or ""):lower()
				local pn = d.Parent and d.Parent.Name:lower() or ""
				if not at:find("lever", 1, true) and not at:find("pull", 1, true) and not pn:find("lever", 1, true) and not pn:match("%d$") then
					pcall(fire, d)
					opened = true
					break
				end
			end
		end end
		if skipOpen then MX.say("Anchor: bạn đã bấm máy, đang nhập mã") else MX.say("Anchor: mở bàn phím" .. (opened and "" or " (không thấy nút mở)")) end
		task.wait(skipOpen and 1.0 or 0.8)
		for _, ch in ipairs(keys) do
			local ctl
			for _ = 1, 5 do -- bàn phím có thể hiện chậm sau khi bấm máy: thử lại tới 5 lần
				ctl = MX.findDigit(target, ch)
				if ctl then break end
				task.wait(0.4)
			end
			if ctl then MX.click(ctl) else MX.say("Anchor: không thấy nút số " .. ch .. " | nút đang hiện: " .. MX.listBtns()) end
			task.wait(0.3)
		end
		local lever = MX.findLever(target)
		if lever then
			MX.click(lever)
			MX.say("Anchor: đã nhập " .. keystr .. " và kéo cần")
		else
			MX.say("Anchor: đã nhập " .. keystr .. ", không thấy cần gạt")
		end
	end)
	if not ok then MX.say("Anchor: lỗi - " .. tostring(err)) end
	MX.busy = false
end
-- nhãn Anchor chi tiết: chữ cái A-E, ghi chú +/- trên Anchor, trạng thái bảng, và mã cần nhập nếu đây là Anchor mục tiêu
MX.anchorText = function(m)
	local letter = MX.letter(m) or m.Name:match("[Aa]nchor[%s_%-]*([A-E])$")
	local sg, n = MX.sticky(m)
	local state
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = MX.clean(d.Text)
			if t ~= "" and #t <= 8 and t:find("%S") and not t:match("^%s*%u%s*$") and not t:match("^%s*[%+%-]%s*%d+%s*$") then
				state = t
				break
			end
		end
	end
	local text = "Anchor " .. (letter or "?")
	if sg then text = text .. " (ghi chú " .. sg .. n .. ")" end
	if state then text = text .. " [" .. state .. "]" end
	local isTarget = false
	if MX.tgtCode and letter and letter == MX.tgtLetter then
		isTarget = true
		local mod = sg and (sg == "-" and -n or n) or 0
		local keys = {}
		for ch in MX.tgtCode:gmatch("%d") do keys[#keys + 1] = tostring((tonumber(ch) + mod) % 10) end
		text = text .. "  >> NHẬP " .. table.concat(keys) .. " (mã " .. MX.tgtCode .. ")"
	end
	return text, isTarget
end

-- Auto giải mã khi bạn tự bấm vào máy Anchor: bạn chỉ cần mở bàn phím, script tự nhập mã đúng và kéo cần
MX.keysFor = function(m)
	local letter, code = MX.readTarget()
	if not code then return nil, "chưa đọc được mã (bấm nút đỏ ở terminal trước)" end
	local mine = MX.letter(m)
	if mine and letter and mine ~= letter then return nil, "đây là Anchor " .. mine .. ", mã đang cần là của Anchor " .. letter end
	local sg, n = MX.sticky(m)
	local mod = sg and (sg == "-" and -n or n) or 0
	local keys = {}
	for ch in code:gmatch("%d") do keys[#keys + 1] = tostring((tonumber(ch) + mod) % 10) end
	return keys, table.concat(keys)
end
MX.cd = MX.cd or setmetatable({}, { __mode = "k" }) -- thời gian chờ giữa 2 lần giải (bản trước thiếu dòng này nên pressSolve lỗi ngay và không giải gì)
MX.pressSolve = function(m)
	local ok, err = pcall(function()
		if MX.busy or (MX.cd[m] or 0) > os.clock() then return end
		MX.say("Anchor: đã nhận cú bấm máy, đang đọc mã...")
		local keys, keystr = MX.keysFor(m)
		if not keys then MX.say("Anchor: " .. tostring(keystr)) return end
		MX.cd[m] = os.clock() + 8
		MX.enter(m, keys, keystr, true)
	end)
	if not ok then MX.say("Anchor: lỗi - " .. tostring(err)) end
end
MX.anchorOf = function(inst)
	local p = inst
	for _ = 1, 8 do
		if not p or p == workspace then return nil end
		if p:IsA("Model") and p.Name:lower():find("anchor", 1, true) and MX.topAnchor(p) then return p end
		p = p.Parent
	end
end
MX.anchorNear = function(pp)
	local pos
	local par = pp.Parent
	if par and par:IsA("BasePart") then pos = par.Position
	elseif par and par:IsA("Attachment") then pos = par.WorldPosition
	elseif par and par:IsA("Model") then pos = par:GetPivot().Position end
	if not pos then return nil end
	local best, bestD = nil, 14
	for _, m in ipairs(MX.anchors()) do
		local d = (m:GetPivot().Position - pos).Magnitude
		if d < bestD then best, bestD = m, d end
	end
	return best
end
MX.isOpener = function(pp)
	local at = (pp.ActionText or ""):lower()
	local pn = pp.Parent and pp.Parent.Name:lower() or ""
	return not at:find("lever", 1, true) and not at:find("pull", 1, true) and not pn:find("lever", 1, true) and not pn:match("%d$")
end
-- ghi lại thứ ở gần khi mình chết, để biết chết vì gì
local function hookDeath(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Connect(function()
		local root = char:FindFirstChild("HumanoidRootPart")
		local names, seen = {}, {}
		if root then
			for _, m in ipairs(workspace:GetChildren()) do
				if m:IsA("Model") and m ~= char and not Players:GetPlayerFromCharacter(m) and not seen[m.Name] then
					local r = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
					if r and (r.Position - root.Position).Magnitude < 80 then
						seen[m.Name] = true
						names[#names + 1] = m.Name
					end
				end
			end
		end
		-- thêm các vật sát người (trong phòng) để biết cái gì giết mình: tay Seek, đèn chùm, đá, vực...
		local near, nseen = {}, {}
		if root and rooms then
			for _, m in ipairs(rooms:GetDescendants()) do
				if (m:IsA("Model") or m:IsA("BasePart")) and not nseen[m.Name] then
					local p = m:IsA("BasePart") and m.Position or (m.PrimaryPart and m.PrimaryPart.Position)
					if p and (p - root.Position).Magnitude < 18 and not m.Name:lower():find("floor", 1, true) and not m.Name:lower():find("wall", 1, true) then
						nseen[m.Name] = true
						near[#near + 1] = m.Name
					end
				end
				if #near >= 12 then break end
			end
		end
		local y = root and math.floor(root.Position.Y) or 0
		setDebug("Chết! Gần đó: " .. (#names > 0 and table.concat(names, ", ", 1, math.min(#names, 6)) or "không có")
			.. " | Sát người: " .. (#near > 0 and table.concat(near, ", ") or "không có") .. " | Y=" .. y)
	end)
end
if lp.Character then task.spawn(hookDeath, lp.Character) end
lp.CharacterAdded:Connect(function(c) task.spawn(hookDeath, c) end)
end

list = pageTools
addToggle("Fullbright", "Fullbright", setFullbright)
addToggle("Fix lag (giảm đồ họa)", "LowGfx", setLowGfx)
list = pageEsp
addToggle("Door ESP", "DoorESP", function(on)
	if on then
		ensureScan()
		for _, d in ipairs(rooms:GetDescendants()) do scan(d) end
		local c = 0
		for _, data in pairs(espObjs) do if data.kind == "door" then c += 1 end end
		setDebug("Door ESP: " .. c .. " cửa")
	else
		clearESP("door")
		maybeStopScan()
	end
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
local figConn
local function isFigureModel(i)
	if not i:IsA("Model") then return false end
	local n = i.Name:lower()
	return n:sub(1, 6) == "figure" and not n:find("setup") and (i:FindFirstChildOfClass("Humanoid") ~= nil or n == "figurerig" or n == "figureragdoll") and i:FindFirstChildWhichIsA("BasePart", true) ~= nil
end
addToggle("Figure ESP", "FigureESP", function(on)
	if figConn then figConn:Disconnect() figConn = nil end
	if not on then clearESP("figure") return end
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if isFigureModel(d) then addFigure(d) n += 1 end
	end
	setDebug("Figure ESP: đang theo dõi, hiện thấy " .. n)
	figConn = workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and d.Name:lower():find("figure") then
			task.wait(0.5)
			if isFigureModel(d) then addFigure(d) setDebug("Figure ESP: " .. d.Name) end
		end
	end)
end)
local entConn
addToggle("Rush/Ambush ESP", "EntityESP", function(on)
	if entConn then entConn:Disconnect() entConn = nil end
	if not on then clearESP("entity") return end
	for name, text in pairs(ENTITY_ESP_NAMES) do
		local e = workspace:FindFirstChild(name)
		if e then addEntityESP(e, text) end
	end
	entConn = workspace.ChildAdded:Connect(function(c)
		local text = ENTITY_ESP_NAMES[c.Name]
		if text then
			task.wait(0.1) -- chờ model load xong phần thân
			if c:IsDescendantOf(workspace) then addEntityESP(c, text) end
		end
	end)
end)
local itemLoop
addToggle("Item ESP", "ItemESP", function(on)
	if itemLoop then itemLoop:Disconnect() itemLoop = nil end
	if on then
		ensureScan()
		if rooms then for _, d in ipairs(rooms:GetDescendants()) do scan(d) end end
		-- dọn ESP của món đã nhặt + quét lại định kỳ để bắt vật phẩm mới
		local acc, rescan = 0, 0
		local function scanDrops()
			local drops = workspace:FindFirstChild("Drops")
			if drops then for _, d in ipairs(drops:GetDescendants()) do scan(d) end end
		end
		scanDrops()
		itemLoop = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 1 then return end
			acc = 0
			rescan += 1
			if rescan >= 4 then
				rescan = 0
				scanRecent()
				scanDrops()
			end
			for inst, data in pairs(espObjs) do
				if data.kind == "item" then
					local alive = false
					if inst.Parent and hasVisiblePart(inst) and not (UNIQUE_ITEMS[inst.Name] and ownsTool(inst.Name)) then
						for _, d in ipairs(inst:GetDescendants()) do
							if d:IsA("ProximityPrompt") and d.Enabled then alive = true break end
						end
						if not alive and inst:IsA("BasePart") then
							for _, d in ipairs(inst:GetChildren()) do
								if d:IsA("ProximityPrompt") and d.Enabled then alive = true break end
							end
						end
					end
					if not alive then
						for _, o in ipairs(data.objs) do pcall(function() o:Destroy() end) end
						espObjs[inst] = nil
					end
				end
			end
		end)
	else
		clearESP("item")
		maybeStopScan()
	end
end)
local fuseLoop
addToggle("Fuse ESP", "FuseESP", function(on)
	if fuseLoop then fuseLoop:Disconnect() fuseLoop = nil end
	if on then
		ensureScan()
		local function scanFuseIn(root)
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("ProximityPrompt") or d:IsA("Model") then scan(d) end
			end
		end
		local function scanAll()
			if rooms then scanFuseIn(rooms) end
			local drops = workspace:FindFirstChild("Drops")
			if drops then scanFuseIn(drops) end
		end
		scanAll()
		local acc = 0
		fuseLoop = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 2 then return end
			acc = 0
			-- quét lại 2 phòng mới nhất (cầu chì trong tủ có thể sinh muộn)
			if rooms then
				local a, b
				for _, r in ipairs(rooms:GetChildren()) do
					local n = tonumber(r.Name) or -1
					if not a or n > a.n then b = a a = { n = n, r = r }
					elseif not b or n > b.n then b = { n = n, r = r } end
				end
				for _, e in ipairs({ a, b }) do if e then scanFuseIn(e.r) end end
			end
			local drops = workspace:FindFirstChild("Drops")
			if drops then scanFuseIn(drops) end
			-- chỉ xoá ESP khi cầu chì đã biến mất hoặc đã nằm trong túi/tay mình
			for inst, data in pairs(espObjs) do
				if data.kind == "fuse" then
					local gone = not inst.Parent or not inst:IsDescendantOf(workspace)
					local held = lp.Character and inst:IsDescendantOf(lp.Character)
					if gone or held then
						for _, o in ipairs(data.objs) do pcall(function() o:Destroy() end) end
						espObjs[inst] = nil
					end
				end
			end
		end)
	else
		clearESP("fuse")
		maybeStopScan()
	end
end)
addToggle("Player ESP", "PlayerESP", setPlayerESP)

--================= PORT TỪ MAIN_DOORS: MỞ CỬA TỪ XA / TỰ TƯƠNG TÁC / TƯƠNG TÁC NHANH =================--
-- (dùng bảng MX để không thêm biến local ở cấp cao nhất)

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
	MX.sliders[label] = { get = getFn, set = function(v) setFn(v) refresh() end }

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

-- ===== Mở cửa từ xa: bắn ClientOpen của cửa khi đứng trong tầm (tối đa 75 studs) =====
MX.dr = { dist = 75, cd = 1.5, doors = {} }
MX.isDoorObj = function(o)
	return o and o.Name == "Door" and o.Parent ~= nil and tonumber(o.Parent.Name) ~= nil
end
MX.setDoorReach = function(on)
	local dr = MX.dr
	if dr.conn then dr.conn:Disconnect() dr.conn = nil end
	if dr.added then dr.added:Disconnect() dr.added = nil end
	dr.doors = {}
	if not on then return end
	local function reg(o)
		if MX.isDoorObj(o) and not dr.doors[o] then
			dr.doors[o] = { last = os.clock() }
			task.spawn(function()
				local part = o:WaitForChild("Door", 5)
				local snd = part and part:WaitForChild("Open", 5)
				-- cửa đã mở xong thì thôi theo dõi
				if snd then snd.Played:Once(function() dr.doors[o] = nil end) end
			end)
		end
	end
	for _, o in ipairs(workspace:GetDescendants()) do reg(o) end
	dr.added = workspace.DescendantAdded:Connect(reg)
	local acc = 0
	dr.conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then return end
		acc = 0
		if not lp.Character then return end
		for o, info in pairs(dr.doors) do
			if not o.Parent then
				dr.doors[o] = nil
			else
				local part, co = o:FindFirstChild("Door"), o:FindFirstChild("ClientOpen")
				if part and co and part:IsA("BasePart") and os.clock() - info.last > dr.cd
					and lp:DistanceFromCharacter(part.Position) < dr.dist then
					info.last = os.clock()
					pcall(function() co:FireServer() end)
				end
			end
		end
	end)
	setDebug("Mở cửa từ xa: bật (tầm " .. dr.dist .. " studs)")
end

-- ===== Tự tương tác: tự bấm các nút tương tác trong tầm (bỏ qua nút nguy hiểm / không cần) =====
MX.ai = { prompts = {}, last = setmetatable({}, { __mode = "k" }) }
MX.AI_BLACKLIST = {
	HidePrompt = true, RiftPrompt = true, StarRiftPrompt = true, InteractPrompt = true, ClimbPrompt = true,
	DonatePrompt = true, DialoguePrompt = true, RevivePrompt = true, EnterPrompt = true, AnimatePrompt = true,
	ToolEventPrompt = true, Prompt = true, PropPrompt = true, SeatPrompt = true,
}
MX.hasItem = function(name)
	local ch, bp = lp.Character, lp:FindFirstChild("Backpack")
	return (ch and ch:FindFirstChild(name)) or (bp and bp:FindFirstChild(name)) or nil
end
MX.packFull = function(p)
	local d, m = p:GetAttribute("Durability"), p:GetAttribute("DurabilityMax")
	return d ~= nil and m ~= nil and d >= m
end

MX.trigger = function(pp)
	if not pp or not pp.Parent or not fireproximityprompt then return end
	if MX.AI_BLACKLIST[pp.Name] then return end
	local last = MX.ai.last[pp]
	if last and os.clock() - last < 0.1 then return end
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local has = MX.hasItem
	local parent = pp.Parent
	local pn, gp = parent.Name, parent.Parent

	local pItem = has(pn)
	if pItem and pItem:GetAttribute("Durability") and pItem:GetAttribute("DurabilityMax")
		and pItem:GetAttribute("Durability") >= pItem:GetAttribute("DurabilityMax") then return end

	local lockNames = { UnlockPrompt = true, SkullPrompt = true, LockPrompt = true, ThingToEnable = true, FusesPrompt = true }
	local isLock = lockNames[pp.Name] or parent:GetAttribute("Locked") == true
		or (gp and gp.Name == "Locker_Small_Locked" and pp.Name == "ActivateEventPrompt")
	if isLock then
		local hasKey = false
		for _, k in ipairs({ "Key", "GeneratorFuse", "KeyBackdoor", "KeyElectrical", "KeyIron", "Lockpick", "SkeletonKey", "Shears", "Multitool" }) do
			if has(k) then hasKey = true break end
		end
		if not hasKey then return end
	end
	if (pn == "CuttableVines" or pn == "Chest_Vine" or pn == "Cellar") and not has("Shears") and not has("Multitool") then return end
	if pn == "SkullLock" and not has("SkeletonKey") then return end
	if (pn == "Lock1" or pn == "Lock2") and not has("Lockpick") and not has("Multitool") then return end
	if has("Shears") and isLock and pn ~= "CuttableVines" and pn ~= "Chest_Vine" and pn ~= "Cellar" then return end
	if (pn == "KeyObtain" and (has("Key") or has("KeyBackdoor"))) or (pn == "ElectricalKeyObtain" and has("KeyElectrical")) then return end

	local drops = workspace:FindFirstChild("Drops")
	if drops and pp:IsDescendantOf(drops) then return end
	if pn == "TrackLever" then return end
	if pp.Name == "ActivateEventPrompt" and (pp.ActionText == "Close" or pn == "ElevatorBreaker" or (gp and gp.Name == "IndustrialGate")) then return end
	if pp.Name == "ActivateEventPrompt" and (pn == "Padlock" or pn == "MinesAnchor") then return end
	if pn == "LeverForGate" and pp:GetAttribute("Interactions") then return end
	if gp and (gp.Name == "DoorFake" or gp.Name == "FakeDoor") then return end
	if pp:GetAttribute("AutoInteractIgnore") then return end

	if pn == "Bandage" then
		local bp = has("BandagePack")
		if hum.Health >= hum.MaxHealth and not bp then return end
		if bp and MX.packFull(bp) then return end
	end
	if pn == "Battery" then
		local tool, bp = char:FindFirstChildOfClass("Tool"), has("BatteryPack")
		if not tool and not bp then return end
		if tool and tool:GetAttribute("LightSource") then
			if tool:GetAttribute("Durability") and tool:GetAttribute("DurabilityMax")
				and tool:GetAttribute("Durability") > tool:GetAttribute("DurabilityMax") then return end
		elseif not bp then return end
		if bp and MX.packFull(bp) then return end
	end
	if (pn == "LibraryHintPaper" or pn == "PickupItem") and (has("LibraryHintPaper") or has("LibraryHintPaperHard")) then return end
	if pn == "AlarmClock" and has("AlarmClock") then return end
	if pn == "KeyObtainFake" or pn == "TithingPlate" then return end

	MX.ai.last[pp] = os.clock()
	pcall(fireproximityprompt, pp)
end

MX.setAutoInteract = function(on)
	local ai = MX.ai
	if ai.conn then ai.conn:Disconnect() ai.conn = nil end
	if ai.added then ai.added:Disconnect() ai.added = nil end
	ai.prompts = {}
	if not on then return end
	if not fireproximityprompt then
		setDebug("Tự tương tác: executor không có fireproximityprompt")
		if toast then toast("Tự tương tác cần fireproximityprompt", Color3.fromRGB(170, 30, 30)) end
		return
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then ai.prompts[d] = true end
	end
	ai.added = workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then ai.prompts[d] = true end
	end)
	local acc = 0
	ai.conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		if not lp.Character then return end
		local room = tonumber(lp:GetAttribute("CurrentRoom"))
		for pp in pairs(ai.prompts) do
			if not pp.Parent then
				ai.prompts[pp] = nil
			else
				local pr = pp:GetAttribute("ParentRoom")
				if not (pr and room and tonumber(pr) ~= room) then
					local par, dist = pp.Parent, nil
					if par:IsA("BasePart") then
						dist = lp:DistanceFromCharacter(par.Position)
					elseif par:IsA("Model") and par.PrimaryPart then
						dist = lp:DistanceFromCharacter(par.PrimaryPart.Position)
					end
					if dist and dist <= pp.MaxActivationDistance
						and (pp.Enabled or pp.Name == "LongPushPrompt" or pp.Name == "BigPropPrompt") then
						task.spawn(MX.trigger, pp)
					end
				end
			end
		end
	end)
	setDebug("Tự tương tác: bật")
end

-- ===== Tương tác nhanh: mọi nút chỉ cần bấm, không phải giữ =====
MX.ip = { prompts = {} }
MX.instantApply = function(pp, on)
	local old = pp:GetAttribute("HoldDuration_Old")
	if old == nil then
		old = pp.HoldDuration
		pp:SetAttribute("HoldDuration_Old", old)
	end
	pp.HoldDuration = on and 0 or old
end
MX.setInstant = function(on)
	local ip = MX.ip
	if ip.added then ip.added:Disconnect() ip.added = nil end
	for pp in pairs(ip.prompts) do
		if pp.Parent then pcall(MX.instantApply, pp, false) end
	end
	ip.prompts = {}
	if not on then return end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			ip.prompts[d] = true
			pcall(MX.instantApply, d, true)
		end
	end
	ip.added = workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			ip.prompts[d] = true
			pcall(MX.instantApply, d, true)
		end
	end)
	setDebug("Tương tác nhanh: bật")
end


list = pageMain
addToggle("Hiện mã cửa 50", "AutoCode", setAutoCode)
list = MX.pageAnti
addToggle("Anti Giggle", "AGiggle", function() MX.antiScan("AGiggle") end)
addToggle("Anti Dupe", "ADupe", function() MX.antiScan("ADupe") end)
addToggle("Anti Gloombat", "AGloom", function() MX.antiScan("AGloom") end)
addToggle("Anti Killbricks", "AKill", function() MX.antiScan("AKill") end)
addToggle("Anti Snare", "ASnare", function() MX.antiScan("ASnare") end)
addToggle("Anti Vacuum", "AVac", function() MX.antiScan("AVac") end)
addToggle("Anti Banana", "ABanana", function() MX.antiScan("ABanana") end)
addToggle("Anti Jeff", "AJeff", function() MX.antiScan("AJeff") end)
addToggle("Anti Screech/Halt/Eyes", "AntiEnt", setAntiEntities)
addToggle("Anti A-90/Surge", "AA90", function(on) MX.swapRemotes({ "A90", "Surge" }, on) end)
list = pageMain
addToggle("Tự mở khoá thư viện", "AutoLib", MX.setAutoLib)
MX.addSlider("Cự ly mở khoá", function() return MX.libDist end, function(v) MX.libDist = v end, 1, 50, 1)
addToggle("Tự giải cầu giao", "AutoBreaker", MX.setAutoBreaker)
addToggle("Auto Minigame (beta)", "AutoMini", MX.setAutoMini)

addToggle("Mở cửa nhanh", "FastDoor", setFastDoor)
addToggle("Mở cửa từ xa", "DoorReach", MX.setDoorReach)
MX.addSlider("Tầm mở cửa", function() return MX.dr.dist end, function(v) MX.dr.dist = v end, 1, 75, 1)
addToggle("Tự tương tác", "AutoInteract", MX.setAutoInteract)
addToggle("Tương tác nhanh", "InstantPrompts", MX.setInstant)
addToggle("Thông báo nguy hiểm", "Notify", setNotify)
list = pageTools
addToggle("Speed", "Speed", setSpeed)


MX.addSlider("Tốc độ", function() return speedValue end, MX.setSpeedValue, 1, 90, 1)


list = pageEsp
addToggle("Anchor/Antenna ESP", "MineESP", setMineESP)
addToggle("Giggle ESP", "GiggleESP", setGiggleESP)
addToggle("Grumble ESP", "GrumbleESP", MX.setGrumble)
addToggle("Đường Eyestalk", "EyePath", MX.setEyePath)
list = pageMines
addToggle("Đường Seek", "SeekPath", MX.setSeekPath)
addToggle("Tự lái xe mỏ", "AutoMinecart", MX.setMinecart)
list = pageTools
addToggle("Góc nhìn thứ 3", "ThirdPerson", MX.setThird)
addToggle("Ẩn xe mỏ", "CartGhost", MX.setCart)

--================= ANTI MANDRAKE + ESP MONUMENT + ESP CẦN GẠT CẮT DÂY LEO (The Outdoors) =================--
-- Tên model/nút là đoán theo tên trong game; sai thì sửa trong các điều kiện tên bên dưới. Đặt trong do-end để không tốn slot local.
do
	local function newestRooms()
		local out = {}
		if rooms then
			local a, b
			for _, r in ipairs(rooms:GetChildren()) do
				local n = tonumber(r.Name) or -1
				if not a or n > a.n then b = a a = { n = n, r = r }
				elseif not b or n > b.n then b = { n = n, r = r } end
			end
			if a then out[#out + 1] = a.r end
			if b then out[#out + 1] = b.r end
		end
		return out
	end

	-- gọi fn(d) cho mọi vật trong 2 phòng mới nhất, các vật nằm trực tiếp trong workspace và Drops
	local function eachCandidate(fn)
		for _, r in ipairs(newestRooms()) do
			for _, d in ipairs(r:GetDescendants()) do fn(d) end
		end
		for _, c in ipairs(workspace:GetChildren()) do
			fn(c)
			if c:IsA("Folder") then for _, d in ipairs(c:GetChildren()) do fn(d) end end
		end
		local drops = workspace:FindFirstChild("Drops")
		if drops then for _, d in ipairs(drops:GetDescendants()) do fn(d) end end
	end

	local function addHighlight(inst, color)
		local data = espObjs[inst]
		if not data then return end
		local hl = Instance.new("Highlight")
		hl.Adornee = inst
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillColor = color
		hl.FillTransparency = 0.6
		hl.OutlineColor = color
		hl.Parent = inst
		data.objs[#data.objs + 1] = hl
	end

	local function makeLoop(kind, scan)
		local loop
		return function(on)
			if loop then loop:Disconnect() loop = nil end
			if not on then clearESP(kind) return end
			scan()
			local acc = 0
			loop = RunService.Heartbeat:Connect(function(dt)
				acc += dt
				if acc >= 2 then acc = 0 scan() end
			end)
		end
	end

	-- ---------- Monument ESP ----------
	-- Monument giả dạng cột đá và đuổi khi không ai nhìn. Trên map có nhiều cột đá trang trí nên ESP có thể hiện cả cột không phải quái.
	MX.setMonumentESP = makeLoop("monument", function()
		eachCandidate(function(d)
			if espObjs[d] or not (d:IsA("Model") or d:IsA("BasePart")) then return end
			if not d.Name:lower():find("monument", 1, true) then return end
			if d.Parent and d.Parent:IsA("Model") and d.Parent.Name:lower():find("monument", 1, true) then return end
			if not hasVisiblePart(d) then return end
			addTextESP(d, "monument", "MONUMENT (nhìn nó!)", Color3.fromRGB(255, 200, 80))
			addHighlight(d, Color3.fromRGB(255, 200, 80))
		end)
	end)

	-- ---------- ESP cần gạt cắt dây leo (Hedge Maze: mỗi cần gạt đứng cạnh một máy chém, kéo là cắt một dây leo) ----------
	-- Cần gạt hết dùng (bạn kéo, đồng đội kéo, hoặc nút bị tắt/huỷ) thì ESP tự biến mất và không hiện lại.
	local usedLevers = setmetatable({}, { __mode = "k" })
	local USED_ATTR = { "Pulled", "Used", "Activated", "Open", "Opened", "Cut", "Done", "Completed" }

	local function hasEnabledPrompt(o)
		if o:IsA("ProximityPrompt") then return o.Enabled end
		for _, p in ipairs(o:GetDescendants()) do
			if p:IsA("ProximityPrompt") and p.Enabled then return true end
		end
		return false
	end
	local function isUsed(o)
		if usedLevers[o] then return true end
		for _, a in ipairs(USED_ATTR) do
			if o:GetAttribute(a) == true then return true end
		end
		return false
	end
	local function dropESP(inst)
		local data = espObjs[inst]
		if data then
			for _, o in ipairs(data.objs) do pcall(function() o:Destroy() end) end
			espObjs[inst] = nil
		end
	end

	-- bạn tự kéo cần: bỏ ESP ngay, không đợi vòng quét
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(pp, plr)
		if plr ~= lp then return end
		for inst, data in pairs(espObjs) do
			if data.kind == "vinelever" and pp:IsDescendantOf(inst) then
				usedLevers[inst] = true
				dropESP(inst)
			end
		end
	end)

	local vineLoop
	local function scanVine()
		-- dọn các cần gạt đã dùng / hết nút / bị huỷ
		for inst, data in pairs(espObjs) do
			if data.kind == "vinelever" and (not inst.Parent or isUsed(inst) or not hasEnabledPrompt(inst)) then
				dropESP(inst)
			end
		end
		local guil, levers = {}, {}
		eachCandidate(function(d)
			if espObjs[d] or not (d:IsA("Model") or d:IsA("BasePart")) then return end
			local n = d.Name:lower()
			if n:find("guillotine", 1, true) then
				local pos = d:IsA("Model") and d:GetPivot().Position or d.Position
				guil[#guil + 1] = pos
			elseif n:find("lever", 1, true) and d.Name ~= "LeverForGate" and not isUsed(d) and hasEnabledPrompt(d) then
				levers[#levers + 1] = d
			end
		end)
		for _, d in ipairs(levers) do
			local ok = false
			-- tên của chính nó hoặc cha (tối đa 5 cấp) có vine/guillotine/cut
			local o = d
			for _ = 1, 5 do
				if not o or o == workspace then break end
				local ln = o.Name:lower()
				if ln:find("vine", 1, true) or ln:find("guillotine", 1, true) or ln:find("cut", 1, true) then ok = true break end
				o = o.Parent
			end
			-- hoặc có máy chém ngay cạnh (trong 40 studs)
			if not ok then
				local pos = d:IsA("Model") and d:GetPivot().Position or d.Position
				for _, g in ipairs(guil) do
					if (g - pos).Magnitude <= 40 then ok = true break end
				end
			end
			if ok and hasVisiblePart(d) then
				addTextESP(d, "vinelever", "CẦN GẠT cắt dây leo", Color3.fromRGB(120, 255, 160))
				addHighlight(d, Color3.fromRGB(120, 255, 160))
			end
		end
	end
	MX.setVineLever = function(on)
		if vineLoop then vineLoop:Disconnect() vineLoop = nil end
		if not on then clearESP("vinelever") return end
		scanVine()
		local acc = 0
		vineLoop = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= 1 then acc = 0 scanVine() end -- 1 giây/lần để cần gạt vừa kéo xong biến mất nhanh
		end)
	end

	-- ---------- Bramble ESP (thực thể gai trong vườn The Outdoors) ----------
	-- Quái cao, người phủ gai và dây leo, có bông hoa đỏ trên mặt, đi lang thang trong vườn. Nhận theo tên model chứa "bramble".
	local brambleLoop, brambleAdded
	local function considerBramble(d)
		if espObjs[d] or not d:IsA("Model") then return end
		if not d.Name:lower():find("bramble", 1, true) then return end
		if not hasVisiblePart(d) then return end
		addTextESP(d, "bramble", "BRAMBLE", Color3.fromRGB(255, 70, 70))
		addHighlight(d, Color3.fromRGB(255, 70, 70))
	end
	MX.setBrambleESP = function(on)
		if brambleLoop then brambleLoop:Disconnect() brambleLoop = nil end
		if brambleAdded then brambleAdded:Disconnect() brambleAdded = nil end
		if not on then clearESP("bramble") return end
		eachCandidate(considerBramble)
		local acc = 0
		brambleLoop = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= 1 then acc = 0 eachCandidate(considerBramble) end
		end)
		-- xuất hiện ở đâu trong workspace cũng hiện ngay
		brambleAdded = workspace.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and d.Name:lower():find("bramble", 1, true) then
				task.wait(0.2)
				if d.Parent then considerBramble(d) end
			end
		end)
	end

	-- ---------- Anti Mandrake: nhặt Mandrake rồi trồng lại ----------
	-- Mandrake nhổ mình lên, bay tới và thét; nghe thét đủ lâu là chết ngay, trừ khi bị trồng lại (hoặc đưa cho Groundskeeper).
	-- Sát thương do server tính nên không chặn được từ máy bạn; script chỉ làm thay bước nhặt + trồng lại.
	local solving = setmetatable({}, { __mode = "k" })
	function MX.mandrakeSolve(o)
		if solving[o] then return end
		solving[o] = true
		pcall(toast, "Anti Mandrake: có Mandrake, đang nhặt và trồng lại...", Color3.fromRGB(190, 130, 20))
		local t0, plantPrompts, lastScan = os.clock(), {}, 0
		while S.AMandrake and o.Parent and os.clock() - t0 < 25 do
			-- tắt tiếng thét (chỉ ở máy bạn, không cứu được mạng)
			for _, d in ipairs(o:GetDescendants()) do
				if d:IsA("Sound") and d.Volume > 0 then d.Volume = 0 end
			end
			-- nhặt: nút nằm trên chính Mandrake
			for _, d in ipairs(o:GetDescendants()) do
				if d:IsA("ProximityPrompt") and d.Enabled then fire(d) end
			end
			-- trồng lại: nút có chữ "plant" hoặc nằm ở hố/vật tên mandrake, gần bạn (làm mới danh sách mỗi 2 giây)
			if os.clock() - lastScan > 2 then
				lastScan = os.clock()
				table.clear(plantPrompts)
				eachCandidate(function(d)
					if d:IsA("ProximityPrompt") and d.Enabled and not d:IsDescendantOf(o) then
						local at = d.ActionText:lower()
						local pn = d.Parent and d.Parent.Name:lower() or ""
						if at:find("plant", 1, true) or pn:find("mandrake", 1, true) or pn:find("hole", 1, true) then
							plantPrompts[#plantPrompts + 1] = d
						end
					end
				end)
			end
			local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			if root then
				for _, pp in ipairs(plantPrompts) do
					local par = pp.Parent
					local pos = par and (par:IsA("BasePart") and par.Position or (par:IsA("Model") and par:GetPivot().Position))
					if pos and (pos - root.Position).Magnitude <= 30 and pp.Parent and pp.Enabled then fire(pp) end
				end
			end
			task.wait(0.4)
		end
		solving[o] = nil
	end
end

list = MX.pageOut
addToggle("Anti Mandrake (nhặt + trồng lại)", "AMandrake", function() MX.antiScan("AMandrake") end)
addToggle("Monument ESP", "MonumentESP", MX.setMonumentESP)
addToggle("Cần gạt cắt dây leo ESP", "VineLeverESP", MX.setVineLever)
addToggle("Bramble ESP", "BrambleESP", MX.setBrambleESP)

--================= KHUNG TƯƠNG THÍCH main_doors (State / Globals / Functions) =================--
-- 3 phần bên dưới (XUYÊN TƯỜNG, FLY, NHẢY VÔ HẠN) được CHÉP NGUYÊN VĂN từ main_doors_1.lua, không sửa logic.
-- Chỉ có lớp bọc ở ngoài để chạy trong menu này: State của main_doors được ánh xạ sang công tắc của menu.
MX.md = { Globals = {}, Functions = {} }
MX.md.State = setmetatable({ FreecamSpeed = 50, FreecamSens = 1, Freecam = false }, {
	__index = function(_, k)
		if k == "WallPass" then return S.WallPass == true end
		if k == "WallPassSpeed" then return MX.wp and MX.wp.speed or 2.25 end
		if k == "InfiniteJumps" then return S.InfJump == true end
		if k == "EnableCharacterJump" then return S.CanJump == true end
		return nil
	end,
})

--================= XUYÊN TƯỜNG (nguyên văn main_doors: khối State.WallPass trong MainHandler) =================--
-- Anti Rush (hạ root) của main_doors không có trong menu này nên Drop luôn = 0.
-- Va chạm: main_doors dùng CollisionClone để va chạm thật, nên cũng tạo clone như HandleCharacter; tắt xuyên tường thì
-- xoá clone và trả va chạm gốc về như trước khi bật.
do
	local State, Globals, Functions = MX.md.State, MX.md.Globals, MX.md.Functions
	local LocalPlayer, Workspace = lp, workspace
	local Character, Humanoid, RootPart, Collision, CollisionPart, CollisionClone, CollisionPartClone
	local Floor
	local GameData = game:GetService("ReplicatedStorage"):FindFirstChild("GameData")
	MX.wp = { speed = 2.25 }
	Globals.WallPassLinger, Globals.WallPassPrev, Globals.WallPassY = false, false, nil
	Globals.AntiRush = { Drop = 0, OldHip = nil, Wants = false, Hold = 0 }
function Functions.IsCrouching()
    if not CollisionPart then return false end
    if Floor == "Fools" or Floor == "OldHotel" then return Character and Character:GetAttribute("Crouching") end
    return CollisionPart.CollisionGroup == "PlayerCrouching"
end
	Functions.GetNearestFigure = function() return nil end -- không có Figure Godmode trong menu này
	local conn, charConn, saved

	local function setupChar(NewChar)
		Character = NewChar
		Humanoid = NewChar:WaitForChild("Humanoid", 9e9)
		Globals.WallPassLinger = false
		Globals.WallPassPrev = false
		Globals.WallPassY = nil
		RootPart = NewChar:FindFirstChild("HumanoidRootPart")
		Collision = NewChar:WaitForChild("Collision", 9e9)
		CollisionPart = NewChar:FindFirstChild("CollisionPart") or NewChar:FindFirstChild("Collision")
		local cc0 = Collision:FindFirstChild("CollisionCrouch")
		saved = { col = Collision.CanCollide, cc = cc0 and cc0.CanCollide, root = RootPart and RootPart.CanCollide }
		if CollisionClone then CollisionClone:Destroy() end
		if CollisionPartClone then CollisionPartClone:Destroy() end
		CollisionClone = Collision:Clone(); CollisionClone.Parent = NewChar; CollisionClone.Name = "CollisionClone"; CollisionClone.Massless = true
		CollisionPartClone = CollisionPart:Clone(); CollisionPartClone.Parent = NewChar; CollisionPartClone.Name = "CollisionPartClone"; CollisionPartClone.CanCollide = false; CollisionPartClone.Massless = true
	end

	local function teardown()
		if conn then conn:Disconnect() conn = nil end
		if charConn then charConn:Disconnect() charConn = nil end
		if Globals.WallPassBody then pcall(function() Globals.WallPassBody:Destroy() end) Globals.WallPassBody = nil end
		if CollisionClone then pcall(function() CollisionClone:Destroy() end) CollisionClone = nil end
		if CollisionPartClone then pcall(function() CollisionPartClone:Destroy() end) CollisionPartClone = nil end
		if Collision and Collision.Parent and saved then
			Collision.CanCollide = saved.col
			local cc = Collision:FindFirstChild("CollisionCrouch")
			if cc and saved.cc ~= nil then cc.CanCollide = saved.cc end
			if RootPart and RootPart.Parent and saved.root ~= nil then RootPart.CanCollide = saved.root end
		end
		Globals.WallPassY, Globals.WallPassLinger, Globals.WallPassPrev = nil, false, false
	end

	function MX.setWallPass(on)
		if on and not conn then
			if lp.Character then task.spawn(setupChar, lp.Character) end
			charConn = lp.CharacterAdded:Connect(function(c) task.spawn(setupChar, c) end)
			conn = RunService.RenderStepped:Connect(function(dt)
				if not Character or not Humanoid or not RootPart or not Collision then return end
				Floor = GameData and GameData:FindFirstChild("Floor") and GameData.Floor.Value or Floor
				local AR = Globals.AntiRush
				local IsFools = Floor == "Fools" or Floor == "OldHotel"
				local Drop = AR.OldHip and (AR.OldHip - Humanoid.HipHeight) or 0

        if State.WallPass then
            Globals.WallPassLinger = false
        elseif Globals.WallPassPrev then
            Globals.WallPassLinger = true
        elseif Globals.WallPassLinger and Humanoid.MoveDirection.Magnitude > 0 then
            Globals.WallPassLinger = false
        end
        Globals.WallPassPrev = State.WallPass and true or false
        local NoCol = State.WallPass or Globals.WallPassLinger == true

        -- ===== Tắt va chạm các part của nhân vật (đi qua vật cản thấp khi cúi; va chạm thật do CollisionClone đảm nhiệm) =====

        if IsFools then
            local GodmodeSpoof = State.FigureGodmode and Functions.GetNearestFigure() ~= nil
            local SpoofOffset = (AR.Wants and 200) or (GodmodeSpoof and 200) or 0
            Globals.SpoofOffset = SpoofOffset
            Collision.Position = RootPart.Position + Vector3.new(0, SpoofOffset, 0)
            Collision.CanCollide = false
            if Floor == "Fools" and Collision:FindFirstChild("CollisionCrouch") then
                Collision.CollisionCrouch.CanCollide = false
                if CollisionClone and CollisionClone:FindFirstChild("CollisionCrouch") then CollisionClone.CollisionCrouch.CanCollide = false end
            end
            RootPart.CanCollide = not NoCol
        else
            Collision.CanCollide = false
            local CC = Collision:FindFirstChild("CollisionCrouch")
            if CC then CC.CanCollide = false end
            if CollisionClone and CollisionClone:FindFirstChild("CollisionCrouch") then
                local IsCrouch = Functions.IsCrouching()
                CollisionClone.CanCollide = not (NoCol or IsCrouch)
                CollisionClone.CollisionCrouch.CanCollide = not (NoCol or not IsCrouch)
            else
                RootPart.CanCollide = not NoCol
            end

            if Drop > 0.001 then
                local Rp = RootPart.Position
                Collision.Position = Rp + Vector3.new(0, 0.18 + Drop, 0)
                if CollisionPart then CollisionPart.Position = Rp + Vector3.new(0, 0.18 + Drop, 0) end
                if CC and CollisionClone and CollisionClone:FindFirstChild("CollisionCrouch") then
                    CC.Position = Rp + Vector3.new(0, -0.982 + Drop, 0)
                    CollisionClone.CollisionCrouch.Position = Rp + Vector3.new(0, -0.982 + Drop, 0)
                end
                if CollisionClone then
                    CollisionClone.Position = Rp + Vector3.new(0, 0.18 + Drop, 0)
                end
            end
        end

        if CollisionClone then
            CollisionClone.CollisionGroup = Collision.CollisionGroup
            local SrcCrouch = Collision:FindFirstChild("CollisionCrouch")
            local CloneCrouch = CollisionClone:FindFirstChild("CollisionCrouch")
            if SrcCrouch and CloneCrouch then CloneCrouch.CollisionGroup = SrcCrouch.CollisionGroup end
        end

        if State.WallPass then
            for _, Part in Character:GetChildren() do
                if Part:IsA("BasePart") and Part.CanCollide then Part.CanCollide = false end
            end
        end

        if not Globals.WallPassBody then
            Globals.WallPassBody = Instance.new("BodyVelocity")
            Globals.WallPassBody.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        end
        local WPCam = Workspace.CurrentCamera
        local WPActive = (State.WallPass or Globals.WallPassLinger == true) and not State.Freecam
        if WPActive and WPCam then
            if not Globals.WallPassY then
                Globals.WallPassY = RootPart.Position.Y
                Globals.WallPassPrevDrop = Drop
            end
            -- Anti Rush hạ root: kéo mốc độ cao theo để hai tính năng không tranh chấp
            Globals.WallPassY = Globals.WallPassY - (Drop - Globals.WallPassPrevDrop)
            Globals.WallPassPrevDrop = Drop
            local Dir = Vector3.zero
            if State.WallPass then
                local Look = WPCam.CFrame.LookVector
                local Flat = Vector3.new(Look.X, 0, Look.Z)
                if Flat.Magnitude > 0.01 then Dir = Flat.Unit * State.WallPassSpeed end
            end
            Globals.WallPassBody.MaxForce = State.WallPass and Vector3.new(9e9, 9e9, 9e9) or Vector3.new(0, 9e9, 0)
            Globals.WallPassBody.Velocity = Vector3.new(Dir.X, 0, Dir.Z)
            Globals.WallPassBody.Parent = RootPart
            local DY = Globals.WallPassY - RootPart.Position.Y
            if math.abs(DY) > 0.05 then RootPart.CFrame = RootPart.CFrame + Vector3.new(0, DY, 0) end
        else
            Globals.WallPassBody.Parent = nil
            Globals.WallPassY = nil
        end


				if not (State.WallPass or Globals.WallPassLinger == true) then teardown() end
			end)
		end
		if MX.wpPaint then MX.wpPaint() end
	end
end

--================= FLY (nguyên văn main_doors: Freecam / Globals.Fly) =================--
-- Bật thì camera bay tự do, nhân vật đứng yên. Điều khiển: PC WASD + Space/E (lên) + Ctrl/Q (xuống) + giữ chuột phải để xoay;
-- mobile: cần trái để di chuyển, vuốt nửa phải màn hình để xoay. Phần chặn di chuyển của nhân vật (PlayerModule) cũng chép từ main_doors.
do
	local State, Globals, Functions = MX.md.State, MX.md.Globals, MX.md.Functions
	local LocalPlayer, Workspace = lp, workspace
	local UserInputService = game:GetService("UserInputService")
	local ContextActionService = game:GetService("ContextActionService")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local Character, Humanoid, RootPart
	-- các hàm của main_doors mà khối Fly gọi tới
	Functions.GetMinecart = function()
		local cam = Workspace.CurrentCamera
		return cam and cam:FindFirstChild("MinecartRig") or nil
	end
	Functions.SetFreecamESPOff = function() end -- menu này không có "tắt ESP khi Freecam"
	local function RefreshWidget() if MX.flySync then MX.flySync() end end

	-- hook PlayerModule để chặn nhân vật di chuyển khi Fly (chép từ main_doors, bỏ phần lái xe mỏ vì menu đã có Tự lái Minecart riêng)
	MX.flyHook = function()
		if MX.flyHooked then return end
		local PS = LocalPlayer:WaitForChild("PlayerScripts", 10)
		local PM = PS and PS:WaitForChild("PlayerModule", 10)
		if not PM then return end
		local Ok, Controls = pcall(function() return require(PM):GetControls() end)
		if not Ok or not Controls then return end
		local Original = Controls.GetMoveVector
		local OriginalMove = Controls.moveFunction
		Globals.OriginalGetMoveVector = Original
		Globals.OriginalMoveFunction = OriginalMove
		Globals.Controls = Controls
		Controls.GetMoveVector = function(...)
			local Fly = Globals.Fly
			if Fly and Fly.Active then return Vector3.zero end
			return Original(...)
		end

    local Gate = function(Player, Vec, CamRel, ...)
        local Fly = Globals.Fly
        if Fly and Fly.Active and not Functions.GetMinecart() then
            return OriginalMove(Player, Vector3.zero, CamRel, ...)
        end
        return OriginalMove(Player, Vec, CamRel, ...)
    end

    Globals.MoveHooked = type(OriginalMove) == "function"
    Globals.SetMoveGate = function(On)
        if type(OriginalMove) ~= "function" then return end
        if On then
            if Controls.moveFunction ~= Gate then Controls.moveFunction = Gate end
        elseif Controls.moveFunction == Gate then
            Controls.moveFunction = OriginalMove
        end
    end
		MX.flyHooked = true
	end

do
    local Fly = {
        Active = false, Conns = {}, Touches = {},
        Yaw = 0, Pitch = 0, Pos = Vector3.zero, Pad = Vector3.zero,
        Char = nil, Hum = nil, Root = nil, Frozen = nil, Saved = nil,
        Pinned = false,
        RMB = false, MouseSet = false, PrevMouse = nil,
    }
    Globals.Fly = Fly
    local StepName = "DoorsFreecam"
    local MaxPitch = math.rad(89)

    local function Rotate(Dx, Dy, Sens)
        Sens = Sens * (State.FreecamSens or 1)
        Fly.Yaw = Fly.Yaw - Dx * Sens
        Fly.Pitch = math.clamp(Fly.Pitch - Dy * Sens, -MaxPitch, MaxPitch)
    end

    local function ReadMove(Cam)
        local V
        local Ctl = Globals.Controls
        if Ctl and Globals.OriginalGetMoveVector then
            local Ok, R = pcall(Globals.OriginalGetMoveVector, Ctl)
            if Ok and typeof(R) == "Vector3" then V = R end
        end
        local Typing = UserInputService:GetFocusedTextBox() ~= nil
        if not V then
            V = Vector3.zero
            if not Typing then
                local X = (UserInputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UserInputService:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
                local Z = (UserInputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (UserInputService:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
                V = Vector3.new(X, 0, Z)
            end
        end
        local Up = 0
        if not Typing then
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then Up += 1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then Up -= 1 end
        end
        return V, math.clamp(Up, -1, 1)
    end

    local function Step(Dt)
        if not Fly.Active then return end
        local Cam = Workspace.CurrentCamera
        local Char, Hum, Root = Fly.Char, Fly.Hum, Fly.Root
        if not Cam or not Char or Character ~= Char or not Char.Parent or not Hum.Parent or not Root.Parent or Hum.Health <= 0 then
            task.defer(Functions.SetFreecam, false, true)
            return
        end

        if Cam.CameraType ~= Enum.CameraType.Scriptable then Cam.CameraType = Enum.CameraType.Scriptable end

        if Hum.Jump and not Functions.GetMinecart() then Hum.Jump = false end
        local Local, Up = ReadMove(Cam)

        if Fly.Pad.Magnitude > 0.15 then
            Fly.Yaw = Fly.Yaw - Fly.Pad.X * Dt * 2.5 * (State.FreecamSens or 1)
            Fly.Pitch = math.clamp(Fly.Pitch + Fly.Pad.Y * Dt * 2.5 * (State.FreecamSens or 1), -MaxPitch, MaxPitch)
        end

        local Rot = CFrame.fromOrientation(Fly.Pitch, Fly.Yaw, 0)
        local World = Rot:VectorToWorldSpace(Vector3.new(Local.X, 0, Local.Z)) + Vector3.new(0, Up, 0)
        if World.Magnitude > 1 then World = World.Unit end
        Fly.Pos = Fly.Pos + World * (State.FreecamSpeed or 50) * Dt
        local CF = CFrame.new(Fly.Pos) * Rot
        Cam.CFrame = CF
        Cam.Focus = CF
    end

    local function Disable(Silent)
        if not Fly.Active then return end
        Fly.Active = false
        State.Freecam = false
        pcall(Functions.SetFreecamESPOff, false)
        pcall(function() RunService:UnbindFromRenderStep(StepName) end)
        for _, C in pairs(Fly.Conns) do pcall(function() C:Disconnect() end) end
        table.clear(Fly.Conns)
        table.clear(Fly.Touches)
        Fly.RMB = false
        Fly.Pad = Vector3.zero
        if Fly.MouseSet then
            Fly.MouseSet = false
            pcall(function() UserInputService.MouseBehavior = Fly.PrevMouse or Enum.MouseBehavior.Default end)
        end
        pcall(function() ContextActionService:UnbindAction("DoorsFreecamSink") end)
        if Globals.SetMoveGate then Globals.SetMoveGate(false) end

        local Saved = Fly.Saved or {}
        pcall(function() ProximityPromptService.Enabled = Saved.Prompts ~= false end)

        Fly.Pinned = false
        local Hum, Root = Fly.Hum, Fly.Root

        local Cam = Workspace.CurrentCamera
        if Cam then
            if Root and Root.Parent then Cam.CFrame = Root.CFrame * CFrame.new(0, 1.5, 0) end
            Cam.CameraType = Enum.CameraType.Custom
            if Hum and Hum.Parent then Cam.CameraSubject = Hum end
        end

        Fly.Char, Fly.Hum, Fly.Root, Fly.Frozen, Fly.Saved = nil, nil, nil, nil, nil
        pcall(RefreshWidget, "Freecam")
        if not Silent then  end
    end

    local function Enable()
        if Fly.Active then return true end
        local Cam = Workspace.CurrentCamera
        if not (Cam and Character and Humanoid and RootPart and Character.Parent and Humanoid.Health > 0) then return false end

        Fly.Active = true
        State.Freecam = true
        pcall(Functions.SetFreecamESPOff, true)
        Fly.Char, Fly.Hum, Fly.Root = Character, Humanoid, RootPart
        Fly.Saved = {
            Anchored = RootPart.Anchored,
            AutoRotate = Humanoid.AutoRotate,
            JumpPower = Humanoid.JumpPower,
            JumpHeight = Humanoid.JumpHeight,
            Prompts = ProximityPromptService.Enabled,
        }
        Fly.Frozen = RootPart.CFrame
        Fly.Pinned = false
        local Rx, Ry = Cam.CFrame:ToOrientation()
        Fly.Pitch = math.clamp(Rx, -MaxPitch, MaxPitch)
        Fly.Yaw = Ry
        Fly.Pos = Cam.CFrame.Position
        Fly.Pad = Vector3.zero
        Fly.RMB = false
        table.clear(Fly.Touches)

        Cam.CameraType = Enum.CameraType.Scriptable
        pcall(function() ProximityPromptService.Enabled = false end)

        if Globals.SetMoveGate then Globals.SetMoveGate(true) end
        if not Globals.MoveHooked then
            pcall(function()
                ContextActionService:BindActionAtPriority("DoorsFreecamSink", function()
                    return Enum.ContextActionResult.Sink
                end, false, Enum.ContextActionPriority.High.Value + 100,
                    Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
                    Enum.KeyCode.Space, Enum.KeyCode.Up, Enum.KeyCode.Down,
                    Enum.KeyCode.Left, Enum.KeyCode.Right)
            end)
        end

        Fly.Conns.Began = UserInputService.InputBegan:Connect(function(I, Gp)
            if Gp then return end
            if I.UserInputType == Enum.UserInputType.Touch then
                local CamNow = Workspace.CurrentCamera
                local View = CamNow and CamNow.ViewportSize or Vector2.new(800, 600)
                if I.Position.X >= View.X * 0.5 then
                    Fly.Touches[I] = true
                end
            elseif I.UserInputType == Enum.UserInputType.MouseButton2 then
                Fly.RMB = true
                if not Fly.MouseSet then
                    Fly.MouseSet = true
                    Fly.PrevMouse = UserInputService.MouseBehavior
                end
                UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
            end
        end)
        Fly.Conns.Ended = UserInputService.InputEnded:Connect(function(I)
            Fly.Touches[I] = nil
            if I.UserInputType == Enum.UserInputType.MouseButton2 and Fly.RMB then
                Fly.RMB = false
                if Fly.MouseSet then
                    Fly.MouseSet = false
                    UserInputService.MouseBehavior = Fly.PrevMouse or Enum.MouseBehavior.Default
                end
            end
        end)
        Fly.Conns.Changed = UserInputService.InputChanged:Connect(function(I)
            local T = I.UserInputType
            if T == Enum.UserInputType.Touch then
                if Fly.Touches[I] then Rotate(I.Delta.X, I.Delta.Y, 0.009) end
            elseif T == Enum.UserInputType.MouseMovement then
                if Fly.RMB or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
                    Rotate(I.Delta.X, I.Delta.Y, 0.006)
                end
            elseif T == Enum.UserInputType.Gamepad1 and I.KeyCode == Enum.KeyCode.Thumbstick2 then
                Fly.Pad = I.Position
            end
        end)
        Fly.Conns.Died = Humanoid.Died:Connect(function() Disable(true) end)
        Fly.Conns.Removing = LocalPlayer.CharacterRemoving:Connect(function() Disable(true) end)

        pcall(function() RunService:UnbindFromRenderStep(StepName) end)
        RunService:BindToRenderStep(StepName, Enum.RenderPriority.Last.Value, Step)
        return true
    end

    function Functions.SetFreecam(On, Silent)
        if On then
            if Fly.Active then return true end
            if Enable() then
                pcall(RefreshWidget, "Freecam")
                if not Silent then  end
                return true
            end
            return false
        end
        Disable(Silent)
        return false
    end
end


	-- công tắc của menu: cập nhật nhân vật hiện tại rồi bật/tắt Freecam
	MX.setFly = function(on)
		Character = LocalPlayer.Character
		Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
		RootPart = Character and Character:FindFirstChild("HumanoidRootPart")
		if on then
			MX.flyHook()
			Functions.SetFreecam(true)
		else
			Functions.SetFreecam(false)
		end
		MX.flySync()
	end
	-- đồng bộ công tắc menu với trạng thái thật (khi chết/đổi nhân vật thì Fly tự tắt)
	MX.flySync = function()
		local act = State.Freecam == true
		if (S.Fly == true) ~= act and MX.reg.Fly then task.defer(MX.reg.Fly, act) end
		if MX.flyPaint then MX.flyPaint() end
	end
end

--================= NHẢY VÔ HẠN + NÚT NHẢY (nguyên văn main_doors: JumpButton / CanJump) =================--
-- Nhảy vô hạn: bấm nút nhảy của Doors (MainUI.MobileButtons.JumpButton) là nhảy được liên tục, kể cả đang trên không (nút nhảy này có trên mobile).
-- Cho phép nhảy: bật thuộc tính CanJump của nhân vật (Doors mặc định khoá nhảy).
do
	local State = MX.md.State
	local LocalPlayer = lp
	local Character, Humanoid, OldJump, JumpButtonConnection, CanJumpConn
	local function applyChar(NewChar)
		Character = NewChar
		Humanoid = NewChar:WaitForChild("Humanoid", 9e9)
    if JumpButtonConnection then JumpButtonConnection:Disconnect() end
    if CanJumpConn then CanJumpConn:Disconnect() end
    if OldJump == nil then OldJump = NewChar:GetAttribute("CanJump") end
    Character:SetAttribute("CanJump", State.EnableCharacterJump and true or OldJump)

    task.spawn(function()
        local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 10); if not MainUI then return end
        local MainFrame = MainUI:FindFirstChild("MainFrame"); if not MainFrame then return end
        local MobileButtons = MainFrame:FindFirstChild("MobileButtons"); if not MobileButtons then return end
        local JumpButton = MobileButtons:FindFirstChild("JumpButton"); if not JumpButton then return end
        JumpButtonConnection = JumpButton.MouseButton1Down:Connect(function()
            if not State.InfiniteJumps or State.Freecam then return end
            if not Humanoid or Humanoid.Health <= 0 then return end
            Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end)
    end)

    CanJumpConn = NewChar:GetAttributeChangedSignal("CanJump"):Connect(function()
        if State.EnableCharacterJump and NewChar:GetAttribute("CanJump") ~= true then NewChar:SetAttribute("CanJump", true) end
    end)

	end
	MX.jumpEnsure = function()
		if MX.jumpOn then return end
		MX.jumpOn = true
		if lp.Character then task.spawn(applyChar, lp.Character) end
		lp.CharacterAdded:Connect(function(c) task.spawn(applyChar, c) end)
	end
	MX.setInfJump = function(on)
		if on then MX.jumpEnsure() end
	end
	MX.setCanJump = function(on)
		MX.jumpEnsure()
		task.defer(function()
			if Character and Character.Parent then Character:SetAttribute("CanJump", on and true or OldJump) end
			if MX.jumpPaint then MX.jumpPaint() end
		end)
	end
end

--================= TÙY CHỈNH: nút nổi No Fall + Lưu/Tải cài đặt =================--
do
	local HttpService = game:GetService("HttpService")
	local FILE = "tuan_doors_settings.json"
	local NF_OFF = Color3.fromRGB(10, 10, 16)

	-- nút nổi No Fall: kéo để di chuyển, bấm nhẹ để bật/tắt No Fall
	local nf = Instance.new("TextButton", gui)
	nf.Name = "NoFallBtn"
	nf.Size = UDim2.fromOffset(52, 52)
	nf.Position = UDim2.new(0, 10, 0.5, 40)
	nf.BackgroundColor3 = NF_OFF
	nf.AutoButtonColor = false
	nf.Text = "NO\nFALL"
	nf.TextColor3 = Color3.new(1, 1, 1)
	nf.Font = Enum.Font.GothamBold
	nf.TextSize = 12
	nf.ZIndex = 50
	nf.Visible = false
	Instance.new("UICorner", nf).CornerRadius = UDim.new(1, 0)
	local nfStroke = Instance.new("UIStroke", nf)
	nfStroke.Thickness = 2
	local function paint()
		nf.BackgroundColor3 = S.NoFall and BTN_ON or NF_OFF
		nfStroke.Color = S.NoFall and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(170, 90, 255)
	end
	paint()
	MX.nfSet = function(v)
		S.NoFall = v and true or false
		paint()
		MX.setNoFall(S.NoFall)
	end
	MX.reg.NoFall = function(v) MX.nfSet(v) end

	local dragging, moved, startPos, startInput
	nf.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, nf.Position, i.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				nf.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then MX.nfSet(not S.NoFall) end
		end
	end)

	-- Nút nổi Xuyên tường (giống nút nổi No Fall: bấm để bật/tắt, giữ kéo để dời)
	local wpb = Instance.new("TextButton", gui)
	wpb.Name = "WallPassBtn"
	wpb.Size = UDim2.fromOffset(52, 52)
	wpb.Position = UDim2.new(0, 10, 0.5, 100)
	wpb.BackgroundColor3 = NF_OFF
	wpb.AutoButtonColor = false
	wpb.Text = "XUYÊN\nTƯỜNG"
	wpb.TextColor3 = Color3.new(1, 1, 1)
	wpb.Font = Enum.Font.GothamBold
	wpb.TextSize = 10
	wpb.ZIndex = 50
	wpb.Visible = false
	Instance.new("UICorner", wpb).CornerRadius = UDim.new(1, 0)
	local wpStroke = Instance.new("UIStroke", wpb)
	wpStroke.Thickness = 2
	MX.wpPaint = function()
		wpb.BackgroundColor3 = S.WallPass and BTN_ON or NF_OFF
		wpStroke.Color = S.WallPass and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(170, 90, 255)
	end
	MX.wpPaint()
	do
		local dragging, moved, startPos, startInput
		wpb.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging, moved, startPos, startInput = true, false, wpb.Position, i.Position
			end
		end)
		UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				local d = i.Position - startInput
				if d.Magnitude > 6 then moved = true end
				if moved then
					wpb.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
				end
			end
		end)
		UIS.InputEnded:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				if not moved then MX.reg.WallPass(not S.WallPass) end -- đổi cả nút trong menu lẫn trạng thái
			end
		end)
	end

	-- Lưu / Tải cài đặt (file JSON trong thư mục workspace của executor)
	local function snapshot()
		local data = { toggles = {}, sliders = {} }
		for key in pairs(MX.reg) do data.toggles[key] = S[key] == true end
		for label, s in pairs(MX.sliders) do
			local ok, v = pcall(s.get)
			if ok then data.sliders[label] = v end
		end
		local p = nf.Position
		data.nf = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
		return data
	end
	MX.saveSettings = function()
		if not writefile then setDebug("Executor không hỗ trợ writefile: không lưu được cài đặt") return end
		local ok, err = pcall(function() writefile(FILE, HttpService:JSONEncode(snapshot())) end)
		setDebug(ok and "Đã lưu cài đặt (" .. FILE .. ")" or ("Lưu cài đặt lỗi: " .. tostring(err)))
	end
	MX.loadSettings = function(onlyIfAuto)
		if not (isfile and readfile and isfile(FILE)) then
			if not onlyIfAuto then setDebug("Chưa có file cài đặt, hãy bấm Lưu cài đặt trước") end
			return
		end
		local ok, data = pcall(function() return HttpService:JSONDecode(readfile(FILE)) end)
		if not ok or type(data) ~= "table" then
			if not onlyIfAuto then setDebug("File cài đặt bị lỗi") end
			return
		end
		local tg = type(data.toggles) == "table" and data.toggles or {}
		if onlyIfAuto and tg.AutoLoadSet ~= true then return end
		for label, v in pairs(type(data.sliders) == "table" and data.sliders or {}) do
			local s = MX.sliders[label]
			if s and tonumber(v) then pcall(s.set, tonumber(v)) end
		end
		if type(data.nf) == "table" and #data.nf == 4 then
			nf.Position = UDim2.new(data.nf[1], data.nf[2], data.nf[3], data.nf[4])
		end
		local n = 0
		for key, v in pairs(tg) do
			local f = MX.reg[key]
			if f and (S[key] == true) ~= (v == true) then
				n += 1
				task.spawn(pcall, f, v == true)
			end
		end
		setDebug("Đã tải cài đặt (" .. n .. " chức năng được bật/tắt)")
	end

	local function addButton(name, cb)
		order += 1
		local b = Instance.new("TextButton", list)
		b.LayoutOrder = order
		b.BackgroundColor3 = BTN_OFF
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.Gotham
		b.TextSize = 12
		b.TextWrapped = true
		b.Text = name
		b.AutoButtonColor = true
		Instance.new("UICorner", b)
		b.MouseButton1Click:Connect(cb)
	end

	list = MX.pageSet
	addToggle("Nút nổi No Fall", "NFBtn", function(on) nf.Visible = on end)
	addToggle("Xuyên tường", "WallPass", MX.setWallPass)
	MX.addSlider("Tốc độ xuyên", function() return MX.wp.speed end, function(v) MX.wp.speed = math.floor(v * 100 + 0.5) / 100 end, 1, 2.8, 0.05)
	addToggle("Nút nổi Xuyên tường", "WPBtn", function(on) wpb.Visible = on end)

	-- ===== Fly (Freecam) + Nhảy vô hạn / Nút nhảy (port từ main_doors) =====
	local function makeFloat(name, txt, yOff, isOn, tap)
		local b = Instance.new("TextButton", gui)
		b.Name = name
		b.Size = UDim2.fromOffset(52, 52)
		b.Position = UDim2.new(0, 10, 0.5, yOff)
		b.BackgroundColor3 = NF_OFF
		b.AutoButtonColor = false
		b.Text = txt
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.ZIndex = 50
		b.Visible = false
		Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
		local st = Instance.new("UIStroke", b)
		st.Thickness = 2
		local function paint()
			b.BackgroundColor3 = isOn() and BTN_ON or NF_OFF
			st.Color = isOn() and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(170, 90, 255)
		end
		paint()
		local dragging, moved, startPos, startInput
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging, moved, startPos, startInput = true, false, b.Position, i.Position
			end
		end)
		UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				local d = i.Position - startInput
				if d.Magnitude > 6 then moved = true end
				if moved then
					b.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
				end
			end
		end)
		UIS.InputEnded:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				if not moved then tap() end
			end
		end)
		return b, paint
	end
	local flyb, jumpb
	flyb, MX.flyPaint = makeFloat("FlyBtn", "FLY", 160, function() return S.Fly end, function() MX.reg.Fly(not S.Fly) end)
	jumpb, MX.jumpPaint = makeFloat("JumpBtn", "NHẢY", 220, function() return S.CanJump end, function() MX.reg.CanJump(not S.CanJump) end)

	addToggle("Fly (Freecam)", "Fly", MX.setFly)
	MX.addSlider("Tốc độ bay", function() return MX.md.State.FreecamSpeed end, function(v) MX.md.State.FreecamSpeed = v end, 5, 300, 5)
	MX.addSlider("Độ nhạy xoay", function() return MX.md.State.FreecamSens end, function(v) MX.md.State.FreecamSens = v end, 0.2, 5, 0.1)
	addToggle("Nút nổi Fly", "FlyBtn", function(on) flyb.Visible = on end)
	addToggle("Nhảy vô hạn", "InfJump", MX.setInfJump)
	addToggle("Cho phép nhảy (Nút nhảy)", "CanJump", MX.setCanJump)
	addToggle("Nút nổi Nhảy", "JumpBtn", function(on) jumpb.Visible = on end)
	addButton("Lưu cài đặt", MX.saveSettings)
	addButton("Tải cài đặt", function() MX.loadSettings(false) end)
	addToggle("Tự tải cài đặt khi mở", "AutoLoadSet", function() end)

	-- tự tải nếu lần trước đã bật "Tự tải cài đặt khi mở" rồi lưu
	task.delay(1, function() MX.loadSettings(true) end)
end
