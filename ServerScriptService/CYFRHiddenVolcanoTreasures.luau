
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local V = RS.CYFR.VolcanoTreasures

local Config = require(V.TreasureConfig)

local VCore = require(
    SSS.CYFRVolcanoTreasureCore
)

local Core = require(
    SSS.CYFRTreasureCore
)

local Hidden = {}

Hidden.MaxActive = 8
Hidden.MinRespawn = 90
Hidden.MaxRespawn = 180
Hidden.KeyChance = .25

local rng = Random.new()

local started = false
local occupied = {}
local cooldown = {}
local records = {}

local zone
local active
local points

local function countActive()

    local count = 0

    for _ in pairs(records) do
        count += 1
    end

    return count
end

local function availablePoints()

    local free = {}

    for _,point in ipairs(points:GetChildren()) do

        if point:IsA("BasePart")
            and not occupied[point] then

            table.insert(free,point)
        end
    end

    return free
end

local function notifySafe(notify,p,message)

    local ok,err = pcall(notify,p,message)

    if not ok then
        warn("Volcano treasure notification:",err)
    end
end

local spawnTreasure

spawnTreasure = function(getData,notify)

    if countActive() >= Hidden.MaxActive then
        return
    end

    local free = availablePoints()

    if #free == 0 then return end

    local point = free[
        rng:NextInteger(1,#free)
    ]

    local id = VCore.RollChest()
    local cfg = Config.Chests[id]

    local template =
        V.TreasureModels.Chests:FindFirstChild(id)

    if not cfg or not template then return end

    local model = template:Clone()

    model.Name = "Hidden_"..id
    model:SetAttribute("WorldId",3)
    model:SetAttribute("TreasureId","W3_"..id)

    model:PivotTo(point.CFrame)

    -- ALIGN MODEL BOTTOM TO TERRAIN

    local bounds,size = model:GetBoundingBox()

    local bottom = bounds.Position.Y-size.Y/2

    model:PivotTo(
        model:GetPivot()+Vector3.new(
            0,point.Position.Y-bottom+.05,0
        )
    )

    local body = model.PrimaryPart

    if not body then
        model:Destroy()
        return
    end

    local prompt = Instance.new("ProximityPrompt")

    prompt.Name = "HiddenVolcanoTreasurePrompt"
    prompt.ActionText = "Collect"
    prompt.ObjectText = cfg.Name

    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX

    prompt.HoldDuration = .65
    prompt.MaxActivationDistance = 10
    prompt.RequiresLineOfSight = true
    prompt.Parent = body

    -- SUBTLE DISCOVERY EFFECT

    local light = Instance.new("PointLight")

    light.Color = cfg.Color
    light.Range = 8
    light.Brightness = .7
    light.Shadows = false
    light.Parent = body

    local sparkle = Instance.new("ParticleEmitter")

    sparkle.Texture =
        "rbxasset://textures/particles/sparkles_main.dds"

    sparkle.Color = ColorSequence.new(cfg.Color)
    sparkle.Rate = 3
    sparkle.LightEmission = 1

    sparkle.Lifetime = NumberRange.new(.8,1.4)
    sparkle.Speed = NumberRange.new(.5,1.2)
    sparkle.SpreadAngle = Vector2.new(25,25)

    sparkle.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0,.15),
        NumberSequenceKeypoint.new(1,0)
    })

    sparkle.Parent = body

    local record = {
        Point=point,
        Busy=false
    }

    occupied[point] = true
    records[model] = record

    model.Parent = active

    prompt.Triggered:Connect(function(p)

        -- SERVER-SIDE VALIDATION

        if not records[model]
            or record.Busy then
            return
        end

        if p:GetAttribute("CurrentWorld") ~= 3 then
            return
        end

        local character = p.Character

        local hrp = character
            and character:FindFirstChild(
                "HumanoidRootPart"
            )

        local humanoid = character
            and character:FindFirstChildOfClass(
                "Humanoid"
            )

        if not hrp or not humanoid
            or humanoid.Health <= 0 then
            return
        end

        if (hrp.Position-body.Position).Magnitude>12 then
            return
        end

        local ray = RaycastParams.new()

        ray.FilterType =
            Enum.RaycastFilterType.Exclude

        ray.FilterDescendantsInstances = {
            character,model
        }

        local obstruction = workspace:Raycast(
            hrp.Position,
            body.Position-hrp.Position,
            ray
        )

        if obstruction then return end

        local now = os.clock()

        if now-(cooldown[p] or -100)<1 then
            return
        end

        cooldown[p] = now

        local d = getData(p)

        if not d or d.saveOK ~= true then
            return
        end

        record.Busy = true
        prompt.Enabled = false

        local success = Core.AddChest(
            d,"W3_"..id
        )

        if not success then

            record.Busy = false
            prompt.Enabled = true

            notifySafe(
                notify,p,"Treasure inventory full!"
            )

            return
        end

        -- CONSUME BEFORE NOTIFYING CLIENT

        records[model] = nil
        occupied[point] = nil

        model:Destroy()

        local message = "HIDDEN TREASURE: "
            ..cfg.Name

        if rng:NextNumber()<Hidden.KeyChance then

            local key = VCore.RollKey()

            if Core.AddKey(d,"W3_"..key) then

                message ..= " + "
                    ..Config.Keys[key].Name
            end
        end

        task.delay(
            rng:NextInteger(
                Hidden.MinRespawn,
                Hidden.MaxRespawn
            ),
            function()

                if zone and zone.Parent then
                    spawnTreasure(getData,notify)
                end
            end
        )

        notifySafe(notify,p,message)
    end)
end

function Hidden.Start(getData,notify)

    if started then return end

    assert(type(getData)=="function")
    assert(type(notify)=="function")

    zone = workspace.CYFRWorld3
        :WaitForChild("HiddenTreasures300J3")

    active = zone:WaitForChild("ActiveTreasures")
    points = zone:WaitForChild("SpawnPoints")

    active:ClearAllChildren()

    started = true

    for i=1,Hidden.MaxActive do
        spawnTreasure(getData,notify)
    end

    Players.PlayerRemoving:Connect(function(p)
        cooldown[p] = nil
    end)

    print("VOLCANO HIDDEN TREASURES ACTIVE:",
        countActive())
end

return Hidden

