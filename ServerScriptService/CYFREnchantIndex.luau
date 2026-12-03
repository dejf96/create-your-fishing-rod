
local Config=require(
    game.ReplicatedStorage.CYFR
        .Enchantments.IndexConfig
)

local Index={}

function Index.Init(d)

    local old=d.enchantIndexRewards

    local clean={}

    if type(old)=="table" then

        for _,goal in ipairs(Config.Goals) do

            local key=tostring(goal)

            if old[key]==true then

                clean[key]=true
            end
        end
    end

    d.enchantIndexRewards=clean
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

        return false,"Invalid milestone"
    end

    if type(d.enchantIndexRewards)~="table" then

        return false,"Index unavailable"
    end

    local key=tostring(goal)

    if d.enchantIndexRewards[key]==true then

        return false,"Reward already claimed"
    end

    local count=Config.Count(d.enchantIndex)

    if count<goal then

        return false,"Discover more enchants"
    end

    if type(d.cash)~="number"
        or d.cash~=d.cash
        or d.cash<0
        or d.cash>9e15-reward then

        return false,"Invalid cash balance"
    end

    -- ATOMIC IN-MEMORY TRANSACTION

    d.enchantIndexRewards[key]=true

    d.cash+=reward

    return true,reward
end

return Index

