
local Config=require(
    game.ReplicatedStorage.CYFR
        .VolcanoMagnets.MagnetConfig
)

local Core={}

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

local function validCash(d)

    return type(d)=="table"
        and d.saveOK==true
        and finite(d.cash)
        and d.cash>=0
        and d.cash<=9e15
end

function Core.Init(d)

    local owned={}

    if type(d.volcanoMagnets)=="table" then

        for _,id in ipairs(Config.Order) do

            if d.volcanoMagnets[id]==true then
                owned[id]=true
            end
        end
    end

    d.volcanoMagnets=owned

    local equipped=d.volcanoEquippedMagnet

    if type(equipped)~="string"
        or not owned[equipped] then

        d.volcanoEquippedMagnet=""
    end

    local upgrades={}

    for _,stat in ipairs(Config.UpgradeOrder) do

        local value=0

        if type(d.volcanoUpgrades)=="table" then

            value=d.volcanoUpgrades[stat]
        end

        if not finite(value) then
            value=0
        end

        upgrades[stat]=math.clamp(
            math.floor(value),
            0,Config.MaxUpgradeLevel
        )
    end

    d.volcanoUpgrades=upgrades
end

function Core.GetMagnet(id)

    if type(id)~="string" then
        return nil
    end

    return Config.Magnets[id]
end

function Core.Buy(d,id,currentWorld)

    if not validCash(d) then
        return false,"Data unavailable"
    end

    if currentWorld~=3 then
        return false,"Travel to Volcano Island"
    end

    local cfg=Core.GetMagnet(id)

    if not cfg then
        return false,"Invalid magnet"
    end

    if type(d.volcanoMagnets)~="table" then
        return false,"Inventory unavailable"
    end

    if d.volcanoMagnets[id]==true then
        return false,"Already owned"
    end

    if d.cash<cfg.Price then
        return false,"Not enough cash"
    end

    d.cash-=cfg.Price
    d.volcanoMagnets[id]=true
    d.volcanoEquippedMagnet=id

    return true,cfg.Name
end

function Core.Equip(d,id,currentWorld)

    if not validCash(d) then
        return false,"Data unavailable"
    end

    if currentWorld~=3 then
        return false,"Wrong world"
    end

    if not Core.GetMagnet(id) then
        return false,"Invalid magnet"
    end

    if type(d.volcanoMagnets)~="table"
        or d.volcanoMagnets[id]~=true then

        return false,"Magnet not owned"
    end

    d.volcanoEquippedMagnet=id

    return true
end

function Core.GetUpgradePrice(stat,level)

    if type(stat)~="string" then
        return nil
    end

    local cfg=Config.Upgrades[stat]

    if not cfg
        or not finite(level)
        or level%1~=0
        or level<0
        or level>=Config.MaxUpgradeLevel then

        return nil
    end

    return math.floor(
        cfg.BasePrice*cfg.Growth^level
    )
end

function Core.Upgrade(
    d,stat,currentWorld,expectedLevel
)

    if not validCash(d) then
        return false,"Data unavailable"
    end

    if currentWorld~=3 then
        return false,"Wrong world"
    end

    if type(stat)~="string"
        or not Config.Upgrades[stat] then

        return false,"Invalid upgrade"
    end

    if type(d.volcanoUpgrades)~="table" then
        return false,"Upgrades unavailable"
    end

    local level=d.volcanoUpgrades[stat]

    if level~=expectedLevel then
        return false,"Upgrade level changed"
    end

    local price=Core.GetUpgradePrice(
        stat,level
    )

    if not price then
        return false,"Invalid or maximum level"
    end

    if d.cash<price then
        return false,"Not enough cash"
    end

    d.cash-=price
    d.volcanoUpgrades[stat]=level+1

    return true,level+1
end

function Core.GetBoosts(d,currentWorld)

    local result={
        Luck=1,
        Strength=1,
        Speed=1,
        Range=60
    }

    if type(d)~="table"
        or currentWorld~=3 then

        return result
    end

    local id=d.volcanoEquippedMagnet
    local cfg=Core.GetMagnet(id)

    if cfg
        and type(d.volcanoMagnets)=="table"
        and d.volcanoMagnets[id]==true then

        result.Luck=cfg.Luck
        result.Strength=cfg.Strength
        result.Speed=cfg.Speed
        result.Range=cfg.Range
    end

    local upgrades=d.volcanoUpgrades

    if type(upgrades)~="table" then
        upgrades={}
    end

    for _,stat in ipairs(Config.UpgradeOrder) do

        local level=upgrades[stat]

        if not finite(level) then
            level=0
        end

        level=math.clamp(
            math.floor(level),
            0,Config.MaxUpgradeLevel
        )

        local bonus=
            Config.Upgrades[stat].Bonus*level

        if stat=="Range" then

            result.Range+=bonus

        else

            result[stat]*=1+bonus
        end
    end

    result.Luck=math.min(
        result.Luck,Config.MaxLuck
    )

    result.Strength=math.min(
        result.Strength,Config.MaxStrength
    )

    result.Speed=math.min(
        result.Speed,Config.MaxSpeed
    )

    result.Range=math.min(
        result.Range,Config.MaxRange
    )

    return result
end

return Core

