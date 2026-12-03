local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local root = RS.CYFR

local C = require(root.VolcanoIndex.MasteryConfig)

local M = require(SSS.CYFRVolcanoMaterialIndex)
local R = require(SSS.CYFRVolcanoRodIndex)

local QC = require(root.VolcanoQuests.QuestConfig)
local BC = require(root.VolcanoBosses.BossConfig)

local Mastery = {}

local permanent = {}

for _,id in ipairs(QC.Order) do

    local quest = QC.Quests[id]

    if not quest.Period then

        assert(type(quest.Target)=="number")
        assert(quest.Target>0)

        table.insert(permanent,id)
    end
end

assert(#permanent==20,
    "Expected 20 permanent quests!")

assert(#BC.Order==6,
    "Expected 6 volcano bosses!")

function Mastery.Snapshot(d)

    local materials = M.Count(d)
    local rods = R.Count(d)

    local quests = 0
    local bosses = 0

    local progress =
        type(d.volcanoQuestProgress)=="table"
        and d.volcanoQuestProgress or {}

    local bossIndex =
        type(d.volcanoBossIndex)=="table"
        and d.volcanoBossIndex or {}

    for _,id in ipairs(permanent) do

        local value = progress[id]

        if type(value)=="number"
            and value>=QC.Quests[id].Target then

            quests += 1
        end
    end

    for _,id in ipairs(BC.Order) do

        if bossIndex[id]==true then
            bosses += 1
        end
    end

    -- Integer progression calculation.

    local units =
        materials*4
        +rods*4
        +quests*9
        +bosses*30

    local percent = units/720*100

    local level = 0
    local nextLevel
    local available = 0
    local claims = {}

    local saved =
        type(d.volcanoIndexClaims)=="table"
        and d.volcanoIndexClaims or {}

    for i,cfg in ipairs(C.Levels) do

        local reached =
            units*100>=cfg.Required*720

        local claimed =
            saved["Mastery_"..i]==true

        claims[i] = {
            Reached=reached,
            Claimed=claimed
        }

        if reached then

            level = i

            if not claimed then
                available += cfg.Reward
            end

        elseif not nextLevel then

            nextLevel = i
        end
    end

    return {
        Percent=percent,
        Level=level,
        NextLevel=nextLevel,

        Materials=materials,
        Rods=rods,
        Quests=quests,
        Bosses=bosses,

        Claims=claims,
        AvailableCash=available
    }
end

function Mastery.Claim(d,level,world)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable."
    end

    if world~=3 then
        return false,"Visit Volcano Island."
    end

    if type(level)~="number"
        or level~=math.floor(level)
        or not C.Levels[level] then

        return false,"Invalid mastery level."
    end

    local snapshot = Mastery.Snapshot(d)
    local status = snapshot.Claims[level]

    if status.Claimed then
        return false,"Already claimed."
    end

    if not status.Reached then
        return false,"More progress required."
    end

    local reward = C.Levels[level].Reward

    if type(d.cash)~="number"
        or d.cash~=d.cash
        or d.cash<0
        or d.cash>9e15-reward then

        return false,"Invalid cash balance."
    end

    if type(d.volcanoIndexClaims)~="table" then

        d.volcanoIndexClaims = {}
    end

    d.volcanoIndexClaims[
        "Mastery_"..level
    ] = true

    d.cash += reward

    return true,reward
end

return Mastery
