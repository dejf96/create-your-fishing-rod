
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local folder = RS.CYFR.VolcanoBosses
local C = require(folder.BossConfig)
local state = folder.EventState

local remote = folder.CombatRequest
local fx = folder.CombatFX

local arena = workspace.CYFRWorld3
    .VolcanoBossArena300K2

local active = arena.ActiveBosses
local center = arena.BossSpawn.Position

local Combat = {}

Combat.AttackCooldown = .65
Combat.AttackRange = 46
Combat.BaseDamage = 1500
Combat.WarningTime = 1.4

local started = false

-- VOLCANOBOSSREWARDS300K4

local damageProvider

function Combat.SetDamageProvider(provider)

    assert(type(provider)=="function")

    damageProvider = provider
end

local cooldowns = {}
local records = {}
local currentUID

local rng = Random.new()

-- =====================================
-- VALIDATE PLAYER
-- =====================================

local function getCharacter(p)

    if p:GetAttribute("CurrentWorld")~=3 then
        return nil
    end

    local character = p.Character

    if not character then return nil end

    local hrp = character:FindFirstChild(
        "HumanoidRootPart"
    )

    local hum = character:FindFirstChildOfClass(
        "Humanoid"
    )

    if not hrp or not hum or hum.Health<=0 then
        return nil
    end

    local offset = hrp.Position-center

    local distance = Vector2.new(
        offset.X,offset.Z
    ).Magnitude

    if distance>49 then return nil end

    if math.abs(offset.Y)>15 then
        return nil
    end

    return character,hrp,hum
end

local function getBoss()

    if state:GetAttribute("Active")~=true then
        return nil
    end

    if workspace:GetServerTimeNow()
        >= (state:GetAttribute("EndsAt") or 0) then

        return nil
    end

    local uid = state:GetAttribute("BossUID")

    for _,model in ipairs(active:GetChildren()) do

        if model:IsA("Model")
            and model.PrimaryPart
            and model:GetAttribute("BossUID")==uid
            and (model:GetAttribute("HP") or 0)>0 then

            return model
        end
    end
end

-- =====================================
-- DAMAGE RECORDS
-- =====================================

local function getRecord(model)

    local uid = model:GetAttribute("BossUID")

    if not records[uid] then

        records[uid] = {
            BossUID=uid,
            BossId=model:GetAttribute("BossId"),
            Damage={},
            TotalDamage=0,
            Defeated=false,
            Claimed=false,
            CreatedAt=os.clock()
        }
    end

    currentUID = uid

    return records[uid]
end

function Combat.GetRecord(uid)

    local record = records[uid]

    if not record then return nil end

    return {
        BossUID=record.BossUID,
        BossId=record.BossId,
        Damage=table.clone(record.Damage),
        TotalDamage=record.TotalDamage,
        Defeated=record.Defeated,
        Claimed=record.Claimed
    }
end

function Combat.GetCurrentRecord()

    if not currentUID then return nil end

    return Combat.GetRecord(currentUID)
end

-- Used by the next reward update.

Combat.Defeated = Instance.new("BindableEvent")

-- =====================================
-- PLAYER ATTACK
-- =====================================

local function attack(p,uid)

    if type(uid)~="string" or #uid>64 then
        return
    end

    local now = os.clock()

    if now-(cooldowns[p] or -100)
        < Combat.AttackCooldown then

        return
    end

    cooldowns[p] = now

    local character,hrp = getCharacter(p)

    if not character then return end

    local boss = getBoss()

    if not boss then return end

    if boss:GetAttribute("BossUID")~=uid then
        return
    end

    if (hrp.Position-boss.PrimaryPart.Position)
        .Magnitude>Combat.AttackRange then

        return
    end

    local hp = boss:GetAttribute("HP")

    if type(hp)~="number"
        or hp~=hp
        or hp<=0 then

        return
    end

    local record = getRecord(boss)

    if record.Defeated then return end

    -- Damage calculated exclusively on server.

    local damage = 0

if damageProvider then

    local ok,value = pcall(damageProvider,p)

    if ok and type(value)=="number"
        and value==value
        and value>0
        and value<=250000 then

        damage = math.floor(value)
    end
end

if damage<=0 then return end


    -- 10% critical hit chance.

    local critical = rng:NextNumber()<.10

    if critical then
        damage *= 2
    end

    damage = math.min(
        hp,math.floor(damage)
    )

    local userId = p.UserId

    record.Damage[userId] =
        (record.Damage[userId] or 0)+damage

    record.TotalDamage += damage

    local newHP = math.max(0,hp-damage)

    if newHP<=0 then
        record.Defeated = true
    end

    boss:SetAttribute("HP",newHP)

    fx:FireClient(p,{
        Type="Hit",
        BossUID=uid,
        Damage=damage,
        Critical=critical,
        HP=newHP
    })

    if record.Defeated then

        Combat.Defeated:Fire(
            Combat.GetRecord(uid)
        )

        print("VOLCANO BOSS DEFEATED:",
            record.BossId)
    end
end

-- =====================================
-- ATTACK WARNING AREA
-- =====================================

local function warning(position,radius,duration)

    local p = Instance.new("Part")

    p.Name = "BossAttackWarning"

    p.Shape = Enum.PartType.Cylinder

    p.Size = Vector3.new(
        .12,radius*2,radius*2
    )

    p.CFrame = CFrame.new(position)
        *CFrame.Angles(0,0,math.pi/2)

    p.Color = Color3.fromRGB(255,35,25)
    p.Material = Enum.Material.Neon
    p.Transparency = .55

    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false

    p.Parent = arena

    Debris:AddItem(p,duration+1)

    return p
end

local function burst(position,radius,color)

    local p = Instance.new("Part")

    p.Name = "BossAttackBurst"

    p.Shape = Enum.PartType.Cylinder

    p.Size = Vector3.new(
        .3,radius*2,radius*2
    )

    p.CFrame = CFrame.new(position)
        *CFrame.Angles(0,0,math.pi/2)

    p.Color = color
    p.Material = Enum.Material.Neon
    p.Transparency = .25

    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false

    p.Parent = arena

    Debris:AddItem(p,.35)
end

-- =====================================
-- BOSS SPECIAL ATTACKS
-- =====================================

local function specialAttack(boss)

    local id = boss:GetAttribute("BossId")
    local uid = boss:GetAttribute("BossUID")

    local cfg = C.Bosses[id]

    if not cfg then return end

    local targets = {}

    for _,p in ipairs(Players:GetPlayers()) do

        local character,hrp = getCharacter(p)

        if character then

            table.insert(targets,{
                Player=p,
                Position=hrp.Position
            })
        end
    end

    if #targets==0 then return end

    local zones = {}

    local function addZone(pos,radius)

        table.insert(zones,{
            Position=Vector3.new(
                pos.X,center.Y+.1,pos.Z
            ),
            Radius=radius
        })
    end

    local target = targets[
        rng:NextInteger(1,#targets)
    ]

    -- BASALT: CENTRAL ROCK SLAM

    if id=="BasaltGolem" then

        addZone(center,16)

    -- SCORPION: TARGETED STING

    elseif id=="ObsidianScorpion" then

        addZone(target.Position,10)

    -- SERPENT: THREE MAGMA POOLS

    elseif id=="MagmaSerpent" then

        for i=1,3 do

            local a = i/3*math.pi*2

            addZone(
                center+Vector3.new(
                    math.cos(a)*20,
                    0,
                    math.sin(a)*20
                ),13
            )
        end

    -- DRAGON: DOUBLE FIRE BURST

    elseif id=="InfernoDragon" then

        addZone(target.Position,16)
        addZone(center,14)

    -- PHOENIX: SOLAR BURST

    elseif id=="AncientPhoenix" then

        addZone(center,35)

    -- TITAN: MULTIPLE ERUPTIONS

    elseif id=="VolcanoTitan" then

        addZone(center,20)

        for i=1,4 do

            local a = i/4*math.pi*2

            addZone(
                center+Vector3.new(
                    math.cos(a)*30,
                    0,
                    math.sin(a)*30
                ),15
            )
        end
    end

    local visuals = {}

    for _,zone in ipairs(zones) do

        table.insert(visuals,warning(
            zone.Position,
            zone.Radius,
            Combat.WarningTime
        ))
    end

    for _,entry in ipairs(targets) do

        fx:FireClient(entry.Player,{
            Type="Warning",
            Attack=cfg.Attack,
            Duration=Combat.WarningTime
        })
    end

    task.wait(Combat.WarningTime)

    for _,visual in ipairs(visuals) do

        visual:Destroy()
    end

    -- Cancel attack if boss expired or died.

    local current = getBoss()

    if current~=boss
        or boss:GetAttribute("BossUID")~=uid then

        return
    end

    for _,zone in ipairs(zones) do

        burst(
            zone.Position,
            zone.Radius,
            cfg.Color
        )
    end

    -- Recheck actual position after warning.

    for _,p in ipairs(Players:GetPlayers()) do

        local character,hrp,hum =
            getCharacter(p)

        if not character then continue end

        local hit = false

        for _,zone in ipairs(zones) do

            local delta =
                hrp.Position-zone.Position

            local distance = Vector2.new(
                delta.X,delta.Z
            ).Magnitude

            if distance<=zone.Radius then

                hit = true
                break
            end
        end

        -- Maximum one damage application
        -- per special attack.

        if hit then

            hum:TakeDamage(cfg.AttackDamage)

            fx:FireClient(p,{
                Type="BossHit",
                Damage=cfg.AttackDamage,
                Attack=cfg.Attack
            })
        end
    end
end

-- =====================================
-- COMBAT LOOP
-- =====================================

function Combat.Start()

    if started then return end

    started = true

    remote.OnServerEvent:Connect(attack)

    Players.PlayerRemoving:Connect(function(p)

        cooldowns[p] = nil
    end)

    task.spawn(function()

        local lastUID
        local nextAttack = 0

        while started do

            local boss = getBoss()

            if boss then

                local uid =
                    boss:GetAttribute("BossUID")

                local cfg = C.Bosses[
                    boss:GetAttribute("BossId")
                ]

                if uid~=lastUID then

                    lastUID = uid
                    nextAttack = os.clock()+5

                    getRecord(boss)
                end

                if cfg
                    and os.clock()>=nextAttack then

                    nextAttack = os.clock()
                        +cfg.AttackInterval

                    specialAttack(boss)
                end
            end

            -- Keep completed records temporarily
            -- for the reward system.

            for uid,record in pairs(records) do

                if uid~=currentUID
                    and os.clock()
                        -record.CreatedAt>1800 then

                    records[uid] = nil
                end
            end

            task.wait(.2)
        end
    end)

    print("VOLCANO BOSS COMBAT READY!")
end

return Combat

