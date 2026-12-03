
local Core=require(
    game.ServerScriptService.CYFREnchantCore
)

local Config=require(
    game.ReplicatedStorage.CYFR
        .Enchantments.EnchantConfig
)

local FX={}

local function getPart(rod)

    if rod:IsA("BasePart") then
        return rod
    end

    if rod:IsA("Model") and rod.PrimaryPart then
        return rod.PrimaryPart
    end

    return rod:FindFirstChildWhichIsA(
        "BasePart",true
    )
end

function FX.Clear(rod)

    for _,obj in ipairs(rod:GetDescendants()) do

        if obj.Name=="EnchantFX220G" then
            obj:Destroy()
        end
    end
end

function FX.Apply(rod,enchant)
    -- VOLCANOENCHANT300I4

    if typeof(rod) == "Instance" then

        local folder = game.ReplicatedStorage.CYFR
            .VolcanoEnchantments

        local config = require(folder.EnchantConfig)

        local cfg = type(enchant) == "table"
            and config.Enchants[enchant.Id]

        local level = type(enchant) == "table"
            and enchant.Level

        local valid = cfg
            and type(level) == "number"
            and level >= 1
            and level <= 5
            and level % 1 == 0

        local key = valid
            and string.format("%s_%d",enchant.Id,level)
            or ""

        local existing = rod:FindFirstChild(
            "VolcanoEnchantAura",true
        )

        if existing
            and existing:GetAttribute("EffectKey") == key
            and valid then

            return
        end

        if existing then
            existing:Destroy()
        end

        if valid then

            local target

            if rod:IsA("BasePart") then
                target = rod
            elseif rod:IsA("Model") then
                target = rod.PrimaryPart
            end

            target = target
                or rod:FindFirstChildWhichIsA(
                    "BasePart",true
                )

            if target then

                local template = folder.EnchantEffects
                    :FindFirstChild(enchant.Id)

                if template then

                    local aura = template:Clone()

                    aura.Name = "VolcanoEnchantAura"
                    aura:SetAttribute("EffectKey",key)

                    for _,obj in ipairs(
                        aura:GetDescendants()
                    ) do

                        if obj:IsA("ParticleEmitter") then

                            obj.Rate = math.min(
                                16,obj.Rate+level
                            )

                        elseif obj:IsA("PointLight") then

                            obj.Brightness = math.min(
                                1.5,.4+level*.2
                            )
                        end
                    end

                    aura.Parent = target
                end
            end
        end
    end



    if not rod then return end

    local part=getPart(rod)

    if not part then return end

    local old=part:FindFirstChild(
        "EnchantFX220G"
    )

    if not Core.Validate(enchant) then

        FX.Clear(rod)

        return
    end

    local signature=enchant.Id
        ..":"..enchant.Level

    if old and old:GetAttribute("Signature")
        ==signature then

        return
    end

    FX.Clear(rod)

    local cfg=Config.Enchants[enchant.Id]
    local level=enchant.Level
    local color=cfg.Color

    local special=enchant.Id=="Divine"
        or enchant.Id=="Secret"

    -- FX ATTACHMENT

    local attachment=Instance.new("Attachment")

    attachment.Name="EnchantFX220G"

    attachment:SetAttribute(
        "Signature",signature
    )

    attachment:SetAttribute(
        "EnchantId",enchant.Id
    )

    attachment:SetAttribute(
        "EnchantLevel",level
    )

    attachment.Parent=part

    -- MAGIC LIGHT

    local light=Instance.new("PointLight")

    light.Name="EnchantLight"
    light.Color=color
    light.Brightness=.25+level*.2
    light.Range=4+level
    light.Shadows=false
    light.Parent=attachment

    -- PARTICLES

    local particles=Instance.new("ParticleEmitter")

    particles.Name="EnchantParticles"

    particles.Texture=
        "rbxasset://textures/particles/sparkles_main.dds"

    particles.Color=ColorSequence.new(color)

    particles.LightEmission=1
    particles.LightInfluence=0

    particles.Rate=4+level*2

    if special then
        particles.Rate+=6
    end

    particles.Lifetime=NumberRange.new(.6,1.3)

    particles.Speed=NumberRange.new(
        .4+level*.1,
        1.2+level*.2
    )

    particles.SpreadAngle=Vector2.new(180,180)

    particles.Rotation=NumberRange.new(0,360)
    particles.RotSpeed=NumberRange.new(-80,80)

    particles.Size=NumberSequence.new({

        NumberSequenceKeypoint.new(0,0),

        NumberSequenceKeypoint.new(
            .25,.1+level*.025
        ),

        NumberSequenceKeypoint.new(1,0)
    })

    particles.Transparency=NumberSequence.new({

        NumberSequenceKeypoint.new(0,.15),
        NumberSequenceKeypoint.new(.7,.3),
        NumberSequenceKeypoint.new(1,1)
    })

    particles.Parent=attachment

    -- ROD OUTLINE

    local highlight=Instance.new("Highlight")

    highlight.Name="EnchantFX220G"
    highlight.Adornee=rod

    highlight.FillColor=color
    highlight.OutlineColor=color

    highlight.FillTransparency=.94-level*.015
    highlight.OutlineTransparency=.65-level*.06

    highlight.DepthMode=
        Enum.HighlightDepthMode.Occluded

    highlight.Parent=rod

    -- ENCHANT LABEL

    local billboard=Instance.new("BillboardGui")

    billboard.Name="EnchantLabel"
    billboard.Size=UDim2.fromOffset(150,28)
    billboard.StudsOffset=Vector3.new(0,2.7,0)
    billboard.AlwaysOnTop=false
    billboard.MaxDistance=35
    billboard.Parent=attachment

    local text=Instance.new("TextLabel")

    text.Name="EnchantText"
    text.Size=UDim2.fromScale(1,1)
    text.BackgroundTransparency=1

    text.Text=Core.GetName(enchant)

    text.TextColor3=color
    text.TextStrokeTransparency=.2

    text.Font=Enum.Font.GothamBlack
    text.TextScaled=true
    text.Parent=billboard

    -- SPECIAL MAGIC RINGS

    if special then

        local ringCount=enchant.Id=="Secret"
            and 2 or 1

        local rings=Instance.new("Folder")

        rings.Name="EnchantFX220G"
        rings.Parent=rod

        for ringId=1,ringCount do

            local ring=Instance.new("Model")

            ring.Name="Ring"..ringId

            ring:SetAttribute(
                "EnchantRing220G",true
            )

            ring:SetAttribute(
                "RingIndex",ringId
            )

            ring.Parent=rings

            local radius=1.1+level*.08

            local center=CFrame.new(
                part.Position+Vector3.new(
                    0,ringId*.65,0
                )
            )

            local pivot=Instance.new("Part")

            pivot.Name="Pivot"
            pivot.Size=Vector3.new(.1,.1,.1)
            pivot.Transparency=1

            pivot.Anchored=true
            pivot.CanCollide=false
            pivot.CanTouch=false
            pivot.CanQuery=false

            pivot.CFrame=center
            pivot.Parent=ring

            ring.PrimaryPart=pivot

            for i=1,12 do

                local angle=i*math.pi/6

                local rune=Instance.new("Part")

                rune.Name="MagicRune"

                rune.Size=Vector3.new(
                    .07,.07,radius*.35
                )

                rune.CFrame=center
                    *CFrame.Angles(0,angle,0)
                    *CFrame.new(radius,0,0)

                rune.Color=color
                rune.Material=Enum.Material.Neon

                rune.Anchored=true
                rune.CanCollide=false
                rune.CanTouch=false
                rune.CanQuery=false
                rune.CastShadow=false

                rune.Parent=ring
            end
        end
    end
end

-- UPDATE PLAYER BASE

function FX.Sync(base,d)

    if typeof(base)~="Instance" then
        return
    end

    if type(d)~="table" then return end

    local uids=d.rodUIDs or {}
    local enchants=d.rodEnchants or {}

    for _,stand in ipairs(base:GetChildren()) do

        local index=tonumber(
            stand.Name:match("^Stand(%d+)$")
        )

        if not index then continue end

        local rod=stand:FindFirstChild("Rod")

        if not rod then continue end

        local uid=uids[index]

        local enchant=nil

        if uid and (d.rods or {})[index] then

            enchant=enchants[uid]
        end

        FX.Apply(rod,enchant)
    end
end

return FX

