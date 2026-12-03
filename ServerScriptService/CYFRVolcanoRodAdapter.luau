
local RS=game:GetService("ReplicatedStorage")

local folder=RS.CYFR.VolcanoRods
local Config=require(folder.RodConfig)

local Adapter={}

function Adapter.GetRecipes()

    local catalog=Config.Recipes or Config.Rods
    local result={}

    local function add(id,r)

        assert(type(r)=="table")

        local recipe={
            name=r.name or r.Name,
            income=r.income or r.Income,
            cost=r.cost or r.Cost,
            rarity=r.rarity or r.Rarity,
            world=3,
            volcanoId=tostring(id)
        }

        assert(type(recipe.name)=="string")
        assert(type(recipe.income)=="number")
        assert(recipe.income>0)
        assert(recipe.income<9e15)
        assert(type(recipe.cost)=="table")
        assert(next(recipe.cost)~=nil)

        for name,amount in pairs(recipe.cost) do

            assert(type(name)=="string")
            assert(type(amount)=="number")
            assert(amount>0 and amount%1==0)
        end

        table.insert(result,recipe)
    end

    if Config.Order then

        for _,id in ipairs(Config.Order) do
            add(id,catalog[id])
        end

    else

        for i,r in ipairs(catalog) do
            add(r.Id or i,r)
        end
    end

    assert(#result==45)

    return result
end

function Adapter.GetBase(p)

    local id=p:GetAttribute("World3Base")

    if type(id)~="number" then
        return nil
    end

    local world=workspace:FindFirstChild(
        "CYFRWorld3"
    )

    local structures=world and
        world:FindFirstChild("VolcanoStructures300C")

    local bases=structures and
        structures:FindFirstChild("Bases")

    local base=bases and
        bases:FindFirstChild("Base"..id)

    if base and
        base:GetAttribute("OwnerUserId")==p.UserId then

        return base
    end

    return nil
end

function Adapter.Count(d,recipes,worldId)

    local count=0

    for _,id in ipairs(d.rods) do

        local r=recipes[id]

        if r and (r.world or 1)==worldId then
            count+=1
        end
    end

    return count
end

function Adapter.Render(p,d,recipes)

    local base=Adapter.GetBase(p)

    if not base then return end

    local models=folder:FindFirstChild("RodModels")

    if not models then return end

    for i=1,10 do

        local stand=base:FindFirstChild("Stand"..i)

        if stand then

            local old=stand:FindFirstChild("Rod")

            if old then
                old:Destroy()
            end
        end
    end

    local slot=0

    for _,id in ipairs(d.rods) do

        local recipe=recipes[id]

        if not recipe or recipe.world~=3 then
            continue
        end

        slot+=1

        if slot>10 then break end

        local stand=base:FindFirstChild(
            "Stand"..slot
        )

        local socket=stand and
            stand:FindFirstChild("RodSocket")

        local template=models:FindFirstChild(
            recipe.volcanoId
        ) or models:FindFirstChild(recipe.name)

        if not socket or not template
            or not template:IsA("Model") then

            continue
        end

        local model=template:Clone()
        model.Name="Rod"

        for _,obj in ipairs(model:GetDescendants()) do

            if obj:IsA("BasePart") then

                obj.Anchored=true
                obj.CanCollide=false
                obj.CanTouch=false
                obj.CanQuery=false
            end
        end

        model:PivotTo(socket.CFrame)

        local boxCF,boxSize=model:GetBoundingBox()

        local bottom=boxCF.Position.Y-boxSize.Y/2

        model:PivotTo(
            model:GetPivot()+Vector3.new(
                0,socket.Position.Y-bottom,0
            )
        )

        model:SetAttribute("RecipeId",id)
        model:SetAttribute("OwnerUserId",p.UserId)

        model.Parent=stand

        local gui=Instance.new("BillboardGui")
        gui.Name="RodIncomeDisplay"
        gui.Adornee=socket
        gui.Size=UDim2.fromOffset(180,55)
        gui.StudsOffset=Vector3.new(
            0,boxSize.Y+1,0
        )
        gui.AlwaysOnTop=true
        gui.MaxDistance=40
        gui.Parent=model

        local label=Instance.new("TextLabel")
        label.Size=UDim2.fromScale(1,1)
        label.BackgroundTransparency=1
        label.Text=recipe.name.."\n+$"
            ..string.format("%.2f",recipe.income/5)
            .."/sec"

        label.TextColor3=Color3.fromRGB(255,170,65)
        label.TextStrokeTransparency=.1
        label.TextScaled=true
        label.Font=Enum.Font.GothamBold
        label.Parent=gui
    end
end

return Adapter

