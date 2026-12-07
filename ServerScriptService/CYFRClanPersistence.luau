
local DSS = game:GetService("DataStoreService")
local Http = game:GetService("HttpService")

local Store = DSS:GetDataStore(
    "CYFR_Clans_V1"
)

local Persistence = {}

Persistence.Version = "3.2.0H2"

local SESSION = game.JobId..":"..
    Http:GenerateGUID(false)

local LEASE = 180
local MAX_BYTES = 500000

local loaded = {}
local busy = {}

-- VALIDATION

local function validId(id)

    return type(id)=="string"
        and #id==36
        and id:match("^[%x%-]+$")~=nil
end

local function finite(value)

    return type(value)=="number"
        and value==value
        and math.abs(value)<math.huge
end

local function validate(value,depth)

    if depth>12 then
        return false
    end

    local kind = type(value)

    if kind=="number" then

        return finite(value)

    elseif kind=="string" then

        return #value<=4096

    elseif kind=="boolean" then

        return true

    elseif kind=="table" then

        local count = 0

        for key,item in pairs(value) do

            count += 1

            if count>1000 then
                return false
            end

            if type(key)~="string"
                and type(key)~="number" then

                return false
            end

            if not validate(item,depth+1) then
                return false
            end
        end

        return true
    end

    return false
end

local function copy(value)

    local result = {}

    for key,item in pairs(value) do

        result[key] = type(item)=="table"
            and copy(item)
            or item
    end

    return result
end

local function prepare(clan)

    if type(clan)~="table"
        or not validId(clan.Id)
        or type(clan.Members)~="table"
        or type(clan.Name)~="string"
        or type(clan.Tag)~="string"
        or not finite(clan.OwnerUserId) then

        return nil,"Invalid clan data"
    end

    if not validate(clan,0) then
        return nil,"Invalid saved values"
    end

    local owner = clan.Members[
        tostring(clan.OwnerUserId)
    ]

    if not owner or owner.Role~="Leader" then
        return nil,"Invalid clan owner"
    end

    local count = 0

    for key,member in pairs(clan.Members) do

        count += 1

        if type(member)~="table"
            or not finite(member.UserId)
            or tostring(member.UserId)~=key then

            return nil,"Invalid member"
        end
    end

    if count<1 or count>50 then
        return nil,"Invalid member count"
    end

    local ok,encoded = pcall(function()

        return Http:JSONEncode(clan)
    end)

    if not ok or #encoded>MAX_BYTES then
        return nil,"Clan data too large"
    end

    return copy(clan)
end

-- SAFE DATASTORE REQUEST

local function update(key,callback)

    local lastError

    for attempt = 1,3 do

        local ok,result = pcall(function()

            return Store:UpdateAsync(
                key,callback
            )
        end)

        if ok then
            return true,result
        end

        lastError = result

        if attempt<3 then
            task.wait(attempt*2)
        end
    end

    warn("CYFR Clan DataStore:",lastError)

    return false,"DataStore unavailable"
end

-- CREATE PERSISTENT CLAN RECORD

function Persistence.Create(clan)

    local payload,reason = prepare(clan)

    if not payload then
        return false,reason
    end

    local id = payload.Id

    if busy[id] or loaded[id] then
        return false,"Clan already loaded"
    end

    busy[id] = true

    local ok,result = update(
        "Clan_"..id,

        function(old)

            if old then

                -- Allow retry of the same
                -- creation operation.

                if old.Session==SESSION
                    and old.CreatedBy==SESSION
                    and not old.Deleted then

                    return old
                end

                return nil
            end

            return {

                Schema = 1,

                Revision = 1,

                Session = SESSION,
                CreatedBy = SESSION,

                LeaseUntil = os.time()+LEASE,

                UpdatedAt = os.time(),

                Data = payload
            }
        end
    )

    busy[id] = nil

    if not ok then
        return false,result
    end

    if not result
        or result.Session~=SESSION then

        return false,"Clan already exists"
    end

    loaded[id] = {

        Revision = result.Revision,

        LeaseUntil = result.LeaseUntil
    }

    return true
end

-- LOAD AND LOCK EXISTING CLAN

function Persistence.Load(id)

    if not validId(id) then
        return false,"Invalid clan ID"
    end

    if busy[id] or loaded[id] then
        return false,"Clan already loaded"
    end

    busy[id] = true

    local ok,result = update(
        "Clan_"..id,

        function(old)

            if type(old)~="table"
                or old.Deleted
                or old.Schema~=1
                or type(old.Data)~="table" then

                return nil
            end

            if old.Session~=SESSION
                and (old.LeaseUntil or 0)>os.time() then

                return nil
            end

            old.Session = SESSION
            old.LeaseUntil = os.time()+LEASE

            return old
        end
    )

    busy[id] = nil

    if not ok then
        return false,result
    end

    if not result
        or result.Session~=SESSION then

        return false,
            "Clan unavailable or locked"
    end

    local payload,reason = prepare(
        result.Data
    )

    if not payload then
        return false,reason
    end

    loaded[id] = {

        Revision = result.Revision,

        LeaseUntil = result.LeaseUntil
    }

    return true,payload
end

-- SESSION CHECK

function Persistence.CanWrite(id)

    local entry = loaded[id]

    return entry~=nil
        and entry.LeaseUntil>os.time()+10
end

-- SAVE CLAN

function Persistence.Save(clan,release)

    local payload,reason = prepare(clan)

    if not payload then
        return false,reason
    end

    local id = payload.Id
    local entry = loaded[id]

    if not entry then
        return false,"Clan not loaded"
    end

    if busy[id] then
        return false,"Save in progress"
    end

    busy[id] = true

    local operation = Http:GenerateGUID(false)

    local ok,result = update(
        "Clan_"..id,

        function(old)

            if type(old)~="table"
                or old.Deleted then

                return nil
            end

            -- Retry protection

            if old.LastOperation==operation then
                return old
            end

            if old.Session~=SESSION
                or old.Revision~=entry.Revision
                or (old.LeaseUntil or 0)<=os.time() then

                return nil
            end

            old.Data = payload

            old.Revision += 1

            old.LastOperation = operation
            old.UpdatedAt = os.time()

            old.Session =
                release and "" or SESSION

            old.LeaseUntil =
                release and 0
                or os.time()+LEASE

            return old
        end
    )

    busy[id] = nil

    if not ok then
        return false,result
    end

    if not result
        or result.LastOperation~=operation then

        loaded[id] = nil

        return false,"Clan session lost"
    end

    if release then

        loaded[id] = nil

    else

        entry.Revision = result.Revision
        entry.LeaseUntil = result.LeaseUntil
    end

    return true
end

-- RENEW SESSION WITHOUT CHANGING DATA

function Persistence.Renew(id)

    local entry = loaded[id]

    if not entry or busy[id] then
        return false,"Clan unavailable"
    end

    busy[id] = true

    local ok,result = update(
        "Clan_"..id,

        function(old)

            if type(old)~="table"
                or old.Deleted
                or old.Session~=SESSION
                or old.Revision~=entry.Revision
                or (old.LeaseUntil or 0)<=os.time() then

                return nil
            end

            old.LeaseUntil = os.time()+LEASE

            return old
        end
    )

    busy[id] = nil

    if not ok then
        return false,result
    end

    if not result
        or result.Session~=SESSION then

        loaded[id] = nil

        return false,"Clan session lost"
    end

    entry.LeaseUntil = result.LeaseUntil

    return true
end

-- PERMANENT DISBAND RECORD

function Persistence.Delete(id)

    local entry = loaded[id]

    if not entry or busy[id] then
        return false,"Clan unavailable"
    end

    busy[id] = true

    local operation = Http:GenerateGUID(false)

    local ok,result = update(
        "Clan_"..id,

        function(old)

            if type(old)~="table" then
                return nil
            end

            if old.LastOperation==operation then
                return old
            end

            if old.Deleted
                or old.Session~=SESSION
                or old.Revision~=entry.Revision
                or (old.LeaseUntil or 0)<=os.time() then

                return nil
            end

            return {

                Schema = 1,

                Deleted = true,
                DeletedAt = os.time(),

                Revision = old.Revision+1,

                LastOperation = operation,

                Session = "",
                LeaseUntil = 0
            }
        end
    )

    busy[id] = nil

    if not ok then
        return false,result
    end

    if not result
        or result.LastOperation~=operation then

        return false,"Delete rejected"
    end

    loaded[id] = nil

    return true
end

-- LOADED CLAN IDS

function Persistence.GetLoadedIds()

    local result = {}

    for id in pairs(loaded) do
        table.insert(result,id)
    end

    return result
end

return Persistence

