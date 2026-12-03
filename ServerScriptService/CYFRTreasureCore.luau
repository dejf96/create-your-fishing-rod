
local Config=require(
    game.ReplicatedStorage.CYFR
        .Treasures.TreasureConfig
)

local Core={}
local RNG=Random.new()

local function validAmount(amount)

    return type(amount)=="number"
        and amount==amount
        and amount>0
        and amount<math.huge
        and amount%1==0
end

local function cleanCount(value,max)

    if type(value)~="number"
        or value~=value
        or math.abs(value)==math.huge then

        return 0
    end

    return math.clamp(
        math.floor(value),0,max
    )
end

-- INITIALIZE AND SANITIZE DATA

function Core.Init(d)

    local oldChests=type(d.treasureChests)=="table"
        and d.treasureChests or {}

    local oldKeys=type(d.treasureKeys)=="table"
        and d.treasureKeys or {}

    local oldIndex=type(d.treasureIndex)=="table"
        and d.treasureIndex or {}

    local oldStats=type(d.treasureStats)=="table"
        and d.treasureStats or {}

    local chests={}
    local keys={}
    local index={}

    local remaining=Config.MaxChests

    for _,id in ipairs(Config.Order) do

        local count=cleanCount(
            oldChests[id],remaining
        )

        chests[id]=count

        remaining-=count

        if oldIndex[id]==true or count>0 then
            index[id]=true
        end
    end

    for _,id in ipairs(Config.KeyOrder) do

        keys[id]=cleanCount(
            oldKeys[id],Config.MaxKeys
        )
    end

    d.treasureChests=chests
    d.treasureKeys=keys
    d.treasureIndex=index

    d.treasureStats={

        Found=cleanCount(
            oldStats.Found,9e15
        ),

        Opened=cleanCount(
            oldStats.Opened,9e15
        ),

        KeysFound=cleanCount(
            oldStats.KeysFound,9e15
        ),

        CashEarned=cleanCount(
            oldStats.CashEarned,9e15
        )
    }
end

-- INVENTORY COUNTS

function Core.GetChestCount(d)

    local total=0

    for _,id in ipairs(Config.Order) do

        total+=cleanCount(
            (d.treasureChests or {})[id],
            Config.MaxChests
        )
    end

    return total
end

function Core.GetKeyCount(d,id)

    if not Config.Keys[id] then
        return 0
    end

    return cleanCount(
        (d.treasureKeys or {})[id],
        Config.MaxKeys
    )
end

-- WEIGHTED SERVER ROLLS

local function weightedRoll(
    order,entries,world
)

    if world~=1 and world~=2 then
        return nil
    end

    local total=0

    for _,id in ipairs(order) do

        local cfg=entries[id]

        if cfg.World==world then
            total+=cfg.Weight
        end
    end

    if total<=0 then return nil end

    local roll=RNG:NextInteger(1,total)

    for _,id in ipairs(order) do

        local cfg=entries[id]

        if cfg.World==world then

            roll-=cfg.Weight

            if roll<=0 then
                return id
            end
        end
    end

    return nil
end

function Core.RollChest(world)

    return weightedRoll(
        Config.Order,
        Config.Chests,
        world
    )
end

function Core.RollKey(world)

    return weightedRoll(
        Config.KeyOrder,
        Config.Keys,
        world
    )
end

-- LUCK BASED DROP CHANCE

local function safeLuck(luck)

    if type(luck)~="number"
        or luck~=luck
        or math.abs(luck)==math.huge then

        return 1
    end

    return math.clamp(luck,1,4)
end

function Core.GetChestChance(luck)

    return math.min(
        Config.MaxChestChance,
        Config.BaseChestChance*safeLuck(luck)
    )
end

function Core.GetKeyChance(luck)

    return math.min(
        Config.MaxKeyChance,
        Config.BaseKeyChance*safeLuck(luck)
    )
end

function Core.TryChestDrop(world,luck)

    if RNG:NextNumber()
        >=Core.GetChestChance(luck) then

        return nil
    end

    return Core.RollChest(world)
end

function Core.TryKeyDrop(world,luck)

    if RNG:NextNumber()
        >=Core.GetKeyChance(luck) then

        return nil
    end

    return Core.RollKey(world)
end

-- ADD CHESTS

function Core.AddChest(d,id,amount)

    if d.saveOK~=true then
        return false,"Data unavailable"
    end

    if type(id)~="string"
        or not Config.Chests[id] then

        return false,"Invalid chest"
    end

    if not validAmount(amount) then
        return false,"Invalid amount"
    end

    if type(d.treasureChests)~="table"
        or type(d.treasureIndex)~="table"
        or type(d.treasureStats)~="table" then

        return false,"Inventory unavailable"
    end

    if Core.GetChestCount(d)+amount
        >Config.MaxChests then

        return false,"Chest inventory full"
    end

    d.treasureChests[id]=
        (d.treasureChests[id] or 0)+amount

    d.treasureIndex[id]=true

    d.treasureStats.Found=math.min(
        9e15,d.treasureStats.Found+amount
    )

    return true
end

-- ADD KEYS

function Core.AddKey(d,id,amount)

    if d.saveOK~=true then
        return false,"Data unavailable"
    end

    if type(id)~="string"
        or not Config.Keys[id] then

        return false,"Invalid key"
    end

    if not validAmount(amount) then
        return false,"Invalid amount"
    end

    if type(d.treasureKeys)~="table"
        or type(d.treasureStats)~="table" then

        return false,"Inventory unavailable"
    end

    local count=Core.GetKeyCount(d,id)

    if count+amount>Config.MaxKeys then
        return false,"Key inventory full"
    end

    d.treasureKeys[id]=count+amount

    d.treasureStats.KeysFound=math.min(
        9e15,d.treasureStats.KeysFound+amount
    )

    return true
end

-- OPENING VALIDATION

function Core.CanOpen(d,id)

    if d.saveOK~=true then
        return false,"Data unavailable"
    end

    if type(id)~="string" then
        return false,"Invalid chest"
    end

    local cfg=Config.Chests[id]

    if not cfg then
        return false,"Unknown chest"
    end

    if type(d.treasureChests)~="table"
        or type(d.treasureKeys)~="table" then

        return false,"Inventory unavailable"
    end

    if cleanCount(
        d.treasureChests[id],Config.MaxChests
    )<1 then

        return false,"You do not own this chest"
    end

    if Core.GetKeyCount(d,cfg.Key)<1 then

        return false,"Missing "..Config.Keys[cfg.Key].Name
    end

    return true
end

-- COLLECTION

function Core.GetDiscoveredCount(d)

    local count=0

    for _,id in ipairs(Config.Order) do

        if (d.treasureIndex or {})[id]==true then

            count+=1
        end
    end

    return count
end

-- SAFE CLIENT SNAPSHOT

function Core.Snapshot(d)

    return {
        Chests=table.clone(d.treasureChests or {}),
        Keys=table.clone(d.treasureKeys or {}),
        Index=table.clone(d.treasureIndex or {}),
        Stats=table.clone(d.treasureStats or {})
    }
end

return Core

