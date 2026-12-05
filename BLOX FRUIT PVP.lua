--[[
    TUAN PRESET - Menu Roblox (Blox Fruits PvP)
    Tab: AIMBOT | ESP | DI CHUYỂN
    Mở/đóng menu: RightShift hoặc bấm nút tròn "TP". Aimbot bật/tắt: F8.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local localPlr = Players.LocalPlayer
local genv = type(getgenv) == "function" and getgenv() or _G

if genv.__TUAN_PRESET_CLOSE then
    pcall(genv.__TUAN_PRESET_CLOSE)
end

local THEME = {
    Bg = Color3.fromRGB(8, 6, 20),
    Card = Color3.fromRGB(18, 13, 40),
    CardHi = Color3.fromRGB(30, 22, 64),
    Purple = Color3.fromRGB(168, 70, 255),
    Blue = Color3.fromRGB(80, 110, 255),
    Cyan = Color3.fromRGB(0, 229, 255),
    Text = Color3.fromRGB(240, 236, 255),
    Sub = Color3.fromRGB(150, 140, 190),
    Off = Color3.fromRGB(45, 38, 80),
}

local function safe(fn, ...)
    if type(fn) ~= "function" then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        warn("[TuanPreset] " .. tostring(err))
    end
end

----------------------------------------------------------------------
-- CORE (tương thích với Aimbot.lua)
----------------------------------------------------------------------
local Core = { State = { Disposed = false }, Modules = {} }
local connections, cleanups, tracked = {}, {}, {}
local pendingWrites, writeScheduled = {}, false

function Core.Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

function Core.OnCleanup(fn)
    table.insert(cleanups, fn)
end

function Core.TrackInstance(inst)
    table.insert(tracked, inst)
end

function Core.SetModuleStatus(name, ok, text)
    Core.Modules[name] = { Ok = ok, Text = text }
end

function Core.SafeReadJson(path, default)
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false, default
    end
    local ok, res = pcall(function()
        if not isfile(path) then
            return nil
        end
        return HttpService:JSONDecode(readfile(path))
    end)
    if ok and res ~= nil then
        return true, res
    end
    return false, default
end

local function flushWrites()
    writeScheduled = false
    if type(writefile) ~= "function" then
        pendingWrites = {}
        return
    end
    if type(makefolder) == "function" and type(isfolder) == "function" then
        pcall(function()
            if not isfolder("ZenHub") then
                makefolder("ZenHub")
            end
        end)
    end
    for path, data in pairs(pendingWrites) do
        pcall(function()
            writefile(path, HttpService:JSONEncode(data))
        end)
    end
    pendingWrites = {}
end

-- Ghi file có trễ (tránh spam khi kéo thanh trượt)
function Core.SafeWriteJson(path, data)
    pendingWrites[path] = data
    if not writeScheduled then
        writeScheduled = true
        task.delay(0.5, flushWrites)
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "TuanPresetMenu"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.IgnoreGuiInset = true
if type(gethui) == "function" then
    pcall(function() gui.Parent = gethui() end)
end
if not gui.Parent then
    pcall(function() gui.Parent = game:GetService("CoreGui") end)
end
if not gui.Parent then
    gui.Parent = localPlr:WaitForChild("PlayerGui")
end

function Core.Dispose()
    if Core.State.Disposed then
        return
    end
    Core.State.Disposed = true
    flushWrites()
    for _, fn in ipairs(cleanups) do
        pcall(fn)
    end
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    for _, i in ipairs(tracked) do
        pcall(function() i:Destroy() end)
    end
    pcall(function() gui:Destroy() end)
    genv.__TUAN_PRESET_CLOSE = nil
end
genv.__TUAN_PRESET_CLOSE = Core.Dispose

----------------------------------------------------------------------
-- UI HELPERS
----------------------------------------------------------------------
local function make(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        inst[k] = v
    end
    inst.Parent = parent
    return inst
end

local function addCorner(p, r)
    return make("UICorner", { CornerRadius = UDim.new(0, r) }, p)
end

local function addStroke(p, color, th, tr)
    return make("UIStroke", {
        Color = color, Thickness = th or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, p)
end

local function addPad(p, l, t, r, b)
    return make("UIPadding", {
        PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
        PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t),
    }, p)
end

local function addList(p, gap)
    return make("UIListLayout", {
        Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder,
    }, p)
end

local function gradient(p, c1, c2, rot)
    return make("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rot or 0 }, p)
end

local function label(parent, text, size, color, font, align)
    return make("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = text,
        TextSize = size,
        TextColor3 = color,
        Font = font or Enum.Font.Gotham,
        TextXAlignment = align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
    }, parent)
end

local function isPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function makeDraggable(handle, target)
    local dragging, dragStart, startPos = false, nil, nil
    local state = { Moved = false }
    handle.InputBegan:Connect(function(input)
        if isPointer(input) then
            dragging = true
            state.Moved = false
            dragStart = input.Position
            startPos = target.Position
        end
    end)
    Core.Connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            local d = input.Position - dragStart
            if d.Magnitude > 5 then
                state.Moved = true
            end
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    Core.Connect(UserInputService.InputEnded, function(input)
        if isPointer(input) then
            dragging = false
        end
    end)
    return state
end

----------------------------------------------------------------------
-- CỬA SỔ CHÍNH
----------------------------------------------------------------------
local main = make("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    Size = UDim2.new(0.92, 0, 0.8, 0),
    BackgroundColor3 = THEME.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, gui)
make("UISizeConstraint", { MinSize = Vector2.new(280, 0), MaxSize = Vector2.new(440, 520) }, main)
addCorner(main, 14)
gradient(main, Color3.fromRGB(16, 9, 38), Color3.fromRGB(5, 5, 14), 90)
local mainStroke = addStroke(main, Color3.new(1, 1, 1), 2, 0.1)
gradient(mainStroke, THEME.Purple, THEME.Cyan, 45)

local header = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48) }, main)
local title = make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 14, 0, 6),
    Size = UDim2.new(1, -110, 0, 26),
    Text = "TUAN MOD GAME",
    Font = Enum.Font.GothamBlack,
    TextSize = 22,
    TextColor3 = Color3.new(1, 1, 1),
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.5, THEME.Purple),
        ColorSequenceKeypoint.new(1, THEME.Cyan),
    }),
}, title)
make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 15, 0, 30),
    Size = UDim2.new(1, -110, 0, 14),
    Text = "TUAN MOD GAME",
    Font = Enum.Font.GothamMedium,
    TextSize = 10,
    TextColor3 = THEME.Cyan,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local function headerButton(text, xOff)
    local b = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, xOff, 0.5, 0),
        Size = UDim2.new(0, 30, 0, 30),
        BackgroundColor3 = THEME.CardHi,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        TextColor3 = THEME.Text,
        AutoButtonColor = true,
    }, header)
    addCorner(b, 8)
    return b
end
local closeBtn = headerButton("✕", -10)
local miniBtn = headerButton("–", -46)
makeDraggable(header, main)

local tabBar = make("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 10, 0, 52),
    Size = UDim2.new(1, -20, 0, 32),
}, main)
local content = make("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 10, 0, 92),
    Size = UDim2.new(1, -20, 1, -100),
}, main)

local tabs = {}
local TAB_COUNT = 3

local function selectTab(idx)
    for i, t in ipairs(tabs) do
        local active = (i == idx)
        t.Scroll.Visible = active
        t.Button.BackgroundColor3 = active and Color3.new(1, 1, 1) or THEME.Card
        t.Gradient.Enabled = active
        t.Button.TextColor3 = active and Color3.new(1, 1, 1) or THEME.Sub
    end
end

local function createTab(name)
    local idx = #tabs + 1
    local scroll = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Purple,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = false,
    }, content)
    addList(scroll, 8)
    addPad(scroll, 0, 2, 8, 12)

    local btn = make("TextButton", {
        Position = UDim2.new((idx - 1) / TAB_COUNT, 0, 0, 0),
        Size = UDim2.new(1 / TAB_COUNT, -4, 1, 0),
        BackgroundColor3 = THEME.Card,
        Text = name,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.Sub,
        AutoButtonColor = false,
    }, tabBar)
    addCorner(btn, 8)
    local g = gradient(btn, THEME.Purple, THEME.Blue, 0)
    g.Enabled = false
    btn.Activated:Connect(function() selectTab(idx) end)

    local tab = { Scroll = scroll, Order = 0, Button = btn, Gradient = g }
    tabs[idx] = tab
    return tab
end

-- Nút thu nhỏ / đóng / nút nổi
local minimized, savedSize = false, nil
miniBtn.Activated:Connect(function()
    minimized = not minimized
    tabBar.Visible = not minimized
    content.Visible = not minimized
    if minimized then
        savedSize = main.Size
        main.Size = UDim2.new(savedSize.X.Scale, savedSize.X.Offset, 0, 52)
    else
        main.Size = savedSize or UDim2.new(0.92, 0, 0.8, 0)
    end
end)
closeBtn.Activated:Connect(function() Core.Dispose() end)

local floatBtn = make("TextButton", {
    Name = "Toggle",
    Position = UDim2.new(0, 14, 0.5, -22),
    Size = UDim2.new(0, 44, 0, 44),
    BackgroundColor3 = Color3.new(1, 1, 1),
    Text = "TP",
    Font = Enum.Font.GothamBlack,
    TextSize = 16,
    TextColor3 = Color3.new(1, 1, 1),
    AutoButtonColor = false,
}, gui)
addCorner(floatBtn, 22)
gradient(floatBtn, THEME.Purple, THEME.Cyan, 45)
addStroke(floatBtn, Color3.new(1, 1, 1), 1.5, 0.4)
local floatState = makeDraggable(floatBtn, floatBtn)
floatBtn.Activated:Connect(function()
    if not floatState.Moved then
        main.Visible = not main.Visible
    end
end)
Core.Connect(UserInputService.InputBegan, function(input)
    if input.KeyCode == Enum.KeyCode.RightShift and not UserInputService:GetFocusedTextBox() then
        main.Visible = not main.Visible
    end
end)

----------------------------------------------------------------------
-- COMPONENTS (Toggle / Slider / Dropdown / Paragraph)
----------------------------------------------------------------------
local Components = {}

local function newCard(tab, withList)
    tab.Order = tab.Order + 1
    local card = make("Frame", {
        BackgroundColor3 = THEME.Card,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = tab.Order,
    }, tab.Scroll)
    addCorner(card, 10)
    addStroke(card, THEME.Purple, 1, 0.65)
    addPad(card, 12, 10)
    if withList then
        addList(card, 6)
    end
    return card
end

function Components.Section(tab, text)
    tab.Order = tab.Order + 1
    local l = make("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 20),
        Text = text,
        Font = Enum.Font.GothamBlack,
        TextSize = 12,
        TextColor3 = THEME.Purple,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = tab.Order,
    }, tab.Scroll)
    return l
end

function Components.Paragraph(tab, core, titleText, text)
    local card = newCard(tab, true)
    local t = label(card, titleText, 14, THEME.Cyan, Enum.Font.GothamBold)
    local b = label(card, text, 12, THEME.Sub)
    return { Title = t, Body = b }
end

function Components.UpdateParagraph(p, core, titleText, text)
    p.Title.Text = titleText
    p.Body.Text = text
end

function Components.Toggle(tab, core, titleText, desc, default, callback)
    local card = newCard(tab, false)
    local holder = make("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -56, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
    }, card)
    addList(holder, 2)
    label(holder, titleText, 14, THEME.Text, Enum.Font.GothamBold)
    if desc and desc ~= "" then
        label(holder, desc, 11, THEME.Sub)
    end

    local sw = make("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 44, 0, 24),
        BackgroundColor3 = THEME.Off,
    }, card)
    addCorner(sw, 12)
    local grad = gradient(sw, THEME.Purple, THEME.Cyan, 0)
    local knob = make("Frame", {
        Size = UDim2.new(0, 18, 0, 18),
        Position = UDim2.new(0, 3, 0.5, -9),
        BackgroundColor3 = Color3.new(1, 1, 1),
    }, sw)
    addCorner(knob, 9)

    local state = default and true or false
    local obj = {}
    local function render(animate)
        sw.BackgroundColor3 = state and Color3.new(1, 1, 1) or THEME.Off
        grad.Enabled = state
        local pos = state and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
        if animate then
            TweenService:Create(knob, TweenInfo.new(0.15), { Position = pos }):Play()
        else
            knob.Position = pos
        end
    end
    function obj:Set(v)
        state = v and true or false
        render(true)
    end
    function obj:Get()
        return state
    end

    local btn = make("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = "", ZIndex = 5,
    }, card)
    btn.Activated:Connect(function()
        state = not state
        render(true)
        safe(callback, state)
    end)
    render(false)
    return obj
end

function Components.Slider(tab, core, titleText, desc, min, max, default, step, callback)
    local card = newCard(tab, true)
    local head = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18) }, card)
    make("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -70, 1, 0), Text = titleText,
        TextSize = 14, Font = Enum.Font.GothamBold, TextColor3 = THEME.Text,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, head)
    local val = make("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 66, 1, 0), Text = "",
        TextSize = 14, Font = Enum.Font.GothamBold, TextColor3 = THEME.Cyan,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, head)
    if desc and desc ~= "" then
        label(card, desc, 11, THEME.Sub)
    end

    local bar = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24) }, card)
    local track = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = THEME.Off,
    }, bar)
    addCorner(track, 3)
    local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1) }, track)
    addCorner(fill, 3)
    gradient(fill, THEME.Purple, THEME.Cyan, 0)
    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 16, 0, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2,
    }, track)
    addCorner(knob, 8)
    addStroke(knob, THEME.Cyan, 2)

    step = step or 1
    local current = nil
    local function fmt(v)
        if step >= 1 then
            return string.format("%d", math.floor(v + 0.5))
        end
        return string.format("%.1f", v)
    end
    local function setValue(v, fire)
        v = math.clamp(v, min, max)
        local changed = (v ~= current)
        current = v
        local t = (v - min) / (max - min)
        fill.Size = UDim2.new(t, 0, 1, 0)
        knob.Position = UDim2.new(t, 0, 0.5, 0)
        val.Text = fmt(v)
        if fire and changed then
            safe(callback, v)
        end
    end
    local function fromX(x)
        local t = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local raw = min + (max - min) * t
        local v = min + math.floor((raw - min) / step + 0.5) * step
        setValue(math.floor(v * 1000 + 0.5) / 1000, true)
    end

    local dragging = false
    bar.InputBegan:Connect(function(input)
        if isPointer(input) then
            dragging = true
            tab.Scroll.ScrollingEnabled = false
            fromX(input.Position.X)
        end
    end)
    Core.Connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            fromX(input.Position.X)
        end
    end)
    Core.Connect(UserInputService.InputEnded, function(input)
        if dragging and isPointer(input) then
            dragging = false
            tab.Scroll.ScrollingEnabled = true
        end
    end)

    setValue(tonumber(default) or min, false)
    return { Set = function(_, v) setValue(v, false) end }
end

function Components.Dropdown(tab, core, titleText, desc, options, default, callback)
    local card = newCard(tab, true)
    local head = make("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Text = "", AutoButtonColor = false,
    }, card)
    make("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -160, 1, 0), Text = titleText,
        TextSize = 14, Font = Enum.Font.GothamBold, TextColor3 = THEME.Text,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, head)
    local cur = make("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 156, 1, 0), Text = "",
        TextSize = 12, Font = Enum.Font.GothamBold, TextColor3 = THEME.Cyan,
        TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
    }, head)
    if desc and desc ~= "" then
        label(card, desc, 11, THEME.Sub)
    end
    local list = make("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Visible = false,
    }, card)
    addList(list, 4)

    local selected = default
    local buttons = {}
    local function render()
        cur.Text = tostring(selected) .. (list.Visible and "  ▲" or "  ▼")
        for opt, b in pairs(buttons) do
            b.BackgroundColor3 = (opt == selected) and THEME.Purple or THEME.CardHi
        end
    end
    for _, opt in ipairs(options) do
        local b = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = THEME.CardHi, Text = opt,
            Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.Text, AutoButtonColor = true,
        }, list)
        addCorner(b, 6)
        buttons[opt] = b
        b.Activated:Connect(function()
            selected = opt
            list.Visible = false
            render()
            safe(callback, opt)
        end)
    end
    head.Activated:Connect(function()
        list.Visible = not list.Visible
        render()
    end)
    render()
    return { Set = function(_, v) selected = v render() end }
end

----------------------------------------------------------------------
-- MODULE AIMBOT (nguyên bản từ Aimbot.lua)
----------------------------------------------------------------------
local AimbotModule = (function()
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

end)()

----------------------------------------------------------------------
-- CẤU HÌNH ESP / DI CHUYỂN
----------------------------------------------------------------------
local TCFG_PATH = "ZenHub/tuan_menu_cfg.json"
local tcfg = {
    ESPBox = true,
    ESPLine = true,
    ESPIgnoreTeam = true,
    SpeedOn = false,
    Speed = 100,
    JumpOn = false,
    JumpPower = 60,
}
do
    local okL, saved = Core.SafeReadJson(TCFG_PATH, nil)
    if okL and type(saved) == "table" then
        for k, v in pairs(saved) do
            if tcfg[k] ~= nil and type(v) == type(tcfg[k]) then
                tcfg[k] = v
            end
        end
    end
    tcfg.Speed = math.clamp(tcfg.Speed, 16, 300)
    tcfg.JumpPower = math.clamp(tcfg.JumpPower, 20, 300)
end
local function saveT()
    Core.SafeWriteJson(TCFG_PATH, tcfg)
end

local function isTeammate(a, b)
    if not a or not b then
        return false
    end
    local okAlly, isAlly = pcall(function()
        return a:HasTag("Ally" .. b.Name) and b:HasTag("Ally" .. a.Name)
    end)
    if okAlly and isAlly then
        return true
    end
    local t1 = a.Team and a.Team.Name or nil
    local t2 = b.Team and b.Team.Name or nil
    if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
        return (t1 == "Marines" and t2 == "Marines")
    end
    if a.Neutral or b.Neutral then
        return false
    end
    return a.Team ~= nil and b.Team ~= nil and a.Team == b.Team
end

----------------------------------------------------------------------
-- TẠO TAB
----------------------------------------------------------------------
local tabAim = createTab("AIMBOT")
local tabEsp = createTab("ESP")
local tabMove = createTab("DI CHUYỂN")

-- AIMBOT (module gốc của bạn)
local okA, errA = pcall(AimbotModule.Build, tabAim, { Core = Core, Components = Components })
if not okA then
    Components.Paragraph(tabAim, Core, "LỖI TẢI AIMBOT", tostring(errA))
end

-- ESP -----------------------------------------------------------------
local hasDrawing = type(Drawing) == "table" and type(Drawing.new) == "function"
local espObjs = {}

local function newDrawing(class, props)
    local ok, d = pcall(Drawing.new, class)
    if ok and d then
        for k, v in pairs(props) do
            pcall(function() d[k] = v end)
        end
        return d
    end
    return nil
end

local function killObj(d)
    if typeof(d) == "Instance" then
        pcall(function() d:Destroy() end)
    else
        pcall(function() d:Remove() end)
    end
end

local function getEsp(plr)
    local o = espObjs[plr]
    if o then
        return o
    end
    o = {}
    if hasDrawing then
        o.Box = newDrawing("Square", { Thickness = 1.5, Filled = false, Color = THEME.Cyan, Transparency = 1, Visible = false })
        o.Line = newDrawing("Line", { Thickness = 1.5, Color = THEME.Purple, Transparency = 1, Visible = false })
    end
    espObjs[plr] = o
    return o
end

local function removeEsp(plr)
    local o = espObjs[plr]
    if o then
        for _, d in pairs(o) do
            killObj(d)
        end
        espObjs[plr] = nil
    end
end

local function hideEsp(o)
    if o.Box then o.Box.Visible = false end
    if o.Line then o.Line.Visible = false end
    if o.Hl then o.Hl.Enabled = false end
end

Components.Section(tabEsp, "ESP NGƯỜI CHƠI")
Components.Toggle(tabEsp, Core, "ESP Box", "Vẽ khung hộp quanh người chơi khác", tcfg.ESPBox, function(v)
    tcfg.ESPBox = v
    saveT()
end)
Components.Toggle(tabEsp, Core, "ESP Line", "Vẽ đường kẻ từ đáy màn hình tới chân người chơi", tcfg.ESPLine, function(v)
    tcfg.ESPLine = v
    saveT()
end)
Components.Toggle(tabEsp, Core, "Bỏ qua đồng đội / Đồng minh", "Không vẽ ESP cho đồng đội", tcfg.ESPIgnoreTeam, function(v)
    tcfg.ESPIgnoreTeam = v
    saveT()
end)
if not hasDrawing then
    Components.Paragraph(tabEsp, Core, "LƯU Ý", "Executor này không hỗ trợ Drawing: ESP Box dùng viền Highlight thay thế, ESP Line sẽ không hiển thị.")
end

Core.Connect(Players.PlayerRemoving, removeEsp)

Core.Connect(RunService.RenderStepped, function()
    local cam = Workspace.CurrentCamera
    if not cam then
        return
    end
    local vs = cam.ViewportSize
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= localPlr then
            local o = getEsp(plr)
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local show = hum and root and hum.Health > 0
                and not (tcfg.ESPIgnoreTeam and isTeammate(localPlr, plr))

            if not show then
                hideEsp(o)
            else
                local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                if hasDrawing then
                    if onScreen and vp.Z > 0 then
                        local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 2.9, 0))
                        local bottom = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
                        local h = math.abs(bottom.Y - top.Y)
                        local w = h * 0.6
                        if o.Box then
                            o.Box.Size = Vector2.new(w, h)
                            o.Box.Position = Vector2.new(vp.X - w / 2, top.Y)
                            o.Box.Visible = tcfg.ESPBox
                        end
                        if o.Line then
                            o.Line.From = Vector2.new(vs.X / 2, vs.Y)
                            o.Line.To = Vector2.new(vp.X, bottom.Y)
                            o.Line.Visible = tcfg.ESPLine
                        end
                    else
                        hideEsp(o)
                    end
                else
                    -- Fallback không có Drawing: Highlight
                    if tcfg.ESPBox then
                        if not o.Hl or o.Hl.Parent ~= char then
                            if o.Hl then killObj(o.Hl) end
                            local ok, hl = pcall(function()
                                local h = Instance.new("Highlight")
                                h.Name = "TP_ESP"
                                h.FillTransparency = 1
                                h.OutlineColor = THEME.Cyan
                                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                                h.Parent = char
                                return h
                            end)
                            o.Hl = ok and hl or nil
                        end
                        if o.Hl then o.Hl.Enabled = true end
                    elseif o.Hl then
                        o.Hl.Enabled = false
                    end
                end
            end
        end
    end
end)

Core.OnCleanup(function()
    for plr in pairs(espObjs) do
        removeEsp(plr)
    end
end)

-- DI CHUYỂN -----------------------------------------------------------
local origSpeed = nil

local function getChar()
    local char = localPlr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    return char, hum, root
end

Components.Section(tabMove, "TỐC ĐỘ CHẠY")
Components.Toggle(tabMove, Core, "Chạy nhanh", "Bật tăng tốc độ chạy theo thanh kéo bên dưới", tcfg.SpeedOn, function(v)
    tcfg.SpeedOn = v
    local _, hum = getChar()
    if v then
        origSpeed = origSpeed or (hum and hum.WalkSpeed) or 16
    elseif hum then
        hum.WalkSpeed = origSpeed or 16
        origSpeed = nil
    end
    saveT()
end)
Components.Slider(tabMove, Core, "Tốc độ chạy", "Tối đa 300", 16, 300, tcfg.Speed, 1, function(v)
    tcfg.Speed = v
    saveT()
end)

Components.Section(tabMove, "NHẢY CAO VÔ HẠN")
Components.Toggle(tabMove, Core, "Nhảy vô hạn", "Bấm nhảy liên tục trên không để bật cao lên mãi", tcfg.JumpOn, function(v)
    tcfg.JumpOn = v
    saveT()
end)
Components.Slider(tabMove, Core, "Lực nhảy", "Càng cao thì mỗi lần nhảy càng vút cao", 20, 300, tcfg.JumpPower, 5, function(v)
    tcfg.JumpPower = v
    saveT()
end)

Core.Connect(RunService.Heartbeat, function()
    if tcfg.SpeedOn then
        local _, hum = getChar()
        if hum and hum.Health > 0 then
            if not origSpeed and hum.WalkSpeed ~= tcfg.Speed then
                origSpeed = hum.WalkSpeed
            end
            if hum.WalkSpeed ~= tcfg.Speed then
                hum.WalkSpeed = tcfg.Speed
            end
        end
    end
end)

Core.Connect(UserInputService.JumpRequest, function()
    if not tcfg.JumpOn then
        return
    end
    local _, hum, root = getChar()
    if hum and root and hum.Health > 0 then
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        local v = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(v.X, tcfg.JumpPower, v.Z)
    end
end)

Core.Connect(localPlr.CharacterAdded, function()
    origSpeed = nil
end)

Core.OnCleanup(function()
    local _, hum = getChar()
    if hum and tcfg.SpeedOn then
        pcall(function() hum.WalkSpeed = origSpeed or 16 end)
    end
end)

selectTab(1)
