--[[
    Marci-PvP  |  BAN DA GIAI MA  (clean build)
    Goc: "Protected Luau Build - Per-Module Lazy Decoder"
         (base64 bang chu cai tu chinh + XOR chain 32 byte + lazy load tung module)
    Ban nay da bo lop ma hoa: 13 module nhung thang vao file, khong con giai ma runtime.
    Dung: paste ca file vao executor -> Execute   (Blox Fruits PvP hub)
]]

local SOURCES = {}
SOURCES["Core"] = [===[
--[[
    ZEN ROBLOX GUI HUB - Core.lua
    Trách nhiệm: Quản lý trạng thái ứng dụng, vòng đời (lifecycle), cleanup kết nối/task/instance
    (idempotent), lưu/tải cấu hình JSON an toàn và ghi nhận lỗi runtime cho Diagnostics.
]]

local Core = {}

Core.Version = "1.0.0-final"
Core.ConfigVersion = 1
Core.Folder = "ZenHub"
Core.ConfigPath = "ZenHub/config.json"

Core.DefaultConfig = {
    ConfigVersion = 1,
    Theme = "ZenDarkGlass",
    AccentPreset = "CyanPurple",
    Transparent = true,
    TransparencyValue = 0.15,
    AnimationsEnabled = true,
    UIScale = 1.0,
    ToggleKey = "LeftControl",
    Notes = "",
}

Core.State = {
    Initialized = false,
    StartTime = os.clock(),
    Window = nil,
    WindUI = nil,
    ActiveTab = "Dashboard",
    Config = {},
    ModuleStatus = {},
    Errors = {},
    Connections = {},
    CleanupCallbacks = {},
    Tasks = {},
    OwnedInstances = {},
    Disposed = false,
}

local function deepCopy(tbl)
    local copy = {}
    for k, v in pairs(tbl) do
        if type(v) == "table" then
            copy[k] = deepCopy(v)
        else
            copy[k] = v
        end
    end
    return copy
end

function Core.LogError(source, err)
    local entry = {
        time = os.date("%H:%M:%S"),
        source = tostring(source or "Unknown"),
        message = tostring(err),
    }
    table.insert(Core.State.Errors, entry)
    warn(string.format("[ZenHub][%s] %s", entry.source, entry.message))
end

function Core.SafeCall(source, fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then
        Core.LogError(source, res)
        return false, res
    end
    return true, res
end

function Core.SetModuleStatus(name, ok, detail)
    Core.State.ModuleStatus[name] = {
        ok = ok,
        detail = detail or (ok and "Loaded" or "Failed"),
        updatedAt = os.date("%H:%M:%S"),
    }
end

function Core.Connect(signal, fn)
    if Core.State.Disposed then
        return nil
    end
    if STATE and type(STATE.connect) == "function" then
        local conn = STATE.connect(signal, fn)
        table.insert(Core.State.Connections, conn)
        return conn
    end
    local conn = signal:Connect(fn)
    table.insert(Core.State.Connections, conn)
    return conn
end

function Core.SpawnTask(fn)
    if Core.State.Disposed then
        return nil
    end
    local thread = task.spawn(fn)
    table.insert(Core.State.Tasks, thread)
    return thread
end

function Core.TrackInstance(inst)
    if typeof(inst) == "Instance" then
        for _, existing in ipairs(Core.State.OwnedInstances) do
            if existing == inst then
                return inst
            end
        end
        table.insert(Core.State.OwnedInstances, inst)
    end
    return inst
end

function Core.SnapshotGuiRoot()
    local snapshot = {}
    local hui = type(gethui) == "function" and gethui() or nil
    if hui then
        for _, child in ipairs(hui:GetChildren()) do
            snapshot[child] = true
        end
    end
    return snapshot
end

function Core.CaptureNewGuiInstances(beforeSnapshot)
    local hui = type(gethui) == "function" and gethui() or nil
    if not hui or type(beforeSnapshot) ~= "table" then
        return 0
    end
    local count = 0
    for _, child in ipairs(hui:GetChildren()) do
        if not beforeSnapshot[child] and child:IsA("ScreenGui") and (child.Name == "ZenAutoComboUI" or child.Name == "Rayfield" or string.sub(child.Name, 1, 6) == "WindUI") then
            Core.TrackInstance(child)
            count += 1
        end
    end
    return count
end

function Core.OnCleanup(fn)
    if type(fn) ~= "function" then
        return
    end
    table.insert(Core.State.CleanupCallbacks, fn)
    if STATE and type(STATE.onCleanup) == "function" then
        STATE.onCleanup(fn)
    end
end

function Core.EnsureFolder()
    if type(isfolder) == "function" and type(makefolder) == "function" then
        if not isfolder(Core.Folder) then
            makefolder(Core.Folder)
        end
        return true
    end
    return false
end

local HttpService = game:GetService("HttpService")

local function jsonEncode(tbl)
    if json and type(json.encodePretty) == "function" then
        return json.encodePretty(tbl)
    end
    return HttpService:JSONEncode(tbl)
end

local function jsonDecode(raw)
    if json and type(json.decodeSafe) == "function" then
        local ok, decoded, err = json.decodeSafe(raw)
        if not ok then
            error(err or "Invalid JSON")
        end
        return decoded
    end
    return HttpService:JSONDecode(raw)
end

function Core.BackupFile(path)
    if type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function" then
        if isfile(path) then
            local okRead, content = pcall(readfile, path)
            if okRead and type(content) == "string" and #content > 0 then
                pcall(writefile, path .. ".bak", content)
                return true
            end
        end
    end
    return false
end

function Core.SafeReadJson(path, fallback)
    Core.EnsureFolder()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(path) then
        local okRead, raw = pcall(readfile, path)
        if okRead and type(raw) == "string" and #raw > 0 then
            local okDec, decoded = pcall(jsonDecode, raw)
            if okDec and type(decoded) == "table" then
                return true, decoded
            else
                Core.LogError("Core.SafeReadJson:" .. path, tostring(decoded or "Invalid JSON"))
            end
        elseif not okRead then
            Core.LogError("Core.SafeReadJson:" .. path, tostring(raw))
        end
    end
    return false, fallback
end

function Core.SafeWriteJson(path, tbl)
    Core.EnsureFolder()
    if type(writefile) ~= "function" then
        return false
    end
    local okEnc, encoded = pcall(jsonEncode, tbl)
    if not okEnc or type(encoded) ~= "string" then
        Core.LogError("Core.SafeWriteJson:" .. path, tostring(encoded))
        return false
    end
    Core.BackupFile(path)
    local okWrite, writeErr = pcall(writefile, path, encoded)
    if not okWrite then
        Core.LogError("Core.SafeWriteJson:" .. path, tostring(writeErr))
        return false
    end
    return true
end

function Core.LoadConfig()
    local cfg = deepCopy(Core.DefaultConfig)
    local ok, decoded = Core.SafeReadJson(Core.ConfigPath, nil)
    if ok and type(decoded) == "table" then
        for k, v in pairs(decoded) do
            if cfg[k] ~= nil then
                cfg[k] = v
            end
        end
        -- Migrate older config versions safely
        if type(decoded.ConfigVersion) ~= "number" or decoded.ConfigVersion < Core.ConfigVersion then
            cfg.ConfigVersion = Core.ConfigVersion
        end
    end

    Core.State.Config = cfg
    return cfg
end

function Core.SaveConfig()
    Core.State.Config.ConfigVersion = Core.ConfigVersion
    return Core.SafeWriteJson(Core.ConfigPath, Core.State.Config)
end

function Core.ResetConfig()
    Core.State.Config = deepCopy(Core.DefaultConfig)
    return Core.SaveConfig()
end

function Core.CountOwnedAlive()
    local alive = 0
    for _, inst in ipairs(Core.State.OwnedInstances) do
        if typeof(inst) == "Instance" and inst.Parent ~= nil then
            alive += 1
        end
    end
    return alive
end

function Core.Cleanup(waitForAnimation)
    if Core.State.Disposed then
        return
    end
    Core.State.Disposed = true

    -- 1. Cancel tracked tasks
    for _, thread in ipairs(Core.State.Tasks) do
        pcall(function()
            if type(task.cancel) == "function" then
                task.cancel(thread)
            end
        end)
    end
    Core.State.Tasks = {}

    -- 2. Disconnect tracked connections
    for _, conn in ipairs(Core.State.Connections) do
        pcall(function()
            if conn and conn.Disconnect then
                conn:Disconnect()
            end
        end)
    end
    Core.State.Connections = {}

    -- 3. Run registered cleanup callbacks
    for _, fn in ipairs(Core.State.CleanupCallbacks) do
        pcall(fn)
    end
    Core.State.CleanupCallbacks = {}

    -- 4. Destroy UI Library (ZenUI / Window)
    if Core.State.Window and type(Core.State.Window.Destroy) == "function" then
        pcall(function()
            Core.State.Window:Destroy()
        end)
    end
    if Core.State.WindUI then
        if type(Core.State.WindUI.Unload) == "function" then
            pcall(function() Core.State.WindUI:Unload() end)
        elseif type(Core.State.WindUI.Destroy) == "function" then
            pcall(function() Core.State.WindUI:Destroy() end)
        end
    end
    if Core.State.Library and Core.State.Library ~= Core.State.WindUI then
        if type(Core.State.Library.Destroy) == "function" then
            pcall(function() Core.State.Library:Destroy() end)
        end
    end
    Core.State.Window = nil
    Core.State.WindUI = nil
    Core.State.Library = nil

    -- 5. Bounded wait for WindUI close animation, then fallback destroy ONLY owned instances
    if waitForAnimation ~= false then
        local maxSteps = 16 -- max 0.8s
        for _ = 1, maxSteps do
            if Core.CountOwnedAlive() == 0 then
                break
            end
            task.wait(0.05)
        end
    end

    for _, inst in ipairs(Core.State.OwnedInstances) do
        pcall(function()
            if typeof(inst) == "Instance" and inst.Parent ~= nil then
                inst:Destroy()
            end
        end)
    end
    Core.State.OwnedInstances = {}
    Core.State.Initialized = false
end

return Core
]===]
SOURCES["Theme"] = [===[
--[[
    ZEN AUTO COMBO - Theme.lua
    Trách nhiệm: Bảng màu & token giao diện Liquid Glass (Obsidian #0B0814 / #100C1C,
    Royal Violet #5B21B6 / #6D28D9 / #8B5CF6, Soft Lavender #C4B5FD, subtle Sky Cyan #38BDF8),
    kèm UIGradient & TweenInfo presets cho ZenUI.
]]

local Theme = {}

Theme.Name = "ZenLiquidGlass"

Theme.Colors = {
    -- Core Liquid Glass Backgrounds (Dark Obsidian)
    Obsidian      = Color3.fromHex("#0B0814"),
    WindowBg      = Color3.fromHex("#0B0814"),
    SidebarBg     = Color3.fromHex("#100C1C"),
    TopBarBg      = Color3.fromHex("#100C1C"),
    CardBg        = Color3.fromHex("#151024"),
    CardHoverBg   = Color3.fromHex("#1D1633"),
    CardActiveBg  = Color3.fromHex("#251D42"),
    BadgeBg       = Color3.fromHex("#1B1430"),
    InputBg       = Color3.fromHex("#090611"),
    PopupBg       = Color3.fromHex("#120D20"),

    -- Accents (Royal Violet + Soft Lavender)
    Accent        = Color3.fromHex("#6D28D9"),
    AccentLight   = Color3.fromHex("#8B5CF6"),
    AccentPink    = Color3.fromHex("#9333EA"),
    AccentDark    = Color3.fromHex("#5B21B6"),
    AccentGlow    = Color3.fromHex("#C4B5FD"),
    Cyan          = Color3.fromHex("#38BDF8"),
    CyanMuted     = Color3.fromHex("#0284C7"),

    -- Borders, Rim Highlights & Dividers
    Border        = Color3.fromHex("#2D234A"),
    BorderBright  = Color3.fromHex("#5B4499"),
    RimTopLeft    = Color3.fromHex("#EDE9FE"),
    RimBotRight   = Color3.fromHex("#3B1C70"),
    GlossWhite    = Color3.fromHex("#FFFFFF"),
    Divider       = Color3.fromHex("#221A38"),

    -- Text
    TextPrimary   = Color3.fromHex("#F8FAFC"),
    TextSecondary = Color3.fromHex("#B4AACD"),
    TextMuted     = Color3.fromHex("#94A3B8"),

    -- Status & Controls
    Success       = Color3.fromHex("#10B981"),
    Warning       = Color3.fromHex("#F59E0B"),
    Danger        = Color3.fromHex("#EF4444"),
    DangerHover   = Color3.fromHex("#DC2626"),
    ToggleOff     = Color3.fromHex("#251D3D"),
    Knob          = Color3.fromHex("#F5F3FF"),

    -- Backward-compat aliases
    Background    = Color3.fromHex("#0B0814"),
    Main          = Color3.fromHex("#151024"),
    Outline       = Color3.fromHex("#2D234A"),
    Font          = Color3.fromHex("#F8FAFC"),
}

Theme.Transparency = {
    Window  = 0.14,
    Sidebar = 1.00,
    TopBar  = 1.00,
    Card    = 0.22,
    Popup   = 0.08,
    Border  = 0.24,
}

Theme.Radius = {
    Window  = UDim.new(0, 16),
    Card    = UDim.new(0, 12),
    Control = UDim.new(0, 9),
    Small   = UDim.new(0, 6),
    Pill    = UDim.new(1, 0),
}

Theme.Fonts = {
    Bold     = Enum.Font.GothamBold,
    SemiBold = Enum.Font.GothamSemibold,
    Medium   = Enum.Font.GothamMedium,
    Regular  = Enum.Font.Gotham,
    Mono     = Enum.Font.Code,
}

Theme.Gradients = {
    WindowGlass = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#140F24")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#090611")),
    }),
    RimStroke = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#EDE9FE")),
        ColorSequenceKeypoint.new(0.45, Color3.fromHex("#8B5CF6")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#3B1C70")),
    }),
    AccentPurple = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#5B21B6")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#8B5CF6")),
    }),
    AccentViolet = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#6D28D9")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#9333EA")),
    }),
    AccentCyan = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#7C3AED")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#A78BFA")),
    }),
    RingGlow = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#6D28D9")),
        ColorSequenceKeypoint.new(0.5, Color3.fromHex("#C4B5FD")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#8B5CF6")),
    }),
    BannerCard = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHex("#1C1434")),
        ColorSequenceKeypoint.new(1, Color3.fromHex("#120D22")),
    }),
}

Theme.Tweens = {
    Fast     = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Liquid   = TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Smooth   = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Spring   = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    SlowFade = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    Linear   = TweenInfo.new(0.20, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
}

function Theme.GetPalette()
    return {
        Colors = Theme.Colors,
        Transparency = Theme.Transparency,
        Radius = Theme.Radius,
        Fonts = Theme.Fonts,
        Gradients = Theme.Gradients,
        Tweens = Theme.Tweens,
    }
end

function Theme.ApplyZenTheme(Library, Core)
    if not Library then
        return false
    end
    local function apply()
        if type(Library.SetTheme) == "function" then
            Library:SetTheme(Theme.GetPalette())
        end
        if Core and type(Core.TrackInstance) == "function" and Library.ScreenGui then
            Core.TrackInstance(Library.ScreenGui)
        end
    end
    if Core and type(Core.SafeCall) == "function" then
        return Core.SafeCall("Theme.ApplyZenTheme", apply)
    end
    return pcall(apply)
end

Theme.ApplyLinoriaTheme = Theme.ApplyZenTheme

return Theme
]===]
SOURCES["ZenUI"] = [===[
--[[
    ZEN AUTO COMBO - ZenUI.lua
    Pure-Luau (Instance.new only, zero game:GetObjects) Minimal Premium Dark Glassmorphic UI Library
    #090710 / #0F0B1A / #171226 glass, #7C3AED / #A855F7 Deep Purple, #00E5FF Cyan.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local ZenUI = {}
ZenUI.__index = ZenUI
ZenUI.Version = "3.0.0"

-- Optional custom crown image asset ID (falls back to Pure-Luau vector crown if empty)
local CROWN_ASSET_ID = ""

local DefaultTheme = {
    Colors = {
        Obsidian      = Color3.fromHex("#0B0814"),
        WindowBg      = Color3.fromHex("#0B0814"),
        SidebarBg     = Color3.fromHex("#100C1C"),
        TopBarBg      = Color3.fromHex("#100C1C"),
        CardBg        = Color3.fromHex("#151024"),
        CardHoverBg   = Color3.fromHex("#1D1633"),
        CardActiveBg  = Color3.fromHex("#251D42"),
        BadgeBg       = Color3.fromHex("#1B1430"),
        InputBg       = Color3.fromHex("#090611"),
        PopupBg       = Color3.fromHex("#120D20"),
        Accent        = Color3.fromHex("#6D28D9"),
        AccentLight   = Color3.fromHex("#8B5CF6"),
        AccentPink    = Color3.fromHex("#9333EA"),
        AccentDark    = Color3.fromHex("#5B21B6"),
        AccentGlow    = Color3.fromHex("#C4B5FD"),
        Cyan          = Color3.fromHex("#38BDF8"),
        CyanMuted     = Color3.fromHex("#0284C7"),
        Border        = Color3.fromHex("#2D234A"),
        BorderBright  = Color3.fromHex("#5B4499"),
        RimTopLeft    = Color3.fromHex("#EDE9FE"),
        RimBotRight   = Color3.fromHex("#3B1C70"),
        GlossWhite    = Color3.fromHex("#FFFFFF"),
        Divider       = Color3.fromHex("#221A38"),
        TextPrimary   = Color3.fromHex("#F8FAFC"),
        TextSecondary = Color3.fromHex("#B4AACD"),
        TextMuted     = Color3.fromHex("#94A3B8"),
        Success       = Color3.fromHex("#10B981"),
        Warning       = Color3.fromHex("#F59E0B"),
        Danger        = Color3.fromHex("#EF4444"),
        DangerHover   = Color3.fromHex("#DC2626"),
        ToggleOff     = Color3.fromHex("#251D3D"),
        Knob          = Color3.fromHex("#F5F3FF"),
    },
    Transparency = {
        Window  = 0.14,
        Sidebar = 1.00,
        TopBar  = 1.00,
        Card    = 0.22,
        Popup   = 0.08,
        Border  = 0.24,
    },
    Radius = {
        Window  = UDim.new(0, 16),
        Card    = UDim.new(0, 12),
        Control = UDim.new(0, 9),
        Small   = UDim.new(0, 6),
        Pill    = UDim.new(1, 0),
    },
    Fonts = {
        Bold     = Enum.Font.GothamBold,
        SemiBold = Enum.Font.GothamSemibold,
        Medium   = Enum.Font.GothamMedium,
        Regular  = Enum.Font.Gotham,
        Mono     = Enum.Font.Code,
    },
    Gradients = {
        WindowGlass = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#140F24")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#090611")),
        }),
        RimStroke = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#EDE9FE")),
            ColorSequenceKeypoint.new(0.45, Color3.fromHex("#8B5CF6")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#3B1C70")),
        }),
        AccentPurple = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#5B21B6")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#8B5CF6")),
        }),
        AccentViolet = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#6D28D9")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#9333EA")),
        }),
        AccentCyan = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#7C3AED")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#A78BFA")),
        }),
        RingGlow = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#6D28D9")),
            ColorSequenceKeypoint.new(0.5, Color3.fromHex("#C4B5FD")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#8B5CF6")),
        }),
        BannerCard = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#1C1434")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#120D22")),
        }),
    },
    Tweens = {
        Fast     = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Liquid   = TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Smooth   = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Spring   = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        SlowFade = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        Linear   = TweenInfo.new(0.20, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
    },
}

local function copyTable(src)
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = (type(v) == "table") and copyTable(v) or v
    end
    return dst
end

local ActiveTheme = copyTable(DefaultTheme)

function ZenUI:SetTheme(palette)
    if type(palette) ~= "table" then
        return
    end
    for section, values in pairs(palette) do
        if type(values) == "table" and type(ActiveTheme[section]) == "table" then
            for k, v in pairs(values) do
                ActiveTheme[section][k] = v
            end
        end
    end
end

-- Safe Tween Manager (cancels conflicting tweens per instance+channel)
local ActiveTweens = setmetatable({}, { __mode = "k" })

local function safeTween(inst, durationOrInfo, props, channel)
    if not inst or not inst.Parent then
        return nil
    end
    local key = channel or "default"
    local perInst = ActiveTweens[inst]
    if not perInst then
        perInst = {}
        ActiveTweens[inst] = perInst
    end
    if perInst[key] then
        pcall(function()
            perInst[key]:Cancel()
        end)
        perInst[key] = nil
    end
    local info = typeof(durationOrInfo) == "TweenInfo"
        and durationOrInfo
        or TweenInfo.new(durationOrInfo or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local ok, tw = pcall(function()
        return TweenService:Create(inst, info, props)
    end)
    if ok and tw then
        perInst[key] = tw
        tw.Completed:Connect(function()
            if perInst[key] == tw then
                perInst[key] = nil
            end
        end)
        tw:Play()
        return tw
    end
    return nil
end

local function create(className, props, children)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then
                inst[k] = v
            end
        end
        if props.Parent then
            inst.Parent = props.Parent
        end
    end
    if children then
        for _, child in ipairs(children) do
            child.Parent = inst
        end
    end
    return inst
end

local function addCorner(parent, radius)
    return create("UICorner", {
        CornerRadius = radius or ActiveTheme.Radius.Control,
        Parent = parent,
    })
end

local function addStroke(parent, color, thickness, transparency)
    return create("UIStroke", {
        Color = color or ActiveTheme.Colors.Border,
        Thickness = thickness or 1,
        Transparency = transparency ~= nil and transparency or ActiveTheme.Transparency.Border,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
end

local function addPadding(parent, top, right, bottom, left)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, top or 0),
        PaddingRight = UDim.new(0, right or top or 0),
        PaddingBottom = UDim.new(0, bottom or top or 0),
        PaddingLeft = UDim.new(0, left or right or top or 0),
        Parent = parent,
    })
end

local function addTopGloss(parent, transparency, inset)
    local pad = inset or 8
    return create("Frame", {
        Name = "TopGloss",
        Position = UDim2.new(0, pad, 0, 0),
        Size = UDim2.new(1, -pad * 2, 0, 1),
        BackgroundColor3 = Color3.fromHex("#FFFFFF"),
        BackgroundTransparency = transparency or 0.82,
        BorderSizePixel = 0,
        Parent = parent,
    })
end

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and typeof(hui) == "Instance" then
            return hui
        end
    end
    local okCg, cg = pcall(function()
        return game:GetService("CoreGui")
    end)
    if okCg and typeof(cg) == "Instance" then
        return cg
    end
    local lp = Players.LocalPlayer
    if lp then
        return lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5)
    end
    return nil
end

local function resolveCustomAsset()
    local assetFn = (type(getcustomasset) == "function" and getcustomasset)
        or (type(getsynasset) == "function" and getsynasset)
        or nil
    if not assetFn then
        return nil
    end
    local candidates = {
        "ZenHub/assets/menu_bg.png",
        "ZenHub/assets/menu_bg.jpg",
    }
    for _, path in ipairs(candidates) do
        local exists = true
        if type(isfile) == "function" then
            local okFile, res = pcall(isfile, path)
            exists = (okFile and res == true)
        end
        if exists then
            local okAsset, assetId = pcall(assetFn, path)
            if okAsset and type(assetId) == "string" and #assetId > 0 then
                return assetId
            end
        end
    end
    return nil
end

local function formatDuration(seconds)
    local s = math.max(0, math.floor(seconds or 0))
    local h = math.floor(s / 3600)
    local m = math.floor((s % 3600) / 60)
    local rem = s % 60
    return string.format("%02d:%02d:%02d", h, m, rem)
end

local DefaultIcons = {
    ["Auto Combo"]      = "⚡",
    ["Combo Thủ Công"]  = "⚡",
    ["Aimbot"]          = "🎯",
    ["Tự Ngắm"]         = "🎯",
    ["Hitbox"]          = "◈",
    ["Cooldown HUD"]    = "⏱",
    ["Thanh Hồi Chiêu"] = "⏱",
    ["Custom Combo"]    = "✦",
    ["Tạo Combo Riêng"] = "✦",
    ["Auto Movement"]   = "➤",
    ["Di Chuyển"]       = "➤",
    ["Định Vị (ESP)"]   = "◉",
    ["UI"]              = "⚙",
    ["Giao Diện"]       = "⚙",
    ["Settings"]        = "⚙",
}

local DefaultSubtitles = {
    ["Combo Thủ Công"]  = "Kích hoạt chuỗi chiêu thủ công, Silent Aim & dự đoán mục tiêu",
    ["Tự Ngắm"]         = "Khóa mục tiêu thông minh, FOV mượt mà & hỗ trợ kỹ năng",
    ["Thanh Hồi Chiêu"] = "Theo dõi thời gian hồi chiêu chi tiết trực tiếp trên màn hình",
    ["Tạo Combo Riêng"] = "Thiết kế chuỗi chiêu tùy chỉnh với độ trễ & thứ tự linh hoạt",
    ["Di Chuyển"]       = "Hỗ trợ né đòn, nhảy & giữ khoảng cách giao tranh",
    ["Định Vị (ESP)"]   = "Hiển thị vị trí, máu, khoảng cách & trạng thái mục tiêu",
    ["Giao Diện"]       = "Tùy chỉnh phím tắt, hiển thị & quản lý script",
}

-- =============================================================================
-- PURE-LUAU VECTOR ICON ENGINE (Zero font glyph / rbxassetid failures)
-- =============================================================================
local IconMap = {
    ["⚡"] = "combo", ["combo"] = "combo", ["bolt"] = "combo",
    ["🎯"] = "aimbot", ["aimbot"] = "aimbot", ["target"] = "aimbot",
    ["⏱"] = "cooldown", ["cooldown"] = "cooldown", ["clock"] = "cooldown",
    ["✦"] = "custom", ["custom"] = "custom", ["sparkle"] = "custom",
    ["➤"] = "movement", ["movement"] = "movement", ["arrow"] = "movement",
    ["◉"] = "esp", ["esp"] = "esp", ["eye"] = "eye", ["👁"] = "eye",
    ["⚙"] = "settings", ["settings"] = "settings", ["gear"] = "settings",
    ["⌕"] = "search", ["search"] = "search",
    ["−"] = "minimize", ["minimize"] = "minimize", ["plus"] = "plus",
    ["✕"] = "close", ["close"] = "close", ["×"] = "close",
    ["▶"] = "button", ["button"] = "button",
    ["◈"] = "slider", ["slider"] = "slider",
    ["▾"] = "dropdown", ["dropdown"] = "dropdown",
    ["✎"] = "input", ["input"] = "input",
    ["⌨"] = "keybind", ["keybind"] = "keybind",
    ["toggle"] = "toggle", ["chevron"] = "chevron",
}

local function resolveIconKey(iconOrTitle, fallbackKind, titleHint)
    if type(iconOrTitle) == "string" and IconMap[iconOrTitle] then
        return IconMap[iconOrTitle]
    end
    local hay = string.lower(tostring(titleHint or iconOrTitle or ""))
    if string.find(hay, "phím", 1, true) or string.find(hay, "key", 1, true) then
        return "keybind"
    elseif string.find(hay, "ngắm", 1, true) or string.find(hay, "aim", 1, true) or string.find(hay, "fov", 1, true) or string.find(hay, "khóa", 1, true) then
        return "aimbot"
    elseif string.find(hay, "combo", 1, true) or string.find(hay, "chiêu", 1, true) or string.find(hay, "haki", 1, true) or string.find(hay, "tạo", 1, true) then
        return string.find(hay, "tạo", 1, true) and "custom" or "combo"
    elseif string.find(hay, "hồi", 1, true) or string.find(hay, "delay", 1, true) or string.find(hay, "trễ", 1, true) or string.find(hay, "thời gian", 1, true) then
        return "cooldown"
    elseif string.find(hay, "di chuyển", 1, true) or string.find(hay, "nhảy", 1, true) or string.find(hay, "tốc độ", 1, true) or string.find(hay, "dash", 1, true) then
        return "movement"
    elseif string.find(hay, "esp", 1, true) or string.find(hay, "định vị", 1, true) or string.find(hay, "hiển thị", 1, true) or string.find(hay, "ẩn", 1, true) then
        return "eye"
    elseif string.find(hay, "giao diện", 1, true) or string.find(hay, "cài đặt", 1, true) or string.find(hay, "menu", 1, true) then
        return "settings"
    elseif string.find(hay, "dừng", 1, true) or string.find(hay, "tắt", 1, true) or string.find(hay, "xóa", 1, true) then
        return "close"
    end
    return fallbackKind or "custom"
end

local function createVectorIcon(parent, iconKey, color, sizePx, transparency)
    local sz = sizePx or 14
    local col = color or ActiveTheme.Colors.TextPrimary
    local tr = transparency or 0
    local root = create("Frame", {
        Name = "VectorIcon_" .. tostring(iconKey),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(sz, sz),
        BackgroundTransparency = 1,
        Parent = parent,
    })

    local bgParts = {}
    local strokeParts = {}

    local function box(xScale, yScale, wScale, hScale, rot, radiusScale)
        local f = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(xScale, yScale),
            Size = UDim2.fromScale(wScale, hScale),
            Rotation = rot or 0,
            BackgroundColor3 = col,
            BackgroundTransparency = tr,
            BorderSizePixel = 0,
            Parent = root,
        })
        if radiusScale then
            create("UICorner", { CornerRadius = UDim.new(radiusScale, 0), Parent = f })
        end
        table.insert(bgParts, f)
        return f
    end

    local function ring(xScale, yScale, wScale, hScale, thickness, radiusScale)
        local f = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(xScale, yScale),
            Size = UDim2.fromScale(wScale, hScale),
            BackgroundTransparency = 1,
            Parent = root,
        })
        create("UICorner", { CornerRadius = UDim.new(radiusScale or 1, 0), Parent = f })
        local st = create("UIStroke", {
            Color = col,
            Thickness = thickness or 1.6,
            Transparency = tr,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = f,
        })
        table.insert(strokeParts, st)
        return f
    end

    local k = tostring(iconKey or "custom")
    if k == "combo" then
        -- Crisp lightning bolt / Z-flash
        box(0.54, 0.28, 0.56, 0.16, -28, 0.5)
        box(0.50, 0.50, 0.48, 0.15, 0, 0.5)
        box(0.46, 0.72, 0.56, 0.16, -28, 0.5)
    elseif k == "aimbot" then
        -- Crosshair target
        ring(0.5, 0.5, 0.76, 0.76, 1.6, 1)
        box(0.5, 0.5, 0.24, 0.24, 0, 1)
        box(0.5, 0.12, 0.12, 0.22, 0, 0.5)
        box(0.5, 0.88, 0.12, 0.22, 0, 0.5)
        box(0.12, 0.5, 0.22, 0.12, 0, 0.5)
        box(0.88, 0.5, 0.22, 0.12, 0, 0.5)
    elseif k == "cooldown" then
        -- Stopwatch / clock
        ring(0.5, 0.54, 0.78, 0.78, 1.6, 1)
        box(0.5, 0.10, 0.26, 0.12, 0, 0.5)
        box(0.5, 0.42, 0.12, 0.30, 0, 0.5)
        box(0.60, 0.55, 0.24, 0.12, 0, 0.5)
    elseif k == "custom" then
        -- 4-point star / sparkle
        box(0.5, 0.5, 0.18, 0.86, 0, 1)
        box(0.5, 0.5, 0.86, 0.18, 0, 1)
        box(0.5, 0.5, 0.38, 0.38, 45, 0.3)
    elseif k == "movement" then
        -- Forward arrow / dash
        box(0.42, 0.5, 0.62, 0.15, 0, 0.5)
        box(0.65, 0.35, 0.40, 0.15, 42, 0.5)
        box(0.65, 0.65, 0.40, 0.15, -42, 0.5)
    elseif k == "eye" or k == "esp" then
        -- Eye outline + pupil
        ring(0.5, 0.5, 0.90, 0.56, 1.6, 1)
        box(0.5, 0.5, 0.32, 0.32, 0, 1)
    elseif k == "settings" then
        -- Gear ring + spokes
        ring(0.5, 0.5, 0.58, 0.58, 1.8, 1)
        box(0.5, 0.14, 0.16, 0.18, 0, 0.3)
        box(0.5, 0.86, 0.16, 0.18, 0, 0.3)
        box(0.14, 0.5, 0.18, 0.16, 0, 0.3)
        box(0.86, 0.5, 0.18, 0.16, 0, 0.3)
    elseif k == "search" then
        -- Magnifying glass
        ring(0.42, 0.42, 0.58, 0.58, 1.6, 1)
        box(0.74, 0.74, 0.38, 0.15, 45, 0.5)
    elseif k == "minimize" then
        box(0.5, 0.5, 0.72, 0.16, 0, 0.5)
    elseif k == "plus" then
        box(0.5, 0.5, 0.72, 0.16, 0, 0.5)
        box(0.5, 0.5, 0.16, 0.72, 0, 0.5)
    elseif k == "close" then
        box(0.5, 0.5, 0.78, 0.16, 45, 0.5)
        box(0.5, 0.5, 0.78, 0.16, -45, 0.5)
    elseif k == "button" then
        -- Action chevron >
        box(0.54, 0.36, 0.46, 0.15, 40, 0.5)
        box(0.54, 0.64, 0.46, 0.15, -40, 0.5)
    elseif k == "chevron" then
        box(0.52, 0.38, 0.42, 0.15, 42, 0.5)
        box(0.52, 0.62, 0.42, 0.15, -42, 0.5)
    elseif k == "dropdown" then
        -- Down chevron v
        box(0.36, 0.54, 0.42, 0.15, 40, 0.5)
        box(0.64, 0.54, 0.42, 0.15, -40, 0.5)
    elseif k == "slider" then
        box(0.5, 0.5, 0.84, 0.14, 0, 0.5)
        box(0.62, 0.5, 0.34, 0.34, 0, 1)
    elseif k == "toggle" then
        ring(0.5, 0.5, 0.88, 0.54, 1.5, 1)
        box(0.66, 0.5, 0.28, 0.28, 0, 1)
    elseif k == "input" then
        ring(0.5, 0.5, 0.86, 0.64, 1.5, 0.2)
        box(0.35, 0.5, 0.12, 0.38, 0, 0.5)
    elseif k == "keybind" then
        ring(0.5, 0.5, 0.82, 0.76, 1.5, 0.25)
        box(0.5, 0.5, 0.28, 0.28, 0, 0.5)
    elseif k == "pc" then
        -- Monitor screen + stand
        ring(0.5, 0.40, 0.86, 0.58, 1.6, 0.15)
        box(0.5, 0.76, 0.14, 0.18, 0, 0.3)
        box(0.5, 0.88, 0.46, 0.12, 0, 0.5)
    elseif k == "mobile" then
        -- Phone body + home bar
        ring(0.5, 0.5, 0.56, 0.86, 1.6, 0.2)
        box(0.5, 0.78, 0.22, 0.10, 0, 0.5)
    elseif k == "crown" then
        -- Minimalist crown (base + 3 peaks)
        box(0.5, 0.72, 0.74, 0.16, 0, 0.4)
        box(0.22, 0.48, 0.14, 0.46, -12, 0.4)
        box(0.50, 0.42, 0.16, 0.56, 0, 0.4)
        box(0.78, 0.48, 0.14, 0.46, 12, 0.4)
    elseif k == "resize" then
        -- Diagonal resize grip lines
        box(0.62, 0.62, 0.54, 0.13, -45, 0.5)
        box(0.74, 0.74, 0.34, 0.13, -45, 0.5)
    else
        box(0.5, 0.5, 0.55, 0.55, 45, 0.25)
    end

    local ctrl = { Frame = root }
    function ctrl:SetColor(newColor)
        for _, f in ipairs(bgParts) do
            if f and f.Parent then f.BackgroundColor3 = newColor end
        end
        for _, st in ipairs(strokeParts) do
            if st and st.Parent then st.Color = newColor end
        end
    end
    return ctrl
end

local function resolveKeyCode(keyInput)
    if typeof(keyInput) == "EnumItem" and keyInput.EnumType == Enum.KeyCode then
        return keyInput
    end
    if type(keyInput) == "string" and #keyInput > 0 then
        local ok, kc = pcall(function()
            return Enum.KeyCode[keyInput]
        end)
        if ok and kc then
            return kc
        end
    end
    return nil
end

local function makeDraggable(dragHandle, targetFrame, trackConn)
    local dragging = false
    local dragStart, startPos

    trackConn(dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
        end
    end))

    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))

    trackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

-- =============================================================================
-- PC / MOBILE DEVICE SELECTOR PROMPT
-- =============================================================================
function ZenUI:CreateDevicePrompt(opts)
    opts = type(opts) == "table" and opts or {}
    local C = ActiveTheme.Colors
    local T = ActiveTheme.Transparency
    local R = ActiveTheme.Radius
    local F = ActiveTheme.Fonts
    local G = ActiveTheme.Gradients

    local titleText = tostring(opts.Title or "ZEN AUTO COMBO")
    local subtitleText = tostring(opts.Subtitle or "Chọn thiết bị đang sử dụng")
    local onSelect = opts.OnSelect

    local parentGui = getGuiParent()
    if not parentGui then
        if type(onSelect) == "function" then
            onSelect("PC")
        end
        return { Destroy = function() end }
    end

    if self._activePrompt then
        pcall(function() self._activePrompt:Destroy() end)
    end
    local prevPrompt = parentGui:FindFirstChild("ZenDevicePromptUI")
    if prevPrompt then
        prevPrompt:Destroy()
    end

    local promptGui = create("ScreenGui", {
        Name = "ZenDevicePromptUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 130,
        Parent = parentGui,
    })

    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local pw = math.min(430, math.max(300, math.floor(vp.X - 24)))
    local targetPromptScale = math.min(1, math.max(0.70, (vp.X - 24) / pw), math.max(0.70, (vp.Y - 24) / 256))

    local card = create("Frame", {
        Name = "DevicePromptCard",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(pw, 256),
        BackgroundColor3 = C.Obsidian,
        BackgroundTransparency = T.Window,
        Parent = promptGui,
    })
    addCorner(card, R.Window)
    local cardStroke = addStroke(card, C.RimTopLeft or C.BorderBright, 1.4, 0.16)
    create("UIGradient", {
        Rotation = 45,
        Color = G.RimStroke or G.AccentPurple,
        Parent = cardStroke,
    })
    create("UIGradient", {
        Rotation = 135,
        Color = G.WindowGlass,
        Parent = card,
    })
    addTopGloss(card, 0.78, 16)

    local cardScale = create("UIScale", {
        Scale = targetPromptScale * 0.90,
        Parent = card,
    })

    -- Header
    local badge = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 18),
        Size = UDim2.fromOffset(38, 38),
        BackgroundColor3 = C.Accent,
        Parent = card,
    }, {
        create("UIGradient", { Rotation = 135, Color = G.AccentCyan }),
        create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = F.Bold,
            Text = "Z",
            TextColor3 = C.TextPrimary,
            TextSize = 20,
        }),
    })
    addCorner(badge, R.Control)
    addStroke(badge, C.AccentGlow, 1, 0.3)

    create("TextLabel", {
        Position = UDim2.new(0, 20, 0, 62),
        Size = UDim2.new(1, -40, 0, 20),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = titleText,
        TextColor3 = C.TextPrimary,
        TextSize = 16,
        Parent = card,
    })

    create("TextLabel", {
        Position = UDim2.new(0, 20, 0, 84),
        Size = UDim2.new(1, -40, 0, 16),
        BackgroundTransparency = 1,
        Font = F.Medium,
        Text = subtitleText,
        TextColor3 = C.Cyan,
        TextSize = 11.5,
        Parent = card,
    })

    local Prompt = {
        ScreenGui = promptGui,
        Destroyed = false,
        _selected = false,
    }
    self._activePrompt = Prompt

    function Prompt:Destroy()
        if self.Destroyed then
            return
        end
        self.Destroyed = true
        if self.ScreenGui and self.ScreenGui.Parent then
            self.ScreenGui:Destroy()
        end
        if ZenUI._activePrompt == self then
            ZenUI._activePrompt = nil
        end
    end

    local function choose(platform)
        if Prompt.Destroyed or Prompt._selected then
            return
        end
        Prompt._selected = true
        safeTween(cardScale, ActiveTheme.Tweens.Fast, { Scale = 1.05 }, "promptExitScale")
        safeTween(cardStroke, ActiveTheme.Tweens.Fast, { Transparency = 1 }, "promptExitSt")
        local tw = safeTween(card, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 1 }, "promptExitFade")
        if tw then
            tw.Completed:Connect(function()
                Prompt:Destroy()
                if type(onSelect) == "function" then
                    onSelect(platform)
                end
            end)
        else
            Prompt:Destroy()
            if type(onSelect) == "function" then
                onSelect(platform)
            end
        end
    end

    local function makeChoiceBtn(yPos, iconKey, accentCol, label, desc, platform)
        local btn = create("TextButton", {
            Position = UDim2.new(0, 24, 0, yPos),
            Size = UDim2.new(1, -48, 0, 56),
            BackgroundColor3 = C.CardBg,
            BackgroundTransparency = 0.08,
            AutoButtonColor = false,
            Text = "",
            Parent = card,
        })
        addCorner(btn, R.Card)
        local st = addStroke(btn, C.Border, 1, 0.2)

        local iconBadge = create("Frame", {
            Position = UDim2.new(0, 12, 0.5, -18),
            Size = UDim2.fromOffset(36, 36),
            BackgroundColor3 = C.BadgeBg,
            Parent = btn,
        })
        addCorner(iconBadge, R.Control)
        addStroke(iconBadge, accentCol, 1, 0.35)
        createVectorIcon(iconBadge, iconKey, accentCol, 18)

        create("TextLabel", {
            Position = UDim2.new(0, 58, 0, 9),
            Size = UDim2.new(1, -70, 0, 18),
            BackgroundTransparency = 1,
            Font = F.Bold,
            Text = label,
            TextColor3 = C.TextPrimary,
            TextSize = 13.5,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = btn,
        })

        create("TextLabel", {
            Position = UDim2.new(0, 58, 0, 29),
            Size = UDim2.new(1, -70, 0, 15),
            BackgroundTransparency = 1,
            Font = F.Regular,
            Text = desc,
            TextColor3 = C.TextSecondary,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = btn,
        })

        btn.MouseEnter:Connect(function()
            safeTween(btn, ActiveTheme.Tweens.Fast, { BackgroundColor3 = C.CardHoverBg }, "pBtnHv")
            safeTween(st, ActiveTheme.Tweens.Fast, { Color = accentCol, Transparency = 0 }, "pBtnSt")
        end)
        btn.MouseLeave:Connect(function()
            safeTween(btn, ActiveTheme.Tweens.Fast, { BackgroundColor3 = C.CardBg }, "pBtnHv")
            safeTween(st, ActiveTheme.Tweens.Fast, { Color = C.Border, Transparency = 0.2 }, "pBtnSt")
        end)
        btn.Activated:Connect(function()
            choose(platform)
        end)
        btn.MouseButton1Click:Connect(function()
            choose(platform)
        end)
        return btn
    end

    makeChoiceBtn(114, "pc", C.Cyan, "PC / Máy Tính", "800x500 • Phím tắt Ctrl / F6 / F8", "PC")
    makeChoiceBtn(180, "mobile", C.AccentLight, "Mobile / Điện Thoại", "Gọn cảm ứng • Nút nổi Combo & Menu", "Mobile")

    card.BackgroundTransparency = 1
    safeTween(cardScale, ActiveTheme.Tweens.Spring, { Scale = targetPromptScale }, "promptScale")
    safeTween(card, ActiveTheme.Tweens.Smooth, { BackgroundTransparency = T.Window }, "promptFade")

    return Prompt
end

-- =============================================================================
-- NOTIFICATION SYSTEM
-- =============================================================================
local function ensureNotificationHolder(screenGui)
    local holder = screenGui:FindFirstChild("ZenNotifications")
    if holder then
        return holder
    end
    holder = create("Frame", {
        Name = "ZenNotifications",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -18, 1, -18),
        Size = UDim2.new(0, 315, 1, -36),
        BackgroundTransparency = 1,
        ZIndex = 50,
        Parent = screenGui,
    }, {
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Padding = UDim.new(0, 8),
        }),
    })
    return holder
end

function ZenUI:Notify(titleOrOpts, content, duration, _icon)
    local title = titleOrOpts
    local desc = content
    local dur = duration
    if type(titleOrOpts) == "table" then
        title = titleOrOpts.Title or titleOrOpts.title or "Thông báo"
        desc = titleOrOpts.Content or titleOrOpts.Desc or titleOrOpts.content or ""
        dur = titleOrOpts.Duration or titleOrOpts.duration or 4
    end
    title = tostring(title or "ZEN AUTO COMBO")
    desc = tostring(desc or "")
    dur = tonumber(dur) or 4

    local gui = self.ScreenGui
    if not gui or not gui.Parent then
        return
    end

    local C = ActiveTheme.Colors
    local F = ActiveTheme.Fonts
    local G = ActiveTheme.Gradients
    local holder = ensureNotificationHolder(gui)

    local card = create("Frame", {
        Name = "NotifyCard",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.PopupBg,
        BackgroundTransparency = 0.04,
        ClipsDescendants = true,
        ZIndex = 51,
        Parent = holder,
    })
    addCorner(card, ActiveTheme.Radius.Card)
    addStroke(card, C.BorderBright, 1, 0.15)

    create("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = C.Cyan,
        BorderSizePixel = 0,
        ZIndex = 52,
        Parent = card,
    }, {
        create("UIGradient", { Rotation = 90, Color = G.AccentCyan }),
    })

    local inner = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        ZIndex = 52,
        Parent = card,
    }, {
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 3),
        }),
    })
    addPadding(inner, 10, 12, 12, 14)

    create("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = title,
        TextColor3 = C.TextPrimary,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 53,
        Parent = inner,
    })

    if #desc > 0 then
        create("TextLabel", {
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Font = F.Regular,
            Text = desc,
            TextColor3 = C.TextSecondary,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 53,
            Parent = inner,
        })
    end

    local bar = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = C.AccentLight,
        BorderSizePixel = 0,
        ZIndex = 53,
        Parent = card,
    }, {
        create("UIGradient", { Color = G.AccentCyan }),
    })

    card.BackgroundTransparency = 1
    safeTween(card, 0.2, { BackgroundTransparency = 0.04 }, "notifyIn")
    safeTween(bar, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }, "notifyBar")

    task.delay(dur, function()
        if card and card.Parent then
            local tw = safeTween(card, 0.2, { BackgroundTransparency = 1 }, "notifyOut")
            if tw then
                tw.Completed:Connect(function()
                    if card and card.Parent then card:Destroy() end
                end)
            else
                card:Destroy()
            end
        end
    end)
end

-- =============================================================================
-- MAIN WINDOW (780x540 Minimal Premium Dark Glass)
-- =============================================================================
function ZenUI:CreateWindow(optsOrTitle)
    local opts = type(optsOrTitle) == "table" and optsOrTitle or { Title = tostring(optsOrTitle or "ZEN AUTO COMBO") }
    local C = ActiveTheme.Colors
    local T = ActiveTheme.Transparency
    local R = ActiveTheme.Radius
    local F = ActiveTheme.Fonts
    local G = ActiveTheme.Gradients

    local windowTitle = tostring(opts.Title or "ZEN HUB")
    local windowSubtitle = tostring(opts.Subtitle or "MACRO PVP")
    local platform = (opts.Platform == "Mobile") and "Mobile" or "PC"
    local isMobile = (platform == "Mobile")
    local onMobileCombo = opts.OnMobileCombo

    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local winSize
    if isMobile then
        local mw = math.clamp(math.floor(vp.X - 24), 320, 540)
        local mh = math.clamp(math.floor(vp.Y - 28), 270, 350)
        winSize = UDim2.fromOffset(mw, mh)
    else
        local baseW = opts.Size and opts.Size.X.Offset or 800
        local baseH = opts.Size and opts.Size.Y.Offset or 500
        local pw = math.min(baseW, math.max(640, math.floor(vp.X - 24)))
        local ph = math.min(baseH, math.max(420, math.floor(vp.Y - 24)))
        winSize = UDim2.fromOffset(pw, ph)
    end
    local expandedSize = winSize

    local toggleKeys = opts.ToggleKeys or { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.RightShift }
    local onUnload = opts.OnUnload
    local onSettings = opts.OnSettings

    local parentGui = getGuiParent()
    if not parentGui then
        error("ZenUI: Could not find a valid GUI parent (gethui/CoreGui/PlayerGui)")
    end

    local existing = parentGui:FindFirstChild("ZenAutoComboUI")
    if existing then
        existing:Destroy()
    end

    local screenGui = create("ScreenGui", {
        Name = "ZenAutoComboUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 100,
        Parent = parentGui,
    })
    self.ScreenGui = screenGui

    local Window = {
        ScreenGui = screenGui,
        Library = self,
        Tabs = {},
        ActiveTab = nil,
        Visible = true,
        Minimized = false,
        Destroyed = false,
        Connections = {},
        Keybinds = {},
        StartTime = os.clock(),
        ToggleKeys = toggleKeys,
        _activeDropdownCloser = nil,
        _footerOverrides = {},
    }

    local function trackConn(conn)
        if conn then
            table.insert(Window.Connections, conn)
        end
        return conn
    end

    local wrapper = create("Frame", {
        Name = "MainWrapper",
        Size = winSize,
        Position = UDim2.new(0.5, -math.floor(winSize.X.Offset / 2), 0.5, -math.floor(winSize.Y.Offset / 2)),
        BackgroundTransparency = 1,
        Parent = screenGui,
    })
    local uiScale = create("UIScale", {
        Scale = 0.92,
        Parent = wrapper,
    })
    local targetScale = tonumber(opts.Scale) or 1
    if isMobile then
        local maxScaleX = math.max(0.65, (vp.X - 16) / math.max(1, winSize.X.Offset))
        local maxScaleY = math.max(0.65, (vp.Y - 24) / math.max(1, winSize.Y.Offset))
        targetScale = math.min(targetScale, maxScaleX, maxScaleY)
    end
    safeTween(uiScale, ActiveTheme.Tweens.Spring, { Scale = targetScale }, "winScale")

    local mainFrame = create("Frame", {
        Name = "MainFrame",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = C.WindowBg,
        BackgroundTransparency = T.Window,
        ClipsDescendants = true,
        Parent = wrapper,
    })
    addCorner(mainFrame, R.Window)
    local rimStroke = addStroke(mainFrame, C.RimTopLeft or C.BorderBright, 1.4, 0.16)
    create("UIGradient", {
        Rotation = 45,
        Color = G.RimStroke or G.AccentPurple,
        Parent = rimStroke,
    })
    create("UIGradient", {
        Rotation = 135,
        Color = G.WindowGlass,
        Parent = mainFrame,
    })

    local customBgAsset = resolveCustomAsset()

    local popupLayer = create("Frame", {
        Name = "PopupLayer",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ZIndex = 30,
        Parent = wrapper,
    })

    function Window:_closeActivePopup()
        if self._activeDropdownCloser then
            local fn = self._activeDropdownCloser
            self._activeDropdownCloser = nil
            pcall(fn)
        end
    end

    -- =========================================================================
    -- LEFT SIDEBAR (210px PC / 128px Mobile) - Transparent so 16px corners stay crisp
    -- =========================================================================
    local sidebarWidth = isMobile and 128 or 210
    local sidebar = create("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, sidebarWidth, 1, 0),
        BackgroundTransparency = 1,
        ZIndex = 2,
        Parent = mainFrame,
    })
    create("Frame", {
        Name = "SidebarBorder",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 14),
        Size = UDim2.new(0, 1, 1, -28),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0,
        Parent = sidebar,
    })

    -- Brand Header (Crown + ZEN HUB + MACRO PVP)
    local brandHeader = create("Frame", {
        Name = "BrandHeader",
        Size = UDim2.new(1, -1, 0, 56),
        BackgroundTransparency = 1,
        Parent = sidebar,
    })
    makeDraggable(brandHeader, wrapper, trackConn)

    local brandBadge = create("Frame", {
        Position = UDim2.new(0, 14, 0.5, -16),
        Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = Color3.fromHex("#1E1538"),
        BackgroundTransparency = 0.35,
        ClipsDescendants = true,
        Parent = brandHeader,
    })
    addCorner(brandBadge, R.Pill)
    addStroke(brandBadge, C.AccentGlow, 1, 0.4)
    if type(CROWN_ASSET_ID) == "string" and #CROWN_ASSET_ID > 0 then
        create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(20, 20),
            BackgroundTransparency = 1,
            Image = CROWN_ASSET_ID,
            ScaleType = Enum.ScaleType.Fit,
            Parent = brandBadge,
        })
    else
        createVectorIcon(brandBadge, "crown", C.AccentGlow, 18)
    end

    create("TextLabel", {
        Position = UDim2.new(0, 54, 0, 10),
        Size = UDim2.new(1, -62, 0, 18),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = "ZEN HUB",
        TextColor3 = C.TextPrimary,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = brandHeader,
    })

    create("TextLabel", {
        Position = UDim2.new(0, 54, 0, 28),
        Size = UDim2.new(1, -62, 0, 14),
        BackgroundTransparency = 1,
        Font = F.SemiBold,
        Text = "MACRO PVP",
        TextColor3 = C.AccentGlow,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = brandHeader,
    })

    create("Frame", {
        Position = UDim2.new(0, 12, 0, 55),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0,
        Parent = sidebar,
    })

    -- Tab Scroll Container (sized so all 7 tabs fit cleanly in 500px without clipping)
    local tabScroll = create("ScrollingFrame", {
        Name = "TabScroll",
        Position = UDim2.new(0, 0, 0, 60),
        Size = UDim2.new(1, -1, 1, -156),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = C.AccentLight,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = sidebar,
    }, {
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 4),
        }),
    })
    addPadding(tabScroll, 2, 10, 4, 10)

    -- Bottom Live Status Card ("Trạng Thái")
    local footerCard = create("Frame", {
        Name = "Footer",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 10, 1, -10),
        Size = UDim2.new(1, -21, 0, 80),
        BackgroundColor3 = C.CardBg,
        BackgroundTransparency = T.Card,
        Parent = sidebar,
    })
    addCorner(footerCard, R.Card)
    addStroke(footerCard, C.BorderBright, 1, 0.28)
    addTopGloss(footerCard, 0.84, 10)
    addPadding(footerCard, 8, 10, 8, 10)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
        Parent = footerCard,
    })

    create("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = "TRẠNG THÁI",
        TextColor3 = C.AccentGlow,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = footerCard,
    })

    local function makeFooterRow(order, leftText, rightColor)
        local row = create("Frame", {
            LayoutOrder = order,
            Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
            Parent = footerCard,
        })
        create("TextLabel", {
            Size = UDim2.new(0.45, 0, 1, 0),
            BackgroundTransparency = 1,
            Font = F.Medium,
            Text = leftText,
            TextColor3 = C.TextMuted,
            TextSize = 10.5,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = row,
        })
        local valLbl = create("TextLabel", {
            Position = UDim2.new(0.45, 0, 0, 0),
            Size = UDim2.new(0.55, 0, 1, 0),
            BackgroundTransparency = 1,
            Font = F.SemiBold,
            Text = "--",
            TextColor3 = rightColor or C.TextPrimary,
            TextSize = 10.5,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = row,
        })
        return valLbl
    end

    local pingLbl = makeFooterRow(1, "Ping", C.Cyan)
    local fpsLbl = makeFooterRow(2, "FPS", C.AccentGlow)
    local timeLbl = makeFooterRow(3, "Thời gian", C.TextPrimary)

    function Window:SetFooterInfo(info)
        if type(info) ~= "table" then
            return
        end
        for k, v in pairs(info) do
            self._footerOverrides[k] = v
        end
        if info.Ping ~= nil then
            pingLbl.Text = tostring(info.Ping) .. " ms"
        end
        if info.FPS ~= nil then
            fpsLbl.Text = tostring(info.FPS) .. " fps"
        end
        if info.SessionTime ~= nil then
            timeLbl.Text = tostring(info.SessionTime)
        end
    end

    -- =========================================================================
    -- RIGHT AREA (TopBar + SubTabBar + ContentArea)
    -- =========================================================================
    local rightArea = create("Frame", {
        Name = "RightArea",
        Position = UDim2.new(0, sidebarWidth, 0, 0),
        Size = UDim2.new(1, -sidebarWidth, 1, 0),
        BackgroundTransparency = 1,
        ZIndex = 2,
        Parent = mainFrame,
    })

    local topBar = create("Frame", {
        Name = "TopBar",
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundTransparency = 1,
        Parent = rightArea,
    })
    makeDraggable(topBar, wrapper, trackConn)

    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 12, 1, 0),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0,
        Parent = topBar,
    })

    -- User Profile Pill (hidden on compact Mobile to leave room for Search + Controls)
    local profilePill = create("Frame", {
        Name = "ProfilePill",
        Position = UDim2.new(0, 12, 0.5, -17),
        Size = UDim2.new(0, 164, 0, 34),
        BackgroundColor3 = C.CardBg,
        BackgroundTransparency = T.Card,
        Visible = not isMobile,
        Parent = topBar,
    })
    addCorner(profilePill, R.Pill)
    addStroke(profilePill, C.Border, 1, 0.3)

    local avatarImg = create("ImageLabel", {
        Position = UDim2.new(0, 4, 0.5, -14),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = C.AccentDark,
        Image = "",
        Parent = profilePill,
    })
    addCorner(avatarImg, R.Pill)
    addStroke(avatarImg, C.AccentLight, 1, 0.2)

    local avatarFallback = create("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = "Z",
        TextColor3 = C.TextPrimary,
        TextSize = 13,
        Parent = avatarImg,
    })

    local profileNameLbl = create("TextLabel", {
        Position = UDim2.new(0, 38, 0, 4),
        Size = UDim2.new(1, -46, 0, 15),
        BackgroundTransparency = 1,
        Font = F.SemiBold,
        Text = "Người chơi",
        TextColor3 = C.TextPrimary,
        TextSize = 11.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = profilePill,
    })

    local profileBountyLbl = create("TextLabel", {
        Position = UDim2.new(0, 38, 0, 18),
        Size = UDim2.new(1, -46, 0, 14),
        BackgroundTransparency = 1,
        Font = F.Medium,
        Text = "Truy nã: --",
        TextColor3 = C.Cyan,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = profilePill,
    })

    function Window:SetProfile(info)
        if type(info) ~= "table" then
            return
        end
        if info.Name then
            local nameStr = tostring(info.Name)
            profileNameLbl.Text = nameStr
            avatarFallback.Text = string.upper(string.sub(nameStr, 1, 1))
        end
        if info.Bounty ~= nil then
            profileBountyLbl.Text = "Truy nã: " .. tostring(info.Bounty)
        end
        if info.UserId then
            task.spawn(function()
                local ok, url = pcall(function()
                    return Players:GetUserThumbnailAsync(
                        tonumber(info.UserId),
                        Enum.ThumbnailType.HeadShot,
                        Enum.ThumbnailSize.Size100x100
                    )
                end)
                if ok and type(url) == "string" and #url > 0 and avatarImg and avatarImg.Parent then
                    avatarImg.Image = url
                    avatarFallback.Visible = false
                end
            end)
        end
    end

    local lp = Players.LocalPlayer
    if lp then
        Window:SetProfile({
            Name = lp.DisplayName or lp.Name,
            UserId = lp.UserId,
            Bounty = "0",
        })
    end

    -- Top-Right Action Buttons (Circular Glass Cluster: Eye, Gear, Minimize '-', Close 'X')
    local function makeTopBtn(xOffsetFromRight, bg, hoverBg, iconKey, iconColor, iconSize)
        local btn = create("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, xOffsetFromRight, 0.5, 0),
            Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = bg,
            BackgroundTransparency = 0.18,
            AutoButtonColor = false,
            Text = "",
            Parent = topBar,
        })
        addCorner(btn, R.Pill)
        local st = addStroke(btn, C.BorderBright, 1, 0.3)
        local iconCtrl = createVectorIcon(btn, iconKey, iconColor or C.TextPrimary, iconSize or 14)
        trackConn(btn.MouseEnter:Connect(function()
            safeTween(btn, ActiveTheme.Tweens.Liquid, { BackgroundColor3 = hoverBg, BackgroundTransparency = 0.05 }, "btnBg")
            safeTween(st, ActiveTheme.Tweens.Liquid, { Color = C.AccentGlow, Transparency = 0.1 }, "btnSt")
        end))
        trackConn(btn.MouseLeave:Connect(function()
            safeTween(btn, ActiveTheme.Tweens.Liquid, { BackgroundColor3 = bg, BackgroundTransparency = 0.18 }, "btnBg")
            safeTween(st, ActiveTheme.Tweens.Liquid, { Color = C.BorderBright, Transparency = 0.3 }, "btnSt")
        end))
        return btn, iconCtrl
    end

    local closeBtn, closeIconCtrl = makeTopBtn(-10, Color3.fromHex("#2B121B"), C.Danger, "close", C.Danger, 12)
    local minBtn, minIconCtrl = makeTopBtn(-42, C.CardBg, C.CardHoverBg, "minimize", C.TextSecondary, 13)
    local settingsBtn = makeTopBtn(-74, C.CardBg, C.CardHoverBg, "settings", C.TextSecondary, 14)
    local hideBtn = makeTopBtn(-106, C.CardBg, C.CardHoverBg, "eye", C.TextSecondary, 15)

    trackConn(closeBtn.MouseEnter:Connect(function()
        closeIconCtrl:SetColor(C.TextPrimary)
    end))
    trackConn(closeBtn.MouseLeave:Connect(function()
        closeIconCtrl:SetColor(C.Danger)
    end))

    trackConn(closeBtn.MouseButton1Click:Connect(function()
        if isMobile then
            -- On Mobile, hide menu instead of accidentally unloading the script; Unload is in Giao Diện tab
            Window:SetVisible(false)
            ZenUI:Notify("ZEN HUB", "Đã ẩn menu! Nhấn nút tròn để mở lại.", 3)
            return
        end
        if type(onUnload) == "function" then
            onUnload()
        else
            Window:Destroy()
        end
    end))

    trackConn(hideBtn.MouseButton1Click:Connect(function()
        Window:Toggle()
    end))

    -- Sub-Tabs Bar & Content Area (declared before minimize handler)
    local subTabBar = create("Frame", {
        Name = "SubTabBar",
        Position = UDim2.new(0, 0, 0, 56),
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = C.TopBarBg,
        BackgroundTransparency = 0.25,
        Visible = false,
        Parent = rightArea,
    })
    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0,
        Parent = subTabBar,
    })

    local subTabHolder = create("Frame", {
        Size = UDim2.new(1, 0, 1, -2),
        BackgroundTransparency = 1,
        Parent = subTabBar,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6),
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }),
    })
    addPadding(subTabHolder, 0, 14, 0, 14)

    local subTabUnderline = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 14, 1, 0),
        Size = UDim2.new(0, 0, 0, 2),
        BackgroundColor3 = C.Cyan,
        BorderSizePixel = 0,
        Visible = false,
        Parent = subTabBar,
    }, {
        create("UIGradient", { Color = G.AccentCyan }),
    })

    local contentArea = create("Frame", {
        Name = "ContentArea",
        Position = UDim2.new(0, 0, 0, 56),
        Size = UDim2.new(1, 0, 1, -56),
        BackgroundTransparency = 1,
        Parent = rightArea,
    })

    -- Minimize toggle
    trackConn(minBtn.MouseButton1Click:Connect(function()
        Window:_closeActivePopup()
        Window.Minimized = not Window.Minimized
        if minIconCtrl and minIconCtrl.Frame then
            minIconCtrl.Frame:Destroy()
        end
        minIconCtrl = createVectorIcon(minBtn, Window.Minimized and "plus" or "minimize", C.TextSecondary, 13)
        if Window.Minimized then
            expandedSize = wrapper.Size
            sidebar.Visible = false
            contentArea.Visible = false
            subTabBar.Visible = false
            rightArea.Position = UDim2.new(0, 0, 0, 0)
            rightArea.Size = UDim2.new(1, 0, 1, 0)
            safeTween(wrapper, ActiveTheme.Tweens.Smooth, {
                Size = UDim2.fromOffset(expandedSize.X.Offset, 56),
            }, "winMin")
        else
            safeTween(wrapper, ActiveTheme.Tweens.Smooth, {
                Size = expandedSize,
            }, "winMin")
            rightArea.Position = UDim2.new(0, sidebarWidth, 0, 0)
            rightArea.Size = UDim2.new(1, -sidebarWidth, 1, 0)
            sidebar.Visible = true
            contentArea.Visible = true
            if Window.ActiveTab and #Window.ActiveTab._subTabs > 0 then
                subTabBar.Visible = true
            end
        end
    end))

    -- Bottom-Right Resize Grip (↘)
    local resizeGrip = create("TextButton", {
        Name = "ResizeGrip",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -4, 1, -4),
        Size = UDim2.fromOffset(22, 22),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 35,
        Parent = wrapper,
    })
    local resizeIcon = createVectorIcon(resizeGrip, "resize", C.TextMuted, 13)
    trackConn(resizeGrip.MouseEnter:Connect(function()
        resizeIcon:SetColor(C.Cyan)
    end))
    trackConn(resizeGrip.MouseLeave:Connect(function()
        resizeIcon:SetColor(C.TextMuted)
    end))

    local resizing = false
    local resizeStartPos = nil
    local resizeStartSize = nil
    local minSizeVec = isMobile and Vector2.new(320, 260) or Vector2.new(640, 420)
    local maxSizeVec = Vector2.new(1280, 800)

    trackConn(resizeGrip.InputBegan:Connect(function(input)
        if Window.Minimized then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing = true
            resizeStartPos = input.Position
            resizeStartSize = Vector2.new(wrapper.AbsoluteSize.X, wrapper.AbsoluteSize.Y)
        end
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not resizing then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local maxW = math.min(maxSizeVec.X, math.max(minSizeVec.X, math.floor(curVp.X - 16)))
            local maxH = math.min(maxSizeVec.Y, math.max(minSizeVec.Y, math.floor(curVp.Y - 16)))
            local delta = input.Position - resizeStartPos
            local newW = math.clamp(math.floor(resizeStartSize.X + delta.X + 0.5), minSizeVec.X, maxW)
            local newH = math.clamp(math.floor(resizeStartSize.Y + delta.Y + 0.5), minSizeVec.Y, maxH)
            expandedSize = UDim2.fromOffset(newW, newH)
            wrapper.Size = expandedSize
        end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing = false
        end
    end))

    -- Settings Popover
    local settingsOpen = false
    local settingsPopover = create("Frame", {
        Name = "SettingsPopover",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 62),
        Size = UDim2.fromOffset(220, 148),
        BackgroundColor3 = C.PopupBg,
        BackgroundTransparency = T.Popup,
        Visible = false,
        ZIndex = 35,
        Parent = popupLayer,
    })
    addCorner(settingsPopover, R.Card)
    addStroke(settingsPopover, C.BorderBright, 1, 0.15)
    addPadding(settingsPopover, 12, 12, 12, 12)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = settingsPopover,
    })

    create("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = "Cài đặt Menu",
        TextColor3 = C.TextPrimary,
        TextSize = 12.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 36,
        Parent = settingsPopover,
    })

    local glassEnabled = true
    local glassBtn = create("TextButton", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = C.CardBg,
        AutoButtonColor = false,
        Font = F.Medium,
        Text = "Kính mờ (Glass): BẬT",
        TextColor3 = C.Cyan,
        TextSize = 11.5,
        ZIndex = 36,
        Parent = settingsPopover,
    })
    addCorner(glassBtn, R.Small)
    addStroke(glassBtn, C.Border, 1, 0.3)
    trackConn(glassBtn.MouseButton1Click:Connect(function()
        glassEnabled = not glassEnabled
        mainFrame.BackgroundTransparency = glassEnabled and T.Window or 0
        glassBtn.Text = glassEnabled and "Kính mờ (Glass): BẬT" or "Kính mờ (Glass): TẮT"
    end))

    local scaleValues = { 0.85, 1.0, 1.15 }
    local scaleIdx = 2
    local scaleBtn = create("TextButton", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = C.CardBg,
        AutoButtonColor = false,
        Font = F.Medium,
        Text = "Tỉ lệ UI: 100%",
        TextColor3 = C.TextPrimary,
        TextSize = 11.5,
        ZIndex = 36,
        Parent = settingsPopover,
    })
    addCorner(scaleBtn, R.Small)
    addStroke(scaleBtn, C.Border, 1, 0.3)
    trackConn(scaleBtn.MouseButton1Click:Connect(function()
        scaleIdx = (scaleIdx % #scaleValues) + 1
        targetScale = scaleValues[scaleIdx]
        safeTween(uiScale, ActiveTheme.Tweens.Fast, { Scale = targetScale }, "winScale")
        scaleBtn.Text = string.format("Tỉ lệ UI: %d%%", math.floor(targetScale * 100 + 0.5))
    end))

    create("TextLabel", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Font = F.Regular,
        Text = "Phím ẩn/hiện: Ctrl / RightShift",
        TextColor3 = C.TextMuted,
        TextSize = 10.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 36,
        Parent = settingsPopover,
    })

    trackConn(settingsBtn.MouseButton1Click:Connect(function()
        if type(onSettings) == "function" then
            onSettings()
            return
        end
        Window:_closeActivePopup()
        settingsOpen = not settingsOpen
        settingsPopover.Visible = settingsOpen
    end))

    -- Live Search Bar (flex middle between ProfilePill [12..176] and 4 circular buttons [-134..0])
    local searchBoxFrame = create("Frame", {
        Name = "SearchBar",
        Position = UDim2.new(0, isMobile and 10 or 186, 0.5, -16),
        Size = UDim2.new(1, isMobile and -154 or -330, 0, 32),
        BackgroundColor3 = C.InputBg,
        BackgroundTransparency = 0.14,
        Visible = (not isMobile) or (winSize.X.Offset >= 400),
        Parent = topBar,
    })
    addCorner(searchBoxFrame, R.Pill)
    local searchStroke = addStroke(searchBoxFrame, C.Border, 1, 0.25)

    local searchIconWrap = create("Frame", {
        Position = UDim2.new(0, 10, 0.5, -8),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        Parent = searchBoxFrame,
    })
    createVectorIcon(searchIconWrap, "search", C.TextMuted, 13)

    local searchInput = create("TextBox", {
        Position = UDim2.new(0, 30, 0, 0),
        Size = UDim2.new(1, -56, 1, 0),
        BackgroundTransparency = 1,
        Font = F.Regular,
        PlaceholderText = "Tìm tính năng...",
        PlaceholderColor3 = C.TextMuted,
        Text = "",
        TextColor3 = C.TextPrimary,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        Parent = searchBoxFrame,
    })

    local clearSearchBtn = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1,
        Font = F.Bold,
        Text = "×",
        TextColor3 = C.TextMuted,
        TextSize = 14,
        Visible = false,
        Parent = searchBoxFrame,
    })

    trackConn(searchInput.Focused:Connect(function()
        safeTween(searchStroke, ActiveTheme.Tweens.Fast, { Color = C.Cyan, Transparency = 0 }, "searchSt")
    end))
    trackConn(searchInput.FocusLost:Connect(function()
        safeTween(searchStroke, ActiveTheme.Tweens.Fast, { Color = C.Border, Transparency = T.Border }, "searchSt")
    end))

    -- Search Filter Logic
    local function applySearchFilter(query)
        local q = string.lower((query or ""):gsub("^%s+", ""):gsub("%s+$", ""))
        clearSearchBtn.Visible = (#q > 0)

        local tab = Window.ActiveTab
        if not tab then
            return
        end
        local activeContainer = tab._activeSubTab or tab
        if not activeContainer or not activeContainer._elements then
            return
        end

        if #q == 0 then
            for _, entry in ipairs(activeContainer._elements) do
                if entry.Frame and entry.Frame.Parent then
                    entry.Frame.Visible = true
                end
            end
            return
        end

        local currentSection = nil
        local sectionHasMatch = false
        for _, entry in ipairs(activeContainer._elements) do
            if entry.IsSection then
                if currentSection and currentSection.Frame then
                    currentSection.Frame.Visible = sectionHasMatch
                end
                currentSection = entry
                sectionHasMatch = false
                if string.find(entry.SearchText, q, 1, true) then
                    sectionHasMatch = true
                end
            elseif entry.IsDivider then
                if entry.Frame then
                    entry.Frame.Visible = false
                end
            else
                local matched = string.find(entry.SearchText or "", q, 1, true) ~= nil
                if entry.Frame then
                    entry.Frame.Visible = matched
                end
                if matched then
                    sectionHasMatch = true
                end
            end
        end
        if currentSection and currentSection.Frame then
            currentSection.Frame.Visible = sectionHasMatch
        end
    end

    trackConn(searchInput:GetPropertyChangedSignal("Text"):Connect(function()
        applySearchFilter(searchInput.Text)
    end))
    trackConn(clearSearchBtn.MouseButton1Click:Connect(function()
        searchInput.Text = ""
    end))

    -- =========================================================================
    -- CONTROL ICON BADGE HELPER
    -- =========================================================================
    local function makeRowIcon(parent, iconKey, accentColor)
        local badge = create("Frame", {
            Position = UDim2.new(0, 12, 0.5, -13),
            Size = UDim2.fromOffset(26, 26),
            BackgroundColor3 = C.BadgeBg,
            Parent = parent,
        })
        addCorner(badge, R.Small)
        addStroke(badge, C.Border, 1, 0.35)
        createVectorIcon(badge, iconKey, accentColor or C.AccentGlow, 14)
        return badge
    end

    -- =========================================================================
    -- CONTAINER BUILDER (shared by Tab and SubTab)
    -- =========================================================================
    local function attachElementMethods(containerObj, scrollFrame)
        containerObj._elements = {}
        containerObj._scroll = scrollFrame

        local function registerElement(frame, searchText, isSection, isDivider)
            table.insert(containerObj._elements, {
                Frame = frame,
                SearchText = string.lower(tostring(searchText or "")),
                IsSection = isSection == true,
                IsDivider = isDivider == true,
            })
        end

        function containerObj:GetContainer()
            return scrollFrame
        end

        function containerObj:ClearDynamicCards()
            for i = #containerObj._elements, 1, -1 do
                local entry = containerObj._elements[i]
                if entry.Frame and entry.Frame:GetAttribute("ZenDynamic") then
                    entry.Frame:Destroy()
                    table.remove(containerObj._elements, i)
                end
            end
            if scrollFrame and scrollFrame.Parent then
                for _, child in ipairs(scrollFrame:GetChildren()) do
                    if child:GetAttribute("ZenDynamic") then
                        child:Destroy()
                    end
                end
            end
        end

        -- Section Header
        function containerObj:AddSection(title)
            local sec = create("Frame", {
                Name = "Section",
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundTransparency = 1,
                Parent = scrollFrame,
            })
            create("Frame", {
                Position = UDim2.new(0, 0, 0.5, -6),
                Size = UDim2.fromOffset(3, 12),
                BackgroundColor3 = C.Cyan,
                BorderSizePixel = 0,
                Parent = sec,
            }, {
                create("UIGradient", { Rotation = 90, Color = G.AccentCyan }),
            })
            local lbl = create("TextLabel", {
                Position = UDim2.new(0, 10, 0, 0),
                Size = UDim2.new(1, -10, 1, 0),
                BackgroundTransparency = 1,
                Font = F.Bold,
                Text = string.upper(tostring(title or "SECTION")),
                TextColor3 = C.TextSecondary,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = sec,
            })
            registerElement(sec, title, true, false)
            return {
                Frame = sec,
                SetText = function(_, txt) lbl.Text = string.upper(tostring(txt or "")) end,
                Destroy = function() sec:Destroy() end,
            }
        end
        containerObj.Section = containerObj.AddSection

        -- Divider
        function containerObj:AddDivider()
            local div = create("Frame", {
                Name = "Divider",
                Size = UDim2.new(1, 0, 0, 1),
                BackgroundColor3 = C.Divider,
                BorderSizePixel = 0,
                Parent = scrollFrame,
            })
            registerElement(div, "", false, true)
            return { Frame = div, Destroy = function() div:Destroy() end }
        end
        containerObj.Divider = containerObj.AddDivider

        -- Label
        function containerObj:AddLabel(text)
            local lblFrame = create("Frame", {
                Name = "LabelCard",
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Parent = scrollFrame,
            })
            addPadding(lblFrame, 2, 4, 2, 4)
            local lbl = create("TextLabel", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Font = F.Medium,
                Text = tostring(text or ""),
                TextColor3 = C.TextSecondary,
                TextSize = 12,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = lblFrame,
            })
            registerElement(lblFrame, text)
            local obj = { Frame = lblFrame }
            function obj:SetText(txt) lbl.Text = tostring(txt or "") end
            function obj:Set(txt) lbl.Text = tostring(txt or "") end
            function obj:Destroy() lblFrame:Destroy() end
            return obj
        end
        containerObj.Label = containerObj.AddLabel

        -- Status Banner Card (Paragraph) with right watermark icon
        function containerObj:AddParagraph(titleOrOpts, desc)
            local title = titleOrOpts
            local body = desc
            local iconGlyph = "⚡"
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or ""
                body = titleOrOpts.Desc or titleOrOpts.Content or ""
                iconGlyph = titleOrOpts.Icon or "⚡"
            end
            title = tostring(title or "")
            body = tostring(body or "")

            local card = create("Frame", {
                Name = "ParagraphCard",
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                ClipsDescendants = true,
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            addStroke(card, C.BorderBright, 1, 0.25)
            create("UIGradient", {
                Rotation = 15,
                Color = G.BannerCard,
                Parent = card,
            })

            -- Right watermark icon
            local watermarkWrap = create("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -14, 0.5, 0),
                Size = UDim2.fromOffset(36, 36),
                BackgroundTransparency = 1,
                Parent = card,
            })
            createVectorIcon(watermarkWrap, resolveIconKey(iconGlyph, "combo", title), C.AccentGlow, 30, 0.78)

            local textWrap = create("Frame", {
                Size = UDim2.new(1, -44, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Parent = card,
            }, {
                create("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 4),
                }),
            })
            addPadding(textWrap, 11, 12, 11, 14)

            local titleLbl = create("TextLabel", {
                LayoutOrder = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.Cyan,
                TextSize = 12.5,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = textWrap,
            })

            local descLbl = create("TextLabel", {
                LayoutOrder = 2,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Font = F.Regular,
                Text = body,
                TextColor3 = C.TextSecondary,
                TextSize = 11.5,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = (#body > 0),
                Parent = textWrap,
            })

            registerElement(card, title .. " " .. body)

            local obj = { Frame = card }
            function obj:Update(newTitle, newDesc)
                if newTitle ~= nil then
                    titleLbl.Text = tostring(newTitle)
                end
                if newDesc ~= nil then
                    local d = tostring(newDesc)
                    descLbl.Text = d
                    descLbl.Visible = (#d > 0)
                end
            end
            function obj:SetTitle(newTitle)
                titleLbl.Text = tostring(newTitle or "")
            end
            function obj:SetDesc(newDesc)
                local d = tostring(newDesc or "")
                descLbl.Text = d
                descLbl.Visible = (#d > 0)
            end
            function obj:SetText(fullText)
                local str = tostring(fullText or "")
                local t, d = str:match("^([^\n]+)\n(.*)$")
                if t then
                    self:Update(t, d)
                else
                    self:Update(str, "")
                end
            end
            function obj:Destroy()
                card:Destroy()
            end
            return obj
        end
        containerObj.Paragraph = containerObj.AddParagraph
        containerObj.AddStatusCard = containerObj.AddParagraph
        containerObj.StatusCard = containerObj.AddParagraph

        -- Full-Width Purple Button with left icon badge & top gloss
        function containerObj:AddButton(titleOrOpts, desc, callback)
            local title, body, cb = titleOrOpts, desc, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or titleOrOpts.Text or "Button"
                body = titleOrOpts.Desc or ""
                cb = titleOrOpts.Callback
            elseif type(desc) == "function" then
                cb = desc
                body = ""
            end
            title = tostring(title or "Button")
            body = tostring(body or "")

            local btn = create("TextButton", {
                Name = "ButtonCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 48 or 38),
                BackgroundColor3 = C.Accent,
                BackgroundTransparency = 0.12,
                AutoButtonColor = false,
                Text = "",
                Parent = scrollFrame,
            })
            addCorner(btn, R.Card)
            local st = addStroke(btn, C.AccentLight, 1, 0.25)
            create("UIGradient", {
                Rotation = 0,
                Color = G.AccentPurple,
                Parent = btn,
            })
            addTopGloss(btn, 0.72, 10)

            makeRowIcon(btn, resolveIconKey(nil, "button", title), C.Cyan)

            local titleLbl = create("TextLabel", {
                Position = UDim2.new(0, 46, 0, #body > 0 and 7 or 0),
                Size = UDim2.new(1, -60, 0, #body > 0 and 18 or 38),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = btn,
            })

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 26),
                    Size = UDim2.new(1, -60, 0, 14),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = Color3.fromHex("#E9D5FF"),
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = btn,
                })
            end

            trackConn(btn.MouseEnter:Connect(function()
                safeTween(btn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 0 }, "btnHover")
                safeTween(st, ActiveTheme.Tweens.Fast, { Color = C.Cyan, Transparency = 0.1 }, "btnSt")
            end))
            trackConn(btn.MouseLeave:Connect(function()
                safeTween(btn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 0.08 }, "btnHover")
                safeTween(st, ActiveTheme.Tweens.Fast, { Color = C.AccentLight, Transparency = 0.3 }, "btnSt")
            end))
            trackConn(btn.MouseButton1Click:Connect(function()
                if type(cb) == "function" then
                    cb()
                end
            end))

            registerElement(btn, title .. " " .. body)
            local obj = { Frame = btn }
            function obj:SetText(txt) titleLbl.Text = tostring(txt or "") end
            function obj:SetCallback(fn) cb = fn end
            function obj:Destroy() btn:Destroy() end
            return obj
        end
        containerObj.Button = containerObj.AddButton

        -- 2-Column Horizontal Dual-Button Row (50/50 Scale width + UIListLayout)
        function containerObj:AddDualButtons(optsOrLeft, rightOpt)
            local leftCfg = type(optsOrLeft) == "table" and (optsOrLeft.Left or optsOrLeft[1] or optsOrLeft) or {}
            local rightCfg = type(optsOrLeft) == "table" and (optsOrLeft.Right or optsOrLeft[2] or rightOpt) or (rightOpt or {})

            local row = create("Frame", {
                Name = "DualButtonsRow",
                Size = UDim2.new(1, 0, 0, 40),
                BackgroundTransparency = 1,
                Parent = scrollFrame,
            }, {
                create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    VerticalAlignment = Enum.VerticalAlignment.Center,
                    Padding = UDim.new(0, 8),
                }),
            })

            local function makeHalfBtn(order, cfg, gradSeq)
                local txt = tostring((type(cfg) == "table" and (cfg.Text or cfg.Title)) or "Button")
                local cb = type(cfg) == "table" and cfg.Callback or nil

                local btn = create("TextButton", {
                    LayoutOrder = order,
                    Size = UDim2.new(0.5, -4, 1, 0),
                    BackgroundColor3 = C.Accent,
                    BackgroundTransparency = 0.12,
                    AutoButtonColor = false,
                    Text = "",
                    Parent = row,
                })
                addCorner(btn, R.Card)
                local st = addStroke(btn, C.AccentLight, 1, 0.25)
                create("UIGradient", { Rotation = 0, Color = gradSeq, Parent = btn })
                addTopGloss(btn, 0.72, 10)
                makeRowIcon(btn, resolveIconKey(nil, "button", txt), C.Cyan)

                local lbl = create("TextLabel", {
                    Position = UDim2.new(0, 44, 0, 0),
                    Size = UDim2.new(1, -52, 1, 0),
                    BackgroundTransparency = 1,
                    Font = F.SemiBold,
                    Text = txt,
                    TextColor3 = C.TextPrimary,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = btn,
                })

                trackConn(btn.MouseEnter:Connect(function()
                    safeTween(btn, ActiveTheme.Tweens.Liquid, { BackgroundTransparency = 0 }, "dualHv")
                    safeTween(st, ActiveTheme.Tweens.Liquid, { Color = C.Cyan, Transparency = 0.08 }, "dualSt")
                end))
                trackConn(btn.MouseLeave:Connect(function()
                    safeTween(btn, ActiveTheme.Tweens.Liquid, { BackgroundTransparency = 0.12 }, "dualHv")
                    safeTween(st, ActiveTheme.Tweens.Liquid, { Color = C.AccentLight, Transparency = 0.25 }, "dualSt")
                end))
                trackConn(btn.MouseButton1Click:Connect(function()
                    if type(cb) == "function" then
                        cb()
                    end
                end))

                return {
                    Frame = btn,
                    SetText = function(_, t) lbl.Text = tostring(t or "") end,
                    SetCallback = function(_, fn) cb = fn end,
                }, txt
            end

            local leftObj, leftTxt = makeHalfBtn(1, leftCfg, G.AccentPurple)
            local rightObj, rightTxt = makeHalfBtn(2, rightCfg, G.AccentViolet or G.AccentPurple)
            registerElement(row, leftTxt .. " " .. rightTxt)

            return {
                Frame = row,
                Left = leftObj,
                Right = rightObj,
                Destroy = function() row:Destroy() end,
            }
        end
        containerObj.DualButtons = containerObj.AddDualButtons

        -- Pill Toggle with Left Icon Badge + Title + Desc
        function containerObj:AddToggle(titleOrOpts, desc, defaultVal, callback)
            local title, body, def, cb = titleOrOpts, desc, defaultVal, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or "Toggle"
                body = titleOrOpts.Desc or ""
                def = titleOrOpts.Default
                cb = titleOrOpts.Callback
            end
            title = tostring(title or "Toggle")
            body = tostring(body or "")
            local state = (def == true)

            local card = create("TextButton", {
                Name = "ToggleCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 52 or 42),
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                AutoButtonColor = false,
                Text = "",
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            local st = addStroke(card, C.Border, 1, 0.3)

            makeRowIcon(card, resolveIconKey(nil, "toggle", title), state and C.Cyan or C.AccentGlow)

            create("TextLabel", {
                Position = UDim2.new(0, 46, 0, #body > 0 and 8 or 0),
                Size = UDim2.new(1, -108, 0, #body > 0 and 18 or 42),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 27),
                    Size = UDim2.new(1, -108, 0, 15),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = C.TextSecondary,
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = card,
                })
            end

            local pill = create("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.fromOffset(44, 22),
                BackgroundColor3 = state and C.Accent or C.ToggleOff,
                Parent = card,
            })
            addCorner(pill, R.Pill)
            local pillStroke = addStroke(pill, state and C.AccentLight or C.Border, 1, 0.2)

            local knob = create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                Size = UDim2.fromOffset(16, 16),
                BackgroundColor3 = C.Knob,
                Parent = pill,
            })
            addCorner(knob, R.Pill)

            trackConn(card.MouseEnter:Connect(function()
                safeTween(card, ActiveTheme.Tweens.Fast, { BackgroundColor3 = C.CardHoverBg }, "cardHover")
                safeTween(st, ActiveTheme.Tweens.Fast, { Color = C.BorderBright }, "cardSt")
            end))
            trackConn(card.MouseLeave:Connect(function()
                safeTween(card, ActiveTheme.Tweens.Fast, { BackgroundColor3 = C.CardBg }, "cardHover")
                safeTween(st, ActiveTheme.Tweens.Fast, { Color = C.Border }, "cardSt")
            end))

            local listeners = {}
            local obj = { Frame = card, Value = state }

            local function applyVisual(val)
                safeTween(pill, ActiveTheme.Tweens.Fast, { BackgroundColor3 = val and C.Accent or C.ToggleOff }, "pillBg")
                safeTween(pillStroke, ActiveTheme.Tweens.Fast, { Color = val and C.AccentLight or C.Border }, "pillSt")
                safeTween(knob, ActiveTheme.Tweens.Fast, {
                    Position = val and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                }, "knobPos")
            end

            function obj:Set(val, silent)
                local b = (val == true)
                state = b
                self.Value = b
                applyVisual(b)
                if not silent then
                    if type(cb) == "function" then
                        cb(b)
                    end
                    for _, fn in ipairs(listeners) do
                        fn(b)
                    end
                end
            end
            obj.SetValue = obj.Set

            function obj:OnChanged(fn)
                if type(fn) == "function" then
                    table.insert(listeners, fn)
                end
            end
            function obj:Destroy() card:Destroy() end

            trackConn(card.MouseButton1Click:Connect(function()
                obj:Set(not state)
            end))

            registerElement(card, title .. " " .. body)
            return obj
        end
        containerObj.Toggle = containerObj.AddToggle

        -- Slider with Left Icon Badge + Right Cyan Numeric Box
        function containerObj:AddSlider(titleOrOpts, desc, minVal, maxVal, defaultVal, step, callback)
            local title, body, minV, maxV, defV, stp, cb = titleOrOpts, desc, minVal, maxVal, defaultVal, step, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or "Slider"
                body = titleOrOpts.Desc or ""
                minV = titleOrOpts.Min
                maxV = titleOrOpts.Max
                defV = titleOrOpts.Default
                stp = titleOrOpts.Step
                cb = titleOrOpts.Callback
            end
            title = tostring(title or "Slider")
            body = tostring(body or "")
            minV = tonumber(minV) or 0
            maxV = tonumber(maxV) or 100
            stp = tonumber(stp) or 1
            local curVal = math.clamp(tonumber(defV) or minV, minV, maxV)

            local function roundStep(v)
                local snapped = minV + math.floor(((v - minV) / stp) + 0.5) * stp
                snapped = math.clamp(snapped, minV, maxV)
                if stp < 1 then
                    local mult = 10 ^ (stp < 0.1 and 2 or 1)
                    snapped = math.floor(snapped * mult + 0.5) / mult
                end
                return snapped
            end

            local function formatNum(v)
                if stp >= 1 then
                    return tostring(math.floor(v + 0.5))
                elseif stp >= 0.1 then
                    return string.format("%.1f", v)
                else
                    return string.format("%.2f", v)
                end
            end

            local card = create("Frame", {
                Name = "SliderCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 64 or 54),
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            addStroke(card, C.Border, 1, 0.3)

            makeRowIcon(card, resolveIconKey(nil, "slider", title), C.Cyan)

            create("TextLabel", {
                Position = UDim2.new(0, 46, 0, 8),
                Size = UDim2.new(1, -120, 0, 16),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })

            local valBadge = create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -12, 0, 7),
                Size = UDim2.fromOffset(58, 20),
                BackgroundColor3 = C.InputBg,
                Font = F.Bold,
                Text = formatNum(curVal),
                TextColor3 = C.Cyan,
                TextSize = 11,
                Parent = card,
            })
            addCorner(valBadge, R.Small)
            addStroke(valBadge, C.BorderBright, 1, 0.3)

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 25),
                    Size = UDim2.new(1, -120, 0, 13),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = C.TextSecondary,
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = card,
                })
            end

            local trackY = #body > 0 and 46 or 36
            local track = create("Frame", {
                Position = UDim2.new(0, 46, 0, trackY),
                Size = UDim2.new(1, -58, 0, 6),
                BackgroundColor3 = C.ToggleOff,
                Parent = card,
            })
            addCorner(track, R.Pill)

            local initAlpha = (maxV > minV) and ((curVal - minV) / (maxV - minV)) or 0
            local fill = create("Frame", {
                Size = UDim2.new(initAlpha, 0, 1, 0),
                BackgroundColor3 = C.AccentLight,
                Parent = track,
            }, {
                create("UIGradient", { Color = G.AccentCyan }),
            })
            addCorner(fill, R.Pill)

            local thumb = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(initAlpha, 0, 0.5, 0),
                Size = UDim2.fromOffset(14, 14),
                BackgroundColor3 = C.Knob,
                Parent = track,
            })
            addCorner(thumb, R.Pill)
            addStroke(thumb, C.Cyan, 1.5, 0.1)

            local listeners = {}
            local obj = { Frame = card, Value = curVal }

            function obj:Set(v, silent)
                local nv = roundStep(tonumber(v) or minV)
                curVal = nv
                self.Value = nv
                local alpha = (maxV > minV) and ((nv - minV) / (maxV - minV)) or 0
                fill.Size = UDim2.new(alpha, 0, 1, 0)
                thumb.Position = UDim2.new(alpha, 0, 0.5, 0)
                valBadge.Text = formatNum(nv)
                if not silent then
                    if type(cb) == "function" then
                        cb(nv)
                    end
                    for _, fn in ipairs(listeners) do
                        fn(nv)
                    end
                end
            end
            obj.SetValue = obj.Set
            function obj:OnChanged(fn)
                if type(fn) == "function" then table.insert(listeners, fn) end
            end
            function obj:Destroy() card:Destroy() end

            local sliding = false
            local function updateFromInput(pos)
                local absX = track.AbsolutePosition.X
                local absW = math.max(1, track.AbsoluteSize.X)
                local alpha = math.clamp((pos.X - absX) / absW, 0, 1)
                local raw = minV + alpha * (maxV - minV)
                local snapped = roundStep(raw)
                if snapped ~= curVal then
                    obj:Set(snapped)
                end
            end

            trackConn(track.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    sliding = true
                    updateFromInput(input.Position)
                end
            end))
            trackConn(UserInputService.InputChanged:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                    updateFromInput(input.Position)
                end
            end))
            trackConn(UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    sliding = false
                end
            end))

            registerElement(card, title .. " " .. body)
            return obj
        end
        containerObj.Slider = containerObj.AddSlider

        -- Dropdown with :Refresh(opts) and :Set(val)
        function containerObj:AddDropdown(titleOrOpts, desc, values, defaultVal, callback)
            local title, body, optsList, defVal, cb = titleOrOpts, desc, values, defaultVal, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or "Dropdown"
                body = titleOrOpts.Desc or ""
                optsList = titleOrOpts.Values or titleOrOpts.Options or {}
                defVal = titleOrOpts.Default
                cb = titleOrOpts.Callback
            end
            title = tostring(title or "Dropdown")
            body = tostring(body or "")
            optsList = copyTable(optsList or {})
            local selected = defVal
            if selected == nil and #optsList > 0 then
                selected = optsList[1]
            end

            local card = create("Frame", {
                Name = "DropdownCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 54 or 44),
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            addStroke(card, C.Border, 1, 0.3)

            makeRowIcon(card, resolveIconKey(nil, "dropdown", title), C.AccentGlow)

            create("TextLabel", {
                Position = UDim2.new(0, 46, 0, #body > 0 and 8 or 0),
                Size = UDim2.new(0.50, -46, 0, #body > 0 and 18 or 44),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 27),
                    Size = UDim2.new(0.50, -46, 0, 15),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = C.TextSecondary,
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = card,
                })
            end

            local dropBtn = create("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.new(0.46, 0, 0, 28),
                BackgroundColor3 = C.InputBg,
                AutoButtonColor = false,
                Text = "",
                Parent = card,
            })
            addCorner(dropBtn, R.Small)
            local dropStroke = addStroke(dropBtn, C.Border, 1, 0.25)

            local valLbl = create("TextLabel", {
                Position = UDim2.new(0, 10, 0, 0),
                Size = UDim2.new(1, -28, 1, 0),
                BackgroundTransparency = 1,
                Font = F.Medium,
                Text = selected ~= nil and tostring(selected) or "Chọn...",
                TextColor3 = C.TextPrimary,
                TextSize = 11.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = dropBtn,
            })

            local chevron = create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
                Font = F.Bold,
                Text = "▾",
                TextColor3 = C.Cyan,
                TextSize = 12,
                Parent = dropBtn,
            })

            local listeners = {}
            local obj = { Frame = card, Value = selected, Values = optsList }
            local menuFrame = nil

            local function closeMenu()
                if menuFrame and menuFrame.Parent then
                    menuFrame:Destroy()
                end
                menuFrame = nil
                chevron.Text = "▾"
                safeTween(dropStroke, ActiveTheme.Tweens.Fast, { Color = C.Border }, "dropSt")
            end

            function obj:Set(val, silent)
                selected = val
                self.Value = val
                valLbl.Text = val ~= nil and tostring(val) or "Chọn..."
                if not silent then
                    if type(cb) == "function" then
                        cb(val)
                    end
                    for _, fn in ipairs(listeners) do
                        fn(val)
                    end
                end
            end
            obj.SetValue = obj.Set

            function obj:Refresh(newOpts, keepCurrent)
                optsList = copyTable(newOpts or {})
                self.Values = optsList
                if not keepCurrent then
                    local found = false
                    for _, v in ipairs(optsList) do
                        if v == selected then
                            found = true
                            break
                        end
                    end
                    if not found then
                        selected = optsList[1]
                        self.Value = selected
                        valLbl.Text = selected ~= nil and tostring(selected) or "Chọn..."
                    end
                end
                if menuFrame then
                    closeMenu()
                end
            end

            function obj:OnChanged(fn)
                if type(fn) == "function" then table.insert(listeners, fn) end
            end
            function obj:Destroy()
                closeMenu()
                card:Destroy()
            end

            local function openMenu()
                Window:_closeActivePopup()
                settingsOpen = false
                settingsPopover.Visible = false

                local btnPos = dropBtn.AbsolutePosition - wrapper.AbsolutePosition
                local btnSize = dropBtn.AbsoluteSize
                local itemH = 26
                local maxH = math.min(180, math.max(1, #optsList) * (itemH + 2) + 8)

                local yPos = btnPos.Y + btnSize.Y + 4
                if yPos + maxH > wrapper.AbsoluteSize.Y - 8 then
                    yPos = math.max(8, btnPos.Y - maxH - 4)
                end

                menuFrame = create("ScrollingFrame", {
                    Name = "DropdownMenu",
                    Position = UDim2.fromOffset(btnPos.X, yPos),
                    Size = UDim2.fromOffset(btnSize.X, maxH),
                    BackgroundColor3 = C.PopupBg,
                    BackgroundTransparency = 0.02,
                    BorderSizePixel = 0,
                    ScrollBarThickness = 2,
                    ScrollBarImageColor3 = C.Accent,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ZIndex = 40,
                    Parent = popupLayer,
                }, {
                    create("UIListLayout", {
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, 2),
                    }),
                })
                addCorner(menuFrame, R.Small)
                addStroke(menuFrame, C.BorderBright, 1, 0.15)
                addPadding(menuFrame, 4, 4, 4, 4)

                for idx, opt in ipairs(optsList) do
                    local isSel = (opt == selected)
                    local optBtn = create("TextButton", {
                        LayoutOrder = idx,
                        Size = UDim2.new(1, 0, 0, itemH),
                        BackgroundColor3 = isSel and C.Accent or C.CardBg,
                        BackgroundTransparency = isSel and 0.15 or 0.4,
                        AutoButtonColor = false,
                        Font = isSel and F.SemiBold or F.Regular,
                        Text = "  " .. tostring(opt),
                        TextColor3 = isSel and C.TextPrimary or C.TextSecondary,
                        TextSize = 11.5,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 41,
                        Parent = menuFrame,
                    })
                    addCorner(optBtn, R.Small)
                    optBtn.MouseEnter:Connect(function()
                        if not isSel then
                            safeTween(optBtn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 0.1, TextColor3 = C.TextPrimary }, "optHv")
                        end
                    end)
                    optBtn.MouseLeave:Connect(function()
                        if not isSel then
                            safeTween(optBtn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 0.4, TextColor3 = C.TextSecondary }, "optHv")
                        end
                    end)
                    optBtn.MouseButton1Click:Connect(function()
                        obj:Set(opt)
                        closeMenu()
                        Window._activeDropdownCloser = nil
                    end)
                end

                chevron.Text = "▴"
                safeTween(dropStroke, ActiveTheme.Tweens.Fast, { Color = C.Cyan }, "dropSt")
                Window._activeDropdownCloser = closeMenu
            end

            trackConn(dropBtn.MouseButton1Click:Connect(function()
                if menuFrame then
                    closeMenu()
                    Window._activeDropdownCloser = nil
                else
                    openMenu()
                end
            end))

            registerElement(card, title .. " " .. body)
            return obj
        end
        containerObj.Dropdown = containerObj.AddDropdown

        -- Input Box
        function containerObj:AddInput(titleOrOpts, desc, placeholder, defaultVal, callback)
            local title, body, ph, def, cb = titleOrOpts, desc, placeholder, defaultVal, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or "Input"
                body = titleOrOpts.Desc or ""
                ph = titleOrOpts.Placeholder or ""
                def = titleOrOpts.Default or ""
                cb = titleOrOpts.Callback
            end
            title = tostring(title or "Input")
            body = tostring(body or "")
            ph = tostring(ph or "Nhập tại đây...")
            def = tostring(def or "")

            local card = create("Frame", {
                Name = "InputCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 54 or 44),
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            addStroke(card, C.Border, 1, 0.3)

            makeRowIcon(card, resolveIconKey(nil, "input", title), C.AccentGlow)

            create("TextLabel", {
                Position = UDim2.new(0, 46, 0, #body > 0 and 8 or 0),
                Size = UDim2.new(0.46, -46, 0, #body > 0 and 18 or 44),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 27),
                    Size = UDim2.new(0.46, -46, 0, 15),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = C.TextSecondary,
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = card,
                })
            end

            local boxWrap = create("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.new(0.5, 0, 0, 28),
                BackgroundColor3 = C.InputBg,
                Parent = card,
            })
            addCorner(boxWrap, R.Small)
            local boxStroke = addStroke(boxWrap, C.Border, 1, 0.25)

            local tb = create("TextBox", {
                Position = UDim2.new(0, 8, 0, 0),
                Size = UDim2.new(1, -16, 1, 0),
                BackgroundTransparency = 1,
                Font = F.Regular,
                PlaceholderText = ph,
                PlaceholderColor3 = C.TextMuted,
                Text = def,
                TextColor3 = C.TextPrimary,
                TextSize = 11.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
                Parent = boxWrap,
            })

            local listeners = {}
            local obj = { Frame = card, Value = def }

            function obj:Set(val, silent)
                local s = tostring(val or "")
                self.Value = s
                tb.Text = s
                if not silent then
                    if type(cb) == "function" then cb(s) end
                    for _, fn in ipairs(listeners) do fn(s) end
                end
            end
            obj.SetValue = obj.Set
            function obj:OnChanged(fn)
                if type(fn) == "function" then table.insert(listeners, fn) end
            end
            function obj:Destroy() card:Destroy() end

            trackConn(tb.Focused:Connect(function()
                safeTween(boxStroke, ActiveTheme.Tweens.Fast, { Color = C.Cyan, Transparency = 0 }, "inpSt")
            end))
            trackConn(tb.FocusLost:Connect(function()
                safeTween(boxStroke, ActiveTheme.Tweens.Fast, { Color = C.Border, Transparency = 0.25 }, "inpSt")
                obj.Value = tb.Text
                if type(cb) == "function" then cb(tb.Text) end
                for _, fn in ipairs(listeners) do fn(tb.Text) end
            end))

            registerElement(card, title .. " " .. body)
            return obj
        end
        containerObj.Input = containerObj.AddInput

        -- Keybind
        function containerObj:AddKeybind(titleOrOpts, desc, defaultKey, callback)
            local title, body, defKey, cb = titleOrOpts, desc, defaultKey, callback
            if type(titleOrOpts) == "table" then
                title = titleOrOpts.Title or "Keybind"
                body = titleOrOpts.Desc or ""
                defKey = titleOrOpts.Default
                cb = titleOrOpts.Callback
            end
            title = tostring(title or "Keybind")
            body = tostring(body or "")
            local curKeyName = tostring(defKey or "Insert")
            local curKeyCode = resolveKeyCode(curKeyName)
            local listening = false

            local card = create("Frame", {
                Name = "KeybindCard",
                Size = UDim2.new(1, 0, 0, #body > 0 and 52 or 42),
                BackgroundColor3 = C.CardBg,
                BackgroundTransparency = T.Card,
                Parent = scrollFrame,
            })
            addCorner(card, R.Card)
            addStroke(card, C.Border, 1, 0.3)

            makeRowIcon(card, resolveIconKey(nil, "keybind", title), C.Cyan)

            create("TextLabel", {
                Position = UDim2.new(0, 46, 0, #body > 0 and 8 or 0),
                Size = UDim2.new(1, -148, 0, #body > 0 and 18 or 42),
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = title,
                TextColor3 = C.TextPrimary,
                TextSize = 12.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = card,
            })

            if #body > 0 then
                create("TextLabel", {
                    Position = UDim2.new(0, 46, 0, 27),
                    Size = UDim2.new(1, -148, 0, 15),
                    BackgroundTransparency = 1,
                    Font = F.Regular,
                    Text = body,
                    TextColor3 = C.TextSecondary,
                    TextSize = 10.5,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = card,
                })
            end

            local keyBtn = create("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(92, 26),
                BackgroundColor3 = C.InputBg,
                AutoButtonColor = false,
                Font = F.SemiBold,
                Text = curKeyName == "None" and "Trống" or curKeyName,
                TextColor3 = C.Cyan,
                TextSize = 11,
                Parent = card,
            })
            addCorner(keyBtn, R.Small)
            local keyStroke = addStroke(keyBtn, C.Border, 1, 0.25)

            local changeListeners = {}
            local clickListeners = {}
            local obj = { Frame = card, Value = curKeyName }

            function obj:Set(keyName)
                curKeyName = tostring(keyName or "None")
                curKeyCode = resolveKeyCode(curKeyName)
                self.Value = curKeyName
                keyBtn.Text = curKeyName == "None" and "Trống" or curKeyName
                for _, fn in ipairs(changeListeners) do fn(curKeyName) end
            end
            obj.SetValue = obj.Set
            function obj:OnChanged(fn)
                if type(fn) == "function" then table.insert(changeListeners, fn) end
            end
            function obj:OnClick(fn)
                if type(fn) == "function" then table.insert(clickListeners, fn) end
            end
            function obj:Destroy() card:Destroy() end

            trackConn(keyBtn.MouseButton1Click:Connect(function()
                listening = true
                keyBtn.Text = "Nhấn phím..."
                safeTween(keyStroke, ActiveTheme.Tweens.Fast, { Color = C.Cyan }, "keySt")
            end))

            trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
                if Window.Destroyed then
                    return
                end
                if listening then
                    if input.UserInputType == Enum.UserInputType.Keyboard then
                        listening = false
                        safeTween(keyStroke, ActiveTheme.Tweens.Fast, { Color = C.Border }, "keySt")
                        if input.KeyCode == Enum.KeyCode.Escape then
                            obj:Set("None")
                        else
                            obj:Set(input.KeyCode.Name)
                        end
                    end
                    return
                end
                if gameProcessed or UserInputService:GetFocusedTextBox() then
                    return
                end
                if curKeyCode and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == curKeyCode then
                    if type(cb) == "function" then cb(curKeyName) end
                    for _, fn in ipairs(clickListeners) do fn(curKeyName) end
                end
            end))

            registerElement(card, title .. " " .. body)
            return obj
        end
        containerObj.Keybind = containerObj.AddKeybind
    end

    -- =========================================================================
    -- TAB & SUB-TAB SYSTEM (with Large Tab Header)
    -- =========================================================================
    local function createTabHeader(parentScroll, title, tabIcon, subtitle)
        local header = create("Frame", {
            Name = "TabHeader",
            LayoutOrder = -100,
            Size = UDim2.new(1, 0, 0, 52),
            BackgroundTransparency = 1,
            Parent = parentScroll,
        })

        local iconBox = create("Frame", {
            Position = UDim2.new(0, 0, 0.5, -20),
            Size = UDim2.fromOffset(40, 40),
            BackgroundColor3 = C.Accent,
            Parent = header,
        }, {
            create("UIGradient", { Rotation = 135, Color = G.AccentPurple }),
        })
        addCorner(iconBox, R.Card)
        addStroke(iconBox, C.AccentGlow, 1, 0.3)
        createVectorIcon(iconBox, resolveIconKey(tabIcon, "custom", title), C.TextPrimary, 20)

        create("TextLabel", {
            Position = UDim2.new(0, 52, 0, 5),
            Size = UDim2.new(1, -56, 0, 22),
            BackgroundTransparency = 1,
            Font = F.Bold,
            Text = string.upper(title),
            TextColor3 = C.TextPrimary,
            TextSize = 16,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = header,
        })

        create("TextLabel", {
            Position = UDim2.new(0, 52, 0, 27),
            Size = UDim2.new(1, -56, 0, 15),
            BackgroundTransparency = 1,
            Font = F.Regular,
            Text = tostring(subtitle or "Cấu hình & điều khiển tính năng"),
            TextColor3 = C.TextSecondary,
            TextSize = 11.5,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = header,
        })

        return header
    end

    local function selectSubTab(tab, subTab)
        tab._activeSubTab = subTab
        for _, st in ipairs(tab._subTabs) do
            local active = (st == subTab)
            st._scroll.Visible = active
            safeTween(st._btn, ActiveTheme.Tweens.Fast, {
                TextColor3 = active and C.TextPrimary or C.TextMuted,
            }, "stTxt")
        end
        if subTab._btn and subTab._btn.AbsoluteSize.X > 0 then
            local relX = subTab._btn.AbsolutePosition.X - subTabBar.AbsolutePosition.X
            subTabUnderline.Visible = true
            safeTween(subTabUnderline, ActiveTheme.Tweens.Smooth, {
                Position = UDim2.new(0, relX, 1, 0),
                Size = UDim2.new(0, subTab._btn.AbsoluteSize.X, 0, 2),
            }, "stLine")
        else
            subTabUnderline.Visible = false
        end
        applySearchFilter(searchInput.Text)
    end

    function Window:SelectTab(targetTab)
        self:_closeActivePopup()
        self.ActiveTab = targetTab

        for _, t in ipairs(self.Tabs) do
            local active = (t == targetTab)
            t._scroll.Visible = active
            for _, st in ipairs(t._subTabs) do
                st._scroll.Visible = active and (st == t._activeSubTab)
                st._btn.Visible = active
            end
            t._indicator.Visible = active
            safeTween(t._btn, ActiveTheme.Tweens.Liquid, {
                BackgroundTransparency = active and 0.10 or 1,
            }, "tabBg")
            if t._gloss then
                t._gloss.Visible = active
            end
            t._label.TextColor3 = active and C.TextPrimary or C.TextSecondary
            if t._iconCtrl then t._iconCtrl:SetColor(active and C.Cyan or C.TextMuted) end
            if t._chevronCtrl then t._chevronCtrl:SetColor(active and C.Cyan or C.TextMuted) end
        end

        local hasSubTabs = (#targetTab._subTabs > 0)
        subTabBar.Visible = (not self.Minimized) and hasSubTabs
        if hasSubTabs then
            contentArea.Position = UDim2.new(0, 0, 0, 94)
            contentArea.Size = UDim2.new(1, 0, 1, -94)
            if targetTab._activeSubTab then
                task.defer(function()
                    if not Window.Destroyed and Window.ActiveTab == targetTab then
                        selectSubTab(targetTab, targetTab._activeSubTab)
                    end
                end)
            end
        else
            subTabUnderline.Visible = false
            contentArea.Position = UDim2.new(0, 0, 0, 56)
            contentArea.Size = UDim2.new(1, 0, 1, -56)
        end

        applySearchFilter(searchInput.Text)
    end

    function Window:AddTab(nameOrOpts, icon, subtitle)
        local title = type(nameOrOpts) == "table" and (nameOrOpts.Title or "Tab") or tostring(nameOrOpts or "Tab")
        local tabIcon = type(nameOrOpts) == "table" and nameOrOpts.Icon or icon or DefaultIcons[title] or "•"
        local tabSub = type(nameOrOpts) == "table" and nameOrOpts.Subtitle or subtitle or DefaultSubtitles[title]

        local tabBtn = create("TextButton", {
            Name = "Tab_" .. title,
            LayoutOrder = #self.Tabs + 1,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = C.Accent,
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            Text = "",
            Parent = tabScroll,
        })
        addCorner(tabBtn, R.Control)
        create("UIGradient", { Color = G.AccentPurple, Parent = tabBtn })
        local tabGloss = addTopGloss(tabBtn, 0.74, 8)
        tabGloss.Visible = false

        local indicator = create("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(3, 20),
            BackgroundColor3 = C.Cyan,
            BorderSizePixel = 0,
            Visible = false,
            Parent = tabBtn,
        })
        addCorner(indicator, R.Pill)

        local iconWrap = create("Frame", {
            Position = UDim2.new(0, 10, 0.5, -10),
            Size = UDim2.fromOffset(20, 20),
            BackgroundTransparency = 1,
            Parent = tabBtn,
        })
        local iconCtrl = createVectorIcon(iconWrap, resolveIconKey(tabIcon, "custom", title), C.TextMuted, 15)

        local textLbl = create("TextLabel", {
            Position = UDim2.new(0, 34, 0, 0),
            Size = UDim2.new(1, -56, 1, 0),
            BackgroundTransparency = 1,
            Font = F.SemiBold,
            Text = title,
            TextColor3 = C.TextSecondary,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = tabBtn,
        })

        local chevronWrap = create("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(12, 12),
            BackgroundTransparency = 1,
            Parent = tabBtn,
        })
        local chevronCtrl = createVectorIcon(chevronWrap, "chevron", C.TextMuted, 10)

        local tabScrollFrame = create("ScrollingFrame", {
            Name = "TabContent_" .. title,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = isMobile and 4 or 3,
            ScrollBarImageColor3 = C.Accent,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            Parent = contentArea,
        }, {
            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 8),
            }),
        })
        addPadding(tabScrollFrame, 12, 14, 14, 14)

        createTabHeader(tabScrollFrame, title, tabIcon, tabSub)

        local Tab = {
            Title = title,
            _btn = tabBtn,
            _indicator = indicator,
            _gloss = tabGloss,
            _iconCtrl = iconCtrl,
            _label = textLbl,
            _chevronCtrl = chevronCtrl,
            _scroll = tabScrollFrame,
            _subTabs = {},
            _activeSubTab = nil,
        }

        attachElementMethods(Tab, tabScrollFrame)

        function Tab:AddSubTab(subTitle)
            local stName = tostring(subTitle or "SubTab")
            local stBtn = create("TextButton", {
                Name = "SubTab_" .. stName,
                LayoutOrder = #self._subTabs + 1,
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Font = F.SemiBold,
                Text = stName,
                TextColor3 = C.TextMuted,
                TextSize = 12,
                Visible = (Window.ActiveTab == self),
                Parent = subTabHolder,
            })
            addPadding(stBtn, 0, 8, 0, 8)

            local stScroll = create("ScrollingFrame", {
                Name = "SubTabContent_" .. stName,
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = isMobile and 4 or 3,
                ScrollBarImageColor3 = C.Accent,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                Visible = false,
                Parent = contentArea,
            }, {
                create("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 8),
                }),
            })
            addPadding(stScroll, 12, 14, 14, 14)

            local SubTab = {
                Title = stName,
                _btn = stBtn,
                _scroll = stScroll,
            }
            attachElementMethods(SubTab, stScroll)
            table.insert(self._subTabs, SubTab)

            trackConn(stBtn.MouseButton1Click:Connect(function()
                selectSubTab(self, SubTab)
            end))

            if not self._activeSubTab then
                self._activeSubTab = SubTab
            end
            if Window.ActiveTab == self then
                Window:SelectTab(self)
            end
            return SubTab
        end

        trackConn(tabBtn.MouseEnter:Connect(function()
            if Window.ActiveTab ~= Tab then
                safeTween(tabBtn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 0.78 }, "tabBg")
            end
        end))
        trackConn(tabBtn.MouseLeave:Connect(function()
            if Window.ActiveTab ~= Tab then
                safeTween(tabBtn, ActiveTheme.Tweens.Fast, { BackgroundTransparency = 1 }, "tabBg")
            end
        end))
        trackConn(tabBtn.MouseButton1Click:Connect(function()
            Window:SelectTab(Tab)
        end))

        table.insert(self.Tabs, Tab)
        if #self.Tabs == 1 then
            self:SelectTab(Tab)
        end
        return Tab
    end

    -- =========================================================================
    -- WINDOW VISIBILITY (Fade + Scale), TOGGLE KEY & TELEMETRY LOOP
    -- =========================================================================
    function Window:SetVisible(vis)
        local targetVis = (vis == true)
        if self.Visible == targetVis then
            return
        end
        self.Visible = targetVis
        if targetVis then
            wrapper.Visible = true
            uiScale.Scale = targetScale * 0.94
            safeTween(uiScale, ActiveTheme.Tweens.Spring, { Scale = targetScale }, "winScale")
        else
            self:_closeActivePopup()
            settingsOpen = false
            settingsPopover.Visible = false
            local tw = safeTween(uiScale, ActiveTheme.Tweens.Fast, { Scale = targetScale * 0.94 }, "winScale")
            if tw then
                tw.Completed:Connect(function()
                    if not Window.Destroyed and not Window.Visible then
                        wrapper.Visible = false
                    end
                end)
            else
                wrapper.Visible = false
            end
        end
        if type(self._onVisibilityChanged) == "function" then
            self._onVisibilityChanged(self.Visible)
        end
    end

    function Window:Toggle()
        self:SetVisible(not self.Visible)
    end

    function Window:Notify(...)
        ZenUI:Notify(...)
    end

    function Window:Destroy()
        if self.Destroyed then
            return
        end
        self.Destroyed = true
        self:_closeActivePopup()
        for _, conn in ipairs(self.Connections) do
            pcall(function()
                conn:Disconnect()
            end)
        end
        table.clear(self.Connections)
        if self.ScreenGui and self.ScreenGui.Parent then
            self.ScreenGui:Destroy()
        end
        if ZenUI.ScreenGui == self.ScreenGui then
            ZenUI.ScreenGui = nil
        end
    end

    trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Window.Destroyed or gameProcessed or UserInputService:GetFocusedTextBox() then
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard then
            for _, tk in ipairs(Window.ToggleKeys) do
                local kc = resolveKeyCode(tk)
                if kc and input.KeyCode == kc then
                    Window:Toggle()
                    return
                end
            end
        end
    end))

    local lastTick = os.clock()
    local frameCount = 0
    local currentFps = 60

    trackConn(RunService.RenderStepped:Connect(function()
        if Window.Destroyed then
            return
        end
        frameCount += 1
        local now = os.clock()
        local elapsed = now - lastTick
        if elapsed >= 0.5 then
            currentFps = math.floor((frameCount / elapsed) + 0.5)
            frameCount = 0
            lastTick = now

            if not Window._footerOverrides.SessionTime then
                timeLbl.Text = formatDuration(now - Window.StartTime)
            end

            if not Window._footerOverrides.Ping then
                local pingVal = "--"
                local okPing, rawPing = pcall(function()
                    return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
                end)
                if okPing and type(rawPing) == "number" then
                    pingVal = tostring(math.floor(rawPing + 0.5))
                end
                pingLbl.Text = pingVal .. " ms"
            end

            if not Window._footerOverrides.FPS then
                fpsLbl.Text = tostring(currentFps) .. " fps"
            end
        end
    end))

    -- =========================================================================
    -- FLOATING MOBILE BUTTONS (Standalone Clean Circle Menu + Separate Combo)
    -- =========================================================================
    if isMobile then
        -- Smart Drag vs Tap helper (< 6px movement = tap, >= 6px = drag; multi-touch + anti-double-fire safe)
        local function attachSmartDragAndTap(hitTarget, dragTarget, onTap)
            local pressing = false
            local moved = false
            local activeInput = nil
            local startPos = nil
            local targetStart = nil
            local lastTapAt = 0

            trackConn(hitTarget.InputBegan:Connect(function(input)
                if pressing then
                    return
                end
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    pressing = true
                    moved = false
                    activeInput = input
                    startPos = input.Position
                    targetStart = dragTarget.Position
                end
            end))

            trackConn(UserInputService.InputChanged:Connect(function(input)
                if not pressing or not activeInput then
                    return
                end
                if input.UserInputType == Enum.UserInputType.Touch then
                    if input ~= activeInput then
                        return
                    end
                elseif input.UserInputType == Enum.UserInputType.MouseMovement then
                    if activeInput.UserInputType ~= Enum.UserInputType.MouseButton1 then
                        return
                    end
                else
                    return
                end

                local delta = input.Position - startPos
                if not moved and delta.Magnitude >= 6 then
                    moved = true
                end
                if moved then
                    dragTarget.Position = UDim2.new(
                        targetStart.X.Scale,
                        targetStart.X.Offset + delta.X,
                        targetStart.Y.Scale,
                        targetStart.Y.Offset + delta.Y
                    )
                end
            end))

            trackConn(UserInputService.InputEnded:Connect(function(input)
                if not pressing or not activeInput then
                    return
                end
                if input ~= activeInput then
                    return
                end
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    pressing = false
                    activeInput = nil
                    if not moved and type(onTap) == "function" then
                        local now = os.clock()
                        if (now - lastTapAt) >= 0.25 then
                            lastTapAt = now
                            onTap()
                        end
                    end
                end
            end))
        end

        -- 1. Standalone Clean Round Circle Mobile Menu Button (top-left, clear of bottom-left thumbstick)
        local menuQuickBtn = create("TextButton", {
            Name = "MobileMenuCircle",
            Position = UDim2.new(0, 18, 0, 72),
            Size = UDim2.fromOffset(54, 54),
            BackgroundColor3 = Color3.fromRGB(220, 210, 255),
            BackgroundTransparency = 0.55,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 45,
            Parent = screenGui,
        })
        addCorner(menuQuickBtn, R.Pill)
        local menuHaloStroke = addStroke(menuQuickBtn, Color3.fromHex("#A855F7"), 1.2, 0.35)
        local menuScale = create("UIScale", { Scale = 1, Parent = menuQuickBtn })

        local menuInnerCircle = create("Frame", {
            Name = "MenuInnerCircle",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(40, 40),
            BackgroundColor3 = C.Obsidian,
            BackgroundTransparency = 0.04,
            ClipsDescendants = true,
            ZIndex = 46,
            Parent = menuQuickBtn,
        })
        addCorner(menuInnerCircle, R.Pill)
        addStroke(menuInnerCircle, C.BorderBright, 1, 0.2)

        if customBgAsset then
            local logoImg = create("ImageLabel", {
                Name = "CustomMenuLogo",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = customBgAsset,
                ScaleType = Enum.ScaleType.Crop,
                ZIndex = 47,
                Parent = menuInnerCircle,
            })
            addCorner(logoImg, R.Pill)
        else
            create("UIGradient", { Rotation = 135, Color = G.AccentCyan, Parent = menuInnerCircle })
            create("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Font = F.Bold,
                Text = "Z",
                TextColor3 = C.TextPrimary,
                TextSize = 18,
                ZIndex = 47,
                Parent = menuInnerCircle,
            })
        end

        local function syncMenuPillState(isOpen)
            safeTween(menuQuickBtn, ActiveTheme.Tweens.Fast, {
                BackgroundTransparency = isOpen and 0.45 or 0.65,
            }, "qbMenuHalo")
            safeTween(menuHaloStroke, ActiveTheme.Tweens.Fast, {
                Color = isOpen and C.Cyan or Color3.fromHex("#A855F7"),
                Transparency = isOpen and 0.15 or 0.45,
            }, "qbMenuSt")
        end
        Window._onVisibilityChanged = syncMenuPillState
        syncMenuPillState(Window.Visible)

        attachSmartDragAndTap(menuQuickBtn, menuQuickBtn, function()
            menuScale.Scale = 0.90
            safeTween(menuScale, ActiveTheme.Tweens.Spring, { Scale = 1 }, "qbMenuPop")
            Window:Toggle()
        end)

        -- 2. Separate Compact Draggable Combo Trigger Button (right edge, clear of thumbstick)
        if type(onMobileCombo) == "function" then
            local comboQuickBtn = create("TextButton", {
                Name = "MobileComboButton",
                Position = UDim2.new(1, -104, 0.48, -17),
                Size = UDim2.fromOffset(88, 34),
                BackgroundColor3 = C.Accent,
                BackgroundTransparency = 0.08,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 45,
                Parent = screenGui,
            })
            addCorner(comboQuickBtn, R.Pill)
            local comboStroke = addStroke(comboQuickBtn, C.AccentGlow, 1, 0.25)
            create("UIGradient", {
                Color = G.AccentPurple,
                Parent = comboQuickBtn,
            })
            local comboScale = create("UIScale", { Scale = 1, Parent = comboQuickBtn })

            local comboIconWrap = create("Frame", {
                Position = UDim2.new(0, 10, 0.5, -7),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
                ZIndex = 46,
                Parent = comboQuickBtn,
            })
            createVectorIcon(comboIconWrap, "combo", C.TextPrimary, 13)

            create("TextLabel", {
                Position = UDim2.new(0, 28, 0, 0),
                Size = UDim2.new(1, -34, 1, 0),
                BackgroundTransparency = 1,
                Font = F.Bold,
                Text = "COMBO",
                TextColor3 = C.TextPrimary,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 46,
                Parent = comboQuickBtn,
            })

            attachSmartDragAndTap(comboQuickBtn, comboQuickBtn, function()
                comboScale.Scale = 0.90
                safeTween(comboScale, ActiveTheme.Tweens.Spring, { Scale = 1 }, "qbComboPop")
                comboStroke.Transparency = 0
                safeTween(comboStroke, ActiveTheme.Tweens.Fast, { Transparency = 0.25 }, "qbComboSt")
                onMobileCombo()
            end)
        end
    end

    return Window
end

local rawNotify = ZenUI.Notify
function ZenUI.Notify(first, ...)
    if first == ZenUI then
        return rawNotify(ZenUI, ...)
    end
    return rawNotify(ZenUI, first, ...)
end

function ZenUI:Toggle()
end

function ZenUI:Destroy()
    if self._activePrompt then
        pcall(function() self._activePrompt:Destroy() end)
    end
    if self._activeLoading then
        pcall(function() self._activeLoading:Destroy() end)
    end
    if self.ScreenGui and self.ScreenGui.Parent then
        self.ScreenGui:Destroy()
    end
    self.ScreenGui = nil
end

return ZenUI
]===]
SOURCES["ZenLoading"] = [===[
--!strict
--[[
	ZenLoading.lua (v5 - Polished Esports Cyber HUD Edition)
	Standalone Cinematic Logo Reveal Loading System for ZEN HUB - MACRO PVP
	Theme: Dark Cyberpunk / Purple Neon / Clean Concentric Esports HUD

	Pure Roblox Luau (TweenService, RunService, AssetService EditableImage, Instance.new).
	Zero third-party libraries, zero banding radial glow, zero memory leaks.
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")

local ZenLoading = {}
ZenLoading.__index = ZenLoading

--------------------------------------------------------------------------------
-- [[ 1. CONFIG ]]
--------------------------------------------------------------------------------

ZenLoading.DefaultConfig = {
	-- Custom Asset Overrides (leave "" to use built-in procedural high-res textures)
	CROWN_ASSET_ID = "", -- Optional rbxassetid://... custom metallic crown PNG
	GLOW_ASSET_ID = "",  -- Optional rbxassetid://... custom soft radial glow PNG

	-- Branding & Copy
	TitleText = "ZEN HUB",
	SubtitleText = "MACRO PVP",
	LoadingText = "LOADING ZEN HUB...",
	ShowCrown = true,

	-- Playback & Layout
	SpeedMultiplier = 1,
	LogoScale = 1,
	AutoFadeOutOnComplete = false,

	-- Color Palette
	Colors = {
		Background = Color3.fromHex("#030207"),
		CardBg = Color3.fromHex("#090514"),
		TrackBg = Color3.fromHex("#160E2E"),
		Primary = Color3.fromHex("#A855F7"),   -- Neon Purple
		Secondary = Color3.fromHex("#7C3AED"), -- Electric Violet
		Accent = Color3.fromHex("#E9D5FF"),    -- Icy Lavender
		Highlight = Color3.fromHex("#FFFFFF"), -- White-Hot Specular
		Glow = Color3.fromHex("#9333EA"),      -- Deep Purple Bloom
		GlitchAlt = Color3.fromHex("#38BDF8"), -- Brief Cyan Echo
	},

	-- 5-Phase Cinematic Durations (seconds at 1x speed)
	Durations = {
		Phase1_DarkIntro = 1.4,
		Phase2_Explosion = 1.05,
		Phase3_LogoReveal = 1.4,
		Phase4_Loading = 2.5,
		Phase5_FinalHold = 2.5,
		FadeOut = 0.55,
	},

	-- Concentric HUD Ring Speeds (deg/sec; negative = counter-clockwise)
	HudRings = {
		OuterSpeed = 10,
		MiddleSpeed = -16,
		InnerSpeed = 7,
	},

	-- VFX Particle Counts
	Performance = {
		ConvergePixelCount = 24,
		ExplosionShardCount = 22,
		StarburstRayCount = 28,
		AmbientParticleCount = 26,
		LightningBurstCount = 6,
		OuterRingTickCount = 48,
		GearCogCount = 48, -- Backwards-compatible alias for OuterRingTickCount
	},
}

--------------------------------------------------------------------------------
-- [[ 2. PROCEDURAL TEXTURES & HELPERS ]]
--------------------------------------------------------------------------------

local function mergeConfig(base: { [string]: any }, override: { [string]: any }?): { [string]: any }
	local result: { [string]: any } = {}
	for k, v in pairs(base) do
		if type(v) == "table" then
			result[k] = mergeConfig(v, if override and type(override[k]) == "table" then override[k] else nil)
		else
			result[k] = v
		end
	end
	if override then
		for k, v in pairs(override) do
			if type(v) ~= "table" then
				result[k] = v
			elseif type(result[k]) ~= "table" then
				result[k] = mergeConfig(v, nil)
			end
		end
	end
	return result
end

local function trySetGradientType(grad: UIGradient, typeName: string): boolean
	local ok = pcall(function()
		local enumTable = (Enum :: any).GradientType
		if enumTable and enumTable[typeName] then
			(grad :: any).Type = enumTable[typeName]
		else
			error("GradientType unavailable")
		end
	end)
	return ok
end

local function createEditableImageSafe(width: number, height: number): (any?, any?)
	local okImg, img = pcall(function()
		return (AssetService :: any):CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not okImg or not img then
		return nil, nil
	end
	local okContent, content = pcall(function()
		return (Content :: any).fromObject(img)
	end)
	if not okContent or not content then
		pcall(function()
			img:Destroy()
		end)
		return nil, nil
	end
	return img, content
end

-- Generates a silky-smooth, dithered 128x128 Gaussian radial glow (zero banding, zero hard edges)
local function createRadialGlowTexture(): (any?, any?)
	local W, H = 128, 128
	local img, content = createEditableImageSafe(W, H)
	if not img or not content then
		return nil, nil
	end

	local okWrite = pcall(function()
		local buf = buffer.create(W * H * 4)
		for y = 0, H - 1 do
			local ny = ((y + 0.5) / H) * 2 - 1
			local ny2 = ny * ny
			local rowOffset = y * W * 4
			for x = 0, W - 1 do
				local nx = ((x + 0.5) / W) * 2 - 1
				local r2 = nx * nx + ny2
				local idx = rowOffset + x * 4
				if r2 < 1 then
					-- Smooth Gaussian core tapered cleanly to exact 0 at r = 1
					local falloff = math.exp(-3.8 * r2) * math.pow(1 - r2, 1.35)
					if falloff > 0.0012 then
						-- Interleaved gradient noise dither (+/- 0.5 LSB) eliminates 8-bit banding on dark canvas
						local ign = ((52.9829189 * ((0.06711056 * x + 0.00583715 * y) % 1)) % 1) - 0.5
						local a = math.clamp(math.floor(falloff * 255 + ign + 0.5), 0, 255)
						buffer.writeu8(buf, idx, 255)
						buffer.writeu8(buf, idx + 1, 255)
						buffer.writeu8(buf, idx + 2, 255)
						buffer.writeu8(buf, idx + 3, a)
					else
						buffer.writeu8(buf, idx, 255)
						buffer.writeu8(buf, idx + 1, 255)
						buffer.writeu8(buf, idx + 2, 255)
						buffer.writeu8(buf, idx + 3, 0)
					end
				else
					buffer.writeu8(buf, idx, 255)
					buffer.writeu8(buf, idx + 1, 255)
					buffer.writeu8(buf, idx + 2, 255)
					buffer.writeu8(buf, idx + 3, 0)
				end
			end
		end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
	end)

	if not okWrite then
		pcall(function()
			img:Destroy()
		end)
		return nil, nil
	end

	return img, content
end

-- Exact 2D polygon Signed Distance Field (negative inside, positive outside)
local function sdPolygon(px: number, py: number, vx: { number }, vy: { number }, count: number): number
	local d2 = math.huge
	local inside = false
	local j = count
	for i = 1, count do
		local xi, yi = vx[i], vy[i]
		local xj, yj = vx[j], vy[j]
		local ex = xi - xj
		local ey = yi - yj
		local wx = px - xj
		local wy = py - yj
		local denom = ex * ex + ey * ey
		local t = if denom > 0 then math.clamp((wx * ex + wy * ey) / denom, 0, 1) else 0
		local bx = wx - ex * t
		local by = wy - ey * t
		local dist2 = bx * bx + by * by
		if dist2 < d2 then
			d2 = dist2
		end
		if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then
			inside = not inside
		end
		j = i
	end
	local dist = math.sqrt(d2)
	return if inside then -dist else dist
end

local function lerpColorRGB(
	r1: number, g1: number, b1: number,
	r2: number, g2: number, b2: number,
	t: number
): (number, number, number)
	local k = math.clamp(t, 0, 1)
	return r1 + (r2 - r1) * k, g1 + (g2 - g1) * k, b1 + (b2 - b1) * k
end

-- Generates a razor-sharp anti-aliased 256x160 beveled metallic purple-white cyber crown
-- Matches target emblem silhouette: curved beveled base, tall central spire + diamond finial,
-- symmetrical swept side blades with metallic bevel facets & soft aura (zero stray vertical lines).
local function createCrownTexture(colors: { [string]: Color3 }): (any?, any?)
	local W, H = 256, 160
	local img, content = createEditableImageSafe(W, H)
	if not img or not content then
		return nil, nil
	end

	-- Centered diamond finial (dx, y)
	local diamondX = { 0, 14, 0, -14 }
	local diamondY = { 13, 36, 55, 36 }

	-- Centered sculpted lower spire (dx, y)
	local spireX = { 0, 19, 10, -10, -19 }
	local spireY = { 59, 86, 123, 123, 86 }

	-- Inner recessed facet inside center spire (dx, y)
	local spireInnerX = { 0, 9, 5, -5, -9 }
	local spireInnerY = { 73, 89, 117, 117, 89 }

	-- Mirrored angled side blades (ax = |dx|, y)
	local bladeX = { 94, 73, 34, 41 }
	local bladeY = { 34, 123, 123, 98 }

	-- Inner recessed dark metallic facet on side blade (ax, y)
	local bladeInsetX = { 76, 64, 46 }
	local bladeInsetY = { 62, 114, 114 }

	-- Sleek beveled base bar with subtle pointed lower crest (dx, y)
	local baseX = { -76, 76, 70, 22, 0, -22, -70 }
	local baseY = { 121, 121, 137, 137, 143, 137, 137 }

	-- Palette channels (0..1)
	local hiR, hiG, hiB = colors.Highlight.R, colors.Highlight.G, colors.Highlight.B
	local acR, acG, acB = colors.Accent.R, colors.Accent.G, colors.Accent.B
	local prR, prG, prB = colors.Primary.R, colors.Primary.G, colors.Primary.B
	local scR, scG, scB = colors.Secondary.R, colors.Secondary.G, colors.Secondary.B
	local dkR, dkG, dkB = 0.17, 0.07, 0.34 -- Deep cyber amethyst facet

	local okWrite = pcall(function()
		local buf = buffer.create(W * H * 4)
		for y = 0, H - 1 do
			local py = y + 0.5
			local edgeY = math.clamp(math.min(y, H - 1 - y) / 10, 0, 1)
			local rowOffset = y * W * 4

			for x = 0, W - 1 do
				local dx = (x + 0.5) - 128
				local ax = math.abs(dx)
				local idx = rowOffset + x * 4

				-- Quick outer skip where even glow is zero
				if ax > 118 or py < 2 or py > 157 then
					buffer.writeu8(buf, idx, 0)
					buffer.writeu8(buf, idx + 1, 0)
					buffer.writeu8(buf, idx + 2, 0)
					buffer.writeu8(buf, idx + 3, 0)
					continue
				end

				local dDiamond = sdPolygon(dx, py, diamondX, diamondY, 4)
				local dSpire = sdPolygon(dx, py, spireX, spireY, 5)
				local dBlade = sdPolygon(ax, py, bladeX, bladeY, 4)
				local dBase = sdPolygon(dx, py, baseX, baseY, 7)

				local dMin = dDiamond
				local partId = 1
				if dSpire < dMin then
					dMin = dSpire
					partId = 2
				end
				if dBlade < dMin then
					dMin = dBlade
					partId = 3
				end
				if dBase < dMin then
					dMin = dBase
					partId = 4
				end

				local edgeX = math.clamp(math.min(x, W - 1 - x) / 14, 0, 1)
				local edgeFade = edgeX * edgeY

				-- Soft atmospheric violet rim aura strictly outside the silhouette
				local outsideDist = math.max(0, dMin)
				local haloA = 0.48 * math.exp(-outsideDist * 0.145) * edgeFade
				-- Subtle circular specular gleam right at the top diamond tip (NOT a vertical beam)
				local tipD2 = dx * dx + (py - 14) * (py - 14)
				local tipGlow = 0.34 * math.exp(-tipD2 / 72) * edgeFade

				local bgA = math.clamp(haloA + tipGlow, 0, 0.82)
				local tipMix = if bgA > 0.001 then math.clamp(tipGlow / bgA, 0, 1) else 0
				local bgR, bgG, bgB = lerpColorRGB(prR, prG, prB, hiR, hiG, hiB, tipMix * 0.85)

				-- Analytical anti-aliased metallic foreground coverage
				local fgA = math.clamp(0.5 - dMin * 0.9, 0, 1)
				local fgR, fgG, fgB = acR, acG, acB

				if fgA > 0.001 then
					local depth = math.max(0, -dMin)
					local vGrad = math.clamp((py - 14) / 128, 0, 1)

					if partId == 1 then
						-- Top Diamond Finial: crisp vertical ridge, left-lit bright chrome, right lavender-violet
						local isRight = dx >= 0
						if isRight then
							fgR, fgG, fgB = lerpColorRGB(acR, acG, acB, prR, prG, prB, 0.45 + vGrad * 0.5)
						else
							fgR, fgG, fgB = lerpColorRGB(hiR, hiG, hiB, acR, acG, acB, 0.35 + vGrad * 0.4)
						end
					elseif partId == 2 then
						-- Center Sculpted Spire: metallic vertical ridge + recessed dark inner facet
						local isRight = dx >= 0
						if isRight then
							fgR, fgG, fgB = lerpColorRGB(acR, acG, acB, scR, scG, scB, 0.35 + (py - 58) / 72)
						else
							fgR, fgG, fgB = lerpColorRGB(hiR, hiG, hiB, prR, prG, prB, 0.25 + (py - 58) / 85)
						end
						local dInner = sdPolygon(dx, py, spireInnerX, spireInnerY, 5)
						if dInner < 1.2 then
							local inMask = math.clamp(0.5 - dInner * 0.85, 0, 1)
							local dr, dg, db = lerpColorRGB(dkR, dkG, dkB, scR, scG, scB, 0.35 + (py - 72) / 60)
							fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, dr, dg, db, inMask * 0.78)
							-- Crisp inner bevel highlight right on the facet edge
							local innerRim = math.exp(-dInner * dInner * 0.9)
							fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, acR, acG, acB, innerRim * 0.5)
						end
					elseif partId == 3 then
						-- Symmetrical Swept Side Blades: diagonal bevel ridge + dark metallic inner cutout
						local ridgeSide = (ax - 94) * (123 - 34) - (py - 34) * (55 - 94)
						local bladeT = math.clamp((py - 34) / 92, 0, 1)
						if ridgeSide > 0 then
							-- Outer gleaming silver-lavender bevel
							fgR, fgG, fgB = lerpColorRGB(hiR, hiG, hiB, acR, acG, acB, 0.25 + bladeT * 0.55)
						else
							-- Inner metallic purple shaded half
							fgR, fgG, fgB = lerpColorRGB(acR, acG, acB, scR, scG, scB, 0.45 + bladeT * 0.5)
						end
						local dInset = sdPolygon(ax, py, bladeInsetX, bladeInsetY, 3)
						if dInset < 1.2 then
							local inMask = math.clamp(0.5 - dInset * 0.85, 0, 1)
							local dr, dg, db = lerpColorRGB(dkR, dkG, dkB, scR, scG, scB, 0.3 + bladeT * 0.4)
							fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, dr, dg, db, inMask * 0.82)
							local innerRim = math.exp(-dInset * dInset * 0.85)
							fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, acR, acG, acB, innerRim * 0.55)
						end
					else
						-- Sleek Beveled Base Bar with recessed horizontal cyber groove
						local barT = math.clamp((py - 121) / 22, 0, 1)
						fgR, fgG, fgB = lerpColorRGB(hiR, hiG, hiB, prR, prG, prB, barT * 0.72)
						if ax < 62 and py > 126.5 and py < 132.0 then
							local groove = math.clamp(1 - math.abs(py - 129.25) / 2.75, 0, 1)
							fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, dkR, dkG, dkB, groove * 0.85)
						end
						-- Subtle bright metallic core shine in center of base
						local centerShine = math.exp(-(dx * dx) / 360) * 0.35
						fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, hiR, hiG, hiB, centerShine)
					end

					-- Crisp 2.2px white-lavender outer specular bevel rim around every silhouette edge
					local rim = math.clamp(1 - depth / 2.4, 0, 1)
					fgR, fgG, fgB = lerpColorRGB(fgR, fgG, fgB, hiR, hiG, hiB, rim * 0.78)
				end

				-- Porter-Duff "foreground over halo" composite (straight RGBA output)
				local outA = fgA + bgA * (1 - fgA)
				if outA > 0.002 then
					local invA = 1 / outA
					local outR = (fgR * fgA + bgR * bgA * (1 - fgA)) * invA
					local outG = (fgG * fgA + bgG * bgA * (1 - fgA)) * invA
					local outB = (fgB * fgA + bgB * bgA * (1 - fgA)) * invA
					buffer.writeu8(buf, idx, math.clamp(math.floor(outR * 255 + 0.5), 0, 255))
					buffer.writeu8(buf, idx + 1, math.clamp(math.floor(outG * 255 + 0.5), 0, 255))
					buffer.writeu8(buf, idx + 2, math.clamp(math.floor(outB * 255 + 0.5), 0, 255))
					buffer.writeu8(buf, idx + 3, math.clamp(math.floor(outA * 255 + 0.5), 0, 255))
				else
					buffer.writeu8(buf, idx, 0)
					buffer.writeu8(buf, idx + 1, 0)
					buffer.writeu8(buf, idx + 2, 0)
					buffer.writeu8(buf, idx + 3, 0)
				end
			end
		end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
	end)

	if not okWrite then
		pcall(function()
			img:Destroy()
		end)
		return nil, nil
	end

	return img, content
end

-- Constructor & internal helper methods
function ZenLoading.new(parent: Instance, customConfig: { [string]: any }?)
	local self = setmetatable({}, ZenLoading)

	self.Config = mergeConfig(ZenLoading.DefaultConfig, customConfig)
	self.Parent = parent
	self.Speed = math.max(0.1, self.Config.SpeedMultiplier or 1)
	self.IsPlaying = false
	self.IsDestroyed = false
	self._runId = 0

	self._tweens = {} :: { Tween }
	self._threads = {} :: { thread }
	self._connections = {} :: { RBXScriptConnection }
	self._tempInstances = {} :: { Instance }
	self._editableImages = {} :: { any }
	self._ambientParticles = {} :: { {
		obj: GuiObject,
		isImage: boolean,
		vx: number,
		vy: number,
		baseAlpha: number,
		phase: number,
		freq: number,
	} }

	self._renderConn = nil :: RBXScriptConnection?
	self._progressConn = nil :: RBXScriptConnection?
	self._sheenThread = nil :: thread?
	self._onComplete = nil :: (() -> ())?

	-- Prepare procedural textures (only if user did not supply custom asset IDs)
	self._glowContent = nil :: any?
	self._crownContent = nil :: any?
	self:_initProceduralTextures()

	self:_buildUI()
	self:_bindResponsiveScale()

	return self
end

function ZenLoading:_initProceduralTextures()
	local glowAsset = self.Config.GLOW_ASSET_ID
	if type(glowAsset) ~= "string" or glowAsset == "" then
		local glowImg, glowContent = createRadialGlowTexture()
		if glowImg and glowContent then
			table.insert(self._editableImages, glowImg)
			self._glowContent = glowContent
		end
	end

	local crownAsset = self.Config.CROWN_ASSET_ID
	if self.Config.ShowCrown and (type(crownAsset) ~= "string" or crownAsset == "") then
		local crownImg, crownContent = createCrownTexture(self.Config.Colors)
		if crownImg and crownContent then
			table.insert(self._editableImages, crownImg)
			self._crownContent = crownContent
		end
	end
end

-- Creates a smooth radial glow GuiObject (custom asset -> EditableImage -> Radial UIGradient fallback)
function ZenLoading:_createGlowObject(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2,
	color: Color3,
	initialAlpha: number,
	zIndex: number,
	forceSquare: boolean?
): (GuiObject, boolean)
	local glowAsset = self.Config.GLOW_ASSET_ID
	local hasCustomAsset = type(glowAsset) == "string" and glowAsset ~= ""

	if hasCustomAsset or self._glowContent ~= nil then
		local lbl = Instance.new("ImageLabel")
		lbl.Name = name
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = position
		lbl.Size = size
		lbl.BackgroundTransparency = 1
		lbl.BorderSizePixel = 0
		lbl.ImageColor3 = color
		lbl.ImageTransparency = initialAlpha
		lbl.ScaleType = Enum.ScaleType.Stretch
		lbl.ZIndex = zIndex
		if hasCustomAsset then
			lbl.Image = glowAsset
		else
			(lbl :: any).ImageContent = self._glowContent
		end
		if forceSquare then
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.Parent = lbl
		end
		lbl.Parent = parent
		return lbl, true
	end

	-- Fallback when EditableImage is unavailable: Radial UIGradient on a circular Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = initialAlpha
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	if forceSquare then
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = frame
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame

	local grad = Instance.new("UIGradient")
	trySetGradientType(grad, "Radial")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.00),
		NumberSequenceKeypoint.new(0.20, 0.22),
		NumberSequenceKeypoint.new(0.45, 0.58),
		NumberSequenceKeypoint.new(0.72, 0.88),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	grad.Parent = frame

	frame.Parent = parent
	return frame, false
end

function ZenLoading:_setGlowTransparency(obj: GuiObject, isImage: boolean, alpha: number)
	if isImage then
		(obj :: ImageLabel).ImageTransparency = alpha
	else
		obj.BackgroundTransparency = alpha
	end
end

function ZenLoading:_tweenGlowTransparency(obj: GuiObject, isImage: boolean, info: TweenInfo, alpha: number): Tween
	if isImage then
		return self:_tween(obj, info, { ImageTransparency = alpha })
	else
		return self:_tween(obj, info, { BackgroundTransparency = alpha })
	end
end

function ZenLoading:_dur(seconds: number): number
	return math.max(0.01, seconds / self.Speed)
end

function ZenLoading:_tween(instance: Instance, info: TweenInfo, props: { [string]: any }): Tween
	local scaledInfo = TweenInfo.new(
		self:_dur(info.Time),
		info.EasingStyle,
		info.EasingDirection,
		info.RepeatCount,
		info.Reverses,
		self:_dur(info.DelayTime)
	)
	local tw = TweenService:Create(instance, scaledInfo, props)
	table.insert(self._tweens, tw)
	tw.Completed:Connect(function()
		local idx = table.find(self._tweens, tw)
		if idx then
			table.remove(self._tweens, idx)
		end
	end)
	tw:Play()
	return tw
end

function ZenLoading:_spawn(fn: () -> ()): thread
	local co = task.spawn(fn)
	table.insert(self._threads, co)
	return co
end

function ZenLoading:_trackTemp(inst: Instance): Instance
	table.insert(self._tempInstances, inst)
	return inst
end

function ZenLoading:_stopRenderLoop()
	if self._renderConn then
		self._renderConn:Disconnect()
		self._renderConn = nil
	end
end

function ZenLoading:_clearActiveEffects()
	for _, tw in ipairs(self._tweens) do
		pcall(function()
			tw:Cancel()
			tw:Destroy()
		end)
	end
	table.clear(self._tweens)

	local currentThread = coroutine.running()
	for _, co in ipairs(self._threads) do
		if co ~= currentThread then
			pcall(task.cancel, co)
		end
	end
	table.clear(self._threads)

	if self._sheenThread and self._sheenThread ~= currentThread then
		pcall(task.cancel, self._sheenThread)
	end
	self._sheenThread = nil

	if self._progressConn then
		self._progressConn:Disconnect()
		self._progressConn = nil
	end

	self:_stopRenderLoop()
	table.clear(self._ambientParticles)

	for _, inst in ipairs(self._tempInstances) do
		if inst and inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(self._tempInstances)
end

function ZenLoading:_buildUI()
	local colors = self.Config.Colors

	local gui = Instance.new("ScreenGui")
	gui.Name = "ZenHubLoadingPreview"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = self.Parent
	self.Gui = gui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = colors.Background
	root.BackgroundTransparency = 0
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Parent = gui
	self.Root = root

	-- Subtle dark atmospheric depth gradient across the #030207 void
	local bgGrad = Instance.new("UIGradient")
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors.Background),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("#090416")),
		ColorSequenceKeypoint.new(1, colors.Background),
	})
	bgGrad.Rotation = 35
	bgGrad.Parent = root

	-- Build sections in crisp layered order
	self:_buildBackgroundAndRadialGlow(root)

	-- Responsive Center Stage (900x580 virtual canvas scaled cleanly to viewport)
	local stage = Instance.new("Frame")
	stage.Name = "CenterStage"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.49)
	stage.Size = UDim2.fromOffset(900, 580)
	stage.BackgroundTransparency = 1
	stage.ZIndex = 10
	stage.Parent = root
	self.Stage = stage

	local stageScale = Instance.new("UIScale")
	stageScale.Scale = self.Config.LogoScale
	stageScale.Parent = stage
	self.StageScale = stageScale

	self:_buildConcentricHudRings(stage)
	self:_buildLogoAndCrown(stage)
	self:_buildGlassLoadingBar(stage)

	-- Brief full-screen detonation flash overlay (Phase 2)
	local flash = Instance.new("Frame")
	flash.Name = "FlashOverlay"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = colors.Highlight
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 50
	flash.Parent = root
	self.FlashOverlay = flash
end

--------------------------------------------------------------------------------
-- [[ 3. BACKGROUND & RADIAL GLOW ]]
--------------------------------------------------------------------------------

function ZenLoading:_buildBackgroundAndRadialGlow(root: Frame)
	local colors = self.Config.Colors

	-- Soft off-center nebula wisps (smooth Gaussian glow, zero banding)
	self._nebulaWisps = {} :: { { obj: GuiObject, isImage: boolean, targetAlpha: number } }
	local wispSpecs = {
		{ pos = UDim2.fromScale(0.18, 0.30), size = UDim2.fromOffset(640, 640), color = colors.Secondary, alpha = 0.84 },
		{ pos = UDim2.fromScale(0.84, 0.70), size = UDim2.fromOffset(600, 600), color = colors.Glow, alpha = 0.86 },
		{ pos = UDim2.fromScale(0.76, 0.22), size = UDim2.fromOffset(420, 420), color = colors.Secondary, alpha = 0.90 },
	}
	for i, spec in ipairs(wispSpecs) do
		local wisp, isImg = self:_createGlowObject(
			root,
			"NebulaWisp_" .. tostring(i),
			spec.size,
			spec.pos,
			spec.color,
			spec.alpha,
			1,
			true
		)
		table.insert(self._nebulaWisps, { obj = wisp, isImage = isImg, targetAlpha = spec.alpha })
	end

	-- Faint peripheral HUD micro-traces (subtle cyberpunk depth in outer margins)
	self._techTraces = {} :: { Frame }
	for side = -1, 1, 2 do
		for row = 1, 3 do
			local trace = Instance.new("Frame")
			trace.Name = "TechTrace"
			trace.AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0.5)
			trace.Position = UDim2.new(if side < 0 then 0.035 else 0.965, 0, 0.28 + row * 0.14, 0)
			trace.Size = UDim2.fromOffset(55 + row * 16, 1)
			trace.BackgroundColor3 = colors.Primary
			trace.BackgroundTransparency = 0.88
			trace.BorderSizePixel = 0
			trace.ZIndex = 2
			trace.Parent = root

			local grad = Instance.new("UIGradient")
			grad.Transparency = if side < 0
				then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
				else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
			grad.Parent = trace
			table.insert(self._techTraces, trace)
		end
	end

	-- Subtle center horizon scanline (Phase 1 intro)
	local horizonLine = Instance.new("Frame")
	horizonLine.Name = "CenterHorizon"
	horizonLine.AnchorPoint = Vector2.new(0.5, 0.5)
	horizonLine.Position = UDim2.fromScale(0.5, 0.48)
	horizonLine.Size = UDim2.new(0, 0, 0, 1)
	horizonLine.BackgroundColor3 = colors.Primary
	horizonLine.BackgroundTransparency = 0.84
	horizonLine.BorderSizePixel = 0
	horizonLine.ZIndex = 2
	horizonLine.Parent = root
	self.HorizonLine = horizonLine

	local horizonGrad = Instance.new("UIGradient")
	horizonGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	horizonGrad.Parent = horizonLine

	-- Zero-Banding Center Radial Purple Bloom (single smooth Gaussian outer + inner core)
	local bloomContainer = Instance.new("Frame")
	bloomContainer.Name = "BloomContainer"
	bloomContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	bloomContainer.Position = UDim2.fromScale(0.5, 0.47)
	bloomContainer.Size = UDim2.fromOffset(760, 760)
	bloomContainer.BackgroundTransparency = 1
	bloomContainer.ZIndex = 3
	bloomContainer.Parent = root
	self.BloomContainer = bloomContainer

	local bloomAR = Instance.new("UIAspectRatioConstraint")
	bloomAR.AspectRatio = 1
	bloomAR.Parent = bloomContainer

	local bloomScale = Instance.new("UIScale")
	bloomScale.Scale = 0.25
	bloomScale.Parent = bloomContainer
	self.BloomScale = bloomScale

	self._centerBlooms = {} :: { { obj: GuiObject, isImage: boolean, targetAlpha: number } }
	local outerBloom, outerIsImg = self:_createGlowObject(
		bloomContainer,
		"OuterRadialBloom",
		UDim2.fromScale(1, 1),
		UDim2.fromScale(0.5, 0.5),
		colors.Glow,
		1,
		3,
		true
	)
	table.insert(self._centerBlooms, { obj = outerBloom, isImage = outerIsImg, targetAlpha = 0.48 })

	local innerBloom, innerIsImg = self:_createGlowObject(
		bloomContainer,
		"InnerRadialBloom",
		UDim2.fromScale(0.56, 0.56),
		UDim2.fromScale(0.5, 0.5),
		colors.Primary,
		1,
		3,
		true
	)
	table.insert(self._centerBlooms, { obj = innerBloom, isImage = innerIsImg, targetAlpha = 0.66 })

	-- Dedicated VFX & Bokeh Particles Layer
	local vfxLayer = Instance.new("Frame")
	vfxLayer.Name = "VFXLayer"
	vfxLayer.Size = UDim2.fromScale(1, 1)
	vfxLayer.BackgroundTransparency = 1
	vfxLayer.ZIndex = 4
	vfxLayer.Parent = root
	self.VFXLayer = vfxLayer

	-- Phase 1 Core Spark
	local coreSpark = Instance.new("Frame")
	coreSpark.Name = "CoreSpark"
	coreSpark.AnchorPoint = Vector2.new(0.5, 0.5)
	coreSpark.Position = UDim2.fromScale(0.5, 0.48)
	coreSpark.Size = UDim2.fromOffset(8, 8)
	coreSpark.Rotation = 45
	coreSpark.BackgroundColor3 = colors.Highlight
	coreSpark.BackgroundTransparency = 1
	coreSpark.BorderSizePixel = 0
	coreSpark.ZIndex = 8
	coreSpark.Parent = root
	self.CoreSpark = coreSpark

	local coreStroke = Instance.new("UIStroke")
	coreStroke.Color = colors.Primary
	coreStroke.Thickness = 4
	coreStroke.Transparency = 1
	coreStroke.Parent = coreSpark
	self.CoreStroke = coreStroke
end

--------------------------------------------------------------------------------
-- [[ 4. CONCENTRIC HUD RINGS ]]
--------------------------------------------------------------------------------

function ZenLoading:_buildConcentricHudRings(stage: Frame)
	local colors = self.Config.Colors

	-- Strictly circular concentric HUD frame centered cleanly behind Crown + ZEN HUB + MACRO PVP
	local hudContainer = Instance.new("Frame")
	hudContainer.Name = "ConcentricHudRings"
	hudContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	hudContainer.Position = UDim2.new(0.5, 0, 0, 265)
	hudContainer.Size = UDim2.fromOffset(480, 480)
	hudContainer.BackgroundTransparency = 1
	hudContainer.ZIndex = 7
	hudContainer.Parent = stage
	self.HudRingsContainer = hudContainer

	local containerAR = Instance.new("UIAspectRatioConstraint")
	containerAR.AspectRatio = 1
	containerAR.Parent = hudContainer

	local hudScale = Instance.new("UIScale")
	hudScale.Scale = 0.62
	hudScale.Parent = hudContainer
	self.HudRingsScale = hudScale

	self._ringStrokes = {} :: { { stroke: UIStroke, targetAlpha: number } }
	self._ringTicks = {} :: { { frame: Frame, targetAlpha: number } }
	self._cardinalNodes = {} :: { { frame: Frame, stroke: UIStroke, targetAlpha: number, strokeAlpha: number } }

	-- 1) OUTER RING (~460px): fine 1.5px stroke + Conical sweeping glow arcs + 48 ultra-fine ticks
	local outerRing = Instance.new("Frame")
	outerRing.Name = "OuterHudRing"
	outerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	outerRing.Position = UDim2.fromScale(0.5, 0.5)
	outerRing.Size = UDim2.fromOffset(460, 460)
	outerRing.BackgroundTransparency = 1
	outerRing.ZIndex = 7
	outerRing.Parent = hudContainer
	self.OuterHudRing = outerRing

	local outerAR = Instance.new("UIAspectRatioConstraint")
	outerAR.AspectRatio = 1
	outerAR.Parent = outerRing

	local outerCorner = Instance.new("UICorner")
	outerCorner.CornerRadius = UDim.new(1, 0)
	outerCorner.Parent = outerRing

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Color = colors.Primary
	outerStroke.Thickness = 1.5
	outerStroke.Transparency = 1
	outerStroke.Parent = outerRing

	local outerGrad = Instance.new("UIGradient")
	trySetGradientType(outerGrad, "Conical")
	outerGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Highlight),
		ColorSequenceKeypoint.new(0.20, colors.Primary),
		ColorSequenceKeypoint.new(0.50, colors.Accent),
		ColorSequenceKeypoint.new(0.75, colors.Secondary),
		ColorSequenceKeypoint.new(1.00, colors.Highlight),
	})
	outerGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.25),
		NumberSequenceKeypoint.new(0.18, 0.68),
		NumberSequenceKeypoint.new(0.36, 0.88),
		NumberSequenceKeypoint.new(0.50, 0.30),
		NumberSequenceKeypoint.new(0.70, 0.74),
		NumberSequenceKeypoint.new(0.86, 0.88),
		NumberSequenceKeypoint.new(1.00, 0.25),
	})
	outerGrad.Parent = outerStroke
	table.insert(self._ringStrokes, { stroke = outerStroke, targetAlpha = 0.26 })

	-- 48 ultra-fine perimeter ticks (1-2px thick, Transparency 0.55-0.70)
	local tickCount = self.Config.Performance.OuterRingTickCount or self.Config.Performance.GearCogCount or 48
	local tickRadius = 235
	for i = 1, tickCount do
		local angle = (math.pi * 2 / tickCount) * (i - 1)
		local isMajor = ((i - 1) % 4 == 0)
		local tick = Instance.new("Frame")
		tick.Name = "Tick_" .. tostring(i)
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.new(0.5, math.cos(angle) * tickRadius, 0.5, math.sin(angle) * tickRadius)
		tick.Size = UDim2.fromOffset(if isMajor then 8 else 5, if isMajor then 2 else 1)
		tick.Rotation = math.deg(angle)
		tick.BackgroundColor3 = if isMajor then colors.Accent else colors.Primary
		tick.BackgroundTransparency = 1
		tick.BorderSizePixel = 0
		tick.ZIndex = 7
		tick.Parent = outerRing
		table.insert(self._ringTicks, {
			frame = tick,
			targetAlpha = if isMajor then 0.56 else 0.68,
		})
	end

	-- 2) MIDDLE RING (~395px): fine 1.2px stroke with Conical sweeping tech arc highlights (0.45-1.0)
	local midRing = Instance.new("Frame")
	midRing.Name = "MiddleHudRing"
	midRing.AnchorPoint = Vector2.new(0.5, 0.5)
	midRing.Position = UDim2.fromScale(0.5, 0.5)
	midRing.Size = UDim2.fromOffset(396, 396)
	midRing.BackgroundTransparency = 1
	midRing.ZIndex = 7
	midRing.Parent = hudContainer
	self.MiddleHudRing = midRing

	local midAR = Instance.new("UIAspectRatioConstraint")
	midAR.AspectRatio = 1
	midAR.Parent = midRing

	local midCorner = Instance.new("UICorner")
	midCorner.CornerRadius = UDim.new(1, 0)
	midCorner.Parent = midRing

	local midStroke = Instance.new("UIStroke")
	midStroke.Color = colors.Accent
	midStroke.Thickness = 1.2
	midStroke.Transparency = 1
	midStroke.Parent = midRing

	local midGrad = Instance.new("UIGradient")
	trySetGradientType(midGrad, "Conical")
	midGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Highlight),
		ColorSequenceKeypoint.new(0.25, colors.Primary),
		ColorSequenceKeypoint.new(0.50, colors.Highlight),
		ColorSequenceKeypoint.new(0.75, colors.Primary),
		ColorSequenceKeypoint.new(1.00, colors.Highlight),
	})
	midGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.45),
		NumberSequenceKeypoint.new(0.14, 0.62),
		NumberSequenceKeypoint.new(0.26, 1.00),
		NumberSequenceKeypoint.new(0.46, 1.00),
		NumberSequenceKeypoint.new(0.50, 0.48),
		NumberSequenceKeypoint.new(0.64, 0.68),
		NumberSequenceKeypoint.new(0.76, 1.00),
		NumberSequenceKeypoint.new(0.94, 1.00),
		NumberSequenceKeypoint.new(1.00, 0.45),
	})
	midGrad.Parent = midStroke
	table.insert(self._ringStrokes, { stroke = midStroke, targetAlpha = 0.10 })

	-- Two subtle opposing tech arc pip accents on Middle Ring
	for i = 0, 1 do
		local a = math.pi * i
		local pip = Instance.new("Frame")
		pip.Name = "MidArcAccent_" .. tostring(i + 1)
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Position = UDim2.new(0.5, math.cos(a) * 198, 0.5, math.sin(a) * 198)
		pip.Size = UDim2.fromOffset(10, 1.5)
		pip.Rotation = math.deg(a)
		pip.BackgroundColor3 = colors.Accent
		pip.BackgroundTransparency = 1
		pip.BorderSizePixel = 0
		pip.ZIndex = 8
		pip.Parent = midRing
		table.insert(self._ringTicks, { frame = pip, targetAlpha = 0.55 })
	end

	-- 3) INNER RING (~330px): crisp 1px subtle ring (Transparency = 0.60) + 4 tiny diamond cardinal nodes
	local innerRing = Instance.new("Frame")
	innerRing.Name = "InnerHudRing"
	innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRing.Size = UDim2.fromOffset(330, 330)
	innerRing.BackgroundTransparency = 1
	innerRing.ZIndex = 7
	innerRing.Parent = hudContainer
	self.InnerHudRing = innerRing

	local innerAR = Instance.new("UIAspectRatioConstraint")
	innerAR.AspectRatio = 1
	innerAR.Parent = innerRing

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = innerRing

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = colors.Primary
	innerStroke.Thickness = 1
	innerStroke.Transparency = 1
	innerStroke.Parent = innerRing

	local innerGrad = Instance.new("UIGradient")
	trySetGradientType(innerGrad, "Conical")
	innerGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Accent),
		ColorSequenceKeypoint.new(0.25, colors.Primary),
		ColorSequenceKeypoint.new(0.50, colors.Accent),
		ColorSequenceKeypoint.new(0.75, colors.Primary),
		ColorSequenceKeypoint.new(1.00, colors.Accent),
	})
	innerGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.00),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(0.50, 0.00),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1.00, 0.00),
	})
	innerGrad.Parent = innerStroke
	table.insert(self._ringStrokes, { stroke = innerStroke, targetAlpha = 0.60 })

	-- 4 tiny diamond cardinal nodes at 0, 90, 180, 270 deg on Inner Ring
	local innerRadius = 165
	for i = 0, 3 do
		local a = (math.pi * 0.5) * i
		local node = Instance.new("Frame")
		node.Name = "CardinalNode_" .. tostring(i + 1)
		node.AnchorPoint = Vector2.new(0.5, 0.5)
		node.Position = UDim2.new(0.5, math.cos(a) * innerRadius, 0.5, math.sin(a) * innerRadius)
		node.Size = UDim2.fromOffset(5, 5)
		node.Rotation = 45
		node.BackgroundColor3 = colors.Accent
		node.BackgroundTransparency = 1
		node.BorderSizePixel = 0
		node.ZIndex = 8
		node.Parent = innerRing

		local nStroke = Instance.new("UIStroke")
		nStroke.Color = colors.Primary
		nStroke.Thickness = 1
		nStroke.Transparency = 1
		nStroke.Parent = node

		table.insert(self._cardinalNodes, {
			frame = node,
			stroke = nStroke,
			targetAlpha = 0.35,
			strokeAlpha = 0.55,
		})
	end
end

--------------------------------------------------------------------------------
-- [[ 5. LOGO & CROWN ]]
--------------------------------------------------------------------------------

function ZenLoading:_buildLogoAndCrown(stage: Frame)
	local colors = self.Config.Colors

	-- CROWN EMBLEM (centered cleanly inside upper chord of concentric rings, y = 144)
	local crownHolder = Instance.new("Frame")
	crownHolder.Name = "CrownEmblem"
	crownHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	crownHolder.Position = UDim2.new(0.5, 0, 0, 128)
	crownHolder.Size = UDim2.fromOffset(132, 82)
	crownHolder.BackgroundTransparency = 1
	crownHolder.Visible = self.Config.ShowCrown
	crownHolder.ZIndex = 13
	crownHolder.Parent = stage
	self.Crown = crownHolder

	local crownScale = Instance.new("UIScale")
	crownScale.Scale = 0.55
	crownScale.Parent = crownHolder
	self.CrownScale = crownScale

	-- Soft purple radial bloom halo behind the crown (NO stray vertical white line!)
	local crownHalo, crownHaloIsImg = self:_createGlowObject(
		crownHolder,
		"CrownHalo",
		UDim2.fromOffset(210, 160),
		UDim2.fromScale(0.5, 0.52),
		colors.Primary,
		1,
		12,
		false
	)
	self._crownHalo = crownHalo
	self._crownHaloIsImg = crownHaloIsImg

	-- Crown visual: custom CROWN_ASSET_ID -> procedural high-res EditableImage -> clean minimal fallback
	local customCrownId = self.Config.CROWN_ASSET_ID
	local hasCustomCrown = type(customCrownId) == "string" and customCrownId ~= ""
	self._crownImage = nil :: ImageLabel?
	self._crownFallbackParts = {} :: { { frame: Frame, stroke: UIStroke? } }

	if hasCustomCrown or self._crownContent ~= nil then
		local crownImg = Instance.new("ImageLabel")
		crownImg.Name = "CrownImage"
		crownImg.AnchorPoint = Vector2.new(0.5, 0.5)
		crownImg.Position = UDim2.fromScale(0.5, 0.5)
		crownImg.Size = UDim2.fromScale(1, 1)
		crownImg.BackgroundTransparency = 1
		crownImg.BorderSizePixel = 0
		crownImg.ImageColor3 = Color3.new(1, 1, 1)
		crownImg.ImageTransparency = 1
		crownImg.ScaleType = Enum.ScaleType.Fit
		crownImg.ZIndex = 13
		if hasCustomCrown then
			crownImg.Image = customCrownId
		else
			(crownImg :: any).ImageContent = self._crownContent
		end
		crownImg.Parent = crownHolder
		self._crownImage = crownImg
	else
		-- Clean minimal fallback emblem if EditableImage is unavailable (no clunky overlapping blocks)
		local function addFallbackPart(props: { [string]: any })
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = colors.Accent
			f.BackgroundTransparency = 1
			f.ZIndex = 13
			for k, v in pairs(props) do
				(f :: any)[k] = v
			end
			f.Parent = crownHolder
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 2)
			corner.Parent = f
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, colors.Highlight),
				ColorSequenceKeypoint.new(0.6, colors.Accent),
				ColorSequenceKeypoint.new(1, colors.Primary),
			})
			grad.Rotation = 90
			grad.Parent = f
			local st = Instance.new("UIStroke")
			st.Color = colors.Highlight
			st.Thickness = 1.2
			st.Transparency = 1
			st.Parent = f
			table.insert(self._crownFallbackParts, { frame = f, stroke = st })
		end
		addFallbackPart({ Name = "BaseBar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.92, 0), Size = UDim2.fromOffset(78, 7) })
		addFallbackPart({ Name = "CenterGem", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.24, 0), Size = UDim2.fromOffset(14, 14), Rotation = 45 })
		addFallbackPart({ Name = "CenterPillar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.80, 0), Size = UDim2.fromOffset(10, 30) })
		addFallbackPart({ Name = "LeftSpike", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.28, 0, 0.80, 0), Size = UDim2.fromOffset(8, 34), Rotation = -20 })
		addFallbackPart({ Name = "RightSpike", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.72, 0, 0.80, 0), Size = UDim2.fromOffset(8, 34), Rotation = 20 })
	end

	-- LOGO GROUP (ZEN HUB + MACRO PVP + Tapered Wings)
	local logoGroup = Instance.new("Frame")
	logoGroup.Name = "LogoGroup"
	logoGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	logoGroup.Position = UDim2.new(0.5, 0, 0, 256)
	logoGroup.Size = UDim2.fromOffset(660, 142)
	logoGroup.BackgroundTransparency = 1
	logoGroup.ZIndex = 12
	logoGroup.Parent = stage
	self.LogoGroup = logoGroup

	local logoScale = Instance.new("UIScale")
	logoScale.Scale = 0.25
	logoScale.Parent = logoGroup
	self.LogoScale = logoScale

	-- Soft zero-banding purple radial bloom halo behind ZEN HUB (replaces blurry duplicate text!)
	local titleBloom, titleBloomIsImg = self:_createGlowObject(
		logoGroup,
		"TitleRadialBloom",
		UDim2.fromOffset(520, 165),
		UDim2.new(0.5, 0, 0, 44),
		colors.Primary,
		1,
		11,
		false
	)
	self._titleBloom = titleBloom
	self._titleBloomIsImg = titleBloomIsImg

	-- Brief chromatic glitch echoes (only visible for 0.24s during Phase 3 reveal)
	local function makeEcho(name: string, color: Color3): TextLabel
		local echo = Instance.new("TextLabel")
		echo.Name = name
		echo.AnchorPoint = Vector2.new(0.5, 0.5)
		echo.Position = UDim2.new(0.5, 0, 0, 44)
		echo.Size = UDim2.fromOffset(640, 84)
		echo.BackgroundTransparency = 1
		echo.Font = Enum.Font.GothamBlack
		echo.Text = self.Config.TitleText
		echo.TextSize = 72
		echo.TextColor3 = color
		echo.TextTransparency = 1
		echo.ZIndex = 12
		echo.Parent = logoGroup
		return echo
	end
	self.TitleEchoL = makeEcho("TitleEchoL", colors.GlitchAlt)
	self.TitleEchoR = makeEcho("TitleEchoR", colors.Primary)

	-- Primary crisp ZEN HUB title with metallic vertical purple-white gradient
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	titleLabel.Position = UDim2.new(0.5, 0, 0, 44)
	titleLabel.Size = UDim2.fromOffset(640, 84)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = self.Config.TitleText
	titleLabel.TextSize = 72
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextTransparency = 1
	titleLabel.ZIndex = 13
	titleLabel.Parent = logoGroup
	self.TitleLabel = titleLabel

	local titleGrad = Instance.new("UIGradient")
	titleGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Highlight),
		ColorSequenceKeypoint.new(0.48, colors.Highlight),
		ColorSequenceKeypoint.new(0.74, colors.Accent),
		ColorSequenceKeypoint.new(1.00, colors.Primary),
	})
	titleGrad.Rotation = 90
	titleGrad.Parent = titleLabel
	self.TitleGrad = titleGrad

	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = colors.Secondary
	titleStroke.Thickness = 2.4
	titleStroke.Transparency = 1
	titleStroke.Parent = titleLabel
	self.TitleStroke = titleStroke

	-- Periodic smooth UIGradient sheen overlay sweeping cleanly across ZEN HUB letters
	local titleSheen = Instance.new("TextLabel")
	titleSheen.Name = "TitleSheen"
	titleSheen.AnchorPoint = Vector2.new(0.5, 0.5)
	titleSheen.Position = UDim2.new(0.5, 0, 0, 44)
	titleSheen.Size = UDim2.fromOffset(640, 84)
	titleSheen.BackgroundTransparency = 1
	titleSheen.Font = Enum.Font.GothamBlack
	titleSheen.Text = self.Config.TitleText
	titleSheen.TextSize = 72
	titleSheen.TextColor3 = colors.Highlight
	titleSheen.TextTransparency = 1
	titleSheen.ZIndex = 14
	titleSheen.Parent = logoGroup
	self.TitleSheen = titleSheen

	local sheenGrad = Instance.new("UIGradient")
	sheenGrad.Rotation = 22
	sheenGrad.Offset = Vector2.new(-1.15, 0)
	sheenGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.00),
		NumberSequenceKeypoint.new(0.38, 1.00),
		NumberSequenceKeypoint.new(0.50, 0.15),
		NumberSequenceKeypoint.new(0.62, 1.00),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	sheenGrad.Parent = titleSheen
	self.TitleSheenGrad = sheenGrad

	-- Subtitle: MACRO PVP centered cleanly below ZEN HUB
	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubtitleLabel"
	subLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	subLabel.Position = UDim2.new(0.5, 0, 0, 122)
	subLabel.Size = UDim2.fromOffset(220, 30)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = self.Config.SubtitleText
	subLabel.TextSize = 21
	subLabel.TextColor3 = colors.Accent
	subLabel.TextTransparency = 1
	subLabel.ZIndex = 13
	subLabel.Parent = logoGroup
	self.SubtitleLabel = subLabel

	local subStroke = Instance.new("UIStroke")
	subStroke.Color = colors.Primary
	subStroke.Thickness = 1
	subStroke.Transparency = 1
	subStroke.Parent = subLabel
	self.SubtitleStroke = subStroke

	-- Thin horizontal neon flanking lines tapering/fading smoothly outward via UIGradient Transparency
	local function makeTaperedWing(
		name: string,
		isLeft: boolean,
		posX: number,
		posY: number,
		thickness: number,
		color: Color3
	): Frame
		local line = Instance.new("Frame")
		line.Name = name
		line.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0.5)
		line.Position = UDim2.new(0.5, posX, 0, posY)
		line.Size = UDim2.fromOffset(0, thickness)
		line.BackgroundColor3 = color
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.ZIndex = 13
		line.Parent = logoGroup

		local grad = Instance.new("UIGradient")
		if isLeft then
			-- Fades smoothly 1 -> 0 from outer left tip inward toward MACRO PVP
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 1.00),
				NumberSequenceKeypoint.new(0.32, 0.45),
				NumberSequenceKeypoint.new(0.85, 0.05),
				NumberSequenceKeypoint.new(1.00, 0.00),
			})
		else
			-- Fades smoothly 0 -> 1 from inner edge outward toward right tip
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 0.00),
				NumberSequenceKeypoint.new(0.15, 0.05),
				NumberSequenceKeypoint.new(0.68, 0.45),
				NumberSequenceKeypoint.new(1.00, 1.00),
			})
		end
		grad.Parent = line
		return line
	end

	self.LeftLine = makeTaperedWing("LeftWingMain", true, -88, 102, 2, colors.Highlight)
	self.RightLine = makeTaperedWing("RightWingMain", false, 88, 102, 2, colors.Highlight)
	self.LeftLineSub = makeTaperedWing("LeftWingSub", true, -96, 108, 1, colors.Primary)
	self.RightLineSub = makeTaperedWing("RightWingSub", false, 96, 108, 1, colors.Primary)
end

--------------------------------------------------------------------------------
-- [[ 6. GLASSMORPHISM LOADING BAR ]]
--------------------------------------------------------------------------------

function ZenLoading:_buildGlassLoadingBar(stage: Frame)
	local colors = self.Config.Colors

	-- Sleek translucent dark glass loading container (positioned cleanly at y = 344..418)
	local loadCard = Instance.new("Frame")
	loadCard.Name = "LoadingCard"
	loadCard.AnchorPoint = Vector2.new(0.5, 0)
	loadCard.Position = UDim2.new(0.5, 0, 0, 356)
	loadCard.Size = UDim2.fromOffset(464, 74)
	loadCard.BackgroundColor3 = colors.CardBg
	loadCard.BackgroundTransparency = 1
	loadCard.BorderSizePixel = 0
	loadCard.ZIndex = 15
	loadCard.Parent = stage
	self.LoadingCard = loadCard

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 12)
	cardCorner.Parent = loadCard

	-- Subtle vertical glass sheen inside card
	local cardGlassGrad = Instance.new("UIGradient")
	cardGlassGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#1A0F35")),
		ColorSequenceKeypoint.new(0.35, colors.CardBg),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#05030B")),
	})
	cardGlassGrad.Rotation = 90
	cardGlassGrad.Parent = loadCard

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = colors.Accent
	cardStroke.Thickness = 1.5
	cardStroke.Transparency = 1
	cardStroke.Parent = loadCard
	self.CardStroke = cardStroke

	local cardStrokeGrad = Instance.new("UIGradient")
	cardStrokeGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Secondary),
		ColorSequenceKeypoint.new(0.32, colors.Highlight),
		ColorSequenceKeypoint.new(0.68, colors.Primary),
		ColorSequenceKeypoint.new(1.00, colors.Secondary),
	})
	cardStrokeGrad.Parent = cardStroke

	-- Row 1 (Y = 10..28): Status text on left, Percentage on right (completely separated from bar & tip glow)
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusText"
	statusLabel.Position = UDim2.fromOffset(20, 10)
	statusLabel.Size = UDim2.new(0.68, 0, 0, 18)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.Text = self.Config.LoadingText
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = colors.Highlight
	statusLabel.TextTransparency = 1
	statusLabel.ZIndex = 18
	statusLabel.Parent = loadCard
	self.StatusLabel = statusLabel

	local percentLabel = Instance.new("TextLabel")
	percentLabel.Name = "PercentText"
	percentLabel.AnchorPoint = Vector2.new(1, 0)
	percentLabel.Position = UDim2.new(1, -20, 0, 10)
	percentLabel.Size = UDim2.fromOffset(64, 18)
	percentLabel.BackgroundTransparency = 1
	percentLabel.Font = Enum.Font.RobotoMono
	percentLabel.Text = "0%"
	percentLabel.TextSize = 13
	percentLabel.TextXAlignment = Enum.TextXAlignment.Right
	percentLabel.TextColor3 = colors.Accent
	percentLabel.TextTransparency = 1
	percentLabel.ZIndex = 18
	percentLabel.Parent = loadCard
	self.PercentLabel = percentLabel

	-- Row 2 (Y = 48..58): Progress Track (13px vertical clearance between PercentText bottom [28] and TipGlow top [41])
	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 0, 48)
	track.Size = UDim2.new(1, -40, 0, 10)
	track.BackgroundColor3 = colors.TrackBg
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.ZIndex = 15
	track.Parent = loadCard
	self.ProgressTrack = track

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local trackStroke = Instance.new("UIStroke")
	trackStroke.Color = colors.Primary
	trackStroke.Thickness = 1
	trackStroke.Transparency = 1
	trackStroke.Parent = track
	self.TrackStroke = trackStroke

	local fillMask = Instance.new("Frame")
	fillMask.Name = "FillMask"
	fillMask.Size = UDim2.fromScale(1, 1)
	fillMask.BackgroundTransparency = 1
	fillMask.ClipsDescendants = true
	fillMask.ZIndex = 16
	fillMask.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "ProgressFill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BackgroundTransparency = 0
	fill.BorderSizePixel = 0
	fill.ClipsDescendants = true
	fill.ZIndex = 16
	fill.Parent = fillMask
	self.ProgressFill = fill

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local fillGrad = Instance.new("UIGradient")
	fillGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, colors.Secondary),
		ColorSequenceKeypoint.new(0.62, colors.Primary),
		ColorSequenceKeypoint.new(1.00, colors.Highlight),
	})
	fillGrad.Parent = fill

	local shimmer = Instance.new("Frame")
	shimmer.Name = "Shimmer"
	shimmer.AnchorPoint = Vector2.new(0.5, 0.5)
	shimmer.Position = UDim2.fromScale(-0.25, 0.5)
	shimmer.Size = UDim2.new(0.28, 0, 1, 0)
	shimmer.BackgroundColor3 = colors.Highlight
	shimmer.BackgroundTransparency = 0.28
	shimmer.BorderSizePixel = 0
	shimmer.ZIndex = 17
	shimmer.Parent = fill
	self.Shimmer = shimmer

	local shimmerCorner = Instance.new("UICorner")
	shimmerCorner.CornerRadius = UDim.new(1, 0)
	shimmerCorner.Parent = shimmer

	local shimmerGrad = Instance.new("UIGradient")
	shimmerGrad.Rotation = 20
	shimmerGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.14),
		NumberSequenceKeypoint.new(1, 1),
	})
	shimmerGrad.Parent = shimmer

	-- Compact soft circular radial tip glow (24x24, ZIndex 17 < PercentText ZIndex 18, Y=41..65 -> zero overlap with 100%)
	local tipGlow, tipGlowIsImg = self:_createGlowObject(
		track,
		"ProgressTipGlow",
		UDim2.fromOffset(24, 24),
		UDim2.fromScale(0, 0.5),
		colors.Highlight,
		1,
		17,
		true
	)
	tipGlow.Visible = false
	self.ProgressTipGlow = tipGlow
	self._tipGlowIsImg = tipGlowIsImg
end

function ZenLoading:_bindResponsiveScale()
	local function updateScale()
		if self.IsDestroyed or not self.Gui then
			return
		end
		local viewSize = self.Gui.AbsoluteSize
		if viewSize.X <= 0 or viewSize.Y <= 0 then
			return
		end
		local minDim = math.min(viewSize.X / 1280, viewSize.Y / 720)
		self.StageScale.Scale = math.clamp(minDim, 0.45, 1.25) * (self.Config.LogoScale or 1)
	end
	updateScale()
	table.insert(self._connections, self.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))
end

function ZenLoading:_resetVisualState()
	self.Root.BackgroundTransparency = 0
	self.HorizonLine.BackgroundTransparency = 0.84
	self.HorizonLine.Size = UDim2.new(0, 0, 0, 1)

	for _, wisp in ipairs(self._nebulaWisps) do
		self:_setGlowTransparency(wisp.obj, wisp.isImage, wisp.targetAlpha)
	end
	for _, trace in ipairs(self._techTraces) do
		trace.BackgroundTransparency = 0.88
	end

	self.BloomScale.Scale = 0.25
	for _, bloom in ipairs(self._centerBlooms) do
		self:_setGlowTransparency(bloom.obj, bloom.isImage, 1)
	end

	self.HudRingsScale.Scale = 0.62
	self.OuterHudRing.Rotation = 0
	self.MiddleHudRing.Rotation = 0
	self.InnerHudRing.Rotation = 0
	for _, item in ipairs(self._ringStrokes) do
		item.stroke.Transparency = 1
	end
	for _, tick in ipairs(self._ringTicks) do
		tick.frame.BackgroundTransparency = 1
	end
	for _, node in ipairs(self._cardinalNodes) do
		node.frame.BackgroundTransparency = 1
		node.stroke.Transparency = 1
	end

	self.CoreSpark.Size = UDim2.fromOffset(8, 8)
	self.CoreSpark.BackgroundTransparency = 1
	self.CoreStroke.Transparency = 1
	self.CoreStroke.Color = self.Config.Colors.Primary
	self.CoreStroke.Thickness = 4

	self.Crown.Position = UDim2.new(0.5, 0, 0, 128)
	self.CrownScale.Scale = 0.55
	self:_setGlowTransparency(self._crownHalo, self._crownHaloIsImg, 1)
	if self._crownImage then
		self._crownImage.ImageTransparency = 1
	end
	for _, part in ipairs(self._crownFallbackParts) do
		part.frame.BackgroundTransparency = 1
		if part.stroke then
			part.stroke.Transparency = 1
		end
	end

	self.LogoGroup.Rotation = 0
	self.LogoScale.Scale = 0.25
	self:_setGlowTransparency(self._titleBloom, self._titleBloomIsImg, 1)
	self.TitleLabel.TextTransparency = 1
	self.TitleStroke.Transparency = 1
	self.TitleSheen.TextTransparency = 1
	self.TitleSheenGrad.Offset = Vector2.new(-1.15, 0)
	self.TitleEchoL.TextTransparency = 1
	self.TitleEchoR.TextTransparency = 1

	self.SubtitleLabel.Position = UDim2.new(0.5, 0, 0, 122)
	self.SubtitleLabel.TextTransparency = 1
	self.SubtitleStroke.Transparency = 1

	self.LeftLine.Size = UDim2.fromOffset(0, 2)
	self.LeftLine.BackgroundTransparency = 1
	self.RightLine.Size = UDim2.fromOffset(0, 2)
	self.RightLine.BackgroundTransparency = 1
	self.LeftLineSub.Size = UDim2.fromOffset(0, 1)
	self.LeftLineSub.BackgroundTransparency = 1
	self.RightLineSub.Size = UDim2.fromOffset(0, 1)
	self.RightLineSub.BackgroundTransparency = 1

	self.LoadingCard.Position = UDim2.new(0.5, 0, 0, 356)
	self.LoadingCard.BackgroundTransparency = 1
	self.CardStroke.Transparency = 1
	self.StatusLabel.TextTransparency = 1
	self.PercentLabel.TextTransparency = 1
	self.PercentLabel.Text = "0%"
	self.ProgressTrack.BackgroundTransparency = 1
	self.TrackStroke.Transparency = 1
	self.ProgressFill.Size = UDim2.fromScale(0, 1)
	self.ProgressFill.BackgroundTransparency = 0
	self.ProgressTipGlow.Visible = false
	self.ProgressTipGlow.Position = UDim2.fromScale(0, 0.5)
	self:_setGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, 1)
	self.Shimmer.Position = UDim2.fromScale(-0.25, 0.5)
	self.FlashOverlay.BackgroundTransparency = 1
end

--------------------------------------------------------------------------------
-- [[ 7. CINEMATIC ANIMATIONS (5 PHASES) ]]
--------------------------------------------------------------------------------

function ZenLoading:_spawnOrbitalSlashArc(
	startPx: number,
	endPx: number,
	thickness: number,
	rotStart: number,
	rotDelta: number,
	color: Color3,
	duration: number
)
	if self.IsDestroyed then
		return
	end
	local arc = Instance.new("Frame")
	arc.Name = "OrbitalSlashArc"
	arc.AnchorPoint = Vector2.new(0.5, 0.5)
	arc.Position = UDim2.fromScale(0.5, 0.48)
	arc.Size = UDim2.fromOffset(startPx, startPx)
	arc.Rotation = rotStart
	arc.BackgroundTransparency = 1
	arc.ZIndex = 7
	arc.Parent = self.VFXLayer
	self:_trackTemp(arc)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = arc

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = arc

	local stroke = Instance.new("UIStroke")
	stroke.Color = self.Config.Colors.Highlight
	stroke.Thickness = thickness
	stroke.Transparency = 0.08
	stroke.Parent = arc

	local grad = Instance.new("UIGradient")
	trySetGradientType(grad, "Conical")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, self.Config.Colors.Highlight),
		ColorSequenceKeypoint.new(0.32, color),
		ColorSequenceKeypoint.new(1, self.Config.Colors.Highlight),
	})
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.00),
		NumberSequenceKeypoint.new(0.28, 0.22),
		NumberSequenceKeypoint.new(0.45, 1.00),
		NumberSequenceKeypoint.new(0.95, 1.00),
		NumberSequenceKeypoint.new(1.00, 0.00),
	})
	grad.Parent = stroke

	local tw = self:_tween(arc, TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(endPx, endPx),
		Rotation = rotStart + rotDelta,
	})
	self:_tween(stroke, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
		Transparency = 1,
		Thickness = 0.5,
	})
	tw.Completed:Connect(function()
		if arc.Parent then
			arc:Destroy()
		end
	end)
end

function ZenLoading:_spawnNeedleStarburst(rayCount: number, minLen: number, maxLen: number, duration: number)
	local colors = self.Config.Colors
	for i = 1, rayCount do
		local ray = Instance.new("Frame")
		ray.Name = "NeedleRay"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.48)
		local thickness = if i % 3 == 0 then 2 else 1
		ray.Size = UDim2.fromOffset(16, thickness)
		ray.Rotation = (360 / rayCount) * i + math.random(-4, 4)
		ray.BackgroundColor3 = colors.Highlight
		ray.BackgroundTransparency = 0.1
		ray.BorderSizePixel = 0
		ray.ZIndex = 6
		ray.Parent = self.VFXLayer
		self:_trackTemp(ray)

		local stroke = Instance.new("UIStroke")
		stroke.Color = if i % 2 == 0 then colors.Primary else colors.Secondary
		stroke.Thickness = 1.2
		stroke.Transparency = 0.4
		stroke.Parent = ray

		local grad = Instance.new("UIGradient")
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = ray

		local tw = self:_tween(ray, TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(math.random(minLen, maxLen), thickness),
			BackgroundTransparency = 1,
		})
		self:_tween(stroke, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Transparency = 1,
		})
		tw.Completed:Connect(function()
			if ray.Parent then
				ray:Destroy()
			end
		end)
	end
end

function ZenLoading:_spawnGlitchPixel(converge: boolean, delayTime: number)
	local colors = self.Config.Colors
	local angle = math.random() * math.pi * 2
	local radius = if converge then (0.34 + math.random() * 0.22) else 0.03
	local endRadius = if converge then 0.01 else (0.24 + math.random() * 0.28)

	local px = Instance.new("Frame")
	px.Name = "GlitchPixel"
	px.AnchorPoint = Vector2.new(0.5, 0.5)
	px.Position = UDim2.fromScale(0.5 + math.cos(angle) * radius, 0.48 + math.sin(angle) * radius * 0.85)
	local w = math.random(3, 8)
	local h = if math.random() > 0.5 then w else math.random(2, 4)
	px.Size = UDim2.fromOffset(w, h)
	px.Rotation = math.random(-35, 35)
	px.BackgroundColor3 = if math.random() > 0.45 then colors.Highlight else colors.Primary
	px.BackgroundTransparency = if converge then 1 else 0.08
	px.BorderSizePixel = 0
	px.ZIndex = 7
	px.Parent = self.VFXLayer
	self:_trackTemp(px)

	self:_spawn(function()
		if delayTime > 0 then
			task.wait(self:_dur(delayTime))
		end
		if not px.Parent then
			return
		end
		if converge then
			self:_tween(px, TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				BackgroundTransparency = 0.08,
			})
		end
		local tw = self:_tween(
			px,
			TweenInfo.new(0.7, Enum.EasingStyle.Exponential, if converge then Enum.EasingDirection.In else Enum.EasingDirection.Out),
			{
				Position = UDim2.fromScale(0.5 + math.cos(angle) * endRadius, 0.48 + math.sin(angle) * endRadius * 0.85),
				Size = UDim2.fromOffset(2, 2),
				BackgroundTransparency = if converge then 0.15 else 1,
			}
		)
		tw.Completed:Wait()
		if px.Parent then
			px:Destroy()
		end
	end)
end

function ZenLoading:_spawnShockwaveRing(maxPx: number, color: Color3, duration: number)
	local ring = Instance.new("Frame")
	ring.Name = "ShockwaveRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.48)
	ring.Size = UDim2.fromOffset(24, 24)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 6
	ring.Parent = self.VFXLayer
	self:_trackTemp(ring)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = ring

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 4
	stroke.Transparency = 0.15
	stroke.Parent = ring

	local tw = self:_tween(ring, TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(maxPx, maxPx),
	})
	self:_tween(stroke, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Thickness = 0.5,
		Transparency = 1,
	})
	tw.Completed:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

-- Recursive fractal midpoint-displacement path generator for organic plasma arcs
local function buildFractalBoltPoints(p0: Vector2, p1: Vector2, depth: number, maxDisplace: number): { Vector2 }
	local pts: { Vector2 } = { p0, p1 }
	local disp = maxDisplace

	for level = 1, depth do
		local nextPts: { Vector2 } = table.create(#pts * 2 - 1)
		local bowBias = if level == 1 then ((math.random() > 0.5 and 1 or -1) * disp * 0.26) else 0
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			table.insert(nextPts, a)

			local seg = b - a
			local len = seg.Magnitude
			local mid = (a + b) * 0.5
			if len > 0.5 then
				local perp = Vector2.new(-seg.Y / len, seg.X / len)
				local jitter = (math.random() * 2 - 1) * disp + bowBias
				mid = mid + perp * jitter
			end
			table.insert(nextPts, mid)
		end
		table.insert(nextPts, pts[#pts])
		pts = nextPts
		disp *= 0.54
	end

	return pts
end

function ZenLoading:_spawnLightningBolt(
	startNorm: Vector2,
	endNorm: Vector2,
	subdivisionDepth: number,
	jaggedness: number,
	color: Color3,
	duration: number,
	branchCount: number?
)
	if self.IsDestroyed then
		return
	end
	local viewSize = self.Gui.AbsoluteSize
	if viewSize.X <= 0 or viewSize.Y <= 0 then
		viewSize = Vector2.new(1280, 720)
	end

	local p0 = Vector2.new(startNorm.X * viewSize.X, startNorm.Y * viewSize.Y)
	local p1 = Vector2.new(endNorm.X * viewSize.X, endNorm.Y * viewSize.Y)
	local totalLen = (p1 - p0).Magnitude
	if totalLen < 8 then
		return
	end

	-- Clamp depth (2..3 => 4..8 main segments) and branch count (0..2) for mobile/low-end performance
	local depth = math.clamp(if subdivisionDepth > 4 then 3 else subdivisionDepth, 2, 3)
	local maxBranches = math.clamp(if branchCount ~= nil then branchCount else 2, 0, 2)
	local scaledJagged = math.max(jaggedness, totalLen * 0.13)

	local container = Instance.new("Frame")
	container.Name = "LightningBolt"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ZIndex = 9
	container.Parent = self.VFXLayer
	self:_trackTemp(container)

	type BoltSegmentVisual = {
		core: Frame,
		aura: Frame,
		len: number,
		coreAlpha: number,
		auraAlpha: number,
		revealOrder: number,
	}

	local visuals: { BoltSegmentVisual } = {}
	local highlightColor = self.Config.Colors.Highlight

	local function addChainVisuals(
		pts: { Vector2 },
		rootCoreW: number,
		tipCoreW: number,
		rootAuraW: number,
		tipAuraW: number,
		coreAlpha: number,
		auraAlpha: number,
		orderOffset: number,
		orderSpan: number
	)
		local segCount = #pts - 1
		for i = 1, segCount do
			local a, b = pts[i], pts[i + 1]
			local delta = b - a
			local segLen = delta.Magnitude
			if segLen < 0.5 then
				continue
			end
			local mid = (a + b) * 0.5
			local angleDeg = math.deg(math.atan2(delta.Y, delta.X))
			local frac = (i - 0.5) / segCount

			local coreW = rootCoreW + (tipCoreW - rootCoreW) * frac
			local auraW = rootAuraW + (tipAuraW - rootAuraW) * frac
			local overlapLen = segLen + math.max(1.5, coreW * 0.75)

			-- Soft outer plasma aura bar (rounded capsule, zero hard-edged UIStroke)
			local aura = Instance.new("Frame")
			aura.Name = "PlasmaAura"
			aura.AnchorPoint = Vector2.new(0.5, 0.5)
			aura.Position = UDim2.fromOffset(mid.X, mid.Y)
			aura.Size = UDim2.fromOffset(overlapLen + auraW * 0.35, auraW)
			aura.Rotation = angleDeg
			aura.BackgroundColor3 = color
			aura.BackgroundTransparency = 1
			aura.BorderSizePixel = 0
			aura.ZIndex = 9
			aura.Parent = container

			local auraCorner = Instance.new("UICorner")
			auraCorner.CornerRadius = UDim.new(1, 0)
			auraCorner.Parent = aura

			-- White-hot tapered core bar (rounded capsule for seamless joints)
			local core = Instance.new("Frame")
			core.Name = "PlasmaCore"
			core.AnchorPoint = Vector2.new(0.5, 0.5)
			core.Position = UDim2.fromOffset(mid.X, mid.Y)
			core.Size = UDim2.fromOffset(overlapLen, coreW)
			core.Rotation = angleDeg
			core.BackgroundColor3 = highlightColor
			core.BackgroundTransparency = 1
			core.BorderSizePixel = 0
			core.ZIndex = 10
			core.Parent = container

			local coreCorner = Instance.new("UICorner")
			coreCorner.CornerRadius = UDim.new(1, 0)
			coreCorner.Parent = core

			table.insert(visuals, {
				core = core,
				aura = aura,
				len = overlapLen,
				coreAlpha = coreAlpha,
				auraAlpha = auraAlpha,
				revealOrder = orderOffset + (i / segCount) * orderSpan,
			})
		end
	end

	-- 1. Main fractal plasma channel (3.2px root tapering to 0.9px whip tip)
	local mainPoints = buildFractalBoltPoints(p0, p1, depth, scaledJagged)
	addChainVisuals(mainPoints, 3.2, 0.9, 10.5, 3.4, 0.04, 0.58, 0, 1.0)

	-- 2. Organic branching sub-bolts (~50% width, forking 20-45 deg off mid-bolt vertices)
	if maxBranches > 0 and #mainPoints >= 5 then
		local prevSide = if math.random() > 0.5 then 1 else -1
		local usedIdx = -1
		for bIdx = 1, maxBranches do
			local minVert = 2
			local maxVert = #mainPoints - 2
			local forkIdx = math.random(minVert, maxVert)
			if forkIdx == usedIdx and maxVert > minVert then
				forkIdx = if forkIdx < maxVert then forkIdx + 1 else forkIdx - 1
			end
			usedIdx = forkIdx

			local forkOrigin = mainPoints[forkIdx]
			local tangent = mainPoints[forkIdx + 1] - mainPoints[forkIdx - 1]
			if tangent.Magnitude > 0.5 then
				local baseAngle = math.atan2(tangent.Y, tangent.X)
				local side = if bIdx == 1 then prevSide else -prevSide
				local forkAngle = baseAngle + side * math.rad(20 + math.random() * 25)
				local remDist = (p1 - forkOrigin).Magnitude
				local branchLen = math.max(24, remDist * (0.34 + math.random() * 0.22))
				local branchTip = forkOrigin + Vector2.new(math.cos(forkAngle), math.sin(forkAngle)) * branchLen

				local branchPts = buildFractalBoltPoints(forkOrigin, branchTip, 2, branchLen * 0.16)
				local forkProgress = (forkIdx - 1) / (#mainPoints - 1)
				addChainVisuals(branchPts, 1.6, 0.55, 5.2, 1.8, 0.22, 0.70, forkProgress, 0.45)
			end
		end
	end

	-- 3. Soft Gaussian radial sparks at origin & impact endpoint (reuses self._glowContent)
	local originSpark, originIsImg = self:_createGlowObject(
		container,
		"BoltOriginSpark",
		UDim2.fromOffset(38, 38),
		UDim2.fromOffset(p0.X, p0.Y),
		self.Config.Colors.Accent,
		1,
		10,
		true
	)
	local endSpark, endIsImg = self:_createGlowObject(
		container,
		"BoltEndSpark",
		UDim2.fromOffset(26, 26),
		UDim2.fromOffset(p1.X, p1.Y),
		color,
		1,
		10,
		true
	)

	-- Sort visuals by revealOrder for crisp start -> tip progressive electric zip
	table.sort(visuals, function(a, b)
		return a.revealOrder < b.revealOrder
	end)

	-- 4. Progressive strike (~0.05s zip) -> quick plasma flicker -> smooth Exponential.Out thin & fade
	self:_spawn(function()
		local strikeTotal = self:_dur(math.clamp(duration * 0.18, 0.04, 0.06))
		local holdTime = self:_dur(math.clamp(duration * 0.22, 0.04, 0.08))
		local fadeTime = math.max(0.12, duration - 0.10)

		self:_setGlowTransparency(originSpark, originIsImg, 0.22)

		local totalSegs = #visuals
		local batchCount = 4
		local stepWait = strikeTotal / batchCount
		local cursor = 1
		for step = 1, batchCount do
			if not container.Parent or self.IsDestroyed then
				return
			end
			local targetIdx = if step == batchCount then totalSegs else math.floor((step / batchCount) * totalSegs)
			for i = cursor, targetIdx do
				local v = visuals[i]
				v.core.BackgroundTransparency = v.coreAlpha
				v.aura.BackgroundTransparency = v.auraAlpha
			end
			cursor = targetIdx + 1
			if step < batchCount then
				task.wait(stepWait)
			end
		end

		if not container.Parent or self.IsDestroyed then
			return
		end
		self:_setGlowTransparency(endSpark, endIsImg, 0.28)

		-- Brief organic plasma flicker
		task.wait(holdTime * 0.55)
		if not container.Parent or self.IsDestroyed then
			return
		end
		for _, v in ipairs(visuals) do
			v.core.BackgroundTransparency = math.clamp(v.coreAlpha + 0.42, 0, 1)
			v.aura.BackgroundTransparency = math.clamp(v.auraAlpha + 0.20, 0, 1)
		end
		task.wait(holdTime * 0.45)
		if not container.Parent or self.IsDestroyed then
			return
		end
		for _, v in ipairs(visuals) do
			v.core.BackgroundTransparency = v.coreAlpha
			v.aura.BackgroundTransparency = v.auraAlpha
		end

		-- Smooth Exponential.Out dissipation: thin out & fade simultaneously
		local fadeInfo = TweenInfo.new(fadeTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		for _, v in ipairs(visuals) do
			self:_tween(v.core, fadeInfo, {
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(v.len, 0.35),
			})
			self:_tween(v.aura, fadeInfo, {
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(v.len, 1.0),
			})
		end
		self:_tweenGlowTransparency(originSpark, originIsImg, fadeInfo, 1)
		self:_tweenGlowTransparency(endSpark, endIsImg, fadeInfo, 1)
		self:_tween(originSpark, fadeInfo, { Size = UDim2.fromOffset(10, 10) })
		self:_tween(endSpark, fadeInfo, { Size = UDim2.fromOffset(8, 8) })

		task.wait(self:_dur(fadeTime) + 0.03)
		if container.Parent then
			container:Destroy()
		end
	end)
end

-- Spawns soft glowing radial bokeh particles & starts unified RenderStepped loop
-- (counter-rotates all 3 concentric HUD rings + gently floats & pulses bokeh orbs)
function ZenLoading:_startHudAndBokehLoop()
	if self._renderConn then
		return
	end
	local colors = self.Config.Colors

	if #self._ambientParticles == 0 then
		local count = self.Config.Performance.AmbientParticleCount or 26
		for i = 1, count do
			local isLarge = (i % 5 == 0)
			local sz = if isLarge then math.random(22, 34) elseif (i % 2 == 0) then math.random(12, 20) else math.random(7, 11)
			local orbColor = if i % 4 == 0 then colors.Highlight elseif i % 2 == 0 then colors.Accent else colors.Primary
			local orb, isImg = self:_createGlowObject(
				self.VFXLayer,
				"BokehParticle_" .. tostring(i),
				UDim2.fromOffset(sz, sz),
				UDim2.fromScale(math.random(), math.random()),
				orbColor,
				1,
				5,
				true
			)
			self:_trackTemp(orb)

			local targetAlpha = if isLarge then (0.48 + math.random() * 0.25) else (0.28 + math.random() * 0.35)
			self:_tweenGlowTransparency(
				orb,
				isImg,
				TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				targetAlpha
			)

			table.insert(self._ambientParticles, {
				obj = orb,
				isImage = isImg,
				vx = (math.random() - 0.5) * 0.016,
				vy = -(0.010 + math.random() * 0.022),
				baseAlpha = targetAlpha,
				phase = math.random() * math.pi * 2,
				freq = 1.4 + math.random() * 1.4,
			})
		end
	end

	local outerSpeed = self.Config.HudRings.OuterSpeed or 10
	local midSpeed = self.Config.HudRings.MiddleSpeed or -16
	local innerSpeed = self.Config.HudRings.InnerSpeed or 7
	local elapsed = 0

	self._renderConn = RunService.RenderStepped:Connect(function(dt: number)
		if self.IsDestroyed then
			return
		end
		local scaledDt = math.min(dt, 0.1) * self.Speed
		elapsed += scaledDt

		-- Smooth counter-rotation of the 3 concentric circular HUD rings
		self.OuterHudRing.Rotation = (self.OuterHudRing.Rotation + outerSpeed * scaledDt) % 360
		self.MiddleHudRing.Rotation = (self.MiddleHudRing.Rotation + midSpeed * scaledDt) % 360
		self.InnerHudRing.Rotation = (self.InnerHudRing.Rotation + innerSpeed * scaledDt) % 360

		-- Gentle floating drift & opacity pulse on soft glowing bokeh particles
		for _, item in ipairs(self._ambientParticles) do
			if item.obj.Parent then
				local pos = item.obj.Position
				local nx = (pos.X.Scale + item.vx * scaledDt) % 1
				local ny = pos.Y.Scale + item.vy * scaledDt
				if ny < -0.06 then
					ny = 1.06
					nx = math.random()
				end
				item.obj.Position = UDim2.fromScale(nx, ny)
				local pulse = math.sin(elapsed * item.freq + item.phase) * 0.18
				self:_setGlowTransparency(item.obj, item.isImage, math.clamp(item.baseAlpha + pulse, 0.14, 0.92))
			end
		end
	end)
end

-- Periodic smooth UIGradient sheen sweeping across ZEN HUB
function ZenLoading:_startTitleSheenLoop()
	if self._sheenThread then
		return
	end
	self.TitleSheen.TextTransparency = 0
	self._sheenThread = self:_spawn(function()
		while not self.IsDestroyed do
			self.TitleSheenGrad.Offset = Vector2.new(-1.15, 0)
			local tw = self:_tween(self.TitleSheenGrad, TweenInfo.new(0.85, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
				Offset = Vector2.new(1.15, 0),
			})
			tw.Completed:Wait()
			task.wait(self:_dur(2.2))
		end
	end)
end

function ZenLoading:_revealConcentricHudRings()
	self:_startHudAndBokehLoop()

	self:_tween(self.HudRingsScale, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Scale = 1,
	})
	for _, item in ipairs(self._ringStrokes) do
		self:_tween(item.stroke, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Transparency = item.targetAlpha,
		})
	end
	for _, tick in ipairs(self._ringTicks) do
		self:_tween(tick.frame, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundTransparency = tick.targetAlpha,
		})
	end
	for _, node in ipairs(self._cardinalNodes) do
		self:_tween(node.frame, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundTransparency = node.targetAlpha,
		})
		self:_tween(node.stroke, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Transparency = node.strokeAlpha,
		})
	end
end

-- PHASE 1: Dark Void Intro & Energy Convergence
function ZenLoading:_runPhase1()
	local dur = self.Config.Durations.Phase1_DarkIntro
	local colors = self.Config.Colors

	self:_tween(self.HorizonLine, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.new(0.68, 0, 0, 1),
	})
	self:_tween(self.CoreSpark, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0,
		Size = UDim2.fromOffset(12, 12),
	})
	self:_tween(self.CoreStroke, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Transparency = 0.15,
		Thickness = 6,
	})

	self:_spawnOrbitalSlashArc(340, 90, 3.5, -40, 260, colors.Primary, dur * 0.85)
	self:_spawnOrbitalSlashArc(270, 68, 2.5, 140, -240, colors.Accent, dur * 0.80)

	self:_tween(self.BloomScale, TweenInfo.new(dur * 0.85, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Scale = 0.58,
	})
	for _, bloom in ipairs(self._centerBlooms) do
		self:_tweenGlowTransparency(
			bloom.obj,
			bloom.isImage,
			TweenInfo.new(dur * 0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			math.clamp(bloom.targetAlpha + 0.16, 0, 1)
		)
	end

	local pCount = self.Config.Performance.ConvergePixelCount
	for i = 1, pCount do
		self:_spawnGlitchPixel(true, ((i - 1) / pCount) * (dur * 0.55))
	end

	task.wait(self:_dur(dur * 0.72))
	self:_tween(self.CoreSpark, TweenInfo.new(dur * 0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
		Size = UDim2.fromOffset(26, 26),
	})
	self:_tween(self.CoreStroke, TweenInfo.new(dur * 0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
		Color = colors.Highlight,
		Thickness = 11,
	})
	task.wait(self:_dur(dur * 0.28))
end

-- PHASE 2: Neon Detonation & Radial Bloom Burst
function ZenLoading:_runPhase2()
	local dur = self.Config.Durations.Phase2_Explosion
	local colors = self.Config.Colors

	self.FlashOverlay.BackgroundTransparency = 0.24
	self:_tween(self.FlashOverlay, TweenInfo.new(0.3, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	self:_tween(self.CoreSpark, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(68, 68),
		BackgroundTransparency = 1,
	})
	self:_tween(self.CoreStroke, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Transparency = 1,
	})

	self:_tween(self.BloomScale, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Scale = 1.0,
	})
	for _, bloom in ipairs(self._centerBlooms) do
		self:_tweenGlowTransparency(
			bloom.obj,
			bloom.isImage,
			TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			bloom.targetAlpha
		)
	end

	self:_spawnOrbitalSlashArc(80, 460, 5, 0, 320, colors.Primary, 0.75)
	self:_spawnOrbitalSlashArc(60, 380, 3.5, 180, -290, colors.Highlight, 0.68)
	self:_spawnShockwaveRing(560, colors.Accent, 0.65)
	self:_spawnNeedleStarburst(self.Config.Performance.StarburstRayCount, 220, 580, dur * 0.9)

	for _ = 1, self.Config.Performance.ExplosionShardCount do
		self:_spawnGlitchPixel(false, 0)
	end

	local boltCount = math.clamp(self.Config.Performance.LightningBurstCount or 6, 2, 6)
	for i = 1, boltCount do
		local angle = (math.pi * 2 / boltCount) * i + (math.random() - 0.5) * 0.42
		local reachX = 0.28 + math.random() * 0.10
		local reachY = 0.24 + math.random() * 0.09
		local stagger = (i - 1) * 0.014
		self:_spawn(function()
			if stagger > 0 then
				task.wait(self:_dur(stagger))
			end
			if self.IsDestroyed then
				return
			end
			self:_spawnLightningBolt(
				Vector2.new(0.5, 0.48),
				Vector2.new(0.5 + math.cos(angle) * reachX, 0.48 + math.sin(angle) * reachY),
				3,
				28,
				if i % 2 == 0 then colors.Primary else colors.Secondary,
				0.34,
				2
			)
		end)
	end

	task.wait(self:_dur(dur * 0.36))
	local aftershockCount = math.clamp(math.floor(boltCount * 0.5), 2, 3)
	for i = 1, aftershockCount do
		local angle = (math.pi * 2 / aftershockCount) * i + math.random() * 0.9
		self:_spawnLightningBolt(
			Vector2.new(0.5, 0.48),
			Vector2.new(0.5 + math.cos(angle) * 0.35, 0.48 + math.sin(angle) * 0.29),
			3,
			32,
			colors.Accent,
			0.30,
			1
		)
	end
	task.wait(self:_dur(dur * 0.64))
end

-- PHASE 3: Concentric HUD Rings, Metallic Crown & ZEN HUB Typography Reveal
function ZenLoading:_runPhase3()
	local dur = self.Config.Durations.Phase3_LogoReveal
	local colors = self.Config.Colors

	self:_revealConcentricHudRings()

	-- Snappy Exponential Out logo reveal
	self.LogoGroup.Rotation = -4
	self.LogoScale.Scale = 1.32
	self:_tween(self.LogoGroup, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Rotation = 0,
	})
	self:_tween(self.LogoScale, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Scale = 1,
	})
	self:_tween(self.TitleLabel, TweenInfo.new(dur * 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		TextTransparency = 0,
	})
	self:_tween(self.TitleStroke, TweenInfo.new(dur * 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Transparency = 0.22,
	})
	self:_tweenGlowTransparency(
		self._titleBloom,
		self._titleBloomIsImg,
		TweenInfo.new(dur * 0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		0.48
	)

	-- Crisp 0.24s chromatic snap-in echoes
	self.TitleEchoL.Position = UDim2.new(0.5, -10, 0, 43)
	self.TitleEchoR.Position = UDim2.new(0.5, 10, 0, 45)
	self.TitleEchoL.TextTransparency = 0.38
	self.TitleEchoR.TextTransparency = 0.38
	self:_tween(self.TitleEchoL, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 44),
		TextTransparency = 1,
	})
	self:_tween(self.TitleEchoR, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 44),
		TextTransparency = 1,
	})

	-- Metallic Crown drop-in with soft halo
	if self.Config.ShowCrown then
		self:_tween(self.Crown, TweenInfo.new(dur * 0.48, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 144),
		})
		self:_tween(self.CrownScale, TweenInfo.new(dur * 0.48, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Scale = 1,
		})
		self:_tweenGlowTransparency(
			self._crownHalo,
			self._crownHaloIsImg,
			TweenInfo.new(dur * 0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			0.52
		)
		if self._crownImage then
			self:_tween(self._crownImage, TweenInfo.new(dur * 0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				ImageTransparency = 0,
			})
		end
		for _, part in ipairs(self._crownFallbackParts) do
			self:_tween(part.frame, TweenInfo.new(dur * 0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				BackgroundTransparency = 0,
			})
			if part.stroke then
				self:_tween(part.stroke, TweenInfo.new(dur * 0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Transparency = 0.15,
				})
			end
		end
	end

	-- Subtle organic plasma arc accent sweeping behind title reveal
	self:_spawn(function()
		for i = 1, 2 do
			local side = if i == 1 then 1 else -1
			self:_spawnLightningBolt(
				Vector2.new(0.5 + side * 0.20, 0.42 + (math.random() - 0.5) * 0.05),
				Vector2.new(0.5 - side * 0.18, 0.48 + (math.random() - 0.5) * 0.05),
				3,
				22,
				if i == 1 then colors.Primary else colors.Accent,
				0.28,
				1
			)
			task.wait(self:_dur(0.18))
		end
	end)

	task.wait(self:_dur(dur * 0.28))

	-- Subtitle MACRO PVP + smooth outward-fading horizontal neon wings
	self:_tween(self.SubtitleLabel, TweenInfo.new(dur * 0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 102),
		TextTransparency = 0,
	})
	self:_tween(self.SubtitleStroke, TweenInfo.new(dur * 0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Transparency = 0.35,
	})
	self:_tween(self.LeftLine, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(112, 2),
		BackgroundTransparency = 0.08,
	})
	self:_tween(self.RightLine, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(112, 2),
		BackgroundTransparency = 0.08,
	})
	self:_tween(self.LeftLineSub, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(72, 1),
		BackgroundTransparency = 0.35,
	})
	self:_tween(self.RightLineSub, TweenInfo.new(dur * 0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(72, 1),
		BackgroundTransparency = 0.35,
	})

	-- Begin periodic smooth UIGradient sheen across ZEN HUB
	self:_startTitleSheenLoop()

	task.wait(self:_dur(dur * 0.72))
end

-- PHASE 4: Glassmorphism Loading Bar & Smooth Leading-Edge Tip Glow
function ZenLoading:_runPhase4()
	local dur = self.Config.Durations.Phase4_Loading
	self:_startHudAndBokehLoop()
	self:_startTitleSheenLoop()

	self.LoadingCard.Position = UDim2.new(0.5, 0, 0, 356)
	self:_tween(self.LoadingCard, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 342),
		BackgroundTransparency = 0.14,
	})
	self:_tween(self.CardStroke, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Transparency = 0.22,
	})
	self:_tween(self.StatusLabel, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		TextTransparency = 0,
	})
	self:_tween(self.PercentLabel, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		TextTransparency = 0,
	})
	self:_tween(self.ProgressTrack, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.16,
	})
	self:_tween(self.TrackStroke, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Transparency = 0.32,
	})

	self.ProgressTipGlow.Visible = true
	self.ProgressTipGlow.Position = UDim2.fromScale(0, 0.5)
	self:_setGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, 1)

	local shimmerActive = true
	self:_spawn(function()
		while shimmerActive and not self.IsDestroyed do
			self.Shimmer.Position = UDim2.fromScale(-0.25, 0.5)
			local tw = self:_tween(self.Shimmer, TweenInfo.new(0.85, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
				Position = UDim2.fromScale(1.25, 0.5),
			})
			tw.Completed:Wait()
			task.wait(self:_dur(0.18))
		end
	end)

	local totalScaled = self:_dur(dur)
	local elapsed = 0
	local done = false

	if self._progressConn then
		self._progressConn:Disconnect()
		self._progressConn = nil
	end

	self._progressConn = RunService.Heartbeat:Connect(function(dt: number)
		if self.IsDestroyed then
			done = true
			return
		end
		elapsed += dt
		local t = math.clamp(elapsed / totalScaled, 0, 1)
		-- Smooth Quintic S-curve ease-in-out
		local eased = if t < 0.5
			then 16 * t * t * t * t * t
			else 1 - math.pow(-2 * t + 2, 5) / 2

		self.ProgressFill.Size = UDim2.fromScale(eased, 1)
		self.ProgressTipGlow.Position = UDim2.fromScale(eased, 0.5)
		local tipAlpha = if eased < 0.02 then 1 else math.clamp(1 - eased * 12, 0.14, 1)
		self:_setGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, tipAlpha)
		self.PercentLabel.Text = string.format("%d%%", math.floor(eased * 100 + 0.5))

		if t >= 1 then
			done = true
		end
	end)

	while not done and not self.IsDestroyed do
		task.wait(0.03)
	end

	if self._progressConn then
		self._progressConn:Disconnect()
		self._progressConn = nil
	end
	shimmerActive = false

	if not self.IsDestroyed then
		self.ProgressFill.Size = UDim2.fromScale(1, 1)
		self.ProgressTipGlow.Position = UDim2.fromScale(1, 0.5)
		self:_setGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, 0.14)
		self.PercentLabel.Text = "100%"
	end
end

-- PHASE 5: Final Hold & Ambient Atmospheric Pulse
function ZenLoading:_runPhase5()
	local dur = self.Config.Durations.Phase5_FinalHold
	self:_startHudAndBokehLoop()
	self:_startTitleSheenLoop()

	local pulseCycles = math.max(1, math.floor(dur / 1.1))
	self:_tween(
		self.BloomScale,
		TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, pulseCycles, true),
		{ Scale = 1.09 }
	)
	self:_tweenGlowTransparency(
		self._titleBloom,
		self._titleBloomIsImg,
		TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, pulseCycles, true),
		0.36
	)

	task.wait(self:_dur(dur))

	if self.Config.AutoFadeOutOnComplete and not self.IsDestroyed then
		self:_fadeOut()
	end
end

function ZenLoading:_fadeOut()
	local fadeDur = self.Config.Durations.FadeOut
	local fadeInfo = TweenInfo.new(fadeDur, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	self:_tween(self.Root, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.HorizonLine, fadeInfo, { BackgroundTransparency = 1 })
	for _, wisp in ipairs(self._nebulaWisps) do
		self:_tweenGlowTransparency(wisp.obj, wisp.isImage, fadeInfo, 1)
	end
	for _, trace in ipairs(self._techTraces) do
		self:_tween(trace, fadeInfo, { BackgroundTransparency = 1 })
	end
	for _, bloom in ipairs(self._centerBlooms) do
		self:_tweenGlowTransparency(bloom.obj, bloom.isImage, fadeInfo, 1)
	end
	for _, item in ipairs(self._ringStrokes) do
		self:_tween(item.stroke, fadeInfo, { Transparency = 1 })
	end
	for _, tick in ipairs(self._ringTicks) do
		self:_tween(tick.frame, fadeInfo, { BackgroundTransparency = 1 })
	end
	for _, node in ipairs(self._cardinalNodes) do
		self:_tween(node.frame, fadeInfo, { BackgroundTransparency = 1 })
		self:_tween(node.stroke, fadeInfo, { Transparency = 1 })
	end
	for _, p in ipairs(self._ambientParticles) do
		if p.obj.Parent then
			self:_tweenGlowTransparency(p.obj, p.isImage, fadeInfo, 1)
		end
	end

	self:_tweenGlowTransparency(self._crownHalo, self._crownHaloIsImg, fadeInfo, 1)
	if self._crownImage then
		self:_tween(self._crownImage, fadeInfo, { ImageTransparency = 1 })
	end
	for _, part in ipairs(self._crownFallbackParts) do
		self:_tween(part.frame, fadeInfo, { BackgroundTransparency = 1 })
		if part.stroke then
			self:_tween(part.stroke, fadeInfo, { Transparency = 1 })
		end
	end

	self:_tweenGlowTransparency(self._titleBloom, self._titleBloomIsImg, fadeInfo, 1)
	self:_tween(self.TitleLabel, fadeInfo, { TextTransparency = 1 })
	self:_tween(self.TitleStroke, fadeInfo, { Transparency = 1 })
	self:_tween(self.TitleSheen, fadeInfo, { TextTransparency = 1 })
	self:_tween(self.SubtitleLabel, fadeInfo, { TextTransparency = 1 })
	self:_tween(self.SubtitleStroke, fadeInfo, { Transparency = 1 })
	self:_tween(self.LeftLine, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.RightLine, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.LeftLineSub, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.RightLineSub, fadeInfo, { BackgroundTransparency = 1 })

	self:_tween(self.LoadingCard, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.CardStroke, fadeInfo, { Transparency = 1 })
	self:_tween(self.StatusLabel, fadeInfo, { TextTransparency = 1 })
	self:_tween(self.PercentLabel, fadeInfo, { TextTransparency = 1 })
	self:_tween(self.ProgressTrack, fadeInfo, { BackgroundTransparency = 1 })
	self:_tween(self.TrackStroke, fadeInfo, { Transparency = 1 })
	self:_tween(self.ProgressFill, fadeInfo, { BackgroundTransparency = 1 })
	self:_tweenGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, fadeInfo, 1)

	task.wait(self:_dur(fadeDur))
	self:_stopRenderLoop()
	if self._sheenThread and self._sheenThread ~= coroutine.running() then
		pcall(task.cancel, self._sheenThread)
	end
	self._sheenThread = nil
end

function ZenLoading:_showLogoImmediate(showCompletedBar: boolean)
	self.BloomScale.Scale = 1.0
	for _, bloom in ipairs(self._centerBlooms) do
		self:_setGlowTransparency(bloom.obj, bloom.isImage, bloom.targetAlpha)
	end

	self.HudRingsScale.Scale = 1
	for _, item in ipairs(self._ringStrokes) do
		item.stroke.Transparency = item.targetAlpha
	end
	for _, tick in ipairs(self._ringTicks) do
		tick.frame.BackgroundTransparency = tick.targetAlpha
	end
	for _, node in ipairs(self._cardinalNodes) do
		node.frame.BackgroundTransparency = node.targetAlpha
		node.stroke.Transparency = node.strokeAlpha
	end

	self.LogoGroup.Rotation = 0
	self.LogoScale.Scale = 1
	self:_setGlowTransparency(self._titleBloom, self._titleBloomIsImg, 0.48)
	self.TitleLabel.TextTransparency = 0
	self.TitleStroke.Transparency = 0.22

	self.SubtitleLabel.Position = UDim2.new(0.5, 0, 0, 102)
	self.SubtitleLabel.TextTransparency = 0
	self.SubtitleStroke.Transparency = 0.35
	self.LeftLine.Size = UDim2.fromOffset(112, 2)
	self.LeftLine.BackgroundTransparency = 0.08
	self.RightLine.Size = UDim2.fromOffset(112, 2)
	self.RightLine.BackgroundTransparency = 0.08
	self.LeftLineSub.Size = UDim2.fromOffset(72, 1)
	self.LeftLineSub.BackgroundTransparency = 0.35
	self.RightLineSub.Size = UDim2.fromOffset(72, 1)
	self.RightLineSub.BackgroundTransparency = 0.35

	if self.Config.ShowCrown then
		self.Crown.Position = UDim2.new(0.5, 0, 0, 144)
		self.CrownScale.Scale = 1
		self:_setGlowTransparency(self._crownHalo, self._crownHaloIsImg, 0.52)
		if self._crownImage then
			self._crownImage.ImageTransparency = 0
		end
		for _, part in ipairs(self._crownFallbackParts) do
			part.frame.BackgroundTransparency = 0
			if part.stroke then
				part.stroke.Transparency = 0.15
			end
		end
	end

	if showCompletedBar then
		self.LoadingCard.Position = UDim2.new(0.5, 0, 0, 342)
		self.LoadingCard.BackgroundTransparency = 0.14
		self.CardStroke.Transparency = 0.22
		self.StatusLabel.TextTransparency = 0
		self.PercentLabel.TextTransparency = 0
		self.PercentLabel.Text = "100%"
		self.ProgressTrack.BackgroundTransparency = 0.16
		self.TrackStroke.Transparency = 0.32
		self.ProgressFill.Size = UDim2.fromScale(1, 1)
		self.ProgressTipGlow.Visible = true
		self.ProgressTipGlow.Position = UDim2.fromScale(1, 0.5)
		self:_setGlowTransparency(self.ProgressTipGlow, self._tipGlowIsImg, 0.14)
	end

	self:_startHudAndBokehLoop()
	self:_startTitleSheenLoop()
end

--------------------------------------------------------------------------------
-- [[ 8. PUBLIC API & CLEANUP ]]
--------------------------------------------------------------------------------

function ZenLoading:Play(onComplete: (() -> ())?)
	if self.IsDestroyed then
		return
	end
	self:_clearActiveEffects()
	self:_resetVisualState()
	self._runId += 1
	local myRunId = self._runId
	self.IsPlaying = true
	self._onComplete = onComplete

	self:_spawn(function()
		self:_runPhase1()
		if self._runId ~= myRunId or self.IsDestroyed then
			return
		end
		self:_runPhase2()
		if self._runId ~= myRunId or self.IsDestroyed then
			return
		end
		self:_runPhase3()
		if self._runId ~= myRunId or self.IsDestroyed then
			return
		end
		self:_runPhase4()
		if self._runId ~= myRunId or self.IsDestroyed then
			return
		end
		self:_runPhase5()
		if self._runId ~= myRunId or self.IsDestroyed then
			return
		end
		self.IsPlaying = false
		if self._onComplete then
			self._onComplete()
		end
	end)
end

function ZenLoading:PlayPhase(phaseIndex: number)
	if self.IsDestroyed then
		return
	end
	self:_clearActiveEffects()
	self:_resetVisualState()
	self._runId += 1
	local myRunId = self._runId
	self.IsPlaying = true

	self:_spawn(function()
		if phaseIndex == 1 then
			self:_runPhase1()
		elseif phaseIndex == 2 then
			self:_runPhase2()
		elseif phaseIndex == 3 then
			self.BloomScale.Scale = 1.0
			for _, bloom in ipairs(self._centerBlooms) do
				self:_setGlowTransparency(bloom.obj, bloom.isImage, bloom.targetAlpha)
			end
			self:_runPhase3()
		elseif phaseIndex == 4 then
			self:_showLogoImmediate(false)
			self:_runPhase4()
		elseif phaseIndex == 5 then
			self:_showLogoImmediate(true)
			self:_runPhase5()
		end
		if self._runId == myRunId then
			self.IsPlaying = false
		end
	end)
end

function ZenLoading:Replay()
	self:Play(self._onComplete)
end

function ZenLoading:Skip()
	if self.IsDestroyed then
		return
	end
	self._runId += 1
	self:_clearActiveEffects()
	self:_resetVisualState()
	self:_showLogoImmediate(true)
	self.IsPlaying = false
	if self.Config.AutoFadeOutOnComplete then
		self:_spawn(function()
			self:_fadeOut()
			if self._onComplete then
				self._onComplete()
			end
		end)
	else
		if self._onComplete then
			self._onComplete()
		end
	end
end

function ZenLoading:SetSpeed(multiplier: number)
	self.Speed = math.clamp(multiplier, 0.25, 4)
end

function ZenLoading:Destroy()
	if self.IsDestroyed then
		return
	end
	self.IsDestroyed = true
	self.IsPlaying = false
	self._runId += 1
	self:_clearActiveEffects()

	for _, conn in ipairs(self._connections) do
		conn:Disconnect()
	end
	table.clear(self._connections)

	if self.Gui then
		self.Gui:Destroy()
		self.Gui = nil
	end

	for _, img in ipairs(self._editableImages) do
		pcall(function()
			img:Destroy()
		end)
	end
	table.clear(self._editableImages)
	self._glowContent = nil
	self._crownContent = nil
end

return ZenLoading
]===]
SOURCES["Components"] = [===[
--[[
    ZEN AUTO COMBO - Components.lua
    Trách nhiệm: Lớp adapter thống nhất chuyển toàn bộ control sang ZenUI (pure-Luau Dark Glassmorphic UI),
    giữ nguyên chữ ký gọi và toàn bộ callback nghiệp vụ cho 6 module chức năng.
]]

local Components = {}

local function resolveTarget(tabOrProxy)
    if type(tabOrProxy) == "table" and tabOrProxy._container then
        return tabOrProxy._container
    end
    return tabOrProxy
end

function Components.Notify(Library, Core, title, content, duration, _icon)
    if not Library or type(Library.Notify) ~= "function" then
        return
    end
    Core.SafeCall("Components.Notify", function()
        Library:Notify(tostring(title or ""), tostring(content or ""), tonumber(duration) or 4)
    end)
end

function Components.Section(tabOrProxy, Core, title)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Section", function()
        return target:AddSection(tostring(title or "MỤC"))
    end)
    return ok and obj or nil
end

function Components.Divider(tabOrProxy, Core, _title)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Divider", function()
        return target:AddDivider()
    end)
    return ok and obj or nil
end

function Components.Label(tabOrProxy, Core, text)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Label", function()
        return target:AddLabel(tostring(text or ""))
    end)
    return ok and obj or nil
end

function Components.Paragraph(tabOrProxy, Core, title, desc)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Paragraph", function()
        return target:AddParagraph(tostring(title or ""), tostring(desc or ""))
    end)
    return ok and obj or nil
end

function Components.UpdateParagraph(paragraphObj, Core, title, desc)
    if not paragraphObj then
        return
    end
    Core.SafeCall("Components.UpdateParagraph", function()
        if type(paragraphObj.Update) == "function" then
            paragraphObj:Update(tostring(title or ""), tostring(desc or ""))
        elseif type(paragraphObj.SetText) == "function" then
            local fullText = (desc and #tostring(desc) > 0)
                and (tostring(title or "") .. "\n" .. tostring(desc))
                or tostring(title or "")
            paragraphObj:SetText(fullText)
        end
    end)
end

function Components.DualButtons(tabOrProxy, Core, leftSpec, rightSpec)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.DualButtons", function()
        local leftTitle = tostring((leftSpec and (leftSpec.Text or leftSpec.Title)) or "Trái")
        local rightTitle = tostring((rightSpec and (rightSpec.Text or rightSpec.Title)) or "Phải")
        local leftCb = leftSpec and leftSpec.Callback
        local rightCb = rightSpec and rightSpec.Callback
        return target:AddDualButtons({
            Left = {
                Text = leftTitle,
                Desc = tostring((leftSpec and leftSpec.Desc) or ""),
                Callback = function()
                    if type(leftCb) == "function" then
                        Core.SafeCall("Button:" .. leftTitle, leftCb)
                    end
                end,
            },
            Right = {
                Text = rightTitle,
                Desc = tostring((rightSpec and rightSpec.Desc) or ""),
                Callback = function()
                    if type(rightCb) == "function" then
                        Core.SafeCall("Button:" .. rightTitle, rightCb)
                    end
                end,
            },
        })
    end)
    return ok and obj or nil
end

function Components.Button(tabOrProxy, Core, title, desc, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Button", function()
        return target:AddButton(tostring(title or "Nút bấm"), tostring(desc or ""), function()
            Core.SafeCall("Button:" .. tostring(title), callback)
        end)
    end)
    return ok and obj or nil
end

function Components.Toggle(tabOrProxy, Core, title, desc, defaultValue, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Toggle", function()
        return target:AddToggle(tostring(title or "Bật/Tắt"), tostring(desc or ""), defaultValue == true, function(val)
            Core.SafeCall("Toggle:" .. tostring(title), callback, val)
        end)
    end)
    return ok and obj or nil
end

function Components.Dropdown(tabOrProxy, Core, title, desc, values, defaultValue, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Dropdown", function()
        return target:AddDropdown(tostring(title or "Danh sách"), tostring(desc or ""), values or {}, defaultValue, function(val)
            Core.SafeCall("Dropdown:" .. tostring(title), callback, val)
        end)
    end)
    return ok and obj or nil
end

function Components.Slider(tabOrProxy, Core, title, desc, minVal, maxVal, defaultVal, step, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Slider", function()
        return target:AddSlider(
            tostring(title or "Thanh trượt"),
            tostring(desc or ""),
            minVal or 0,
            maxVal or 100,
            defaultVal or minVal or 0,
            step or 1,
            function(val)
                Core.SafeCall("Slider:" .. tostring(title), callback, val)
            end
        )
    end)
    return ok and obj or nil
end

function Components.Input(tabOrProxy, Core, title, desc, placeholder, defaultVal, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Input", function()
        return target:AddInput(
            tostring(title or "Ô nhập"),
            tostring(desc or ""),
            tostring(placeholder or ""),
            tostring(defaultVal or ""),
            function(val)
                Core.SafeCall("Input:" .. tostring(title), callback, val)
            end
        )
    end)
    return ok and obj or nil
end

function Components.Keybind(tabOrProxy, Core, title, desc, defaultKey, callback)
    local target = resolveTarget(tabOrProxy)
    local ok, obj = Core.SafeCall("Components.Keybind", function()
        return target:AddKeybind(tostring(title or "Phím tắt"), tostring(desc or ""), tostring(defaultKey or "Insert"), function(key)
            Core.SafeCall("Keybind:" .. tostring(title), callback, key)
        end)
    end)
    return ok and obj or nil
end

return Components
]===]
SOURCES["AutoCombo"] = [===[
--[[
    ZEN AUTO COMBO - AutoCombo.lua
    Trách nhiệm: Hệ thống Macro Combo (1-Key Toggle) + Target ESP + Pure Silent Aim:
    - KHÔNG BAO GIỜ tự động tung combo. Bấm phím Macro (mặc định F6) lần 1 để chạy combo,
      bấm lần 2 khi đang chạy để hủy ngay lập tức và thả toàn bộ phím.
    - Pure Silent Aim (ReplicatedStorage.Mouse + LocalPlayer:GetMouse() __index + Tool.MousePos),
      KHÔNG xoay Camera.
    - Hỗ trợ Target Selection (Nearest / Closest To Crosshair / Máu thấp nhất, Players Only / Players+NPC),
      Movement Prediction, FaceTargetOnCast, Target ESP, Auto Buso Haki (J) định kỳ,
      full sequence parsing + TOOL_ALIASES + CustomComboBuilder hooks.
]]

local AutoCombo = {}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")

local CONFIG_PATH = "ZenHub/autocombo.json"
local COMBO_TIMEOUT = 25

local KEYCODE_MAP = {
    ["1"] = Enum.KeyCode.One,
    ["2"] = Enum.KeyCode.Two,
    ["3"] = Enum.KeyCode.Three,
    ["4"] = Enum.KeyCode.Four,
    ["5"] = Enum.KeyCode.Five,
    ["6"] = Enum.KeyCode.Six,
    ["7"] = Enum.KeyCode.Seven,
    ["8"] = Enum.KeyCode.Eight,
    ["9"] = Enum.KeyCode.Nine,
    Q = Enum.KeyCode.Q,
    E = Enum.KeyCode.E,
    R = Enum.KeyCode.R,
    T = Enum.KeyCode.T,
    F = Enum.KeyCode.F,
    J = Enum.KeyCode.J,
    Z = Enum.KeyCode.Z,
    X = Enum.KeyCode.X,
    C = Enum.KeyCode.C,
    V = Enum.KeyCode.V,
    G = Enum.KeyCode.G,
    SPACE = Enum.KeyCode.Space,
}

local SLOT_KEYS = {
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true,
    ["6"] = true, ["7"] = true, ["8"] = true, ["9"] = true,
}

local DEFAULT_CFG = {
    ConfigVersion = 34,
    TriggerKey = "F6",
    DetectionRange = 350,
    ComboRange = 200,
    TargetPriority = "Nearest",
    TargetMode = "Players Only",
    SavedCombo = "Không có",
    SequenceText = "",
    StepDelay = 0.04,
    SlotDelay = 0.12,
    FastComboMode = true,
    FaceTargetOnCast = true,
    AutoBusoHaki = true,
    IgnoreTeammates = true,
    RequirePvPCheck = true,
    CancelOnTargetLost = true,
    TargetESP = true,
    SilentAim = true,
    PredictMovement = true,
    PredictStrength = 1.0,
}

local isBloxFruits = ReplicatedStorage:FindFirstChild("AllianceUtil") ~= nil

local okGlobal, bfGlobalTable = pcall(function()
    local mod = ReplicatedStorage:FindFirstChild("Global")
    if mod and mod:IsA("ModuleScript") then
        return require(mod)
    end
    return nil
end)
if not okGlobal or type(bfGlobalTable) ~= "table" then
    bfGlobalTable = nil
end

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

local function parseSequence(seqText)
    local steps = {}
    for token in string.gmatch(tostring(seqText or ""), "[^,]+") do
        local clean = string.gsub(token, "^%s*(.-)%s*$", "%1")
        if #clean > 0 then
            if SLOT_KEYS[clean] then
                table.insert(steps, {
                    Kind = "Slot",
                    Key = clean,
                    HoldDuration = 0,
                    Label = "Slot " .. clean,
                })
            else
                local parenKey, parenSec = string.match(clean, "^([A-Za-z])%((%d+%.?%d*)s?%)$")
                if parenKey and parenSec then
                    local k = string.upper(parenKey)
                    local sec = tonumber(parenSec) or 0
                    if KEYCODE_MAP[k] then
                        table.insert(steps, {
                            Kind = "Skill",
                            Key = k,
                            HoldDuration = math.clamp(sec, 0, 10),
                            Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                        })
                    end
                else
                    local holdKey, holdSecStr = string.match(clean, "^([A-Za-z]):(%d+%.?%d*)s?$")
                    if holdKey and holdSecStr then
                        local k = string.upper(holdKey)
                        local sec = tonumber(holdSecStr) or 0
                        if KEYCODE_MAP[k] then
                            table.insert(steps, {
                                Kind = "Skill",
                                Key = k,
                                HoldDuration = math.clamp(sec, 0, 10),
                                Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                            })
                        end
                    else
                        local tTypeHold, kHold, secHold = string.match(clean, "^([^:]+):([A-Za-z0-9]+):([%d%.]+)$")
                        if tTypeHold and kHold and secHold then
                            local k = string.upper(kHold)
                            local dur = math.clamp(tonumber(secHold) or 0, 0, 8)
                            if KEYCODE_MAP[k] then
                                table.insert(steps, {
                                    Kind = "Skill",
                                    ToolType = tTypeHold,
                                    Key = k,
                                    HoldDuration = dur,
                                    Label = string.format("%s:%s(%.1fs)", tTypeHold, k, dur),
                                })
                            end
                        else
                            local toolType, keyPart = string.match(clean, "^([^:]+):([A-Za-z0-9]+)$")
                            if toolType and keyPart then
                                local k = string.upper(keyPart)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        ToolType = toolType,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = toolType .. ":M1",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        ToolType = toolType,
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = toolType .. ":" .. k,
                                    })
                                end
                            else
                                local k = string.upper(clean)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = "M1",
                                    })
                                elseif k == "SORU" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "R",
                                        HoldDuration = 0,
                                        Label = "SORU",
                                    })
                                elseif k == "V3" or k == "RACE" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "T",
                                        HoldDuration = 0,
                                        Label = "V3",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = k,
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return steps
end

local function isValidCharacter(char)
    if typeof(char) ~= "Instance" or not char:IsA("Model") or not char.Parent then
        return false, nil, nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
        return false, nil, nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp or not hrp:IsA("BasePart") then
        return false, nil, nil
    end
    return true, hum, hrp
end

local function isPlayerHostile(localPlr, targetPlr, ignoreTeammates)
    if not targetPlr or targetPlr == localPlr or targetPlr.Parent ~= Players then
        return false
    end
    if localPlr:GetAttribute("InSafeZone") == true or targetPlr:GetAttribute("InSafeZone") == true then
        return false
    end
    if localPlr:GetAttribute("PvPEnabled") == false or targetPlr:GetAttribute("PvPEnabled") == false then
        return false
    end
    local targetChar = targetPlr.Character
    if targetChar and (targetChar:FindFirstChild("PvPDisabled") or targetChar:GetAttribute("SafeZone") == true) then
        return false
    end

    if ignoreTeammates then
        local t1 = localPlr.Team and localPlr.Team.Name or nil
        local t2 = targetPlr.Team and targetPlr.Team.Name or nil
        local inBloxFruits = isBloxFruits or (t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines")
        if inBloxFruits then
            local okAlly, isAlly = pcall(function()
                return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
            end)
            if okAlly and isAlly then
                return false
            end
            if t1 == "Marines" and t2 == "Marines" then
                return false
            end
        else
            if not localPlr.Neutral and not targetPlr.Neutral and localPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
                return false
            end
            local f1 = localPlr:GetAttribute("Faction")
            local f2 = targetPlr:GetAttribute("Faction")
            if f1 ~= nil and f2 ~= nil and f1 == f2 then
                return false
            end
        end
    end
    return true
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

local function getHotbarItemName(localPlr, slotStr)
    local pg = localPlr:FindFirstChildOfClass("PlayerGui")
    local bpGui = pg and pg:FindFirstChild("Backpack")
    local hotbar = bpGui and bpGui:FindFirstChild("Hotbar")
    local container = hotbar and hotbar:FindFirstChild("Container")
    if not container then
        return nil
    end
    for _, slotObj in ipairs(container:GetChildren()) do
        if slotObj:IsA("GuiObject") then
            local h = slotObj:FindFirstChild("Hotkey") or slotObj:FindFirstChild("Number")
            if h and h:IsA("TextLabel") and h.Text == slotStr then
                local itemName = slotObj:GetAttribute("ItemName")
                if type(itemName) == "string" and #itemName > 0 then
                    return itemName
                end
            end
        end
    end
    return nil
end

local function pressKeyDown(key, heldKeys)
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    if heldKeys then
        heldKeys[key] = true
    end
    VirtualInputManager:SendKeyEvent(true, kc, false, game)
end

local function releaseKeyUp(key, heldKeys)
    if heldKeys then
        heldKeys[key] = nil
    end
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    VirtualInputManager:SendKeyEvent(false, kc, false, game)
end

local function releaseAllHeldKeys(heldKeys)
    if not heldKeys then
        return
    end
    for k, isHeld in pairs(heldKeys) do
        if isHeld then
            pcall(releaseKeyUp, k, heldKeys)
        end
    end
    table.clear(heldKeys)
end

local function performLeftClick()
    local cam = Workspace.CurrentCamera
    local cx = cam and (cam.ViewportSize.X * 0.5) or 500
    local cy = cam and (cam.ViewportSize.Y * 0.5) or 300
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
end

local function waitNotBusy(char, maxWaitSec, shouldAbortFn)
    if not char then
        return
    end
    local deadline = os.clock() + (maxWaitSec or 1.40)
    while os.clock() < deadline do
        if shouldAbortFn and shouldAbortFn() then
            return
        end
        local busyVal = char:FindFirstChild("Busy")
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        local isBusy = busyVal and busyVal:IsA("BoolValue") and busyVal.Value
        local isHolding = holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value
        local isGlobalBusy = bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil
        if not isBusy and not isHolding and not isGlobalBusy then
            return
        end
        RunService.Heartbeat:Wait()
    end
    if bfGlobalTable and bfGlobalTable.busy then
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        if not (holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value) then
            bfGlobalTable.busy = false
        end
    end
end

local function equipSlot(localPlr, char, hum, slotStr, slotDelay, heldKeys)
    if not char or not hum then
        return getEquippedTool(char)
    end
    local itemName = getHotbarItemName(localPlr, slotStr)
    local prevEquipped = getEquippedTool(char)
    if itemName and prevEquipped and prevEquipped.Name == itemName then
        return prevEquipped
    end

    local minEquipSec = math.max(0.11, tonumber(slotDelay) or 0.12)
    local equipStart = os.clock()
    pressKeyDown(slotStr, heldKeys)
    task.wait(0.055)
    releaseKeyUp(slotStr, heldKeys)

    local maxWait = math.max(0.24, minEquipSec)
    local deadline = equipStart + maxWait
    while os.clock() < deadline do
        local eq = getEquippedTool(char)
        local matched = false
        if eq then
            if itemName then
                matched = (eq.Name == itemName)
            else
                matched = (eq ~= prevEquipped)
            end
        end
        if matched then
            local rem = (equipStart + minEquipSec) - os.clock()
            if rem > 0 then
                task.wait(rem)
            end
            return eq
        end
        task.wait(0.02)
    end

    local eqAfterKey = getEquippedTool(char)
    if itemName and (not eqAfterKey or eqAfterKey.Name ~= itemName) then
        local bp = localPlr:FindFirstChildOfClass("Backpack")
        local tool = bp and bp:FindFirstChild(itemName)
        if tool and tool:IsA("Tool") then
            equipStart = os.clock()
            hum:EquipTool(tool)
            local retryEnd = equipStart + 0.10
            while os.clock() < retryEnd do
                if tool.Parent == char then
                    local rem = (equipStart + minEquipSec) - os.clock()
                    if rem > 0 then
                        task.wait(rem)
                    end
                    return tool
                end
                task.wait(0.02)
            end
        end
    end

    return getEquippedTool(char)
end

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

local TOOL_FALLBACK_SLOT = {
    melee = "1",
    fruit = "2",
    sword = "3",
    gun = "4",
}

local function getExplicitToolCategory(t)
    if not t then
        return nil
    end
    local wType = string.lower(tostring(t:GetAttribute("WeaponType") or t:GetAttribute("Category") or t:GetAttribute("Type") or t.ToolTip or ""))
    if wType:find("blox fruit", 1, true) or wType == "fruit" or wType:find("devil fruit", 1, true) then
        return "fruit"
    end
    if wType:find("sword", 1, true) then
        return "sword"
    end
    if wType:find("gun", 1, true) then
        return "gun"
    end
    if wType:find("melee", 1, true) or wType:find("fighting", 1, true) or wType:find("combat", 1, true) then
        return "melee"
    end
    return nil
end

local function findToolByType(localPlr, char, desiredType)
    if not desiredType or not char then
        return getEquippedTool(char), true
    end
    local desiredLower = string.lower(desiredType)
    local current = getEquippedTool(char)
    local bp = localPlr:FindFirstChildOfClass("Backpack")

    -- 1. Đọc trực tiếp tên item tại đúng ô hotbar (1: Melee, 2: Fruit, 3: Sword, 4: Gun)
    local slotStr = TOOL_FALLBACK_SLOT[desiredLower]
    if slotStr then
        local hotbarName = getHotbarItemName(localPlr, slotStr)
        if hotbarName then
            if current and current.Name == hotbarName then
                return current, true
            end
            local hotbarTool = bp and bp:FindFirstChild(hotbarName)
            if hotbarTool and hotbarTool:IsA("Tool") then
                return hotbarTool, false
            end
        end
    end

    -- 2. Chỉ dùng nhãn phân loại chính thức của game (ToolTip / WeaponType), không đoán theo tên vũ khí/trái
    if current and getExplicitToolCategory(current) == desiredLower then
        return current, true
    end
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and getExplicitToolCategory(tool) == desiredLower then
                return tool, false
            end
        end
    end

    return nil, false
end

local function equipToolByType(localPlr, char, hum, desiredType, slotDelay, heldKeys)
    if not desiredType or not char or not hum then
        return getEquippedTool(char)
    end
    local desiredLower = string.lower(desiredType)
    local prevEquipped = getEquippedTool(char)
    local tool, alreadyEquipped = findToolByType(localPlr, char, desiredType)
    if tool and alreadyEquipped then
        return tool
    end

    local function clearStaleBusy()
        local eq = getEquippedTool(char)
        local hVal = eq and eq:FindFirstChild("Holding")
        local isHolding = hVal and hVal:IsA("BoolValue") and hVal.Value
        if not isHolding then
            if bfGlobalTable and bfGlobalTable.busy then
                bfGlobalTable.busy = false
            end
            local busyVal = char:FindFirstChild("Busy")
            if busyVal and busyVal:IsA("BoolValue") and busyVal.Value then
                busyVal.Value = false
            end
        end
    end

    local minEquipSec = math.max(0.16, tonumber(slotDelay) or 0.16)
    local function tryHumEquip(targetTool, timeoutSec)
        if not targetTool then
            return false
        end
        local equipStart = os.clock()
        local deadline = equipStart + (timeoutSec or 0.40)
        local lastTry = 0
        local triedUnequip = false
        while os.clock() < deadline do
            if targetTool.Parent == char then
                local settled = os.clock() - equipStart
                local rem = minEquipSec - settled
                if rem > 0 then
                    task.wait(rem)
                end
                return true
            end
            if not triedUnequip and (os.clock() - equipStart) >= 0.08 then
                triedUnequip = true
                pcall(function()
                    hum:UnequipTools()
                end)
            end
            if (os.clock() - lastTry) >= 0.04 then
                lastTry = os.clock()
                pcall(function()
                    hum:EquipTool(targetTool)
                end)
            end
            task.wait(0.02)
        end
        return targetTool.Parent == char
    end

    -- Ưu tiên 1: Bấm thẳng phím số slot chuẩn (1: Melee, 2: Fruit, 3: Sword, 4: Gun) — không phụ thuộc tên vũ khí/trái
    local slotKey = TOOL_FALLBACK_SLOT[desiredLower]
    if slotKey and heldKeys then
        clearStaleBusy()
        local slotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if slotTool and slotTool.Parent == char and (slotTool == tool or slotTool ~= prevEquipped) then
            return slotTool
        end
    end

    -- Ưu tiên 2: EquipTool trực tiếp nếu tìm thấy tool theo hotbar/ToolTip
    if tool and not alreadyEquipped then
        if tryHumEquip(tool, 0.40) then
            return tool
        end
    end

    -- Ưu tiên 3: Thử bấm lại phím số slot 1 lần nữa sau khi dọn Busy
    if slotKey and heldKeys then
        task.wait(0.05)
        clearStaleBusy()
        local retrySlotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if retrySlotTool and retrySlotTool.Parent == char and (retrySlotTool == tool or retrySlotTool ~= prevEquipped) then
            return retrySlotTool
        end
    end

    local matchedEq, isMatch = findToolByType(localPlr, char, desiredType)
    if isMatch and matchedEq and matchedEq.Parent == char then
        return matchedEq
    end
    if tool and tool.Parent == char then
        return tool
    end
    return nil
end

local function isSkillOnCooldown(localPlr, tool, key)
    if not tool then
        return false
    end
    local playerGui = localPlr:FindFirstChildOfClass("PlayerGui")
    local mainGui = playerGui and playerGui:FindFirstChild("Main")
    local skillsGui = mainGui and mainGui:FindFirstChild("Skills")
    local toolFrame = skillsGui and skillsGui:FindFirstChild(tool.Name)
    local keyFrame = toolFrame and toolFrame:FindFirstChild(key)
    local cdFrame = keyFrame and keyFrame:FindFirstChild("Cooldown")
    if cdFrame and cdFrame:IsA("GuiObject") and cdFrame.Visible then
        return cdFrame.Size.X.Scale > 0.02
    end
    return false
end

local motionTracker = {
    Root = nil :: BasePart?,
    PrevVel = Vector3.zero,
    SmoothVel = Vector3.zero,
    Accel = Vector3.zero,
    LastTime = 0,
}

local function updateMotionTracker(targetRoot)
    local now = os.clock()
    local vel = targetRoot.AssemblyLinearVelocity
    if motionTracker.Root ~= targetRoot or (now - motionTracker.LastTime) > 0.25 then
        motionTracker.Root = targetRoot
        motionTracker.PrevVel = vel
        motionTracker.SmoothVel = vel
        motionTracker.Accel = Vector3.zero
        motionTracker.LastTime = now
        return vel, Vector3.zero
    end

    local dt = math.max(0.008, now - motionTracker.LastTime)
    local alpha = math.clamp(dt * 18, 0.15, 0.75)
    local smoothVel = motionTracker.SmoothVel:Lerp(vel, alpha)
    local rawAccel = (smoothVel - motionTracker.PrevVel) / dt
    local horizAccel = Vector3.new(rawAccel.X, 0, rawAccel.Z)
    if horizAccel.Magnitude > 140 then
        horizAccel = horizAccel.Unit * 140
    end

    motionTracker.PrevVel = smoothVel
    motionTracker.SmoothVel = smoothVel
    motionTracker.Accel = horizAccel
    motionTracker.LastTime = now
    return smoothVel, horizAccel
end

local function getPredictedPos(targetRoot, predictMovement, localRoot, predictStrength)
    local pos = targetRoot.Position
    if not predictMovement then
        return pos
    end

    local vel, accel = updateMotionTracker(targetRoot)
    local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
    if horizSpeed <= 1 or vel.Magnitude >= 280 then
        return pos
    end

    local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 30
    local travelTime = math.clamp(dist / 240, 0, 0.18)
    local strength = math.clamp(tonumber(predictStrength) or 1.0, 0.3, 2.0)
    local leadTime = math.clamp((getLivePingSec() + 0.045 + travelTime) * strength, 0.05, 0.36)
    if horizSpeed > 65 then
        leadTime = leadTime * 0.32
    end

    local horizLead = Vector3.new(vel.X, 0, vel.Z) * leadTime + accel * (0.30 * leadTime * leadTime)
    local vertLead = math.clamp(vel.Y * 0.045, -2.5, 2.5)
    return Vector3.new(pos.X + horizLead.X, pos.Y + vertLead, pos.Z + horizLead.Z)
end

function AutoCombo.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" then
        if tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
            for k, v in pairs(saved) do
                if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                    cfg[k] = v
                end
            end
        else
            for _, keepKey in ipairs({
                "TriggerKey", "DetectionRange", "ComboRange",
                "TargetPriority", "TargetMode", "SavedCombo", "SequenceText",
                "StepDelay", "SlotDelay", "FastComboMode", "FaceTargetOnCast",
                "IgnoreTeammates", "RequirePvPCheck", "CancelOnTargetLost",
                "TargetESP", "SilentAim", "PredictMovement", "PredictStrength",
            }) do
                if saved[keepKey] ~= nil and type(saved[keepKey]) == type(cfg[keepKey]) then
                    cfg[keepKey] = saved[keepKey]
                end
            end
        end
    end
    cfg.AutoBusoHaki = true

    local state = "SẴN SÀNG"
    local currentTarget = nil
    local currentDist = nil
    local currentSkill = "-"
    local stepIdx = 0
    local totalSteps = #parseSequence(cfg.SequenceText)
    local lastReason = "Sẵn sàng kích hoạt Macro"
    local comboRunning = false
    local cancelRequested = false
    local comboRunId = 0
    local activeComboThread = nil
    local uiDirty = true
    local heldKeys = {}

    local genv = type(getgenv) == "function" and getgenv() or {}
    if type(genv.__ZEN_AIM_STATE) == "table" then
        genv.__ZEN_AIM_STATE.Active = false
        genv.__ZEN_AIM_STATE.TargetPos = nil
    end

    genv.__ZEN_COMBO_RUNNING = false
    genv.__ZEN_SILENT_MOUSE = genv.__ZEN_SILENT_MOUSE or {
        Active = false,
        TargetPos = nil,
        TargetPart = nil,
        OriginPos = nil,
    }
    local silentMouse = genv.__ZEN_SILENT_MOUSE

    local function clearOwnedSilentMouse()
        if silentMouse.Owner == "AutoCombo" or not genv.__ZEN_AIMBOT_ACTIVE then
            silentMouse.Active = false
            silentMouse.TargetPos = nil
            silentMouse.TargetPart = nil
            silentMouse.OriginPos = nil
            silentMouse.Owner = nil
        end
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

    -- Pure Silent Aim: hook updateMouse (ReplicatedStorage.Mouse) + LocalPlayer:GetMouse() (__index)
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
                if targetUpdateFn then
                    break
                end
            end
        end
        if not targetUpdateFn then
            local okFallback, fn = pcall(filtergc, "function", { Name = "updateMouse" }, true)
            if okFallback and type(fn) == "function" then
                targetUpdateFn = fn
            end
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

    if bfMouseTable and type(bfMouseTable) == "table" and genv.__ZEN_BF_MOUSE_PROXY then
        pcall(setmetatable, bfMouseTable, nil)
        genv.__ZEN_BF_MOUSE_PROXY = nil
    end

    local localMouse = localPlr:GetMouse()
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
            local cam = Workspace.CurrentCamera
            local orig = (cam and cam.CFrame.Position) or silentMouse.OriginPos or Vector3.zero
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
                    if override ~= nil then
                        return override
                    end
                end
                return origIndex(self, key)
            end)
        end)
        if okMeta then
            genv.__ZEN_MOUSE_METAHOOK_INSTALLED = true
        end
    end

    pcall(function()
        RunService:UnbindFromRenderStep("ZEN_SilentAimPost")
    end)
    RunService:BindToRenderStep("ZEN_SilentAimPost", Enum.RenderPriority.Last.Value + 5, function()
        if Core.State.Disposed then
            return
        end
        if silentMouse.Active and silentMouse.TargetPos and bfMouseTable then
            bfMouseTable.Hit = buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
            if silentMouse.TargetPart and silentMouse.TargetPart.Parent then
                bfMouseTable.Target = silentMouse.TargetPart
            end
        end
    end)

    -- Target ESP
    local espHighlight = nil
    local espBillboard = nil
    local espNameLabel = nil
    local espTargetModel = nil
    local tracerLine = nil
    local predictCircle = nil
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local okLine, lineObj = pcall(Drawing.new, "Line")
        if okLine and lineObj then
            lineObj.Color = Color3.fromRGB(0, 229, 255)
            lineObj.Thickness = 1.6
            lineObj.Transparency = 0.85
            lineObj.Visible = false
            tracerLine = lineObj
        end
        local okCircle, circleObj = pcall(Drawing.new, "Circle")
        if okCircle and circleObj then
            circleObj.Color = Color3.fromRGB(157, 78, 221)
            circleObj.Radius = 6
            circleObj.Thickness = 2
            circleObj.Filled = false
            circleObj.Transparency = 0.9
            circleObj.Visible = false
            predictCircle = circleObj
        end
    end

    local function clearESP()
        if espHighlight then
            pcall(function() espHighlight:Destroy() end)
            espHighlight = nil
        end
        if espBillboard then
            pcall(function() espBillboard:Destroy() end)
            espBillboard = nil
            espNameLabel = nil
        end
        espTargetModel = nil
        if tracerLine then
            pcall(function() tracerLine.Visible = false end)
        end
        if predictCircle then
            pcall(function() predictCircle.Visible = false end)
        end
    end

    local function ensureESPForTarget(targetModel, targetName, dist, hp, maxHp, inComboRange)
        if not cfg.TargetESP or not targetModel or not targetModel.Parent then
            clearESP()
            return
        end
        local root = targetModel:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") then
            clearESP()
            return
        end

        if espTargetModel ~= targetModel then
            clearESP()
            espTargetModel = targetModel

            local hl = Instance.new("Highlight")
            hl.Name = "ZEN_TargetESP"
            hl.FillColor = Color3.fromRGB(0, 229, 255)
            hl.OutlineColor = Color3.fromRGB(157, 78, 221)
            hl.FillTransparency = 0.65
            hl.OutlineTransparency = 0.1
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = targetModel
            hl.Parent = targetModel
            espHighlight = hl

            local bb = Instance.new("BillboardGui")
            bb.Name = "ZEN_TargetBillboard"
            bb.Size = UDim2.fromOffset(220, 44)
            bb.StudsOffset = Vector3.new(0, 4.2, 0)
            bb.AlwaysOnTop = true
            bb.Adornee = root
            bb.Parent = targetModel
            espBillboard = bb

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 13
            lbl.TextStrokeTransparency = 0.2
            lbl.TextColor3 = Color3.fromRGB(0, 229, 255)
            lbl.Parent = bb
            espNameLabel = lbl
        end

        if espHighlight then
            espHighlight.FillColor = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
        end
        if espNameLabel then
            espNameLabel.TextColor3 = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
            espNameLabel.Text = string.format("%s\n[%.1f studs | HP %d/%d]", tostring(targetName), dist or 0, math.floor(hp or 0), math.max(1, math.floor(maxHp or 1)))
        end
    end

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI COMBO", "")
    local targetCard = Components.Paragraph(tab, Core, "THÔNG TIN MỤC TIÊU", "")
    local sequenceInput = nil
    local savedComboMap = {}
    local savedComboMetaMap = {}
    local lastSyncedSeqText = nil

    local function loadSavedCombosFromBuilder()
        local options = { "Không có" }
        local map = {}
        local metaMap = {}
        local okRead, builderData = Core.SafeReadJson("ZenHub/customcombo_builder_v3.json", nil)
        if okRead and type(builderData) == "table" and type(builderData.Slots) == "table" then
            for idx, slot in ipairs(builderData.Slots) do
                if type(slot) == "table" and type(slot.Blocks) == "table" then
                    local tokens = {}
                    local stepMetas = {}
                    local stepDelays = {}
                    local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions or {}
                    local slotSoruOn = extra.SoruAim == true
                    local slotV3On = extra.RaceV3 == true
                    local slotM1On = extra.BlockM1 == true

                    for bIdx, blk in ipairs(slot.Blocks) do
                        if type(blk) == "table" and blk.Enabled ~= false then
                            local w = tostring(blk.Weapon or "Melee")
                            local s = tostring(blk.Skill or "Z")
                            local tok
                            if w == "SORU" or w == "V3" then
                                tok = w
                            elseif blk.Mode == "HOLD" and s ~= "M1" then
                                tok = string.format("%s:%s:%.1f", w, s, math.max(0.1, tonumber(blk.Hold) or 0.5))
                            else
                                tok = string.format("%s:%s", w, s)
                            end
                            local dVal = tonumber(blk.Delay) or 0.08
                            table.insert(tokens, tok)
                            table.insert(stepDelays, dVal)
                            table.insert(stepMetas, {
                                Type = "SkillBlock",
                                BlockIndex = bIdx,
                                Weapon = w,
                                Skill = s,
                                Mode = blk.Mode,
                                Hold = blk.Hold,
                                Jumps = tonumber(blk.Jumps) or 0,
                                Backup = blk.Backup or "Không Có",
                                Delay = dVal,
                                soruAim = slotSoruOn and ((blk.soruAim == true) or (blk.SoruAim == true)),
                                raceV3 = slotV3On and ((blk.raceV3 == true) or (blk.RaceV3 == true)),
                                m1 = slotM1On and ((blk.m1 == true) or (blk.M1 == true)),
                            })
                        end
                    end

                    if #tokens > 0 then
                        local label = string.format("Slot %d: %s", idx, tostring(slot.Name or ("Combo " .. idx)))
                        table.insert(options, label)
                        map[label] = table.concat(tokens, ", ")
                        metaMap[label] = {
                            ExtraActions = {
                                SoruAim = slotSoruOn,
                                RaceV3 = slotV3On,
                                BlockM1 = slotM1On,
                            },
                            Steps = stepMetas,
                            Delays = stepDelays,
                        }
                    end
                end
            end
        end
        savedComboMap = map
        savedComboMetaMap = metaMap
        return options
    end

    local function getActiveSequenceText()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMap[cfg.SavedCombo]) == "string" and #savedComboMap[cfg.SavedCombo] > 0 then
            return savedComboMap[cfg.SavedCombo]
        end
        return tostring(cfg.SequenceText or "")
    end

    local function getActiveBlockMeta()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMetaMap[cfg.SavedCombo]) == "table" then
            return savedComboMetaMap[cfg.SavedCombo]
        end
        return type(genv.__ZEN_CUSTOM_BLOCK_META) == "table" and genv.__ZEN_CUSTOM_BLOCK_META or nil
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    genv.__ZEN_APPLY_CUSTOM_COMBO = function(seqText, perStepDelays, blockMeta)
        if type(seqText) == "string" then
            lastSyncedSeqText = seqText
            cfg.SequenceText = seqText
            totalSteps = #parseSequence(getActiveSequenceText())
            genv.__ZEN_CUSTOM_STEP_DELAYS = perStepDelays
            genv.__ZEN_CUSTOM_BLOCK_META = blockMeta
            if sequenceInput and type(sequenceInput.Set) == "function" then
                pcall(function()
                    sequenceInput:Set(seqText, true)
                end)
            end
            saveCfg()
            uiDirty = true
        end
    end

    local function isPointInPart(part, pos)
        if not part or not part:IsA("BasePart") then
            return false
        end
        if part.Shape == Enum.PartType.Ball then
            local r = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
            return (part.Position - pos).Magnitude <= r
        end
        local rel = part.CFrame:PointToObjectSpace(pos)
        local half = part.Size * 0.5
        return math.abs(rel.X) <= half.X
            and math.abs(rel.Y) <= (half.Y + 12)
            and math.abs(rel.Z) <= half.Z
    end

    local function isInSafeZone(char, root)
        if not char or not root then
            return false
        end
        if char:FindFirstChildOfClass("ForceField") ~= nil then
            return true
        end
        if char:GetAttribute("SafeZone") == true or char:GetAttribute("InSafeZone") == true then
            return true
        end
        local szVal = char:FindFirstChild("SafeZone") or char:FindFirstChild("InSafeZone")
        if szVal and szVal:IsA("BoolValue") and szVal.Value then
            return true
        end
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local szFolder = (wo and wo:FindFirstChild("SafeZones")) or Workspace:FindFirstChild("SafeZones")
        if szFolder then
            for _, part in ipairs(szFolder:GetChildren()) do
                if isPointInPart(part, root.Position) then
                    return true
                end
            end
        end
        return false
    end

    local function isPvpReady(plr, char, root, isLocal)
        if not plr or not char then
            return false
        end
        if not root then
            root = char:FindFirstChild("HumanoidRootPart")
        end
        if isInSafeZone(char, root) then
            return false
        end
        if plr:GetAttribute("PvpDisabled") == true or plr:GetAttribute("PVPDisabled") == true then
            return false
        end
        if plr:GetAttribute("PvP") == false or plr:GetAttribute("PvPEnabled") == false then
            return false
        end
        if plr:GetAttribute("SafeZone") == true or plr:GetAttribute("InSafeZone") == true then
            return false
        end
        local pvpOffVal = char:FindFirstChild("PvpDisabled")
        if pvpOffVal and pvpOffVal:IsA("BoolValue") and pvpOffVal.Value then
            return false
        end
        if isLocal then
            local pg = plr:FindFirstChildOfClass("PlayerGui")
            local mainGui = pg and pg:FindFirstChild("Main")
            if mainGui then
                local pvpBtn = mainGui:FindFirstChild("PvpDisabled", true)
                if pvpBtn and pvpBtn:IsA("GuiObject") and pvpBtn.Visible then
                    return false
                end
            end
        end
        return true
    end

    local function findBestTarget(maxRange)
        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            return nil, nil
        end

        local rangeLimit = tonumber(maxRange) or cfg.DetectionRange
        local useCrosshair = (cfg.TargetPriority == "Closest To Crosshair")
        local useLowestHp = (cfg.TargetPriority == "Máu thấp nhất")
        local cam = useCrosshair and Workspace.CurrentCamera or nil
        local mousePos2D = useCrosshair and UserInputService:GetMouseLocation() or nil

        local bestScore = math.huge
        local bestHealth = math.huge
        local bestDist = nil
        local bestModel = nil
        local bestPlayer = nil
        local bestName = nil
        local bestHum = nil
        local bestRoot = nil
        local bestTeam = "Neutral"

        local function evaluateCandidate(model, plrObj, displayName, hum, root, teamName)
            local dist = (localRoot.Position - root.Position).Magnitude
            if dist > rangeLimit then
                return
            end

            local isBetter = false
            if useLowestHp then
                local hp = hum.Health
                if (hp < bestHealth - 0.01) or (math.abs(hp - bestHealth) <= 0.01 and (not bestDist or dist < bestDist)) then
                    isBetter = true
                end
            else
                local score = dist
                if useCrosshair and cam and mousePos2D then
                    local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen and vp.Z > 0 then
                        score = (Vector2.new(vp.X, vp.Y) - mousePos2D).Magnitude
                    else
                        score = 100000 + dist
                    end
                end
                if score < bestScore then
                    bestScore = score
                    isBetter = true
                end
            end

            if isBetter then
                bestHealth = hum.Health
                bestDist = dist
                bestModel = model
                bestPlayer = plrObj
                bestName = displayName
                bestHum = hum
                bestRoot = root
                bestTeam = teamName
            end
        end

        for _, candidate in ipairs(Players:GetPlayers()) do
            if isPlayerHostile(localPlr, candidate, cfg.IgnoreTeammates) then
                local alive, hum, root = isValidCharacter(candidate.Character)
                if alive and hum and root then
                    if not cfg.RequirePvPCheck or isPvpReady(candidate, candidate.Character, root, false) then
                        evaluateCandidate(
                            candidate.Character,
                            candidate,
                            candidate.DisplayName .. " (@" .. candidate.Name .. ")",
                            hum,
                            root,
                            candidate.Team and candidate.Team.Name or "Neutral"
                        )
                    end
                end
            end
        end

        if cfg.TargetMode == "Players + Enemies (NPC)" then
            local enemiesFolder = Workspace:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, npc in ipairs(enemiesFolder:GetChildren()) do
                    local alive, hum, root = isValidCharacter(npc)
                    if alive and hum and root then
                        evaluateCandidate(npc, nil, "[NPC] " .. npc.Name, hum, root, "Enemy NPC")
                    end
                end
            end
        end

        if not bestModel then
            return nil, nil
        end
        return {
            Model = bestModel,
            Player = bestPlayer,
            Name = bestName,
            Humanoid = bestHum,
            Root = bestRoot,
            Team = bestTeam,
        }, bestDist
    end

    local function updateSilentAim(tool, targetRoot, faceTarget, maxAimDist)
        if not targetRoot or not targetRoot.Parent then
            return
        end
        local char = localPlr.Character
        local lRoot = char and char:FindFirstChild("HumanoidRootPart")
        local aimPos = getPredictedPos(targetRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength)
        local originPos = lRoot and lRoot.Position or nil
        if maxAimDist and originPos then
            local delta = aimPos - originPos
            if delta.Magnitude > maxAimDist then
                aimPos = originPos + delta.Unit * maxAimDist
            end
        end

        if cfg.SilentAim then
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = aimPos
            silentMouse.TargetPart = targetRoot
            silentMouse.OriginPos = originPos

            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(aimPos, originPos)
                bfMouseTable.Target = targetRoot
            end
        end

        local mousePosVal = tool and tool:FindFirstChild("MousePos")
        if mousePosVal and mousePosVal:IsA("Vector3Value") then
            mousePosVal.Value = aimPos
        end

        -- Chỉ xoay HumanoidRootPart phẳng ngang lúc tung chiêu (KHÔNG xoay Camera)
        if faceTarget and cfg.FaceTargetOnCast then
            if lRoot and lRoot:IsA("BasePart") then
                local flatTarget = Vector3.new(aimPos.X, lRoot.Position.Y, aimPos.Z)
                if (flatTarget - lRoot.Position).Magnitude > 0.3 then
                    lRoot.CFrame = CFrame.lookAt(lRoot.Position, flatTarget)
                end
            end
        end
    end

    local function getPriorityLabel()
        if cfg.TargetPriority == "Closest To Crosshair" then
            return "Gần tâm chuột"
        elseif cfg.TargetPriority == "Máu thấp nhất" then
            return "Máu thấp nhất"
        end
        return "Gần nhất"
    end

    local function refreshUI()
        local activeSeq = getActiveSequenceText()
        totalSteps = #parseSequence(activeSeq)
        Components.UpdateParagraph(statusCard, Core, string.format("TRẠNG THÁI: %s  |  MACRO (%s)", state, tostring(cfg.TriggerKey)), string.format(
            "Bước hiện tại: %s  (%d / %d)\nChuỗi chiêu: %s\nTình trạng: %s",
            currentSkill,
            stepIdx,
            totalSteps,
            #activeSeq > 0 and activeSeq or "(Trống)",
            lastReason
        ))

        local priorityLabel = getPriorityLabel()
        if currentTarget and currentDist then
            local hp = currentTarget.Humanoid and math.floor(currentTarget.Humanoid.Health) or 0
            local maxHp = currentTarget.Humanoid and math.max(1, math.floor(currentTarget.Humanoid.MaxHealth)) or 1
            local inCombo = currentDist <= cfg.ComboRange
            local inRange = inCombo and "TRONG TẦM COMBO" or "NGOÀI TẦM COMBO"
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: " .. tostring(currentTarget.Name), string.format(
                "Khoảng cách: %.1f studs (%s)\nƯu tiên: %s  |  Phe: %s  |  Máu: %d / %d",
                currentDist,
                inRange,
                priorityLabel,
                tostring(currentTarget.Team),
                hp,
                maxHp
            ))
            ensureESPForTarget(currentTarget.Model, currentTarget.Name, currentDist, hp, maxHp, inCombo)
        else
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: Không có", string.format(
                "Ưu tiên: %s  |  Quét: %d studs  |  Tầm combo: %d studs",
                priorityLabel,
                cfg.DetectionRange,
                cfg.ComboRange
            ))
            clearESP()
        end
    end

    local function stopCombo(reason)
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        genv.__ZEN_COMBO_RUNNING = false
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        currentSkill = "-"
        stepIdx = 0
        lastReason = reason or "Đã dừng"
        state = "SẴN SÀNG"
        uiDirty = true
        refreshUI()
    end

    local function ensureBusoHaki()
        if Core.State.Disposed or not cfg.AutoBusoHaki then
            return
        end
        if UserInputService:GetFocusedTextBox() then
            return
        end
        local alive, _, _ = isValidCharacter(localPlr.Character)
        if not alive then
            return
        end
        local char = localPlr.Character
        local hasBuso = char:FindFirstChild("HasBuso") ~= nil
            or char:GetAttribute("HasBuso") == true
            or char:GetAttribute("Buso") == true
            or localPlr:GetAttribute("HasBuso") == true
        if hasBuso then
            return
        end
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local commE = remotes and remotes:FindFirstChild("CommE")
        if commE and commE:IsA("RemoteEvent") then
            pcall(function()
                commE:FireServer("Buso")
            end)
            return
        end
        local cam = Workspace.CurrentCamera
        local isMobileOnly = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or (cam and cam.ViewportSize.X <= 980))
        if isMobileOnly then
            return
        end
        pressKeyDown("J", heldKeys)
        task.wait(0.03)
        releaseKeyUp("J", heldKeys)
    end

    local function executeCombo(targetData, myRunId)
        comboRunning = true
        genv.__ZEN_COMBO_RUNNING = true
        cancelRequested = false
        state = "ĐANG CHẠY COMBO"
        local steps = parseSequence(getActiveSequenceText())
        totalSteps = #steps
        local startedAt = os.clock()
        local lastSlotKey = nil

        local function shouldAbort()
            return Core.State.Disposed or cancelRequested or (myRunId ~= comboRunId)
        end

        ensureBusoHaki()

        for i, step in ipairs(steps) do
            if shouldAbort() then
                break
            end
            if (os.clock() - startedAt) > COMBO_TIMEOUT then
                lastReason = "Hết thời gian chờ combo"
                break
            end

            local localAlive, localHum, localRoot = isValidCharacter(localPlr.Character)
            local targetAlive, _, targetRoot = isValidCharacter(targetData.Model)
            if not localAlive or not localHum or not localRoot then
                lastReason = "Nhân vật đã chết"
                break
            end
            if not targetAlive or not targetRoot then
                lastReason = "Mục tiêu đã chết hoặc mất dấu"
                break
            end

            local dist = (localRoot.Position - targetRoot.Position).Magnitude
            currentDist = dist
            if cfg.CancelOnTargetLost and dist > math.max(cfg.ComboRange + 120, 260) then
                lastReason = "Mục tiêu ra ngoài tầm combo"
                break
            end
            if cfg.RequirePvPCheck then
                if not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
                    lastReason = "Bạn đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
                if targetData.Player and not isPvpReady(targetData.Player, targetData.Model, targetRoot, false) then
                    lastReason = "Mục tiêu đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
            end

            local char = localPlr.Character
            if not step.NoToolRequired then
                if cfg.FastComboMode then
                    waitNotBusy(char, 0.62, shouldAbort)
                else
                    local _, alreadyEq = findToolByType(localPlr, char, step.ToolType)
                    if not step.IsClick or not alreadyEq then
                        waitNotBusy(char, 0.90, shouldAbort)
                    end
                end
            end
            if shouldAbort() then
                break
            end

            currentSkill = step.Label
            stepIdx = i

            if step.Kind == "Slot" then
                lastSlotKey = step.Key
                lastReason = "Đang rút " .. step.Label
                if cfg.SilentAim then
                    updateSilentAim(getEquippedTool(char), targetRoot, false)
                end
                equipSlot(localPlr, char, localHum, step.Key, cfg.SlotDelay, heldKeys)
                refreshUI()
            else
                local tool = nil
                local activeStep = step
                local blockMetaTable = getActiveBlockMeta()
                local stepMeta = blockMetaTable and ((type(blockMetaTable.Steps) == "table" and blockMetaTable.Steps[i]) or blockMetaTable[i]) or nil

                local function tryResolveBackup()
                    if type(stepMeta) ~= "table" then
                        return nil, nil
                    end
                    local bType = stepMeta.BackupToolType
                    local bKeyRaw = stepMeta.BackupKey
                    if (type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0)
                        and type(stepMeta.Backup) == "string"
                        and #stepMeta.Backup > 0
                        and stepMeta.Backup ~= "Không Có"
                    then
                        local parsedType, parsedKey = string.match(stepMeta.Backup, "^([^:]+):([A-Za-z0-9]+)$")
                        if parsedType and parsedKey then
                            bType = parsedType
                            bKeyRaw = parsedKey
                        end
                    end
                    if type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0 then
                        return nil, nil
                    end
                    local bKey = string.upper(bKeyRaw)
                    local bIsClick = (bKey == "M1" or bKey == "CLICK")
                    if not bIsClick and not KEYCODE_MAP[bKey] then
                        return nil, nil
                    end
                    local bCand = findToolByType(localPlr, char, bType)
                    if bCand and not bIsClick and isSkillOnCooldown(localPlr, bCand, bKey) then
                        return nil, nil
                    end
                    local bTool = equipToolByType(localPlr, char, localHum, bType, cfg.SlotDelay, heldKeys)
                    if bTool and bTool.Parent == char and (bIsClick or not isSkillOnCooldown(localPlr, bTool, bKey)) then
                        return bTool, {
                            Kind = "Skill",
                            ToolType = bType,
                            Key = bIsClick and "M1" or bKey,
                            IsClick = bIsClick,
                            HoldDuration = 0,
                            Label = bType .. ":" .. (bIsClick and "M1" or bKey),
                        }
                    end
                    return nil, nil
                end

                if not activeStep.NoToolRequired then
                    local usedBackup = false
                    local candidateTool = findToolByType(localPlr, char, activeStep.ToolType)
                    if candidateTool and not activeStep.IsClick and isSkillOnCooldown(localPlr, candidateTool, activeStep.Key) then
                        local bTool, bStep = tryResolveBackup()
                        if bTool and bStep then
                            tool = bTool
                            activeStep = bStep
                            usedBackup = true
                            currentSkill = activeStep.Label .. " (Dự phòng)"
                        else
                            lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                    end
                    if not usedBackup then
                        tool = equipToolByType(localPlr, char, localHum, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                        if (not tool or tool.Parent ~= char) and lastSlotKey then
                            tool = equipSlot(localPlr, char, localHum, lastSlotKey, cfg.SlotDelay, heldKeys)
                        end
                        if not tool or tool.Parent ~= char then
                            lastReason = activeStep.Label .. " chưa trang bị vũ khí (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                        if not activeStep.IsClick and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            local bTool, bStep = tryResolveBackup()
                            if bTool and bStep then
                                tool = bTool
                                activeStep = bStep
                                currentSkill = activeStep.Label .. " (Dự phòng)"
                            else
                                lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                                refreshUI()
                                continue
                            end
                        end
                    end
                end

                lastReason = "Đang tung " .. activeStep.Label

                if activeStep.IsClick and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and dist > 18 then
                    lastReason = activeStep.Label .. " quá xa (" .. string.format("%.0f", dist) .. "s -> Bỏ qua)"
                    refreshUI()
                    continue
                end

                if cfg.SilentAim or cfg.FaceTargetOnCast then
                    local clampDist = (activeStep.Label == "SORU") and 95 or nil
                    updateSilentAim(tool or getEquippedTool(char), targetRoot, true, clampDist)
                end

                local effectiveHold = activeStep.HoldDuration or 0
                if effectiveHold <= 0 and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and activeStep.Key == "X" then
                    effectiveHold = 0.18
                end

                if activeStep.IsClick then
                    performLeftClick()
                    task.wait((activeStep.ToolType and string.lower(activeStep.ToolType) == "sword") and 0.04 or 0.02)
                elseif effectiveHold > 0 then
                    pressKeyDown(activeStep.Key, heldKeys)
                    local holdEnd = os.clock() + effectiveHold
                    local lastUiTick = os.clock()
                    while os.clock() < holdEnd do
                        if shouldAbort() then
                            break
                        end
                        local lOk = isValidCharacter(localPlr.Character)
                        local tOk, _, tRoot = isValidCharacter(targetData.Model)
                        if not lOk or not tOk then
                            cancelRequested = true
                            lastReason = "Mục tiêu đã chết khi đang giữ chiêu"
                            break
                        end
                        if (cfg.SilentAim or cfg.FaceTargetOnCast) and tRoot then
                            updateSilentAim(getEquippedTool(localPlr.Character), tRoot, true)
                        end
                        local remaining = holdEnd - os.clock()
                        currentSkill = string.format("%s (%.1fs)", activeStep.Key, math.max(0, remaining))
                        if (os.clock() - lastUiTick) >= 0.20 then
                            lastUiTick = os.clock()
                            refreshUI()
                        end
                        task.wait(math.min(0.04, math.max(0.01, remaining)))
                    end
                    local tOkEnd, _, tRootEnd = isValidCharacter(targetData.Model)
                    if (cfg.SilentAim or cfg.FaceTargetOnCast) and tOkEnd and tRootEnd then
                        updateSilentAim(getEquippedTool(localPlr.Character), tRootEnd, true)
                    end
                    releaseKeyUp(activeStep.Key, heldKeys)
                else
                    local function tapSkillKey()
                        releaseKeyUp(activeStep.Key, heldKeys)
                        pressKeyDown(activeStep.Key, heldKeys)
                        task.wait(0.08)
                        releaseKeyUp(activeStep.Key, heldKeys)
                    end

                    local function isSkillStarted()
                        local busyV = char and char:FindFirstChild("Busy")
                        if busyV and busyV:IsA("BoolValue") and busyV.Value then
                            return true
                        end
                        if bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil then
                            return true
                        end
                        if tool and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            return true
                        end
                        return false
                    end

                    tapSkillKey()

                    if not activeStep.NoToolRequired and tool then
                        local verifyEnd = os.clock() + 0.09
                        local started = isSkillStarted()
                        while not started and os.clock() < verifyEnd do
                            if shouldAbort() then
                                break
                            end
                            RunService.Heartbeat:Wait()
                            started = isSkillStarted()
                        end
                        if not started and not shouldAbort() then
                            local tOkRetry, _, tRootRetry = isValidCharacter(targetData.Model)
                            local lOkRetry, lHumRetry = isValidCharacter(localPlr.Character)
                            if tOkRetry and tRootRetry and lOkRetry and lHumRetry then
                                if tool.Parent ~= localPlr.Character then
                                    tool = equipToolByType(localPlr, localPlr.Character, lHumRetry, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                                end
                                if (cfg.SilentAim or cfg.FaceTargetOnCast) then
                                    local clampDistR = (activeStep.Label == "SORU") and 95 or nil
                                    updateSilentAim(tool or getEquippedTool(localPlr.Character), tRootRetry, true, clampDistR)
                                end
                                tapSkillKey()
                            end
                        end
                    end
                end

                if not activeStep.NoToolRequired and not activeStep.IsClick then
                    waitNotBusy(char, cfg.FastComboMode and 0.55 or 0.85, shouldAbort)
                end
                refreshUI()

                if type(stepMeta) == "table" and tonumber(stepMeta.Jumps) and tonumber(stepMeta.Jumps) > 0 then
                    local jumpCount = math.clamp(math.floor(tonumber(stepMeta.Jumps) or 0), 0, 5)
                    waitNotBusy(char, 0.45, shouldAbort)
                    releaseKeyUp("SPACE", heldKeys)
                    task.wait()
                    for j = 1, jumpCount do
                        if shouldAbort() then
                            break
                        end
                        local lOkJ, lHumJ, lRootJ = isValidCharacter(localPlr.Character)
                        if not lOkJ or not lHumJ or not lRootJ then
                            break
                        end
                        local prevY = lRootJ.Position.Y
                        pressKeyDown("SPACE", heldKeys)
                        if lHumJ.FloorMaterial ~= Enum.Material.Air then
                            lHumJ.Jump = true
                        end
                        task.wait(0.07)
                        releaseKeyUp("SPACE", heldKeys)

                        local curVel = lRootJ.AssemblyLinearVelocity
                        local jumped = (curVel.Y > 12)
                            or (lRootJ.Position.Y > prevY + 1.0)
                            or (lHumJ:GetState() == Enum.HumanoidStateType.Jumping)
                        if not jumped then
                            pcall(function()
                                lHumJ:ChangeState(Enum.HumanoidStateType.Jumping)
                            end)
                            lHumJ.Jump = true
                            task.wait(0.02)
                            local afterVel = lRootJ.AssemblyLinearVelocity
                            if afterVel.Y < 15 then
                                local jp = (lHumJ.JumpPower and lHumJ.JumpPower > 0) and lHumJ.JumpPower or 52
                                lRootJ.AssemblyLinearVelocity = Vector3.new(afterVel.X, math.max(afterVel.Y, jp), afterVel.Z)
                            end
                        end

                        if j < jumpCount then
                            task.wait(0.22)
                        else
                            task.wait(0.10)
                        end
                    end
                end

                if type(stepMeta) == "table" and not shouldAbort() then
                    local slotExtra = blockMetaTable and type(blockMetaTable.ExtraActions) == "table" and blockMetaTable.ExtraActions or nil
                    local wantV3 = (stepMeta.raceV3 == true) and (not slotExtra or slotExtra.RaceV3 == true)
                    local wantSoru = (stepMeta.soruAim == true) and (not slotExtra or slotExtra.SoruAim == true)
                    local wantM1 = (stepMeta.m1 == true) and (not slotExtra or slotExtra.BlockM1 == true)

                    if wantV3 and not shouldAbort() then
                        local tAliveV3, _, tRootV3 = isValidCharacter(targetData.Model)
                        if tAliveV3 and tRootV3 then
                            pressKeyDown("T", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("T", heldKeys)
                            if wantSoru or wantM1 then
                                task.wait(0.03)
                            end
                        end
                    end

                    if wantSoru and not shouldAbort() then
                        local tAliveS, _, tRootS = isValidCharacter(targetData.Model)
                        if tAliveS and tRootS then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootS, true, 95)
                            end
                            pressKeyDown("R", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("R", heldKeys)
                            if wantM1 then
                                task.wait(0.05)
                            end
                        end
                    end

                    if wantM1 and not shouldAbort() then
                        local tAliveM1, _, tRootM1 = isValidCharacter(targetData.Model)
                        if tAliveM1 and tRootM1 then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootM1, true)
                            end
                            performLeftClick()
                            task.wait(0.03)
                        end
                    end
                end

                local aliveAfter = isValidCharacter(targetData.Model)
                if not aliveAfter then
                    lastReason = "Đã hạ gục mục tiêu"
                    break
                end

                local customDelay = type(genv.__ZEN_CUSTOM_STEP_DELAYS) == "table" and tonumber(genv.__ZEN_CUSTOM_STEP_DELAYS[i]) or nil
                if customDelay then
                    task.wait(math.max(0.01, customDelay))
                elseif activeStep.NoToolRequired then
                    task.wait(0.02)
                else
                    task.wait(math.max(0.01, cfg.StepDelay))
                end
            end
        end

        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        if myRunId == comboRunId then
            comboRunning = false
            genv.__ZEN_COMBO_RUNNING = false
            activeComboThread = nil
            cancelRequested = false
            currentSkill = "-"
            stepIdx = 0
            state = "SẴN SÀNG"
            if lastReason:find("Đang tung") or lastReason:find("Đang rút") then
                lastReason = "Hoàn thành combo"
            end
            uiDirty = true
            refreshUI()
        end
    end

    local lastToggleAt = 0
    local function toggleCombo(triggerSource)
        if Core.State.Disposed then
            return
        end
        local now = os.clock()
        if (now - lastToggleAt) < 0.15 then
            return
        end
        lastToggleAt = now
        if comboRunning then
            stopCombo("Đã dừng bằng phím Macro")
            return
        end

        local activeSeq = getActiveSequenceText()
        local parsed = parseSequence(activeSeq)
        if #parsed == 0 then
            lastReason = "Chuỗi chiêu trống"
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", "Chưa có chiêu nào! Hãy nhập Chuỗi chiêu tùy chỉnh hoặc Áp dụng từ Tạo Combo Riêng.", 2)
            return
        end

        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            lastReason = "Nhân vật đã chết"
            uiDirty = true
            refreshUI()
            return
        end

        if cfg.RequirePvPCheck and not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
            lastReason = "Bạn chưa bật PvP hoặc đang trong Vùng An Toàn"
            state = "TẮT PVP / VÙNG AN TOÀN"
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", lastReason, 2)
            return
        end

        local tgt, dist = findBestTarget(cfg.ComboRange)
        if not tgt or not dist then
            lastReason = string.format("Không có mục tiêu trong %d studs", cfg.ComboRange)
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", lastReason, 2)
            return
        end

        currentTarget = tgt
        currentDist = dist
        lastReason = "Đã kích hoạt (" .. tostring(triggerSource or "Macro") .. ")"
        comboRunId += 1
        local myRunId = comboRunId
        activeComboThread = task.spawn(function()
            local okExec, errExec = pcall(executeCombo, tgt, myRunId)
            if not okExec and myRunId == comboRunId then
                comboRunning = false
                genv.__ZEN_COMBO_RUNNING = false
                activeComboThread = nil
                clearOwnedSilentMouse()
                releaseAllHeldKeys(heldKeys)
                lastReason = "Lỗi combo: " .. tostring(errExec)
                state = "SẴN SÀNG"
                uiDirty = true
                refreshUI()
            end
        end)
    end

    genv.__ZEN_TRIGGER_COMBO = function()
        toggleCombo("MobileButton")
    end

    -- RenderStepped: CHỈ bật Silent Aim khi đang COMBO_RUNNING (manual trigger)
    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed then
            return
        end

        local tgt = currentTarget
        local tRoot = tgt and tgt.Root
        local validTgt = tRoot and tRoot.Parent and tgt.Humanoid and tgt.Humanoid.Health > 0

        local lRoot = localPlr.Character and localPlr.Character:FindFirstChild("HumanoidRootPart")
        local needPredict = validTgt and (comboRunning or (cfg.TargetESP and cfg.PredictMovement))
        local predictedAimPos = needPredict and getPredictedPos(tRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength) or nil

        if validTgt and cfg.SilentAim and comboRunning and predictedAimPos then
            local originPos = lRoot and lRoot.Position or nil
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = predictedAimPos
            silentMouse.TargetPart = tRoot
            silentMouse.OriginPos = originPos
            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(predictedAimPos, originPos)
                bfMouseTable.Target = tRoot
            end
        elseif silentMouse.Owner == "AutoCombo" or (not comboRunning and not genv.__ZEN_AIMBOT_ACTIVE) then
            clearOwnedSilentMouse()
        end

        if tracerLine or predictCircle then
            if cfg.TargetESP and validTgt and tRoot then
                local cam = Workspace.CurrentCamera
                if cam then
                    local vpPos, onScreen = cam:WorldToViewportPoint(tRoot.Position)
                    if tracerLine then
                        if onScreen and vpPos.Z > 0 then
                            local vpSize = cam.ViewportSize
                            tracerLine.From = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.88)
                            tracerLine.To = Vector2.new(vpPos.X, vpPos.Y)
                            tracerLine.Color = (currentDist and currentDist <= cfg.ComboRange)
                                and Color3.fromRGB(46, 229, 157)
                                or Color3.fromRGB(0, 229, 255)
                            tracerLine.Visible = true
                        else
                            tracerLine.Visible = false
                        end
                    end
                    if predictCircle then
                        if cfg.PredictMovement and predictedAimPos then
                            local pVp, pOn = cam:WorldToViewportPoint(predictedAimPos)
                            if pOn and pVp.Z > 0 then
                                predictCircle.Position = Vector2.new(pVp.X, pVp.Y)
                                predictCircle.Visible = true
                            else
                                predictCircle.Visible = false
                            end
                        else
                            predictCircle.Visible = false
                        end
                    end
                else
                    if tracerLine then tracerLine.Visible = false end
                    if predictCircle then predictCircle.Visible = false end
                end
            else
                if tracerLine then tracerLine.Visible = false end
                if predictCircle then predictCircle.Visible = false end
            end
        end
    end)

    -- UI Controls
    Components.Section(tab, Core, "Macro Keybind")

    local triggerKeybind = Components.Keybind(tab, Core, "Phím Kích Hoạt Combo", "Bấm lần 1 để chạy combo, bấm lần 2 để hủy ngay (Mặc định: F6)", cfg.TriggerKey, function()
        toggleCombo("Phím Macro")
    end)
    if triggerKeybind and type(triggerKeybind.OnChanged) == "function" then
        triggerKeybind:OnChanged(function(newKey)
            cfg.TriggerKey = tostring(newKey or "F6")
            saveCfg()
            uiDirty = true
        end)
    end

    Components.Section(tab, Core, "Combo")

    local savedComboOptions = loadSavedCombosFromBuilder()
    if not savedComboMap[cfg.SavedCombo] then
        cfg.SavedCombo = "Không có"
    end
    Components.Dropdown(tab, Core, "Combo đã lưu", "Chọn 'Không có' để chạy Chuỗi chiêu tùy chỉnh, hoặc chọn combo đã lưu", savedComboOptions, cfg.SavedCombo, function(selected)
        cfg.SavedCombo = tostring(selected or "Không có")
        totalSteps = #parseSequence(getActiveSequenceText())
        saveCfg()
        uiDirty = true
    end)

    sequenceInput = Components.Input(tab, Core, "Chuỗi Chiêu Tùy Chỉnh", "Tự đồng bộ với Tạo Combo Riêng (VD: Gun:Z, Fruit:M1, SORU, Sword:X)", "Nhập chuỗi chiêu...", cfg.SequenceText, function(text)
        if type(text) == "string" then
            cfg.SequenceText = text
            totalSteps = #parseSequence(getActiveSequenceText())
            if text ~= lastSyncedSeqText then
                genv.__ZEN_CUSTOM_STEP_DELAYS = nil
                genv.__ZEN_CUSTOM_BLOCK_META = nil
            end
            saveCfg()
            uiDirty = true
        end
    end)

    Components.Slider(tab, Core, "Độ Trễ Giữa Chiêu (s)", "Thời gian chờ giữa mỗi kỹ năng", 0.01, 1.0, cfg.StepDelay, 0.01, function(v)
        cfg.StepDelay = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Trễ Đổi Vũ Khí (s)", "Thời gian chờ tối đa khi đổi vũ khí/slot", 0.04, 0.5, cfg.SlotDelay, 0.01, function(v)
        cfg.SlotDelay = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Combo Nhanh / Bỏ Chờ Busy", "Giảm tối đa thời gian chờ Busy để tung combo siêu nhanh", cfg.FastComboMode, function(v)
        cfg.FastComboMode = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Chọn Mục Tiêu & Phạm Vi")

    Components.Dropdown(tab, Core, "Ưu Tiên Mục Tiêu", "Ưu tiên mục tiêu gần nhất, gần tâm chuột hoặc máu thấp nhất", {
        "Nearest",
        "Closest To Crosshair",
        "Máu thấp nhất",
    }, cfg.TargetPriority, function(selected)
        cfg.TargetPriority = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Chế Độ Mục Tiêu", "Chỉ người chơi đối địch hoặc bao gồm Enemy NPC", {
        "Players Only",
        "Players + Enemies (NPC)",
    }, cfg.TargetMode, function(selected)
        cfg.TargetMode = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Phạm Vi Quét (studs)", "Phạm vi hiển thị thông tin & ESP mục tiêu", 20, 1000, cfg.DetectionRange, 5, function(v)
        cfg.DetectionRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Tầm Combo (studs)", "Khoảng cách tối đa cho phép khi kích hoạt combo", 5, 300, cfg.ComboRange, 5, function(v)
        cfg.ComboRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Bỏ Qua Đồng Đội / Ally", "Bỏ qua đồng đội (Hải Quân hoặc Ally trong Blox Fruits)", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Kiểm Tra PvP & Vùng An Toàn", "Không combo nếu bạn hoặc địch chưa bật PvP hoặc đang ở trong vùng an toàn", cfg.RequirePvPCheck, function(v)
        cfg.RequirePvPCheck = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hủy Khi Mất Mục Tiêu", "Hủy combo nếu mục tiêu chết, thoát hoặc ra ngoài phạm vi", cfg.CancelOnTargetLost, function(v)
        cfg.CancelOnTargetLost = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Ngắm Ẩn, Dự Đoán & Hiển Thị")

    Components.Toggle(tab, Core, "Ngắm Ẩn (Không Xoay Camera)", "Chiêu tự bay đúng hướng địch, không xoay Camera", cfg.SilentAim, function(v)
        cfg.SilentAim = v
        if not v then
            clearOwnedSilentMouse()
        end
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Dự Đoán Hướng Địch", "Đoán hướng chạy/lướt & độ cong di chuyển của địch để đón đầu chiêu", cfg.PredictMovement, function(v)
        cfg.PredictMovement = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Mạnh Dự Đoán", "Độ mạnh đón đầu hướng địch (1.0 = cân bằng, 1.4+ = bắt địch lướt nhanh)", 0.4, 2.0, cfg.PredictStrength, 0.1, function(v)
        cfg.PredictStrength = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Xoay Mặt Về Địch Khi Tung Chiêu", "Xoay hướng nhân vật về phía địch lúc tung chiêu (không xoay Camera)", cfg.FaceTargetOnCast, function(v)
        cfg.FaceTargetOnCast = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "ESP Mục Tiêu & Đường Kẻ", "Hiện Highlight, tên/máu và đường kẻ chỉ tới mục tiêu", cfg.TargetESP, function(v)
        cfg.TargetESP = v
        if not v then
            clearESP()
        end
        saveCfg()
        uiDirty = true
    end)

    -- Passive target-preview, periodic Auto Buso Haki (0.75s), & UI refresh loop
    Core.SpawnTask(function()
        local busoAccum = 0
        while not Core.State.Disposed do
            if not comboRunning then
                local tgt, dist = findBestTarget(cfg.DetectionRange)
                currentTarget = tgt
                currentDist = dist
                refreshUI()
            elseif uiDirty then
                uiDirty = false
                refreshUI()
            end
            busoAccum += 0.15
            if busoAccum >= 0.75 then
                busoAccum = 0
                ensureBusoHaki()
            end
            task.wait(0.15)
        end
    end)

    Core.OnCleanup(function()
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        genv.__ZEN_COMBO_RUNNING = false
        genv.__ZEN_TRIGGER_COMBO = nil
        genv.__ZEN_INDEX_HANDLER = nil
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        clearOwnedSilentMouse()
        pcall(function()
            RunService:UnbindFromRenderStep("ZEN_SilentAimPost")
        end)
        releaseAllHeldKeys(heldKeys)
        clearESP()
        if tracerLine then
            pcall(function() tracerLine:Remove() end)
            tracerLine = nil
        end
        if predictCircle then
            pcall(function() predictCircle:Remove() end)
            predictCircle = nil
        end
    end)

    refreshUI()
    Core.SetModuleStatus("AutoCombo", true, "Loaded v34 (Macro 1-Key Toggle)")
end

return AutoCombo
]===]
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
SOURCES["CooldownHUD"] = [===[
--[[
    ZEN HUB - CooldownHUD.lua
    Trách nhiệm: HUD nổi hiển thị trạng thái & thời gian hồi chiêu (Z/X/C/V/F) của toàn bộ vũ khí (Melee, Fruit, Sword, Gun).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CooldownHUD = {}

local CONFIG_PATH = "ZenHub/cooldownhud_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 1,
    Enabled = true,
    LockPosition = false,
    ShowReadyText = true,
    Opacity = 0.88,
    PosX = 24,
    PosY = 180,
}

local SKILL_KEYS = { "Z", "X", "C", "V", "F" }

local TOOL_CATEGORIES = {
    { Name = "Melee", Slot = 1, Keywords = { "melee", "fighting", "combat", "sanguine", "godhuman", "superhuman", "dragon talon", "sharkman", "electric claw", "death step", "dark step" } },
    { Name = "Trái", Slot = 2, Keywords = { "fruit", "blox fruit", "portal", "kitsune", "dough", "leopard", "buddha", "venom", "rumble", "ice", "light", "magma", "spirit", "control", "shadow", "trex", "mammoth" } },
    { Name = "Kiếm", Slot = 3, Keywords = { "sword", "katana", "cdk", "cursed dual", "ttk", "true triple", "yama", "tushita", "spikey", "cane", "trident", "anchor", "lamp", "buddy", "rengoku", "saber", "bisento", "pole" } },
    { Name = "Súng", Slot = 4, Keywords = { "gun", "guitar", "skull", "soul", "kabucha", "acidum", "bizarre", "serpent", "bow", "dragonstorm" } },
}

local function classifyTool(tool)
    local wType = string.lower(tostring(tool:GetAttribute("WeaponType") or tool.ToolTip or ""))
    local tName = string.lower(tool.Name)
    for _, cat in ipairs(TOOL_CATEGORIES) do
        for _, kw in ipairs(cat.Keywords) do
            if wType:find(kw, 1, true) or tName:find(kw, 1, true) then
                return cat.Name, cat.Slot
            end
        end
    end
    return nil, 99
end

local function getAllPlayerTools(localPlr)
    local list = {}
    local seen = {}
    local char = localPlr.Character
    if char then
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") and not seen[child] then
                seen[child] = true
                local cat, order = classifyTool(child)
                if cat then
                    table.insert(list, { Tool = child, Category = cat, Order = order, Equipped = true })
                end
            end
        end
    end
    local bp = localPlr:FindFirstChildOfClass("Backpack")
    if bp then
        for _, child in ipairs(bp:GetChildren()) do
            if child:IsA("Tool") and not seen[child] then
                seen[child] = true
                local cat, order = classifyTool(child)
                if cat then
                    table.insert(list, { Tool = child, Category = cat, Order = order, Equipped = false })
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.Order ~= b.Order then
            return a.Order < b.Order
        end
        return a.Tool.Name < b.Tool.Name
    end)
    return list
end

function CooldownHUD.Build(tab, ctx)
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

    -- Theo dõi tốc độ tụt thanh Cooldown để ước lượng số giây còn lại chính xác
    local cdTrackers = {} -- [toolName .. ":" .. key] = { LastScale, LastTime, EstRate, EstRem }

    local function readSkillCooldown(skillsGui, toolName, key)
        if not skillsGui then
            return false, 0, 0
        end
        local toolFrame = skillsGui:FindFirstChild(toolName)
        local keyFrame = toolFrame and toolFrame:FindFirstChild(key)
        if not keyFrame then
            return nil, 0, 0 -- skill không tồn tại trên vũ khí này
        end
        local cdFrame = keyFrame:FindFirstChild("Cooldown")
        if not cdFrame or not cdFrame:IsA("GuiObject") then
            return false, 0, 0
        end

        local scale = math.clamp(cdFrame.Size.X.Scale, 0, 1)
        local id = toolName .. ":" .. key
        local now = os.clock()
        local tr = cdTrackers[id]

        if scale <= 0.015 then
            cdTrackers[id] = nil
            return false, 0, 0
        end

        if not tr or scale > (tr.LastScale + 0.08) then
            cdTrackers[id] = {
                LastScale = scale,
                LastTime = now,
                EstRate = 0,
                EstRem = 0,
            }
            return true, scale, 0
        end

        local dt = now - tr.LastTime
        local dScale = tr.LastScale - scale
        if dt >= 0.08 and dScale > 0.002 then
            local rate = dScale / dt
            tr.EstRate = (tr.EstRate > 0) and (tr.EstRate * 0.65 + rate * 0.35) or rate
            tr.LastScale = scale
            tr.LastTime = now
        end
        local remSec = (tr.EstRate > 0.005) and (scale / tr.EstRate) or 0
        return true, scale, math.min(remSec, 99.9)
    end

    -- Tạo Floating ScreenGui
    local guiParent = (type(gethui) == "function" and gethui())
        or localPlr:FindFirstChildOfClass("PlayerGui")
        or game:GetService("CoreGui")

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ZEN_CooldownStatsHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Enabled = cfg.Enabled
    screenGui.Parent = guiParent
    Core.TrackInstance(screenGui)

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainPanel"
    mainFrame.Size = UDim2.fromOffset(215, 0)
    mainFrame.Position = UDim2.fromOffset(cfg.PosX, cfg.PosY)
    mainFrame.BackgroundColor3 = Color3.fromRGB(13, 17, 26)
    mainFrame.BackgroundTransparency = 1 - cfg.Opacity
    mainFrame.BorderSizePixel = 0
    mainFrame.AutomaticSize = Enum.AutomaticSize.Y
    mainFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = mainFrame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(0, 229, 255)
    stroke.Transparency = 0.6
    stroke.Thickness = 1
    stroke.Parent = mainFrame

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 5)
    pad.PaddingBottom = UDim.new(0, 5)
    pad.PaddingLeft = UDim.new(0, 7)
    pad.PaddingRight = UDim.new(0, 7)
    pad.Parent = mainFrame

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 3)
    layout.Parent = mainFrame

    local header = Instance.new("TextLabel")
    header.Name = "Header"
    header.LayoutOrder = 0
    header.Size = UDim2.new(1, 0, 0, 15)
    header.BackgroundTransparency = 1
    header.Font = Enum.Font.GothamBold
    header.TextSize = 11
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.TextColor3 = Color3.fromRGB(0, 229, 255)
    header.Text = "HỒI CHIÊU"
    header.Parent = mainFrame

    -- Dragging logic
    local dragging = false
    local dragStart, startPos
    Core.Connect(header.InputBegan, function(input)
        if cfg.LockPosition then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = mainFrame.Position
        end
    end)
    Core.Connect(UserInputService.InputChanged, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            local nx = math.floor(startPos.X.Offset + delta.X)
            local ny = math.floor(startPos.Y.Offset + delta.Y)
            mainFrame.Position = UDim2.fromOffset(nx, ny)
        end
    end)
    Core.Connect(UserInputService.InputEnded, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
            cfg.PosX = mainFrame.Position.X.Offset
            cfg.PosY = mainFrame.Position.Y.Offset
            saveCfg()
        end
    end)

    local rowsContainer = Instance.new("Frame")
    rowsContainer.Name = "Rows"
    rowsContainer.LayoutOrder = 1
    rowsContainer.Size = UDim2.new(1, 0, 0, 0)
    rowsContainer.AutomaticSize = Enum.AutomaticSize.Y
    rowsContainer.BackgroundTransparency = 1
    rowsContainer.Parent = mainFrame

    local rowsLayout = Instance.new("UIListLayout")
    rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rowsLayout.Padding = UDim.new(0, 3)
    rowsLayout.Parent = rowsContainer

    local rowPool = {} -- [idx] = { Frame, Title, Chips = { [key] = { Box, Label } } }

    local function getOrCreateRow(idx)
        if rowPool[idx] then
            return rowPool[idx]
        end

        local row = Instance.new("Frame")
        row.Name = "WeaponRow_" .. idx
        row.LayoutOrder = idx
        row.Size = UDim2.new(1, 0, 0, 31)
        row.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
        row.BackgroundTransparency = 0.25
        row.BorderSizePixel = 0
        row.Parent = rowsContainer

        local rCorner = Instance.new("UICorner")
        rCorner.CornerRadius = UDim.new(0, 5)
        rCorner.Parent = row

        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, -8, 0, 13)
        title.Position = UDim2.fromOffset(4, 1)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamSemibold
        title.TextSize = 10
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextColor3 = Color3.fromRGB(235, 240, 250)
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = row

        local chipsBar = Instance.new("Frame")
        chipsBar.Size = UDim2.new(1, -8, 0, 14)
        chipsBar.Position = UDim2.fromOffset(4, 15)
        chipsBar.BackgroundTransparency = 1
        chipsBar.Parent = row

        local chipsLayout = Instance.new("UIListLayout")
        chipsLayout.FillDirection = Enum.FillDirection.Horizontal
        chipsLayout.Padding = UDim.new(0, 3)
        chipsLayout.Parent = chipsBar

        local chips = {}
        for i, key in ipairs(SKILL_KEYS) do
            local chip = Instance.new("Frame")
            chip.Name = key
            chip.LayoutOrder = i
            chip.Size = UDim2.new(0.19, -2, 1, 0)
            chip.BackgroundColor3 = Color3.fromRGB(26, 95, 68)
            chip.BorderSizePixel = 0
            chip.Parent = chipsBar

            local cCorner = Instance.new("UICorner")
            cCorner.CornerRadius = UDim.new(0, 3)
            cCorner.Parent = chip

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 9
            lbl.TextColor3 = Color3.fromRGB(240, 255, 245)
            lbl.Text = key .. ":OK"
            lbl.Parent = chip

            chips[key] = { Box = chip, Label = lbl }
        end

        rowPool[idx] = { Frame = row, Title = title, Chips = chips }
        return rowPool[idx]
    end

    -- UI Tab Controls
    Components.Toggle(tab, Core, "Hiện bảng hồi chiêu (HUD)", "Hiện bảng thống kê thời gian hồi chiêu nổi trên màn hình", cfg.Enabled, function(v)
        cfg.Enabled = v
        screenGui.Enabled = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Khóa vị trí bảng HUD", "Khóa vị trí bảng HUD để không kéo nhầm khi PvP", cfg.LockPosition, function(v)
        cfg.LockPosition = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ mờ nền bảng HUD", "Độ đậm nền bảng HUD", 0.35, 1.0, cfg.Opacity, 0.05, function(v)
        cfg.Opacity = v
        mainFrame.BackgroundTransparency = 1 - v
        saveCfg()
    end)

    Components.Button(tab, Core, "Đặt lại vị trí bảng HUD", "Đưa bảng HUD về vị trí mặc định bên trái màn hình", function()
        cfg.PosX = DEFAULT_CFG.PosX
        cfg.PosY = DEFAULT_CFG.PosY
        mainFrame.Position = UDim2.fromOffset(cfg.PosX, cfg.PosY)
        saveCfg()
    end)

    local lastUpdateAt = 0
    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed or not cfg.Enabled then
            return
        end
        local now = os.clock()
        if (now - lastUpdateAt) < 0.10 then
            return
        end
        lastUpdateAt = now

        local playerGui = localPlr:FindFirstChildOfClass("PlayerGui")
        local mainGui = playerGui and playerGui:FindFirstChild("Main")
        local skillsGui = mainGui and mainGui:FindFirstChild("Skills")

        local tools = getAllPlayerTools(localPlr)
        local usedCount = 0

        for idx, entry in ipairs(tools) do
            usedCount = idx
            local rowObj = getOrCreateRow(idx)
            rowObj.Frame.Visible = true
            local eqTag = entry.Equipped and " [ĐANG CẦM]" or ""
            rowObj.Title.Text = string.format("[%s] %s%s", entry.Category, entry.Tool.Name, eqTag)
            rowObj.Title.TextColor3 = entry.Equipped
                and Color3.fromRGB(0, 229, 255)
                or Color3.fromRGB(230, 236, 245)

            for _, key in ipairs(SKILL_KEYS) do
                local chip = rowObj.Chips[key]
                local onCd, scale, remSec = readSkillCooldown(skillsGui, entry.Tool.Name, key)
                if onCd == nil then
                    chip.Box.Visible = false
                else
                    chip.Box.Visible = true
                    if onCd then
                        chip.Box.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
                        chip.Label.TextColor3 = Color3.fromRGB(255, 235, 235)
                        if remSec > 0.1 then
                            chip.Label.Text = string.format("%s:%.1fs", key, remSec)
                        else
                            chip.Label.Text = string.format("%s:%d%%", key, math.floor(scale * 100))
                        end
                    else
                        chip.Box.BackgroundColor3 = Color3.fromRGB(28, 110, 74)
                        chip.Label.TextColor3 = Color3.fromRGB(225, 255, 240)
                        chip.Label.Text = key .. ":OK"
                    end
                end
            end
        end

        -- Thêm dòng SORU (FlashstepCooldown)
        usedCount += 1
        local soruRow = getOrCreateRow(usedCount)
        soruRow.Frame.Visible = true
        soruRow.Title.Text = "[SORU] Tốc Biến (R)"
        soruRow.Title.TextColor3 = Color3.fromRGB(192, 132, 252)

        local char = localPlr.Character
        local fsCd = char and tonumber(char:GetAttribute("FlashstepCooldown")) or 0
        for idxKey, key in ipairs(SKILL_KEYS) do
            local chip = soruRow.Chips[key]
            if idxKey == 1 then
                chip.Box.Visible = true
                if fsCd > 0.1 then
                    chip.Box.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
                    chip.Label.TextColor3 = Color3.fromRGB(255, 235, 235)
                    chip.Label.Text = string.format("R:%.1fs", fsCd)
                else
                    chip.Box.BackgroundColor3 = Color3.fromRGB(28, 110, 74)
                    chip.Label.TextColor3 = Color3.fromRGB(225, 255, 240)
                    chip.Label.Text = "R:OK"
                end
            else
                chip.Box.Visible = false
            end
        end

        for i = usedCount + 1, #rowPool do
            rowPool[i].Frame.Visible = false
        end
    end)

    Core.OnCleanup(function()
        if screenGui and screenGui.Parent then
            pcall(function() screenGui:Destroy() end)
        end
    end)

    Core.SetModuleStatus("CooldownHUD", true, "Đã tải v1 (Hiển thị hồi chiêu)")
end

return CooldownHUD
]===]
SOURCES["CustomComboBuilder"] = [===[
--[[
    ZEN HUB - CustomComboBuilder.lua
    Trách nhiệm: Trình tạo Combo Macro 5 Slot (Khối Chiêu BLOCK 1..N + Hành Động Phụ) bằng tiếng Việt trên ZenUI.
    Lưu cấu hình 5 slot tại ZenHub/customcombo_builder_v3.json và đồng bộ sang AutoCombo qua __ZEN_APPLY_CUSTOM_COMBO.
]]

local CustomComboBuilder = {}

local CONFIG_PATH = "ZenHub/customcombo_builder_v3.json"
local MAX_SLOTS = 5

local WEAPON_OPTIONS = {
    "Melee",
    "Fruit",
    "Sword",
    "Gun",
}

local SKILL_OPTIONS = {
    "M1",
    "Z",
    "X",
    "C",
    "V",
    "F",
}

local MODE_OPTIONS = {
    "CHẠM",
    "HOLD",
}

local BACKUP_OPTIONS = {
    "Không Có",
    "Melee:Z",
    "Melee:X",
    "Melee:C",
    "Fruit:Z",
    "Fruit:X",
    "Sword:Z",
    "Sword:X",
    "Gun:Z",
    "Gun:X",
}

local function createDefaultSlot(index)
    return {
        Name = "Combo Slot " .. tostring(index),
        ExtraActions = {
            SoruAim = false,
            RaceV3 = false,
            BlockM1 = false,
        },
        Blocks = {},
    }
end

local function createDefaultBlock()
    return {
        Enabled = true,
        Mode = "CHẠM",
        Hold = 0.5,
        Weapon = "Melee",
        Skill = "Z",
        Jumps = 0,
        Backup = "Không Có",
        Delay = 0.08,
        soruAim = false,
        raceV3 = false,
        m1 = false,
    }
end

local function normalizeBlock(raw)
    local b = createDefaultBlock()
    if type(raw) ~= "table" then
        return b
    end
    b.Enabled = raw.Enabled ~= false
    b.Mode = (raw.Mode == "HOLD") and "HOLD" or "CHẠM"
    b.Hold = math.clamp(tonumber(raw.Hold) or 0.5, 0.1, 3.0)
    b.Weapon = table.find(WEAPON_OPTIONS, raw.Weapon) and raw.Weapon or "Melee"
    b.Skill = table.find(SKILL_OPTIONS, raw.Skill) and raw.Skill or "Z"
    b.Jumps = math.clamp(math.floor((tonumber(raw.Jumps) or 0) + 0.5), 0, 3)
    b.Backup = table.find(BACKUP_OPTIONS, raw.Backup) and raw.Backup or "Không Có"
    b.Delay = math.clamp(tonumber(raw.Delay) or 0.08, 0.02, 1.50)
    b.soruAim = (raw.soruAim == true) or (raw.SoruAim == true)
    b.raceV3 = (raw.raceV3 == true) or (raw.RaceV3 == true)
    b.m1 = (raw.m1 == true) or (raw.M1 == true)
    return b
end

local function normalizeSlot(raw, index)
    local s = createDefaultSlot(index)
    if type(raw) ~= "table" then
        return s
    end
    if type(raw.Name) == "string" and #raw.Name > 0 then
        s.Name = raw.Name
    end
    if type(raw.ExtraActions) == "table" then
        s.ExtraActions.SoruAim = raw.ExtraActions.SoruAim == true
        s.ExtraActions.RaceV3 = raw.ExtraActions.RaceV3 == true
        s.ExtraActions.BlockM1 = raw.ExtraActions.BlockM1 == true
    end
    if type(raw.Blocks) == "table" then
        for _, blk in ipairs(raw.Blocks) do
            table.insert(s.Blocks, normalizeBlock(blk))
        end
    end
    return s
end

local function formatStepToken(block)
    local weapon = block.Weapon or "Melee"
    local keyToken = block.Skill or "Z"
    if block.Mode == "HOLD" and keyToken ~= "M1" then
        local holdSec = math.max(0.1, tonumber(block.Hold) or 0.5)
        return string.format("%s:%s:%.1f", weapon, keyToken, holdSec)
    end
    return string.format("%s:%s", weapon, keyToken)
end

local function markDynamic(obj)
    if type(obj) == "table" and obj.Frame and type(obj.Frame.SetAttribute) == "function" then
        obj.Frame:SetAttribute("ZenDynamic", true)
    end
    return obj
end

function CustomComboBuilder.Build(tabOrProxy, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library

    local tab = (type(tabOrProxy) == "table" and tabOrProxy._container) or tabOrProxy

    local cfg = {
        ConfigVersion = 3,
        ActiveSlot = 1,
        Slots = {},
    }
    for i = 1, MAX_SLOTS do
        cfg.Slots[i] = createDefaultSlot(i)
    end

    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == 3 and type(saved.Slots) == "table" then
        cfg.ActiveSlot = math.clamp(math.floor(tonumber(saved.ActiveSlot) or 1), 1, MAX_SLOTS)
        for i = 1, MAX_SLOTS do
            cfg.Slots[i] = normalizeSlot(saved.Slots[i], i)
        end
    end

    local function getActiveSlot()
        local idx = math.clamp(math.floor(tonumber(cfg.ActiveSlot) or 1), 1, MAX_SLOTS)
        cfg.ActiveSlot = idx
        if not cfg.Slots[idx] then
            cfg.Slots[idx] = createDefaultSlot(idx)
        end
        return cfg.Slots[idx], idx
    end

    local function saveCfg()
        cfg.ConfigVersion = 3
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local function buildSequencePayload(slot)
        local tokens = {}
        local perStepDelays = {}
        local stepMetas = {}
        local extra = slot.ExtraActions or {}

        local function pushStep(token, delayVal, meta)
            table.insert(tokens, token)
            table.insert(perStepDelays, delayVal)
            table.insert(stepMetas, meta)
        end

        for i, block in ipairs(slot.Blocks) do
            if block.Enabled ~= false then
                local delayVal = tonumber(block.Delay) or 0.08
                pushStep(formatStepToken(block), delayVal, {
                    Type = "SkillBlock",
                    BlockIndex = i,
                    Weapon = block.Weapon,
                    Skill = block.Skill,
                    Mode = block.Mode,
                    Hold = block.Hold,
                    Jumps = tonumber(block.Jumps) or 0,
                    Backup = block.Backup or "Không Có",
                    Delay = delayVal,
                    soruAim = (extra.SoruAim == true) and (block.soruAim == true),
                    raceV3 = (extra.RaceV3 == true) and (block.raceV3 == true),
                    m1 = (extra.BlockM1 == true) and (block.m1 == true),
                })
            end
        end

        local seqText = table.concat(tokens, ", ")
        local blockMeta = {
            SlotIndex = cfg.ActiveSlot,
            SlotName = slot.Name,
            ExtraActions = {
                SoruAim = extra.SoruAim == true,
                RaceV3 = extra.RaceV3 == true,
                BlockM1 = extra.BlockM1 == true,
            },
            Steps = stepMetas,
            Backup = stepMetas,
            Jumps = stepMetas,
        }

        return seqText, perStepDelays, blockMeta
    end

    local slotStatusCard
    local slotNameInput
    local soruAimToggle
    local raceV3Toggle
    local blockM1Toggle

    local function refreshSlotStatusCard()
        if not slotStatusCard then
            return
        end
        local slot, idx = getActiveSlot()
        local enabledCount = 0
        for _, b in ipairs(slot.Blocks) do
            if b.Enabled ~= false then
                enabledCount += 1
            end
        end
        local extras = {}
        if slot.ExtraActions.SoruAim then table.insert(extras, "SORU AIM") end
        if slot.ExtraActions.RaceV3 then table.insert(extras, "RACE V3") end
        if slot.ExtraActions.BlockM1 then table.insert(extras, "BLOCK M1") end
        local extraText = (#extras > 0) and table.concat(extras, " • ") or "Không có"

        local seqText = buildSequencePayload(slot)
        local previewText = (#seqText > 0) and seqText or "(Chưa có khối chiêu nào đang bật)"

        Components.UpdateParagraph(
            slotStatusCard,
            Core,
            string.format("Slot %d/%d: %s", idx, MAX_SLOTS, tostring(slot.Name)),
            string.format("Khối bật: %d/%d | Phụ: %s\nChuỗi: %s", enabledCount, #slot.Blocks, extraText, previewText)
        )
    end

    local function syncToAutoCombo(showNotify)
        local slot, idx = getActiveSlot()
        local seqText, perStepDelays, blockMeta = buildSequencePayload(slot)
        if #seqText == 0 then
            if showNotify then
                Components.Notify(Library, Core, "Tạo Combo Riêng", "Slot " .. idx .. " chưa có khối chiêu hoặc hành động phụ nào đang bật!", 3)
            end
            return
        end

        local genv = type(getgenv) == "function" and getgenv() or {}
        genv.__ZEN_CUSTOM_STEP_DELAYS = perStepDelays
        genv.__ZEN_CUSTOM_BLOCK_META = blockMeta
        if type(genv.__ZEN_APPLY_CUSTOM_COMBO) == "function" then
            genv.__ZEN_APPLY_CUSTOM_COMBO(seqText, perStepDelays, blockMeta)
        end

        if showNotify then
            Components.Notify(
                Library,
                Core,
                "Tạo Combo Riêng",
                string.format("Đã áp dụng Slot %d (%s) với %d bước vào Combo!", idx, tostring(slot.Name), #perStepDelays),
                3
            )
        end
    end

    local rebuildAllBlocks
    local extraRowRefreshers = {}

    local function refreshAllExtraRows()
        for _, fn in ipairs(extraRowRefreshers) do
            pcall(fn)
        end
    end

    local function clearDynamicCards()
        table.clear(extraRowRefreshers)
        if tab and type(tab.ClearDynamicCards) == "function" then
            pcall(function()
                tab:ClearDynamicCards()
            end)
        end
    end

    local function buildBlockCard(index)
        local slot = getActiveSlot()
        local block = slot.Blocks[index]
        if not block then
            return
        end

        local parentScroll = (tab and type(tab.GetContainer) == "function" and tab:GetContainer()) or nil
        if not parentScroll then
            return
        end

        local DELAY_PRESETS = { 0.02, 0.05, 0.08, 0.12, 0.18, 0.25, 0.35, 0.50, 0.80, 1.20 }
        local HOLD_PRESETS = { 0.1, 0.2, 0.3, 0.5, 0.8, 1.0, 1.5, 2.0, 3.0 }

        local function nextInList(list, curVal)
            for idx, v in ipairs(list) do
                if v == curVal then
                    return list[(idx % #list) + 1]
                end
            end
            return list[1]
        end

        local function nextNearest(list, curVal)
            local bestIdx = 1
            local bestDiff = math.huge
            for idx, v in ipairs(list) do
                local d = math.abs(v - (tonumber(curVal) or 0))
                if d < bestDiff then
                    bestDiff = d
                    bestIdx = idx
                end
            end
            return list[(bestIdx % #list) + 1]
        end

        local card = Instance.new("Frame")
        card.Name = "CompactSkillBlock_" .. tostring(index)
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Color3.fromHex("#151024")
        card.BackgroundTransparency = 0.18
        card:SetAttribute("ZenDynamic", true)
        card.Parent = parentScroll

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 9)
        corner.Parent = card

        local stroke = Instance.new("UIStroke")
        stroke.Color = (block.Enabled ~= false) and Color3.fromHex("#5B4499") or Color3.fromHex("#2D234A")
        stroke.Thickness = 1
        stroke.Transparency = 0.25
        stroke.Parent = card

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 6)
        pad.PaddingBottom = UDim.new(0, 6)
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = card

        local listLayout = Instance.new("UIListLayout")
        listLayout.SortOrder = Enum.SortOrder.LayoutOrder
        listLayout.Padding = UDim.new(0, 4)
        listLayout.Parent = card

        -- Row 1: Header + Enable Toggle + Delete
        local row1 = Instance.new("Frame")
        row1.LayoutOrder = 1
        row1.Size = UDim2.new(1, 0, 0, 22)
        row1.BackgroundTransparency = 1
        row1.Parent = card

        local headerLbl = Instance.new("TextLabel")
        headerLbl.Size = UDim2.new(1, -96, 1, 0)
        headerLbl.BackgroundTransparency = 1
        headerLbl.Font = Enum.Font.GothamBold
        headerLbl.TextColor3 = Color3.fromHex("#C4B5FD")
        headerLbl.TextSize = 11
        headerLbl.TextXAlignment = Enum.TextXAlignment.Left
        headerLbl.TextTruncate = Enum.TextTruncate.AtEnd
        headerLbl.Parent = row1

        local function updateHeader()
            local stText = (block.Enabled ~= false) and "BẬT" or "TẮT"
            headerLbl.Text = string.format("#%d • %s:%s [%s]", index, tostring(block.Weapon), tostring(block.Skill), stText)
            stroke.Color = (block.Enabled ~= false) and Color3.fromHex("#5B4499") or Color3.fromHex("#2D234A")
        end
        updateHeader()

        local toggleBtn = Instance.new("TextButton")
        toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
        toggleBtn.Position = UDim2.new(1, -46, 0.5, 0)
        toggleBtn.Size = UDim2.fromOffset(42, 20)
        toggleBtn.BackgroundColor3 = (block.Enabled ~= false) and Color3.fromHex("#6D28D9") or Color3.fromHex("#251D3D")
        toggleBtn.AutoButtonColor = false
        toggleBtn.Font = Enum.Font.GothamBold
        toggleBtn.Text = (block.Enabled ~= false) and "ON" or "OFF"
        toggleBtn.TextColor3 = Color3.fromHex("#F8FAFC")
        toggleBtn.TextSize = 10
        toggleBtn.Parent = row1
        local tc = Instance.new("UICorner")
        tc.CornerRadius = UDim.new(0, 6)
        tc.Parent = toggleBtn

        toggleBtn.MouseButton1Click:Connect(function()
            block.Enabled = not (block.Enabled ~= false)
            toggleBtn.BackgroundColor3 = block.Enabled and Color3.fromHex("#6D28D9") or Color3.fromHex("#251D3D")
            toggleBtn.Text = block.Enabled and "ON" or "OFF"
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)

        local delBtn = Instance.new("TextButton")
        delBtn.AnchorPoint = Vector2.new(1, 0.5)
        delBtn.Position = UDim2.new(1, 0, 0.5, 0)
        delBtn.Size = UDim2.fromOffset(42, 20)
        delBtn.BackgroundColor3 = Color3.fromHex("#3B1622")
        delBtn.AutoButtonColor = false
        delBtn.Font = Enum.Font.GothamBold
        delBtn.Text = "Xóa"
        delBtn.TextColor3 = Color3.fromHex("#FCA5A5")
        delBtn.TextSize = 10
        delBtn.Parent = row1
        local dc = Instance.new("UICorner")
        dc.CornerRadius = UDim.new(0, 6)
        dc.Parent = delBtn

        delBtn.MouseButton1Click:Connect(function()
            local removeIdx = nil
            for idx, blk in ipairs(slot.Blocks) do
                if blk == block then
                    removeIdx = idx
                    break
                end
            end
            if removeIdx then
                table.remove(slot.Blocks, removeIdx)
                saveCfg()
                refreshSlotStatusCard()
                task.defer(rebuildAllBlocks)
            end
        end)

        local function makeChipRow(order)
            local r = Instance.new("Frame")
            r.LayoutOrder = order
            r.Size = UDim2.new(1, 0, 0, 24)
            r.BackgroundTransparency = 1
            r.Parent = card
            local rl = Instance.new("UIListLayout")
            rl.FillDirection = Enum.FillDirection.Horizontal
            rl.VerticalAlignment = Enum.VerticalAlignment.Center
            rl.Padding = UDim.new(0, 4)
            rl.Parent = r
            return r
        end

        local function makeChip(parentRow, order, scaleW, text, onClick)
            local b = Instance.new("TextButton")
            b.LayoutOrder = order
            b.Size = UDim2.new(scaleW, -3, 1, 0)
            b.BackgroundColor3 = Color3.fromHex("#0B0814")
            b.BackgroundTransparency = 0.1
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamMedium
            b.Text = text
            b.TextColor3 = Color3.fromHex("#E2E8F0")
            b.TextSize = 10.5
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.Parent = parentRow
            local bc = Instance.new("UICorner")
            bc.CornerRadius = UDim.new(0, 6)
            bc.Parent = b
            local bs = Instance.new("UIStroke")
            bs.Color = Color3.fromHex("#2D234A")
            bs.Thickness = 1
            bs.Parent = b
            b.MouseButton1Click:Connect(function()
                onClick(b)
            end)
            return b
        end

        -- Row 2: Mode | Weapon | Skill
        local row2 = makeChipRow(2)
        makeChip(row2, 1, 0.33, "Kiểu: " .. tostring(block.Mode), function(btn)
            block.Mode = nextInList(MODE_OPTIONS, block.Mode)
            btn.Text = "Kiểu: " .. tostring(block.Mode)
            saveCfg()
            refreshSlotStatusCard()
            task.defer(rebuildAllBlocks)
        end)
        makeChip(row2, 2, 0.34, "Vũ khí: " .. tostring(block.Weapon), function(btn)
            block.Weapon = nextInList(WEAPON_OPTIONS, block.Weapon)
            btn.Text = "Vũ khí: " .. tostring(block.Weapon)
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)
        makeChip(row2, 3, 0.33, "Chiêu: " .. tostring(block.Skill), function(btn)
            block.Skill = nextInList(SKILL_OPTIONS, block.Skill)
            btn.Text = "Chiêu: " .. tostring(block.Skill)
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)

        -- Row 3: Jumps | Backup | Delay | (Optional Hold)
        local row3 = makeChipRow(3)
        local isHold = (block.Mode == "HOLD")
        local wMain = isHold and 0.25 or 0.33
        local wMid = isHold and 0.25 or 0.34

        makeChip(row3, 1, wMain, "Nhảy: " .. tostring(tonumber(block.Jumps) or 0), function(btn)
            block.Jumps = ((tonumber(block.Jumps) or 0) + 1) % 4
            btn.Text = "Nhảy: " .. tostring(block.Jumps)
            saveCfg()
            syncToAutoCombo(false)
        end)
        makeChip(row3, 2, wMid, "Phụ: " .. tostring(block.Backup), function(btn)
            block.Backup = nextInList(BACKUP_OPTIONS, block.Backup)
            btn.Text = "Phụ: " .. tostring(block.Backup)
            saveCfg()
        end)
        makeChip(row3, 3, wMain, string.format("Trễ: %.2fs", tonumber(block.Delay) or 0.08), function(btn)
            block.Delay = nextNearest(DELAY_PRESETS, block.Delay)
            btn.Text = string.format("Trễ: %.2fs", block.Delay)
            saveCfg()
        end)
        if isHold then
            makeChip(row3, 4, 0.25, string.format("Giữ: %.1fs", tonumber(block.Hold) or 0.5), function(btn)
                block.Hold = nextNearest(HOLD_PRESETS, block.Hold)
                btn.Text = string.format("Giữ: %.1fs", block.Hold)
                saveCfg()
                refreshSlotStatusCard()
            end)
        end

        -- Row 4 (compact 20px mini-row): [Soru] [V3] [M1] (shown only when corresponding master toggle is ON)
        local rowExtra = Instance.new("Frame")
        rowExtra.LayoutOrder = 4
        rowExtra.Size = UDim2.new(1, 0, 0, 20)
        rowExtra.BackgroundTransparency = 1
        rowExtra.Parent = card
        local rowExtraLayout = Instance.new("UIListLayout")
        rowExtraLayout.FillDirection = Enum.FillDirection.Horizontal
        rowExtraLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        rowExtraLayout.Padding = UDim.new(0, 4)
        rowExtraLayout.Parent = rowExtra

        local function makeMiniExtra(order, label, fieldName)
            local b = Instance.new("TextButton")
            b.LayoutOrder = order
            b.Size = UDim2.new(0.33, -3, 1, 0)
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamBold
            b.TextSize = 9.5
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.Parent = rowExtra
            local bc = Instance.new("UICorner")
            bc.CornerRadius = UDim.new(0, 5)
            bc.Parent = b
            local bs = Instance.new("UIStroke")
            bs.Thickness = 1
            bs.Parent = b

            local function paintMini()
                local active = block[fieldName] == true
                b.Text = active and (label .. " ✓") or label
                b.BackgroundColor3 = active and Color3.fromHex("#5B21B6") or Color3.fromHex("#0B0814")
                b.BackgroundTransparency = active and 0.12 or 0.18
                b.TextColor3 = active and Color3.fromHex("#F5F3FF") or Color3.fromHex("#94A3B8")
                bs.Color = active and Color3.fromHex("#C4B5FD") or Color3.fromHex("#2D234A")
            end

            b.MouseButton1Click:Connect(function()
                block[fieldName] = not (block[fieldName] == true)
                paintMini()
                saveCfg()
                refreshSlotStatusCard()
                syncToAutoCombo(false)
            end)
            paintMini()
            return b, paintMini
        end

        local soruBtn, paintSoru = makeMiniExtra(1, "Soru", "soruAim")
        local v3Btn, paintV3 = makeMiniExtra(2, "V3", "raceV3")
        local m1Btn, paintM1 = makeMiniExtra(3, "M1", "m1")

        local function refreshThisExtraRow()
            local curSlot = getActiveSlot()
            local curExtra = curSlot.ExtraActions or {}
            local sOn = curExtra.SoruAim == true
            local vOn = curExtra.RaceV3 == true
            local mOn = curExtra.BlockM1 == true
            local countOn = (sOn and 1 or 0) + (vOn and 1 or 0) + (mOn and 1 or 0)

            soruBtn.Visible = sOn
            v3Btn.Visible = vOn
            m1Btn.Visible = mOn
            rowExtra.Visible = countOn > 0

            if countOn > 0 then
                local w = (countOn == 1 and 1) or (countOn == 2 and 0.5) or 0.33
                local pad = (countOn == 1) and 0 or -3
                soruBtn.Size = UDim2.new(w, pad, 1, 0)
                v3Btn.Size = UDim2.new(w, pad, 1, 0)
                m1Btn.Size = UDim2.new(countOn == 3 and 0.34 or w, pad, 1, 0)
            end
            paintSoru()
            paintV3()
            paintM1()
        end

        refreshThisExtraRow()
        table.insert(extraRowRefreshers, refreshThisExtraRow)
    end

    rebuildAllBlocks = function()
        clearDynamicCards()
        local slot = getActiveSlot()
        for i = 1, #slot.Blocks do
            buildBlockCard(i)
        end
        refreshSlotStatusCard()
    end

    local function switchToSlot(slotIndex)
        cfg.ActiveSlot = math.clamp(slotIndex, 1, MAX_SLOTS)
        saveCfg()
        local slot = getActiveSlot()

        if slotNameInput and type(slotNameInput.Set) == "function" then
            slotNameInput:Set(slot.Name, true)
        end
        if soruAimToggle and type(soruAimToggle.Set) == "function" then
            soruAimToggle:Set(slot.ExtraActions.SoruAim == true, true)
        end
        if raceV3Toggle and type(raceV3Toggle.Set) == "function" then
            raceV3Toggle:Set(slot.ExtraActions.RaceV3 == true, true)
        end
        if blockM1Toggle and type(blockM1Toggle.Set) == "function" then
            blockM1Toggle:Set(slot.ExtraActions.BlockM1 == true, true)
        end

        rebuildAllBlocks()
        syncToAutoCombo(false)
        Components.Notify(Library, Core, "Tạo Combo Riêng", string.format("Đã chuyển sang Slot %d: %s", cfg.ActiveSlot, tostring(slot.Name)), 2)
    end

    -- 1. Quản lý 5 Slot Combo
    Components.Section(tab, Core, "Quản Lý 5 Slot Combo")
    slotStatusCard = Components.Paragraph(tab, Core, "Slot 1/5", "Đang tải...")

    local initialSlot = getActiveSlot()
    slotNameInput = Components.Input(tab, Core, "Tên Slot", "Đặt tên gợi nhớ cho slot đang chọn", "Nhập tên slot...", initialSlot.Name, function(val)
        local slot = getActiveSlot()
        slot.Name = (#tostring(val) > 0) and tostring(val) or ("Combo Slot " .. tostring(cfg.ActiveSlot))
        saveCfg()
        refreshSlotStatusCard()
    end)

    for i = 1, MAX_SLOTS do
        Components.Button(tab, Core, "Chọn Slot " .. i, "Chuyển nhanh sang chỉnh sửa và dùng Slot " .. i, function()
            switchToSlot(i)
        end)
    end

    Components.Button(tab, Core, "Đặt Lại Slot Hiện Tại", "Khôi phục slot đang chọn về mặc định trống", function()
        local idx = cfg.ActiveSlot
        cfg.Slots[idx] = createDefaultSlot(idx)
        saveCfg()
        switchToSlot(idx)
    end)

    -- 2. Hành Động Phụ (theo từng slot)
    Components.Section(tab, Core, "Hành Động Phụ (Theo Slot)")

    soruAimToggle = Components.Toggle(tab, Core, "SORU AIM", "Bật để hiện nút [Soru] trên từng block và kích hoạt Soru Aim sau chiêu", initialSlot.ExtraActions.SoruAim == true, function(val)
        local slot = getActiveSlot()
        slot.ExtraActions.SoruAim = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    raceV3Toggle = Components.Toggle(tab, Core, "RACE V3", "Bật để hiện nút [V3] trên từng block và kích hoạt Race V3 (T) sau chiêu", initialSlot.ExtraActions.RaceV3 == true, function(val)
        local slot = getActiveSlot()
        slot.ExtraActions.RaceV3 = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    blockM1Toggle = Components.Toggle(tab, Core, "M1", "Bật để hiện nút [M1] trên từng block và đánh thường M1 sau chiêu", initialSlot.ExtraActions.BlockM1 == true, function(val)
        local slot = getActiveSlot()
        slot.ExtraActions.BlockM1 = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    -- 3. Điều khiển Khối Chiêu & Áp Dụng
    Components.Section(tab, Core, "Khối Chiêu (Skill Blocks)")

    Components.Button(tab, Core, "+ Thêm Khối Chiêu", "Thêm một khối chiêu mới vào slot hiện tại", function()
        local slot = getActiveSlot()
        table.insert(slot.Blocks, createDefaultBlock())
        saveCfg()
        buildBlockCard(#slot.Blocks)
        refreshSlotStatusCard()
    end)

    Components.Button(tab, Core, "Xóa Tất Cả", "Xóa toàn bộ khối chiêu trong slot hiện tại", function()
        local slot = getActiveSlot()
        table.clear(slot.Blocks)
        saveCfg()
        clearDynamicCards()
        refreshSlotStatusCard()
    end)

    Components.Button(tab, Core, "Áp Dụng Vào Combo", "Đồng bộ chuỗi chiêu, độ trễ và dữ liệu phụ sang Macro Combo", function()
        syncToAutoCombo(true)
    end)

    Components.Divider(tab, Core)

    rebuildAllBlocks()
    syncToAutoCombo(false)
    Core.SetModuleStatus("CustomComboBuilder", true, "Đã nạp v5 (5-Slot Macro Builder)")
end

return CustomComboBuilder
]===]
SOURCES["AutoMovement"] = [===[
--[[
    ZEN HUB - AutoMovement.lua
    Trách nhiệm: Tăng tốc độ chạy (Speed Boost) và Nhảy vô hạn (Infinite Jump).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AutoMovement = {}

local CONFIG_PATH = "ZenHub/automovement_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    SpeedBoostEnabled = false,
    WalkSpeed = 60,
    InfiniteJumpEnabled = false,
}

function AutoMovement.Build(tab, ctx)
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

    local function restoreWalkSpeed()
        local char = localPlr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Parent then
            pcall(function()
                hum.WalkSpeed = 16
            end)
        end
    end

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI DI CHUYỂN", "")

    local function refreshUI()
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format(
                "Tăng Tốc: %s  |  Nhảy Vô Hạn: %s",
                cfg.SpeedBoostEnabled and "BẬT" or "TẮT",
                cfg.InfiniteJumpEnabled and "BẬT" or "TẮT"
            ),
            string.format(
                "Tốc Độ Chạy: %d\nNhảy Vô Hạn: %s",
                cfg.WalkSpeed,
                cfg.InfiniteJumpEnabled and "Đang hoạt động" or "Đang tắt"
            )
        )
    end

    Components.Toggle(tab, Core, "Bật Tăng Tốc Độ Chạy", "Tăng tốc độ di chuyển của nhân vật", cfg.SpeedBoostEnabled, function(v)
        cfg.SpeedBoostEnabled = v
        if not v then
            restoreWalkSpeed()
        end
        saveCfg()
        refreshUI()
    end)

    Components.Slider(tab, Core, "Tốc Độ Chạy", "Điều chỉnh tốc độ chạy (mặc định của game là 16)", 16, 250, cfg.WalkSpeed, 2, function(v)
        cfg.WalkSpeed = v
        saveCfg()
        refreshUI()
    end)

    Components.Toggle(tab, Core, "Bật Nhảy Vô Hạn", "Cho phép nhảy liên tục trên không trung không giới hạn", cfg.InfiniteJumpEnabled, function(v)
        cfg.InfiniteJumpEnabled = v
        saveCfg()
        refreshUI()
    end)

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed or not cfg.SpeedBoostEnabled then
            return
        end

        local char = localPlr.Character
        if not char or not char.Parent then
            return
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return
        end

        local targetSpeed = math.clamp(tonumber(cfg.WalkSpeed) or 60, 16, 250)
        if hum.WalkSpeed ~= targetSpeed then
            pcall(function()
                hum.WalkSpeed = targetSpeed
            end)
        end

        local root = char:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") and hum.MoveDirection.Magnitude > 0.05 then
            local curVel = root.AssemblyLinearVelocity
            local horizSpeed = Vector3.new(curVel.X, 0, curVel.Z).Magnitude
            if horizSpeed < (targetSpeed * 0.85) then
                local moveDir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
                if moveDir.Magnitude > 0.05 then
                    local unitDir = moveDir.Unit
                    pcall(function()
                        root.AssemblyLinearVelocity = Vector3.new(
                            unitDir.X * targetSpeed,
                            curVel.Y,
                            unitDir.Z * targetSpeed
                        )
                    end)
                end
            end
        end
    end)

    Core.Connect(UserInputService.JumpRequest, function()
        if Core.State.Disposed or not cfg.InfiniteJumpEnabled or UserInputService:GetFocusedTextBox() then
            return
        end
        local char = localPlr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Parent and hum.Health > 0 then
            pcall(function()
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end)
        end
    end)

    Core.OnCleanup(function()
        restoreWalkSpeed()
    end)

    refreshUI()
    Core.SetModuleStatus("AutoMovement", true, "Đã tải v2 (Tốc Độ & Nhảy Vô Hạn)")
end

return AutoMovement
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
SOURCES["FruitESP"] = [===[
--[[
    ZEN HUB - FruitESP.lua
    Trách nhiệm: Định vị Trái Ác Quỷ (ESP Fruit) mặc định toàn bản đồ, hiển thị tên trái, khoảng cách và thông báo khi có trái.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FruitESP = {}

local CONFIG_PATH = "ZenHub/fruit_esp_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    Enabled = false,
    NotifyOnSpawn = true,
}

local function getFruitPart(obj)
    if not obj or not obj.Parent then
        return nil
    end
    local handle = obj:FindFirstChild("Handle")
    if handle and handle:IsA("BasePart") then
        return handle
    end
    if obj:IsA("Model") then
        if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
            return obj.PrimaryPart
        end
        return obj:FindFirstChildWhichIsA("BasePart")
    end
    return obj:FindFirstChildWhichIsA("BasePart")
end

local function isPlayerOwnedObject(obj)
    local cur = obj and obj.Parent
    while cur and cur ~= Workspace do
        if cur:IsA("Backpack") or cur:IsA("Player") then
            return true
        end
        if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then
            return true
        end
        cur = cur.Parent
    end
    return false
end

local function isSpawnedFruit(obj)
    if not obj or not obj.Parent then
        return false
    end
    if not (obj:IsA("Tool") or obj:IsA("Model")) then
        return false
    end
    if isPlayerOwnedObject(obj) then
        return false
    end

    local lowerName = string.lower(obj.Name or "")
    local looksLikeFruit = string.find(lowerName, "fruit", 1, true) ~= nil
        or obj:FindFirstChild("Fruit") ~= nil
        or obj:GetAttribute("OriginalName") ~= nil
        or obj:GetAttribute("FruitName") ~= nil

    if not looksLikeFruit then
        return false
    end

    return getFruitPart(obj) ~= nil
end

local function resolveFruitName(obj)
    local attr = obj:GetAttribute("OriginalName") or obj:GetAttribute("FruitName")
    if type(attr) == "string" and #attr > 0 then
        return attr
    end
    local nameVal = obj:FindFirstChild("FruitName") or obj:FindFirstChild("OriginalName")
    if nameVal and nameVal:IsA("StringValue") and #nameVal.Value > 0 then
        return nameVal.Value
    end
    local trimmed = (obj.Name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #trimmed == 0 or string.lower(trimmed) == "fruit" then
        return "Trái Ác Quỷ"
    end
    return trimmed
end

function FruitESP.Build(tabOrProxy, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local localPlr = Players.LocalPlayer

    local tab = (type(tabOrProxy) == "table" and tabOrProxy._container) or tabOrProxy

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(DEFAULT_CFG) do
            if saved[k] ~= nil and type(saved[k]) == type(v) then
                cfg[k] = saved[k]
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local tracked = {}
    local notifiedFruits = {}
    local activeCount = 0
    local uiDirty = true
    local lastScanAt = 0
    local lastUiAt = 0

    Components.Section(tab, Core, "Định Vị Trái Ác Quỷ (ESP Fruit)")
    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI ESP FRUIT", "")

    local function refreshUI()
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format("ESP FRUIT: %s", cfg.Enabled and "BẬT" or "TẮT"),
            string.format("Đang phát hiện: %d trái  |  Phạm vi: Toàn Bản Đồ", activeCount)
        )
    end

    local function destroyEntry(fruitObj)
        local entry = tracked[fruitObj]
        if not entry then
            return
        end
        tracked[fruitObj] = nil
        if entry.Billboard then
            pcall(function() entry.Billboard:Destroy() end)
        end
    end

    local function clearAll()
        local list = {}
        for obj in pairs(tracked) do
            table.insert(list, obj)
        end
        for _, obj in ipairs(list) do
            destroyEntry(obj)
        end
        if activeCount ~= 0 then
            activeCount = 0
            uiDirty = true
        end
    end

    local function createBillboard(adornee)
        local bb = Instance.new("BillboardGui")
        bb.Name = "ZEN_FruitESP_Tag"
        bb.AlwaysOnTop = true
        bb.MaxDistance = math.huge
        bb.Size = UDim2.fromOffset(190, 34)
        bb.StudsOffset = Vector3.new(0, 2.5, 0)
        bb.Adornee = adornee
        bb.Parent = adornee
        Core.TrackInstance(bb)

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Name = "FruitTitle"
        titleLbl.Size = UDim2.new(1, 0, 0, 16)
        titleLbl.Position = UDim2.fromOffset(0, 0)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 12
        titleLbl.TextColor3 = Color3.fromRGB(251, 191, 36)
        titleLbl.TextStrokeTransparency = 0.15
        titleLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
        titleLbl.Text = ""
        titleLbl.Parent = bb

        local distLbl = Instance.new("TextLabel")
        distLbl.Name = "FruitDist"
        distLbl.Size = UDim2.new(1, 0, 0, 14)
        distLbl.Position = UDim2.fromOffset(0, 16)
        distLbl.BackgroundTransparency = 1
        distLbl.Font = Enum.Font.GothamSemibold
        distLbl.TextSize = 10.5
        distLbl.TextColor3 = Color3.fromRGB(196, 181, 253)
        distLbl.TextStrokeTransparency = 0.15
        distLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        distLbl.Text = ""
        distLbl.Parent = bb

        return bb, titleLbl, distLbl
    end

    Components.Toggle(tab, Core, "Bật ESP Trái Ác Quỷ", "Tự động định vị tất cả trái ác quỷ trên toàn bản đồ", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            clearAll()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Thông Báo Khi Có Trái", "Gửi thông báo ngay khi phát hiện trái ác quỷ trên bản đồ", cfg.NotifyOnSpawn, function(v)
        cfg.NotifyOnSpawn = v
        saveCfg()
    end)

    local function collectSpawnedFruits()
        local found = {}
        local containers = { Workspace }
        local fruitsFolder = Workspace:FindFirstChild("Fruits")
        if fruitsFolder then
            table.insert(containers, fruitsFolder)
        end
        for _, container in ipairs(containers) do
            for _, child in ipairs(container:GetChildren()) do
                if isSpawnedFruit(child) then
                    found[child] = true
                end
            end
        end
        return found
    end

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed then
            return
        end
        local now = os.clock()
        if not cfg.Enabled then
            if uiDirty and (now - lastUiAt) >= 0.25 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        if (now - lastScanAt) >= 0.35 then
            lastScanAt = now
            local char = localPlr and localPlr.Character
            local lRoot = char and char:FindFirstChild("HumanoidRootPart")
            local cam = Workspace.CurrentCamera
            local refPos = (lRoot and lRoot:IsA("BasePart") and lRoot.Position)
                or (cam and cam.CFrame.Position)
                or Vector3.zero

            local validFruits = {}
            local count = 0
            local spawned = collectSpawnedFruits()

            for fruitObj in pairs(spawned) do
                local part = getFruitPart(fruitObj)
                if part then
                    local dist = (refPos - part.Position).Magnitude
                    validFruits[fruitObj] = true
                    count += 1
                    local fName = resolveFruitName(fruitObj)

                    if cfg.NotifyOnSpawn and not notifiedFruits[fruitObj] then
                        notifiedFruits[fruitObj] = true
                        Components.Notify(
                            Library,
                            Core,
                            "ESP Fruit",
                            string.format("Phát hiện %s cách %dm!", fName, math.floor(dist)),
                            4
                        )
                    end

                    local entry = tracked[fruitObj]
                    if not entry or entry.Part ~= part or not entry.Billboard or not entry.Billboard.Parent then
                        destroyEntry(fruitObj)
                        local bb, titleLbl, distLbl = createBillboard(part)
                        entry = {
                            Part = part,
                            Billboard = bb,
                            TitleLabel = titleLbl,
                            DistLabel = distLbl,
                        }
                        tracked[fruitObj] = entry
                    end

                    entry.TitleLabel.Text = "[FRUIT] " .. fName
                    entry.DistLabel.Text = string.format("%dm", math.floor(dist))
                end
            end

            local toRemove = {}
            for obj in pairs(tracked) do
                if not validFruits[obj] then
                    table.insert(toRemove, obj)
                end
            end
            for _, obj in ipairs(toRemove) do
                destroyEntry(obj)
            end

            for obj in pairs(notifiedFruits) do
                if not obj.Parent then
                    notifiedFruits[obj] = nil
                end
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

    Core.OnCleanup(function()
        clearAll()
        table.clear(notifiedFruits)
    end)

    refreshUI()
    Core.SetModuleStatus("FruitESP", true, "Đã tải v2 (ESP Fruit Toàn Map)")
end

return FruitESP
]===]
SOURCES["__MAIN__"] = [===[
--[[
    ZEN AUTO COMBO - Main.lua
    Trách nhiệm: Hiển thị hộp thoại chọn thiết bị (PC / Mobile), màn hình khởi tạo ZenUI (Splash/Loading Screen),
    nạp các module chức năng, khởi tạo ZenUI Minimal Premium Dark Glassmorphic UI, cập nhật telemetry và quản lý vòng đời.
]]

local BASE_FOLDER = "ZenHub"

if type(getgenv) == "function" then
    local prevCtx = getgenv().__ZEN_HUB_CTX
    if type(prevCtx) == "table" and prevCtx.Core and type(prevCtx.Core.Cleanup) == "function" then
        pcall(prevCtx.Core.Cleanup, false)
    end
end

local function loadModule(name)
    local bundledLoader = type(getgenv) == "function" and getgenv().__MARCI_LOAD_MODULE
    if type(bundledLoader) == "function" then
        local okB, resB = pcall(bundledLoader, name)
        if okB and resB ~= nil then
            return resB
        elseif not okB then
            warn("[Marci-PvP] Module error (" .. tostring(name) .. "): " .. tostring(resB))
        end
    end
    local path = string.format("%s/%s.lua", BASE_FOLDER, name)
    if type(isfile) == "function" and type(readfile) == "function" and isfile(path) then
        local src = readfile(path)
        local chunk, compileErr = loadstring(src, "@" .. path)
        if not chunk then
            error(string.format("Compile error in %s: %s", path, tostring(compileErr)))
        end
        return chunk()
    end
    error("Module file not found in workspace: " .. path)
end

local Core = loadModule("Core")
Core.State.Disposed = false
Core.State.StartTime = os.clock()
Core.SetModuleStatus("Core", true, "Loaded")

local Theme = loadModule("Theme")
Core.SetModuleStatus("Theme", true, "Loaded")

local beforeSnap = Core.SnapshotGuiRoot()

local okLib, Library = Core.SafeCall("ZenUI.Load", function()
    return loadModule("ZenUI")
end)

if not okLib or not Library then
    Core.LogError("Main", "Không thể nạp thư viện ZenUI.")
    return
end

Core.State.WindUI = Library
Core.State.Library = Library
Theme.ApplyZenTheme(Library, Core)

local ctx = {
    Core = Core,
    Theme = Theme,
    Components = nil,
    WindUI = Library,
    Library = Library,
    Window = nil,
}

if type(getgenv) == "function" then
    getgenv().__ZEN_HUB_CTX = ctx
end

local activePrompt = nil
local activeLoading = nil

Core.OnCleanup(function()
    if activePrompt and type(activePrompt.Destroy) == "function" then
        pcall(function() activePrompt:Destroy() end)
    end
    if activeLoading and type(activeLoading.Destroy) == "function" then
        pcall(function() activeLoading:Destroy() end)
    end
    Core.Cleanup(true)
end)

local function launchWithPlatform(platform)
    if Core.State.Disposed then
        return
    end

    local selectedPlatform = (platform == "Mobile") and "Mobile" or "PC"

    local Players = game:GetService("Players")
    local CoreGui = game:GetService("CoreGui")
    local LocalPlayer = Players.LocalPlayer

    local function resolveIntroParent()
        if type(gethui) == "function" then
            local okH, hui = pcall(gethui)
            if okH and hui then
                return hui
            end
        end
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if pg then
            return pg
        end
        return CoreGui
    end

    -- Khởi tạo các module song song trong lúc phát ZEN Cinematic Intro
    local modulesReady = false
    local Components, AutoCombo, Aimbot, CooldownHUD, CustomComboBuilder, AutoMovement, EnemyESP, FruitESP
    Core.SpawnTask(function()
        local function safeLoad(modName)
            local ok, res = Core.SafeCall("LoadModule:" .. modName, loadModule, modName)
            if ok and res ~= nil then
                return res
            end
            Core.SetModuleStatus(modName, false, tostring(res or "Load error"))
            return nil
        end

        Components = safeLoad("Components")
        ctx.Components = Components
        if Components then
            Core.SetModuleStatus("Components", true, "Loaded")
        end

        AutoCombo = safeLoad("AutoCombo")
        Aimbot = safeLoad("Aimbot")
        CooldownHUD = safeLoad("CooldownHUD")
        CustomComboBuilder = safeLoad("CustomComboBuilder")
        AutoMovement = safeLoad("AutoMovement")
        EnemyESP = safeLoad("EnemyESP")
        FruitESP = safeLoad("FruitESP")
        Core.SafeCall("Core.LoadConfig", Core.LoadConfig)
        modulesReady = true
    end)

    -- Chạy ZEN Cinematic Intro (từ ZEN_LOADING_PREVIEW/ZenLoading.lua)
    local ZenLoadingMod = nil
    local okIntroMod, modRes = Core.SafeCall("ZenLoading.Load", function()
        return loadModule("ZenLoading")
    end)
    if okIntroMod and type(modRes) == "table" and type(modRes.new) == "function" then
        ZenLoadingMod = modRes
    end

    local function attachSkipButton(introInst)
        if not introInst or not introInst.Gui then
            return
        end
        local skipBtn = Instance.new("TextButton")
        skipBtn.Name = "ZenSkipIntroButton"
        skipBtn.AnchorPoint = Vector2.new(1, 0)
        skipBtn.Position = UDim2.new(1, -18, 0, 18)
        skipBtn.Size = UDim2.fromOffset(104, 30)
        skipBtn.BackgroundColor3 = Color3.fromHex("#130F1E")
        skipBtn.BackgroundTransparency = 0.18
        skipBtn.BorderSizePixel = 0
        skipBtn.Font = Enum.Font.GothamBold
        skipBtn.Text = "Bỏ qua (Skip)"
        skipBtn.TextSize = 11
        skipBtn.TextColor3 = Color3.fromHex("#E9D5FF")
        skipBtn.ZIndex = 100
        skipBtn.AutoButtonColor = false
        skipBtn.Parent = introInst.Gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = skipBtn

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromHex("#A855F7")
        stroke.Thickness = 1
        stroke.Transparency = 0.3
        stroke.Parent = skipBtn

        skipBtn.MouseButton1Click:Connect(function()
            if introInst and not introInst.IsDestroyed and type(introInst.Skip) == "function" then
                pcall(function()
                    introInst:Skip()
                end)
            end
        end)
    end

    local function playCinematicIntro(onFinished)
        if not ZenLoadingMod then
            if type(onFinished) == "function" then
                onFinished()
            end
            return
        end

        local guiParent = resolveIntroParent()
        if guiParent then
            for _, child in ipairs(guiParent:GetChildren()) do
                if child.Name == "ZenHubLoadingPreview" then
                    pcall(function() child:Destroy() end)
                end
            end
        end

        local okNew, intro = Core.SafeCall("ZenLoading.new", function()
            return ZenLoadingMod.new(guiParent, {
                TitleText = "ZEN HUB",
                SubtitleText = "MACRO PVP • " .. selectedPlatform,
                LoadingText = "LOADING ZEN HUB...",
                AutoFadeOutOnComplete = true,
            })
        end)

        if not okNew or not intro then
            if type(onFinished) == "function" then
                onFinished()
            end
            return
        end

        activeLoading = intro
        if intro.Gui then
            Core.TrackInstance(intro.Gui)
        end
        attachSkipButton(intro)

        local introDone = false
        intro:Play(function()
            introDone = true
        end)

        local deadline = os.clock() + 12.0
        while not introDone and not Core.State.Disposed and not intro.IsDestroyed and os.clock() < deadline do
            task.wait(0.05)
        end

        if activeLoading == intro then
            activeLoading = nil
        end
        if not intro.IsDestroyed then
            pcall(function() intro:Destroy() end)
        end

        if type(onFinished) == "function" then
            onFinished()
        end
    end

    playCinematicIntro()

    local modDeadline = os.clock() + 8.0
    while not modulesReady and not Core.State.Disposed and os.clock() < modDeadline do
        task.wait(0.03)
    end

    if Core.State.Disposed or not modulesReady then
        return
    end

    local uiTabRef = nil

    local Window = Library:CreateWindow({
        Title = "ZEN AUTO COMBO",
        Subtitle = "Blox Fruits",
        Size = UDim2.fromOffset(800, 500),
        Platform = selectedPlatform,
        ToggleKeys = {
            Enum.KeyCode.LeftControl,
            Enum.KeyCode.RightControl,
            Enum.KeyCode.RightShift,
        },
        OnUnload = function()
            Core.Cleanup(false)
        end,
        OnSettings = function()
            if uiTabRef and type(Window.SelectTab) == "function" then
                Window:SelectTab(uiTabRef)
            end
        end,
        OnMobileCombo = function()
            local genv = type(getgenv) == "function" and getgenv() or nil
            if genv and type(genv.__ZEN_TRIGGER_COMBO) == "function" then
                Core.SafeCall("MobileCombo", genv.__ZEN_TRIGGER_COMBO)
            else
                Components.Notify(Library, Core, "ZEN AUTO COMBO", "Nhấn phím kích hoạt (mặc định F6) trong tab Macro Combo để bật/tắt combo!", 3)
            end
        end,
    })

    Core.State.Window = Window
    ctx.Window = Window
    Theme.ApplyZenTheme(Library, Core)

    if Window.ScreenGui then
        Core.TrackInstance(Window.ScreenGui)
    end
    Core.CaptureNewGuiInstances(beforeSnap)

    -- Live Telemetry helpers (Player, Bounty, Executor; Ping/FPS/Server/SessionTime handled by ZenUI)

    local function detectExecutorName()
        if type(identifyexecutor) == "function" then
            local ok, name = pcall(identifyexecutor)
            if ok and name and #tostring(name) > 0 then
                return tostring(name)
            end
        end
        if type(getexecutorname) == "function" then
            local ok, name = pcall(getexecutorname)
            if ok and name and #tostring(name) > 0 then
                return tostring(name)
            end
        end
        return "Trình chạy"
    end

    local function formatBountyNumber(val)
        local num = tonumber(val)
        if not num then
            return tostring(val or "0")
        end
        if num >= 1000000 then
            return string.format("%.2fM", num / 1000000)
        elseif num >= 1000 then
            return string.format("%.1fK", num / 1000)
        end
        return tostring(math.floor(num))
    end

    local function readPlayerBounty()
        if not LocalPlayer then
            return "0"
        end
        local ok, res = pcall(function()
            local ls = LocalPlayer:FindFirstChild("leaderstats")
            if ls then
                local stat = ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty") or ls:FindFirstChild("Honor")
                if stat then
                    return formatBountyNumber(stat.Value)
                end
            end
            return "0"
        end)
        return ok and res or "0"
    end

    local function syncTelemetry()
        if Core.State.Disposed or Window.Destroyed then
            return
        end
        if type(Window.SetProfile) == "function" and LocalPlayer then
            Window:SetProfile({
                Name = LocalPlayer.DisplayName or LocalPlayer.Name or "Người chơi",
                UserId = LocalPlayer.UserId,
                Bounty = readPlayerBounty(),
            })
        end
        if type(Window.SetFooterInfo) == "function" then
            Window:SetFooterInfo({
                Executor = detectExecutorName(),
            })
        end
    end

    syncTelemetry()
    Core.SpawnTask(function()
        while not Core.State.Disposed and not Window.Destroyed do
            task.wait(2)
            if Core.State.Disposed or Window.Destroyed then
                break
            end
            pcall(syncTelemetry)
        end
    end)

    -- Wire the 6 active feature tabs (no Hitbox tab)
    local autoComboTab = Window:AddTab("Macro Combo", "⚡", "Hệ thống macro combo 1 phím & chọn mục tiêu chính xác")
    Core.SafeCall("BuildTab:Macro Combo", AutoCombo.Build, autoComboTab, ctx)

    local aimbotTab = Window:AddTab("Tự Ngắm", "🎯", "Khóa mục tiêu, dự đoán di chuyển & hỗ trợ ngắm")
    Core.SafeCall("BuildTab:Aimbot", Aimbot.Build, aimbotTab, ctx)

    local cooldownHudTab = Window:AddTab("Thanh Hồi Chiêu", "⏱", "Theo dõi thời gian hồi chiêu kỹ năng & tộc trực quan")
    Core.SafeCall("BuildTab:Cooldown HUD", CooldownHUD.Build, cooldownHudTab, ctx)

    local customComboTab = Window:AddTab("Tạo Combo Riêng", "✦", "Trình tạo chuỗi macro 5 slot & khối chiêu tùy chỉnh")
    Core.SafeCall("BuildTab:Custom Combo", CustomComboBuilder.Build, customComboTab, ctx)

    local autoMovementTab = Window:AddTab("Di Chuyển", "➤", "Tự động di chuyển, né tránh & giữ khoảng cách PvP")
    Core.SafeCall("BuildTab:Auto Movement", AutoMovement.Build, autoMovementTab, ctx)

    local enemyEspTab = Window:AddTab("Định Vị (ESP)", "eye", "Hiển thị vị trí địch, trái ác quỷ (ESP Fruit), truy nã & Ken toàn bản đồ")
    Core.SafeCall("BuildTab:Enemy ESP", EnemyESP.Build, enemyEspTab, ctx)
    if FruitESP and type(FruitESP.Build) == "function" then
        Core.SafeCall("BuildTab:Fruit ESP", FruitESP.Build, enemyEspTab, ctx)
    end

    -- UI / Settings Tab
    local uiTab = Window:AddTab("Giao Diện", "⚙", "Cài đặt phím tắt, ẩn/hiện menu & dọn dẹp script")
    uiTabRef = uiTab
    Components.Section(uiTab, Core, "Điều Khiển Menu")
    Components.Label(uiTab, Core, "ZEN AUTO COMBO - Giao Diện ZenUI (" .. selectedPlatform .. ")")
    Components.Divider(uiTab, Core)
    Components.Keybind(uiTab, Core, "Phím Ẩn/Hiện Phụ", "Phím phụ để ẩn hoặc hiện menu", "Insert", function()
        if type(Window.Toggle) == "function" then
            Window:Toggle()
        end
    end)
    Components.Button(uiTab, Core, "Ẩn / Hiện Menu (Ctrl / RightShift)", "Ẩn hoặc hiện giao diện ZenUI", function()
        if type(Window.Toggle) == "function" then
            Window:Toggle()
        end
    end)
    Components.Button(uiTab, Core, "Phát Lại Intro (Replay Intro)", "Xem lại màn hình ZEN Cinematic Intro (có nút Bỏ qua)", function()
        if activeLoading and not activeLoading.IsDestroyed then
            return
        end
        Core.SpawnTask(function()
            playCinematicIntro()
        end)
    end)
    Components.Button(uiTab, Core, "Tắt Hẳn Script (Dọn Dẹp)", "Dọn dẹp toàn bộ kết nối và đóng giao diện", function()
        Core.Cleanup(false)
    end)

    Core.State.Initialized = true
    Core.SetModuleStatus("Main", true, "v4.2 ZenUI (" .. selectedPlatform .. ")")

    local notifyMsg = (selectedPlatform == "Mobile")
        and "Đã nạp ZenUI Mobile! Dùng nút nổi MENU & COMBO để thao tác nhanh."
        or "Đã nạp ZenUI! F6: Macro Combo • F8: Tự Ngắm • Ctrl / RightShift: Ẩn/Hiện."
    Components.Notify(Library, Core, "ZEN AUTO COMBO", notifyMsg, 4)
end

if type(Library.CreateDevicePrompt) == "function" then
    activePrompt = Library:CreateDevicePrompt({
        Title = "ZEN AUTO COMBO",
        Subtitle = "Chọn giao diện phù hợp với thiết bị",
        OnSelect = function(platform)
            task.spawn(launchWithPlatform, platform)
        end,
    })
    if activePrompt and activePrompt.ScreenGui then
        Core.TrackInstance(activePrompt.ScreenGui)
    end
else
    local UserInputService = game:GetService("UserInputService")
    local Workspace = game:GetService("Workspace")
    local cam = Workspace.CurrentCamera
    local vpX = cam and cam.ViewportSize.X or 1280
    local autoPlatform = (UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or vpX <= 980)) and "Mobile" or "PC"
    task.spawn(launchWithPlatform, autoPlatform)
end

return ctx
]===]

local CACHE = {}
local function loadModule(name)
    if CACHE[name] ~= nil then return CACHE[name] end
    local src = SOURCES[name]
    if not src then return nil end
    local fn, err = loadstring(src, "@MarciPvP/" .. tostring(name))
    if not fn then
        error("MarciPvP compile error [" .. tostring(name) .. "]: " .. tostring(err))
    end
    local res = fn()
    CACHE[name] = res
    return res
end

if type(getgenv) == "function" then
    getgenv().__MARCI_LOAD_MODULE = loadModule
end

return loadModule("__MAIN__")
