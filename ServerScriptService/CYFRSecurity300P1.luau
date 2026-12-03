local Players = game:GetService("Players")

local Security = {}

Security.Version = "3.0.0P1"

local MAX_CASH = 9e15

local MAX_STRING = 512
local MAX_TABLE_ITEMS = 256
local MAX_DEPTH = 6

local GLOBAL_RATE = 35
local GLOBAL_BURST = 70

local sessions = {}

-- NUMBER VALIDATION

function Security.IsFinite(value)

    return type(value)=="number"
        and value==value
        and value~=math.huge
        and value~=-math.huge
end

function Security.IsInteger(value,min,max)

    return Security.IsFinite(value)
        and value%1==0
        and value>=min
        and value<=max
end

function Security.ValidCash(value)

    return Security.IsInteger(
        value,0,MAX_CASH
    )
end

function Security.ValidAmount(value)

    return Security.IsInteger(
        value,1,1000000000
    )
end

-- PAYLOAD VALIDATION

function Security.ValidPayload(value)

    local visited = {}
    local count = 0

    local function inspect(v,depth)

        if depth>MAX_DEPTH then
            return false
        end

        local kind = typeof(v)

        if kind=="nil" or kind=="boolean" then

            return true

        elseif kind=="number" then

            return Security.IsFinite(v)
                and math.abs(v)<=MAX_CASH

        elseif kind=="string" then

            return #v<=MAX_STRING

        elseif kind=="Vector3" then

            return Security.IsFinite(v.X)
                and Security.IsFinite(v.Y)
                and Security.IsFinite(v.Z)
                and math.abs(v.X)<=1000000
                and math.abs(v.Y)<=1000000
                and math.abs(v.Z)<=1000000

        elseif kind=="Vector2" then

            return Security.IsFinite(v.X)
                and Security.IsFinite(v.Y)
                and math.abs(v.X)<=1000000
                and math.abs(v.Y)<=1000000

        elseif kind=="Instance" then

            return v:IsDescendantOf(game)

        elseif kind=="table" then

            if visited[v] then
                return false
            end

            visited[v] = true

            for key,item in pairs(v) do

                count += 1

                if count>MAX_TABLE_ITEMS then
                    return false
                end

                if type(key)~="string"
                    and type(key)~="number" then

                    return false
                end

                if not inspect(key,depth+1)
                    or not inspect(item,depth+1) then

                    return false
                end
            end

            visited[v] = nil

            return true
        end

        return false
    end

    return inspect(value,0)
end

-- PLAYER SESSION

local function getSession(player)

    local session = sessions[player]

    if not session then

        session = {
            Tokens=GLOBAL_BURST,
            LastUpdate=os.clock(),
            LastWarning=-math.huge,
            Accepted=0,
            Rejected=0,
            Locks={}
        }

        sessions[player] = session
    end

    return session
end

local function reject(player,session,reason)

    session.Rejected += 1

    local now = os.clock()

    -- Avoid flooding server logs.

    if now-session.LastWarning>=15 then

        session.LastWarning = now

        warn(
            "[CYFR SECURITY]",
            player.UserId,
            reason,
            "Rejected:",
            session.Rejected
        )
    end

    return false,reason
end

-- TOKEN BUCKET RATE LIMIT

local function consume(session)

    local now = os.clock()

    local elapsed = math.max(
        0,now-session.LastUpdate
    )

    session.LastUpdate = now

    session.Tokens = math.min(
        GLOBAL_BURST,
        session.Tokens+elapsed*GLOBAL_RATE
    )

    if session.Tokens<1 then
        return false
    end

    session.Tokens -= 1

    return true
end

-- MAIN REMOTE GUARD

function Security.Allow(player,action,arg)

    if typeof(player)~="Instance"
        or not player:IsA("Player")
        or player.Parent~=Players then

        return false,"Invalid player"
    end

    local session = getSession(player)

    if not consume(session) then

        return reject(
            player,session,"Rate limit"
        )
    end

    if type(action)~="string"
        or #action<1
        or #action>64 then

        return reject(
            player,session,"Invalid action"
        )
    end

    if not Security.ValidPayload(arg) then

        return reject(
            player,session,"Invalid payload"
        )
    end

    session.Accepted += 1

    return true
end

-- TRANSACTION LOCK API
-- Available for future economy integrations.

function Security.TryLock(player,key)

    if type(key)~="string"
        or #key>64 then

        return false
    end

    local session = getSession(player)

    if session.Locks[key] then
        return false
    end

    session.Locks[key] = true

    return true
end

function Security.Unlock(player,key)

    local session = sessions[player]

    if session then

        session.Locks[key] = nil
    end
end

-- READ-ONLY ECONOMY VALIDATION

function Security.ValidateEconomy(data)

    if type(data)~="table" then

        return false,"Missing player data"
    end

    if not Security.ValidCash(data.cash) then

        return false,"Invalid cash"
    end

    if type(data.bag)~="table" then

        return false,"Invalid inventory"
    end

    for name,amount in pairs(data.bag) do

        if type(name)~="string"
            or not Security.IsInteger(
                amount,0,MAX_CASH
            ) then

            return false,"Invalid material"
        end
    end

    return true
end

-- SESSION CLEANUP

Players.PlayerRemoving:Connect(function(player)

    sessions[player] = nil
end)

return Security
