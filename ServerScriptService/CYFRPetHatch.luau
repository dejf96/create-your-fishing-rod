
local RS=game:GetService("ReplicatedStorage")

local Config=require(RS.CYFR.Pets.PetConfig)
local Eggs=require(RS.CYFR.Pets.EggConfig)
local Core=require(script.Parent.CYFRPetCore)

local Hatch={}
local rng=Random.new()

function Hatch.Open(player,d,eggId)
    -- VOLCANOPETS300H2

    if type(eggId)=="string"
        and eggId:sub(1,6)=="W3_EGG" then

        local Volcano=require(
            game.ServerScriptService
                .CYFRVolcanoPets
        )

        local egg=Volcano.GetEgg(eggId)

        if not egg then
            return false,"Invalid Volcano egg"
        end

        if type(d)~="table"
            or d.saveOK~=true then

            return false,"Data not ready"
        end

        if player:GetAttribute("CurrentWorld")~=3 then

            return false,"Travel to Volcano Island"
        end

        if type(d.pets)~="table"
            or type(d.petIndex)~="table" then

            return false,"Pets not ready"
        end

        if #d.pets>=Config.MaxInventory then

            return false,"Pet inventory full"
        end

        if type(d.cash)~="number"
            or d.cash~=d.cash
            or d.cash>9e15
            or d.cash<egg.Price then

            return false,"Not enough money"
        end

        local result=Volcano.Roll(eggId)

        if not result then

            return false,"Hatch failed"
        end

        -- No yield between reward and payment

        local ok,pet=Core.Add(
            d,result.Id,result.Variant
        )

        if not ok then
            return false,pet
        end

        
        d.cash -= egg.Price

        -- VOLCANOHATCH300H4

        local hatchRemote =
            game.ReplicatedStorage.CYFR
                .VolcanoPets:FindFirstChild("HatchResult")

        if hatchRemote
            and typeof(player) == "Instance"
            and player:IsA("Player") then

            hatchRemote:FireClient(player,{
                EggId=eggId,
                Id=result.Id,
                Variant=result.Variant
            })
        end



        return true,pet
    end



    if type(eggId)~="string" or #eggId>40 then
        return false,"Invalid egg"
    end

    local egg=Eggs.Eggs[eggId]

    if not egg then
        return false,"Egg not found"
    end

    if d.saveOK~=true then
        return false,"Data not ready"
    end

    if (player:GetAttribute("CurrentWorld") or 1)
        ~=egg.World then

        return false,"Wrong island"
    end

    if type(d.pets)~="table"
        or type(d.petIndex)~="table" then

        return false,"Pets not ready"
    end

    if #d.pets>=Config.MaxInventory then
        return false,"Pet inventory full"
    end

    if type(d.cash)~="number"
        or d.cash~=d.cash
        or d.cash==math.huge
        or d.cash<egg.Price then

        return false,"Not enough money"
    end

    local total=0

    for _,drop in ipairs(egg.Drops) do
        total+=drop.Weight
    end

    local roll=rng:NextNumber(0,total)
    local current=0
    local selected=egg.Drops[#egg.Drops].Id

    for _,drop in ipairs(egg.Drops) do

        current+=drop.Weight

        if roll<=current then
            selected=drop.Id
            break
        end
    end

    local ok,result=Core.Add(
        d,selected,"Normal"
    )

    if not ok then
        return false,result
    end

    d.cash -= egg.Price

    return true,result
end

return Hatch

