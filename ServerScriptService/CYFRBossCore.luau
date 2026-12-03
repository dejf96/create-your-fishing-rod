
local RS=game:GetService("ReplicatedStorage")

local HTTP=game:GetService("HttpService")

local Config=require(
    RS.CYFR.Bosses.BossConfig
)

local Core={}

local RNG=Random.new()

local function finite(value)

    return type(value)=="number"
        and value==value
        and value~=math.huge
        and value~=-math.huge
end

local function clean(value,min,max,default)

    if not finite(value) then

        return default
    end

    return math.clamp(value,min,max)
end

local function validUserId(userId)

    return finite(userId)
        and userId%1==0
        and userId~=0
end

-- INITIALIZE PLAYER BOSS DATA

function Core.Init(d)

    local old=type(d.bossIndex)=="table"
        and d.bossIndex or {}

    local index={}

    for _,id in ipairs(Config.Order) do

        if old[id]==true then

            index[id]=true
        end
    end

    d.bossIndex=index

    local stats=type(d.bossStats)=="table"
        and d.bossStats or {}

    d.bossStats={

        Defeated=math.floor(clean(
            stats.Defeated,0,9e15,0
        )),

        Damage=math.floor(clean(
            stats.Damage,0,9e15,0
        )),

        CashEarned=math.floor(clean(
            stats.CashEarned,0,9e15,0
        ))
    }
end

-- RANDOM BOSS SELECTION

function Core.Roll(world)

    if world~=1 and world~=2 then

        return nil
    end

    local total=0

    for _,id in ipairs(Config.Order) do

        local cfg=Config.Bosses[id]

        if cfg.World==world then

            total+=cfg.Weight
        end
    end

    if total<=0 then return nil end

    local roll=RNG:NextNumber(0,total)

    local cumulative=0

    for _,id in ipairs(Config.Order) do

        local cfg=Config.Bosses[id]

        if cfg.World==world then

            cumulative+=cfg.Weight

            if roll<cumulative then

                return id
            end
        end
    end

    return nil
end

-- CREATE A UNIQUE BOSS ENCOUNTER

function Core.Create(id,now)

    if type(id)~="string" then

        return nil
    end

    local cfg=Config.Bosses[id]

    if not cfg then return nil end

    now=finite(now) and now or os.clock()

    return {

        UID=HTTP:GenerateGUID(false),

        Id=id,
        World=cfg.World,

        Health=cfg.Health,
        MaxHealth=cfg.Health,

        StartedAt=now,

        EndsAt=now+Config.FightDuration,

        State="Active",

        Participants={},

        LastAttack={},

        Rewarded={}
    }
end

-- CALCULATE SERVER DAMAGE

function Core.GetDamage(
    strengthLevel,
    magnetPower,
    strengthMultiplier
)

    strengthLevel=math.floor(clean(
        strengthLevel,1,20,1
    ))

    magnetPower=clean(
        magnetPower,1,20,1
    )

    strengthMultiplier=clean(

        strengthMultiplier,

        1,
        Config.MaxStrengthMultiplier,
        1
    )

    local damage=

        Config.BaseDamage

        *(1+(strengthLevel-1)*.15)

        *magnetPower

        *strengthMultiplier

    return math.floor(math.clamp(

        damage,
        1,
        Config.MaxDamage
    ))
end

-- APPLY DAMAGE TO AN ACTIVE BOSS

function Core.Hit(
    boss,userId,damage,now
)

    if type(boss)~="table"
        or boss.State~="Active" then

        return false,"Boss inactive"
    end

    if not validUserId(userId) then

        return false,"Invalid participant"
    end

    if not finite(damage)
        or damage<1
        or damage>Config.MaxDamage
        or damage%1~=0 then

        return false,"Invalid damage"
    end

    now=finite(now) and now or os.clock()

    if now<boss.StartedAt then

        return false,"Invalid attack time"
    end

    if now>=boss.EndsAt then

        boss.State="Expired"

        return false,"Boss escaped"
    end

    local last=boss.LastAttack[userId]

    if last
        and now-last<Config.AttackCooldown then

        return false,"Attack cooldown"
    end

    local applied=math.min(
        damage,boss.Health
    )

    if applied<=0 then

        return false,"Boss defeated"
    end

    -- NO YIELD DURING DAMAGE COMMIT

    boss.LastAttack[userId]=now

    boss.Health-=applied

    local participant=boss.Participants[userId]

    if not participant then

        participant={

            Damage=0,
            Hits=0
        }

        boss.Participants[userId]=participant
    end

    participant.Damage+=applied
    participant.Hits+=1

    if boss.Health<=0 then

        boss.Health=0
        boss.State="Defeated"
        boss.DefeatedAt=now
    end

    return true,applied
end

-- CHECK EVENT TIMEOUT

function Core.Tick(boss,now)

    if boss.State=="Active" then

        now=finite(now) and now or os.clock()

        if now>=boss.EndsAt then

            boss.State="Expired"
        end
    end

    return boss.State
end

-- PLAYER CONTRIBUTION

function Core.GetContribution(boss,userId)

    if not validUserId(userId) then

        return 0
    end

    local participant=boss.Participants[userId]

    if not participant then

        return 0
    end

    return math.clamp(

        participant.Damage/boss.MaxHealth,

        0,1
    )
end

-- CALCULATE PLAYER REWARD

function Core.GetReward(boss,userId)

    if boss.State~="Defeated" then

        return nil
    end

    local cfg=Config.Bosses[boss.Id]

    if not cfg then return nil end

    local contribution=Core.GetContribution(
        boss,userId
    )

    if contribution<Config.MinContribution then

        return nil
    end

    local participant=boss.Participants[userId]

    return {

        Boss=boss.Id,

        Cash=math.floor(
            cfg.Cash*contribution
        ),

        Damage=participant.Damage,

        Contribution=contribution,

        Chest=cfg.Chest,

        ChestChance=cfg.ChestChance
    }
end

-- CLAIM CASH REWARD ONCE PER ENCOUNTER

function Core.Claim(boss,userId,d)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if not validUserId(userId) then

        return false,"Invalid participant"
    end

    if boss.Rewarded[userId] then

        return false,"Reward already claimed"
    end

    local reward=Core.GetReward(
        boss,userId
    )

    if not reward then

        return false,"Not eligible"
    end

    if not finite(d.cash)
        or d.cash<0
        or d.cash>Config.MaxCash-reward.Cash then

        return false,"Cash limit reached"
    end

    if type(d.bossStats)~="table"
        or type(d.bossIndex)~="table" then

        return false,"Boss data unavailable"
    end

    for _,key in ipairs({

        "Defeated",
        "Damage",
        "CashEarned"

    }) do

        local value=d.bossStats[key]

        if not finite(value)
            or value<0
            or value>9e15 then

            return false,"Invalid boss statistics"
        end
    end

    -- ATOMIC IN-MEMORY REWARD

    boss.Rewarded[userId]=true

    d.cash+=reward.Cash

    d.bossIndex[boss.Id]=true

    d.bossStats.Defeated=math.min(

        9e15,
        d.bossStats.Defeated+1
    )

    d.bossStats.Damage=math.min(

        9e15,
        d.bossStats.Damage+reward.Damage
    )

    d.bossStats.CashEarned=math.min(

        9e15,
        d.bossStats.CashEarned+reward.Cash
    )

    reward.ChestWon=

        RNG:NextNumber()<reward.ChestChance

    return true,reward
end

-- COLLECTION PROGRESS

function Core.GetDiscoveredCount(d)

    local count=0

    local index=d.bossIndex or {}

    for _,id in ipairs(Config.Order) do

        if index[id]==true then

            count+=1
        end
    end

    return count
end

-- SAFE PUBLIC BOSS SNAPSHOT

function Core.Snapshot(boss)

    local cfg=Config.Bosses[boss.Id]

    local participants=0

    for _ in pairs(boss.Participants) do

        participants+=1
    end

    return {

        UID=boss.UID,

        Id=boss.Id,
        Name=cfg.Name,
        Rarity=cfg.Rarity,

        World=boss.World,

        Health=boss.Health,
        MaxHealth=boss.MaxHealth,

        StartedAt=boss.StartedAt,
        EndsAt=boss.EndsAt,

        State=boss.State,

        Participants=participants
    }
end

return Core

