
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local folder = RS.CYFR.VolcanoBosses
local C = require(folder.BossConfig)
local state = folder:WaitForChild("EventState")

local arena = workspace.CYFRWorld3
    :WaitForChild("VolcanoBossArena300K2")

local active = arena:WaitForChild("ActiveBosses")

local enter = arena:WaitForChild("EnterArena")
local exit = arena:WaitForChild("ExitArena")

local rng = Random.new()
local cooldown = {}

local function now()
    return workspace:GetServerTimeNow()
end

-- SECURE TELEPORT

local function connectTeleport(source,target)

    source.VolcanoBossTeleport.Triggered
        :Connect(function(p)

            if p:GetAttribute("CurrentWorld")~=3 then
                return
            end

            local character = p.Character

            local hrp = character
                and character:FindFirstChild(
                    "HumanoidRootPart"
                )

            local hum = character
                and character:FindFirstChildOfClass(
                    "Humanoid"
                )

            if not hrp or not hum
                or hum.Health<=0 then
                return
            end

            if (hrp.Position-source.Position)
                .Magnitude>12 then
                return
            end

            if os.clock()-(cooldown[p] or -100)<2 then
                return
            end

            cooldown[p] = os.clock()

            character:PivotTo(
                CFrame.new(
                    target.Position
                        +Vector3.new(0,4,0)
                )
            )

            hrp.AssemblyLinearVelocity =
                Vector3.zero

            hrp.AssemblyAngularVelocity =
                Vector3.zero
        end)
end

connectTeleport(enter,exit)
connectTeleport(exit,enter)

Players.PlayerRemoving:Connect(function(p)
    cooldown[p] = nil
end)

-- WEIGHTED BOSS SELECTION

local function rollBoss()

    local total = 0

    for _,id in ipairs(C.Order) do
        total += C.Bosses[id].Weight
    end

    local value = rng:NextNumber(0,total)

    for _,id in ipairs(C.Order) do

        value -= C.Bosses[id].Weight

        if value<0 then return id end
    end

    return C.Order[#C.Order]
end

-- BOSS HEALTH DISPLAY

local function createHealthBar(model,cfg)

    local gui = Instance.new("BillboardGui")

    gui.Name = "BossHealth"
    gui.Size = UDim2.fromOffset(300,85)
    gui.AlwaysOnTop = true
    gui.MaxDistance = 180

    local cf,size = model:GetBoundingBox()

    gui.StudsOffsetWorldSpace = Vector3.new(
        0,
        cf.Position.Y+size.Y/2
            -model.PrimaryPart.Position.Y+4,
        0
    )

    gui.Parent = model.PrimaryPart

    local title = Instance.new("TextLabel")

    title.Size = UDim2.fromScale(1,.4)
    title.BackgroundTransparency = 1
    title.Text = cfg.Name
    title.TextColor3 = cfg.Color
    title.TextStrokeTransparency = .1
    title.Font = Enum.Font.GothamBlack
    title.TextScaled = true
    title.Parent = gui

    local track = Instance.new("Frame")

    track.Position = UDim2.fromScale(.05,.45)
    track.Size = UDim2.fromScale(.9,.22)
    track.BackgroundColor3 =
        Color3.fromRGB(35,25,30)

    track.BorderSizePixel = 0
    track.Parent = gui

    local fill = Instance.new("Frame")

    fill.Size = UDim2.fromScale(1,1)
    fill.BackgroundColor3 =
        Color3.fromRGB(255,65,25)

    fill.BorderSizePixel = 0
    fill.Parent = track

    local hpText = title:Clone()

    hpText.Position = UDim2.fromScale(0,.7)
    hpText.Size = UDim2.fromScale(1,.3)
    hpText.TextColor3 = Color3.new(1,1,1)
    hpText.Parent = gui

    local function refresh()

        local hp = model:GetAttribute("HP") or 0

        fill.Size = UDim2.fromScale(
            math.clamp(hp/cfg.HP,0,1),1
        )

        hpText.Text = string.format(
            "%d / %d HP",
            math.max(0,math.floor(hp)),
            cfg.HP
        )
    end

    model:GetAttributeChangedSignal("HP")
        :Connect(refresh)

    refresh()
end

-- SPAWN AND EVENT LIFECYCLE

local function spawnBoss()

    active:ClearAllChildren()

    local id = rollBoss()
    local cfg = C.Bosses[id]

    local model = folder.BossModels[id]:Clone()

    local uid = HttpService:GenerateGUID(false)

    model:SetAttribute("BossId",id)
    model:SetAttribute("BossUID",uid)
    model:SetAttribute("WorldId",3)
    model:SetAttribute("HP",cfg.HP)
    model:SetAttribute("MaxHP",cfg.HP)

    model:PivotTo(arena.BossSpawn.CFrame)
    model.Parent = active

    createHealthBar(model,cfg)

    state:SetAttribute("BossId",id)
    state:SetAttribute("BossUID",uid)
    state:SetAttribute("HP",cfg.HP)
    state:SetAttribute("MaxHP",cfg.HP)

    state:SetAttribute(
        "EndsAt",now()+C.EventDuration
    )

    state:SetAttribute("NextSpawn",0)
    state:SetAttribute("Active",true)

    model:GetAttributeChangedSignal("HP")
        :Connect(function()

            if model.Parent == active then

                state:SetAttribute(
                    "HP",model:GetAttribute("HP")
                )
            end
        end)

    print("VOLCANO BOSS SPAWNED:",cfg.Name)

    return model
end

local function clearBoss()

    state:SetAttribute("Active",false)

    active:ClearAllChildren()

    state:SetAttribute("BossId","")
    state:SetAttribute("BossUID","")
    state:SetAttribute("HP",0)
    state:SetAttribute("MaxHP",0)
    state:SetAttribute("EndsAt",0)
end

clearBoss()

-- STUDIO: FIRST BOSS AFTER 15 SECONDS

local delayTime = RunService:IsStudio()
    and 15 or C.EventInterval

while true do

    state:SetAttribute(
        "NextSpawn",now()+delayTime
    )

    task.wait(delayTime)

    local model = spawnBoss()

    while model.Parent == active
        and now()<state:GetAttribute("EndsAt")
        and (model:GetAttribute("HP") or 0)>0 do

        task.wait(.25)
    end

    clearBoss()

    delayTime = C.EventInterval
end

