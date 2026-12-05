-- CourierCat Hub (rút gọn): chỉ còn phần "Người chơi"
-- Gồm: Bật tốc độ, Tốc độ, Hiện nút nhảy, Nhảy vô hạn

local function SafeLoad(Url)
    local Ok, Res = pcall(function() return loadstring(game:HttpGet(Url))() end)
    if not Ok or Res == nil then
        warn("[CourierCat] Không tải được: " .. Url .. " | " .. tostring(Res))
        return nil
    end
    return Res
end
local UILibrary = SafeLoad("https://raw.githubusercontent.com/congkun432-ops/CongSkibidiHub/refs/heads/main/menu_raw")
if not UILibrary then
    warn("[CourierCat] Dừng script vì thiếu thư viện UI (mạng hoặc executor không hỗ trợ HttpGet).")
    return
end

local CloneRef = cloneref or function(O) return O end
local Players = CloneRef(game:GetService("Players"))
local RunService = CloneRef(game:GetService("RunService"))
local ReplicatedStorage = CloneRef(game:GetService("ReplicatedStorage"))
local LocalPlayer = Players.LocalPlayer

local Character, Humanoid, RootPart
local Collision, CollisionClone, CollisionPart, CollisionPartClone
local OldJump = nil
local JumpButtonConnection = nil
local CanJumpConn = nil
local Connections = {}
local Floor = nil

local State = {
    SpeedBoost = false, SpeedValue = 16,
    EnableCharacterJump = false, InfiniteJumps = false,
}

-- Tầng hiện tại (Fools / OldHotel xử lý va chạm khác các tầng còn lại)
do
    local GameData = ReplicatedStorage:WaitForChild("GameData", 30)
    local FloorValue = GameData and GameData:WaitForChild("Floor", 10)
    if FloorValue then
        Floor = FloorValue.Value
        Connections.FloorTracker = FloorValue:GetPropertyChangedSignal("Value"):Connect(function()
            Floor = FloorValue.Value
        end)
    end
end

local function GetCurrentSpeed()
    local LiveModifiers = ReplicatedStorage:FindFirstChild("LiveModifiers")
    local Speed = 15
    if Character then
        Speed += Character:GetAttribute("SpeedBoost") or 0
        Speed += Character:GetAttribute("SpeedBoostBehind") or 0
        Speed += Character:GetAttribute("SpeedBoostExtra") or 0
    end
    if LiveModifiers then
        Speed += (LiveModifiers:FindFirstChild("PlayerFast") and 3 or 0)
        Speed += (LiveModifiers:FindFirstChild("PlayerFaster") and 6 or 0)
        Speed += (LiveModifiers:FindFirstChild("PlayerFastest") and 20 or 0)
    end
    return Speed
end

local function IsCrouching()
    if not CollisionPart then return false end
    if Floor == "Fools" or Floor == "OldHotel" then return Character and Character:GetAttribute("Crouching") end
    return CollisionPart.CollisionGroup == "PlayerCrouching"
end

local function HandleCharacter(NewChar)
    if Connections.MainHandler then Connections.MainHandler:Disconnect() end
    if Connections.SpeedLock then Connections.SpeedLock:Disconnect() end
    if JumpButtonConnection then JumpButtonConnection:Disconnect() end
    if CanJumpConn then CanJumpConn:Disconnect() end

    Character = NewChar
    Humanoid = NewChar:WaitForChild("Humanoid", 30)
    RootPart = NewChar:WaitForChild("HumanoidRootPart", 30)
    if not Humanoid or not RootPart then return end

    -- Khoá tốc độ: game đổi WalkSpeed thì đặt lại
    Connections.SpeedLock = Humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if State.SpeedBoost and Humanoid and Humanoid.WalkSpeed ~= State.SpeedValue then
            Humanoid.WalkSpeed = State.SpeedValue
        end
    end)

    -- Va chạm: tắt Collision gốc, bản clone lo va chạm thật (giúp speed không bị giật về)
    Collision = NewChar:WaitForChild("Collision", 10)
    CollisionPart = NewChar:FindFirstChild("CollisionPart") or Collision
    if CollisionClone then CollisionClone:Destroy(); CollisionClone = nil end
    if CollisionPartClone then CollisionPartClone:Destroy(); CollisionPartClone = nil end
    if Collision then
        CollisionClone = Collision:Clone(); CollisionClone.Parent = NewChar; CollisionClone.Name = "CollisionClone"; CollisionClone.Massless = true
        CollisionPartClone = CollisionPart:Clone(); CollisionPartClone.Parent = NewChar; CollisionPartClone.Name = "CollisionPartClone"
        CollisionPartClone.CanCollide = false; CollisionPartClone.Massless = true
    end

    Connections.MainHandler = RunService.RenderStepped:Connect(function()
        if not Character or not Humanoid or not RootPart then return end

        if State.SpeedBoost and Humanoid.WalkSpeed ~= State.SpeedValue then
            Humanoid.WalkSpeed = State.SpeedValue
        end

        if not Collision or not Collision.Parent then return end
        local IsFools = Floor == "Fools" or Floor == "OldHotel"
        if IsFools then
            Collision.Position = RootPart.Position
            Collision.CanCollide = false
            if Floor == "Fools" and Collision:FindFirstChild("CollisionCrouch") then
                Collision.CollisionCrouch.CanCollide = false
                if CollisionClone and CollisionClone:FindFirstChild("CollisionCrouch") then
                    CollisionClone.CollisionCrouch.CanCollide = false
                end
            end
            RootPart.CanCollide = true
        else
            Collision.CanCollide = false
            local CC = Collision:FindFirstChild("CollisionCrouch")
            if CC then CC.CanCollide = false end
            if CollisionClone and CollisionClone:FindFirstChild("CollisionCrouch") then
                local Crouch = IsCrouching()
                CollisionClone.CanCollide = not Crouch
                CollisionClone.CollisionCrouch.CanCollide = Crouch and true or false
            else
                RootPart.CanCollide = true
            end
        end

        if CollisionClone then
            CollisionClone.CollisionGroup = Collision.CollisionGroup
            local SrcCrouch = Collision:FindFirstChild("CollisionCrouch")
            local CloneCrouch = CollisionClone:FindFirstChild("CollisionCrouch")
            if SrcCrouch and CloneCrouch then CloneCrouch.CollisionGroup = SrcCrouch.CollisionGroup end
        end
    end)

    -- Nút nhảy + nhảy vô hạn
    if OldJump == nil then OldJump = NewChar:GetAttribute("CanJump") end
    Character:SetAttribute("CanJump", State.EnableCharacterJump and true or OldJump)

    task.spawn(function()
        local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 10); if not MainUI then return end
        local MainFrame = MainUI:FindFirstChild("MainFrame"); if not MainFrame then return end
        local MobileButtons = MainFrame:FindFirstChild("MobileButtons"); if not MobileButtons then return end
        local JumpButton = MobileButtons:FindFirstChild("JumpButton"); if not JumpButton then return end
        JumpButtonConnection = JumpButton.MouseButton1Down:Connect(function()
            if not State.InfiniteJumps then return end
            if not Humanoid or Humanoid.Health <= 0 then return end
            Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end)
    end)

    CanJumpConn = NewChar:GetAttributeChangedSignal("CanJump"):Connect(function()
        if State.EnableCharacterJump and NewChar:GetAttribute("CanJump") ~= true then
            NewChar:SetAttribute("CanJump", true)
        end
    end)
end

-- ===== Menu =====
local Window = UILibrary:CreateWindow({ HubName = "CourierCat Hub", AuthorName = "Courier cat" })
local PlayerTab = Window:CreateTab("Player")

local function MakeSection(Tab, Title, Open)
    if type(Tab.AddSection) == "function" then return Tab:AddSection(Title, Open) end
    return Tab
end
local SecPlayer = MakeSection(PlayerTab, "Người chơi", true)

SecPlayer:AddSwitch("Bật tốc độ", false, function(S)
    State.SpeedBoost = S
    if Humanoid then Humanoid.WalkSpeed = S and State.SpeedValue or GetCurrentSpeed() end
end)

SecPlayer:AddSlider("Tốc độ", 1, 60, 16, function(v)
    State.SpeedValue = v
    if State.SpeedBoost and Humanoid then Humanoid.WalkSpeed = State.SpeedValue end
end)

SecPlayer:AddSwitch("Hiện nút nhảy", false, function(S)
    State.EnableCharacterJump = S
    if Character then Character:SetAttribute("CanJump", S and true or OldJump) end
end)

SecPlayer:AddSwitch("Nhảy vô hạn", false, function(S) State.InfiniteJumps = S end)

-- ===== Khởi động =====
if LocalPlayer.Character then task.spawn(HandleCharacter, LocalPlayer.Character) end
Connections.CharacterAdded = LocalPlayer.CharacterAdded:Connect(function(NewChar)
    task.wait(0.5)
    HandleCharacter(NewChar)
end)
