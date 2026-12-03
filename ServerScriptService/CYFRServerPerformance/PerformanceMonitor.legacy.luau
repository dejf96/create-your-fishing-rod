local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")

local C = require(
    script.Parent.PerformanceConfig
)

if C.StudioOnly and not Run:IsStudio() then
    return
end

local root = RS:WaitForChild("CYFR")

local running = true

local remotes = {}
local playerStats = {}
local connections = {}

local frameCount = 0
local frameTime = 0
local slowFrames = 0
local longestFrame = 0

local totalRequests = 0
local reportCount = 0

local intervalStart = os.clock()

local function memory()

    local ok,value = pcall(function()

        return Stats:GetTotalMemoryUsageMb()
    end)

    if ok and type(value)=="number" then
        return value
    end

    return nil
end

local previousMemory = memory()

-- PLAYER TRACKING

local function addPlayer(player)

    if playerStats[player] then return end

    playerStats[player] = {
        Requests=0,
        JoinedAt=os.clock()
    }
end

local function removePlayer(player)

    playerStats[player] = nil
end

for _,player in ipairs(Players:GetPlayers()) do

    addPlayer(player)
end

table.insert(
    connections,
    Players.PlayerAdded:Connect(addPlayer)
)

table.insert(
    connections,
    Players.PlayerRemoving:Connect(removePlayer)
)

-- REMOTE EVENT MONITORING
-- Does not modify existing handlers.

local function trackRemote(obj)

    if not obj:IsA("RemoteEvent")
        and not obj:IsA("UnreliableRemoteEvent") then

        return
    end

    if remotes[obj] then return end

    local record = {
        Requests=0,
        Connection=nil
    }

    remotes[obj] = record

    record.Connection =
        obj.OnServerEvent:Connect(function(player)

            if not running then return end

            record.Requests += 1
            totalRequests += 1

            local data = playerStats[player]

            if data then

                data.Requests += 1
            end
        end)
end

local function untrackRemote(obj)

    local record = remotes[obj]

    if not record then return end

    if record.Connection then

        record.Connection:Disconnect()
    end

    remotes[obj] = nil
end

for _,obj in ipairs(root:GetDescendants()) do

    trackRemote(obj)
end

table.insert(
    connections,
    root.DescendantAdded:Connect(trackRemote)
)

table.insert(
    connections,
    root.DescendantRemoving:Connect(untrackRemote)
)

-- SERVER FRAME MONITOR

table.insert(
    connections,
    Run.Heartbeat:Connect(function(dt)

        frameCount += 1
        frameTime += dt

        if dt>C.SlowFrameTime then

            slowFrames += 1
        end

        longestFrame = math.max(
            longestFrame,dt
        )
    end)
)

-- DIAGNOSTIC REPORT

local function report()

    local now = os.clock()

    local elapsed = math.max(
        .001,now-intervalStart
    )

    local fps = frameTime>0
        and frameCount/frameTime
        or 0

    local averageFrame = frameCount>0
        and frameTime/frameCount*1000
        or 0

    local currentMemory = memory()

    local growth = currentMemory
        and previousMemory
        and currentMemory-previousMemory
        or 0

    reportCount += 1

    print("================================")
    print("CYFR SERVER PERFORMANCE #"..reportCount)
    print("================================")

    print("PLAYERS:",#Players:GetPlayers())

    print(
        "SERVER FPS:",
        string.format("%.1f",fps)
    )

    print(
        "AVERAGE FRAME:",
        string.format("%.2f ms",averageFrame)
    )

    print(
        "LONGEST FRAME:",
        string.format("%.2f ms",longestFrame*1000)
    )

    print("SLOW FRAMES:",slowFrames)

    print(
        "INCOMING REMOTE EVENTS/S:",
        string.format("%.2f",totalRequests/elapsed)
    )

    if currentMemory then

        print(
            "MEMORY:",
            string.format("%.2f MB",currentMemory)
        )

        print(
            "MEMORY CHANGE:",
            string.format("%+.2f MB",growth)
        )
    end

    if fps<C.LowServerFPS then

        warn("[PERFORMANCE] Low server FPS!")
    end

    if growth>C.MemoryGrowthWarning then

        warn("[PERFORMANCE] Rapid memory growth!")
    end

    -- Find the busiest remote events.

    local remoteList = {}

    for obj,record in pairs(remotes) do

        table.insert(remoteList,{
            Name=obj:GetFullName(),
            Rate=record.Requests/elapsed
        })

        record.Requests = 0
    end

    table.sort(remoteList,function(a,b)

        return a.Rate>b.Rate
    end)

    print("TRACKED REMOTE EVENTS:",#remoteList)
    print("--- TOP REMOTE EVENTS ---")

    for i=1,math.min(
        C.MaxRemoteReports,#remoteList
    ) do

        local item = remoteList[i]

        if item.Rate>0 then

            print(
                i,
                item.Name,
                string.format("%.2f/s",item.Rate)
            )
        end
    end

    -- Find players sending the most events.

    local playerList = {}

    for player,data in pairs(playerStats) do

        table.insert(playerList,{
            Name=player.Name,
            Rate=data.Requests/elapsed
        })

        data.Requests = 0
    end

    table.sort(playerList,function(a,b)

        return a.Rate>b.Rate
    end)

    print("--- PLAYER NETWORK ACTIVITY ---")

    for i=1,math.min(
        C.MaxPlayerReports,#playerList
    ) do

        local item = playerList[i]

        local message = item.Name
            ..": "
            ..string.format("%.2f/s",item.Rate)

        if item.Rate>=C.RemoteCriticalRate then

            warn("[HIGH ACTIVITY]",message)

        elseif item.Rate>=C.RemoteWarningRate then

            warn("[NETWORK WARNING]",message)

        else

            print(message)
        end
    end

    print("================================")

    -- Reset interval counters.

    frameCount = 0
    frameTime = 0
    slowFrames = 0
    longestFrame = 0
    totalRequests = 0

    previousMemory = currentMemory
    intervalStart = now
end

-- SINGLE REPORT LOOP

task.spawn(function()

    while running do

        task.wait(C.ReportInterval)

        if running then

            local ok,err = pcall(report)

            if not ok then

                warn(
                    "[PERFORMANCE REPORT ERROR]",
                    err
                )
            end
        end
    end
end)

-- CLEANUP

script.Destroying:Connect(function()

    running = false

    for _,connection in ipairs(connections) do

        connection:Disconnect()
    end

    for _,record in pairs(remotes) do

        if record.Connection then

            record.Connection:Disconnect()
        end
    end

    table.clear(connections)
    table.clear(remotes)
    table.clear(playerStats)
end)

print("CYFR SERVER PERFORMANCE MONITOR READY!")
print("REPORT INTERVAL:",C.ReportInterval)
