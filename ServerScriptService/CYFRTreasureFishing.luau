
local SSS=game:GetService("ServerScriptService")

local Core=require(
    SSS.CYFRTreasureCore
)

local Config=require(
    game.ReplicatedStorage.CYFR
        .Treasures.TreasureConfig
)

local Fishing={}

local function finite(n)

    return type(n)=="number"
        and n==n
        and math.abs(n)<math.huge
end

function Fishing.GetLuck(d,magnetLuck,potionLuck,hasBase)

    local level=(d.up or {}).Luck or 1

    if not finite(level) then
        level=1
    end

    local luck=1+
        (math.clamp(level,1,20)-1)*.05

    if finite(magnetLuck) then

        luck*=math.max(1,magnetLuck)
    end

    if finite(potionLuck) then

        luck*=math.max(1,potionLuck)
    end

    local petModule=SSS:FindFirstChild(
        "CYFRPetCore"
    )

    if petModule then

        local PetCore=require(petModule)

        luck*=PetCore.GetBoost(d,"Luck")
    end

    local enchantModule=SSS:FindFirstChild(
        "CYFREnchantBonuses"
    )

    if enchantModule then

        local Bonuses=require(enchantModule)

        luck*=Bonuses.Global(
            d,"Luck",hasBase
        )
    end

    if not finite(luck) then

        return 1
    end

    return math.clamp(luck,1,4)
end

-- SERVER SIDE REWARD

function Fishing.Reward(d,world,luck)

    if d.saveOK~=true then
        return nil
    end

    if world~=1 and world~=2 then
        return nil
    end

    if type(d.treasureChests)~="table"
        or type(d.treasureKeys)~="table"
        or type(d.treasureStats)~="table"
        or type(d.treasureIndex)~="table" then

        return nil
    end

    local result={}

    local chest=Core.TryChestDrop(
        world,luck
    )

    if chest then

        local ok=Core.AddChest(
            d,chest,1
        )

        if ok then

            result.Chest=chest
        end
    end

    local key=Core.TryKeyDrop(
        world,luck
    )

    if key then

        local ok=Core.AddKey(
            d,key,1
        )

        if ok then

            result.Key=key
        end
    end

    if not result.Chest
        and not result.Key then

        return nil
    end

    return result
end

function Fishing.GetMessage(result)

    if not result then
        return ""
    end

    local names={}

    if Config.Chests[result.Chest] then

        table.insert(
            names,
            Config.Chests[result.Chest].Name
        )
    end

    if Config.Keys[result.Key] then

        table.insert(
            names,
            Config.Keys[result.Key].Name
        )
    end

    if #names==0 then
        return ""
    end

    return " | TREASURE: "
        ..table.concat(names," + ")
end


-- VOLCANOTREASURES300J2
local VolcanoTarget = Fishing

local VCore = require(
    game.ServerScriptService.CYFRVolcanoTreasureCore
)

local SharedCore = require(
    game.ServerScriptService.CYFRTreasureCore
)

local VConfig = require(
    game.ReplicatedStorage.CYFR
        .VolcanoTreasures.TreasureConfig
)

local originalReward = VolcanoTarget.Reward

function VolcanoTarget.Reward(d,world,luck)

    if world ~= 3 then
        return originalReward(d,world,luck)
    end

    if d.saveOK ~= true then
        return nil
    end

    local result = {}

    local chest = VCore.TryChestDrop(3,luck)
    local key = VCore.TryKeyDrop(3,luck)

    if chest then

        local id = "W3_"..chest

        if SharedCore.AddChest(d,id) then
            result.Chest = id
        end
    end

    if key then

        local id = "W3_"..key

        if SharedCore.AddKey(d,id) then
            result.Key = id
        end
    end

    if not result.Chest and not result.Key then
        return nil
    end

    return result
end

local originalMessage = VolcanoTarget.GetMessage

function VolcanoTarget.GetMessage(result)

    if type(result) == "table" then

        local chest = result.Chest
        local key = result.Key

        local message = {}

        if type(chest) == "string"
            and chest:sub(1,3) == "W3_" then

            local cfg = VConfig.Chests[chest:sub(4)]

            if cfg then
                table.insert(message,cfg.Name)
            end
        end

        if type(key) == "string"
            and key:sub(1,3) == "W3_" then

            local cfg = VConfig.Keys[key:sub(4)]

            if cfg then
                table.insert(message,cfg.Name)
            end
        end

        if #message > 0 then

            return " | TREASURE: "
                ..table.concat(message," + ")
        end
    end

    return originalMessage(result)
end


return Fishing
