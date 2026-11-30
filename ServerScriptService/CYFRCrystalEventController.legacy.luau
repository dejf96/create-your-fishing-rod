local RS=game:GetService("RunService")
local state=game.ReplicatedStorage.CYFR.CrystalEvent

local events={
    "Crystal Rain",
    "Diamond Rush",
    "Crystal Storm",
    "Cosmic Night",
    "Void Awakening"
}

local duration=180
local interval=600

local previous=nil

local function startEvent()

    local choices={}

    for _,name in ipairs(events) do
        if name~=previous then
            table.insert(choices,name)
        end
    end

    local name=choices[math.random(1,#choices)]
    previous=name

    local now=workspace:GetServerTimeNow()

    state:SetAttribute("EndsAt",now+duration)
    state:SetAttribute("NextAt",now+interval)
    state:SetAttribute("Event",name)

    print("CRYSTAL EVENT STARTED: "..name)
end

-- W Studio pierwszy event po 15 sekundach.
-- W opublikowanej grze po 10 minutach.

local firstDelay=RS:IsStudio() and 15 or interval

state:SetAttribute("NextAt",
    workspace:GetServerTimeNow()+firstDelay)

while task.wait(1) do

    local now=workspace:GetServerTimeNow()
    local current=state:GetAttribute("Event")

    if current~="None"
        and now>=state:GetAttribute("EndsAt") then

        state:SetAttribute("Event","None")
        state:SetAttribute("EndsAt",0)

        print("CRYSTAL EVENT ENDED")
    end

    if now>=state:GetAttribute("NextAt") then
        startEvent()
    end
end
