-- Main Script Precision Hub | Prison Life

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
while not player do task.wait() player = Players.LocalPlayer end
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    camera = workspace.CurrentCamera or camera
end)
local defaultCameraFOV = camera.FieldOfView
local mouse = player:GetMouse()

-- ============ SETTINGS ============
getgenv().SilentAimSettings = {
    Enabled = false,
    ForceFieldCheck = false,
    TargetPart = "HumanoidRootPart",
    Method = "Raycast",
    VisibleCheck = false,
    TeamCheck = false,
    Smoothing = 0,
    HitChance = 100,
    FOVEnabled = false,
    FOVRadius = 100,
    FOVColor = Color3.fromRGB(255, 255, 255),
    FOVThickness = 1,
    FriendCheck = false,
    SpinbotSpeed = 0,
    ESPEnabled = false,
    ESPNamesEnabled = false,
    ESPTargetColor = Color3.fromRGB(255, 182, 255),
    TargetTeams = { Inmates = false, Guards = false, Criminals = false },
    HostileCheck = false,
    TrespassCheck = false,
    TracerColor = Color3.fromRGB(255, 182, 255),
    TracerThickness = 0.1,
    TracerESPEnabled = false,
    TracerTargetOnly = false,
    Autoshoot = false,
    SilentAimRange = 500,
    CameraFOVEnabled = false, 
    CameraFOV = 70,
    NoclipEnabled = false,
    InfiniteJumpEnabled = false,
    InvisibleEnabled = false,
    AntiInvisibleEnabled = false,
    TargetOnPlayer = {},
    IgnoreTargets = {},
    AimMode = "FOV",
    GunModEnabled = false,
    AutoFire = false,
    FastFirerateEnabled = false,
    ExcludeRemingtonFire = true,
    FireRateValue = 0.01,
    AutoReloadEnabled = false,
    KillEffectEnabled = false,
    KillEffectColor = Color3.fromRGB(255, 255, 255),
    KillEffectFadeDuration = 0.25,
    KillLogsEnabled = false,
    HitLogsEnabled = false,
    HitboxExpanderEnabled = false,
    HitboxTeamCheck = false,
    GetWeaponsList = {},
    AutoGetWeapons = false,
    InfiniteStamina = false,
    HitboxSize = 1,
    HitboxTransparency = 0.5,
    HitboxShape = "Box",
    GunSwitchList = {},
    GunSwitchDelay = 0.01,
    GunSwitchEnabled = false,
    GunSwitchCycleAll = false,
    AntiSitEnabled = false,
    ESPTextColor = Color3.fromRGB(255, 255, 255),
    ESPTargetTextColor = Color3.fromRGB(255, 182, 255),
    ESPTargetNameEnabled = false,
    TargetCustomText = "Target",
    ESPNameTextSize = 12,
    ESPTargetNameTextSize = 12,
    WallbangEnabled = false, -- removed from UI
    VehicleWallbangEnabled = false, -- removed from UI
}

local Settings = getgenv().SilentAimSettings
local currentSkybox = nil
local smoothedTargetPosition = nil
local currentTarget = nil
local lastTargetPlayer = nil
local shootRemote = nil

-- ============ LUDOWIG WALLBANG ============
-- Casts a ray that ONLY includes other players' characters, so walls and props are ignored.
-- Returns a real RaycastResult when a player is on the line of fire, otherwise nil.
Settings.Wallbang = { busy = false }

function Settings.Wallbang.cast(origin, direction, baseParams, collisionGroup)
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return nil end
    if direction.Magnitude < 30 then return nil end -- real shots are long rays; skips ground/camera checks

    local char = player.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not tool or tool:GetAttribute("ToolType") ~= "Gun" then return nil end

    local filterList = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and plr.Character then
            table.insert(filterList, plr.Character)
        end
    end
    if #filterList == 0 then return nil end

    local range = direction.Magnitude
    local r = tool:GetAttribute("Range")
    if type(r) == "number" and r == r then range = math.clamp(r, 1, 3000) end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = filterList
    params.IgnoreWater = true
    if typeof(baseParams) == "RaycastParams" then
        pcall(function()
            params.CollisionGroup = baseParams.CollisionGroup
            params.RespectCanCollide = baseParams.RespectCanCollide
        end)
    elseif collisionGroup then
        pcall(function() params.CollisionGroup = collisionGroup end)
    end

    Settings.Wallbang.busy = true
    local ok, result = pcall(workspace.Raycast, workspace, origin, direction.Unit * range, params)
    Settings.Wallbang.busy = false
    if ok then return result end
    return nil
end

function Settings.Wallbang.ignoreCars(Method, Arguments, Direction)
    if typeof(Direction) ~= "Vector3" or Direction.Magnitude < 30 then return end
    local char = player.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not tool or tool:GetAttribute("ToolType") ~= "Gun" then return end
    local cars = workspace:FindFirstChild("CarContainer")
    if not cars then return end

    if Method == "Raycast" then
        local old = Arguments[4]
        if typeof(old) ~= "RaycastParams" or old.FilterType == Enum.RaycastFilterType.Include then return end
        local np = RaycastParams.new()
        np.FilterType = old.FilterType
        local list = table.clone(old.FilterDescendantsInstances)
        table.insert(list, cars)
        np.FilterDescendantsInstances = list
        np.IgnoreWater = old.IgnoreWater
        pcall(function()
            np.CollisionGroup = old.CollisionGroup
            np.RespectCanCollide = old.RespectCanCollide
        end)
        Arguments[4] = np
    elseif Method == "FindPartOnRayWithIgnoreList" and typeof(Arguments[3]) == "table" then
        local list = table.clone(Arguments[3])
        table.insert(list, cars)
        Arguments[3] = list
    end
end

-- ============ FOV ============
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FOVGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local fovCircle = Instance.new("Frame", screenGui)
fovCircle.Size = UDim2.new(0, Settings.FOVRadius * 2, 0, Settings.FOVRadius * 2)
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
fovCircle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
fovCircle.BackgroundTransparency = 1
fovCircle.BorderSizePixel = 0
Instance.new("UICorner", fovCircle).CornerRadius = UDim.new(1, 0)
Instance.new("UIStroke", fovCircle).Color = Settings.FOVColor
fovCircle.UIStroke.Thickness = Settings.FOVThickness
fovCircle.Visible = false

function toggleFOVCircle(show)
    Settings.FOVEnabled = show == true
    if fovCircle then
        fovCircle.Visible = Settings.FOVEnabled
        local stroke = fovCircle:FindFirstChild("UIStroke")
        if stroke then stroke.Enabled = Settings.FOVEnabled end
    end
end

-- ============ FORCEFIELD CHECK ============
function toggleForceFieldCheck(enabled)
    Settings.ForceFieldCheck = enabled
end

-- ============ TRACER BEAM SYSTEM ============
local tracerBeams = {}

local function removeTracerBeam(plr)
    local data = tracerBeams[plr]
    if data then
        if data.Beam then data.Beam:Destroy() end
        if data.Start then data.Start:Destroy() end
        if data.End then data.End:Destroy() end
        tracerBeams[plr] = nil
    end
end

local function removeAllTracerBeams()
    for plr, _ in pairs(tracerBeams) do
        removeTracerBeam(plr)
    end
end

local function getPlayerTracerColor(plr)
    if currentTarget and currentTarget.Parent and plr.Character and currentTarget.Parent == plr.Character then
        return Settings.TracerColor
    end
    if plr.TeamColor then
        return plr.TeamColor.Color
    elseif plr.Team and plr.Team.TeamColor then
        return plr.Team.TeamColor.Color
    end
    return Settings.TracerColor
end

local function updateTracerBeam(plr)
    local char = plr.Character
    local localChar = player.Character
    local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
    local targetHRP = char and char:FindFirstChild("HumanoidRootPart")

    if not char or not localHRP or not targetHRP then
        removeTracerBeam(plr)
        return
    end

    local data = tracerBeams[plr]
    if data then
        if data.Start.Parent ~= localHRP or data.End.Parent ~= targetHRP then
            removeTracerBeam(plr)
            data = nil
        end
    end

    if not data then
        local attachment0 = Instance.new("Attachment")
        attachment0.Parent = localHRP

        local attachment1 = Instance.new("Attachment")
        attachment1.Parent = targetHRP

        local beam = Instance.new("Beam")
        beam.Name = "TracerBeam"
        beam.Attachment0 = attachment0
        beam.Attachment1 = attachment1
        beam.FaceCamera = true
        beam.Parent = targetHRP

        data = {
            Beam = beam,
            Start = attachment0,
            End = attachment1
        }
        tracerBeams[plr] = data
    end

    local color = getPlayerTracerColor(plr)
    data.Beam.Color = ColorSequence.new(color)
    data.Beam.Width0 = Settings.TracerThickness
    data.Beam.Width1 = Settings.TracerThickness
    data.Beam.Enabled = true
end

local function getCurrentTargetPlayer()
    if Settings.Enabled and currentTarget and currentTarget.Parent then
        local targetChar = currentTarget.Parent
        if targetChar:IsA("Model") then
            return Players:GetPlayerFromCharacter(targetChar)
        end
    end
    return nil
end

local function updateAllTracerBeams()
    if not Settings.ESPEnabled or not Settings.TracerESPEnabled then
        removeAllTracerBeams()
        return
    end

    if Settings.TracerTargetOnly then
        local targetPlayer = getCurrentTargetPlayer()

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                if plr == targetPlayer then
                    local char = plr.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if char and hum and hum.Health > 0 then
                        updateTracerBeam(plr)
                    else
                        removeTracerBeam(plr)
                    end
                else
                    removeTracerBeam(plr)
                end
            end
        end
        return
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if char and hum and hum.Health > 0 then
                updateTracerBeam(plr)
            else
                removeTracerBeam(plr)
            end
        end
    end

    for plr, _ in pairs(tracerBeams) do
        if not plr.Parent or plr == player then
            removeTracerBeam(plr)
        end
    end
end

-- ============ FOV POSITION ============
local GuiService = game:GetService("GuiService")

local function getAdjustedMousePosition()
    local mousePos = UserInputService:GetMouseLocation()
    local inset = GuiService:GetGuiInset()
    return Vector2.new(mousePos.X - inset.X, mousePos.Y - inset.Y)
end

local function updateFOVPosition()
    if not fovCircle then return end
    fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)

    local usingTouch = UserInputService:GetLastInputType() == Enum.UserInputType.Touch

    if usingTouch then
        fovCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
    else
        local adjustedMousePos = getAdjustedMousePosition()
        fovCircle.Position = UDim2.new(0, adjustedMousePos.X, 0, adjustedMousePos.Y)
    end
end

-- ============ MAIN FUNCTIONS ============
local function isVisible(targetCharacter)
    if not targetCharacter then return false end
    local targetHRP = targetCharacter:FindFirstChild("HumanoidRootPart")
    if not targetHRP then return false end

    local localChar = player.Character
    local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
    if not localHRP then return false end

    local origin = targetHRP.Position
    local direction = localHRP.Position - origin

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Blacklist
    params.FilterDescendantsInstances = {player.Character, targetCharacter}

    local result = workspace:Raycast(origin, direction, params)
    return result == nil
end

local function isValidTarget(plr)
    if not plr or plr == player then return false end
    if not plr.Character then return false end
    
    if Settings.IgnoreTargets and #Settings.IgnoreTargets > 0 then
        for _, name in ipairs(Settings.IgnoreTargets) do
            if plr.Name == name then
                return false
            end
        end
    end
    
    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
    local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then return false end
    
    if Settings.FriendCheck and player:IsFriendsWith(plr.UserId) then return false end
    
    if Settings.TeamCheck then
        if player.Team and plr.Team == player.Team then return false end
    end
    
    if plr.Team and Settings.TargetTeams then
        local anyTeamPicked = false
        for _, picked in pairs(Settings.TargetTeams) do
            if picked then anyTeamPicked = true break end
        end
        if anyTeamPicked and not Settings.TargetTeams[plr.Team.Name] then
            return false
        end
    end
    
    if Settings.SilentAimRange then
        local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if localRoot then
            local dist = (hrp.Position - localRoot.Position).Magnitude
            if dist > Settings.SilentAimRange then return false end
        end
    end

    if Settings.VisibleCheck then
        if not isVisible(plr.Character) then return false end
    end

    if Settings.ForceFieldCheck then
        if plr.Character:FindFirstChildOfClass("ForceField") then return false end
    end
    
    if Settings.HostileCheck or Settings.TrespassCheck then
        local localTeam = player.Team and player.Team.Name
        local targetTeam = plr.Team and plr.Team.Name
        
        local isGuardOrCriminal = (localTeam == "Guards" or localTeam == "Criminals")
        local isInmate = (targetTeam == "Inmates")
        
        if isGuardOrCriminal and isInmate then
            local hostile = plr.Character:GetAttribute("Hostile")
            local trespass = plr.Character:GetAttribute("Trespassing")
            
            if Settings.HostileCheck and Settings.TrespassCheck then
                if not hostile and not trespass then return false end
            elseif Settings.HostileCheck then
                if not hostile then return false end
            elseif Settings.TrespassCheck then
                if not trespass then return false end
            end
        end
    end
    
    return true
end

-- ============ RANDOM TARGET PART ============
local RandomPartNames = {"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart"}
local CurrentRandomPart = "HumanoidRootPart"

task.spawn(function()
    while true do
        if Settings.TargetPart == "Random" then
            CurrentRandomPart = RandomPartNames[math.random(1, #RandomPartNames)]
        end
        task.wait(0.5)
    end
end)

local function getEffectiveTargetPart()
    if Settings.TargetPart == "Random" then
        return CurrentRandomPart
    end
    return Settings.TargetPart
end

local function getClosestTarget()
    if Settings.TargetOnPlayer and #Settings.TargetOnPlayer > 0 then
        local closestTargetPart = nil
        local closestTargetDist = math.huge
        
        for _, targetName in ipairs(Settings.TargetOnPlayer) do
            local targetPlr = Players:FindFirstChild(targetName)
            if targetPlr and isValidTarget(targetPlr) then
                local part = targetPlr.Character:FindFirstChild(getEffectiveTargetPart()) or targetPlr.Character:FindFirstChild("HumanoidRootPart")
                if part then
                    local screenPos, onScreen = camera:WorldToViewportPoint(part.Position)
                    if onScreen then
                        local screenCenter = Vector2.new(camera.ViewportSize.X/2, camera.ViewportSize.Y/2)
                        local mousePos = getAdjustedMousePosition()
                        local useMouse = not UserInputService.TouchEnabled
                        local screenDist
                        if useMouse then
                            screenDist = (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(mousePos.X, mousePos.Y)).Magnitude
                        else
                            screenDist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        end
                        
                        if screenDist < closestTargetDist then
                            closestTargetPart = part
                            closestTargetDist = screenDist
                        end
                    end
                end
            end
        end
        
        if closestTargetPart then
            return closestTargetPart
        end
        return nil
    end
    
    local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not localRoot then return nil end
    
    local screenCenter = Vector2.new(camera.ViewportSize.X/2, camera.ViewportSize.Y/2)
    local mousePos = getAdjustedMousePosition()
    local useMouse = not UserInputService.TouchEnabled
    
    local closest = nil
    local shortestDistance = math.huge
    
    if Settings.AimMode == "Distance" then
        for _, plr in ipairs(Players:GetPlayers()) do
            if isValidTarget(plr) then
                local part = plr.Character:FindFirstChild(getEffectiveTargetPart()) or plr.Character:FindFirstChild("HumanoidRootPart")
                if part then
                    local worldDist = (part.Position - localRoot.Position).Magnitude
                    if worldDist < shortestDistance then
                        closest = part
                        shortestDistance = worldDist
                    end
                end
            end
        end
        return closest
    end
    
    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidTarget(plr) then
            local part = plr.Character:FindFirstChild(getEffectiveTargetPart()) or plr.Character:FindFirstChild("HumanoidRootPart")
            if part then
                local screenPos, onScreen = camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local screenDist
                    if useMouse then
                        screenDist = (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(mousePos.X, mousePos.Y)).Magnitude
                    else
                        screenDist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                    end
                    
                    if screenDist <= Settings.FOVRadius then
                        local worldDist = (part.Position - localRoot.Position).Magnitude
                        if worldDist < shortestDistance then
                            closest = part
                            shortestDistance = worldDist
                        end
                    end
                end
            end
        end
    end
    return closest
end

-- ============ SILENT AIM HOOK ============
-- Silent Aim Method by 7zz
local ExpectedArguments = {
    FindPartOnRayWithIgnoreList = {
        ArgCountRequired = 3,
        Args = { "Instance", "Ray", "table", "boolean", "boolean" }
    },
    FindPartOnRayWithWhitelist = {
        ArgCountRequired = 3,
        Args = { "Instance", "Ray", "table", "boolean" }
    },
    FindPartOnRay = {
        ArgCountRequired = 2,
        Args = { "Instance", "Ray", "Instance", "boolean", "boolean" }
    },
    Raycast = {
        ArgCountRequired = 3,
        Args = { "Instance", "Vector3", "Vector3", "RaycastParams" }
    }
}

local function CalculateChance(Percentage)
    Percentage = math.floor(Percentage)
    local chance = math.floor(Random.new().NextNumber(Random.new(), 0, 1) * 100) / 100
    return chance <= Percentage / 100
end

local function ValidateArguments(Args, RayMethod)
    local Matches = 0
    if #Args < RayMethod.ArgCountRequired then return false end
    for Pos, Argument in next, Args do
        if typeof(Argument) == RayMethod.Args[Pos] then
            Matches = Matches + 1
        end
    end
    return Matches >= RayMethod.ArgCountRequired
end

local function getSpreadDirection(Origin, OriginalDirection, HitPart)
    if typeof(HitPart) ~= "Instance" or not HitPart.Parent then 
        return OriginalDirection 
    end
    
    local OriginalDistance = OriginalDirection.Magnitude
    if OriginalDistance == 0 then OriginalDistance = 1000 end
    
    local PartSize = HitPart.Size
    local SpreadX = (math.random() - 0.5) * (PartSize.X + 2) * 0.2
    local SpreadY = (math.random() - 0.5) * (PartSize.Y + 2) * 0.2
    local SpreadZ = (math.random() - 0.5) * (PartSize.Z + 2) * 0.2
    
    local RandomOffset = Vector3.new(SpreadX, SpreadY, SpreadZ)
    if RandomOffset.Magnitude == 0 then
        RandomOffset = Vector3.new(0.1, 0.1, 0.1)
    end
    
    local BasePosition = smoothedTargetPosition or HitPart.Position
    local TargetPosition = BasePosition + RandomOffset
    
    local NewDirection = (TargetPosition - Origin)
    local NewDistance = NewDirection.Magnitude
    
    if NewDistance == 0 then
        return OriginalDirection
    end
    
    local FinalDistance = math.max(OriginalDistance, NewDistance)
    return NewDirection.Unit * FinalDistance
end

local function getRedirectedDirection(Origin, OriginalDirection)
    if currentTarget and currentTarget.Parent then
        return getSpreadDirection(Origin, OriginalDirection, currentTarget)
    end
    return nil
end

-- ============ HIT LOGS ============
local function registerHit(result)
    if not result then return end

    local hitPart
    if typeof(result) == "Instance" then
        hitPart = result
    elseif typeof(result) == "table" and result.Instance then
        hitPart = result.Instance
    end

    if not hitPart or not hitPart:IsA("BasePart") then return end

local char = hitPart:FindFirstAncestorOfClass("Model")
if not char then return end

local hitPlayer = Players:GetPlayerFromCharacter(char)
    if not hitPlayer or hitPlayer == player then return end

    if Settings.HitLogsEnabled then
        Library:Notify({
            Title = "Hit Logs",
            Description = "You hit " .. hitPlayer.Name,
            Time = 3,
        })
    end

    playHitSound()
end

local function isLocalPlayerShooting(Arguments, Method, Origin, OriginalDirection)
    local LocalChar = player.Character
    if not LocalChar then return false end

    local rayLength = OriginalDirection and OriginalDirection.Magnitude or 0

    if Origin and (Origin - camera.CFrame.Position).Magnitude <= 2 then
        if rayLength < 8 then
            return false
        end
    end

    local ignoreList = nil
    if Method == "Raycast" then
        local params = Arguments[4]
        if typeof(params) == "RaycastParams" then
            ignoreList = params.FilterDescendantsInstances
        end
    elseif Method == "FindPartOnRayWithIgnoreList" then
        if typeof(Arguments[3]) == "table" then
            ignoreList = Arguments[3]
        end
    elseif Method == "FindPartOnRay" or Method == "findPartOnRay" then
        if typeof(Arguments[3]) == "table" then
            ignoreList = Arguments[3]
        elseif typeof(Arguments[4]) == "table" then
            ignoreList = Arguments[4]
        end
    end

    if ignoreList then
        for _, inst in next, ignoreList do
            if inst == LocalChar then
                return true
            end
        end
    end

    if Origin and (Origin - camera.CFrame.Position).Magnitude <= 2 then
        return true
    end

    return false
end

local function tryGetOriginDirection(Method, Arguments)
    if Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRayWithWhitelist"
        or Method == "FindPartOnRay" or Method == "findPartOnRay" then
        local A_Ray = Arguments[2]
        if typeof(A_Ray) == "Ray" then
            return A_Ray.Origin, A_Ray.Direction
        end
    elseif Method == "Raycast" then
        local A_Origin = Arguments[2]
        local A_Direction = Arguments[3]
        if typeof(A_Origin) == "Vector3" and typeof(A_Direction) == "Vector3" then
            return A_Origin, A_Direction
        end
    end
    return nil, nil
end

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local self = ...
    local Method = getnamecallmethod()

    if Method == "Play" then
        if typeof(self) == "Instance" and self.ClassName == "Sound" and not checkcaller() then
            local tool = self.Parent and self.Parent.Parent
            local localChar = player.Character
            if localChar and tool and tool.Parent == localChar and tool.ClassName == "Tool" and tool:GetAttribute("ToolType") == "Gun" then
                local soundClone = self:Clone()
                soundClone.Parent = camera
                soundClone.Playing = true
                task.delay(5, soundClone.Destroy, soundClone)
                return
            end
        end
    elseif Method == "FireServer" then
        if shootRemote and self == shootRemote then
            local bulletData = select(2, ...)
            local firstPellet = type(bulletData) == "table" and bulletData[1] or nil
            local hitInstance = firstPellet and firstPellet[3] or nil

            task.defer(function()
                local success, validInstance = pcall(function()
                    return hitInstance and typeof(hitInstance) == "Instance" and hitInstance.Parent and hitInstance.Name ~= "" and hitInstance
                end)

                if success and validInstance then
                    registerHit(validInstance)
                end
            end)
        end
    elseif self == workspace
        and (Method == "Raycast" or Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRay"
            or Method == "findPartOnRay" or Method == "FindPartOnRayWithWhitelist")
        and not checkcaller() then
        if Settings.Wallbang.busy then return oldNamecall(...) end
        local Arguments = {...}
        local Origin, Direction = tryGetOriginDirection(Method, Arguments)

        if Origin and Direction and isLocalPlayerShooting(Arguments, Method, Origin, Direction) then
            -- Redirect for every ray API Prison Life may use (not only Settings.Method)
            if Settings.Enabled and not AutoShootRaycastInProgress then
                local methodOk = true
                if Settings.Method and Settings.Method ~= "All" then
                    -- still allow preferred method, but never block other gun ray types
                    methodOk = true
                end
                if methodOk then
                    local chance = CalculateChance(Settings.HitChance)
                    if chance == true then
                        local NewDir = getRedirectedDirection(Origin, Direction)
                        if NewDir then
                            if Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRayWithWhitelist"
                                or Method == "FindPartOnRay" or Method == "findPartOnRay" then
                                if typeof(Arguments[2]) == "Ray" then
                                    Arguments[2] = Ray.new(Origin, NewDir)
                                end
                            elseif Method == "Raycast" then
                                Arguments[3] = NewDir
                            end
                        end
                    end
                end
            end

            if Settings.VehicleWallbangEnabled then
                Settings.Wallbang.ignoreCars(Method, Arguments, Direction)
            end

            -- LUDOWIG WALLBANG: runs after silent aim, so it follows the redirected aim if one was applied
            if Settings.WallbangEnabled then
                local o2, d2 = tryGetOriginDirection(Method, Arguments)
                local wb = Settings.Wallbang.cast(o2 or Origin, d2 or Direction, Method == "Raycast" and Arguments[4] or nil)
                if wb then
                    if Method == "Raycast" then
                        return wb
                    end
                    return wb.Instance, wb.Position, wb.Normal, wb.Material
                end
            end

            local rets = table.pack(oldNamecall(unpack(Arguments)))
            return table.unpack(rets, 1, rets.n)
        end
    end
    return oldNamecall(...)
end))

-- ============ MAIN LOOP ============
task.spawn(function()
    while task.wait(0.1) do
        if Settings.Enabled then
            currentTarget = getClosestTarget()
        else
            currentTarget = nil
        end
    end
end)

local MaxSmoothTime = 1.5

RunService.RenderStepped:Connect(function(deltaTime)
    if workspace.CurrentCamera then
        if Settings.CameraFOVEnabled and Settings.CameraFOV then
            workspace.CurrentCamera.FieldOfView = Settings.CameraFOV
        else
            workspace.CurrentCamera.FieldOfView = defaultCameraFOV
        end
    end

    updateFOVPosition()
    if fovCircle then
        local on = Settings.FOVEnabled == true
        fovCircle.Visible = on
        fovCircle.Size = UDim2.new(0, Settings.FOVRadius * 2, 0, Settings.FOVRadius * 2)
        local stroke = fovCircle:FindFirstChild("UIStroke")
        if stroke then
            stroke.Thickness = Settings.FOVThickness
            stroke.Enabled = on
            stroke.Color = Settings.FOVColor
        end
    end
    
    if Settings.Enabled and currentTarget and currentTarget.Parent then
        if not smoothedTargetPosition then
            smoothedTargetPosition = currentTarget.Position
        else
            local tau = Settings.Smoothing * MaxSmoothTime
            local alpha = 1
            if tau > 0.0001 then
                alpha = 1 - math.exp(-deltaTime / tau)
            end
            smoothedTargetPosition = smoothedTargetPosition:Lerp(currentTarget.Position, alpha)
        end
    else
        smoothedTargetPosition = nil
    end
    
    updateAllTracerBeams()
end)

local function resetAllHighlights()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and plr.Character then
            local highlight = plr.Character:FindFirstChild("ESPHighlight")
            if highlight and highlight:IsA("Highlight") then
                local teamColor = Color3.fromRGB(255, 0, 0)
                if plr.TeamColor then teamColor = plr.TeamColor.Color
                elseif plr.Team and plr.Team.TeamColor then teamColor = plr.Team.TeamColor.Color end
                
                highlight.FillColor = teamColor
                highlight.OutlineColor = teamColor
                highlight.FillTransparency = 0.85
                highlight.OutlineTransparency = 0
            end
            
            local head = plr.Character:FindFirstChild("Head")
            if head then
                local billboard = head:FindFirstChild("ESPNameTag")
                if billboard then
                    local label = billboard:FindFirstChild("NameLabel") or billboard:FindFirstChildOfClass("TextLabel")
                    if label then
                        label.TextColor3 = Settings.ESPTextColor or Color3.fromRGB(255, 255, 255)
                        label.TextSize = Settings.ESPNameTextSize or 12
                        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                    end
                end
            end
        end
    end
end

local function highlightTarget(targetPlayer)
    if not targetPlayer or not targetPlayer.Character then return end
    
    local targetColor = Settings.ESPTargetColor or Color3.fromRGB(255, 182, 255)
    
    local highlight = targetPlayer.Character:FindFirstChild("ESPHighlight")
    if highlight and highlight:IsA("Highlight") then
        highlight.FillColor = targetColor
        highlight.OutlineColor = targetColor
        highlight.FillTransparency = 0.65
        highlight.OutlineTransparency = 0
    end
end

local function ensureTargetNameTag(head)
    local billboard = head:FindFirstChild("ESPTargetNameTag")
    if not billboard then
        billboard = Instance.new("BillboardGui")
        billboard.Name = "ESPTargetNameTag"
        billboard.Size = UDim2.new(0, 200, 0, 30)
        billboard.StudsOffset = Vector3.new(0, 1.5, 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = 2000
        billboard.Parent = head

        local label = Instance.new("TextLabel")
        label.Name = "TargetLabel"
        label.BackgroundTransparency = 1
        label.Size = UDim2.new(1, 0, 1, 0)
        label.Text = Settings.TargetCustomText or "Target"
        label.Font = Enum.Font.GothamBold
        label.TextStrokeTransparency = 0
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        label.Parent = billboard
    end
    return billboard
end

local function updateTargetNameTag(targetPlayer)
    if lastTargetPlayer and lastTargetPlayer ~= targetPlayer and lastTargetPlayer.Character then
        local oldHead = lastTargetPlayer.Character:FindFirstChild("Head")
        if oldHead then
            local oldBillboard = oldHead:FindFirstChild("ESPTargetNameTag")
            if oldBillboard then oldBillboard:Destroy() end
        end
    end

    if not targetPlayer or not targetPlayer.Character then return end
    local head = targetPlayer.Character:FindFirstChild("Head")
    if not head then return end

    if Settings.ESPTargetNameEnabled then
        local billboard = ensureTargetNameTag(head)
        local label = billboard:FindFirstChild("TargetLabel")
        if label then
            label.TextColor3 = Settings.ESPTargetTextColor or Color3.fromRGB(255, 182, 255)
            label.TextSize = Settings.ESPTargetNameTextSize or 12
            label.Text = Settings.TargetCustomText or "Target"
        end
    else
        local billboard = head:FindFirstChild("ESPTargetNameTag")
        if billboard then billboard:Destroy() end
    end
end

getgenv().SetTargetCustomText = function(text)
    if not text or text == "" then
        text = "Target"
    end
    Settings.TargetCustomText = text

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            if head then
                local billboard = head:FindFirstChild("ESPTargetNameTag")
                if billboard then
                    local label = billboard:FindFirstChild("TargetLabel")
                    if label then
                        label.Text = text
                    end
                end
            end
        end
    end
end

local function updateESPSync()
    if not Settings.ESPEnabled then
        return
    end
    
    resetAllHighlights()
    
    local targetPlayer = getCurrentTargetPlayer()
    
    if targetPlayer and targetPlayer.Character then
        highlightTarget(targetPlayer)
    end
    
    updateTargetNameTag(targetPlayer)
    
    lastTargetPlayer = targetPlayer
end

task.spawn(function()
    while task.wait(0.1) do
        if Settings.ESPEnabled then
            pcall(updateESPSync)
        end
    end
end)

-- ============ ESP AUTO REFRESH ============
task.spawn(function()
    while task.wait(0.5) do
        if Settings.ESPEnabled then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and plr.Character then
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        applyESP(plr)
                    else
                        removeESP(plr)
                    end
                end
            end
        end
    end
end)

-- ============ SPINBOT ============
RunService.RenderStepped:Connect(function()
    if Settings.SpinbotSpeed > 0 then
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(Settings.SpinbotSpeed), 0)
        end
    end
end)

-- ============ NOCLIP ============
task.spawn(function()
    pcall(function()
        local hook = newcclosure(function() end)
        local scanned = 0
        for _, obj in next, getgc(false) do
            if typeof(obj) == "function" then
                local ok, source = pcall(debug.info, obj, "s")
                if ok and source and source:find("CharacterCollision") then
                    pcall(hookfunction, obj, hook)
                end
            end
            scanned = scanned + 1
            if scanned % 75 == 0 then task.wait() end -- spread the scan over frames instead of freezing on load
        end
    end)
end)

local noclipConnection = nil

local function noclipStep()
    local char = player.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.CanCollide = false
        end
    end
end

local function startNoclip()
    if noclipConnection then return end
    noclipConnection = RunService.Stepped:Connect(noclipStep)
end

local function stopNoclip()
    if noclipConnection then
        noclipConnection:Disconnect()
        noclipConnection = nil
    end
end

getgenv().SetNoclipEnabled = function(v)
    Settings.NoclipEnabled = v == true
    if Settings.NoclipEnabled then
        startNoclip()
    else
        stopNoclip()
    end
end

local antiKillPlaneConn = nil
getgenv().SetAntiKillPlaneEnabled = function(v)
    if antiKillPlaneConn then
        antiKillPlaneConn:Disconnect()
        antiKillPlaneConn = nil
    end
    if v ~= true then return end
    antiKillPlaneConn = RunService.Heartbeat:Connect(function()
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then return end
        local y = root.Position.Y
        local clamped = math.clamp(y, -10, 179.99)
        local diff = clamped - y
        if math.abs(diff) > 0.001 then
            root.CFrame = root.CFrame + Vector3.new(0, diff, 0)
            local vel = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(vel.X, 0, vel.Z)
        end
    end)
end

getgenv().SetCameraNoclipEnabled = function(enabled)
    task.spawn(function()
        pcall(function()
            local popper = require(player.PlayerScripts.PlayerModule.CameraModule.ZoomController.Popper)
            local up1 = debug.getupvalue(popper, 3)
            local old = debug.getupvalue(up1, 7)
            if enabled then
                debug.setconstant(old, 16, 0)
            else
                debug.setconstant(old, 16, 0.25)
            end
        end)
    end)
end

-- ============ INFINITE JUMP ============
UserInputService.JumpRequest:Connect(function()
    if Settings.InfiniteJumpEnabled then
        local char = player.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

getgenv().SetInfiniteJumpEnabled = function(v)
    Settings.InfiniteJumpEnabled = v == true
end

-- ============ INVISIBLE ============
-- Method by A2Flacko
local InvisibleRealCFrame = nil
local InvisibleAnimationTrack = nil
local InvisibleRenderKey = "PrecisionInvisibleRender"
local InvisibleOriginalTransparency = {}
local InvisibleOriginalCanCollide = {}

local function loadInvisibleAnimation(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return nil end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if not animator then return nil end
    local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
    local animation = Instance.new("Animation")
    animation.AnimationId = isR15 and "rbxassetid://18665825805" or "rbxassetid://215384594"
    local track = animator:LoadAnimation(animation)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play(0, 0.001, 0)
    animation:Destroy()
    task.delay(0, function()
        track.TimePosition = isR15 and 1.95 or 0.4
    end)
    return track
end

local function stopInvisible()
    pcall(function()
        RunService:UnbindFromRenderStep(InvisibleRenderKey)
    end)
    if InvisibleAnimationTrack then
        InvisibleAnimationTrack:Stop()
        InvisibleAnimationTrack:Destroy()
        InvisibleAnimationTrack = nil
    end
    local character = player.Character
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if rootPart and InvisibleRealCFrame then
        rootPart.CFrame = InvisibleRealCFrame
        local currentVelocity = rootPart.AssemblyLinearVelocity
        rootPart.AssemblyLinearVelocity = Vector3.new(currentVelocity.X, 0, currentVelocity.Z)
    end
    InvisibleRealCFrame = nil

    if character then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") and part ~= rootPart then
                if InvisibleOriginalTransparency[part] ~= nil then
                    part.Transparency = InvisibleOriginalTransparency[part]
                end
                if InvisibleOriginalCanCollide[part] ~= nil then
                    part.CanCollide = InvisibleOriginalCanCollide[part]
                end
            end
        end
        if rootPart then
            rootPart.Transparency = 1
        end
    end
    table.clear(InvisibleOriginalTransparency)
    table.clear(InvisibleOriginalCanCollide)
end

local function startInvisible()
    local character = player.Character
    if not character then return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not rootPart then return end

    InvisibleAnimationTrack = loadInvisibleAnimation(character)
    InvisibleRealCFrame = nil

    table.clear(InvisibleOriginalTransparency)
    table.clear(InvisibleOriginalCanCollide)
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part ~= rootPart then
            InvisibleOriginalTransparency[part] = part.Transparency
            InvisibleOriginalCanCollide[part] = part.CanCollide
            part.Transparency = 0.5
            part.CanCollide = false
        end
    end
    rootPart.Transparency = 1

    pcall(function()
        RunService:UnbindFromRenderStep(InvisibleRenderKey)
    end)

    RunService:BindToRenderStep(InvisibleRenderKey, Enum.RenderPriority.Camera.Value - 1, function()
        if Settings.InvisibleEnabled and InvisibleRealCFrame and rootPart.Parent then
            rootPart.CFrame = InvisibleRealCFrame
            if InvisibleAnimationTrack then
                InvisibleAnimationTrack:AdjustWeight(0.001)
            end
        end
    end)
end

RunService.Heartbeat:Connect(function()
    if not Settings.InvisibleEnabled then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not rootPart then return end

    local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
    local dropOffset = humanoid.HipHeight + (rootPart.Size.Y / 2) - 1
    local currentVelocity = rootPart.AssemblyLinearVelocity
    InvisibleRealCFrame = rootPart.CFrame
    rootPart.CFrame = (rootPart.CFrame - Vector3.new(0, dropOffset, 0)) * CFrame.Angles(math.rad(isR15 and 180 or 90), 0, 0)
    if humanoid.Health > 0 then
        local state = humanoid:GetState()
        local inAir = humanoid.FloorMaterial == Enum.Material.Air or state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
        if inAir or currentVelocity.Y > 0.5 or Settings.InfiniteJumpEnabled then
            rootPart.AssemblyLinearVelocity = currentVelocity
        else
            rootPart.AssemblyLinearVelocity = Vector3.new(currentVelocity.X, 0, currentVelocity.Z)
        end
    end
    if InvisibleAnimationTrack then
        InvisibleAnimationTrack:AdjustWeight(100)
    end
end)

player.CharacterAdded:Connect(function(character)
    if Settings.InvisibleEnabled then
        task.wait(3)
        if Settings.InvisibleEnabled and character.Parent then
            local hum = character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                startInvisible()
            end
        end
    end
end)

getgenv().SetInvisibleEnabled = function(v)
    Settings.InvisibleEnabled = v == true
    if Settings.InvisibleEnabled then
        startInvisible()
    else
        stopInvisible()
    end
end

local AntiInvisibleThreads = {}
local AntiInvisibleConnections = {}
local AntiInvisibleWhitelist = {
    ["http://www.roblox.com/asset/?id=125750702"] = true,
    ["http://www.roblox.com/asset/?id=128777973"] = true,
    ["http://www.roblox.com/asset/?id=128853357"] = true,
    ["http://www.roblox.com/asset/?id=129423030"] = true,
    ["http://www.roblox.com/asset/?id=129423131"] = true,
    ["http://www.roblox.com/asset/?id=129967390"] = true,
    ["http://www.roblox.com/asset/?id=129967478"] = true,
    ["http://www.roblox.com/asset/?id=178130996"] = true,
    ["http://www.roblox.com/asset/?id=180426354"] = true,
    ["http://www.roblox.com/asset/?id=180435571"] = true,
    ["http://www.roblox.com/asset/?id=180435792"] = true,
    ["http://www.roblox.com/asset/?id=180436148"] = true,
    ["http://www.roblox.com/asset/?id=180436334"] = true,
    ["http://www.roblox.com/asset/?id=182393478"] = true,
    ["http://www.roblox.com/asset/?id=182435998"] = true,
    ["http://www.roblox.com/asset/?id=182436842"] = true,
    ["http://www.roblox.com/asset/?id=182436935"] = true,
    ["http://www.roblox.com/asset/?id=182491037"] = true,
    ["http://www.roblox.com/asset/?id=182491065"] = true,
    ["http://www.roblox.com/asset/?id=182491248"] = true,
    ["http://www.roblox.com/asset/?id=182491277"] = true,
    ["http://www.roblox.com/asset/?id=182491368"] = true,
    ["http://www.roblox.com/asset/?id=182491423"] = true,
    ["rbxassetid://279227693"] = true,
    ["rbxassetid://279229192"] = true,
    ["rbxassetid://287112271"] = true,
    ["rbxassetid://388723916"] = true,
    ["rbxassetid://388726667"] = true,
    ["rbxassetid://389472570"] = true,
    ["rbxassetid://405194080"] = true,
    ["rbxassetid://405212265"] = true,
    ["rbxassetid://481088553"] = true,
    ["rbxassetid://481089053"] = true,
    ["rbxassetid://484200742"] = true,
    ["rbxassetid://484926359"] = true,
    ["rbxassetid://83690472549256"] = true,
    ["rbxassetid://107176344504758"] = true,
    ["rbxassetid://111090572475133"] = true,
    ["rbxassetid://113267949064300"] = true,
    ["rbxassetid://131326339350805"] = true,
    ["rbxassetid://18665825805"] = true,
    ["rbxassetid://215384594"] = true,
}

pcall(function()
    for _, animation in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if animation:IsA("Animation") then
            AntiInvisibleWhitelist[animation.AnimationId] = true
        end
    end
end)

local function watchAnimationTrack(track)
    local animationId = track.Animation and track.Animation.AnimationId
    if not animationId or AntiInvisibleWhitelist[animationId] then return end
    if AntiInvisibleThreads[track] then
        task.cancel(AntiInvisibleThreads[track])
    end
    AntiInvisibleThreads[track] = task.spawn(function()
        repeat
            track:AdjustWeight(0, 0)
            task.wait()
        until not (track.IsPlaying and Settings.AntiInvisibleEnabled)
        AntiInvisibleThreads[track] = nil
    end)
end

local function hookCharacterAnimations(character)
    local humanoid = character:WaitForChild("Humanoid", 5)
    if not humanoid then return end
    local animator = humanoid:WaitForChild("Animator", 5)
    if not animator then return end

    local connection = animator.AnimationPlayed:Connect(function(track)
        if Settings.AntiInvisibleEnabled then
            watchAnimationTrack(track)
        end
    end)
    AntiInvisibleConnections[character] = connection

    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
        if Settings.AntiInvisibleEnabled then
            watchAnimationTrack(track)
        end
    end
end

local function hookPlayerAnimations(plr)
    if plr == player then return end
    if plr.Character then
        task.spawn(hookCharacterAnimations, plr.Character)
    end
    plr.CharacterAdded:Connect(function(character)
        task.spawn(hookCharacterAnimations, character)
    end)
end

for _, plr in ipairs(Players:GetPlayers()) do
    hookPlayerAnimations(plr)
end
Players.PlayerAdded:Connect(hookPlayerAnimations)

getgenv().SetAntiInvisibleEnabled = function(v)
    Settings.AntiInvisibleEnabled = v == true
end

local HeadlessMeshId = "rbxassetid://1095708"
local KorbloxMeshId = "rbxassetid://101851696"
local KorbloxTextureId = "rbxassetid://101851254"

local function applyHeadless(character)
    local head = character:FindFirstChild("Head")
    if not head then return end

    head.Transparency = 1
    head.CanCollide = false

    local face = head:FindFirstChildOfClass("Decal")
    if face then face:Destroy() end

    for _, v in ipairs(head:GetChildren()) do
        if v:IsA("SpecialMesh") or v:IsA("CharacterMesh") then
            v:Destroy()
        end
    end

    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.FileMesh
    mesh.MeshId = HeadlessMeshId
    mesh.Scale = Vector3.new(0.001, 0.001, 0.001)
    mesh.Parent = head
end

local function applyKorblox(character)
    local rightLeg = character:FindFirstChild("Right Leg")
    if not rightLeg then return end

    for _, v in ipairs(rightLeg:GetChildren()) do
        if v:IsA("SpecialMesh") or v:IsA("CharacterMesh") then
            v:Destroy()
        end
    end

    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.FileMesh
    mesh.MeshId = KorbloxMeshId
    mesh.TextureId = KorbloxTextureId
    mesh.Scale = Vector3.new(1, 1, 1)
    mesh.Parent = rightLeg
end

getgenv().SetHeadlessEnabled = function(v)
    Settings.HeadlessEnabled = v == true
    if Settings.HeadlessEnabled and player.Character then
        applyHeadless(player.Character)
    end
end

getgenv().SetKorbloxEnabled = function(v)
    Settings.KorbloxEnabled = v == true
    if Settings.KorbloxEnabled and player.Character then
        applyKorblox(player.Character)
    end
end

player.CharacterAdded:Connect(function(character)
    task.wait(1)
    if Settings.HeadlessEnabled then
        applyHeadless(character)
    end
    if Settings.KorbloxEnabled then
        applyKorblox(character)
    end
end)

-- ============ ANTI SIT ============
local antiSitConnections = {}

local function disconnectAntiSit()
    for _, connection in antiSitConnections do
        connection:Disconnect()
    end
    antiSitConnections = {}
end

local function hookAntiSit(char)
    disconnectAntiSit()

    local humanoid = char:WaitForChild("Humanoid", 5)
    if not humanoid then return end

    table.insert(antiSitConnections, humanoid.Seated:Connect(function(active, seatPart)
        if not Settings.AntiSitEnabled then return end
        if active and seatPart and not seatPart:IsA("VehicleSeat") then
            humanoid.Jump = true
            humanoid.Sit = false
        end
    end))
end

hookAntiSit(player.Character)
player.CharacterAdded:Connect(hookAntiSit)

getgenv().SetAntiSitEnabled = function(v)
    Settings.AntiSitEnabled = v == true
end

-- ============ ANTI-TASE ============
-- Method by IsaTheNoob
local antiTaseEnabled = false
local antiTaseConnection = nil

local function startAntiTase()
    if antiTaseConnection then
        antiTaseConnection:Disconnect()
        antiTaseConnection = nil
    end

    antiTaseConnection = task.spawn(function()
        local remote = nil
        pcall(function()
            remote = ReplicatedStorage:WaitForChild("GunRemotes", 5):WaitForChild("PlayerTased", 5)
        end)

        while antiTaseEnabled do
            if remote then
                local ok, connections = pcall(getconnections, remote.OnClientEvent)
                if ok then
                    for _, conn in connections do
                        conn:Disable()
                    end
                end
            end
            task.wait(0.5)
        end
    end)
end

local function stopAntiTase()
    antiTaseEnabled = false
    if antiTaseConnection then
        antiTaseConnection:Disconnect()
        antiTaseConnection = nil
    end

    pcall(function()
        local remote = ReplicatedStorage:WaitForChild("GunRemotes", 5):WaitForChild("PlayerTased", 5)
        local ok, connections = pcall(getconnections, remote.OnClientEvent)
        if ok then
            for _, conn in connections do
                conn:Enable()
            end
        end
    end)
end

function setAntiTaseEnabled(enabled)
    antiTaseEnabled = enabled
    if enabled then
        startAntiTase()
    else
        stopAntiTase()
    end
end

-- ============ GUN SWITCHER ============
local gunSwitchConnection = nil
local GunSwitchWeaponNames = {"M9", "Revolver", "MP5", "AK-47", "M4A1", "FAL", "Remington 870", "M700"}

local cycleAllWeaponList = {}
local cycleAllConnections = {}

local function refreshCycleAllList()
    local newList = {}
    local backpack = player:FindFirstChild("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") and table.find(GunSwitchWeaponNames, tool.Name) then
                table.insert(newList, tool.Name)
            end
        end
    end

    local char = player.Character
    local equipped = char and char:FindFirstChildOfClass("Tool")
    if equipped and table.find(GunSwitchWeaponNames, equipped.Name) and not table.find(newList, equipped.Name) then
        table.insert(newList, equipped.Name)
    end

    cycleAllWeaponList = newList
end

local function disconnectCycleAllConnections()
    for _, conn in ipairs(cycleAllConnections) do
        conn:Disconnect()
    end
    cycleAllConnections = {}
end

local function hookCycleAllContainers(char)
    disconnectCycleAllConnections()

    local backpack = player:FindFirstChild("Backpack")
    if backpack then
        table.insert(cycleAllConnections, backpack.ChildAdded:Connect(function(child)
            if child:IsA("Tool") then refreshCycleAllList() end
        end))
        table.insert(cycleAllConnections, backpack.ChildRemoved:Connect(function(child)
            if child:IsA("Tool") then refreshCycleAllList() end
        end))
    end

    if char then
        table.insert(cycleAllConnections, char.ChildAdded:Connect(function(child)
            if child:IsA("Tool") then refreshCycleAllList() end
        end))
        table.insert(cycleAllConnections, char.ChildRemoved:Connect(function(child)
            if child:IsA("Tool") then refreshCycleAllList() end
        end))
    end

    refreshCycleAllList()
end

hookCycleAllContainers(player.Character)

player.CharacterAdded:Connect(function(char)
    task.wait(0.1)
    hookCycleAllContainers(char)
end)

local function startGunSwitch()
    if gunSwitchConnection then
        pcall(task.cancel, gunSwitchConnection)
        gunSwitchConnection = nil
    end

    gunSwitchConnection = task.spawn(function()
        while Settings.GunSwitchEnabled do
            local char = player.Character
            if not char or not char:FindFirstChild("Humanoid") or char.Humanoid.Health <= 0 then
                task.wait()
                continue
            end

            local humanoid = char.Humanoid

            local weaponList = Settings.GunSwitchCycleAll and cycleAllWeaponList or Settings.GunSwitchList

            if not weaponList or #weaponList == 0 then
                task.wait()
                continue
            end

            for _, weaponName in ipairs(weaponList) do
                if not Settings.GunSwitchEnabled then break end
                local weapon = player.Backpack:FindFirstChild(weaponName)
                if weapon then
                    pcall(function()
                        humanoid:EquipTool(weapon)
                    end)
                end
                task.wait(Settings.GunSwitchDelay)
            end
        end
    end)
end

getgenv().ToggleGunSwitch = function(enabled)
    Settings.GunSwitchEnabled = enabled == true

    if Settings.GunSwitchEnabled then
        startGunSwitch()
    else
        if gunSwitchConnection then
            pcall(task.cancel, gunSwitchConnection)
            gunSwitchConnection = nil
        end
        local char = player.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:UnequipTools()
        end
    end
end

player.CharacterAdded:Connect(function()
    if Settings.GunSwitchEnabled then
        task.wait(0.1)
        startGunSwitch()
    end
end)

-- ============ HITBOX EXPANDER ============
local hitboxModified = {}

local function resetHitbox(hrp)
    if not hrp or not hrp.Parent then return end
    hrp.Size = Vector3.new(2, 2, 1)
    hrp.Transparency = 1
    hrp.CanCollide = false
    hrp.Material = Enum.Material.Plastic
    hrp.Shape = Enum.PartType.Block
end

local function applyHitbox(plr)
    if plr == player then return end
    local char = plr.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local isSeated = humanoid and (humanoid.Sit or humanoid.SeatPart ~= nil)

    if isSeated then
        if hitboxModified[hrp] then
            resetHitbox(hrp)
            hitboxModified[hrp] = nil
        end
        return
    end

    if Settings.HitboxTeamCheck and player.Team and plr.Team == player.Team then
        if hitboxModified[hrp] then
            resetHitbox(hrp)
            hitboxModified[hrp] = nil
        end
        return
    end

    local size = Settings.HitboxSize or 1
    hrp.Size = Vector3.new(size, size, size)
    hrp.Transparency = Settings.HitboxTransparency or 0.5
    hrp.CanCollide = false
    hrp.Material = Enum.Material.ForceField
    hrp.Shape = (Settings.HitboxShape == "Ball") and Enum.PartType.Ball or Enum.PartType.Block

    hitboxModified[hrp] = true
end

RunService.Heartbeat:Connect(function()
    if not Settings.HitboxExpanderEnabled then
        for hrp in pairs(hitboxModified) do
            resetHitbox(hrp)
        end
        table.clear(hitboxModified)
        return
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and plr.Character then
            applyHitbox(plr)
        end
    end
end)

Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then
        local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            hitboxModified[hrp] = nil
        end
    end
end)

local gettingWeapon = false
local OriginalGetWeaponsPosition = nil

local function getWeapon(ToolName)
    if gettingWeapon then return end
    gettingWeapon = true

    local Char = player.Character
    local Root = Char and Char:FindFirstChild("HumanoidRootPart")

    if not (Char and Root) then
        gettingWeapon = false
        return
    end

    -- wait out forcefield briefly
    local ffWait = 0
    while Char:FindFirstChildOfClass("ForceField") and ffWait < 3 do
        task.wait(0.2)
        ffWait = ffWait + 0.2
        Char = player.Character
        if not Char then gettingWeapon = false return end
    end
    Root = Char:FindFirstChild("HumanoidRootPart")
    if not Root then gettingWeapon = false return end

    if player.Backpack:FindFirstChild(ToolName) or Char:FindFirstChild(ToolName) then
        gettingWeapon = false
        return
    end

    -- find giver model / touch part
    local GiverModel, GiverPart
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("Model") and v:GetAttribute("ToolName") == ToolName then
            GiverModel = v
            GiverPart = v.PrimaryPart or v:FindFirstChildWhichIsA("BasePart")
            break
        end
        if v.Name == "TouchGiver" and v:GetAttribute("ToolName") == ToolName then
            GiverModel = v
            GiverPart = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart")
            break
        end
    end

    if not GiverPart then
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = "Get Weapons",
                Text = "Could not find giver for " .. ToolName,
                Duration = 3,
            })
        end)
        gettingWeapon = false
        return
    end

    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Get Weapons",
            Text = "Trying to get " .. ToolName .. "...",
            Duration = 2,
        })
    end)

    local originalCFrame = GiverPart.CFrame
    local savePos = Root.CFrame

    -- Method 1: remote if available
    local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    local giverRemote = remotes and remotes:FindFirstChild("GiverPressed")
    if giverRemote and GiverModel then
        pcall(function() giverRemote:FireServer(GiverModel) end)
        task.wait(0.35)
    end

    local function HasWeapon()
        local c = player.Character
        return player.Backpack:FindFirstChild(ToolName) ~= nil or (c and c:FindFirstChild(ToolName) ~= nil)
    end

    if not HasWeapon() then
        -- Method 2: teleport + touchinterest
        pcall(function()
            GiverPart.CanTouch = true
            local under = originalCFrame - Vector3.new(0, 15.5, 0)
            GiverPart.CFrame = under
            Root.Anchored = true
            Char:PivotTo(under + Vector3.new(0, 5, 0))
            task.wait(0.15)
            for i = 1, 4 do
                pcall(firetouchinterest, GiverPart, Root, 0)
                task.wait(0.08)
                pcall(firetouchinterest, GiverPart, Root, 1)
                task.wait(0.08)
            end
            if GiverPart and GiverPart.Parent then
                GiverPart.CFrame = originalCFrame
            end
            Root.Anchored = false
            Char:PivotTo(savePos)
        end)
    end

    -- wait for weapon
    local obtained = false
    for _ = 1, 40 do
        if HasWeapon() then obtained = true break end
        task.wait(0.1)
    end

    pcall(function()
        if Root then Root.Anchored = false end
        if GiverPart and GiverPart.Parent then GiverPart.CFrame = originalCFrame end
        if Char and savePos then Char:PivotTo(savePos) end
    end)

    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Get Weapons",
            Text = obtained and ("Got " .. ToolName .. "!") or ("Failed: " .. ToolName),
            Duration = 3,
        })
    end)

    gettingWeapon = false
    task.wait(0.2)
end

getgenv().GetWeapons = function()
    task.spawn(function()
        local Char = player.Character
        local Root = Char and Char:FindFirstChild("HumanoidRootPart")
        if Root then
            OriginalGetWeaponsPosition = Root.CFrame
        end

        for _, ToolName in ipairs(Settings.GetWeaponsList) do
            getWeapon(ToolName)
        end

        Char = player.Character
        if Char and OriginalGetWeaponsPosition then
            Char:PivotTo(OriginalGetWeaponsPosition)
        end
    end)
end

player.CharacterAdded:Connect(function(Character)
    if not Settings.AutoGetWeapons then return end

    task.spawn(function()
        Character:WaitForChild("HumanoidRootPart", 5)

        local StartTime = tick()
        while Character:FindFirstChild("ForceField") and tick() - StartTime < 10 do
            task.wait(0.25)
        end

        task.wait(0.5)

        if player.Character == Character then
            getgenv().GetWeapons()
        end
    end)
end)

-- ============ INFINITE STAMINA ============
RunService.Heartbeat:Connect(function()
    local char = player.Character
    if not char then return end
    local antiJump = char:FindFirstChild("AntiJump")
    if antiJump then
        antiJump.Disabled = Settings.InfiniteStamina
    end
end)

-- ============ VEHICLE MOD ============
local carContainer = workspace:WaitForChild("CarContainer")
local listcars = {}
local carNameLookup = {}

local function refreshCarList()
    listcars = {}
    carNameLookup = {}
    for _, car in ipairs(carContainer:GetChildren()) do
        local seat = car:FindFirstChild("VehicleSeat", true)
        if seat and car:FindFirstChild("Wheels") and not seat.Occupant then
            table.insert(listcars, car.Name)
            carNameLookup[car.Name] = car
        end
    end
end

local currentCar = nil
local seatConnection = nil

local function getCarFromSeat(seat)
    local model = seat
    local iterations = 0
    while model and model.Parent and model.Parent ~= carContainer do
        model = model.Parent
        iterations += 1
        if iterations > 20 then
            return nil
        end
    end
    if model and model.Parent == carContainer then
        return model
    end
    return nil
end

local function updateCurrentCar(_, seatPart)
    if seatPart and seatPart:IsA("VehicleSeat") then
        currentCar = getCarFromSeat(seatPart)
    else
        currentCar = nil
    end
end

local function hookCharacterSeat(char)
    task.spawn(function()
        local humanoid = char:WaitForChild("Humanoid", 5)
        if not humanoid or not char.Parent then return end

        if seatConnection then
            seatConnection:Disconnect()
            seatConnection = nil
        end

        currentCar = nil
        seatConnection = humanoid.Seated:Connect(updateCurrentCar)
    end)
end

if player.Character then
    hookCharacterSeat(player.Character)
end
player.CharacterAdded:Connect(hookCharacterSeat)

local function findLocalCar()
    return currentCar
end

local function flipCarVertical()
    local car = findLocalCar()
    if not car then return end
    local main = car:FindFirstChild("Body") and car.Body:FindFirstChild("Main")
    if not main then return end
    car.PrimaryPart = main
    local curCF = main.CFrame
    local x, y, z = curCF:ToEulerAnglesYXZ()
    local flipped = CFrame.new(curCF.Position) * CFrame.Angles(x + math.pi, y, z)
    car:PivotTo(flipped)
end

local function teleportCarToMe(carName)
    local car = carNameLookup[carName]
    if not car or not car:IsA("Model") then return false end

    local character = player.Character
    local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return false end

    local body = car:FindFirstChild("Body")
    local main = body and body:FindFirstChild("Main")
    if not main then return false end

    local vehicleSeat = car:FindFirstChild("VehicleSeat", true)
    if not vehicleSeat then return false end

    local targetPos = humanoidRootPart.Position + Vector3.new(0, 3, 0)
    local curCF = main.CFrame
    local x, y, z = curCF:ToEulerAnglesYXZ()
    local targetCFrame = CFrame.new(targetPos) * CFrame.Angles(x, y, z)

    local partData = {}
    for _, v in ipairs(car:GetDescendants()) do
        if v:IsA("BasePart") then
            table.insert(partData, { part = v, wasAnchored = v.Anchored, wasCanCollide = v.CanCollide })
            v.Anchored = true
            v.CanCollide = false
        end
    end

    car.PrimaryPart = main

    local characterParts = {}
    for _, v in ipairs(character:GetDescendants()) do
        if v:IsA("BasePart") then
            table.insert(characterParts, { part = v, wasCanCollide = v.CanCollide })
            v.CanCollide = false
        end
    end

    local success = false
    for attempt = 1, 20 do
        pcall(function() car:PivotTo(targetCFrame) end)
        task.wait()
        local distance = (main.Position - targetPos).Magnitude
        if distance < 5 then
            success = true
            break
        end
        if attempt % 5 == 0 then
            targetCFrame = CFrame.new(targetPos + Vector3.new(math.random(-2, 2), 0, math.random(-2, 2))) * CFrame.Angles(x, y, z)
        end
    end

    task.spawn(function()
        for attempt = 1, 20 do
            if not character or not character:FindFirstChild("HumanoidRootPart") then break end
            pcall(function() character:PivotTo(vehicleSeat.CFrame + Vector3.new(0, 1, 0)) end)
            task.wait()
            local hrp = character:FindFirstChild("HumanoidRootPart")
            if hrp and (hrp.Position - vehicleSeat.Position).Magnitude < 3 then
                break
            end
        end
    end)

    task.wait(0.2)

    local restoreConnection
    restoreConnection = RunService.RenderStepped:Connect(function()
        restoreConnection:Disconnect()
        for _, data in ipairs(characterParts) do
            if data.part and data.part.Parent then
                data.part.CanCollide = data.wasCanCollide
            end
        end
        for _, data in ipairs(partData) do
            if data.part and data.part.Parent then
                data.part.Anchored = data.wasAnchored
                data.part.CanCollide = data.wasCanCollide
            end
        end
    end)

    return success
end

getgenv().FlipVehicle = function()
    flipCarVertical()
end

getgenv().RefreshCarList = function()
    refreshCarList()
    return listcars
end

getgenv().BringCar = function(carName)
    if not carName or carName == "" then return end
    refreshCarList()
    local car = carNameLookup[carName]
    if not car then
        -- fuzzy match
        for name, model in pairs(carNameLookup) do
            if tostring(name) == tostring(carName) or tostring(name):find(tostring(carName), 1, true) then
                car = model
                carName = name
                break
            end
        end
    end
    if not car then
        for _, child in ipairs(carContainer:GetChildren()) do
            if child.Name == carName or child.Name:find(tostring(carName), 1, true) then
                car = child
                break
            end
        end
    end
    if not car then
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = "Bring Car",
                Text = "Car not found: " .. tostring(carName),
                Duration = 3,
            })
        end)
        return
    end
    carNameLookup[carName] = car
    local ok = teleportCarToMe(carName)
    if not ok then
        -- hard fallback: move primary / seat to player
        local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local seat = car:FindFirstChild("VehicleSeat", true)
        local main = car:FindFirstChild("Body") and car.Body:FindFirstChild("Main")
        main = main or car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart", true)
        if hrp and main then
            pcall(function()
                car.PrimaryPart = main
                car:PivotTo(hrp.CFrame * CFrame.new(0, 0, -8))
            end)
        end
        if hrp and seat then
            pcall(function()
                player.Character:PivotTo(seat.CFrame + Vector3.new(0, 2, 0))
            end)
        end
    end
end

getgenv().TeleportToCar = function(carName)
    local car = carNameLookup[carName]
    if car then
        local vehicleseat = car:FindFirstChild("VehicleSeat", true)
        if vehicleseat and player.Character then
            player.Character:MoveTo(vehicleseat.Position)
        end
    end
end

-- ============ VEHICLE FLY ============
task.spawn(function()
    local MOVE_STEP = 1
    local TOL = 0.1
    local baseY, targetY, lastSlider = nil, nil, nil
    while true do
        task.wait()
        if not Settings.VehicleFlyEnabled then
            baseY, targetY, lastSlider = nil, nil, nil
            if workspace:FindFirstChild("CarPart") then
                workspace.CarPart:Destroy()
            end
            continue
        end

        local car = findLocalCar()
        if not car then
            if workspace:FindFirstChild("CarPart") then
                workspace.CarPart:Destroy()
            end
            baseY, targetY, lastSlider = nil, nil, nil
            continue
        end

        local main = car:FindFirstChild("Body") and car.Body:FindFirstChild("Main")
        if not main then continue end
        car.PrimaryPart = main
        local curCF = main.CFrame
        local curPos = curCF.Position
        local sliderVal = Settings.VehicleFlyHeight or 0

        if not workspace:FindFirstChild("CarPart") then
            local p = Instance.new("Part")
            p.Size = Vector3.new(100, 1, 100)
            p.Name = "CarPart"
            p.Anchored = true
            p.CanCollide = true
            p.Material = Enum.Material.SmoothPlastic
            p.Color = Color3.fromRGB(100, 100, 100)
            p.Transparency = 1
            p.Parent = workspace
        end

        if not baseY then
            baseY = curPos.Y
            targetY = baseY + sliderVal
            lastSlider = sliderVal
        elseif sliderVal ~= lastSlider then
            targetY = baseY + sliderVal
            lastSlider = sliderVal
        end

        if curPos.Y < targetY - TOL then
            local x, y, z = curCF:ToEulerAnglesYXZ()
            local newY = math.min(curPos.Y + MOVE_STEP, targetY)
            car:PivotTo(CFrame.new(Vector3.new(curPos.X, newY, curPos.Z)) * CFrame.Angles(x, y, z))
        elseif curPos.Y > targetY + TOL then
            local x, y, z = curCF:ToEulerAnglesYXZ()
            local newY = math.max(curPos.Y - MOVE_STEP, targetY)
            car:PivotTo(CFrame.new(Vector3.new(curPos.X, newY, curPos.Z)) * CFrame.Angles(x, y, z))
        end
    end
end)

RunService.Heartbeat:Connect(function()
    pcall(function()
        local carPart = workspace:FindFirstChild("CarPart")
        if not carPart then return end
        local car = findLocalCar()
        if not car or not car:FindFirstChild("Wheels") then return end
        local wheel = car.Wheels:FindFirstChildWhichIsA("BasePart")
        if not wheel then return end
        carPart.Position = Vector3.new(wheel.Position.X, wheel.Position.Y - 1.3, wheel.Position.Z)
    end)
end)

-- ============ VEHICLE SPEED ============
local VehicleTorqueDefault = 5
local VehicleTurnSpeedDefault = 5

RunService.RenderStepped:Connect(function()
    local car = findLocalCar()
    if car then
        local rwd = car:FindFirstChild("RWD")
        local lw = car:FindFirstChild("LW") and car.LW:FindFirstChild("VS")
        local rw = car:FindFirstChild("RW") and car.RW:FindFirstChild("VS")
        local vehicleseat = car:FindFirstChild("Body") and car.Body:FindFirstChild("VehicleSeat")
        if rwd and lw and rw and vehicleseat then
            if Settings.VehicleMaxSpeedEnabled then
                local maxSpeed = Settings.VehicleMaxSpeed or 110
                rwd.MaxSpeed = maxSpeed
                lw.MaxSpeed = maxSpeed
                rw.MaxSpeed = maxSpeed
                vehicleseat.MaxSpeed = maxSpeed

                rwd.Torque = VehicleTorqueDefault
                lw.Torque = VehicleTorqueDefault
                rw.Torque = VehicleTorqueDefault
                vehicleseat.Torque = VehicleTorqueDefault

                rwd.TurnSpeed = VehicleTurnSpeedDefault
                lw.TurnSpeed = VehicleTurnSpeedDefault
                rw.TurnSpeed = VehicleTurnSpeedDefault
                vehicleseat.TurnSpeed = VehicleTurnSpeedDefault
            else
                rwd.TurnSpeed = 1
                lw.TurnSpeed = 1
                rw.TurnSpeed = 1
                vehicleseat.TurnSpeed = 1
            end
        end
    end
end)

-- ============ AUTOSHOOT ============
local ReplicatedStorage = game:GetService("ReplicatedStorage")
pcall(function()
    local gunRemotes = ReplicatedStorage:WaitForChild("GunRemotes", 5)
    if gunRemotes then
        shootRemote = gunRemotes:WaitForChild("ShootEvent", 5)
    end
end)

local AutoShootGunTracers = nil
pcall(function()
    local sharedModules = ReplicatedStorage:WaitForChild("SharedModules", 5)
    local tracersModule = sharedModules and sharedModules:WaitForChild("GunTracers", 5)
    if tracersModule then
        AutoShootGunTracers = require(tracersModule)
    end
end)

local function getEquippedWeapon()
    local char = player.Character
    if not char then return nil end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

local autoShootParams = RaycastParams.new()
autoShootParams.FilterType = Enum.RaycastFilterType.Exclude
autoShootParams.CollisionGroup = "ClientBullet"

local lastAutoShotByWeapon = {}
local AutoShootRaycastInProgress = false

local function updateAmmoLabel(weapon, currentAmmo)
    local ok, gunFrame = pcall(function()
        return player.PlayerGui:WaitForChild("Home", 3)
            :WaitForChild("hud", 3)
            :WaitForChild("BottomRightFrame", 3)
            :WaitForChild("GunFrame", 3)
    end)
    if not ok or not gunFrame then return end

    local bulletsLabel = gunFrame:FindFirstChild("BulletsLabel")
    if not bulletsLabel then return end

    local behavior = weapon:GetAttribute("Behavior")
    if behavior == "Sniper" then
        local stored = weapon:GetAttribute("StoredAmmo") or 0
        bulletsLabel.Text = currentAmmo .. " | " .. stored
    else
        local maxAmmo = weapon:GetAttribute("MaxAmmo") or currentAmmo
        bulletsLabel.Text = currentAmmo .. "/" .. maxAmmo
    end
end

local function castPelletRay(weapon, origin, aimPoint, spreadRadius)
    local roll = math.random()
    local behavior = weapon:GetAttribute("Behavior")
    if behavior == "Sniper" or behavior == "Shotgun" then
        roll = math.sqrt(roll)
    end

    local range = weapon:GetAttribute("Range") or 1000
    local lookCFrame = CFrame.new(origin, aimPoint)
    local rollAngle = 360 - 720 * math.random()
    local direction = (lookCFrame * CFrame.Angles(0, 0, math.rad(rollAngle)) * CFrame.Angles(0, roll * spreadRadius, 0)).LookVector * range

    AutoShootRaycastInProgress = true
    local result
    if Settings.WallbangEnabled then
        result = Settings.Wallbang.cast(origin, direction, autoShootParams, "ClientBullet")
    end
    if not result then
        result = workspace:Raycast(origin, direction, autoShootParams)
    end
    AutoShootRaycastInProgress = false

    local hitInstance = result and result.Instance or nil
    local hitPosition = result and result.Position or (origin + direction)
    return hitInstance, hitPosition
end

local function performAutoShot(weapon)
    if not weapon or not shootRemote then return end
    if not currentTarget or not currentTarget.Parent then return end

    local behavior = weapon:GetAttribute("Behavior")
    local reloadSession = weapon:GetAttribute("Local_ReloadSession") or 0
    local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0

    if reloadSession ~= 0 then return end
    if currentAmmo <= 0 then return end

    local char = player.Character
    local head = char and char:FindFirstChild("Head")
    if not head then return end

    local origin = head.Position
    local carsFolder = Settings.VehicleWallbangEnabled and workspace:FindFirstChild("CarContainer")
    autoShootParams.FilterDescendantsInstances = carsFolder and { char, carsFolder } or { char }

    local aimPoint = currentTarget.Position
    local redirected = getRedirectedDirection(origin, aimPoint - origin)
    if redirected then
        aimPoint = origin + redirected
    end

    local projectileCount = weapon:GetAttribute("ProjectileCount") or 1
    local spreadRadius = weapon:GetAttribute("SpreadRadius") or 0

    local muzzle = weapon:FindFirstChild("Muzzle")
    local muzzlePos = muzzle and muzzle.Position or origin

    local bulletData = {}

    for i = 1, projectileCount do
        local hitInstance, hitPosition = castPelletRay(weapon, origin, aimPoint, spreadRadius)
        table.insert(bulletData, { origin, hitPosition, hitInstance })

        if AutoShootGunTracers then
            pcall(function()
                if behavior == "Sniper" then
                    AutoShootGunTracers.createSniper(muzzlePos, hitPosition)
                elseif behavior == "Taser" then
                    AutoShootGunTracers.createTaser(muzzlePos, hitPosition)
                else
                    AutoShootGunTracers.createBullet(muzzlePos, hitPosition)
                end
            end)
        end
    end

    shootRemote:FireServer(bulletData)

    local newAmmo = currentAmmo - 1
    weapon:SetAttribute("Local_CurrentAmmo", newAmmo)
    updateAmmoLabel(weapon, newAmmo)

    pcall(function()
        local handle = weapon:FindFirstChild("Handle")
        if handle then
            local shootSound = handle:FindFirstChild("ShootSound")
            if shootSound then
                local cloned = shootSound:Clone()
                cloned.Parent = handle
                cloned:Play()
                game:GetService("Debris"):AddItem(cloned, 5)
            end

            local flare = handle:FindFirstChild("Flare")
            if flare then
                flare.Enabled = true
                task.delay(0.05, function()
                    if flare then
                        flare.Enabled = false
                    end
                end)
            end
        end
    end)
end

RunService.Heartbeat:Connect(function()
    if not shootRemote then return end
    if not Settings.Enabled or not Settings.Autoshoot then return end
    if not currentTarget or not currentTarget.Parent then return end

    local char = player.Character
    local myHumanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not myHumanoid or myHumanoid.Health <= 0 then return end

    local weapon = getEquippedWeapon()
    if not weapon then return end

    local fireRate = weapon:GetAttribute("FireRate") or 0.1
    local weaponAutoFireAttr = weapon:GetAttribute("AutoFire")
    if not weaponAutoFireAttr then
        fireRate = fireRate * 1.5
    end

    if weapon.Name == "Remington 870" then
        fireRate = 0.45  
    end

    local lastShotTime = lastAutoShotByWeapon[weapon.Name] or 0
    if (tick() - lastShotTime) < fireRate then return end
    lastAutoShotByWeapon[weapon.Name] = tick()

    performAutoShot(weapon)
end)

-- ============ KEYBINDS ============
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if Settings.FastSwitchKeyCode and input.KeyCode == Settings.FastSwitchKeyCode then
        return
    end
    if Settings.VehicleFlyKeyCode and input.KeyCode == Settings.VehicleFlyKeyCode then
        Settings.VehicleFlyEnabled = not Settings.VehicleFlyEnabled
        return
    end
    if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.LeftControl then
        Settings.Enabled = not Settings.Enabled
        if fovCircle then fovCircle.Visible = false end
        if not Settings.Enabled then
            currentTarget = nil
            smoothedTargetPosition = nil
        end
    end
end)

player.CharacterAdded:Connect(function()
    camera.CameraType = Enum.CameraType.Custom
    if Settings.ESPEnabled then
        task.wait(0.5)
        updateESP()
    end
end)

-- ============ SKYBOXES ============
local skyboxes = {
    ["Gray Skybox"] = { SkyboxBk = "rbxassetid://154987705", SkyboxDn = "rbxassetid://154987705", SkyboxFt = "rbxassetid://154987705", SkyboxLf = "rbxassetid://154987705", SkyboxRt = "rbxassetid://154987705", SkyboxUp = "rbxassetid://154987705" },
    ["2knw & Donk666 Skybox"] = { SkyboxBk = "rbxassetid://121222457209872", SkyboxDn = "rbxassetid://121222457209872", SkyboxFt = "rbxassetid://121222457209872", SkyboxLf = "rbxassetid://121222457209872", SkyboxRt = "rbxassetid://121222457209872", SkyboxUp = "rbxassetid://121222457209872" },
    ["Snow Skybox"] = { SkyboxBk = "rbxassetid://155657655", SkyboxDn = "rbxassetid://155674246", SkyboxFt = "rbxassetid://155657609", SkyboxLf = "rbxassetid://155657671", SkyboxRt = "rbxassetid://155657619", SkyboxUp = "rbxassetid://155674931" },
    ["Cartoon Skybox"] = { SkyboxBk = "rbxassetid://15114954171", SkyboxDn = "rbxassetid://15114958869", SkyboxFt = "rbxassetid://15114963740", SkyboxLf = "rbxassetid://15114957947", SkyboxRt = "rbxassetid://15114955238", SkyboxUp = "rbxassetid://15114948718" },
    ["Lince Skybox"] = { SkyboxBk = "rbxassetid://102112718813044", SkyboxDn = "rbxassetid://102112718813044", SkyboxFt = "rbxassetid://102112718813044", SkyboxLf = "rbxassetid://102112718813044", SkyboxRt = "rbxassetid://102112718813044", SkyboxUp = "rbxassetid://102112718813044" },
    ["Red Skybox"] = { SkyboxBk = "rbxassetid://401664839", SkyboxDn = "rbxassetid://401664862", SkyboxFt = "rbxassetid://401664960", SkyboxLf = "rbxassetid://401664881", SkyboxRt = "rbxassetid://401664901", SkyboxUp = "rbxassetid://401664936" },
    ["Slam Skybox"] = { SkyboxBk = "rbxassetid://111576755001670", SkyboxDn = "rbxassetid://111576755001670", SkyboxFt = "rbxassetid://111576755001670", SkyboxLf = "rbxassetid://111576755001670", SkyboxRt = "rbxassetid://111576755001670", SkyboxUp = "rbxassetid://111576755001670" },
    ["Green Eyeball Skybox"] = { SkyboxBk = "rbxassetid://113857258921684", SkyboxDn = "rbxassetid://131099902234134", SkyboxFt = "rbxassetid://98342317659302", SkyboxLf = "rbxassetid://130914716725043", SkyboxRt = "rbxassetid://93970360759256", SkyboxUp = "rbxassetid://135000456639127" },
    ["Morioh Skybox"] = { SkyboxBk = "rbxassetid://414118015", SkyboxDn = "rbxassetid://414117901", SkyboxFt = "rbxassetid://414117817", SkyboxLf = "rbxassetid://414118150", SkyboxRt = "rbxassetid://414118255", SkyboxUp = "rbxassetid://414118438" },
    ["Rainy Skybox"] = { SkyboxBk = "rbxassetid://4498828382", SkyboxDn = "rbxassetid://4498828812", SkyboxFt = "rbxassetid://4498829917", SkyboxLf = "rbxassetid://4498830911", SkyboxRt = "rbxassetid://4498830417", SkyboxUp = "rbxassetid://4498831746" },
    ["Rusk1ddski Skybox"] = { SkyboxBk = "rbxassetid://139878758241374", SkyboxDn = "rbxassetid://139878758241374", SkyboxFt = "rbxassetid://139878758241374", SkyboxLf = "rbxassetid://139878758241374", SkyboxRt = "rbxassetid://139878758241374", SkyboxUp = "rbxassetid://139878758241374" }
}

function setSkybox(name)
    if currentSkybox then
        pcall(function()
            if Lighting:FindFirstChild(currentSkybox) then
                Lighting[currentSkybox]:Destroy()
            end
        end)
        currentSkybox = nil
    end
    if name == "None" then return end
    local data = skyboxes[name]
    if not data then return end
    local sky = Instance.new("Sky", Lighting)
    sky.Name = name
    for prop, value in pairs(data) do sky[prop] = value end
    currentSkybox = name
end

-- ============ CUSTOM BULLET COLOR ============
local CustomBulletColorEnabled = false
local CustomBulletColor = Color3.fromRGB(255, 255, 0)

function setCustomBulletColorEnabled(enabled)
    CustomBulletColorEnabled = enabled
end

function setBulletColorRGB(color)
    CustomBulletColor = color
end

local ReplicatedStorage_Tracers = game:GetService("ReplicatedStorage")
local BulletDebris = game:GetService("Debris")
local BulletTweenService = game:GetService("TweenService")
local TaserFadeTween = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local SniperFadeTween = TweenInfo.new(2.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

pcall(function()
    local sharedModules = ReplicatedStorage_Tracers:WaitForChild("SharedModules", 5)
    if not sharedModules then return end

    local GunTracersModule = sharedModules:WaitForChild("GunTracers", 5)
    if not GunTracersModule then return end

    local GunTracers = require(GunTracersModule)

    function GunTracers.createTaser(p8, p9)
        local dist = (p8 - p9).magnitude
        local mid = (p8 + p9) / 2
        local part = Instance.new("Part")
        part.Name = "RayPart"
        part.Material = Enum.Material.Neon
        part.Anchored = true
        part.Transparency = 0.5
        part.formFactor = Enum.FormFactor.Custom
        part.Size = Vector3.new(0.2, 0.2, dist)
        part.CFrame = CFrame.new(mid, p9)
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false

        if CustomBulletColorEnabled then
            part.Color = CustomBulletColor
        else
            part.BrickColor = BrickColor.new("Cyan")
        end

        BulletDebris:AddItem(part, 2)

        local light = Instance.new("SurfaceLight", part)
        light.Color = CustomBulletColorEnabled and CustomBulletColor or Color3.fromRGB(0, 234, 255)
        light.Range = 7
        light.Face = "Bottom"
        light.Brightness = 5
        light.Angle = 180

        BulletTweenService:Create(part, TaserFadeTween, { Transparency = 1 }):Play()
        BulletTweenService:Create(light, TaserFadeTween, { Brightness = 0 }):Play()

        part.Parent = workspace.CurrentCamera
    end

    function GunTracers.createSniper(p16, p17)
        local dist = (p16 - p17).magnitude
        local mid = (p16 + p17) / 2
        local part = Instance.new("Part")
        part.Name = "RayPart"
        part.Material = Enum.Material.Neon
        part.Anchored = true
        part.Transparency = 0.5
        part.formFactor = Enum.FormFactor.Custom
        part.Size = Vector3.new(0.17, 0.17, dist)
        part.CFrame = CFrame.new(mid, p17)
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false

        if CustomBulletColorEnabled then
            part.Color = CustomBulletColor
        else
            part.BrickColor = BrickColor.new("Medium stone grey")
        end

        BulletDebris:AddItem(part, 4)
        BulletTweenService:Create(part, SniperFadeTween, { Transparency = 1 }):Play()

        part.Parent = workspace.CurrentCamera
    end

    function GunTracers.createBullet(p21, p22)
        local dist = (p21 - p22).magnitude
        local mid = (p21 + p22) / 2
        local part = Instance.new("Part")
        part.Name = "RayPart"
        part.Material = Enum.Material.Neon
        part.Anchored = true
        part.Transparency = 0.5
        part.formFactor = Enum.FormFactor.Custom
        part.Size = Vector3.new(0.1, 0.1, dist)
        part.CFrame = CFrame.new(mid, p22)
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false

        if CustomBulletColorEnabled then
            part.Color = CustomBulletColor
        else
            part.BrickColor = BrickColor.Yellow()
        end

        BulletDebris:AddItem(part, 0.05)

        part.Parent = workspace.CurrentCamera
    end
end)

-- ============ WEAPON MOD (GUN MOD) ============
local ToolPropertiesFolder = nil
pcall(function()
    ToolPropertiesFolder = game:GetService("ReplicatedStorage"):WaitForChild("SharedModules", 5):WaitForChild("ToolProperties", 5)
end)

local gunModNames = {"AK-47", "Remington 870", "M9", "M700", "M4A1", "FAL", "MP5", "Revolver", "Taser"}
local REMINGTON_DEFAULT_FIRE_RATE = 0.45

local function applyGunMod(tool)
    if not tool or not tool:IsA("Tool") then return end
    if not table.find(gunModNames, tool.Name) then return end

    local anyMod = Settings.GunModEnabled or Settings.FastFirerateEnabled or Settings.AutoFire
    if not anyMod then return end

    local isRem = (tool.Name == "Remington 870")
    local excludeRem = Settings.ExcludeRemingtonFire == true

    if isRem and excludeRem then
        pcall(function()
            tool:SetAttribute("AutoFire", false)
            tool:SetAttribute("FireRate", REMINGTON_DEFAULT_FIRE_RATE)
            if ToolPropertiesFolder then
                local moduleScript = ToolPropertiesFolder:FindFirstChild("Remington 870")
                if moduleScript and moduleScript:IsA("ModuleScript") then
                    local props = require(moduleScript)
                    if type(props) == "table" then
                        props.FireRate = REMINGTON_DEFAULT_FIRE_RATE
                        props.AutoFire = false
                    end
                end
            end
        end)
        return
    end

    -- Auto Fire
    if Settings.GunModEnabled or Settings.AutoFire then
        pcall(function()
            tool:SetAttribute("AutoFire", Settings.AutoFire == true)
        end)
    end

    -- Fast firerate (also force through ToolProperties module so PL client keeps it)
    if Settings.FastFirerateEnabled or Settings.GunModEnabled then
        local rate = tonumber(Settings.FireRateValue) or 0.01
        if not Settings.FastFirerateEnabled then
            -- master gun mod on but fast rate off: leave stock rate, still allow AutoFire above
            rate = nil
        end
        if rate then
            pcall(function()
                tool:SetAttribute("FireRate", rate)
                tool:SetAttribute("Local_FireRate", rate)
            end)
            if ToolPropertiesFolder then
                pcall(function()
                    local moduleScript = ToolPropertiesFolder:FindFirstChild(tool.Name)
                    if moduleScript and moduleScript:IsA("ModuleScript") then
                        local props = require(moduleScript)
                        if type(props) == "table" then
                            props.FireRate = rate
                            props.AutoFire = Settings.AutoFire == true
                        end
                    end
                end)
            end
        end
    end
end

local function applyGunModToAllTools()
    local char = player.Character
    if char then
        for _, tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") then
                applyGunMod(tool)
            end
        end
    end
    local backpack = player:FindFirstChild("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") then
                applyGunMod(tool)
            end
        end
    end
end

local function hookGunModContainer(container)
    if not container then return end
    container.ChildAdded:Connect(function(child)
        task.defer(function()
            task.wait(0.05)
            applyGunMod(child)
        end)
    end)
end

hookGunModContainer(player:FindFirstChild("Backpack"))
if player.Character then
    hookGunModContainer(player.Character)
end

player.CharacterAdded:Connect(function(char)
    hookGunModContainer(char)
    task.wait(0.3)
    applyGunModToAllTools()
end)

getgenv().SetGunModEnabled = function(v)
    Settings.GunModEnabled = v == true
    applyGunModToAllTools()
end

getgenv().SetGunModAutoFire = function(v)
    Settings.AutoFire = v == true
    if v then Settings.GunModEnabled = true end
    applyGunModToAllTools()
end

getgenv().SetGunModFastFirerate = function(v)
    Settings.FastFirerateEnabled = v == true
    if v then Settings.GunModEnabled = true end
    applyGunModToAllTools()
end

getgenv().SetExcludeRemingtonFire = function(v)
    Settings.ExcludeRemingtonFire = v == true
    applyGunModToAllTools()
    -- Extra force on equipped Remington so stock rate sticks after toggling
    task.spawn(function()
        for _ = 1, 10 do
            local char = player.Character
            local tool = char and char:FindFirstChild("Remington 870")
            if tool then applyGunMod(tool) end
            local bp = player:FindFirstChild("Backpack")
            local t2 = bp and bp:FindFirstChild("Remington 870")
            if t2 then applyGunMod(t2) end
            task.wait(0.1)
        end
    end)
end

getgenv().SetGunModFireRate = function(v)
    Settings.FireRateValue = v
    if Settings.FastFirerateEnabled then
        applyGunModToAllTools()
    end
end

-- Re-apply gun mods often so they stick (all guns, not only Remington)
task.spawn(function()
    while true do
        task.wait(0.5)
        if Settings.GunModEnabled then
            pcall(applyGunModToAllTools)
        end
    end
end)

-- ============ AUTO RELOAD ============
local FuncReloadRemote = nil
pcall(function()
    local gunRemotes = ReplicatedStorage:WaitForChild("GunRemotes", 5)
    if gunRemotes then
        FuncReloadRemote = gunRemotes:WaitForChild("FuncReload", 5)
    end
end)

local autoReloadInProgress = {}

local function performAutoReload(weapon)
    if not weapon or not FuncReloadRemote then return end
    if autoReloadInProgress[weapon] then return end

    local currentReloadSession = weapon:GetAttribute("Local_ReloadSession") or 0
    if currentReloadSession ~= 0 then return end

    local behavior = weapon:GetAttribute("Behavior")
    local storedAmmo = weapon:GetAttribute("StoredAmmo")

    if behavior == "Sniper" and storedAmmo and storedAmmo <= 0 then
        return
    end

    autoReloadInProgress[weapon] = true

    local reloadTime = weapon:GetAttribute("ReloadTime") or 1
    local session = tick()
    weapon:SetAttribute("Local_ReloadSession", session)

    task.spawn(function()
        FuncReloadRemote:InvokeServer()
    end)

    task.delay(reloadTime, function()
        if weapon:GetAttribute("Local_ReloadSession") == session then
            if behavior == "Sniper" then
                local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0
                local maxAmmo = weapon:GetAttribute("MaxAmmo") or 1
                local stored = weapon:GetAttribute("StoredAmmo") or 0

                if currentAmmo < maxAmmo then
                    weapon:SetAttribute("Local_CurrentAmmo", 1)
                    updateAmmoLabel(weapon, 1)
                end
            else
                local maxAmmo = weapon:GetAttribute("MaxAmmo") or 0
                weapon:SetAttribute("Local_CurrentAmmo", maxAmmo)
                updateAmmoLabel(weapon, maxAmmo)
            end
            weapon:SetAttribute("Local_ReloadSession", 0)
        end
        autoReloadInProgress[weapon] = nil
    end)
end

RunService.Heartbeat:Connect(function()
    if not Settings.AutoReloadEnabled then return end

    local weapon = getEquippedWeapon()
    if not weapon then return end
    if not table.find(gunModNames, weapon.Name) then return end

    local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0
    local reloadSession = weapon:GetAttribute("Local_ReloadSession") or 0

    if currentAmmo > 0 or reloadSession ~= 0 then return end

    performAutoReload(weapon)
end)

-- Keep fire-rate / autofire stuck on (PL often overwrites attributes)
task.spawn(function()
    while true do
        task.wait(0.35)
        if Settings.GunModEnabled or Settings.FastFirerateEnabled or Settings.AutoFire then
            pcall(applyGunModToAllTools)
        end
    end
end)

getgenv().SetAutoReloadEnabled = function(v)
    Settings.AutoReloadEnabled = v == true
end

-- ============ WEAPON SKIN ============
local SkinSettings = {
    Enabled = false,
    Color = Color3.fromRGB(255, 255, 255),
    Transparency = 0,
    Material = Enum.Material.SmoothPlastic,
    TextureEnabled = false,
    TextureId = "",
}

local originalPartProps = {}
local skinToolNames = {"AK-47", "Remington 870", "M9", "M700", "M4A1", "FAL", "MP5", "Revolver"}
local excludedPartNames = {"Handle", "Muzzle"}

local materialMap = {
    ForceField = Enum.Material.ForceField,
    SmoothPlastic = Enum.Material.SmoothPlastic,
    DiamondPlate = Enum.Material.DiamondPlate,
    Metal = Enum.Material.Metal,
    Marble = Enum.Material.Marble,
    Neon = Enum.Material.Neon,
}

local TextureMap = {
    Matrix = "rbxassetid://108962544192848",
    ["Blue Void"] = "rbxassetid://127882926538331",
    ["Classic blue White"] = "rbxassetid://80810460581216",
    ["Green and Black"] = "rbxassetid://124882447520456",
    White = "rbxassetid://121082905685777",
    ["Blue sky's with White Guns"] = "rbxassetid://84745365197133",
    ["Water Skin"] = "rbxassetid://119639132290940",
    Aurora = "rbxassetid://124100490232201",
    ["Epic White"] = "rbxassetid://100880863815885",
    ["Pink White"] = "rbxassetid://95856803518597",
    ["Blue Stars"] = "rbxassetid://118405531972534",
}

local function storeOriginalProps(tool)
    for _, part in ipairs(tool:GetDescendants()) do
        if part:IsA("BasePart") and not table.find(excludedPartNames, part.Name) and not originalPartProps[part] then
            originalPartProps[part] = {
                Color = part.Color,
                Material = part.Material,
                Transparency = part.Transparency,
                TextureID = part:IsA("MeshPart") and part.TextureID or nil,
            }
        end
    end
end

local function applyWeaponSkin(tool)
    if not tool or not tool:IsA("Tool") then return end
    if not table.find(skinToolNames, tool.Name) then return end

    storeOriginalProps(tool)

    for _, part in ipairs(tool:GetDescendants()) do
        if part:IsA("BasePart") and not table.find(excludedPartNames, part.Name) then
            if SkinSettings.Enabled then
                part.Color = SkinSettings.Color
                part.Material = SkinSettings.Material
                part.Transparency = SkinSettings.Transparency
            else
                local orig = originalPartProps[part]
                if orig then
                    part.Color = orig.Color
                    part.Material = orig.Material
                    part.Transparency = orig.Transparency
                end
            end

            if part:IsA("MeshPart") then
                if SkinSettings.TextureEnabled and SkinSettings.TextureId ~= "" then
                    part.TextureID = SkinSettings.TextureId
                else
                    local orig = originalPartProps[part]
                    if orig and orig.TextureID then
                        part.TextureID = orig.TextureID
                    end
                end
            end
        end
    end
end

local function applyWeaponSkinToAllTools()
    local char = player.Character
    if char then
        for _, tool in ipairs(char:GetChildren()) do
            applyWeaponSkin(tool)
        end
    end

    local backpack = player:FindFirstChild("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            applyWeaponSkin(tool)
        end
    end
end

local function hookSkinContainer(container)
    if not container then return end
    container.ChildAdded:Connect(function(child)
        task.wait(0.05)
        applyWeaponSkin(child)
    end)
end

hookSkinContainer(player:FindFirstChild("Backpack"))
if player.Character then
    hookSkinContainer(player.Character)
end

player.CharacterAdded:Connect(function(char)
    hookSkinContainer(char)
    task.wait(0.3)
    applyWeaponSkinToAllTools()
end)

getgenv().SetWeaponColorEnabled = function(v)
    SkinSettings.Enabled = v == true
    applyWeaponSkinToAllTools()
end

getgenv().SetWeaponColorRGB = function(v)
    SkinSettings.Color = v
    if SkinSettings.Enabled then
        applyWeaponSkinToAllTools()
    end
end

getgenv().SetWeaponTransparency = function(v)
    SkinSettings.Transparency = v
    if SkinSettings.Enabled then
        applyWeaponSkinToAllTools()
    end
end

getgenv().SetWeaponMaterial = function(v)
    SkinSettings.Material = materialMap[v] or Enum.Material.SmoothPlastic
    if SkinSettings.Enabled then
        applyWeaponSkinToAllTools()
    end
end

getgenv().SetWeaponTextureEnabled = function(v)
    SkinSettings.TextureEnabled = v == true
    applyWeaponSkinToAllTools()
end

getgenv().SetWeaponTexture = function(v)
    SkinSettings.TextureId = TextureMap[v] or ""
    if SkinSettings.TextureEnabled then
        applyWeaponSkinToAllTools()
    end
end

-- ============ KILL EFFECT FRAME ============
local TweenService = game:GetService("TweenService")

local KillEffectGui = Instance.new("ScreenGui")
KillEffectGui.Name = "KillEffectGui"
KillEffectGui.ResetOnSpawn = false
KillEffectGui.IgnoreGuiInset = true
KillEffectGui.DisplayOrder = 999
KillEffectGui.Parent = player:WaitForChild("PlayerGui")

local KillEffectFrame = Instance.new("Frame")
KillEffectFrame.Name = "KillEffectFrame"
KillEffectFrame.AnchorPoint = Vector2.new(0.5, 0.5)
KillEffectFrame.Position = UDim2.fromScale(0.5, 0.5)
KillEffectFrame.Size = UDim2.fromScale(1, 1)
KillEffectFrame.BackgroundColor3 = Settings.KillEffectColor
KillEffectFrame.BackgroundTransparency = 1
KillEffectFrame.BorderSizePixel = 0
KillEffectFrame.ZIndex = 999
KillEffectFrame.Parent = KillEffectGui

local killEffectSizeConnection
local function autoSizeKillEffectFrame()
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    if viewport then
        KillEffectFrame.Size = UDim2.fromOffset(viewport.X, viewport.Y)
    end
end
autoSizeKillEffectFrame()

if workspace.CurrentCamera then
    killEffectSizeConnection = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(autoSizeKillEffectFrame)
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if killEffectSizeConnection then
        killEffectSizeConnection:Disconnect()
    end
    if workspace.CurrentCamera then
        killEffectSizeConnection = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(autoSizeKillEffectFrame)
        autoSizeKillEffectFrame()
    end
end)

local killEffectPlaying = false

function playKillEffect()
    if not Settings.KillEffectEnabled then return end
    if killEffectPlaying then return end
    killEffectPlaying = true

    KillEffectFrame.BackgroundColor3 = Settings.KillEffectColor
    KillEffectFrame.BackgroundTransparency = 1

    local fadeDuration = Settings.KillEffectFadeDuration or 0.25

    local fadeIn = TweenService:Create(
        KillEffectFrame,
        TweenInfo.new(fadeDuration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
        { BackgroundTransparency = 0.4 }
    )

    local fadeOut = TweenService:Create(
        KillEffectFrame,
        TweenInfo.new(fadeDuration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
        { BackgroundTransparency = 1 }
    )

    fadeIn:Play()
    fadeIn.Completed:Wait()
    fadeOut:Play()
    fadeOut.Completed:Wait()

    killEffectPlaying = false
end

getgenv().SetKillEffectEnabled = function(v)
    Settings.KillEffectEnabled = v == true
end

getgenv().SetKillEffectColor = function(v)
    Settings.KillEffectColor = v
end

getgenv().SetKillEffectFadeDuration = function(duration)
    Settings.KillEffectFadeDuration = duration
end

getgenv().SetKillLogsEnabled = function(v)
    Settings.KillLogsEnabled = v == true
end

getgenv().SetHitLogsEnabled = function(v)
    Settings.HitLogsEnabled = v == true
end

-- ============ KILL LOGS ============
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function parseKillFeedEntry(entryName)
    local killerDisplay, killerUser, victimDisplay, weapon =
        entryName:match("^(.-)%s*%(@(.-)%)%s*killed%s+(.-)%s+with%s+(.+)$")
    return killerDisplay, killerUser, victimDisplay, weapon
end

local function onKillFeedEntry(entry)
    if not entry:IsA("IntValue") then return end

    local killerDisplay, killerUser, victimDisplay, weapon = parseKillFeedEntry(entry.Name)
    if not killerDisplay then return end

    if Settings.KillLogsEnabled then
        Library:Notify({
            Title = "Kill Logs",
            Description = killerDisplay .. " killed " .. victimDisplay .. " with " .. weapon,
            Time = 4,
        })
    end

    if killerUser == player.Name then
        task.spawn(playKillEffect)
        playKillSound()
    end
end

local KillFeedFolder = ReplicatedStorage:WaitForChild("Killfeed", 10)
if KillFeedFolder then
    KillFeedFolder.ChildAdded:Connect(onKillFeedEntry)
end

-- ============ ESP ============
function applyESP(plr)
    if plr == player then return end
    local char = plr.Character
    if not char then return end
    
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    
    local teamColor = Color3.fromRGB(255, 0, 0)
    if plr.TeamColor then teamColor = plr.TeamColor.Color
    elseif plr.Team and plr.Team.TeamColor then teamColor = plr.Team.TeamColor.Color end
    
    local highlight = char:FindFirstChild("ESPHighlight")
    if not highlight then
        highlight = Instance.new("Highlight", char)
        highlight.Name = "ESPHighlight"
    end
    highlight.FillColor = teamColor
    highlight.FillTransparency = 0.85
    highlight.OutlineColor = teamColor
    highlight.OutlineTransparency = 0
    
    local head = char:FindFirstChild("Head")
    if head then
        local billboard = head:FindFirstChild("ESPNameTag")
        if not Settings.ESPNamesEnabled then
            if billboard then billboard:Destroy() end
        elseif billboard then
            billboard.MaxDistance = 2000
            billboard.AlwaysOnTop = true
        elseif not billboard then
            billboard = Instance.new("BillboardGui", head)
            billboard.Name = "ESPNameTag"
            billboard.Size = UDim2.new(0, 200, 0, 30)
            billboard.StudsOffset = Vector3.new(0, 2.5, 0)
            billboard.AlwaysOnTop = true
            billboard.MaxDistance = 2000
            local label = Instance.new("TextLabel", billboard)
            label.Name = "NameLabel"
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, 0, 1, 0)
            label.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
            label.TextColor3 = Settings.ESPTextColor or Color3.fromRGB(255, 255, 255)
            label.Font = Enum.Font.GothamBold
            label.TextSize = Settings.ESPNameTextSize or 12
            label.TextStrokeTransparency = 0
            label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        end
    end
end

function removeESP(plr)
    if plr.Character then
        local highlight = plr.Character:FindFirstChild("ESPHighlight")
        if highlight then highlight:Destroy() end
        local head = plr.Character:FindFirstChild("Head")
        if head then
            local billboard = head:FindFirstChild("ESPNameTag")
            if billboard then billboard:Destroy() end
            local targetBillboard = head:FindFirstChild("ESPTargetNameTag")
            if targetBillboard then targetBillboard:Destroy() end
        end
    end
end

function updateESP()
    if not Settings.ESPEnabled then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then removeESP(plr) end
        end
        return
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then applyESP(plr) end
    end
end

Players.PlayerAdded:Connect(function(plr)
    plr.CharacterAdded:Connect(function()
        if Settings.ESPEnabled then
            task.wait(0.5)
            applyESP(plr)
        end
    end)
end)

Players.PlayerRemoving:Connect(function(plr)
    removeESP(plr)
    removeTracerBeam(plr)
end)

-- ============ FOV COLOR SYSTEM ============
local fovRainbowConnection = nil

function setFOVColorRGB(color)
    if fovRainbowConnection then
        fovRainbowConnection:Disconnect()
        fovRainbowConnection = nil
    end
    Settings.FOVColor = color
    if fovCircle and fovCircle:FindFirstChild("UIStroke") then
        fovCircle.UIStroke.Color = color
    end
end

function setFogColorRGB(color)
    Lighting.FogColor = color
end

function setTracerColorRGB(color)
    Settings.TracerColor = color
end

function setESPTargetColorRGB(color)
    Settings.ESPTargetColor = color
end

function setESPTextColor(color)
    Settings.ESPTextColor = color
end

function setESPTargetTextColor(color)
    Settings.ESPTargetTextColor = color
end

-- ============ WEAPON SOUND PACKS ============
local SoundPacks = {
    ["Silenced Shot"] = { ShootSound = 9341262362 },
    ["Bubble Shot"] = { ShootSound = 109244508089412 },
    ["Laser Shot"] = { ShootSound = 109075387966089 },
    ["Dart Gun"] = { ShootSound = 5924183835 },
    ["Energy Shot"] = { ShootSound = 113363294416214 },
    ["Neverlose"] = { ShootSound = 82938206376993 },
}

local CurrentSoundPack = nil
local soundToolNames = {"AK-47", "Remington 870", "M9", "M700", "M4A1", "FAL", "MP5", "Revolver"}

local function applySoundPackToTool(tool)
    if not tool or not tool:IsA("Tool") then return end
    if not table.find(soundToolNames, tool.Name) then return end

    local handle = tool:FindFirstChild("Handle")
    if not handle then return end

    local shootSound = handle:FindFirstChild("ShootSound")
    if not shootSound then return end

    if not CurrentSoundPack then return end

    local packData = SoundPacks[CurrentSoundPack]
    if not packData or not packData.ShootSound then return end

    shootSound.SoundId = "rbxassetid://" .. packData.ShootSound
end

local function applySoundPackToAllTools()
    local char = player.Character
    if char then
        for _, tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") then
                applySoundPackToTool(tool)
            end
        end
    end

    local backpack = player:FindFirstChild("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") then
                applySoundPackToTool(tool)
            end
        end
    end
end

getgenv().SetWeaponSoundPack = function(packName)
    if typeof(packName) == "table" then
        return
    end

    if packName == "None" or not packName then
        CurrentSoundPack = nil
    else
        CurrentSoundPack = packName
    end

    applySoundPackToAllTools()
end

local function hookToolContainer(container)
    if not container then return end
    container.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            task.wait()
            applySoundPackToTool(child)
        end
    end)
end

hookToolContainer(player:FindFirstChild("Backpack"))
if player.Character then
    hookToolContainer(player.Character)
end

player.CharacterAdded:Connect(function(char)
    hookToolContainer(char)
    task.wait(0.5)
    applySoundPackToAllTools()
end)

-- ============ HIT & KILL SOUNDS ============
local HitSounds = {
    ["TF2 Hit"] = 137392628136734,
    ["Metal Bat Hit"] = 114303603199822,
    ["Neverlose"] = 82938206376993,
    ["Minecraft Hit 1"] = 135478009117226,
    ["Minecraft Hit 2"] = 4018616850,
    ["MLG Hit"] = 109817519733426,
    ["Fahhh Hit"] = 139259088251978,
    ["Xbox Live Notification"] = 117934611310434,
    ["Rust"] = 1255040462,
    ["Fatality"] = 6534947869,
    ["Skeet"] = 5633695679,
    ["Pick"] = 1347140027,
    ["Creepy Bell"] = 98025615996882,
}

local KillSounds = {
    ["Fahhh"] = 93458245768554,
    ["Epic Kill 1"] = 87039942244697,
    ["Epic Kill 2"] = 75248488088600,
    ["Laugh"] = 87825295777427,
    ["Cat Laughing Meme"] = 133312610824902,
    ["Goofy Laugh"] = 128132519337195,
    ["PVZ Laugh"] = 137716148492089,
    ["CoD Kaboom"] = 7358219350,
    ["You are a Idiot"] = 3200130016,
    ["Creepy Bell"] = 98025615996882,
    ["Vine Boom"] = 140367458608473,
    ["RDR2 Low Honor"] = 126973996863873,
    ["Get Out"] = 138093000712523,
    ["Diahrrea Sound"] = 130990339683290,
    ["Goku Prowler"] = 131169447699141,
    ["iPhone Ding"] = 120612883125769,
    ["Bark Fart"] = 124264573696620,
    ["Enrique"] = 129084748747846,
    ["Fatality 2"] = 97439296876895,
}

local CustomHitSoundEnabled = false
local CustomKillSoundEnabled = false
local CurrentHitSound = nil
local CurrentKillSound = nil

local HitSoundTemplate = Instance.new("Sound")
HitSoundTemplate.Name = "HitSoundTemplate"
HitSoundTemplate.Volume = 1

local KillSoundTemplate = Instance.new("Sound")
KillSoundTemplate.Name = "KillSoundTemplate"
KillSoundTemplate.Volume = 1

local SoundDebris = game:GetService("Debris")

function playHitSound()
    if not CustomHitSoundEnabled or not CurrentHitSound then return end

    local cloned = Instance.new("Sound")
    cloned.Name = "HitSoundClone"
    cloned.SoundId = "rbxassetid://" .. CurrentHitSound
    cloned.Volume = 1
    cloned.Parent = workspace.CurrentCamera
    cloned:Play()

    cloned.Ended:Connect(function()
        cloned:Destroy()
    end)
    SoundDebris:AddItem(cloned, 5)
end

function playKillSound()
    if not CustomKillSoundEnabled or not CurrentKillSound then return end
    KillSoundTemplate.SoundId = "rbxassetid://" .. CurrentKillSound

    local cloned = KillSoundTemplate:Clone()
    cloned.Parent = workspace.CurrentCamera
    cloned:Play()

    cloned.Ended:Connect(function()
        cloned:Destroy()
    end)
    SoundDebris:AddItem(cloned, 5)
end

getgenv().SetCustomHitSoundEnabled = function(v)
    CustomHitSoundEnabled = v == true
end

getgenv().SetCustomKillSoundEnabled = function(v)
    CustomKillSoundEnabled = v == true
end

getgenv().SetHitSound = function(name)
    if typeof(name) == "table" then return end
    CurrentHitSound = HitSounds[name]
end

getgenv().SetKillSound = function(name)
    if typeof(name) == "table" then return end
    CurrentKillSound = KillSounds[name]
end


-- ============ ANTI ARREST / CAR SHIELD / WALLBANG ============
-- Everything below is idle until its toggle is switched on (no per-frame work while off).
-- Wrapped in its own function so it adds zero top-level locals to this big script.
task.spawn(function()
    local StarterGui = game:GetService("StarterGui")
    local Teams = game:GetService("Teams")
    local RS = game:GetService("ReplicatedStorage")
    local RunServ = game:GetService("RunService")
    local genv = getgenv()

    local function notify(title, text, dur)
        pcall(function()
            local lib = genv.Library
            if lib and lib.Notify then
                lib:Notify({ Title = title, Description = text, Time = dur or 3 })
            else
                StarterGui:SetCore("SendNotification", { Title = title, Text = text, Duration = dur or 3 })
            end
        end)
    end

    local function waitRoot(timeout)
        local t0 = os.clock()
        while os.clock() - t0 < (timeout or 10) do
            local ch = player.Character
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hrp then return hrp end
            task.wait(0.05)
        end
        return nil
    end

    -- ───────────────────────── ANTI ARREST ─────────────────────────
    local ARREST_ANIM = "rbxassetid://287112271"
    local AA = { enabled = false, busy = false, gen = 0, animConn = nil, charConn = nil, hum = nil }

    local function teamRefs()
        return {
            Neutral = Teams:FindFirstChild("Neutral") or Teams:FindFirstChild("Civilian"),
            Inmates = Teams:FindFirstChild("Inmates"),
            Guards = Teams:FindFirstChild("Guards"),
            Criminals = Teams:FindFirstChild("Criminals"),
        }
    end

    local function onTeam(name)
        return player.Team ~= nil and player.Team.Name == name
    end

    local function switchVia(ev, refs, target, name)
        if not target then return false end
        for _ = 1, 40 do
            pcall(ev.InvokeServer, ev, refs.Neutral, 1)
            pcall(ev.InvokeServer, ev, target, 1)
            if onTeam(name) then return true end
            task.wait()
        end
        return onTeam(name)
    end

    local function changeTeam(name)
        local remotes = RS:FindFirstChild("Remotes")
        local ev = remotes and remotes:FindFirstChild("RequestTeamChange")
        if not ev then return end
        local refs = teamRefs()

        if name == "Inmates" then
            switchVia(ev, refs, refs.Inmates, "Inmates")
        elseif name == "Guards" then
            switchVia(ev, refs, refs.Guards, "Guards")
        elseif name == "Criminals" then
            if not switchVia(ev, refs, refs.Inmates, "Inmates") then return end
            task.wait(0.1)
            local hrp = waitRoot(5)
            if hrp then hrp.CFrame = CFrame.new(-975, 108, 2071) end
            local t0 = os.clock()
            while not onTeam("Criminals") and os.clock() - t0 < 6 do task.wait() end
            t0 = os.clock()
            while player.Character and player.Character:FindFirstChild("ForceField") and os.clock() - t0 < 10 do
                task.wait()
            end
        end
    end

    local function isArrestTrack(track)
        local a = track and track.Animation
        return a ~= nil and a.AnimationId == ARREST_ANIM
    end

    local function arrestPlaying(hum)
        for _, tr in ipairs(hum:GetPlayingAnimationTracks()) do
            if isArrestTrack(tr) then return true end
        end
        return false
    end

    local function onArrest()
        if not AA.enabled or AA.busy then return end
        AA.busy = true
        task.spawn(function()
            local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            local ogc = hrp and hrp.CFrame
            local ogt = player.Team and player.Team.Name or "Inmates"
            pcall(changeTeam, ogt)
            local newHrp = waitRoot(10)
            if newHrp and ogc then
                task.wait(0.1)
                newHrp = waitRoot(5) or newHrp
                newHrp.CFrame = ogc
            end
            AA.busy = false
        end)
    end

    local function hookCharacter(char)
        if AA.animConn then AA.animConn:Disconnect(); AA.animConn = nil end
        AA.hum = nil
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
        if not hum or not AA.enabled then return end
        AA.hum = hum
        local animator = hum:FindFirstChildOfClass("Animator")
        local signal = animator and animator.AnimationPlayed or hum.AnimationPlayed
        AA.animConn = signal:Connect(function(track)
            if isArrestTrack(track) then onArrest() end
        end)
        if arrestPlaying(hum) then onArrest() end
    end

    local function stopAntiArrest()
        AA.enabled = false
        AA.gen = AA.gen + 1
        if AA.animConn then AA.animConn:Disconnect(); AA.animConn = nil end
        if AA.charConn then AA.charConn:Disconnect(); AA.charConn = nil end
        AA.hum = nil
    end

    genv.SetAntiArrestEnabled = function(v)
        if v ~= true then
            if AA.enabled then
                stopAntiArrest()
            end
            return
        end
        if AA.enabled then return end
        AA.enabled = true
        AA.gen = AA.gen + 1
        local myGen = AA.gen

        AA.charConn = player.CharacterAdded:Connect(function(c)
            task.spawn(hookCharacter, c)
        end)
        if player.Character then task.spawn(hookCharacter, player.Character) end

        -- Safety net: server-played tracks may not always fire AnimationPlayed on the client.
        task.spawn(function()
            while AA.enabled and AA.gen == myGen do
                local hum = AA.hum
                if hum and hum.Parent and not AA.busy and arrestPlaying(hum) then
                    onArrest()
                end
                task.wait(0.1)
            end
        end)

        notify("Anti Arrest", "Enabled", 3)
    end

    -- ───────────────────────── CAR SHIELD ─────────────────────────
    local CAR_CONTAINER = "CarContainer"
    local CAR_DISTANCE = 1
    local CAR_LONG_SIDE_UP = false
    local PARK_CF = CFrame.new(629, -20, 2499)

    local CS = { enabled = false, gen = 0, followConn = nil }

    local sethidden = genv.sethiddenproperty or sethiddenproperty
    local setsim = genv.setsimulationradius or setsimulationradius

    local SIM_ON, SIM_DEFAULT = 400, 1000

    local function setSimRadius(r)
        if typeof(sethidden) == "function" then
            pcall(sethidden, player, "SimulationRadius", r)
            pcall(sethidden, player, "MaximumSimulationRadius", r)
        end
        if typeof(setsim) == "function" then
            pcall(setsim, r)
        end
    end

    local function setMaxSimRadius() setSimRadius(SIM_ON) end

    local function stopFollow()
        if CS.followConn then
            pcall(function() CS.followConn:Disconnect() end)
            CS.followConn = nil
        end
    end

    local function spawnCarRequest()
        local hrp = waitRoot(5)
        if not hrp then return end
        local container = workspace:FindFirstChild(CAR_CONTAINER)
        if container then
            for _, v in ipairs(container:GetChildren()) do
                if v.Name == "Squad" then v:Destroy() end
            end
        end
        hrp.CFrame = CFrame.new(624, 98, 2495)
        task.wait(0.2)
        local ev = RS.Remotes.InteractWithItem
        local btn = workspace.Prison_ITEMS.buttons:GetChildren()[4]["Car Spawner"]
        for _ = 1, 5 do
            ev:InvokeServer(btn)
            task.wait()
        end
    end

    local function followCar(car, myGen)
        local box = car:FindFirstChild("Box") or car:WaitForChild("Box", 3)
        local body = car:FindFirstChild("Body")
        local main = body and (body:FindFirstChild("Main") or body:WaitForChild("Main", 2))
        local seat = body and body:FindFirstChild("VehicleSeat")

        if not box or not CS.enabled or myGen ~= CS.gen then return end

        stopFollow()
        setMaxSimRadius()

        local old = workspace:FindFirstChild("park_shi")
        if old then old:Destroy() end
        local prt = Instance.new("Part")
        prt.Name = "park_shi"
        prt.Size = Vector3.new(200, 10, 200)
        prt.Anchored = true
        prt.CFrame = CFrame.new(629, -25, 2499)
        prt.Parent = workspace

        if main and main.Parent then
            pcall(function()
                main.CFrame = PARK_CF
                main.AssemblyLinearVelocity = Vector3.zero
                main.AssemblyAngularVelocity = Vector3.zero
                main.Anchored = true
            end)
        end

        local function forceOwn()
            if typeof(sethidden) == "function" then
                if main then pcall(sethidden, main, "NetworkIsSleeping", true) end
                if seat then pcall(sethidden, seat, "NetworkIsSleeping", true) end
                if box then pcall(sethidden, box, "NetworkIsSleeping", true) end
            end
            setMaxSimRadius()
        end
        forceOwn()

        local lastPark = 0
        local cChar, cRoot, cHum
        local conn
        conn = RunServ.Heartbeat:Connect(function()
            if not CS.enabled or myGen ~= CS.gen or not car.Parent or not box.Parent then
                conn:Disconnect()
                if CS.followConn == conn then CS.followConn = nil end
                return
            end

            local char = player.Character
            if char ~= cChar or not cRoot or not cRoot.Parent then
                cChar = char
                cRoot = char and char:FindFirstChild("HumanoidRootPart")
                cHum = char and char:FindFirstChildOfClass("Humanoid")
            end
            if not cRoot or not cHum or cHum.Health <= 0 then return end

            forceOwn()
            local now = os.clock()
            if main and main.Parent and now - lastPark > 1 then
                lastPark = now
                pcall(function()
                    main.CFrame = PARK_CF
                    main.AssemblyLinearVelocity = Vector3.zero
                    main.AssemblyAngularVelocity = Vector3.zero
                end)
            end

            local look = cRoot.CFrame.LookVector
            local forward = Vector3.new(look.X, 0, look.Z)
            if forward.Magnitude < 0.01 then return end
            forward = forward.Unit

            local up = Vector3.yAxis
            local right = forward:Cross(up)
            if right.Magnitude < 0.01 then return end
            right = right.Unit

            local thickness = box.Size.Y
            local height, cf
            if CAR_LONG_SIDE_UP then
                height = box.Size.Z
                cf = CFrame.fromMatrix(Vector3.zero, -right, -forward, up)
            else
                height = box.Size.X
                cf = CFrame.fromMatrix(Vector3.zero, up, -forward, right)
            end

            local feetY = cRoot.Position.Y - cHum.HipHeight - (cRoot.Size.Y / 2)
            local center = Vector3.new(cRoot.Position.X, feetY + height / 2 - 3, cRoot.Position.Z)
                + forward * (CAR_DISTANCE + thickness / 2)

            pcall(function()
                box.CFrame = cf + center
                box.AssemblyLinearVelocity = Vector3.zero
                box.AssemblyAngularVelocity = Vector3.zero
            end)
        end)
        CS.followConn = conn
    end

    local function waitForBox(car, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < (timeout or 4) do
            if not car or not car.Parent then return nil end
            local box = car:FindFirstChild("Box")
            if box then return box end
            task.wait(0.05)
        end
        return car and car:FindFirstChild("Box")
    end

    local function startCarShield()
        CS.enabled = true
        CS.gen = CS.gen + 1
        local myGen = CS.gen
        stopFollow()

        task.spawn(function()
            local root = waitRoot(5)
            local og = root and root.CFrame

            local container = workspace:FindFirstChild(CAR_CONTAINER) or workspace:WaitForChild(CAR_CONTAINER, 5)
            if not container or not CS.enabled or myGen ~= CS.gen then
                if CS.enabled and myGen == CS.gen then notify("Car Shield", "CarContainer not found", 4) end
                return
            end

            local before = {}
            for _, c in ipairs(container:GetChildren()) do before[c] = true end

            setMaxSimRadius()
            pcall(spawnCarRequest)

            local newCar
            local t0 = os.clock()
            while CS.enabled and myGen == CS.gen and os.clock() - t0 < 6 do
                for _, c in ipairs(container:GetChildren()) do
                    if c:IsA("Model") and not before[c] then
                        newCar = c
                        break
                    end
                end
                if newCar then break end
                task.wait(0.05)
            end

            local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if og and hrp then hrp.CFrame = og end

            if not newCar then
                if CS.enabled and myGen == CS.gen then notify("Car Shield", "Failed to spawn car", 4) end
                return
            end

            local box = waitForBox(newCar, 4)
            if box and CS.enabled and myGen == CS.gen then
                followCar(newCar, myGen)
                notify("Car Shield", "Enabled", 3)
            elseif CS.enabled and myGen == CS.gen then
                notify("Car Shield", "Car spawned but Box missing", 4)
            end
        end)
    end

    genv.SetCarShieldEnabled = function(v)
        if v == true then
            if CS.enabled then return end
            startCarShield()
        else
            if not CS.enabled then return end
            CS.enabled = false
            CS.gen = CS.gen + 1
            stopFollow()
            setSimRadius(SIM_DEFAULT)
        end
    end

    -- ───────────────────────── WALLBANG ─────────────────────────
    local WB = { wanted = false } -- also read by the fire-sound code below

    genv.SetWallbangEnabled = function(v)
        WB.wanted = v == true
        Settings.WallbangEnabled = WB.wanted
        if WB.wanted then notify("Wallbang", "Enabled", 2) end
    end

    -- Wallbang fires silently, so play a shot sound when you pull the trigger with a gun equipped.
    -- Triggers: Tool.Activated AND mouse/touch press (deduped), because some guns block Activated.
    local UIS = game:GetService("UserInputService")
    local Debris = game:GetService("Debris")
    local FALLBACK_SOUND = "rbxassetid://9341262362"
    local hookedTools = setmetatable({}, { __mode = "k" })
    local lastShot, logged, holding = 0, 0, false

    local function dbg(msg)
        if logged < 12 then
            logged = logged + 1
            print("[Wallbang sound] " .. msg)
        end
    end

    local function findShotSound(tool)
        local handle = tool:FindFirstChild("Handle")
        local snd = handle and handle:FindFirstChild("ShootSound")
        if snd and snd:IsA("Sound") then return snd, handle end
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("Sound") then
                local n = string.lower(d.Name)
                if n:find("shoot", 1, true) or n:find("fire", 1, true) or n:find("shot", 1, true) or n:find("gun", 1, true) then
                    return d, d.Parent
                end
            end
        end
        return nil, handle
    end

    local function playShot(tool)
        local now = os.clock()
        if now - lastShot < 0.03 then return true end
        lastShot = now

        local snd, parent = findShotSound(tool)
        local c
        if snd and snd.SoundId ~= "" then
            c = snd:Clone()
            if c.Volume < 0.5 then c.Volume = 1 end
            dbg(tool.Name .. ": playing " .. snd:GetFullName() .. " (" .. snd.SoundId .. ")")
        else
            c = Instance.new("Sound")
            c.SoundId = FALLBACK_SOUND
            c.Volume = 1
            local names = {}
            for _, d in ipairs(tool:GetDescendants()) do
                if d:IsA("Sound") then names[#names + 1] = d.Name end
            end
            dbg(tool.Name .. ": no usable gun sound (sounds found: " .. (#names > 0 and table.concat(names, ", ") or "none") .. "), using fallback")
        end
        c.Looped = false
        c.Parent = parent or tool:FindFirstChildWhichIsA("BasePart") or player.Character
        c:Play()
        Debris:AddItem(c, 3)
        return true
    end

    local function currentGun()
        local ch = player.Character
        local tool = ch and ch:FindFirstChildOfClass("Tool")
        if tool and tool:FindFirstChild("Handle") then return tool end
        return nil
    end

    local function pull(tool)
        if not WB.wanted or holding then return end
        holding = true
        task.spawn(function()
            repeat
                playShot(tool)
                if tool:GetAttribute("AutoFire") ~= true then break end
                task.wait(math.max(tonumber(tool:GetAttribute("FireRate")) or 0.1, 0.05))
            until not holding or not WB.wanted or tool.Parent ~= player.Character
            holding = false
        end)
    end

    local function hookTool(tool)
        if hookedTools[tool] then return end
        hookedTools[tool] = true
        tool.Activated:Connect(function() pull(tool) end)
        tool.Deactivated:Connect(function() holding = false end)
        tool.Unequipped:Connect(function() holding = false end)
    end

    local function hookCharacterTools(char)
        for _, c in ipairs(char:GetChildren()) do
            if c:IsA("Tool") then hookTool(c) end
        end
        char.ChildAdded:Connect(function(c)
            if c:IsA("Tool") then hookTool(c) end
        end)
    end
    if player.Character then hookCharacterTools(player.Character) end
    player.CharacterAdded:Connect(hookCharacterTools)

    UIS.InputBegan:Connect(function(inp, gp)
        if not WB.wanted or gp then return end
        local t = inp.UserInputType
        if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
        local tool = currentGun()
        if tool then pull(tool) end
    end)
    UIS.InputEnded:Connect(function(inp)
        local t = inp.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then holding = false end
    end)

    -- ───────────────────────── VEHICLE WALLBANG ─────────────────────────
    -- Bullets ignore everything in workspace.CarContainer (handled inside the namecall hook; no getgc scan).
    genv.SetVehicleWallbangEnabled = function(v)
        Settings.VehicleWallbangEnabled = v == true
        if Settings.VehicleWallbangEnabled then notify("Vehicle Wallbang", "Enabled", 2) end
    end
end)
-- ============ EXTRA FEATURES ============
local ReplicatedStorage = game:GetService("ReplicatedStorage")

getgenv().SetFenceGodModeEnabled = function(v)
    local fences = workspace:FindFirstChild("Prison_Fences")
    if fences then
        for _, part in ipairs(fences:GetDescendants()) do
            if part:IsA("BasePart") and part:FindFirstChildOfClass("TouchTransmitter") then
                part.CanTouch = not (v == true)
            end
        end
    end
end

local antiRiotConn = nil
getgenv().SetAntiRiotShieldEnabled = function(v)
    if antiRiotConn then antiRiotConn:Disconnect() antiRiotConn = nil end
    if v then
        antiRiotConn = RunService.Heartbeat:Connect(function()
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and plr.Character then
                    local shield = plr.Character:FindFirstChild("RiotShieldPart")
                    if shield and shield:IsA("BasePart") then shield.CanQuery = false end
                end
            end
        end)
    else
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                local shield = plr.Character:FindFirstChild("RiotShieldPart")
                if shield and shield:IsA("BasePart") then shield.CanQuery = true end
            end
        end
    end
end

local autoResetConn = nil
getgenv().SetAutoResetEnabled = function(v)
    if autoResetConn then autoResetConn:Disconnect() autoResetConn = nil end
    if v then
        autoResetConn = player:GetPropertyChangedSignal("Team"):Connect(function()
            if player.Team and player.Team.Name == "Criminals" then
                local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.Health = 0 end
            end
        end)
    end
end

-- Auto Arrest: only cooldown when Arrested attribute becomes true OR remote returns true
local autoArrestEnabled = false
local autoArrestRunning = false
local autoArrestRange = 8
local autoArrestHandCheck = false
local autoArrestCooldownBar = false
local arrestCooldownUntil = 0
local cdHolder, cdFrame, cdLabel

local function destroyCooldownBar()
    if cdHolder then pcall(function() cdHolder:Destroy() end) end
    cdHolder, cdFrame, cdLabel = nil, nil, nil
end

local function ensureCooldownBar()
    if not autoArrestCooldownBar then destroyCooldownBar() return end
    if cdHolder and cdHolder.Parent then return end
    destroyCooldownBar()
    local pg = player:FindFirstChild("PlayerGui")
    if not pg then return end
    local gui = pg:FindFirstChild("PrecisionArrestCD") or Instance.new("ScreenGui")
    gui.Name = "PrecisionArrestCD"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = pg
    cdHolder = Instance.new("Frame")
    cdHolder.Visible = false
    cdHolder.BorderSizePixel = 0
    cdHolder.BackgroundTransparency = 0.7
    cdHolder.AnchorPoint = Vector2.new(0.5, 0)
    cdHolder.BackgroundColor3 = Color3.new(1, 1, 1)
    cdHolder.Size = UDim2.new(0.12, 0, 0, 6)
    cdHolder.Position = UDim2.fromScale(0.5, 0.55)
    cdHolder.Parent = gui
    cdFrame = Instance.new("Frame")
    cdFrame.BorderSizePixel = 0
    cdFrame.BackgroundTransparency = 0.25
    cdFrame.BackgroundColor3 = Color3.fromRGB(80, 180, 255)
    cdFrame.Size = UDim2.new(1, -2, 1, -2)
    cdFrame.Position = UDim2.fromOffset(1, 1)
    cdFrame.Parent = cdHolder
    cdLabel = Instance.new("TextLabel")
    cdLabel.Size = UDim2.new(1, 0, 0, 16)
    cdLabel.Position = UDim2.fromOffset(0, 10)
    cdLabel.BackgroundTransparency = 1
    cdLabel.TextColor3 = Color3.new(1, 1, 1)
    cdLabel.TextScaled = true
    cdLabel.TextStrokeTransparency = 0.4
    cdLabel.Font = Enum.Font.GothamBold
    cdLabel.Parent = cdHolder
end

getgenv().SetAutoArrestRange = function(v) autoArrestRange = math.clamp(tonumber(v) or 8, 1, 8) end
getgenv().SetAutoArrestHandCheck = function(v) autoArrestHandCheck = v == true end
getgenv().SetAutoArrestCooldownBar = function(v)
    autoArrestCooldownBar = v == true
    if not autoArrestCooldownBar then destroyCooldownBar() end
end

getgenv().SetAutoArrestEnabled = function(v)
    autoArrestEnabled = v == true
    if not autoArrestEnabled then destroyCooldownBar() return end
    if autoArrestRunning then return end
    autoArrestRunning = true
    task.spawn(function()
        while autoArrestEnabled do
            local now = tick()
            local onCd = now < arrestCooldownUntil
            if autoArrestCooldownBar then
                ensureCooldownBar()
                if cdHolder then
                    cdHolder.Visible = onCd
                    if onCd and cdFrame and cdLabel then
                        local diff = arrestCooldownUntil - now
                        cdFrame.Size = UDim2.new(math.clamp(diff / 7, 0, 1), -2, 1, -2)
                        cdLabel.Text = (math.floor(diff * 10) / 10) .. "s"
                    end
                end
            end
            if not onCd then
                local char = player.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                local tool = char and char:FindFirstChildWhichIsA("Tool")
                local hasCuffs = false
                if tool then
                    local n = string.lower(tostring(tool.Name))
                    hasCuffs = (n == "handcuffs") or (string.find(n, "cuff", 1, true) ~= nil)
                end
                if hrp and ((not autoArrestHandCheck) or hasCuffs) then
                    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
                    local remote = remotes and remotes:FindFirstChild("ArrestPlayer")
                    if remote then
                        local closest, closestDist = nil, autoArrestRange
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr ~= player and plr.Character and not plr.Character:GetAttribute("Arrested") then
                                local tchar = plr.Character
                                local hum = tchar:FindFirstChildOfClass("Humanoid")
                                local thrp = tchar:FindFirstChild("HumanoidRootPart")
                                if hum and hum.Health > 0 and thrp then
                                    local teamName = plr.Team and plr.Team.Name or ""
                                    local canArrest = false
                                    if teamName == "Criminals" then
                                        canArrest = true
                                    elseif teamName == "Inmates" then
                                        if tchar:GetAttribute("Hostile") or tchar:GetAttribute("Trespassing") then
                                            canArrest = true
                                        end
                                    end
                                    if canArrest then
                                        local dist = (thrp.Position - hrp.Position).Magnitude
                                        if dist <= closestDist then
                                            closest, closestDist = plr, dist
                                        end
                                    end
                                end
                            end
                        end
                        if closest then
                            local targetChar = closest.Character
                            local ok, result = pcall(function()
                                return remote:InvokeServer(closest, 1)
                            end)
                            -- only cooldown if remote returned true OR target got Arrested attribute
                            local success = false
                            if ok and result then
                                success = true
                            else
                                task.wait(0.15)
                                if targetChar and targetChar:GetAttribute("Arrested") then
                                    success = true
                                end
                            end
                            if success then
                                arrestCooldownUntil = tick() + 7
                                pcall(function()
                                    if Library then
                                        Library:Notify({ Title = "Auto Arrest", Description = "Arrested " .. closest.Name, Time = 3 })
                                    end
                                end)
                            end
                        end
                    end
                end
            end
            task.wait(0.05)
        end
        autoArrestRunning = false
        destroyCooldownBar()
    end)
end

local autoPickupEnabled, autoPickupRunning = false, false
getgenv().SetAutoPickupEnabled = function(v)
    autoPickupEnabled = v == true
    if not autoPickupEnabled or autoPickupRunning then return end
    autoPickupRunning = true
    task.spawn(function()
        local foodNames = {
            "pizza", "sandwich", "apple", "food", "breakfast",
            "lunch", "dinner", "burger", "hotdog", "cake",
            "donut", "coffee", "juice", "water", "soda",
            "salad", "taco", "cookie", "bread", "steak"
        }

        local function isFood(name)
            name = string.lower(tostring(name or ""))
            for _, fn in ipairs(foodNames) do
                if name:find(fn, 1, true) then return true end
            end
            return false
        end

        local function hasTool(name)
            name = string.lower(tostring(name or ""))
            local function scan(container)
                if not container then return false end
                for _, t in ipairs(container:GetChildren()) do
                    if t:IsA("Tool") and string.lower(t.Name) == name then
                        return true
                    end
                end
                return false
            end
            return scan(player.Character) or scan(player:FindFirstChild("Backpack"))
        end

        local function isEating()
            local char = player.Character
            if not char then return false end
            local held = char:FindFirstChildWhichIsA("Tool")
            return held ~= nil and isFood(held.Name)
        end

        local function getPart(model)
            if not model then return nil end
            return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
        end

        local lastFire = 0
        local pickupCandidates = {}

        local function registerPickupCandidate(obj)
            if not obj or not obj.Parent then return end
            if not obj:IsA("Model") then
                if obj.Name == "TouchGiver" and obj:IsA("BasePart") then
                    pickupCandidates[obj] = true
                end
            else
                local lname = string.lower(obj.Name)
                if obj:GetAttribute("ToolName") ~= nil or lname == "m9" or lname:find("keycard", 1, true) then
                    pickupCandidates[obj] = true
                end
            end
        end

        for i, obj in ipairs(workspace:GetDescendants()) do
            registerPickupCandidate(obj)
            if i % 500 == 0 then task.wait() end
        end

        local addedConn = workspace.DescendantAdded:Connect(registerPickupCandidate)
        local removingConn = workspace.DescendantRemoving:Connect(function(obj)
            pickupCandidates[obj] = nil
        end)

        while autoPickupEnabled do
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local now = tick()

            if hrp and not isEating() and (now - lastFire) >= 0.08 then
                local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
                local remote = remotes and remotes:FindFirstChild("GiverPressed")

                if remote then
                    for obj in pairs(pickupCandidates) do
                        if not autoPickupEnabled then break end
                        if not obj or not obj.Parent then
                            pickupCandidates[obj] = nil
                        elseif not obj:IsA("Model") then
                            if obj.Name == "TouchGiver" and obj:IsA("BasePart") then
                                local tn = obj:GetAttribute("ToolName")
                                if tn and not isFood(tn) and not hasTool(tn) then
                                    if (obj.Position - hrp.Position).Magnitude <= 16 then
                                        lastFire = tick()
                                        pcall(function() remote:FireServer(obj) end)
                                    end
                                end
                            end
                        else
                            local tn = obj:GetAttribute("ToolName")
                            local lname = string.lower(obj.Name)
                            local part = getPart(obj)
                            if part then
                                local dist = (part.Position - hrp.Position).Magnitude
                                if dist <= 16 then
                                    if tn and not isFood(tn) and not hasTool(tn) then
                                        lastFire = tick()
                                        pcall(function() remote:FireServer(obj) end)
                                    elseif (lname == "m9" or lname:find("keycard", 1, true)) and not hasTool(obj.Name) then
                                        lastFire = tick()
                                        pcall(function() remote:FireServer(obj) end)
                                        pcall(function()
                                            firetouchinterest(hrp, part, 0)
                                            firetouchinterest(hrp, part, 1)
                                        end)
                                    end
                                end
                            end
                        end
                    end
                end
            end

            task.wait(0.2)
        end
        if addedConn then addedConn:Disconnect() end
        if removingConn then removingConn:Disconnect() end
        autoPickupRunning = false
    end)
end

local antiTaseEnabled, antiTaseTask = false, nil
getgenv().SetAntiTaseEnabled = function(v)
    antiTaseEnabled = v == true
    if antiTaseTask then task.cancel(antiTaseTask) antiTaseTask = nil end
    if not antiTaseEnabled then return end
    antiTaseTask = task.spawn(function()
        local remote = nil
        pcall(function()
            remote = ReplicatedStorage:WaitForChild("GunRemotes", 5):WaitForChild("PlayerTased", 5)
        end)
        while antiTaseEnabled do
            if remote then
                local ok, connections = pcall(getconnections, remote.OnClientEvent)
                if ok and connections then
                    for _, conn in ipairs(connections) do pcall(function() conn:Disable() end) end
                end
            else
                pcall(function()
                    local gr = ReplicatedStorage:FindFirstChild("GunRemotes")
                    remote = gr and gr:FindFirstChild("PlayerTased")
                end)
            end
            task.wait(0.5)
        end
    end)
end

-- Speed
local walkSpeed, speedChangerEnabled = 16, false
local function applyWalkSpeed()
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    if speedChangerEnabled then
        hum.WalkSpeed = math.clamp(walkSpeed, 0, 250)
    end
end
getgenv().SetSpeedChangerEnabled = function(v)
    speedChangerEnabled = v == true
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if speedChangerEnabled then
        applyWalkSpeed()
    elseif hum then
        hum.WalkSpeed = 16
        task.spawn(function()
            for _ = 1, 8 do
                if speedChangerEnabled then return end
                if hum.Parent then hum.WalkSpeed = 16 end
                task.wait(0.05)
            end
        end)
    end
end
getgenv().SetWalkSpeed = function(value)
    walkSpeed = math.clamp(tonumber(value) or 16, 0, 250)
    if speedChangerEnabled then applyWalkSpeed() end
end
player.CharacterAdded:Connect(function()
    task.wait(0.25)
    if speedChangerEnabled then applyWalkSpeed() end
end)
task.spawn(function()
    while true do
        task.wait(0.2)
        if speedChangerEnabled then applyWalkSpeed() end
    end
end)

-- ============ KILL AURA ============
local killAuraEnabled = false
local killAuraRunning = false
local killAuraMode = "Automatically kill" -- or "Click to hit"
local killAuraMaxTargets = 3
local killAuraRange = 12

getgenv().SetKillAuraEnabled = function(v)
    killAuraEnabled = v == true
    if not killAuraEnabled or killAuraRunning then return end
    killAuraRunning = true
    task.spawn(function()
        while killAuraEnabled do
            local canAttack = true
            if killAuraMode == "Click to hit" then
                canAttack = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
                    or UserInputService:IsMouseButtonPressed(Enum.UserInputType.Touch)
            end

            if canAttack then
                local char = player.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                local melee = ReplicatedStorage:FindFirstChild("meleeEvent")
                if hrp and melee then
                    local targets = {}
                    local myTeam = player.Team and player.Team.Name
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= player and plr.Character then
                            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                            local thrp = plr.Character:FindFirstChild("HumanoidRootPart")
                            if hum and hum.Health > 0 and thrp then
                                local theirTeam = plr.Team and plr.Team.Name
                                local skip = false
                                -- cops cannot kill other cops
                                if myTeam == "Guards" and theirTeam == "Guards" then
                                    skip = true
                                end
                                if not skip then
                                    local dist = (thrp.Position - hrp.Position).Magnitude
                                    if dist <= killAuraRange then
                                        table.insert(targets, {plr = plr, dist = dist})
                                    end
                                end
                            end
                        end
                    end
                    table.sort(targets, function(a, b) return a.dist < b.dist end)
                    local limit = math.clamp(killAuraMaxTargets, 1, 5)
                    for i = 1, math.min(limit, #targets) do
                        pcall(function()
                            melee:FireServer(targets[i].plr, 1, 1)
                        end)
                    end
                end
            end
            task.wait(0.05)
        end
        killAuraRunning = false
    end)
end

getgenv().SetKillAuraMode = function(v)
    if typeof(v) == "table" then
        -- dropdown multi format
        for name, on in pairs(v) do
            if on then killAuraMode = name break end
        end
    elseif typeof(v) == "string" then
        killAuraMode = v
    end
end
getgenv().SetKillAuraMaxTargets = function(v)
    killAuraMaxTargets = math.clamp(tonumber(v) or 3, 1, 5)
end
getgenv().SetKillAuraRange = function(v)
    killAuraRange = math.clamp(tonumber(v) or 12, 1, 12)
end







-- ============ NOTIFICATION HELPER ============
local function safeNotify(opts)
    pcall(function()
        if Library and Library.Notify then
            Library:Notify(opts)
        else
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = opts.Title or "Precision Hub",
                Text = opts.Description or opts.Text or "",
                Duration = opts.Time or 3,
            })
        end
    end)
end

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Precision Hub Executed!",
        Text = "Loaded successfully.",
        Duration = 5,
    })
end)


-- ============ LOAD REBRANDED UI (isolated) ============
local uiSource = [=[-- UI Script Precision Hub | Prison Life
local repo = "https://raw.githubusercontent.com/majeskooooo/Obsidian/main/"
local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()

-- ============ ICON FALLBACK & CHECKMARK FIX ============
do
    local CHECKMARK_ASSET = "rbxassetid://6031094667"

    local IconFallbackMap = {
        ["info"] = "rbxassetid://10723415903",
        ["crosshair"] = "rbxassetid://10709818534",
        ["shopping-basket"] = "rbxassetid://10734952273",
        ["eye"] = "rbxassetid://10723346959",
        ["settings"] = "rbxassetid://10734950309",
        ["bell"] = "rbxassetid://10709775704",
        ["terminal"] = "rbxassetid://10734982144",
        ["car"] = "rbxassetid://10709789810",
        ["mail"] = "rbxassetid://10734885430",
        ["server"] = "rbxassetid://10734949856",
        ["sliders"] = "rbxassetid://10734963400",
        ["trees"] = "rbxassetid://10747366042",
        ["globe"] = "rbxassetid://10723404337",
        ["cloud"] = "rbxassetid://10709806740",
        ["maximize-2"] = "rbxassetid://10734886735",
        ["sword"] = "rbxassetid://10734975486",
        ["target"] = "rbxassetid://10734977012",
        ["scan-eye"] = "rbxassetid://10723346959",
        ["users"] = "rbxassetid://10747373426",
        ["repeat"] = "rbxassetid://10734943448",
        ["wrench"] = "rbxassetid://10747383470",
        ["cable"] = "rbxassetid://10723424505",
        ["paintbrush"] = "rbxassetid://10734910187",
        ["volume-2"] = "rbxassetid://10747376008",
        ["type-outline"] = "rbxassetid://10747366434",
        ["zap"] = "rbxassetid://10709782497",
        ["flame"] = "rbxassetid://10723376114",
        ["map-pin"] = "rbxassetid://10734886004",
        ["wind"] = "rbxassetid://10747382750",
        ["check"] = CHECKMARK_ASSET,
        ["check-circle"] = "rbxassetid://10709790387",
        ["check-circle-2"] = "rbxassetid://10709790298",
        ["check-square"] = "rbxassetid://10709790537",
        ["chevron-down"] = "rbxassetid://10709790948",
        ["chevron-up"] = "rbxassetid://10709791523",
        ["chevron-left"] = "rbxassetid://10709791281",
        ["chevron-right"] = "rbxassetid://10709791437",
        ["x"] = "rbxassetid://10747384394",
        ["search"] = "rbxassetid://10734943674",
        ["copy"] = "rbxassetid://10709812159",
        ["trash"] = "rbxassetid://10747362393",
        ["trash-2"] = "rbxassetid://10747362241",
        ["lock"] = "rbxassetid://10723434711",
        ["unlock"] = "rbxassetid://10747366967",
        ["key"] = "rbxassetid://10723416652",
        ["refresh-cw"] = "rbxassetid://10734933222",
        ["rotate-ccw"] = "rbxassetid://10734934143",
        ["move"] = "rbxassetid://10734900011",
        ["grip-vertical"] = "rbxassetid://10723405360",
    }

    local origGetIcon = Library.GetIcon
    Library.GetIcon = function(self, iconName)
        if type(iconName) == "string" then
            local lower = iconName:lower()
            if lower == "check" or lower == "checkmark" then
                return { Url = CHECKMARK_ASSET, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero }
            end
            if iconName:find("rbxassetid://") or iconName:find("http") then
                return { Url = iconName, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero }
            end
            local fallback = IconFallbackMap[iconName] or IconFallbackMap[lower]
            if fallback then
                return { Url = fallback, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero }
            end
            local ok, res = pcall(function()
                if origGetIcon then return origGetIcon(self, iconName) end
            end)
            if ok and res and res.Url and res.Url ~= "" then
                return res
            end
        end
        return nil
    end

    if type(Library.Icons) == "table" then
        Library.Icons["check"] = { Url = CHECKMARK_ASSET, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero }
        for name, url in pairs(IconFallbackMap) do
            if not Library.Icons[name] then
                Library.Icons[name] = { Url = url, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero }
            end
        end
    end

    local function patchToggleVisual(toggleObj)
        if type(toggleObj) ~= "table" or not toggleObj.Holder then return end
        local holder = toggleObj.Holder
        for _, desc in ipairs(holder:GetDescendants()) do
            if desc:IsA("ImageLabel") then
                local abs = desc.Size
                local isSmallBoxIcon = (abs.X.Offset > 0 and abs.X.Offset <= 22 and abs.Y.Offset > 0 and abs.Y.Offset <= 22)
                    or (abs.X.Scale >= 0.6 and abs.Y.Scale >= 0.6 and desc.Parent and desc.Parent:IsA("Frame") and desc.Parent.Size.X.Offset <= 24)
                if isSmallBoxIcon then
                    desc.Image = CHECKMARK_ASSET
                    desc.ImageRectOffset = Vector2.zero
                    desc.ImageRectSize = Vector2.zero
                    desc.ScaleType = Enum.ScaleType.Fit
                    desc.ImageColor3 = Color3.fromRGB(255, 255, 255)
                    desc.Visible = true
                    desc.ImageTransparency = toggleObj.Value and 0 or 1

                    local origSetValue = toggleObj.SetValue
                    if origSetValue and not toggleObj._checkHooked then
                        toggleObj._checkHooked = true
                        toggleObj.SetValue = function(self, val, ...)
                            local r = origSetValue(self, val, ...)
                            desc.Image = CHECKMARK_ASSET
                            desc.ImageRectOffset = Vector2.zero
                            desc.ImageRectSize = Vector2.zero
                            desc.Visible = true
                            desc.ImageTransparency = self.Value and 0 or 1
                            return r
                        end
                    end
                end
            end
        end
    end

    local function scanCheckboxFrames(root)
        for _, frame in ipairs(root:GetDescendants()) do
            if frame:IsA("Frame") then
                local sx, sy = frame.Size.X.Offset, frame.Size.Y.Offset
                if sx >= 14 and sx <= 22 and sy >= 14 and sy <= 22 and sx == sy then
                    for _, child in ipairs(frame:GetChildren()) do
                        if child:IsA("ImageLabel") then
                            child.Image = CHECKMARK_ASSET
                            child.ImageRectOffset = Vector2.zero
                            child.ImageRectSize = Vector2.zero
                            child.ScaleType = Enum.ScaleType.Fit
                            child.ImageColor3 = Color3.fromRGB(255, 255, 255)
                        end
                    end
                end
            end
        end
    end

    task.spawn(function()
        while not Library.ScreenGui do task.wait() end
        task.wait(0.2)
        for _, toggleObj in pairs(Library.Toggles or {}) do
            patchToggleVisual(toggleObj)
        end
        scanCheckboxFrames(Library.ScreenGui)
        local patchQueued = false
        Library.ScreenGui.DescendantAdded:Connect(function()
            if patchQueued then return end
            patchQueued = true
            task.delay(0.15, function()
                patchQueued = false
                for _, toggleObj in pairs(Library.Toggles or {}) do
                    patchToggleVisual(toggleObj)
                end
                if Library.ScreenGui then
                    scanCheckboxFrames(Library.ScreenGui)
                end
            end)
        end)
    end)
end
getgenv().Library = Library
_G.Library = Library
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

local Options = Library.Options
local Toggles = Library.Toggles

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

Library.Scheme.AccentColor = Color3.fromRGB(155, 196, 226)
Library.Scheme.BackgroundColor = Color3.fromRGB(10, 13, 18)
Library.Scheme.MainColor = Color3.fromRGB(18, 22, 30)
Library.Scheme.OutlineColor = Color3.fromRGB(28, 34, 44)
Library.Scheme.DarkColor = Color3.fromRGB(4, 5, 8)
Library.Scheme.FontColor = Color3.fromRGB(255, 255, 255)

-- ============ WINDOW SETUP ============
local Window = Library:CreateWindow({
    Title = "",
    Footer = "Precision Hub",
    FooterLeft = "2.0",
    FooterRight = "Made by goathanos",
    Icon = "rbxassetid://74169651953690",
    NotifySide = "Right",
    ShowCustomCursor = true,
    Size = UDim2.fromOffset(720, 700),
    Center = true,
    Resizable = true,
    SidebarCompacted = true,
    ShowMobileButtons = false,
    CornerRadius = 12,
    Font = Enum.Font.Gotham,
})

-- ============ TABS ============


local Tabs = {
    Info = Window:AddTab("Info", "info", "Game info"),
    Aimbot = Window:AddTab("Main", "crosshair", "Core features"),
    Teleports = Window:AddTab("Weapons & Shop", "shopping-basket", "Teleports and Weapons"),
    Visuals = Window:AddTab("Visuals", "eye", "ESP and Visual Customization"),
    ["UI Settings"] = Window:AddTab("UI Settings", "settings", "Customize the UI behavior and appearance"),
}

Library:SetDPIScale(95)
pcall(function()
    if Library.InnerFrame then
        Library.InnerFrame.BackgroundColor3 = Color3.fromRGB(10, 13, 18)
        Library.InnerFrame.BackgroundTransparency = 0
    end
    if Library.MainFrame then
        Library.MainFrame.BackgroundColor3 = Color3.fromRGB(10, 13, 18)
        Library.MainFrame.BackgroundTransparency = 0
    end
end)

-- ============ INFO TAB ============
local scriptStartTime = tick()

local function getGreeting()
    local hour = tonumber(os.date("%H"))
    if hour < 12 then
        return "Good Morning"
    elseif hour < 18 then
        return "Good Afternoon"
    else
        return "Good Evening"
    end
end

local function formatUptime(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    return string.format("%dh %dm %ds", h, m, s)
end

local InfoTabLeft = Tabs.Info.Sides[1]
local InfoTabRight = Tabs.Info.Sides[2]
local InfoTabContainer = InfoTabLeft.Parent

local PROFILE_HEIGHT = 86
local PROFILE_GAP = 8

-- ============ PROFILE PANEL ============
local ProfileHolder = Instance.new("Frame")
ProfileHolder.Name = "ProfilePanel"
ProfileHolder.BackgroundColor3 = Library.Scheme.BackgroundColor
ProfileHolder.Position = UDim2.fromOffset(1, 2)
ProfileHolder.Size = UDim2.new(1, -2, 0, PROFILE_HEIGHT)
ProfileHolder.Parent = InfoTabContainer

Library:AddToRegistry(ProfileHolder, { BackgroundColor3 = "BackgroundColor" })

local ProfileCorner = Instance.new("UICorner")
ProfileCorner.CornerRadius = UDim.new(0, Library.CornerRadius)
ProfileCorner.Parent = ProfileHolder
table.insert(Library.Corners, ProfileCorner)

Library:AddOutline(ProfileHolder)

local ProfileFrame = Instance.new("Frame")
ProfileFrame.Name = "ProfileFrame"
ProfileFrame.BackgroundTransparency = 1
ProfileFrame.Size = UDim2.new(1, -16, 1, -16)
ProfileFrame.Position = UDim2.fromOffset(8, 8)
ProfileFrame.Parent = ProfileHolder

local HeadshotImage = Instance.new("ImageLabel")
HeadshotImage.Name = "Headshot"
HeadshotImage.BackgroundColor3 = Library:GetBetterColor(Library.Scheme.BackgroundColor, 8)
HeadshotImage.BackgroundTransparency = 0
HeadshotImage.Size = UDim2.fromOffset(64, 64)
HeadshotImage.Position = UDim2.fromOffset(4, 4)
HeadshotImage.Image = ""
HeadshotImage.Parent = ProfileFrame

Library:AddToRegistry(HeadshotImage, {
    BackgroundColor3 = function()
        return Library:GetBetterColor(Library.Scheme.BackgroundColor, 8)
    end,
})

local HeadshotCorner = Instance.new("UICorner")
HeadshotCorner.CornerRadius = UDim.new(0, 12)
HeadshotCorner.Parent = HeadshotImage

task.spawn(function()
    local ok, content = pcall(function()
        return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
    end)
    if ok and content then
        HeadshotImage.Image = content
    end
end)

local GreetingLabel = Instance.new("TextLabel")
GreetingLabel.Name = "GreetingLabel"
GreetingLabel.BackgroundTransparency = 1
GreetingLabel.Position = UDim2.fromOffset(78, 6)
GreetingLabel.Size = UDim2.new(1, -86, 0, 22)
GreetingLabel.Font = Enum.Font.GothamBold
GreetingLabel.TextSize = 15
GreetingLabel.TextXAlignment = Enum.TextXAlignment.Left
GreetingLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
GreetingLabel.Text = getGreeting() .. ", " .. player.Name .. "!"
GreetingLabel.Parent = ProfileFrame

Library:AddToRegistry(GreetingLabel, { TextColor3 = "FontColor" })

local ExecutorName = "Unknown"
pcall(function()
    if identifyexecutor then
        ExecutorName = identifyexecutor()
    end
end)

local InfoDetailsLabel = Instance.new("TextLabel")
InfoDetailsLabel.Name = "InfoDetailsLabel"
InfoDetailsLabel.BackgroundTransparency = 1
InfoDetailsLabel.Position = UDim2.fromOffset(78, 30)
InfoDetailsLabel.Size = UDim2.new(1, -86, 0, 48)
InfoDetailsLabel.Font = Enum.Font.Gotham
InfoDetailsLabel.TextSize = 12
InfoDetailsLabel.TextXAlignment = Enum.TextXAlignment.Left
InfoDetailsLabel.TextYAlignment = Enum.TextYAlignment.Top
InfoDetailsLabel.TextColor3 = Color3.fromRGB(148, 163, 184)
InfoDetailsLabel.RichText = true
InfoDetailsLabel.Parent = ProfileFrame

local function refreshInfoDetails()
    InfoDetailsLabel.Text = "Executor: " .. ExecutorName .. "  ·  Map: Prison Life\n"
        .. "Time: " .. os.date("%I:%M %p") .. "  ·  Uptime: " .. formatUptime(tick() - scriptStartTime)
end
refreshInfoDetails()
task.spawn(function()
    while InfoDetailsLabel and InfoDetailsLabel.Parent do
        refreshInfoDetails()
        task.wait(1)
    end
end)

local function RepositionInfoSides()
    local Offset = PROFILE_HEIGHT + PROFILE_GAP
    InfoTabLeft.Position = UDim2.new(0, 0, 0, Offset)
    InfoTabLeft.Size = UDim2.new(0.5, -3, 1, -Offset)

    InfoTabRight.Position = UDim2.new(1, 0, 0, Offset)
    InfoTabRight.Size = UDim2.new(0.5, -3, 1, -Offset)
end
RepositionInfoSides()

function Tabs.Info:RefreshSides()
    RepositionInfoSides()
end

-- ============ UPDATES GROUP ============
local UpdatesBox = Tabs.Info:AddLeftGroupbox("Updates", "bell")
UpdatesBox:SetDescription("Changelog")



local InfiniteYieldBox = Tabs.Info:AddLeftGroupbox("Infinite Yield", "terminal")
InfiniteYieldBox:SetDescription("Admin commands UI")

InfiniteYieldBox:AddButton({
    Text = "Load Infinite Yield",
    Func = function()
        local ok, err = pcall(function()
            loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
        end)
        if ok then
            pcall(function()
                Library:Notify({ Title = "Infinite Yield", Description = "Loaded successfully", Time = 3 })
            end)
        else
            pcall(function()
                Library:Notify({ Title = "Infinite Yield", Description = "Failed: " .. tostring(err), Time = 4 })
            end)
        end
    end,
})

local CarControlTrollBox = Tabs.Info:AddLeftGroupbox("Car Control Troll", "car")
CarControlTrollBox:SetDescription("Vehicle troll tools & UI by goathanos")

CarControlTrollBox:AddButton({
    Text = "Load Car Control Troll",
    Func = function()
        local ok, err = pcall(function()
            local src = [==[--[[
    CAR CONTROL TROLL — Redesigned UI
    Credits to goathanos for this script
    Redesigned by goathanos
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local Backpack = LocalPlayer:WaitForChild("Backpack")

local TargetSpeed = 300
local ReverseSpeed = 40
local Enabled = false
local IsReversing = false
local SendPower = 200
local Spinning = false
local SpinSpeed = 50
local WalkThrough = false
local MobileThrottle = 0

local modifiedParts = {}
local walkThroughConn = nil
local carPartCache = setmetatable({}, { __mode = "k" })
local spinningCars = {}

local ACCENT = Color3.fromRGB(56, 189, 248)      -- light blue
local ACCENT_DEEP = Color3.fromRGB(14, 165, 233) -- blue
local PANEL = Color3.fromRGB(248, 250, 252)      -- white-ish middle
local PANEL_SOFT = Color3.fromRGB(241, 245, 249)
local TEXT_DARK = Color3.fromRGB(15, 23, 42)
local TEXT_MUTED = Color3.fromRGB(71, 85, 105)
local DANGER = Color3.fromRGB(239, 68, 68)
local SUCCESS = Color3.fromRGB(34, 197, 94)

local function parentGui(gui)
    pcall(function()
        if syn and syn.protect_gui then syn.protect_gui(gui) end
    end)
    local ok = pcall(function()
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not ok then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

for _, p in ipairs({ CoreGui, LocalPlayer:FindFirstChild("PlayerGui") }) do
    if p then
        local old = p:FindFirstChild("CarSpeedMod")
        if old then old:Destroy() end
    end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "CarSpeedMod"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
parentGui(ScreenGui)

-- ========== OPEN ICON ==========
local IconBtn = Instance.new("ImageButton")
IconBtn.Name = "OpenIcon"
IconBtn.Size = UDim2.fromOffset(46, 46)
IconBtn.Position = UDim2.new(0, 16, 0.55, 0)
IconBtn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
IconBtn.BorderSizePixel = 0
IconBtn.Image = "rbxassetid://74169651953690"
IconBtn.ScaleType = Enum.ScaleType.Fit
IconBtn.AutoButtonColor = false
IconBtn.Parent = ScreenGui
Instance.new("UICorner", IconBtn).CornerRadius = UDim.new(1, 0)

local IconStroke = Instance.new("UIStroke")
IconStroke.Color = ACCENT
IconStroke.Thickness = 2
IconStroke.Transparency = 0.15
IconStroke.Parent = IconBtn

local IconGlow = Instance.new("UIStroke")
IconGlow.Name = "Glow"
IconGlow.Color = ACCENT_DEEP
IconGlow.Thickness = 4
IconGlow.Transparency = 0.55
IconGlow.Parent = IconBtn

-- drag icon
do
    local dragging, dragStart, startPos
    IconBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = IconBtn.Position
            local moved = false
            local conn
            conn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if conn then conn:Disconnect() end
                    if not moved then
                        -- click handled below via Activated-like
                    end
                end
            end)
            IconBtn:SetAttribute("_dragMoved", false)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            if d.Magnitude > 6 then
                IconBtn:SetAttribute("_dragMoved", true)
            end
            IconBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

-- ========== MAIN WINDOW ==========
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local winW = isMobile and 250 or 260
local winH = isMobile and 340 or 350

local Window = Instance.new("Frame")
Window.Name = "Window"
Window.Size = UDim2.fromOffset(winW, winH)
Window.Position = UDim2.new(0.5, -winW / 2, 0.5, -winH / 2)
Window.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Window.BorderSizePixel = 0
Window.Visible = false
Window.Active = true
Window.Parent = ScreenGui
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 12)

-- Precision wallpaper (full background, not transparent)
local Wallpaper = Instance.new("ImageLabel")
Wallpaper.Name = "Wallpaper"
Wallpaper.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Wallpaper.BackgroundTransparency = 0
Wallpaper.Image = "rbxassetid://74169651953690"
Wallpaper.ImageTransparency = 0
Wallpaper.ScaleType = Enum.ScaleType.Crop
Wallpaper.Size = UDim2.fromScale(1, 1)
Wallpaper.Position = UDim2.fromScale(0, 0)
Wallpaper.ZIndex = 0
Wallpaper.Parent = Window
Instance.new("UICorner", Wallpaper).CornerRadius = UDim.new(0, 12)

-- light veil so cards/text stay readable over the image
local WallOverlay = Instance.new("Frame")
WallOverlay.Name = "WallOverlay"
WallOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
WallOverlay.BackgroundTransparency = 0.35
WallOverlay.BorderSizePixel = 0
WallOverlay.Size = UDim2.fromScale(1, 1)
WallOverlay.ZIndex = 1
WallOverlay.Parent = Window
Instance.new("UICorner", WallOverlay).CornerRadius = UDim.new(0, 12)

-- outer blue LED ring
local OuterGlow = Instance.new("UIStroke")
OuterGlow.Color = ACCENT
OuterGlow.Thickness = 2.5
OuterGlow.Transparency = 0.1
OuterGlow.Parent = Window

local OuterGlow2 = Instance.new("Frame")
OuterGlow2.Name = "LedRing"
OuterGlow2.BackgroundTransparency = 1
OuterGlow2.Size = UDim2.new(1, 10, 1, 10)
OuterGlow2.Position = UDim2.fromOffset(-5, -5)
OuterGlow2.ZIndex = 0
OuterGlow2.Parent = Window
Instance.new("UICorner", OuterGlow2).CornerRadius = UDim.new(0, 16)
local LedStroke = Instance.new("UIStroke")
LedStroke.Color = ACCENT_DEEP
LedStroke.Thickness = 3
LedStroke.Transparency = 0.45
LedStroke.Parent = OuterGlow2

-- animate LED pulse
task.spawn(function()
    while Window.Parent do
        for _, s in ipairs({ OuterGlow, LedStroke, IconStroke, IconGlow }) do
            if s and s.Parent then
                TweenService:Create(s, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    Transparency = (s == IconGlow or s == LedStroke) and 0.65 or 0.25
                }):Play()
            end
        end
        task.wait(1.2)
        for _, s in ipairs({ OuterGlow, LedStroke, IconStroke, IconGlow }) do
            if s and s.Parent then
                TweenService:Create(s, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    Transparency = (s == IconGlow or s == LedStroke) and 0.4 or 0.08
                }):Play()
            end
        end
        task.wait(1.2)
    end
end)

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 40)
Header.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Header.BorderSizePixel = 0
Header.ZIndex = 4
Header.Parent = Window
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 14)
local headerFix = Instance.new("Frame")
headerFix.Size = UDim2.new(1, 0, 0, 16)
headerFix.Position = UDim2.new(0, 0, 1, -16)
headerFix.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
headerFix.BorderSizePixel = 0
headerFix.Parent = Header

local HeaderAccent = Instance.new("Frame")
HeaderAccent.Size = UDim2.new(1, 0, 0, 2)
HeaderAccent.Position = UDim2.new(0, 0, 1, 0)
HeaderAccent.BackgroundColor3 = ACCENT
HeaderAccent.BorderSizePixel = 0
HeaderAccent.Parent = Header

local Title = Instance.new("TextLabel")
Title.BackgroundTransparency = 1
Title.Position = UDim2.fromOffset(12, 2)
Title.Size = UDim2.new(1, -50, 0, 20)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Text = "CAR CONTROL TROLL"
Title.Parent = Header

local SubTitle = Instance.new("TextLabel")
SubTitle.BackgroundTransparency = 1
SubTitle.Position = UDim2.fromOffset(12, 22)
SubTitle.Size = UDim2.new(1, -56, 0, 16)
SubTitle.Font = Enum.Font.Gotham
SubTitle.TextSize = 10
SubTitle.TextColor3 = ACCENT
SubTitle.TextXAlignment = Enum.TextXAlignment.Left
SubTitle.Text = "Troll vehicle controls"
SubTitle.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(24, 24)
CloseBtn.Position = UDim2.new(1, -32, 0, 8)
CloseBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
CloseBtn.Text = "×"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 18
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.Parent = Header
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)

-- Content scroll
local Scroll = Instance.new("ScrollingFrame")
Scroll.BackgroundTransparency = 1
Scroll.Position = UDim2.fromOffset(0, 44)
Scroll.Size = UDim2.new(1, 0, 1, -84)
Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = ACCENT
Scroll.BorderSizePixel = 0
Scroll.ZIndex = 3
Scroll.Parent = Window

local List = Instance.new("UIListLayout")
List.Padding = UDim.new(0, 6)
List.SortOrder = Enum.SortOrder.LayoutOrder
List.Parent = Scroll

local Pad = Instance.new("UIPadding")
Pad.PaddingLeft = UDim.new(0, 8)
Pad.PaddingRight = UDim.new(0, 8)
Pad.PaddingTop = UDim.new(0, 6)
Pad.PaddingBottom = UDim.new(0, 6)
Pad.Parent = Scroll

local function card()
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 34)
    f.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    f.BackgroundTransparency = 0.08
    f.BorderSizePixel = 0
    f.ZIndex = 3
    f.Parent = Scroll
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke")
    st.Color = Color3.fromRGB(226, 232, 240)
    st.Thickness = 1
    st.Parent = f
    return f
end

local function makeLabel(parent, text, y)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Position = UDim2.fromOffset(10, y or 0)
    l.Size = UDim2.new(1, -20, 0, 18)
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 12
    l.TextColor3 = TEXT_MUTED
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Text = text
    l.Parent = parent
    return l
end

-- Status
local StatusCard = card()
StatusCard.LayoutOrder = 1
StatusCard.Size = UDim2.new(1, 0, 0, 30)
local Status = Instance.new("TextLabel")
Status.BackgroundTransparency = 1
Status.Size = UDim2.new(1, -16, 1, 0)
Status.Position = UDim2.fromOffset(10, 0)
Status.Font = Enum.Font.GothamBold
Status.TextSize = 13
Status.TextColor3 = DANGER
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Text = "Status: OFF"
Status.Parent = StatusCard

-- Speed row
local SpeedCard = card()
SpeedCard.LayoutOrder = 2
SpeedCard.Size = UDim2.new(1, 0, 0, 38)
local SpeedInput = Instance.new("TextBox")
SpeedInput.Size = UDim2.new(0.38, 0, 0, 26)
SpeedInput.Position = UDim2.new(0, 6, 0.5, -13)
SpeedInput.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
SpeedInput.TextColor3 = TEXT_DARK
SpeedInput.Text = "300"
SpeedInput.Font = Enum.Font.GothamBold
SpeedInput.TextSize = 13
SpeedInput.PlaceholderText = "Speed"
SpeedInput.Parent = SpeedCard
Instance.new("UICorner", SpeedInput).CornerRadius = UDim.new(0, 8)
local siStroke = Instance.new("UIStroke")
siStroke.Color = ACCENT
siStroke.Thickness = 1.2
siStroke.Parent = SpeedInput

local SetButton = Instance.new("TextButton")
SetButton.Size = UDim2.new(0.55, -10, 0, 26)
SetButton.Position = UDim2.new(0.42, 0, 0.5, -13)
SetButton.BackgroundColor3 = ACCENT_DEEP
SetButton.TextColor3 = Color3.fromRGB(255, 255, 255)
SetButton.Text = "SET SPEED"
SetButton.Font = Enum.Font.GothamBold
SetButton.TextSize = 12
SetButton.Parent = SpeedCard
Instance.new("UICorner", SetButton).CornerRadius = UDim.new(0, 8)

-- Main actions
local Actions = card()
Actions.LayoutOrder = 3
Actions.Size = UDim2.new(1, 0, 0, 38)

local function smallBtn(parent, text, xScale, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.33, -6, 0, 26)
    b.Position = UDim2.new(xScale, 3, 0.5, -13)
    b.BackgroundColor3 = color
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = parent
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    return b
end

local EnableButton = smallBtn(Actions, "ENABLE", 0, SUCCESS)
local FlipButton = smallBtn(Actions, "FLIP", 0.33, DANGER)
local JumpButton = smallBtn(Actions, "JUMP", 0.66, ACCENT_DEEP)

-- Send power slider
local SendCard = card()
SendCard.LayoutOrder = 4
SendCard.Size = UDim2.new(1, 0, 0, 48)
local SendLabel = makeLabel(SendCard, "Send Power: " .. SendPower, 6)
SendLabel.TextColor3 = TEXT_DARK
SendLabel.Font = Enum.Font.GothamBold

local SendSlider = Instance.new("TextButton")
SendSlider.Size = UDim2.new(1, -20, 0, 14)
SendSlider.Position = UDim2.fromOffset(8, 28)
SendSlider.BackgroundColor3 = Color3.fromRGB(226, 232, 240)
SendSlider.Text = ""
SendSlider.AutoButtonColor = false
SendSlider.Parent = SendCard
Instance.new("UICorner", SendSlider).CornerRadius = UDim.new(1, 0)
local SendFill = Instance.new("Frame")
SendFill.Size = UDim2.new(0.333, 0, 1, 0)
SendFill.BackgroundColor3 = ACCENT
SendFill.BorderSizePixel = 0
SendFill.Parent = SendSlider
Instance.new("UICorner", SendFill).CornerRadius = UDim.new(1, 0)
local SendDrag = Instance.new("Frame")
SendDrag.Size = UDim2.fromOffset(18, 18)
SendDrag.Position = UDim2.new(0.333, -9, 0.5, -9)
SendDrag.BackgroundColor3 = ACCENT_DEEP
SendDrag.BorderSizePixel = 0
SendDrag.Parent = SendSlider
Instance.new("UICorner", SendDrag).CornerRadius = UDim.new(1, 0)
local sdStroke = Instance.new("UIStroke")
sdStroke.Color = Color3.fromRGB(255, 255, 255)
sdStroke.Thickness = 2
sdStroke.Parent = SendDrag

-- Spin slider
local SpinCard = card()
SpinCard.LayoutOrder = 5
SpinCard.Size = UDim2.new(1, 0, 0, 48)
local SpinLabel = makeLabel(SpinCard, "Spin Speed: " .. SpinSpeed, 6)
SpinLabel.TextColor3 = TEXT_DARK
SpinLabel.Font = Enum.Font.GothamBold

local SpinSlider = Instance.new("TextButton")
SpinSlider.Size = UDim2.new(1, -20, 0, 14)
SpinSlider.Position = UDim2.fromOffset(8, 28)
SpinSlider.BackgroundColor3 = Color3.fromRGB(226, 232, 240)
SpinSlider.Text = ""
SpinSlider.AutoButtonColor = false
SpinSlider.Parent = SpinCard
Instance.new("UICorner", SpinSlider).CornerRadius = UDim.new(1, 0)
local SpinFill = Instance.new("Frame")
SpinFill.Size = UDim2.new(0.21, 0, 1, 0)
SpinFill.BackgroundColor3 = Color3.fromRGB(129, 140, 248)
SpinFill.BorderSizePixel = 0
SpinFill.Parent = SpinSlider
Instance.new("UICorner", SpinFill).CornerRadius = UDim.new(1, 0)
local SpinDrag = Instance.new("Frame")
SpinDrag.Size = UDim2.fromOffset(18, 18)
SpinDrag.Position = UDim2.new(0.21, -9, 0.5, -9)
SpinDrag.BackgroundColor3 = Color3.fromRGB(99, 102, 241)
SpinDrag.BorderSizePixel = 0
SpinDrag.Parent = SpinSlider
Instance.new("UICorner", SpinDrag).CornerRadius = UDim.new(1, 0)

-- Toggle row
local ToggleCard = card()
ToggleCard.LayoutOrder = 6
ToggleCard.Size = UDim2.new(1, 0, 0, 38)
local SpinButton = Instance.new("TextButton")
SpinButton.Size = UDim2.new(0.5, -8, 0, 26)
SpinButton.Position = UDim2.new(0, 6, 0.5, -13)
SpinButton.BackgroundColor3 = Color3.fromRGB(99, 102, 241)
SpinButton.TextColor3 = Color3.fromRGB(255, 255, 255)
SpinButton.Text = "SPIN [P]"
SpinButton.Font = Enum.Font.GothamBold
SpinButton.TextSize = 11
SpinButton.Parent = ToggleCard
Instance.new("UICorner", SpinButton).CornerRadius = UDim.new(0, 8)

local WalkButton = Instance.new("TextButton")
WalkButton.Size = UDim2.new(0.5, -8, 0, 26)
WalkButton.Position = UDim2.new(0.5, 2, 0.5, -13)
WalkButton.BackgroundColor3 = Color3.fromRGB(100, 116, 139)
WalkButton.TextColor3 = Color3.fromRGB(255, 255, 255)
WalkButton.Text = "WALK THRU: OFF"
WalkButton.Font = Enum.Font.GothamBold
WalkButton.TextSize = 11
WalkButton.Parent = ToggleCard
Instance.new("UICorner", WalkButton).CornerRadius = UDim.new(0, 8)

local MobileToggleBtn = Instance.new("TextButton")
MobileToggleBtn.Size = UDim2.new(1, 0, 0, 32)
MobileToggleBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
MobileToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MobileToggleBtn.Text = "MOBILE DRIVE BTNS: OFF"
MobileToggleBtn.Font = Enum.Font.GothamBold
MobileToggleBtn.TextSize = 12
MobileToggleBtn.LayoutOrder = 7
MobileToggleBtn.Parent = Scroll
Instance.new("UICorner", MobileToggleBtn).CornerRadius = UDim.new(0, 10)

-- Footer credits
local Footer = Instance.new("Frame")
Footer.Size = UDim2.new(1, 0, 0, 36)
Footer.Position = UDim2.new(0, 0, 1, -36)
Footer.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Footer.BorderSizePixel = 0
Footer.ZIndex = 4
Footer.Parent = Window
Instance.new("UICorner", Footer).CornerRadius = UDim.new(0, 14)
local footFix = Instance.new("Frame")
footFix.Size = UDim2.new(1, 0, 0, 14)
footFix.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
footFix.BorderSizePixel = 0
footFix.Parent = Footer

local Credit1 = Instance.new("TextLabel")
Credit1.BackgroundTransparency = 1
Credit1.Position = UDim2.fromOffset(10, 2)
Credit1.Size = UDim2.new(1, -24, 0, 16)
Credit1.Font = Enum.Font.Gotham
Credit1.TextSize = 10
Credit1.TextColor3 = ACCENT
Credit1.TextXAlignment = Enum.TextXAlignment.Left
Credit1.Text = "Credits to goathanos for this script"
Credit1.Parent = Footer

local Credit2 = Instance.new("TextLabel")
Credit2.BackgroundTransparency = 1
Credit2.Position = UDim2.fromOffset(10, 17)
Credit2.Size = UDim2.new(1, -24, 0, 16)
Credit2.Font = Enum.Font.GothamMedium
Credit2.TextSize = 10
Credit2.TextColor3 = Color3.fromRGB(226, 232, 240)
Credit2.TextXAlignment = Enum.TextXAlignment.Left
Credit2.Text = "Redesigned by goathanos"
Credit2.Parent = Footer

-- Mobile drive pad
local MobileControls = Instance.new("Frame")
MobileControls.Size = UDim2.fromOffset(230, 88)
MobileControls.Position = UDim2.new(0.5, -115, 1, -110)
MobileControls.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
MobileControls.BackgroundTransparency = 0.12
MobileControls.BorderSizePixel = 0
MobileControls.Visible = false
MobileControls.Active = true
MobileControls.Parent = ScreenGui
Instance.new("UICorner", MobileControls).CornerRadius = UDim.new(0, 12)
local mcStroke = Instance.new("UIStroke")
mcStroke.Color = ACCENT
mcStroke.Thickness = 1.8
mcStroke.Parent = MobileControls

local DragLabel = Instance.new("TextLabel")
DragLabel.Size = UDim2.new(1, 0, 0, 16)
DragLabel.Position = UDim2.fromOffset(0, 4)
DragLabel.BackgroundTransparency = 1
DragLabel.Text = "DRAG  ·  HOLD TO DRIVE"
DragLabel.TextColor3 = ACCENT
DragLabel.Font = Enum.Font.GothamBold
DragLabel.TextSize = 10
DragLabel.Parent = MobileControls

local ForwardBtn = Instance.new("TextButton")
ForwardBtn.Size = UDim2.new(0.5, -10, 0, 52)
ForwardBtn.Position = UDim2.new(0, 8, 0, 28)
ForwardBtn.BackgroundColor3 = ACCENT_DEEP
ForwardBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ForwardBtn.Text = "FORWARD"
ForwardBtn.Font = Enum.Font.GothamBold
ForwardBtn.TextSize = 13
ForwardBtn.Parent = MobileControls
Instance.new("UICorner", ForwardBtn).CornerRadius = UDim.new(0, 10)

local BackwardBtn = Instance.new("TextButton")
BackwardBtn.Size = UDim2.new(0.5, -10, 0, 52)
BackwardBtn.Position = UDim2.new(0.5, 2, 0, 28)
BackwardBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
BackwardBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
BackwardBtn.Text = "REVERSE"
BackwardBtn.Font = Enum.Font.GothamBold
BackwardBtn.TextSize = 13
BackwardBtn.Parent = MobileControls
Instance.new("UICorner", BackwardBtn).CornerRadius = UDim.new(0, 10)

-- Open / close
local function setWindowOpen(open)
    Window.Visible = open
    if open then
        Window.Size = UDim2.fromOffset(winW * 0.92, winH * 0.92)
        TweenService:Create(Window, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(winW, winH)
        }):Play()
    end
end

IconBtn.MouseButton1Click:Connect(function()
    if IconBtn:GetAttribute("_dragMoved") then return end
    setWindowOpen(not Window.Visible)
end)
CloseBtn.MouseButton1Click:Connect(function()
    setWindowOpen(false)
end)

-- Drag window by header
do
    local dragging, dragStart, startPos
    Header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = Window.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            Window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

-- Mobile controls drag
do
    local draggingMobile, mobileDragStart, mobileStartPos
    MobileControls.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingMobile = true
            mobileDragStart = input.Position
            mobileStartPos = MobileControls.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then draggingMobile = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if draggingMobile and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - mobileDragStart
            MobileControls.Position = UDim2.new(mobileStartPos.X.Scale, mobileStartPos.X.Offset + d.X, mobileStartPos.Y.Scale, mobileStartPos.Y.Offset + d.Y)
        end
    end)
end

MobileToggleBtn.MouseButton1Click:Connect(function()
    MobileControls.Visible = not MobileControls.Visible
    MobileToggleBtn.Text = MobileControls.Visible and "MOBILE DRIVE BTNS: ON" or "MOBILE DRIVE BTNS: OFF"
    MobileToggleBtn.BackgroundColor3 = MobileControls.Visible and SUCCESS or Color3.fromRGB(30, 41, 59)
end)

-- Only drives cars via MobileThrottle in Heartbeat — does NOT press W/S (so you can still walk)
local function setMobileThrottle(val)
    MobileThrottle = val
end

ForwardBtn.MouseButton1Down:Connect(function() setMobileThrottle(1) end)
ForwardBtn.MouseButton1Up:Connect(function() setMobileThrottle(0) end)
ForwardBtn.MouseLeave:Connect(function() setMobileThrottle(0) end)
BackwardBtn.MouseButton1Down:Connect(function() setMobileThrottle(-1) end)
BackwardBtn.MouseButton1Up:Connect(function() setMobileThrottle(0) end)
BackwardBtn.MouseLeave:Connect(function() setMobileThrottle(0) end)

-- ========== CAR LOGIC (by goathanos) ==========
local function getCars()
    local cars = {}
    local carContainer = workspace:FindFirstChild("CarContainer")
    if not carContainer then return cars end
    for _, child in ipairs(carContainer:GetChildren()) do
        if child:IsA("Model") then
            local body = child:FindFirstChild("Body")
            if body then
                local vSeat = body:FindFirstChild("VehicleSeat")
                if vSeat and vSeat:IsA("VehicleSeat") then
                    table.insert(cars, child)
                end
            end
        end
    end
    return cars
end

local function getCarParts(car)
    local cached = carPartCache[car]
    if cached and cached[1] and cached[1].Parent then
        return cached
    end
    local parts = {}
    for _, part in ipairs(car:GetDescendants()) do
        if part:IsA("BasePart") then
            table.insert(parts, part)
        end
    end
    carPartCache[car] = parts
    return parts
end

local function prepareCar(car)
    if not car.PrimaryPart then
        local largest, maxSize = nil, 0
        for _, part in ipairs(car:GetDescendants()) do
            if part:IsA("BasePart") then
                local size = part.Size.X * part.Size.Y * part.Size.Z
                if size > maxSize then
                    maxSize = size
                    largest = part
                end
            end
        end
        if largest then car.PrimaryPart = largest end
    end
    for _, part in ipairs(getCarParts(car)) do
        pcall(function() part.Anchored = false end)
        pcall(function() part:SetNetworkOwner(LocalPlayer) end)
    end
end

local function applySpeedToCar(car, speed, reverse)
    for _, seat in ipairs(car:GetDescendants()) do
        if seat:IsA("VehicleSeat") then
            pcall(function()
                if reverse then
                    seat.MaxSpeed = ReverseSpeed
                    seat.Torque = 5
                else
                    seat.MaxSpeed = speed
                    seat.Torque = 10
                end
            end)
        end
    end
end

local function applyThrottleToCar(car, throttle)
    for _, seat in ipairs(car:GetDescendants()) do
        if seat:IsA("VehicleSeat") then
            pcall(function() seat.Throttle = throttle end)
        end
    end
end

local function flipCar(car)
    prepareCar(car)
    local primary = car.PrimaryPart
    if not primary then return false end
    local up = primary.CFrame.UpVector
    if up.Y < 0 then
        local pos = primary.Position
        local look = primary.CFrame.LookVector
        local newLook = Vector3.new(look.X, 0, look.Z)
        if newLook.Magnitude < 0.01 then newLook = Vector3.new(0, 0, 1) end
        newLook = newLook.Unit
        local newCF = CFrame.lookAt(pos, pos + newLook, Vector3.new(0, 1, 0))
        for _ = 1, 5 do
            pcall(function() car:SetPrimaryPartCFrame(newCF) end)
            task.wait(0.05)
        end
        for _, part in ipairs(car:GetDescendants()) do
            if part:IsA("BasePart") then
                pcall(function()
                    part.AssemblyLinearVelocity = Vector3.zero
                    part.AssemblyAngularVelocity = Vector3.zero
                end)
            end
        end
        return true
    end
    return false
end

local function jumpAllCars()
    local cars = getCars()
    if #cars == 0 then
        Status.Text = "Status: No cars found"
        Status.TextColor3 = DANGER
        return
    end
    local jumpPower, jumped = 80, 0
    for _, car in ipairs(cars) do
        prepareCar(car)
        local primary = car.PrimaryPart
        if not primary then continue end
        local vel = Vector3.new(0, jumpPower, 0)
        for _, part in ipairs(car:GetDescendants()) do
            if part:IsA("BasePart") then
                pcall(function()
                    part.AssemblyLinearVelocity = vel
                    part.AssemblyAngularVelocity = Vector3.new(math.random(-30, 30), math.random(-30, 30), math.random(-30, 30))
                end)
            end
        end
        local bv = primary:FindFirstChild("JumpBV")
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "JumpBV"
            bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bv.P = 100000
            bv.Parent = primary
        end
        bv.Velocity = vel
        task.spawn(function()
            local start = tick()
            while tick() - start < 1.5 do
                if not bv or not bv.Parent then break end
                pcall(function() bv.Velocity = vel end)
                task.wait(0.05)
            end
            if bv and bv.Parent then bv:Destroy() end
        end)
        jumped += 1
    end
    Status.Text = "Status: Jumped " .. jumped .. " cars"
    Status.TextColor3 = ACCENT_DEEP
end

local function removeSpinFromCar(car)
    local primary = car.PrimaryPart
    if not primary then return end
    local bav = primary:FindFirstChild("SpinBAV")
    if bav then bav:Destroy() end
    local bg = primary:FindFirstChild("SpinBG")
    if bg then bg:Destroy() end
end

local function stopSpinAll()
    for _, car in ipairs(spinningCars) do
        removeSpinFromCar(car)
    end
    table.clear(spinningCars)
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "SpinBAV" or obj.Name == "SpinBG" then
            obj:Destroy()
        end
    end
end

local function applySpinToCar(car)
    local primary = car.PrimaryPart
    if not primary then return end
    local bav = primary:FindFirstChild("SpinBAV")
    if not bav then
        bav = Instance.new("BodyAngularVelocity")
        bav.Name = "SpinBAV"
        bav.MaxTorque = Vector3.new(0, 1e9, 0)
        bav.P = 1e6
        bav.Parent = primary
    end
    bav.AngularVelocity = Vector3.new(0, SpinSpeed, 0)
    local bg = primary:FindFirstChild("SpinBG")
    if not bg then
        bg = Instance.new("BodyGyro")
        bg.Name = "SpinBG"
        bg.MaxTorque = Vector3.new(1e9, 0, 1e9)
        bg.P = 1e6
        bg.D = 1e5
        bg.Parent = primary
    end
    bg.CFrame = CFrame.new(primary.Position)
    for _, part in ipairs(getCarParts(car)) do
        pcall(function() part:SetNetworkOwner(LocalPlayer) end)
    end
end

local function toggleSpinAll()
    Spinning = not Spinning
    if Spinning then
        local cars = getCars()
        if #cars == 0 then
            Status.Text = "Status: No cars to spin"
            Status.TextColor3 = DANGER
            Spinning = false
            return
        end
        spinningCars = cars
        for _, car in ipairs(cars) do
            prepareCar(car)
            applySpinToCar(car)
        end
        SpinButton.Text = "STOP [P]"
        SpinButton.BackgroundColor3 = DANGER
        Status.Text = "Status: Spinning " .. #cars .. " cars"
        Status.TextColor3 = Color3.fromRGB(129, 140, 248)
    else
        stopSpinAll()
        SpinButton.Text = "SPIN [P]"
        SpinButton.BackgroundColor3 = Color3.fromRGB(99, 102, 241)
        Status.Text = "Status: Spin stopped"
        Status.TextColor3 = TEXT_MUTED
    end
end

local function modifyCarPart(part)
    if part:IsA("BasePart") and part.CollisionGroup ~= "Wheels" then
        if not modifiedParts[part] then
            modifiedParts[part] = { part.CanCollide, part.CanTouch, part.CanQuery }
        end
        part.CanCollide = false
        part.CanTouch = false
    end
end

local function restoreCarPart(part)
    local saved = modifiedParts[part]
    if saved and part and part.Parent then
        pcall(function()
            part.CanCollide = saved[1]
            part.CanTouch = saved[2]
            part.CanQuery = saved[3]
        end)
    end
    modifiedParts[part] = nil
end

local function setSitDisabled(disabled)
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    pcall(function()
        hum:SetStateEnabled(Enum.HumanoidStateType.Seated, not disabled)
    end)
    if disabled and hum.Sit then hum.Sit = false end
end

local function toggleWalkThrough()
    WalkThrough = not WalkThrough
    local carContainer = workspace:FindFirstChild("CarContainer")
    if WalkThrough then
        if not carContainer then
            Status.Text = "Status: No CarContainer"
            Status.TextColor3 = DANGER
            WalkThrough = false
            return
        end
        for _, part in ipairs(carContainer:GetDescendants()) do
            if part:IsA("BasePart") then modifyCarPart(part) end
        end
        walkThroughConn = carContainer.DescendantAdded:Connect(modifyCarPart)
        setSitDisabled(true)
        WalkButton.Text = "WALK THRU: ON"
        WalkButton.BackgroundColor3 = SUCCESS
        Status.Text = "Status: Walk through ON"
        Status.TextColor3 = SUCCESS
    else
        if walkThroughConn then walkThroughConn:Disconnect() walkThroughConn = nil end
        for part in pairs(modifiedParts) do restoreCarPart(part) end
        table.clear(modifiedParts)
        setSitDisabled(false)
        WalkButton.Text = "WALK THRU: OFF"
        WalkButton.BackgroundColor3 = Color3.fromRGB(100, 116, 139)
        Status.Text = "Status: Walk through OFF"
        Status.TextColor3 = TEXT_MUTED
    end
end

local function sendCars(targetPos)
    local cars = getCars()
    if #cars == 0 then
        Status.Text = "Status: No cars to send"
        Status.TextColor3 = DANGER
        return
    end
    local power = SendPower
    for _, car in ipairs(cars) do
        prepareCar(car)
        local primary = car.PrimaryPart
        if not primary then continue end
        local dir = (targetPos - primary.Position)
        if dir.Magnitude < 1 then dir = Vector3.new(0, 1, 0) end
        dir = dir.Unit
        local vel = dir * power + Vector3.new(0, power * 0.2, 0)
        for _, part in ipairs(car:GetDescendants()) do
            if part:IsA("BasePart") then
                pcall(function()
                    part.AssemblyLinearVelocity = vel
                    part.AssemblyAngularVelocity = Vector3.new(math.random(-30, 30), math.random(-30, 30), math.random(-30, 30))
                end)
            end
        end
        local bv = primary:FindFirstChild("SendBV")
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "SendBV"
            bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bv.P = 100000
            bv.Parent = primary
        end
        bv.Velocity = vel
        task.spawn(function()
            task.wait(0.8)
            if bv and bv.Parent then bv:Destroy() end
        end)
    end
    Status.Text = "Status: Sent " .. #cars .. " cars"
    Status.TextColor3 = ACCENT
end

local function createCarSenderTool()
    local tool = Instance.new("Tool")
    tool.Name = "CarSender"
    tool.RequiresHandle = false
    tool.CanBeDropped = false
    tool.Parent = Backpack
    tool.Activated:Connect(function()
        local targetPos
        if UserInputService.TouchEnabled then
            local cam = workspace.CurrentCamera
            local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
            local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000)
            if hit then targetPos = hit.Position end
        else
            local mouse = LocalPlayer:GetMouse()
            targetPos = mouse.Hit.Position
        end
        if targetPos then sendCars(targetPos) end
    end)
end

local function hookSitPrevention(hum)
    hum:GetPropertyChangedSignal("Sit"):Connect(function()
        if WalkThrough and hum.Sit then hum.Sit = false end
    end)
end

local function onCharacterAdded()
    Character = LocalPlayer.Character
    Humanoid = Character:WaitForChild("Humanoid")
    Backpack = LocalPlayer:WaitForChild("Backpack")
    if not Backpack:FindFirstChild("CarSender") then
        createCarSenderTool()
    end
    hookSitPrevention(Humanoid)
    if WalkThrough then
        task.wait(0.2)
        setSitDisabled(true)
    end
end

LocalPlayer.CharacterAdded:Connect(onCharacterAdded)
task.spawn(function()
    task.wait(0.5)
    if LocalPlayer.Character then
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hookSitPrevention(hum) end
    end
end)

RunService.Heartbeat:Connect(function()
    if Spinning then
        for i = #spinningCars, 1, -1 do
            local car = spinningCars[i]
            if not car or not car.Parent then
                table.remove(spinningCars, i)
            else
                applySpinToCar(car)
            end
        end
    end
    if not Enabled then return end
    local cars = getCars()
    if #cars == 0 then return end
    local isReverse, throttle = false, 0
    if MobileThrottle ~= 0 then
        throttle = MobileThrottle
        isReverse = (MobileThrottle == -1)
    else
        isReverse = UserInputService:IsKeyDown(Enum.KeyCode.S)
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            throttle = 1
        elseif UserInputService:IsKeyDown(Enum.KeyCode.S) then
            throttle = -1
        end
    end
    IsReversing = isReverse
    for _, car in ipairs(cars) do
        applySpeedToCar(car, TargetSpeed, isReverse)
        if throttle ~= 0 then applyThrottleToCar(car, throttle) end
    end
end)

local carContainer = workspace:FindFirstChild("CarContainer")
if carContainer then
    carContainer.ChildAdded:Connect(function(child)
        if Spinning and child:IsA("Model") then
            task.wait(0.1)
            if child.Parent and child:FindFirstChild("Body") then
                prepareCar(child)
                applySpinToCar(child)
                table.insert(spinningCars, child)
            end
        end
    end)
end

-- Sliders
local draggingSend = false
local function updateSendSlider(input)
    local absPos = SendSlider.AbsolutePosition
    local absSize = SendSlider.AbsoluteSize
    local pct = math.clamp((input.Position.X - absPos.X) / math.max(absSize.X, 1), 0, 1)
    SendPower = math.floor(50 + (500 - 50) * pct)
    SendFill.Size = UDim2.new(pct, 0, 1, 0)
    SendDrag.Position = UDim2.new(pct, -9, 0.5, -9)
    SendLabel.Text = "Send Power: " .. SendPower
end
SendSlider.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSend = true
        updateSendSlider(input)
    end
end)

local draggingSpin = false
local function updateSpinSlider(input)
    local absPos = SpinSlider.AbsolutePosition
    local absSize = SpinSlider.AbsoluteSize
    local pct = math.clamp((input.Position.X - absPos.X) / math.max(absSize.X, 1), 0, 1)
    SpinSpeed = math.floor(10 + (200 - 10) * pct)
    SpinFill.Size = UDim2.new(pct, 0, 1, 0)
    SpinDrag.Position = UDim2.new(pct, -9, 0.5, -9)
    SpinLabel.Text = "Spin Speed: " .. SpinSpeed
end
SpinSlider.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSpin = true
        updateSpinSlider(input)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSend = false
        draggingSpin = false
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        if draggingSend then updateSendSlider(input) end
        if draggingSpin then updateSpinSlider(input) end
    end
end)

SetButton.MouseButton1Click:Connect(function()
    local newSpeed = tonumber(SpeedInput.Text)
    if newSpeed and newSpeed > 0 then
        TargetSpeed = newSpeed
        Status.Text = "Status: Speed set " .. newSpeed
        Status.TextColor3 = SUCCESS
        if Enabled then
            for _, car in ipairs(getCars()) do
                applySpeedToCar(car, TargetSpeed, IsReversing)
            end
        end
    end
end)

EnableButton.MouseButton1Click:Connect(function()
    Enabled = not Enabled
    if Enabled then
        EnableButton.Text = "DISABLE"
        EnableButton.BackgroundColor3 = DANGER
        Status.Text = "Status: ON · " .. TargetSpeed
        Status.TextColor3 = SUCCESS
        for _, car in ipairs(getCars()) do
            applySpeedToCar(car, TargetSpeed, IsReversing)
        end
    else
        EnableButton.Text = "ENABLE"
        EnableButton.BackgroundColor3 = SUCCESS
        Status.Text = "Status: OFF"
        Status.TextColor3 = DANGER
    end
end)

FlipButton.MouseButton1Click:Connect(function()
    local cars = getCars()
    if #cars == 0 then
        Status.Text = "Status: No cars to flip"
        Status.TextColor3 = DANGER
        return
    end
    local flipped = 0
    for _, car in ipairs(cars) do
        if flipCar(car) then flipped += 1 end
    end
    Status.Text = "Status: Flipped " .. flipped
    Status.TextColor3 = ACCENT
end)

JumpButton.MouseButton1Click:Connect(jumpAllCars)
SpinButton.MouseButton1Click:Connect(toggleSpinAll)
WalkButton.MouseButton1Click:Connect(toggleWalkThrough)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if input.KeyCode == Enum.KeyCode.E then
        EnableButton.MouseButton1Click:Fire()
    elseif input.KeyCode == Enum.KeyCode.F then
        FlipButton.MouseButton1Click:Fire()
    elseif input.KeyCode == Enum.KeyCode.J then
        jumpAllCars()
    elseif input.KeyCode == Enum.KeyCode.P then
        toggleSpinAll()
    end
end)

createCarSenderTool()
print("[CAR CONTROL TROLL] Redesigned by goathanos")
]==]
            local fn, cerr = loadstring(src)
            if not fn then
                error(cerr)
            end
            fn()
        end)
        if ok then
            pcall(function()
                Library:Notify({ Title = "Car Control Troll", Description = "Loaded successfully", Time = 3 })
            end)
        else
            pcall(function()
                Library:Notify({ Title = "Car Control Troll", Description = "Failed: " .. tostring(err), Time = 4 })
            end)
        end
    end,
})

-- ============ SERVER STATS GROUP ============
local ServerStatsBox = Tabs.Info:AddRightGroupbox("Server Stats", "info")

local regionCode = "Unknown"
pcall(function()
    regionCode = game:GetService("LocalizationService"):GetCountryRegionForPlayerAsync(player)
end)

local ServerStatsLabel = ServerStatsBox:AddLabel("Region: " .. regionCode .. "\nCountry: " .. regionCode .. "\nUptime: " .. formatUptime(tick() - scriptStartTime), true)

task.spawn(function()
    while task.wait(1) do
        pcall(function()
            ServerStatsLabel:SetText("Region: " .. regionCode .. "\nCountry: " .. regionCode .. "\nUptime: " .. formatUptime(tick() - scriptStartTime))
        end)
    end
end)

-- ============ SERVER HOP / REJOIN ============
local ServerHopBox = Tabs.Info:AddRightGroupbox("Server", "server")
ServerHopBox:SetDescription("Hop servers or rejoin")

local function precisionGetRequest()
    return (syn and syn.request)
        or (http and http.request)
        or http_request
        or request
        or (fluxus and fluxus.request)
        or nil
end

local function precisionNotify(title, text, t)
    pcall(function()
        Library:Notify({ Title = title, Description = text, Time = t or 3 })
    end)
end

local function precisionRejoin()
    local TeleportService = game:GetService("TeleportService")
    local lp = Players.LocalPlayer
    precisionNotify("Server", "Rejoining...", 2)
    local ok, err = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
    end)
    if not ok then
        pcall(function()
            TeleportService:Teleport(game.PlaceId, lp)
        end)
    end
end

local function precisionServerHop()
    local TeleportService = game:GetService("TeleportService")
    local HttpService = game:GetService("HttpService")
    local lp = Players.LocalPlayer
    local placeId = game.PlaceId
    local currentJob = game.JobId
    local req = precisionGetRequest()

    precisionNotify("Server Hop", "Finding a server...", 2)

    local function teleportToJob(jobId)
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(placeId, jobId, lp)
        end)
        if not ok then
            precisionNotify("Server Hop", "Teleport failed: " .. tostring(err), 4)
            return false
        end
        return true
    end

    local found = false
    if req then
        local okFetch, body = pcall(function()
            local url = string.format(
                "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100",
                placeId
            )
            local res = req({ Url = url, Method = "GET" })
            if type(res) == "table" then
                return res.Body or res.body
            end
            return nil
        end)

        if okFetch and body then
            local okDecode, data = pcall(function()
                return HttpService:JSONDecode(body)
            end)
            if okDecode and type(data) == "table" and type(data.data) == "table" then
                local candidates = {}
                for _, s in ipairs(data.data) do
                    if s and s.id and s.id ~= currentJob and (s.playing or 0) < (s.maxPlayers or 1e9) then
                        table.insert(candidates, s)
                    end
                end
                if #candidates > 0 then
                    local pick = candidates[math.random(1, #candidates)]
                    precisionNotify("Server Hop", string.format("Joining %d/%d players...", pick.playing or 0, pick.maxPlayers or 0), 3)
                    found = teleportToJob(pick.id)
                end
            end
        end
    end

    if not found then
        -- Fallback: teleport to place (Roblox assigns another server)
        precisionNotify("Server Hop", "API unavailable — random hop...", 3)
        pcall(function()
            TeleportService:Teleport(placeId, lp)
        end)
    end
end

ServerHopBox:AddButton({
    Text = "Rejoin Server",
    Func = function()
        task.spawn(precisionRejoin)
    end,
})

ServerHopBox:AddButton({
    Text = "Server Hop",
    Func = function()
        task.spawn(precisionServerHop)
    end,
})

ServerHopBox:AddLabel("Rejoin = same server  ·  Hop = different server", true)

-- ============ MOBILE BUTTON ============
if Library.IsMobile then
    local CustomToggleButton = Instance.new("ImageButton")
    CustomToggleButton.Name = "CustomToggleButton"
    CustomToggleButton.BackgroundColor3 = Library.Scheme.BackgroundColor
    CustomToggleButton.BackgroundTransparency = 0
    CustomToggleButton.BorderSizePixel = 0
    CustomToggleButton.Image = "rbxassetid://74169651953690"
    CustomToggleButton.ScaleType = Enum.ScaleType.Fit
    CustomToggleButton.Size = UDim2.fromOffset(40, 40)
    CustomToggleButton.Position = UDim2.fromOffset(6, 6)
    CustomToggleButton.ZIndex = 10
    CustomToggleButton.Parent = Library.ScreenGui

    local ToggleButtonCorner = Instance.new("UICorner")
    ToggleButtonCorner.CornerRadius = UDim.new(0, Library.CornerRadius)
    ToggleButtonCorner.Parent = CustomToggleButton

    Library:AddOutline(CustomToggleButton)
    Library:MakeDraggable(CustomToggleButton, CustomToggleButton, true)

    if not table.find(Library.DraggableElements, CustomToggleButton) then
        table.insert(Library.DraggableElements, CustomToggleButton)
    end

    CustomToggleButton.InputBegan:Connect(function(Input)
        if Input.UserInputType ~= Enum.UserInputType.MouseButton1 and Input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end

        local Start = tick()
        local Changed
        Changed = Input.Changed:Connect(function()
            if Input.UserInputState ~= Enum.UserInputState.End then
                return
            end

            local IsLikelyDragging = tick() - Start > 0.35
            if not IsLikelyDragging then
                Library:Toggle()
            end

            if Changed and Changed.Connected then
                Changed:Disconnect()
                Changed = nil
            end
        end)
    end)
end

-- ============ GET WEAPONS ============
-- Get Weapons section removed

local PlayerSettingsBox = Tabs.Teleports:AddLeftGroupbox("Misc", "sliders")

PlayerSettingsBox:AddCheckbox("Noclip", {
    Text = "Noclip",
    Default = false,
    Callback = function(v)
        getgenv().SetNoclipEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("CameraNoclip", {
    Text = "Camera Noclip",
    Default = false,
    Callback = function(v)
        getgenv().SetCameraNoclipEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AntiKillPlane", {
    Text = "Anti Kill By Going Too High + Anti Fall To The Void",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiKillPlaneEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("InfiniteJump", {
    Text = "Infinite Jump",
    Default = false,
    Callback = function(v)
        getgenv().SetInfiniteJumpEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("InfiniteStamina", {
    Text = "Infinite Stamina",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.InfiniteStamina = v
    end,
})

PlayerSettingsBox:AddCheckbox("Invisible", {
    Text = "Invisible",
    Default = false,
    Callback = function(v)
        getgenv().SetInvisibleEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AntiInvisible", {
    Text = "Anti-Invisible",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiInvisibleEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("Korblox", {
    Text = "Korblox",
    Default = false,
    Callback = function(v)
        getgenv().SetKorbloxEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("Headless", {
    Text = "Headless",
    Default = false,
    Callback = function(v)
        getgenv().SetHeadlessEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AntiSit", {
    Text = "Anti Fling",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiSitEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("FenceGodMode", {
    Text = "Fence God Mode",
    Default = false,
    Callback = function(v)
        getgenv().SetFenceGodModeEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AutoReset", {
    Text = "Auto Reset",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoResetEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AutoPickup", {
    Text = "Auto Pick Up",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoPickupEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AntiRiotShield", {
    Text = "Anti Riot-Shield",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiRiotShieldEnabled(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AntiTase", {
    Text = "Anti-Tase",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiTaseEnabled(v)
    end,
})
PlayerSettingsBox:AddCheckbox("AntiArrest", {
    Text = "Anti Arrest",
    Default = false,
    Callback = function(v)
        getgenv().SetAntiArrestEnabled(v)
    end,
})
PlayerSettingsBox:AddCheckbox("AutoArrest", {
    Text = "Auto Arrest",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoArrestEnabled(v)
    end,
})

PlayerSettingsBox:AddSlider("AutoArrestRange", {
    Text = "Arrest Range",
    Default = 8,
    Min = 1,
    Max = 8,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SetAutoArrestRange(Value)
    end,
})

PlayerSettingsBox:AddCheckbox("AutoArrestHandCheck", {
    Text = "Hand Check",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoArrestHandCheck(v)
    end,
})

PlayerSettingsBox:AddCheckbox("AutoArrestCooldownBar", {
    Text = "Arrest Cooldown Bar",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoArrestCooldownBar(v)
    end,
})

PlayerSettingsBox:AddCheckbox("CameraFOVEnabled", {
    Text = "Enable Camera FOV",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.CameraFOVEnabled = v
    end,
})

PlayerSettingsBox:AddSlider("CameraFOV", {
    Text = "Camera FOV",
    Default = 70,
    Min = 30,
    Max = 120,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.CameraFOV = Value
        workspace.CurrentCamera.FieldOfView = Value
    end,
})

PlayerSettingsBox:AddSlider("SpinbotSpeed", {
    Text = "Spinbot",
    Default = 0,
    Min = 0,
    Max = 250,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SilentAimSettings.SpinbotSpeed = Value
    end,
})

PlayerSettingsBox:AddCheckbox("SpeedChanger", {
    Text = "Speed Changer",
    Default = false,
    Callback = function(v)
        getgenv().SetSpeedChangerEnabled(v)
    end,
})

PlayerSettingsBox:AddSlider("WalkSpeed", {
    Text = "Speed",
    Default = 16,
    Min = 0,
    Max = 250,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SetWalkSpeed(Value)
    end,
})

PlayerSettingsBox:AddCheckbox("KillAura", {
    Text = "Kill Aura",
    Default = false,
    Callback = function(v)
        getgenv().SetKillAuraEnabled(v)
    end,
})

PlayerSettingsBox:AddDropdown("KillAuraMode", {
    Text = "Kill Aura Mode",
    Values = { "Automatically kill", "Click to hit" },
    Default = 1,
    Multi = false,
    Callback = function(Value)
        getgenv().SetKillAuraMode(Value)
    end,
})

PlayerSettingsBox:AddSlider("KillAuraMaxTargets", {
    Text = "Max Targets",
    Default = 3,
    Min = 1,
    Max = 5,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SetKillAuraMaxTargets(Value)
    end,
})

PlayerSettingsBox:AddSlider("KillAuraRange", {
    Text = "Kill Aura Range",
    Default = 12,
    Min = 1,
    Max = 12,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SetKillAuraRange(Value)
    end,
})

-- ============ GET GUNS BUTTON ============
local GetGunsBox = Tabs.Teleports:AddRightGroupbox("Get Guns", "crosshair")
GetGunsBox:SetDescription("Click to teleport & grab guns")

GetGunsBox:AddButton({
    Text = "🔫 Get Guns",
    Func = function()
        if getgenv().GetGuns then
            getgenv().GetGuns()
        else
            Library:Notify({ Title = "Get Guns", Description = "Not loaded yet", Time = 2 })
        end
    end,
})-- ============ GET GUNS LOGIC ============
local GG_BUSY = false
local GG_GUARD_POINTS    = { Vector3.new(814, 101, 2229), Vector3.new(820, 101, 2229) }
local GG_CRIMINAL_POINTS = { Vector3.new(-939, 94, 2039), Vector3.new(-932, 94, 2039) }

getgenv().GetGuns = function()
    if GG_BUSY then
        pcall(function()
            Library:Notify({ Title = "Get Guns", Description = "Already picking up...", Time = 2 })
        end)
        return
    end

    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then
        pcall(function()
            Library:Notify({ Title = "Get Guns", Description = "Character not ready", Time = 2 })
        end)
        return
    end

    GG_BUSY = true
    local back = root.CFrame

    local function ok()
        return player.Character == char and root.Parent and hum.Health > 0
    end

    local points = (player.Team and player.Team.Name == "Criminals")
        and GG_CRIMINAL_POINTS or GG_GUARD_POINTS

    for _, p in ipairs(points) do
        if not ok() then break end
        root.CFrame = CFrame.new(p + Vector3.new(0, 3, 0))
        task.wait(0.55)
    end
    if ok() then root.CFrame = back end

    GG_BUSY = false

    pcall(function()
        Library:Notify({ Title = "Get Guns", Description = "Done", Time = 2 })
    end)
end

-- Reset busy flag when you respawn (but do NOT auto-run)
player.CharacterAdded:Connect(function()
    GG_BUSY = false
end)
 -- ============ LOOPKILL SHOP SYSTEM ============
local LoopkillBox = Tabs.Teleports:AddRightGroupbox("Loopkill Target", "crosshair")
LoopkillBox:SetDescription("Type a display name and toggle loopkill")

local loopkillActive = false
local currentLoopkillTarget = ""

LoopkillBox:AddInput("LoopkillTargetName", {
    Text = "",
    Placeholder = "Enter Display Name",
    ClearTextOnFocus = false,
    Finished = false,
})

do
    local holder = Options.LoopkillTargetName.Holder
    local box = holder and holder:FindFirstChildOfClass("TextBox")
    if box then
        box:GetPropertyChangedSignal("Text"):Connect(function()
            Options.LoopkillTargetName.Value = box.Text
        end)
    end
end

local function findplByDisplayName(name)
    if not name or name == "" then return nil end
    local q = string.lower(name)
    local partial
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            local dn, un = string.lower(p.DisplayName), string.lower(p.Name)
            if dn == q or un == q then return p end
            if not partial and (dn:sub(1, #q) == q or un:sub(1, #q) == q) then partial = p end
        end
    end
    return partial
end

local function startLoopkill(targetPlayerName)
    while loopkillActive do
        local player = findplByDisplayName(targetPlayerName)
        if not player or not player.Character then
            task.wait(1)
            continue
        end
        
        local ch = player.Character
        local targetRoot = ch:FindFirstChild('HumanoidRootPart')
        local targetHum = ch:FindFirstChildOfClass('Humanoid')
        
        if not targetRoot or not targetHum or targetHum.Health <= 0 then
            task.wait(0.5)
            continue
        end
        
        pcall(function()
            local hp = player.Character and player.Character:FindFirstChild('HumanoidRootPart') -- fixed to target locally correctly
            local localChar = game:GetService("Players").LocalPlayer.Character
            local localRoot = localChar and localChar:FindFirstChild('HumanoidRootPart')
            local localHum = localChar and localChar:FindFirstChildOfClass('Humanoid')
            
            if localRoot and localHum and targetRoot then
                localRoot.CFrame = targetRoot.CFrame * CFrame.new(0, -2.5, 0)
                localHum:ChangeState(3)
                game:GetService('ReplicatedStorage').meleeEvent:FireServer(player, 1, 1)
            end
        end)
        task.wait()
    end
end

LoopkillBox:AddCheckbox("EnableLoopkill", {
    Text = "Enable Loopkill",
    Default = false,
    Callback = function(v)
        loopkillActive = v
        if loopkillActive then
            local targetName = Options.LoopkillTargetName.Value
            if not targetName or targetName == "" then
                Library:Notify({ Title = "Loopkill", Description = "Please enter a valid display name first!", Time = 3 })
                Options.EnableLoopkill:SetValue(false)
                loopkillActive = false
                return
            end
            Library:Notify({ Title = "Loopkill", Description = "Started loopkilling: " .. targetName, Time = 3 })
            task.spawn(function()
                startLoopkill(targetName)
            end)
        else
            Library:Notify({ Title = "Loopkill", Description = "Loopkill stopped.", Time = 2 })
        end
    end,
})

-- ============ ENVIRONMENT GROUP ============
local EnvironmentBox = Tabs.Teleports:AddLeftGroupbox("Environment", "trees")

EnvironmentBox:AddLabel("World appearance settings", true)

local EnvironmentTabbox = EnvironmentBox:AddTabbox()
local EnvironmentNetworkTab = EnvironmentTabbox:AddTab(nil, "globe")
local EnvironmentCloudTab = EnvironmentTabbox:AddTab(nil, "cloud")

-- ============ WORLD GRADIENT ============
local WorldGradientEnabled = false
local DefaultAmbient = game:GetService("Lighting").Ambient
local DefaultOutdoorAmbient = game:GetService("Lighting").OutdoorAmbient
local CurrentGradientColor = Color3.fromRGB(255, 255, 255)
local CurrentOutdoorGradient = Color3.fromRGB(255, 255, 255)

EnvironmentNetworkTab:AddCheckbox("WorldGradient", {
    Text = "World Gradient",
    Default = false,
    Callback = function(v)
        WorldGradientEnabled = v
        if v then
            game:GetService("Lighting").Ambient = CurrentGradientColor
            game:GetService("Lighting").OutdoorAmbient = CurrentOutdoorGradient
        else
            game:GetService("Lighting").Ambient = DefaultAmbient
            game:GetService("Lighting").OutdoorAmbient = DefaultOutdoorAmbient
        end
    end,
})

EnvironmentNetworkTab:AddLabel("Gradient Color"):AddColorPicker("GradientColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Gradient Color",
    Text = "Gradient Color",
    Callback = function(Value)
        CurrentGradientColor = Value
        if WorldGradientEnabled then
            game:GetService("Lighting").Ambient = Value
        end
    end,
})

EnvironmentNetworkTab:AddLabel("Outdoor Gradient"):AddColorPicker("OutdoorGradient", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Outdoor Gradient",
    Text = "Outdoor Gradient",
    Callback = function(Value)
        CurrentOutdoorGradient = Value
        if WorldGradientEnabled then
            game:GetService("Lighting").OutdoorAmbient = Value
        end
    end,
})

EnvironmentNetworkTab:AddDivider()

EnvironmentNetworkTab:AddCheckbox("RemoveFog", {
    Text = "Remove Fog",
    Default = false,
    Callback = function(v)
        if v then
            game:GetService("Lighting").FogEnd = 100000
            game:GetService("Lighting").FogStart = 100000
        else
            game:GetService("Lighting").FogEnd = 5000
            game:GetService("Lighting").FogStart = 500
        end
    end,
}):AddColorPicker("FogColor", {
    Default = Color3.fromRGB(100, 100, 100),
    Title = "Fog Color",
    Text = "Fog Color",
    Callback = function(Value)
        setFogColorRGB(Value)
    end,
})

-- ============ CUSTOM SKYBOX ============
local CustomSkyboxEnabled = false
local CurrentSkybox = "None"

EnvironmentCloudTab:AddCheckbox("CustomSkybox", {
    Text = "Custom Skybox",
    Default = false,
    Callback = function(v)
        CustomSkyboxEnabled = v
        if v then
            setSkybox(CurrentSkybox)
        else
            setSkybox("None")
        end
    end,
})

EnvironmentCloudTab:AddDropdown("Skyboxes", {
    Values = {"None", "Gray Skybox", "Snow Skybox", "Cartoon Skybox", "Lince Skybox", "Red Skybox", "Slam Skybox", "Green Eyeball Skybox", "Morioh Skybox", "Rainy Skybox", "Rusk1ddski Skybox"},
    Default = "None",
    Text = "Skyboxes",
    Callback = function(Value)
        CurrentSkybox = Value
        if CustomSkyboxEnabled then
            setSkybox(Value)
        end
    end,
})

local playerOptions = {"Select a player..."}
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= player then
        table.insert(playerOptions, plr.Name)
    end
end

local viewPlayerOptions = {"Select a player..."}
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= player then
        table.insert(viewPlayerOptions, plr.Name)
    end
end

local SPECTATE_PLAYER = nil
local spectateConnection = nil

local function stopSpectate()
    if spectateConnection then
        spectateConnection:Disconnect()
        spectateConnection = nil
    end
    if player.Character then
        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            workspace.CurrentCamera.CameraSubject = humanoid
        end
    end
end

local function startSpectate(targetName)
    if spectateConnection then
        spectateConnection:Disconnect()  
        spectateConnection = nil
    end
    
    local target = Players:FindFirstChild(targetName)
    if not target or not target.Character then return end
    
    local humanoid = target.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end
    
    workspace.CurrentCamera.CameraSubject = humanoid
    spectateConnection = RunService.RenderStepped:Connect(function()
        if target and target.Character then
            local hum = target.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                workspace.CurrentCamera.CameraSubject = hum
            end
        end
    end)
end

-- ============ AIMBOT TAB ============
local AimbotLeftBox = Tabs.Aimbot:AddLeftGroupbox("Aim Settings", "crosshair")

AimbotLeftBox:AddCheckbox("SilentAim", {
    Text = "Silent Aim",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.Enabled = v
    end,
})

AimbotLeftBox:AddCheckbox("Autoshoot", {
    Text = "Autoshoot",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.Autoshoot = v
    end,
})

AimbotLeftBox:AddCheckbox("WallCheck", {
    Text = "Wall Check",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.VisibleCheck = v
    end,
})

AimbotLeftBox:AddCheckbox("TeamCheck", {
    Text = "Team Check",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.TeamCheck = v
    end,
})

AimbotLeftBox:AddCheckbox("FriendCheck", {
    Text = "Friend Check",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.FriendCheck = v
    end,
})

AimbotLeftBox:AddCheckbox("ForceFieldCheck", {
    Text = "ForceField Check",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.ForceFieldCheck = v
    end,
})


AimbotLeftBox:AddDivider()

AimbotLeftBox:AddDropdown("TargetTeams", {
    Values = {"Inmates", "Guards", "Criminals"},
    Multi = true,
    Text = "Target Teams",
    Callback = function(Value)
        getgenv().SilentAimSettings.TargetTeams = Value or {}
    end,
})

Options.TargetTeams:SetValue({ Inmates = false, Guards = false, Criminals = false })

-- ============ TARGET MODE ============
local lastTargetModeSelection = { ["Manual"] = true }
local updateInProgress = false

AimbotLeftBox:AddDropdown("TargetMode", {
    Values = {"Manual", "🔗 Trespass", "💢 Hostile"},
    Multi = true,
    Default = { ["Manual"] = true },
    Text = "Target Mode",
    Callback = function(Value)
        if updateInProgress then return end
        updateInProgress = true
        
        task.defer(function()
            Value = Value or {}

            local wasManual = lastTargetModeSelection["Manual"]
            local isManual = Value["Manual"]
            local isTrespass = Value["🔗 Trespass"]
            local isHostile = Value["💢 Hostile"]

            local manualJustSelected = isManual and not wasManual

            local finalValue = {}

            if manualJustSelected then
                finalValue = { ["Manual"] = true }
            elseif isTrespass or isHostile then
                if isTrespass then finalValue["🔗 Trespass"] = true end
                if isHostile then finalValue["💢 Hostile"] = true end
            else
                finalValue = { ["Manual"] = true }
            end

            lastTargetModeSelection = finalValue

            getgenv().SilentAimSettings.TrespassCheck = finalValue["🔗 Trespass"] == true
            getgenv().SilentAimSettings.HostileCheck = finalValue["💢 Hostile"] == true

            Options.TargetMode:SetValue(finalValue)
            updateInProgress = false
        end)
    end,
})

local targetOptions = {}
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= player then
        table.insert(targetOptions, plr.Name)
    end
end

AimbotLeftBox:AddDropdown("AimMode", {
    Values = {"FOV", "Distance"},
    Default = "FOV",
    Text = "Targeting Mode",
    Callback = function(Value)
        getgenv().SilentAimSettings.AimMode = Value
    end,
})

AimbotLeftBox:AddDropdown("TargetPart", {
    Values = {"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart", "Random"},
    Default = "HumanoidRootPart",
    Text = "Target Part",
    Callback = function(Value)
        getgenv().SilentAimSettings.TargetPart = Value
    end,
})

-- ============ HITBOX EXPANDER ============
local HitboxExpanderBox = Tabs.Aimbot:AddLeftGroupbox("Hitbox Expander", "maximize-2")
HitboxExpanderBox:SetDescription("Enlarges player hitboxes")

HitboxExpanderBox:AddCheckbox("EnableHitboxExpander", {
    Text = "Enable Hitbox Expander",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.HitboxExpanderEnabled = v
    end,
})

HitboxExpanderBox:AddCheckbox("HitboxTeamCheck", {
    Text = "Team Check",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.HitboxTeamCheck = v
    end,
})

HitboxExpanderBox:AddSlider("HitboxSize", {
    Text = "Hitbox Size",
    Default = 1,
    Min = 1,
    Max = 15,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.HitboxSize = Value
    end,
})

HitboxExpanderBox:AddSlider("HitboxTransparency", {
    Text = "Hitbox Transparency",
    Default = 0.5,
    Min = 0,
    Max = 1,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SilentAimSettings.HitboxTransparency = Value
    end,
})

HitboxExpanderBox:AddDropdown("HitboxShape", {
    Values = {"Box", "Ball"},
    Default = "Box",
    Text = "Hitbox Shape",
    Callback = function(Value)
        getgenv().SilentAimSettings.HitboxShape = Value
    end,
})

-- ============ COMBAT EXTRAS ============
local CombatExtrasBox = Tabs.Aimbot:AddLeftGroupbox("Combat", "sword")

CombatExtrasBox:AddCheckbox("CarShield", {
    Text = "Car Shield",
    Default = false,
    Callback = function(v)
        getgenv().SetCarShieldEnabled(v)
    end,
})

-- ============ AIMBOT SLIDERS ============
local AimbotMidBox = Tabs.Aimbot:AddLeftGroupbox("Smoothing & Accuracy", "target")

AimbotMidBox:AddSlider("SilentAimRange", {
    Text = "Silent Aim Range",
    Default = 500,
    Min = 30,
    Max = 2000,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.SilentAimRange = Value
    end,
})

AimbotMidBox:AddSlider("Smoothing", {
    Text = "Smoothing",
    Default = 0,
    Min = 0,
    Max = 1,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SilentAimSettings.Smoothing = Value
    end,
})

AimbotMidBox:AddSlider("HitChance", {
    Text = "Hit Chance",
    Default = 100,
    Min = 0,
    Max = 100,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SilentAimSettings.HitChance = Value
    end,
})

-- ============ FOV SECTION ============
local FOVBox = Tabs.Aimbot:AddRightGroupbox("Settings", "settings")

local FOVIconTabbox = FOVBox:AddTabbox()
local FOVEyeTab = FOVIconTabbox:AddTab(nil, "scan-eye")
local FOVUsersTab = FOVIconTabbox:AddTab(nil, "users")

FOVEyeTab:AddCheckbox("HideFOV", {
    Text = "Show FOV Circle",
    Default = false,
    Callback = function(v)
        toggleFOVCircle(v)
    end,
}):AddColorPicker("FOVColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "FOV Color",
    Text = "FOV Color",
    Callback = function(Value)
        setFOVColorRGB(Value)
    end,
})

FOVEyeTab:AddSlider("FOVSize", {
    Text = "FOV Circle Radius",
    Default = 100,
    Min = 30,
    Max = 500,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.FOVRadius = Value
    end,
})

FOVUsersTab:AddDropdown("TargetOn", {
    Values = targetOptions,
    Default = 1,
    Text = "Target On",
    Multi = true,
    AllowNull = true,
    Callback = function(Value)
        local list = {}
        for name, selected in pairs(Value or {}) do
            if selected then
                table.insert(list, name)
            end
        end
        getgenv().SilentAimSettings.TargetOnPlayer = list
    end,
})

FOVUsersTab:AddButton({
    Text = "Reset Target",
    Func = function()
        getgenv().SilentAimSettings.TargetOnPlayer = {}
        local newOptions = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                table.insert(newOptions, plr.Name)
            end
        end
        Options.TargetOn:SetValues(newOptions)
        Options.TargetOn:SetValue({})
    end,
})

FOVUsersTab:AddDropdown("IgnoreTarget", {
    Values = targetOptions,
    Default = 1,
    Text = "Ignore Target",
    Multi = true,
    AllowNull = true,
    Callback = function(Value)
        local list = {}
        for name, selected in pairs(Value or {}) do
            if selected then
                table.insert(list, name)
            end
        end
        getgenv().SilentAimSettings.IgnoreTargets = list
    end,
})

FOVUsersTab:AddButton({
    Text = "Reset Ignore List",
    Func = function()
        getgenv().SilentAimSettings.IgnoreTargets = {}
        local newOptions = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                table.insert(newOptions, plr.Name)
            end
        end
        Options.IgnoreTarget:SetValues(newOptions)
        Options.IgnoreTarget:SetValue({})
    end,
})

-- ============ FAST SWITCH BUTTON ============
local FastSwitchOnColor = Color3.fromRGB(150, 199, 150)

local FastSwitchButton = Instance.new("TextButton")
FastSwitchButton.Name = "FastSwitchButton"
FastSwitchButton.AutoButtonColor = false
FastSwitchButton.BackgroundColor3 = Library.Scheme.MainColor
FastSwitchButton.Position = UDim2.fromOffset(6, 52)
FastSwitchButton.Size = UDim2.fromOffset(130, 32)
FastSwitchButton.Text = "Fast Switch: OFF"
FastSwitchButton.TextColor3 = Library.Scheme.FontColor
FastSwitchButton.Font = Enum.Font.Gotham
FastSwitchButton.TextSize = 14
FastSwitchButton.ZIndex = 10
FastSwitchButton.Visible = false
FastSwitchButton.Parent = Library.ScreenGui

local FastSwitchButtonCorner = Instance.new("UICorner")
FastSwitchButtonCorner.CornerRadius = UDim.new(0, Library.CornerRadius)
FastSwitchButtonCorner.Parent = FastSwitchButton
table.insert(Library.Corners, FastSwitchButtonCorner)

Library:AddOutline(FastSwitchButton)
Library:MakeDraggable(FastSwitchButton, FastSwitchButton, true)

if not table.find(Library.DraggableElements, FastSwitchButton) then
    table.insert(Library.DraggableElements, FastSwitchButton)
end

local function updateFastSwitchButtonVisual()
    local enabled = getgenv().SilentAimSettings.GunSwitchEnabled
    FastSwitchButton.Text = enabled and "Fast Switch: ON" or "Fast Switch: OFF"

    if enabled then
        FastSwitchButton.BackgroundColor3 = FastSwitchOnColor
        Library:AddToRegistry(FastSwitchButton, { TextColor3 = "FontColor" })
    else
        FastSwitchButton.BackgroundColor3 = Library.Scheme.MainColor
        Library:AddToRegistry(FastSwitchButton, {
            BackgroundColor3 = "MainColor",
            TextColor3 = "FontColor",
        })
    end
end

local FastSwitchLockedPosition = nil
local FastSwitchPositionConnection = nil

local function setFastSwitchLocked(locked)
    if locked then
        FastSwitchLockedPosition = FastSwitchButton.Position
        if not FastSwitchPositionConnection then
            FastSwitchPositionConnection = FastSwitchButton:GetPropertyChangedSignal("Position"):Connect(function()
                if FastSwitchLockedPosition then
                    FastSwitchButton.Position = FastSwitchLockedPosition
                end
            end)
        end
    else
        if FastSwitchPositionConnection then
            FastSwitchPositionConnection:Disconnect()
            FastSwitchPositionConnection = nil
        end
        FastSwitchLockedPosition = nil
    end
end

local FASTSWITCH_CLICK_THRESHOLD = 0.35
local FastSwitchHoldMode = false

FastSwitchButton.InputBegan:Connect(function(Input)
    if Input.UserInputType ~= Enum.UserInputType.MouseButton1 and Input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    if FastSwitchHoldMode then
        getgenv().ToggleGunSwitch(true)
        updateFastSwitchButtonVisual()

        local Changed
        Changed = Input.Changed:Connect(function()
            if Input.UserInputState ~= Enum.UserInputState.End and Input.UserInputState ~= Enum.UserInputState.Cancel then
                return
            end

            getgenv().ToggleGunSwitch(false)
            updateFastSwitchButtonVisual()

            if Changed and Changed.Connected then
                Changed:Disconnect()
                Changed = nil
            end
        end)
        return
    end

    local Start = tick()
    local Changed
    Changed = Input.Changed:Connect(function()
        if Input.UserInputState ~= Enum.UserInputState.End then
            return
        end

        local IsLikelyDragging = tick() - Start > FASTSWITCH_CLICK_THRESHOLD
        if not IsLikelyDragging then
            local newState = not getgenv().SilentAimSettings.GunSwitchEnabled
            getgenv().ToggleGunSwitch(newState)
            updateFastSwitchButtonVisual()
        end

        if Changed and Changed.Connected then
            Changed:Disconnect()
            Changed = nil
        end
    end)
end)

-- ============ VEHICLE FLY BUTTON ============
local VehicleFlyOnColor = Color3.fromRGB(150, 199, 150)

local VehicleFlyButton = Instance.new("TextButton")
VehicleFlyButton.Name = "VehicleFlyButton"
VehicleFlyButton.AutoButtonColor = false
VehicleFlyButton.BackgroundColor3 = Library.Scheme.MainColor
VehicleFlyButton.Position = UDim2.fromOffset(6, 90)
VehicleFlyButton.Size = UDim2.fromOffset(130, 32)
VehicleFlyButton.Text = "Vehicle Fly: OFF"
VehicleFlyButton.TextColor3 = Library.Scheme.FontColor
VehicleFlyButton.Font = Enum.Font.Gotham
VehicleFlyButton.TextSize = 14
VehicleFlyButton.ZIndex = 10
VehicleFlyButton.Visible = false
VehicleFlyButton.Parent = Library.ScreenGui

local VehicleFlyButtonCorner = Instance.new("UICorner")
VehicleFlyButtonCorner.CornerRadius = UDim.new(0, Library.CornerRadius)
VehicleFlyButtonCorner.Parent = VehicleFlyButton
table.insert(Library.Corners, VehicleFlyButtonCorner)

Library:AddOutline(VehicleFlyButton)
Library:MakeDraggable(VehicleFlyButton, VehicleFlyButton, true)

if not table.find(Library.DraggableElements, VehicleFlyButton) then
    table.insert(Library.DraggableElements, VehicleFlyButton)
end

local function updateVehicleFlyButtonVisual()
    local enabled = getgenv().SilentAimSettings.VehicleFlyEnabled
    VehicleFlyButton.Text = enabled and "Vehicle Fly: ON" or "Vehicle Fly: OFF"

    if enabled then
        VehicleFlyButton.BackgroundColor3 = VehicleFlyOnColor
        Library:AddToRegistry(VehicleFlyButton, { TextColor3 = "FontColor" })
    else
        VehicleFlyButton.BackgroundColor3 = Library.Scheme.MainColor
        Library:AddToRegistry(VehicleFlyButton, {
            BackgroundColor3 = "MainColor",
            TextColor3 = "FontColor",
        })
    end
end

local function toggleVehicleFly(newState)
    getgenv().SilentAimSettings.VehicleFlyEnabled = newState
    updateVehicleFlyButtonVisual()
end

local VEHICLEFLY_CLICK_THRESHOLD = 0.35

VehicleFlyButton.InputBegan:Connect(function(Input)
    if Input.UserInputType ~= Enum.UserInputType.MouseButton1 and Input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    local Start = tick()
    local Changed
    Changed = Input.Changed:Connect(function()
        if Input.UserInputState ~= Enum.UserInputState.End then
            return
        end

        local IsLikelyDragging = tick() - Start > VEHICLEFLY_CLICK_THRESHOLD
        if not IsLikelyDragging then
            toggleVehicleFly(not getgenv().SilentAimSettings.VehicleFlyEnabled)
        end

        if Changed and Changed.Connected then
            Changed:Disconnect()
            Changed = nil
        end
    end)
end)

updateVehicleFlyButtonVisual()

task.spawn(function()
    while true do
        task.wait(0.1)
        updateVehicleFlyButtonVisual()
    end
end)

local VehicleFlyLockedPosition = nil
local VehicleFlyPositionConnection = nil

local function setVehicleFlyLocked(locked)
    if locked then
        VehicleFlyLockedPosition = VehicleFlyButton.Position
        if not VehicleFlyPositionConnection then
            VehicleFlyPositionConnection = VehicleFlyButton:GetPropertyChangedSignal("Position"):Connect(function()
                if VehicleFlyLockedPosition then
                    VehicleFlyButton.Position = VehicleFlyLockedPosition
                end
            end)
        end
    else
        if VehicleFlyPositionConnection then
            VehicleFlyPositionConnection:Disconnect()
            VehicleFlyPositionConnection = nil
        end
        VehicleFlyLockedPosition = nil
    end
end

-- ============ GUN SWITCHER ============
local GunSwitcherBox = Tabs.Aimbot:AddRightGroupbox("Gun Switcher", "repeat")

GunSwitcherBox:AddDropdown("SelectGunsToSwitch", {
    Values = {"M9", "Revolver", "MP5", "AK-47", "M4A1", "FAL", "Remington 870", "M700"},
    Multi = true,
    Text = "Select Guns to Switch",
    Callback = function(Value)
        local list = {}
        for name, selected in pairs(Value or {}) do
            if selected then
                table.insert(list, name)
            end
        end
        getgenv().SilentAimSettings.GunSwitchList = list
    end,
})

GunSwitcherBox:AddSlider("SwitchDelay", {
    Text = "Switch Delay",
    Default = 0.001,
    Min = 0.001,
    Max = 1,
    Rounding = 2,
    Callback = function(Value)
        getgenv().SilentAimSettings.GunSwitchDelay = Value
    end,
})

GunSwitcherBox:AddDivider()

GunSwitcherBox:AddCheckbox("ShowGunSwitchButton", {
    Text = "Show Fast Switch Button",
    Default = false,
    Callback = function(v)
        FastSwitchButton.Visible = v
    end,
})

GunSwitcherBox:AddCheckbox("LockFastSwitchButton", {
    Text = "Lock Fast Switch Button",
    Default = false,
    Callback = function(v)
        setFastSwitchLocked(v)
    end,
})

GunSwitcherBox:AddCheckbox("HoldFastSwitchButton", {
    Text = "Hold Fast Switch Button to Enable",
    Default = false,
    Callback = function(v)
        FastSwitchHoldMode = v

        if getgenv().SilentAimSettings.GunSwitchEnabled then
            getgenv().ToggleGunSwitch(false)
            updateFastSwitchButtonVisual()
        end
    end,
})

GunSwitcherBox:AddCheckbox("CycleAllWeapons", {
    Text = "Cycle All Weapons",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.GunSwitchCycleAll = v
    end,
})

GunSwitcherBox:AddLabel("Fast Switch Keybind"):AddKeyPicker("FastSwitchKeybind", {
    Default = "None",
    NoUI = false,
    Text = "Fast Switch Keybind",
    Callback = function()
        local newState = not getgenv().SilentAimSettings.GunSwitchEnabled
        getgenv().ToggleGunSwitch(newState)
        updateFastSwitchButtonVisual()
    end,
})

task.spawn(function()
    while true do
        task.wait(0.1)
        local keyValue = Options.FastSwitchKeybind.Value
        getgenv().SilentAimSettings.FastSwitchKeyCode = keyValue
    end
end)

-- ============ WEAPON MODIFICATIONS ============
local WeaponModBox = Tabs.Aimbot:AddRightGroupbox("Weapon Mod", "sword")
local WeaponModsTabbox = WeaponModBox:AddTabbox()

local GunModTab = WeaponModsTabbox:AddTab(nil, "wrench")

GunModTab:AddCheckbox("WeaponMod", {
    Text = "Weapon Mod",
    Default = false,
    Callback = function(v)
        getgenv().SetGunModEnabled(v)
    end,
})

GunModTab:AddDivider()

GunModTab:AddCheckbox("AutoFire", {
    Text = "Auto Fire",
    Default = false,
    Callback = function(v)
        getgenv().SetGunModAutoFire(v)
    end,
})

GunModTab:AddCheckbox("FastFirerate", {
    Text = "Fast Firerate",
    Default = false,
    Callback = function(v)
        getgenv().SetGunModFastFirerate(v)
    end,
})

GunModTab:AddCheckbox("ExcludeRemingtonFire", {
    Text = "Exclude Remington Fire Rate",
    Default = true,
    Callback = function(v)
        if getgenv().SetExcludeRemingtonFire then
            getgenv().SetExcludeRemingtonFire(v)
        end
    end,
})

GunModTab:AddCheckbox("AutoReload", {
    Text = "Auto Reload",
    Default = false,
    Callback = function(v)
        getgenv().SetAutoReloadEnabled(v)
    end,
})

GunModTab:AddDivider("Custom Values")

GunModTab:AddSlider("FireRateValue", {
    Text = "Fire Rate",
    Default = 0.001,
    Min = 0.001,
    Max = 0.1,
    Rounding = 2,
    Callback = function(Value)
        getgenv().SetGunModFireRate(Value)
    end,
})

local ChainTab = WeaponModsTabbox:AddTab(nil, "cable")

ChainTab:AddCheckbox("CustomBulletColor", {
    Text = "Custom Bullet Color",
    Default = false,
    Callback = function(v)
        setCustomBulletColorEnabled(v)
    end,
})

ChainTab:AddDivider()

ChainTab:AddLabel("Bullet Color"):AddColorPicker("BulletColor", {
    Default = Color3.fromRGB(255, 255, 0),
    Title = "Bullet Color",
    Text = "Bullet Color",
    Callback = function(Value)
        setBulletColorRGB(Value)
    end,
})

local PaintTab = WeaponModsTabbox:AddTab(nil, "paintbrush")
PaintTab:AddCheckbox("EnableWeaponColor", {
    Text = "Enable Weapon Color",
    Default = false,
    Callback = function(v)
        getgenv().SetWeaponColorEnabled(v)
    end,
}):AddColorPicker("WeaponColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Weapon Color",
    Text = "Weapon Color",
    Callback = function(Value)
        getgenv().SetWeaponColorRGB(Value)
    end,
})

PaintTab:AddCheckbox("EnableWeaponTexture", {
    Text = "Enable Weapon Texture",
    Default = false,
    Callback = function(v)
        getgenv().SetWeaponTextureEnabled(v)
    end,
})

PaintTab:AddDivider()

PaintTab:AddSlider("WeaponTransparency", {
    Text = "Weapon Transparency",
    Default = 0,
    Min = 0,
    Max = 1,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SetWeaponTransparency(Value)
    end,
})

PaintTab:AddDropdown("WeaponMaterial", {
    Values = {"ForceField", "SmoothPlastic", "DiamondPlate", "Metal", "Marble", "Neon"},
    Default = "SmoothPlastic",
    Text = "Weapon Material",
    Callback = function(Value)
        getgenv().SetWeaponMaterial(Value)
    end,
})

PaintTab:AddDropdown("WeaponTexture", {
    Values = {
        "Matrix",
        "Blue Void",
        "Classic blue White",
        "Green and Black",
        "White",
        "Blue sky's with White Guns",
        "Water Skin",
        "Aurora",
        "Epic White",
        "Pink White",
        "Blue Stars",
    },
    Default = "Matrix",
    Text = "Weapon Texture",
    Callback = function(Value)
        getgenv().SetWeaponTexture(Value)
    end,
})

PaintTab:AddLabel("Credits to goathanos", true)

local SoundTab = WeaponModsTabbox:AddTab(nil, "volume-2")
local NotifyTab = WeaponModsTabbox:AddTab(nil, "bell")

SoundTab:AddDropdown("WeaponSoundPack", {
    Values = {"None", "Silenced Shot", "Bubble Shot", "Laser Shot", "Dart Gun", "Energy Shot", "Neverlose"},
    Default = "None",
    Text = "Custom Shot Sound",
    Callback = function(Value)
        getgenv().SetWeaponSoundPack(Value)
    end,
})

SoundTab:AddDivider()

SoundTab:AddCheckbox("CustomKillSound", {
    Text = "Custom Kill Sound",
    Default = false,
    Callback = function(v)
        getgenv().SetCustomKillSoundEnabled(v)
    end,
})

SoundTab:AddCheckbox("CustomHitSound", {
    Text = "Custom Hit Sound",
    Default = false,
    Callback = function(v)
        getgenv().SetCustomHitSoundEnabled(v)
    end,
})

SoundTab:AddDivider()

SoundTab:AddDropdown("KillSound", {
    Values = {
        "Fahhh",
        "Epic Kill 1",
        "Epic Kill 2",
        "Laugh",
        "Cat Laughing Meme",
        "Goofy Laugh",
        "PVZ Laugh",
        "CoD Kaboom",
        "You are a Idiot",
        "Creepy Bell",
        "Vine Boom",
        "RDR2 Low Honor",
        "Get Out",
        "Diahrrea Sound",
        "Goku Prowler",
        "iPhone Ding",
        "Bark Fart",
        "Enrique",
        "Fatality 2",
    },
    Default = 1,
    Text = "Kill Sound",
    Callback = function(Value)
        getgenv().SetKillSound(Value)
    end,
})

SoundTab:AddDropdown("HitSound", {
    Values = {
        "TF2 Hit",
        "Metal Bat Hit",
        "Neverlose",
        "Minecraft Hit 1",
        "Minecraft Hit 2",
        "MLG Hit",
        "Fahhh Hit",
        "Xbox Live Notification",
        "Rust",
        "Fatality",
        "Skeet",
        "Pick",
        "Creepy Bell",
    },
    Default = 1,
    Text = "Hit Sound",
    Callback = function(Value)
        getgenv().SetHitSound(Value)
    end,
})

NotifyTab:AddLabel("Effects")

NotifyTab:AddCheckbox("ColorScreenKillEffect", {
    Text = "Color Screen Kill Effect",
    Default = false,
    Callback = function(v)
        getgenv().SetKillEffectEnabled(v)
    end,
}):AddColorPicker("ColorScreenKillEffectColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Kill Effect Color",
    Text = "Kill Effect Color",
    Callback = function(Value)
        getgenv().SetKillEffectColor(Value)
    end,
})

NotifyTab:AddSlider("ColorEffectFadeDuration", {
    Text = "Color Effect Fade Duration",
    Default = 0.25,
    Min = 0.05,
    Max = 1,
    Rounding = 2,
    Callback = function(Value)
        getgenv().SetKillEffectFadeDuration(Value)
    end,
})

NotifyTab:AddDivider("Logs")

NotifyTab:AddCheckbox("KillLogs", {
    Text = "Kill Logs",
    Default = false,
    Callback = function(v)
        getgenv().SetKillLogsEnabled(v)
    end,
})

NotifyTab:AddCheckbox("HitLogs", {
    Text = "Hit Logs",
    Default = false,
    Callback = function(v)
        getgenv().SetHitLogsEnabled(v)
    end,
})

-- ============ VISUALS TAB ============
local VisualsLeftBox = Tabs.Visuals:AddLeftGroupbox("Highlight ESP", "eye")

VisualsLeftBox:AddCheckbox("ESP", {
    Text = "Highlight ESP",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.ESPEnabled = v
        updateESP()
    end,
})

VisualsLeftBox:AddLabel("Target Highlight Color"):AddColorPicker("ESPTargetColor", {
    Default = Color3.fromRGB(255, 182, 255),
    Title = "ESP Target Color",
    Text = "Target Highlight Color",
    Callback = function(Value)
        setESPTargetColorRGB(Value)
    end,
})

local NameESPBox = Tabs.Visuals:AddLeftGroupbox("Name ESP", "type-outline")

NameESPBox:AddCheckbox("EnableNameESP", {
    Text = "Enable Name ESP",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.ESPNamesEnabled = v
        updateESP()
    end,
})

NameESPBox:AddCheckbox("EnableTargetNameESP", {
    Text = "Enable Target ESP Name",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.ESPTargetNameEnabled = v
    end,
})

NameESPBox:AddLabel("Text Color"):AddColorPicker("ESPTextColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Text Color",
    Text = "Text Color",
    Callback = function(Value)
        setESPTextColor(Value)
    end,
})

NameESPBox:AddLabel("Target Text Color"):AddColorPicker("ESPTargetTextColor", {
    Default = Color3.fromRGB(255, 182, 255),
    Title = "Target Text Color",
    Text = "Target Text Color",
    Callback = function(Value)
        setESPTargetTextColor(Value)
    end,
})

NameESPBox:AddDivider()

NameESPBox:AddSlider("NameESPTextSize", {
    Text = "Name ESP Text Size",
    Default = 12,
    Min = 0,
    Max = 24,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.ESPNameTextSize = Value
    end,
})

NameESPBox:AddSlider("TargetNameESPTextSize", {
    Text = "Target Name ESP Text Size",
    Default = 12,
    Min = 0,
    Max = 24,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.ESPTargetNameTextSize = Value
    end,
})

NameESPBox:AddDivider()

NameESPBox:AddInput("TargetCustomText", {
    Text = "",
    Placeholder = "Target",
    ClearTextOnFocus = false,
    Finished = false,
})

do
    local holder = Options.TargetCustomText.Holder
    local box = holder and holder:FindFirstChildOfClass("TextBox")
    if box then
        box:GetPropertyChangedSignal("Text"):Connect(function()
            Options.TargetCustomText.Value = box.Text
        end)
    end
end

NameESPBox:AddButton({
    Text = "Reset",
    Func = function()
        Options.TargetCustomText:SetValue("")
        getgenv().SetTargetCustomText("Target")
    end,
})

NameESPBox:AddButton({
    Text = "Apply",
    Func = function()
        local text = Options.TargetCustomText.Value
        if not text or text == "" then
            text = "Target"
        end
        getgenv().SetTargetCustomText(text)
    end,
})

-- ============ TRACER ESP SECTION ============
local TracerBox = Tabs.Visuals:AddRightGroupbox("Tracer ESP", "zap")

TracerBox:AddCheckbox("TracerESP", {
    Text = "Tracer ESP",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.TracerESPEnabled = v
    end,
})

TracerBox:AddSlider("TracerThickness", {
    Text = "Tracer Thickness",
    Default = 0.2,
    Min = 0.1,
    Max = 1.5,
    Rounding = 1,
    Callback = function(Value)
        getgenv().SilentAimSettings.TracerThickness = Value
    end,
})

TracerBox:AddCheckbox("TracerTargetOnly", {
    Text = "Target Only",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.TracerTargetOnly = v
    end,
})

TracerBox:AddLabel("Target Tracer Color"):AddColorPicker("TracerColor", {
    Default = Color3.fromRGB(255, 182, 255),
    Title = "Target Tracer Color",
    Text = "Target Tracer Color",
    Callback = function(Value)
        setTracerColorRGB(Value)
    end,
})

local C4ESPBox = Tabs.Visuals:AddRightGroupbox("C4 ESP", "flame")
C4ESPBox:AddCheckbox("EnableC4ESP", {
    Text = "Enable C4 ESP",
    Default = false,
    Callback = function(v)
        if getgenv().SetC4ESPEnabled then
            getgenv().SetC4ESPEnabled(v)
        end
    end,
})
C4ESPBox:AddCheckbox("C4ESPNames", {
    Text = "Show Names",
    Default = true,
    Callback = function(v)
        if getgenv().SetC4ESPShowNames then
            getgenv().SetC4ESPShowNames(v)
        end
    end,
})
C4ESPBox:AddCheckbox("C4ESPDistance", {
    Text = "Show Distance",
    Default = true,
    Callback = function(v)
        if getgenv().SetC4ESPShowDistance then
            getgenv().SetC4ESPShowDistance(v)
        end
    end,
})
C4ESPBox:AddCheckbox("C4ESPBox", {
    Text = "Show Highlight",
    Default = true,
    Callback = function(v)
        if getgenv().SetC4ESPShowBox then
            getgenv().SetC4ESPShowBox(v)
        end
    end,
})
C4ESPBox:AddLabel("C4 Color"):AddColorPicker("C4ESPColor", {
    Default = Color3.fromRGB(255, 80, 60),
    Title = "C4 Color",
    Text = "C4 Color",
    Callback = function(Value)
        if getgenv().SetC4ESPColor then
            getgenv().SetC4ESPColor(Value)
        end
    end,
})
C4ESPBox:AddSlider("C4ESPRange", {
    Text = "Max Distance",
    Default = 5000,
    Min = 500,
    Max = 5000,
    Rounding = 0,
    Callback = function(Value)
        if getgenv().SetC4ESPDistance then
            getgenv().SetC4ESPDistance(Value)
        end
    end,
})

-- ============ COLOR PICKER SCREEN CLAMP FIX ============
local function ClampColorPickerToScreen(OptionIdx)
    local CP = Options[OptionIdx]
    if not CP or not CP.ColorMenu then return end

    local ColorMenu = CP.ColorMenu
    local OriginalOpen = ColorMenu.Open

    ColorMenu.Open = function(self, ...)
        OriginalOpen(self, ...)

        task.defer(function()
            local Camera = workspace.CurrentCamera
            if not Camera then return end

            local ViewportSize = Camera.ViewportSize
            local MenuSize = self.Menu.AbsoluteSize
            local Margin = 8

            local CurrentPos = self.Menu.Position
            local X = CurrentPos.X.Offset
            local Y = CurrentPos.Y.Offset

            local MaxX = math.max(Margin, ViewportSize.X - MenuSize.X - Margin)
            local MaxY = math.max(Margin, ViewportSize.Y - MenuSize.Y - Margin)

            X = math.clamp(X, Margin, MaxX)
            Y = math.clamp(Y, Margin, MaxY)

            self.Menu.Position = UDim2.fromOffset(X, Y)
        end)
    end
end

ClampColorPickerToScreen("FOVColor")
ClampColorPickerToScreen("ESPTargetColor")
ClampColorPickerToScreen("FogColor")
ClampColorPickerToScreen("TracerColor")
ClampColorPickerToScreen("BulletColor")
ClampColorPickerToScreen("WeaponColor")
ClampColorPickerToScreen("ColorScreenKillEffectColor")
ClampColorPickerToScreen("ESPTextColor")
ClampColorPickerToScreen("ESPTargetTextColor")

-- ============ TELEPORTS TAB ============
local TeleportsBox = Tabs.Teleports:AddRightGroupbox("Teleports", "map-pin")
local TeleportsTabbox = TeleportsBox:AddTabbox()
local LocationsTab = TeleportsTabbox:AddTab(nil, "map-pin")
local TeleportPlayerTab = TeleportsTabbox:AddTab(nil, "users")

local teleports = {
    {"Cafeteria", Vector3.new(868, 100, 2263)},
    {"Yard", Vector3.new(714, 98, 2519)},
    {"Entrance", Vector3.new(663, 100, 2314)},
    {"Secret Room", Vector3.new(728, 100, 2316)},
    {"Inside the Prison", Vector3.new(864, 100, 2406)},
    {"Guardtower", Vector3.new(840, 122, 2593)},
    {"Guardtower 2", Vector3.new(840, 122, 2067)},
    {"Police Room", Vector3.new(850, 100, 2274)},
    {"Police Room 2", Vector3.new(793, 101, 2246)},
    {"Frontwall", Vector3.new(510, 122, 2328)},
    {"Armory", Vector3.new(804, 108, 2257)},
    {"Containers", Vector3.new(254, 73, 2359)},
    {"Sniper Building", Vector3.new(-354, 114, 1991)},
    {"Criminal Base", Vector3.new(-984, 96, 2079)},
}

for _, tp in ipairs(teleports) do
    LocationsTab:AddButton({
        Text = tp[1],
        Func = function()
            local c = player.Character
            if c and c:FindFirstChild("HumanoidRootPart") then
                c.HumanoidRootPart.CFrame = CFrame.new(tp[2])
            end
        end,
    })
end

TeleportPlayerTab:AddDivider("Teleport to Player")

TeleportPlayerTab:AddDropdown("TeleportPlayer", {
    Values = playerOptions,
    Default = 1,
    Text = "Teleport to Player",
    Callback = function(Value)
        if not Value or Value == "Select a player..." then return end
        local target = Players:FindFirstChild(Value)
        if target and target.Character then
            local hrp = target.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local c = player.Character
                if c and c:FindFirstChild("HumanoidRootPart") then
                    c.HumanoidRootPart.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 3, 0))
                end
            end
        end
    end,
})

TeleportPlayerTab:AddButton({
    Text = "Update Players List",
    Func = function()
        local options = {"Select a player..."}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                table.insert(options, plr.Name)
            end
        end
        Options.TeleportPlayer:SetValues(options)
    end,
})

TeleportPlayerTab:AddDivider("View Player")

TeleportPlayerTab:AddDropdown("ViewPlayer", {
    Values = viewPlayerOptions,
    Default = 1,
    Text = "View Player",
    Callback = function(Value)
        if not Value or Value == "Select a player..." then
            SPECTATE_PLAYER = nil
            stopSpectate()
            return
        end
        SPECTATE_PLAYER = Value
        startSpectate(Value)  
    end,
})

TeleportPlayerTab:AddButton({
    Text = "Update Players List",
    Func = function()
        local options = {"Select a player..."}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                table.insert(options, plr.Name)
            end
        end
        SPECTATE_PLAYER = nil
        stopSpectate()
        Options.ViewPlayer:SetValues(options)
    end,
})

-- ============ VEHICLE MOD ============
local VehicleModBox = Tabs.Teleports:AddRightGroupbox("Vehicle Mod", "car")
VehicleModBox:SetDescription("Vehicle Modifications")
local VehicleModsTabbox = VehicleModBox:AddTabbox()

local VehicleFlyTab = VehicleModsTabbox:AddTab(nil, "wind")
local VehicleSpeedTab = VehicleModsTabbox:AddTab(nil, "zap")
local VehicleCustomTab = VehicleModsTabbox:AddTab(nil, "car")

VehicleFlyTab:AddCheckbox("EnableVehicleFly", {
    Text = "Enable Vehicle Fly",
    Default = false,
    Callback = function(v)
        toggleVehicleFly(v)
    end,
})

VehicleFlyTab:AddCheckbox("ShowVehicleFlyButton", {
    Text = "Show Vehicle Fly Button",
    Default = false,
    Callback = function(v)
        VehicleFlyButton.Visible = v
    end,
})

VehicleFlyTab:AddCheckbox("LockVehicleFlyButton", {
    Text = "Lock Vehicle Fly Button",
    Default = false,
    Callback = function(v)
        setVehicleFlyLocked(v)
    end,
})

VehicleFlyTab:AddLabel("Vehicle Fly Keybind"):AddKeyPicker("VehicleFlyKeybind", {
    Default = "None",
    NoUI = false,
    Text = "Vehicle Fly Keybind",
    Callback = function()
        toggleVehicleFly(not getgenv().SilentAimSettings.VehicleFlyEnabled)
    end,
})

task.spawn(function()
    while true do
        task.wait(0.1)
        local keyValue = Options.VehicleFlyKeybind.Value
        getgenv().SilentAimSettings.VehicleFlyKeyCode = keyValue
    end
end)

VehicleFlyTab:AddDivider()

VehicleFlyTab:AddLabel("Sit in vehicle to Activate", true)

VehicleFlyTab:AddSlider("VehicleFlyHeight", {
    Text = "Height (Y)",
    Default = 0,
    Min = 0,
    Max = 65,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.VehicleFlyHeight = Value
    end,
})

VehicleFlyTab:AddButton({
    Text = "Flip Vehicle",
    Func = function()
        if getgenv().FlipVehicle then
            getgenv().FlipVehicle()
        end
    end,
})

VehicleSpeedTab:AddCheckbox("VehicleMaxSpeedChanger", {
    Text = "Vehicle Max speed Changer",
    Default = false,
    Callback = function(v)
        getgenv().SilentAimSettings.VehicleMaxSpeedEnabled = v
    end,
})

VehicleSpeedTab:AddDivider()

VehicleSpeedTab:AddSlider("VehicleMaxSpeed", {
    Text = "Vehicle Max Speed",
    Default = 70,
    Min = 70,
    Max = 300,
    Rounding = 0,
    Callback = function(Value)
        getgenv().SilentAimSettings.VehicleMaxSpeed = Value
    end,
})

local CarListDropdown = VehicleCustomTab:AddDropdown("CarList", {
    Values = {},
    Default = nil,
    AllowNull = true,
    Text = "Car List",
    Callback = function(Value)
        getgenv().SilentAimSettings.SelectedCar = Value
    end,
})

VehicleCustomTab:AddButton({
    Text = "Refresh List",
    Func = function()
        if getgenv().RefreshCarList then
            local cars = getgenv().RefreshCarList()
            Options.CarList:SetValues(cars)
        end
    end,
})

VehicleCustomTab:AddButton({
    Text = "Bring Car",
    Func = function()
        local name = Options.CarList and Options.CarList.Value
        if type(name) == "table" then
            for k, v in pairs(name) do
                if v == true then name = k break end
                if type(v) == "string" then name = v break end
            end
        end
        if getgenv().RefreshCarList then getgenv().RefreshCarList() end
        if getgenv().BringCar and name and name ~= "" then
            getgenv().BringCar(tostring(name))
        else
            Library:Notify({ Title = "Bring Car", Description = "Select a car first", Time = 2 })
        end
    end,
})

VehicleCustomTab:AddButton({
    Text = "Teleport to Car",
    Func = function()
        if getgenv().TeleportToCar and Options.CarList.Value then
            getgenv().TeleportToCar(Options.CarList.Value)
        end
    end,
})

local VehicleBannableWarningLabel = VehicleCustomTab:AddLabel("Bannable, use at your own risk", true)

do
    local warningInstance = VehicleBannableWarningLabel.Holder and VehicleBannableWarningLabel.Holder:FindFirstChildOfClass("TextLabel")
    if warningInstance then
        warningInstance.TextColor3 = Color3.fromRGB(235, 70, 70)
    end
end
-- ============ UI SETTINGS ============
local MenuGroup = Tabs["UI Settings"]:AddLeftGroupbox("Menu", "settings")

MenuGroup:AddCheckbox("KeybindMenuOpen", {
    Text = "Open Keybind Menu",
    Default = false,
    Callback = function(value)
        Library.KeybindFrame.Visible = value
    end,
})

MenuGroup:AddCheckbox("ShowCustomCursor", {
    Text = "Custom Cursor",
    Default = Library.ShowCustomCursor,
    Callback = function(Value)
        Library.ShowCustomCursor = Value
    end,
})

MenuGroup:AddCheckbox("AlwaysOnTop", {
    Text = "Always On Top",
    Default = false,
    Callback = function(Value)
        Window:SetAlwaysOnTop(Value)
    end,
})

MenuGroup:AddDropdown("NotificationSide", {
    Values = {"Left", "Right"},
    Default = "Right",
    Text = "Notification Side",
    Callback = function(Value)
        Library:SetNotifySide(Value)
    end,
})

MenuGroup:AddDivider()

MenuGroup:AddLabel("Menu Bind"):AddKeyPicker("MenuKeybind", {
    Default = "RightShift",
    NoUI = true,
    Text = "Menu keybind",
})

MenuGroup:AddButton("Unload", function()
    Library:Unload()
end)

Library.ToggleKeybind = Options.MenuKeybind

-- ============ ADDON SETUP ============
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)

SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind", "Wallbang", "CarShield" })

ThemeManager:SetFolder("PrecisionHub")
SaveManager:SetFolder("PrecisionHub/PrisonLife")

SaveManager:BuildConfigSection(Tabs["UI Settings"])
ThemeManager:ApplyToTab(Tabs["UI Settings"])

SaveManager:LoadAutoloadConfig()
Library.Scheme.AccentColor = Color3.fromRGB(155, 196, 226)
Library.Scheme.BackgroundColor = Color3.fromRGB(10, 13, 18)
Library.Scheme.MainColor = Color3.fromRGB(18, 22, 30)
Library.Scheme.OutlineColor = Color3.fromRGB(28, 34, 44)
Library.Scheme.DarkColor = Color3.fromRGB(4, 5, 8)
pcall(function()
    if Library.UpdateColorsUsingRegistry then
        Library:UpdateColorsUsingRegistry()
    end
end)]=]

local uiChunk, uiErr = loadstring(uiSource)
if not uiChunk then
    warn("[Precision Hub] UI compile error: " .. tostring(uiErr))
else
    local ok, err = pcall(uiChunk)
    if not ok then
        warn("[Precision Hub] UI runtime error: " .. tostring(err))
    end
end

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Precision Hub",
        Text = "Loaded successfully",
        Duration = 4,
    })
end)


-- ============ C4 ESP LOGIC ============
task.spawn(function()
    local C4ESP = {
        Enabled = false,
        ShowNames = true,
        ShowDistance = true,
        ShowBox = true,
        MaxDistance = 5000,
        Color = Color3.fromRGB(255, 80, 60),
    }
    local tracked = {}

    local function isC4(obj)
        if not obj or not obj.Parent then
            return false
        end
        local n = string.lower(obj.Name)
        if n == "c4" or n == "c4bomb" then
            return true
        end
        if #n <= 8 and n:find("c4", 1, true) then
            return true
        end
        local tn = obj:GetAttribute("ToolName")
        if tn then
            local t = string.lower(tostring(tn))
            if t == "c4" or t:find("c4", 1, true) then
                return true
            end
        end
        return false
    end

    local function getPart(obj)
        if obj:IsA("BasePart") then
            return obj
        end
        if obj:IsA("Model") then
            return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
        end
        if obj:IsA("Tool") then
            return obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart", true)
        end
        return obj:FindFirstChildWhichIsA("BasePart", true)
    end

    local function clearOne(obj)
        local d = tracked[obj]
        if not d then
            return
        end
        pcall(function()
            if d.hl then
                d.hl:Destroy()
            end
        end)
        pcall(function()
            if d.bb then
                d.bb:Destroy()
            end
        end)
        tracked[obj] = nil
    end

    local function clearAll()
        for o in pairs(tracked) do
            clearOne(o)
        end
    end

    local function ensure(obj)
        if tracked[obj] then
            return tracked[obj]
        end
        local part = getPart(obj)
        if not part then
            return nil
        end

        local data = { part = part }

        local hl = Instance.new("Highlight")
        hl.Name = "PrecisionC4"
        hl.Adornee = obj:IsA("Model") and obj or part
        hl.FillColor = C4ESP.Color
        hl.OutlineColor = Color3.fromRGB(255, 190, 190)
        hl.FillTransparency = 0.55
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = obj:IsA("Model") and obj or part
        data.hl = hl

        local bb = Instance.new("BillboardGui")
        bb.Name = "PrecisionC4Tag"
        bb.AlwaysOnTop = true
        bb.Size = UDim2.new(0, 90, 0, 22) -- Made smaller
        bb.StudsOffset = Vector3.new(0, 2.4, 0)
        bb.MaxDistance = C4ESP.MaxDistance
        bb.Parent = part

        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 1, 0)
        bg.BackgroundColor3 = Color3.fromRGB(18, 8, 8)
        bg.BackgroundTransparency = 0.45 -- Made more transparent
        bg.BorderSizePixel = 0
        bg.Parent = bb
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 4) -- Less rounded

        local st = Instance.new("UIStroke")
        st.Color = C4ESP.Color
        st.Thickness = 1.2
        st.Parent = bg
        data.st = st

        local lab = Instance.new("TextLabel")
        lab.BackgroundTransparency = 1
        lab.Size = UDim2.new(1, 0, 1, 0)
        lab.Font = Enum.Font.Gotham
        lab.TextSize = 11 -- Smaller text
        lab.TextColor3 = C4ESP.Color
        lab.TextStrokeTransparency = 0.5
        lab.Text = "C4"
        lab.Parent = bg
        data.bb = bb
        data.lab = lab

        tracked[obj] = data
        return data
    end

    local c4Candidates = {}
    local function registerC4Candidate(obj)
        if not obj or not obj.Parent then return end
        if isC4(obj) then
            local root = obj
            if obj:IsA("BasePart") and obj.Parent and isC4(obj.Parent) then
                root = obj.Parent
            end
            c4Candidates[root] = true
        end
    end

    for i, obj in ipairs(workspace:GetDescendants()) do
        registerC4Candidate(obj)
        if i % 500 == 0 then task.wait() end
    end

    workspace.DescendantAdded:Connect(registerC4Candidate)
    workspace.DescendantRemoving:Connect(function(obj)
        c4Candidates[obj] = nil
    end)

    local function scan()
        if not C4ESP.Enabled then
            clearAll()
            return
        end

        local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local found = {}

        for root in pairs(c4Candidates) do
            if not root or not root.Parent then
                c4Candidates[root] = nil
            else
                local part = getPart(root)
                if part and hrp then
                    local dist = (part.Position - hrp.Position).Magnitude
                    if dist <= C4ESP.MaxDistance then
                        found[root] = dist
                    end
                end
            end
        end

        for obj in pairs(tracked) do
            if not found[obj] or not obj.Parent then
                clearOne(obj)
            end
        end

        for obj, dist in pairs(found) do
            local data = ensure(obj)
            if data then
                if data.hl then
                    data.hl.Enabled = C4ESP.ShowBox
                    data.hl.FillColor = C4ESP.Color
                end
                if data.bb then
                    data.bb.Enabled = C4ESP.ShowNames
                    data.bb.MaxDistance = C4ESP.MaxDistance
                end
                if data.lab then
                    data.lab.TextColor3 = C4ESP.Color
                    if C4ESP.ShowDistance then
                        data.lab.Text = string.format("C4  %dm", math.floor(dist))
                    else
                        data.lab.Text = "C4"
                    end
                end
                if data.st then
                    data.st.Color = C4ESP.Color
                end
            end
        end
    end

    getgenv().SetC4ESPEnabled = function(v)
        C4ESP.Enabled = v == true
        if not C4ESP.Enabled then
            clearAll()
        else
            scan()
        end
    end
    getgenv().SetC4ESPShowNames = function(v)
        C4ESP.ShowNames = v == true
    end
    getgenv().SetC4ESPShowDistance = function(v)
        C4ESP.ShowDistance = v == true
    end
    getgenv().SetC4ESPShowBox = function(v)
        C4ESP.ShowBox = v == true
    end
    getgenv().SetC4ESPColor = function(c)
        if typeof(c) == "Color3" then
            C4ESP.Color = c
        end
    end
    getgenv().SetC4ESPDistance = function(v)
        C4ESP.MaxDistance = math.clamp(tonumber(v) or 3000, 100, 5000)
    end

    while true do
        pcall(scan)
        task.wait(0.4)
    end
end)