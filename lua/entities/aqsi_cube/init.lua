AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')
util.AddNetworkString("BusValidator_UpdateOwner")

function ENT:Initialize()
    self:SetModel('models/gemc/aqsi_cube/aqsi_cube.mdl')
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)
    self:EntIndex()
    self.textureGroup1 = "gemc/aqsi_cube/Validator_Agree"
    self.textureGroup2 = "gemc/aqsi_cube/Validator_Denait"
    self.sound1 = "gemc/aqsi_cube/Agree.mp3"
    self.sound2 = "gemc/aqsi_cube/Denait.mp3"
    self.originalMaterial = self:GetMaterial() or ""
    self.isProcessing = false
    self.showTime = false
    self.timeEnd = 0
    local originalNetReceive = net.Receive
end

function ENT:Use(activator, caller)
    if not IsValid(activator) or not activator:IsPlayer() then return end
    local wep = activator:GetActiveWeapon()
    if not IsValid(wep) or wep:GetClass() ~= "transport_card" then return end
    
    if self.isProcessing then return end
    
    local firstRoll = math.random(1, 3)
    
    if firstRoll == 3 then
        self.isProcessing = true
        self.showTime = true
        self.timeEnd = CurTime() + 6
        
        local secondRoll = math.random(1, 4)
        
        if secondRoll == 1 or secondRoll == 2 then
            self:SetMaterial(self.textureGroup1)
            self:EmitSound(self.sound1)
            self:SetNWInt( "player_id", activator:AccountID())
        elseif secondRoll == 3 or secondRoll == 4 then
            self:SetMaterial(self.textureGroup2)
            self:EmitSound(self.sound2)
        end
        
        timer.Create("ValidatorReset_"..self:EntIndex(), 6, 1, function()
            if IsValid(self) then
                self:SetMaterial(self.originalMaterial)
                self.isProcessing = false
                self.showTime = false
            end
        end)
    end
end

function ENT:OnRemove()
    timer.Remove("ValidatorReset_"..self:EntIndex())
end