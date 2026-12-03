AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')
util.AddNetworkString("BusValidator_UpdateOwner")

function ENT:Initialize()
    self:SetModel('models/gemc/aqsi_cube/aqsi_cube.mdl')
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)

    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        phys:EnableMotion(false)
    end
        self.textureGroup1 = "gemc/aqsi_cube/validator_agree"
    self.textureGroup2 = "gemc/aqsi_cube/validator_denait"
    self.sound1 = "gemc/aqsi_cube/agree.mp3"
    self.sound2 = "gemc/aqsi_cube/denait.mp3"
    self.originalMaterial = self:GetMaterial() or ""
    self.isProcessing = false
    self.showTime = false
    self.timeEnd = 0
end

function ENT:Use(activator, caller)
    if not IsValid(activator) or not activator:IsPlayer() then return end
    local wep = activator:GetActiveWeapon()
    if not IsValid(wep) or wep:GetClass() ~= "transport_card" then return end

    if self.isProcessing then return end

    self.isProcessing = true
    self.showTime = true
    self.timeEnd = CurTime() + 6

    local secondRoll = math.random(1, 4)
    if secondRoll <= 2 then
        self:SetMaterial(self.textureGroup1)
        self:EmitSound(self.sound1)
        self:SetNWInt("player_id", activator:AccountID())
    else
        self:SetMaterial(self.textureGroup2)
        self:EmitSound(self.sound2)
    end

    timer.Create("ValidatorReset_" .. self:EntIndex(), 6, 1, function()
        if IsValid(self) then
            self:SetMaterial(self.originalMaterial)
            self.isProcessing = false
            self.showTime = false
        end
    end)
end

function ENT:OnRemove()
    timer.Remove("ValidatorReset_" .. self:EntIndex())
end