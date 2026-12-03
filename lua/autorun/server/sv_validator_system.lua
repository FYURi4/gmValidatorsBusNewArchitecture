-- Validator System core
-- Persistent validator placement, ownership, permissions and transport power integration.

if not SERVER then return end

ValidatorSystem = ValidatorSystem or {}
local VS = ValidatorSystem
VS.MaxValidators = 6
VS.MaxModelLength = 180
VS.MaxNameLength = 48
VS.StorageTable = "validator_system_placements"
VS._trackedVehicles = VS._trackedVehicles or setmetatable({}, {__mode = "k"})

local function SafeString(value, maxLength)
    if not isstring(value) then return nil end
    value = string.Trim(value)
    if value == "" or #value > maxLength then return nil end
    return value
end

local function VehicleKey(ent)
    if not IsValid(ent) then return nil end
    local mapID = ent:MapCreationID()
    if not isnumber(mapID) or mapID < 0 then return nil end
    return game.GetMap() .. ":" .. tostring(mapID)
end

local function Query(sqlText)
    local result = sql.Query(sqlText)
    if result == false then
        ErrorNoHalt("[ValidatorSystem] SQLite error: " .. tostring(sql.LastError()) .. "\n")
        return nil
    end
    return result
end

local function IsAllowedVehicle(ent)
    if not IsValid(ent) or not sql.TableExists("svas_agreelist") then return false end
    local class = sql.SQLStr(ent:GetClass())
    return sql.QueryRow(
        "SELECT class FROM svas_agreelist WHERE class = " .. class ..
        " OR trailer_class = " .. class .. " LIMIT 1"
    ) ~= nil
end

local function GetMaxValidators(ent)
    if not IsValid(ent) then return 0 end
    local class = sql.SQLStr(ent:GetClass())
    local row = sql.QueryRow(
        "SELECT value_valid FROM svas_agreelist WHERE class = " .. class ..
        " OR trailer_class = " .. class .. " LIMIT 1"
    )
    if not row then return VS.MaxValidators end
    return math.Clamp(math.floor(tonumber(row.value_valid) or VS.MaxValidators), 0, VS.MaxValidators)
end

local function NormalizeEntry(entry)
    if not istable(entry) then return nil end
    local name = SafeString(entry.name, VS.MaxNameLength) or "Validator"
    local model = SafeString(entry.model, VS.MaxModelLength)
    local allowedModels = {
        ["models/gemc/aqsi_cube/aqsi_cube.mdl"] = true,
        ["models/gemc/bm20/bm20.mdl"] = true
    }
    if not model or not allowedModels[string.lower(model)] or not util.IsValidModel(model) then return nil end

    local pos = isvector(entry.pos) and entry.pos or Vector(0, 0, 0)
    local ang = isangle(entry.ang) and entry.ang or Angle(0, 0, 0)
    local permissions = {}
    if istable(entry.permissions) then
        for steamID, rights in pairs(entry.permissions) do
            if isstring(steamID) and #steamID <= 32 and string.match(steamID, "^STEAM_%d:%d:%d+$") and istable(rights) then
                permissions[steamID] = {
                    edit = rights.edit == true,
                    delete = rights.delete == true
                }
            end
        end
    end

    return {
        id = SafeString(entry.id, 48) or util.CRC(name .. model .. tostring(SysTime()) .. tostring(math.random())),
        name = name,
        model = model,
        pos = Vector(math.Clamp(pos.x, -1000, 1000), math.Clamp(pos.y, -1000, 1000), math.Clamp(pos.z, -1000, 1000)),
        ang = Angle(math.NormalizeAngle(ang.p), math.NormalizeAngle(ang.y), math.NormalizeAngle(ang.r)),
        owner = SafeString(entry.owner, 32) or "",
        permissions = permissions
    }
end

local function Serialize(entries)
    local output = {}
    for _, entry in ipairs(entries) do
        output[#output + 1] = {
            id = entry.id, name = entry.name, model = entry.model,
            pos = {entry.pos.x, entry.pos.y, entry.pos.z},
            ang = {entry.ang.p, entry.ang.y, entry.ang.r},
            owner = entry.owner, permissions = entry.permissions
        }
    end
    return util.TableToJSON(output, false) or "[]"
end

local function Deserialize(raw)
    local decoded = util.JSONToTable(raw or "[]")
    if not istable(decoded) then return {} end
    local entries = {}
    for _, entry in ipairs(decoded) do
        if istable(entry) then
            entry.pos = isvector(entry.pos) and entry.pos or Vector(tonumber(entry.pos and entry.pos[1]) or 0, tonumber(entry.pos and entry.pos[2]) or 0, tonumber(entry.pos and entry.pos[3]) or 0)
            entry.ang = isangle(entry.ang) and entry.ang or Angle(tonumber(entry.ang and entry.ang[1]) or 0, tonumber(entry.ang and entry.ang[2]) or 0, tonumber(entry.ang and entry.ang[3]) or 0)
            local normalized = NormalizeEntry(entry)
            if normalized then entries[#entries + 1] = normalized end
        end
    end
    return entries
end

local function Save(ent)
    local key = VehicleKey(ent)
    if not key then return false, "This vehicle has no stable map ID; persistent placement is unavailable for dynamically spawned vehicles." end
    local payload = Serialize(ent._Validators or {})
    local query = "REPLACE INTO " .. VS.StorageTable .. " (vehicle_key, vehicle_class, map_name, payload, updated_at) VALUES (" ..
        sql.SQLStr(key) .. ", " .. sql.SQLStr(ent:GetClass()) .. ", " .. sql.SQLStr(game.GetMap()) .. ", " ..
        sql.SQLStr(payload) .. ", " .. os.time() .. ")"
    return Query(query) ~= nil or sql.LastError() == nil
end

local function RemoveVisuals(ent)
    if not istable(ent._ValidatorVisuals) then return end
    for _, visual in pairs(ent._ValidatorVisuals) do
        if IsValid(visual) then visual:Remove() end
    end
    ent._ValidatorVisuals = {}
end

local function BatteryEnabled(ent)
    if not IsValid(ent) then return false end
    if not isfunction(ent.GetSystem) then return true end
    local ok, battery = pcall(ent.GetSystem, ent, "AccumulatorBattery")
    if not ok or not battery then return true end
    if isfunction(battery.IsActive) then
        local activeOK, active = pcall(battery.IsActive, battery)
        if activeOK then return active == true end
    end
    return true
end

local function RefreshVisuals(ent)
    if not IsValid(ent) then return end
    RemoveVisuals(ent)
    ent._ValidatorVisuals = {}
    VS._trackedVehicles[ent] = true
    local powered = BatteryEnabled(ent)
    for index, entry in ipairs(ent._Validators or {}) do
        local entityClass = string.find(string.lower(entry.model), "/bm20/") and "bm20" or "aqsi_cube"
        local visual = ents.Create(entityClass)
        if IsValid(visual) then
            visual:SetPos(ent:LocalToWorld(entry.pos))
            visual:SetAngles(ent:LocalToWorldAngles(entry.ang))
            visual:Spawn()
            visual:Activate()
            visual:SetMoveType(MOVETYPE_NONE)
            visual:SetParent(ent)
            visual:SetLocalPos(entry.pos)
            visual:SetLocalAngles(entry.ang)
            visual:SetNoDraw(not powered)
            ent._ValidatorVisuals[index] = visual
        end
    end
end

function VS.LoadVehicle(ent)
    local key = VehicleKey(ent)
    if not key then return false end
    local row = sql.QueryRow("SELECT payload FROM " .. VS.StorageTable .. " WHERE vehicle_key = " .. sql.SQLStr(key))
    if not row then return false end
    ent._Validators = Deserialize(row.payload)
    RefreshVisuals(ent)
    return true
end

function VS.SaveVehicle(ent)
    return Save(ent)
end

function VS.GetValidators(ent)
    if not IsValid(ent) then return {} end
    ent._Validators = ent._Validators or {}
    return ent._Validators
end

local function HasRight(ply, entry, right)
    if not IsValid(ply) or not entry then return false end
    local steamID = ply:SteamID()
    if entry.owner == steamID then return true end
    local grant = entry.permissions and entry.permissions[steamID]
    return istable(grant) and grant[right] == true
end

function VS.CanEdit(ply, entry)
    return HasRight(ply, entry, "edit")
end

function VS.CanDelete(ply, entry)
    return HasRight(ply, entry, "delete")
end

function VS.AddValidator(ply, ent, data)
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ent) or not IsAllowedVehicle(ent) then return false, "Invalid or unsupported vehicle." end
    if ply:GetPos():DistToSqr(ent:GetPos()) > 256 * 256 then return false, "You are too far away." end
    local key = VehicleKey(ent)
    if not key then return false, "Only map-created vehicles can currently be saved persistently." end
    ent._Validators = ent._Validators or {}
    if #ent._Validators >= GetMaxValidators(ent) then return false, "Maximum validator count reached." end
    local entry = NormalizeEntry(data)
    if not entry then return false, "Invalid model or placement data." end
    entry.owner = ply:SteamID()
    entry.permissions = {}
    ent._Validators[#ent._Validators + 1] = entry
    RefreshVisuals(ent)
    local saved, err = Save(ent)
    if not saved then
        table.remove(ent._Validators)
        RefreshVisuals(ent)
        return false, err or "Could not save validator."
    end
    return true, entry
end

function VS.UpdateValidator(ply, ent, id, data)
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ent) or not IsAllowedVehicle(ent) then return false, "Invalid vehicle." end
    if ply:GetPos():DistToSqr(ent:GetPos()) > 256 * 256 then return false, "You are too far away." end
    ent._Validators = ent._Validators or {}
    for index, current in ipairs(ent._Validators) do
        if current.id == id then
            if not VS.CanEdit(ply, current) then return false, "You do not have edit permission." end
            local updated = NormalizeEntry(data)
            if not updated then return false, "Invalid model or transform." end
            updated.id, updated.owner, updated.permissions = current.id, current.owner, current.permissions
            ent._Validators[index] = updated
            RefreshVisuals(ent)
            local saved, err = Save(ent)
            if not saved then ent._Validators[index] = current; RefreshVisuals(ent); return false, err end
            return true
        end
    end
    return false, "Validator not found."
end

function VS.RemoveValidator(ply, ent, id)
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ent) or not IsAllowedVehicle(ent) then return false, "Invalid vehicle." end
    if ply:GetPos():DistToSqr(ent:GetPos()) > 256 * 256 then return false, "You are too far away." end
    ent._Validators = ent._Validators or {}
    for index, entry in ipairs(ent._Validators) do
        if entry.id == id then
            if not VS.CanDelete(ply, entry) then return false, "You do not have delete permission." end
            table.remove(ent._Validators, index)
            RefreshVisuals(ent)
            local saved, err = Save(ent)
            if not saved then table.insert(ent._Validators, index, entry); RefreshVisuals(ent); return false, err end
            return true
        end
    end
    return false, "Validator not found."
end

function VS.SetPermission(ply, ent, id, targetSteamID, right, enabled)
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ent) or not IsAllowedVehicle(ent) then return false end
    if ply:GetPos():DistToSqr(ent:GetPos()) > 256 * 256 then return false end
    if not isstring(targetSteamID) or #targetSteamID > 32 then return false end
    if right ~= "edit" and right ~= "delete" then return false end
    if not string.match(targetSteamID, "^STEAM_%d:%d:%d+$") then return false end
    for _, entry in ipairs(ent._Validators or {}) do
        if entry.id == id then
            if entry.owner ~= ply:SteamID() then return false end
            local previousPermissions = table.Copy(entry.permissions or {})
            entry.permissions = entry.permissions or {}
            entry.permissions[targetSteamID] = entry.permissions[targetSteamID] or {}
            entry.permissions[targetSteamID][right] = enabled == true
            if not entry.permissions[targetSteamID].edit and not entry.permissions[targetSteamID].delete then
                entry.permissions[targetSteamID] = nil
            end
            local saved = Save(ent)
            if not saved then entry.permissions = previousPermissions end
            return saved
        end
    end
    return false
end

if not sql.TableExists(VS.StorageTable) then
    Query("CREATE TABLE IF NOT EXISTS " .. VS.StorageTable .. " (vehicle_key TEXT PRIMARY KEY, vehicle_class TEXT NOT NULL, map_name TEXT NOT NULL, payload TEXT NOT NULL, updated_at INTEGER NOT NULL)")
end

hook.Add("InitPostEntity", "ValidatorSystem_LoadMapVehicles", function()
    timer.Simple(0, function()
        for _, ent in ipairs(ents.GetAll()) do
            if IsValid(ent) then VS.LoadVehicle(ent) end
        end
    end)
end)

hook.Add("Think", "ValidatorSystem_BatterySync", function()
    VS._nextBatteryCheck = VS._nextBatteryCheck or 0
    if CurTime() < VS._nextBatteryCheck then return end
    VS._nextBatteryCheck = CurTime() + 0.5
    for ent in pairs(VS._trackedVehicles) do
        if not IsValid(ent) then
            VS._trackedVehicles[ent] = nil
        else
            local powered = BatteryEnabled(ent)
            if ent._ValidatorPowerState ~= powered then
                ent._ValidatorPowerState = powered
                for _, visual in pairs(ent._ValidatorVisuals or {}) do
                    if IsValid(visual) then visual:SetNoDraw(not powered) end
                end
            end
        end
    end
end)

hook.Add("EntityRemoved", "ValidatorSystem_CleanupVisuals", function(ent)
    if ent._ValidatorVisuals then RemoveVisuals(ent) end
end)
