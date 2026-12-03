
local RS = game:GetService("ReplicatedStorage")
local HTTP = game:GetService("HttpService")

local Config = require(
    RS.CYFR.Pets.PetConfig
)

local Core = {}

local function findPet(d,uid)

    for i,pet in ipairs(d.pets) do

        if pet.uid == uid then
            return pet,i
        end
    end

    return nil
end

function Core.Init(d)

    local clean = {}
    local used = {}
    local equipped = 0

    if type(d.pets) == "table" then

        for _,pet in ipairs(d.pets) do

            if #clean >= Config.MaxInventory then
                break
            end

            if type(pet) == "table"
                and type(pet.uid) == "string"
                and #pet.uid <= 64
                and #pet.uid > 0
                and not used[pet.uid]
                and Config.Pets[pet.id] then

                local variant = Config.Variants[
                    pet.variant
                ] and pet.variant or "Normal"

                local active =
                    pet.equipped == true
                    and equipped < Config.MaxEquipped

                if active then
                    equipped += 1
                end

                used[pet.uid] = true

                table.insert(clean,{
                    uid = pet.uid,
                    id = pet.id,
                    variant = variant,
                    equipped = active,
                    locked = pet.locked == true
                })
            end
        end
    end

    d.pets = clean

    local index = {}

    if type(d.petIndex) == "table" then

        for id,value in pairs(d.petIndex) do

            if Config.Pets[id] and value == true then
                index[id] = true
            end
        end
    end

    for _,pet in ipairs(clean) do
        index[pet.id] = true
    end

    d.petIndex = index
end

function Core.Add(d,id,variant)

    if not Config.Pets[id] then
        return false,"Invalid pet"
    end

    if #d.pets >= Config.MaxInventory then
        return false,"Inventory full"
    end

    variant = variant or "Normal"

    if not Config.Variants[variant] then
        return false,"Invalid variant"
    end

    local pet = {
        uid = HTTP:GenerateGUID(false),
        id = id,
        variant = variant,
        equipped = false,
        locked = false
    }

    table.insert(d.pets,pet)
    d.petIndex[id] = true

    return true,pet
end

function Core.Equip(d,uid)

    local pet = findPet(d,uid)

    if not pet then
        return false,"Pet not found"
    end

    if pet.equipped then
        return true
    end

    local count = 0

    for _,other in ipairs(d.pets) do

        if other.equipped then
            count += 1
        end
    end

    if count >= Config.MaxEquipped then
        return false,"Equip limit reached"
    end

    pet.equipped = true

    return true
end

function Core.Unequip(d,uid)

    local pet = findPet(d,uid)

    if not pet then
        return false,"Pet not found"
    end

    pet.equipped = false

    return true
end

function Core.UnequipAll(d)

    for _,pet in ipairs(d.pets) do
        pet.equipped = false
    end

    return true
end

function Core.SetLocked(d,uid,locked)

    local pet = findPet(d,uid)

    if not pet then
        return false,"Pet not found"
    end

    pet.locked = locked == true

    return true
end

function Core.Delete(d,uid)

    local pet,index = findPet(d,uid)

    if not pet then
        return false,"Pet not found"
    end

    if pet.locked then
        return false,"Pet is locked"
    end

    if pet.equipped then
        return false,"Unequip pet first"
    end

    table.remove(d.pets,index)

    return true
end

function Core.GetBoost(d,bonus)

    local total = 1

    for _,pet in ipairs(d.pets or {}) do

        if pet.equipped then

            local cfg = Config.Pets[pet.id]

            if cfg and cfg.Bonus == bonus then

                total += cfg.Power
                    *(Config.Variants[pet.variant] or 1)
            end
        end
    end

    return total
end

function Core.Snapshot(d)

    local result = {}

    for _,pet in ipairs(d.pets) do

        table.insert(result,{
            uid = pet.uid,
            id = pet.id,
            variant = pet.variant,
            equipped = pet.equipped,
            locked = pet.locked
        })
    end

    return result
end

return Core

