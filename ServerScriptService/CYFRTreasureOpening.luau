
local Core=require(
    game.ServerScriptService.CYFRTreasureCore
)

local Config=require(
    game.ReplicatedStorage.CYFR
        .Treasures.TreasureConfig
)

local Opening={}
local RNG=Random.new()

local MaxValue=9e15

Opening.MaterialRewards={

    Wooden={Min=2,Max=5,Rank=2},
    Iron={Min=4,Max=10,Rank=3},
    Golden={Min=8,Max=20,Rank=5},
    Ancient={Min=15,Max=35,Rank=7},

    Crystal={Min=2,Max=5,Rank=3},
    Emerald={Min=5,Max=12,Rank=5},
    Diamond={Min=10,Max=25,Rank=7},
    Void={Min=20,Max=50,Rank=9}
}

local ranks={

    Common=1,
    Uncommon=2,
    Rare=3,
    Epic=4,
    Legendary=5,
    Mythic=6,
    Divine=7,
    Celestial=8,
    Secret=9
}

local function validNumber(n)

    return type(n)=="number"
        and n==n
        and n>=0
        and n<=MaxValue
end

-- BUILD REWARDS FROM REAL GAME MATERIALS

function Opening.GetMaterialPool(items,world,maxRank)

    local pool={}
    local seen={}

    for _,item in ipairs(items) do

        if type(item)=="table" then

            local name=item[1]
            local rank=ranks[item[4]]
            local itemWorld=item.world or 1

            if type(name)=="string"
                and rank
                and rank<=maxRank
                and itemWorld==world
                and not seen[name] then

                seen[name]=true

                table.insert(pool,{

                    Name=name,
                    Weight=2^(maxRank-rank)
                })
            end
        end
    end

    return pool
end

local function rollMaterial(pool)

    local total=0

    for _,entry in ipairs(pool) do

        total+=entry.Weight
    end

    if total<=0 then return nil end

    local roll=RNG:NextNumber(0,total)

    for _,entry in ipairs(pool) do

        roll-=entry.Weight

        if roll<=0 then

            return entry.Name
        end
    end

    return pool[#pool].Name
end

-- PREPARE AND COMMIT REWARD

function Opening.Open(d,id,items)

    if type(id)~="string"
        or #id>32 then

        return false,"Invalid chest"
    end

    local allowed,reason=Core.CanOpen(d,id)

    if not allowed then

        return false,reason
    end

    if type(d.bag)~="table"
        or type(d.index)~="table"
        or type(d.treasureStats)~="table"
        or type(d.treasureIndex)~="table"
        or type(items)~="table"
        or not validNumber(d.cash) then

        return false,"Inventory unavailable"
    end

    local cfg=Config.Chests[id]
    local rewardCfg=Opening.MaterialRewards[id]

    local chestCount=d.treasureChests[id]
    local keyCount=d.treasureKeys[cfg.Key]

    if not validNumber(chestCount)
        or chestCount%1~=0
        or chestCount<1
        or not validNumber(keyCount)
        or keyCount%1~=0
        or keyCount<1 then

        return false,"Invalid inventory"
    end

    if not validNumber(d.treasureStats.Opened)
        or not validNumber(d.treasureStats.CashEarned) then

        return false,"Invalid statistics"
    end

    local pool=Opening.GetMaterialPool(

        items,
        cfg.World,
        rewardCfg.Rank
    )

    if #pool==0 then

        return false,"Material rewards unavailable"
    end

    local rolledCash=RNG:NextInteger(
        cfg.MinCash,cfg.MaxCash
    )

    local cash=math.min(
        rolledCash,MaxValue-d.cash
    )

    if cash<=0 then

        return false,"Cash limit reached"
    end

    local amount=RNG:NextInteger(

        rewardCfg.Min,
        rewardCfg.Max
    )

    local rewards={}

    for i=1,amount do

        local name=rollMaterial(pool)

        if name then

            rewards[name]=(rewards[name] or 0)+1
        end
    end

    -- VALIDATE EVERYTHING BEFORE CONSUMPTION

    for name,count in pairs(rewards) do

        local old=d.bag[name] or 0

        if not validNumber(old)
            or old%1~=0
            or old+count>MaxValue then

            return false,"Material inventory limit"
        end
    end

    -- COMMIT: NO YIELDS BETWEEN OPERATIONS

    d.treasureChests[id]-=1
    d.treasureKeys[cfg.Key]-=1

    d.cash+=cash

    for name,count in pairs(rewards) do

        d.bag[name]=(d.bag[name] or 0)+count

        d.index[name]=true
    end

    d.treasureIndex[id]=true

    d.treasureStats.Opened=math.min(

        MaxValue,
        d.treasureStats.Opened+1
    )

    d.treasureStats.CashEarned=math.min(

        MaxValue,
        d.treasureStats.CashEarned+cash
    )

    return true,{

        Chest=id,
        Key=cfg.Key,
        Cash=cash,
        Materials=rewards,
        Amount=amount,
        Rarity=cfg.Rarity
    }
end


-- VOLCANOTREASURES300J2
local VolcanoTarget = Opening

local VConfig = require(
    game.ReplicatedStorage.CYFR
        .VolcanoTreasures.TreasureConfig
)

local VCore = require(
    game.ServerScriptService.CYFRVolcanoTreasureCore
)

local originalOpen = VolcanoTarget.Open
local rng = Random.new()

local ranks = {
    Common=1,
    Uncommon=2,
    Rare=3,
    Epic=4,
    Legendary=5,
    Mythic=6,
    Divine=7,
    Celestial=8,
    Secret=9
}

local function validCount(value)

    return type(value) == "number"
        and value == value
        and value >= 0
        and value <= 9e15
        and value % 1 == 0
end

function VolcanoTarget.Open(d,id,items)

    if type(id) ~= "string" then
        return false,"Invalid chest"
    end

    if id:sub(1,3) ~= "W3_" then
        return originalOpen(d,id,items)
    end

    local shortId = id:sub(4)
    local cfg = VConfig.Chests[shortId]

    if not cfg then
        return false,"Unknown Volcano chest"
    end

    if d.saveOK ~= true then
        return false,"Data unavailable"
    end

    for _,field in ipairs({
        "treasureChests",
        "treasureKeys",
        "treasureIndex",
        "treasureStats",
        "bag",
        "index"
    }) do

        if type(d[field]) ~= "table" then
            return false,"Inventory unavailable"
        end
    end

    local key = "W3_"..cfg.Key

    local chestCount = d.treasureChests[id] or 0
    local keyCount = d.treasureKeys[key] or 0

    if not validCount(chestCount)
        or chestCount < 1 then

        return false,"You don't own this chest"
    end

    if not validCount(keyCount)
        or keyCount < 1 then

        return false,"Need "..VConfig.Keys[cfg.Key].Name
    end

    if not validCount(d.cash) then
        return false,"Invalid cash balance"
    end

    -- WORLD 3 MATERIALS ONLY

    local pool = {}
    local seen = {}
    local totalWeight = 0

    for _,item in ipairs(items) do

        local rank = ranks[item[4]]

        if (item.world or item.World or 1) == 3
            and rank
            and rank <= cfg.MaxRank
            and type(item[1]) == "string"
            and not seen[item[1]] then

            local weight = 2^(cfg.MaxRank-rank)

            seen[item[1]] = true
            totalWeight += weight

            table.insert(pool,{
                Name=item[1],
                Weight=weight
            })
        end
    end

    if #pool == 0 then
        return false,"Volcano materials unavailable"
    end

    local cash = VCore.RollCash(shortId)
    local amount = VCore.RollMaterials(shortId)

    if d.cash > 9e15-cash then
        return false,"Cash limit reached"
    end

    local rewards = {}

    for i=1,amount do

        local value = rng:NextNumber(0,totalWeight)
        local selected = pool[#pool].Name

        for _,entry in ipairs(pool) do

            value -= entry.Weight

            if value < 0 then
                selected = entry.Name
                break
            end
        end

        rewards[selected] =
            (rewards[selected] or 0)+1
    end

    for name,count in pairs(rewards) do

        local owned = d.bag[name] or 0

        if not validCount(owned)
            or owned > 9e15-count then

            return false,"Material inventory limit"
        end
    end

    local opened = d.treasureStats.Opened or 0
    local earned = d.treasureStats.CashEarned or 0

    if not validCount(opened)
        or not validCount(earned) then

        return false,"Invalid treasure statistics"
    end

    -- COMMIT: NO YIELDS DURING TRANSACTION

    d.treasureChests[id] = chestCount-1
    d.treasureKeys[key] = keyCount-1

    d.cash += cash

    for name,count in pairs(rewards) do

        d.bag[name] = (d.bag[name] or 0)+count
        d.index[name] = true
    end

    d.treasureIndex[id] = true

    d.treasureStats.Opened =
        math.min(9e15,opened+1)

    d.treasureStats.CashEarned =
        math.min(9e15,earned+cash)

    return true,{
        Chest=id,
        Key=key,
        Cash=cash,
        Materials=rewards,
        Amount=amount,
        Rarity=cfg.Rarity
    }
end



-- ACHIEVEMENTS310H

do
    local AchievementCore = require(
        game.ServerScriptService.CYFRAchievementCore
    )

    local original = Opening.Open

    assert(type(original)=="function")

    function Opening.Open(...)
        local args = table.pack(...)
        local results = table.pack(original(...))

        if results[1]==true then

            local ok,err = pcall(function()

                        local d = args[1]

        AchievementCore.Record(
            d,"TotalChestsOpened",1
        )

        local result = results[2]

        if type(result)=="table" then

            local cash = result.Cash

            if type(cash)=="number"
                and cash>0 then

                AchievementCore.Record(
                    d,"LifetimeCashEarned",
                    math.floor(cash)
                )
            end
        end
    

            end)

            if not ok then
                warn("Achievement hook:",err)
            end
        end

        return table.unpack(results,1,results.n)
    end
end

return Opening
