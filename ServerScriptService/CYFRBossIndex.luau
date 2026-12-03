
local folder=game.ReplicatedStorage.CYFR.Bosses

local Config=require(folder.BossConfig)
local Goals=require(folder.IndexConfig)

local Index={}

local function finite(n)
    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

function Index.Init(d)

    local clean={}

    if type(d.bossIndexRewards)=="table" then

        for id,value in pairs(d.bossIndexRewards) do

            if Goals.Goals[id] and value==true then
                clean[id]=true
            end
        end
    end

    d.bossIndexRewards=clean
end

function Index.Count(d)

    local count=0

    if type(d.bossIndex)~="table" then
        return 0
    end

    for _,id in ipairs(Config.Order) do

        if d.bossIndex[id]==true then
            count+=1
        end
    end

    return count
end

function Index.Progress(d,id)

    local goal=Goals.Goals[id]

    if not goal then return 0 end

    if goal.Stat=="Collection" then
        return Index.Count(d)
    end

    local stats=d.bossStats

    if type(stats)~="table" then
        return 0
    end

    local value=stats[goal.Stat]

    if not finite(value) or value<0 then
        return 0
    end

    return value
end

function Index.Claim(d,id)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(id)~="string" or #id>40 then
        return false,"Invalid achievement"
    end

    local goal=Goals.Goals[id]

    if not goal then
        return false,"Unknown achievement"
    end

    if type(d.bossIndexRewards)~="table" then
        return false,"Index unavailable"
    end

    if d.bossIndexRewards[id]==true then
        return false,"Already claimed"
    end

    if Index.Progress(d,id)<goal.Goal then
        return false,"Achievement incomplete"
    end

    if not finite(d.cash)
        or d.cash<0
        or d.cash>9e15-goal.Cash then

        return false,"Cash limit reached"
    end

    -- NO YIELD BETWEEN VALIDATION AND COMMIT

    d.bossIndexRewards[id]=true
    d.cash+=goal.Cash

    return true,goal.Cash
end

return Index

