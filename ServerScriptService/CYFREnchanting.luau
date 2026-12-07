-- VOLCANOENCHANT300I2

local HTTP=game:GetService("HttpService")

local Core=require(
    game.ServerScriptService.CYFREnchantCore
)

local Enchanting={}

-- INITIALIZE EXISTING RODS

function Enchanting.Init(d)

    Core.Init(d)

    if type(d.rodUIDs)~="table" then
        d.rodUIDs={}
    end

    local cleanUIDs={}
    local cleanEnchants={}
    local seen={}

    for i,recipeId in ipairs(d.rods or {}) do

        local uid=d.rodUIDs[i]

        if type(uid)~="string"
            or #uid==0
            or #uid>64
            or seen[uid] then

            uid=HTTP:GenerateGUID(false)

        else

            local enchant=d.rodEnchants[uid]

            if Core.Validate(enchant) then

                cleanEnchants[uid]={
                    Id=enchant.Id,
                    Level=enchant.Level
                }
            end
        end

        seen[uid]=true
        cleanUIDs[i]=uid
    end

    d.rodUIDs=cleanUIDs
    d.rodEnchants=cleanEnchants

    local cleanIndex={}

    for key,value in pairs(d.enchantIndex) do

        if type(key)=="string"
            and value==true then

            local id,level=key:match(
                "^(%a+)_(%d+)$"
            )

            if Core.Validate({
                Id=id,
                Level=tonumber(level)
            }) then

                cleanIndex[key]=true
            end
        end
    end

    d.enchantIndex=cleanIndex

    for _,enchant in pairs(cleanEnchants) do
        Core.Discover(d,enchant)
    end
end

-- NEW ROD ID

function Enchanting.AddRod(d)

    local uid=HTTP:GenerateGUID(false)

    d.rodUIDs[#d.rods]=uid

    return uid
end

-- REMOVE ROD ENCHANT

function Enchanting.RemoveRod(d,index)

    local uid=d.rodUIDs[index]

    if uid then

        d.rodEnchants[uid]=nil

        table.remove(d.rodUIDs,index)
    end
end

-- FIND OWNED ROD

function Enchanting.FindRod(d,uid)

    if type(uid)~="string"
        or #uid==0
        or #uid>64 then

        return nil
    end

    for i,current in ipairs(d.rodUIDs or {}) do

        if current==uid then

            return i,d.rods[i]
        end
    end
end

-- ENCHANT COST

function Enchanting.GetCost(recipe)

    if type(recipe)~="table"
        or type(recipe.cost)~="table" then

        return nil
    end

    local materials={}

    for name,amount in pairs(recipe.cost) do

        if type(name)=="string"
            and type(amount)=="number"
            and amount>0 then

            table.insert(materials,{
                Name=name,
                Amount=amount
            })
        end
    end

    table.sort(materials,function(a,b)

        if a.Amount==b.Amount then
            return a.Name<b.Name
        end

        return a.Amount>b.Amount
    end)

    if #materials==0 then
        return nil
    end

    local cost={}

    cost[materials[1].Name]=5

    if #materials>1 then

        cost[materials[#materials].Name]=1

    else

        cost[materials[1].Name]=6
    end

    return {
        Cash=(recipe.world or 1)==3 and 5000000 or (recipe.world or 1)==2
            and 250000 or 25000,

        Materials=cost
    }
end

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

-- SERVER ENCHANT TRANSACTION

function Enchanting.Roll(
    d,uid,recipes,currentWorld
)

    if d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(d.rodUIDs)~="table"
        or type(d.rodEnchants)~="table"
        or type(d.bag)~="table" then

        return false,"Enchant data unavailable"
    end

    local index,recipeId=
        Enchanting.FindRod(d,uid)

    if not index then

        return false,"Rod not found"
    end

    local recipe=recipes[recipeId]

    if not recipe then

        return false,"Invalid recipe"
    end

    if (recipe.world or 1)~=currentWorld then

        return false,"Visit the correct island"
    end

    local cost=Enchanting.GetCost(recipe)

    if not cost then

        return false,"Invalid enchant cost"
    end

    if not finite(d.cash)
        or d.cash<cost.Cash then

        return false,"Not enough cash"
    end

    for material,amount in pairs(cost.Materials) do

        local owned=d.bag[material] or 0

        if not finite(owned)
            or owned<amount then

            return false,"Missing "..material
        end
    end

    local enchant=Core.Roll(currentWorld)

    if not Core.Validate(enchant) then

        return false,"Enchant roll failed"
    end

    -- COMMIT WITHOUT YIELDING

    d.cash-=cost.Cash

    for material,amount in pairs(cost.Materials) do

        d.bag[material]-=amount
    end

    d.rodEnchants[uid]=enchant

    Core.Discover(d,enchant)

    return true,enchant
end


-- ACHIEVEMENTS310H

do
    local AchievementCore = require(
        game.ServerScriptService.CYFRAchievementCore
    )

    local original = Enchanting.Roll

    assert(type(original)=="function")

    function Enchanting.Roll(...)
        local args = table.pack(...)
        local results = table.pack(original(...))

        if results[1]==true then

            local ok,err = pcall(function()

                        local d = args[1]

        AchievementCore.Record(
            d,"TotalEnchants",1
        )
    

            end)

            if not ok then
                warn("Achievement hook:",err)
            end
        end

        return table.unpack(results,1,results.n)
    end
end

return Enchanting

