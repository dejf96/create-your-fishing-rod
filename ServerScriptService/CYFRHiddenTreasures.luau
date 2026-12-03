
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local SSS=game:GetService("ServerScriptService")

local folder=RS.CYFR.Treasures

local Config=require(folder.TreasureConfig)

local Core=require(
    SSS.CYFRTreasureCore
)

local Models=folder.TreasureModels.Chests

local Hidden={}

Hidden.ActivePerWorld=5
Hidden.MinRespawn=90
Hidden.MaxRespawn=180
Hidden.KeyChance=.25

local RNG=Random.new()

local started=false

local occupied={}
local active={}
local cooldown={}

local function choosePoint(points)

    local available={}

    for _,point in ipairs(points) do

        if not occupied[point] then

            table.insert(available,point)
        end
    end

    if #available==0 then return nil end

    return available[
        RNG:NextInteger(1,#available)
    ]
end

-- VERIFY REAL PLAYER DISTANCE

local function validPlayer(p,world,position)

    if p.Parent~=Players then
        return false
    end

    if (p:GetAttribute("CurrentWorld") or 1)
        ~=world then

        return false
    end

    local character=p.Character

    if not character then return false end

    local hrp=character:FindFirstChild(
        "HumanoidRootPart"
    )

    local humanoid=character:FindFirstChildOfClass(
        "Humanoid"
    )

    if not hrp or not humanoid
        or humanoid.Health<=0 then

        return false
    end

    if (hrp.Position-position).Magnitude>14 then

        return false
    end

    return true
end

-- START SYSTEM

function Hidden.Start(getData,notify)

    if started then return end

    assert(type(getData)=="function")
    assert(type(notify)=="function")

    local spawns=workspace:WaitForChild(
        "CYFRHiddenTreasures"
    )

    local live=Instance.new("Folder")

    live.Name="ActiveTreasures"
    live.Parent=spawns

    started=true

    local points={

        [1]=spawns.World1:GetChildren(),
        [2]=spawns.World2:GetChildren()
    }

    local spawnTreasure

    spawnTreasure=function(world)

        local point=choosePoint(
            points[world]
        )

        if not point then

            task.delay(10,function()

                spawnTreasure(world)
            end)

            return
        end

        local id=Core.RollChest(world)

        local cfg=Config.Chests[id]

        local template=Models:FindFirstChild(id)

        if not template then

            warn("Missing hidden treasure model",id)
            return
        end

        occupied[point]=true

        local model=template:Clone()

        model.Name="Hidden_"..id

        model:SetAttribute("ChestId",id)
        model:SetAttribute("WorldId",world)

        model:ScaleTo(.85)

        model:PivotTo(

            CFrame.new(point.Position)
            *CFrame.Angles(
                0,RNG:NextNumber(0,math.pi*2),0
            )
        )

        -- ALIGN CHEST WITH GROUND

        local bounds,size=model:GetBoundingBox()

        local bottom=bounds.Position.Y-size.Y/2

        local lift=point.Position.Y-bottom

        model:PivotTo(

            model:GetPivot()
            +Vector3.new(0,lift+.05,0)
        )

        local primary=model.PrimaryPart

        local prompt=Instance.new("ProximityPrompt")

        prompt.Name="HiddenTreasurePrompt"
        prompt.ActionText="Collect"
        prompt.ObjectText=cfg.Name

        prompt.KeyboardKeyCode=Enum.KeyCode.E
        prompt.GamepadKeyCode=Enum.KeyCode.ButtonX

        prompt.MaxActivationDistance=10
        prompt.HoldDuration=.65
        prompt.RequiresLineOfSight=true

        prompt.Parent=primary

        -- TREASURE GLOW

        local light=Instance.new("PointLight")

        light.Color=cfg.Color
        light.Range=9
        light.Brightness=1.5
        light.Parent=primary

        local particles=Instance.new(
            "ParticleEmitter"
        )

        particles.Texture=
            "rbxasset://textures/particles/sparkles_main.dds"

        particles.Color=ColorSequence.new(
            cfg.Color
        )

        particles.Rate=4
        particles.Lifetime=NumberRange.new(1,2)
        particles.Speed=NumberRange.new(.5,1.5)

        particles.SpreadAngle=Vector2.new(
            30,30
        )

        particles.LightEmission=1

        particles.Size=NumberSequence.new({

            NumberSequenceKeypoint.new(0,0),
            NumberSequenceKeypoint.new(.3,.18),
            NumberSequenceKeypoint.new(1,0)
        })

        particles.Parent=primary

        local state={

            Claimed=false,
            World=world,
            Point=point,
            Id=id
        }

        active[model]=state

        -- AUTHORITATIVE SERVER COLLECTION

        prompt.Triggered:Connect(function(p)

            if state.Claimed
                or active[model]~=state
                or not model:IsDescendantOf(live) then

                return
            end

            if not validPlayer(

                p,world,primary.Position

            ) then

                return
            end

            local now=os.clock()

            if now-(cooldown[p] or -100)<1 then

                return
            end

            cooldown[p]=now

            local d=getData(p)

            if not d or d.saveOK~=true then

                return
            end

            if Core.GetChestCount(d)
                >=Config.MaxChests then

                notify(p,"Treasure inventory full!")

                return
            end

            -- LOCK BEFORE GRANTING THE REWARD

            state.Claimed=true
            prompt.Enabled=false

            local ok,reason=Core.AddChest(
                d,id,1
            )

            if not ok then

                state.Claimed=false
                prompt.Enabled=true

                notify(p,reason)

                return
            end

            local message="HIDDEN TREASURE: "
                ..cfg.Name

            -- OPTIONAL MATCHING KEY

            if RNG:NextNumber()<Hidden.KeyChance then

                local key=cfg.Key

                local added=Core.AddKey(
                    d,key,1
                )

                if added then

                    message..=" + "
                        ..Config.Keys[key].Name
                end
            end

            -- REMOVE BEFORE NOTIFYING THE PLAYER

            active[model]=nil

            model:Destroy()

            occupied[point]=nil

            task.delay(

                RNG:NextInteger(
                    Hidden.MinRespawn,
                    Hidden.MaxRespawn
                ),

                function()

                    spawnTreasure(world)
                end
            )

            notify(p,message)
        end)

        model.Parent=live
    end

    -- INITIAL TREASURE SPAWNS

    for world=1,2 do

        for i=1,Hidden.ActivePerWorld do

            spawnTreasure(world)
        end
    end

    Players.PlayerRemoving:Connect(function(p)

        cooldown[p]=nil
    end)

    print("CYFR HIDDEN TREASURES ACTIVE!")
end

return Hidden

