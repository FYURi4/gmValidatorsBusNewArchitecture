AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')

util.AddNetworkString("BusValidator_UpdateOwner")

function ENT:Initialize()
    self:SetModel('models/gemc/bm20/bm20.mdl')
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)

    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        phys:EnableMotion(false)
    end
        
    -- Текстуры
    self.textureSuccess = "gemc/bm20/bm20_validator_agree"
    self.textureDenied = "gemc/bm20/bm20_validator_denait"
    self.textureExpectation = "gemc/bm20/bm20_validator_wait"
    
    -- Звуки
    self.soundSuccess = "gemc/aqsi_cube/agree.mp3"
    self.soundDenied = "gemc/aqsi_cube/denait.mp3"
    
    self.originalMaterial = self:GetMaterial() or ""
    self.isProcessing = false
    self.showTime = false
    self.timeEnd = 0
    
    -- Просто устанавливаем скины без проверок (если скинов нет - ничего страшного)
    -- Скин 1 - загрузка
    self:SetSkin(1)
    
    -- Через 2 секунды скин 2 - прогрузка
    timer.Simple(2, function()
        if IsValid(self) then
            self:SetSkin(2)
            
            -- Через 2 секунды скин 3 - ожидание
            timer.Simple(2, function()
                if IsValid(self) then
                    self:SetMaterial(self.textureExpectation)
                end
            end)
        end
    end)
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
        self:SetSkin(4)
        self:SetMaterial(self.textureSuccess)
        self:EmitSound(self.soundSuccess)
        self:SetNWInt("player_id", activator:AccountID())
    else
        self:SetSkin(5)
        self:SetMaterial(self.textureDenied)
        self:EmitSound(self.soundDenied)
    end

    timer.Create("ValidatorReset_" .. self:EntIndex(), 6, 1, function()
        if IsValid(self) then
            self:SetSkin(2)
            self:SetMaterial(self.textureExpectation)
            self.isProcessing = false
            self.showTime = false
        end
    end)
end

function ENT:OnRemove()
    timer.Remove("ValidatorReset_" .. self:EntIndex())
end