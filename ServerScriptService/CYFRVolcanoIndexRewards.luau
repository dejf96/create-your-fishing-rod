local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local C = require(
    RS.CYFR.VolcanoIndex.IndexConfig
)

local M = require(SSS.CYFRVolcanoMaterialIndex)
local R = require(SSS.CYFRVolcanoRodIndex)

local Rewards = {}

function Rewards.Init(d)

    if type(d.volcanoIndexClaims)~="table" then
        d.volcanoIndexClaims = {}
    end
end

function Rewards.Snapshot(d)

    Rewards.Init(d)

    local result = {}

    for kind,list in pairs(C.Rewards) do

        for goal in pairs(list) do

            local key = kind.."_"..goal

            result[key] =
                d.volcanoIndexClaims[key]==true
        end
    end

    return result
end

function Rewards.Claim(d,kind,goal,world)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable."
    end

    if world~=3 then
        return false,"Wrong world."
    end

    if kind~="Materials" and kind~="Rods" then
        return false,"Invalid collection."
    end

    if type(goal)~="number"
        or goal~=math.floor(goal) then

        return false,"Invalid goal."
    end

    local amount = C.Rewards[kind][goal]

    if not amount then
        return false,"Unknown reward."
    end

    Rewards.Init(d)

    local key = kind.."_"..goal

    if d.volcanoIndexClaims[key] then
        return false,"Already claimed."
    end

    local count

    if kind=="Materials" then
        count = M.Count(d)
    else
        count = R.Count(d)
    end

    if count<goal then
        return false,"Discover more items."
    end

    local cash = d.cash

    if type(cash)~="number"
        or cash~=cash
        or cash<0
        or cash>9e15-amount then

        return false,"Invalid cash balance."
    end

    d.volcanoIndexClaims[key] = true
    d.cash += amount

    return true,amount
end

return Rewards
