
local Config=require(
    game.ReplicatedStorage.CYFR.Pets.PetConfig
)

local Security={}

local variants={

    Normal=true,
    Shiny=true,
    Golden=true,
    Rainbow=true
}

function Security.Validate(d)

    if type(d)~="table"
        or type(d.pets)~="table" then

        return false,"Invalid inventory"
    end

    local seen={}
    local equipped=0
    local count=0

    for key,pet in pairs(d.pets) do

        count+=1

        if type(key)~="number"
            or key%1~=0
            or key<1
            or key>#d.pets then

            return false,"Invalid inventory slot"
        end

        if type(pet)~="table" then
            return false,"Invalid pet"
        end

        if type(pet.uid)~="string"
            or #pet.uid==0
            or #pet.uid>64 then

            return false,"Invalid UID"
        end

        if seen[pet.uid] then
            return false,"Duplicate UID"
        end

        seen[pet.uid]=true

        if type(pet.id)~="string"
            or not Config.Pets[pet.id] then

            return false,"Unknown pet ID"
        end

        if type(pet.variant)~="string"
            or not variants[pet.variant] then

            return false,"Invalid variant"
        end

        if pet.equipped then
            equipped+=1
        end
    end

    if count>Config.MaxInventory then
        return false,"Inventory limit exceeded"
    end

    if equipped>Config.MaxEquipped then
        return false,"Equipped limit exceeded"
    end

    return true
end

return Security

