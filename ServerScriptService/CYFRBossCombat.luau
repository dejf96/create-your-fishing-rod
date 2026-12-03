
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local SSS=game:GetService("ServerScriptService")

local folder=RS.CYFR.Bosses

local Config=require(folder.BossConfig)
local Core=require(SSS.CYFRBossCore)
local Events=require(SSS.CYFRBossEvents)

local Combat={}

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

-- VALIDATE CHARACTER AND DISTANCE

function Combat.Validate(p,d,uid)

    if p.Parent~=Players then

        return false,"Invalid player"
    end

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(uid)~="string"
        or #uid>64
        or #uid==0 then

        return false,"Invalid encounter"
    end

    local world=p:GetAttribute(
        "CurrentWorld"
    ) or 1

    if world~=1 and world~=2 then

        return false,"Invalid world"
    end

    local boss,model=Events.GetActive(world)

    if not boss or boss.State~="Active"
        or boss.UID~=uid then

        return false,"Boss unavailable"
    end

    if not model or not model.Parent
        or not model.PrimaryPart then

        return false,"Boss model unavailable"
    end

    local character=p.Character

    if not character then

        return false,"Character unavailable"
    end

    local hrp=character:FindFirstChild(
        "HumanoidRootPart"
    )

    local humanoid=character:FindFirstChildOfClass(
        "Humanoid"
    )

    if not hrp or not humanoid
        or humanoid.Health<=0 then

        return false,"Character unavailable"
    end

    local distance=(

        hrp.Position-model.PrimaryPart.Position

    ).Magnitude

    if not finite(distance)
        or distance>Config.AttackRange then

        return false,"Move closer to the boss!"
    end

    return true,boss,model,hrp
end

-- CALCULATE DAMAGE FROM SERVER DATA

function Combat.GetDamage(d,magnetPower,multiplier)

    local strength=1

    if type(d.up)=="table" then

        strength=d.up.Strength or 1
    end

    return Core.GetDamage(

        strength,
        magnetPower,
        multiplier
    )
end

-- AUTHORITATIVE BOSS ATTACK

function Combat.Attack(
    p,d,uid,magnetPower,multiplier
)

    local valid,boss,model,hrp=

        Combat.Validate(p,d,uid)

    if not valid then

        return false,boss
    end

    local damage=Combat.GetDamage(

        d,magnetPower,multiplier
    )

    local target=model.PrimaryPart.Position
        +Vector3.new(0,8,0)

    local origin=hrp.Position
        +Vector3.new(0,1.5,0)

    local ok,applied=Events.Hit(

        boss.World,
        boss.UID,
        p.UserId,
        damage
    )

    if not ok then

        return false,applied
    end

    -- VISUAL EFFECTS ONLY

    folder.CombatFX:FireAllClients({

        UserId=p.UserId,

        World=boss.World,

        UID=boss.UID,

        Origin=origin,
        Target=target,

        Damage=applied,

        Color=Config.Bosses[boss.Id].Color,

        Defeated=boss.State=="Defeated"
    })

    return true,applied
end

return Combat

