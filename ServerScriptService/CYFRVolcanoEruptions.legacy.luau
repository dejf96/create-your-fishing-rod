local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")

local state =
    RS.CYFR.VolcanoEruptions.EventState

local effects =
    workspace.CYFRWorld3.VolcanoEruption300N1

local source = effects.EruptionSource

local smoke = source.EruptionSmoke
local lava = source.LavaFountain
local embers = source.EruptionEmbers

local glow = effects.CraterGlow
local light = glow.EruptionLight

local rng = Random.new()

local function phase(name,duration)

    state:SetAttribute(
        "EndsAt",
        workspace:GetServerTimeNow()+duration
    )

    state:SetAttribute("Phase",name)

    print("[VOLCANO]",name,duration.."s")
end

local function dormant(duration)

    smoke.Rate = 2
    lava.Rate = 0
    embers.Rate = 0

    glow.Transparency = 1
    light.Brightness = 0

    phase("Dormant",duration)

    task.wait(duration)
end

local function warning()

    phase("Warning",15)

    for i=1,15 do

        smoke.Rate = 2+i*.6
        embers.Rate = math.floor(i*.5)

        glow.Transparency =
            .45+math.sin(i*1.5)*.2

        light.Brightness =
            1+math.sin(i*1.5)*.5

        task.wait(1)
    end
end

local function eruption()

    phase("Eruption",30)

    smoke.Rate = 14
    lava.Rate = 24
    embers.Rate = 18

    glow.Transparency = .15
    light.Brightness = 3

    lava:Emit(25)
    embers:Emit(20)

    for i=1,30 do

        light.Brightness =
            2.5+math.sin(i*1.8)*.5

        if i%5==0 then
            lava:Emit(12)
        end

        task.wait(1)
    end
end

local function cooling()

    phase("Cooling",20)

    for i=1,20 do

        local remaining = 1-i/20

        smoke.Rate = 2+12*remaining
        lava.Rate = 6*remaining
        embers.Rate = 10*remaining

        glow.Transparency =
            .15+.85*(i/20)

        light.Brightness = 2*remaining

        task.wait(1)
    end

    lava.Rate = 0
    embers.Rate = 0
    light.Brightness = 0
    glow.Transparency = 1
end

print("VOLCANO ERUPTION CONTROLLER READY!")

local first = true

while true do

    local duration

    if first and Run:IsStudio() then

        duration = 20

    else

        duration = rng:NextInteger(300,480)
    end

    first = false

    dormant(duration)

    state:SetAttribute(
        "Cycle",
        state:GetAttribute("Cycle")+1
    )

    warning()
    eruption()
    cooling()
end
