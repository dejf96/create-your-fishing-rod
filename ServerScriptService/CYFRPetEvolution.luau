
local RS=game:GetService("ReplicatedStorage")
local Config=require(RS.CYFR.Pets.PetConfig)

local Evolution={}

Evolution.Rules={
    Normal={Target="Shiny",Cost=5},
    Shiny={Target="Golden",Cost=3},
    Golden={Target="Rainbow",Cost=3}
}

function Evolution.Merge(d,uid)

    if type(uid)~="string" or #uid>64 then
        return false,"Invalid pet"
    end

    if type(d.pets)~="table" then
        return false,"Pets not ready"
    end

    local selected=nil

    for _,pet in ipairs(d.pets) do

        if pet.uid==uid then
            selected=pet
            break
        end
    end

    if not selected then
        return false,"Pet not found"
    end

    if selected.locked or selected.equipped then
        return false,"Unequip and unlock pet first"
    end

    local rule=Evolution.Rules[selected.variant]

    if not rule then
        return false,"Maximum evolution reached"
    end

    if not Config.Pets[selected.id] then
        return false,"Invalid pet"
    end

    local candidates={}

    for i,pet in ipairs(d.pets) do

        if pet.uid~=selected.uid
            and pet.id==selected.id
            and pet.variant==selected.variant
            and not pet.locked
            and not pet.equipped then

            table.insert(candidates,i)
        end
    end

    local needed=rule.Cost-1

    if #candidates<needed then

        return false,
            "Need "..rule.Cost..
            " identical "..selected.variant.." pets"
    end

    local remove={}

    for i=1,needed do
        table.insert(remove,candidates[i])
    end

    table.sort(remove,function(a,b)
        return a>b
    end)

    for _,index in ipairs(remove) do
        table.remove(d.pets,index)
    end

    selected.variant=rule.Target

    return true,selected
end

return Evolution

