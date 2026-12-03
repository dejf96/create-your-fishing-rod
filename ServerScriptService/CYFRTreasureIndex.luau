
local Core=require(
    game.ServerScriptService.CYFRTreasureCore
)

local Config=require(
    game.ReplicatedStorage.CYFR
        .Treasures.IndexConfig
)

local Index={}

local MaxCash=9e15

function Index.Init(d)

    local old=type(d.treasureIndexRewards)=="table"
        and d.treasureIndexRewards or {}

    local clean={}

    for _,goal in ipairs(Config.Goals) do

        local key=tostring(goal)

        if old[key]==true or old[goal]==true then

            clean[key]=true
        end
    end

    d.treasureIndexRewards=clean
end

function Index.Claim(d,goal)

    if d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(goal)~="number"
        or goal~=goal
        or goal%1~=0 then

        return false,"Invalid reward"
    end

    local reward=Config.Rewards[goal]

    if not reward then

        return false,"Unknown reward"
    end

    if type(d.treasureIndexRewards)~="table"
        or type(d.treasureIndex)~="table" then

        return false,"Index unavailable"
    end

    local key=tostring(goal)

    if d.treasureIndexRewards[key]==true then

        return false,"Reward already claimed"
    end

    if Core.GetDiscoveredCount(d)<goal then

        return false,"Not enough discoveries"
    end

    if type(d.cash)~="number"
        or d.cash~=d.cash
        or d.cash<0
        or d.cash>MaxCash-reward then

        return false,"Cash limit reached"
    end

    -- ATOMIC IN-MEMORY REWARD

    d.treasureIndexRewards[key]=true
    d.cash+=reward

    return true,reward
end

return Index

