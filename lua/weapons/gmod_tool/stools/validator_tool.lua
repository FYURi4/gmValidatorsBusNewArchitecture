TOOL.Category = "Инструмент Валидатора"
TOOL.Name = "Validator Tool"
TOOL.Command = nil
TOOL.ConfigName = ""

local TABLE_SERVER = "svas_agreelist"

if CLIENT then

    local THEME = {
        background = Color(30, 30, 35, 240),
        secondary = Color(45, 45, 50, 255),
        accent = Color(0, 120, 210, 255),
        accentLight = Color(0, 150, 255, 255),
        text = Color(220, 220, 220, 255),
        success = Color(0, 120, 210, 255),
        error = Color(200, 0, 0, 255),
        border = Color(60, 60, 70, 255),
        disabled = Color(100, 100, 100, 255)
    }

    local CURRENT_ENTITY = nil
    local CURRENT_TRAILER = nil
    local MAIN_VEHICLE = nil
    local VALIDATOR_LIST_PANEL = nil
    local CURRENT_VALIDATORS = {}
    local MAIN_TABS = nil
    local EditFrame = nil
    local SVAS_Frame = nil
    
    -- Глобальные переменные для хранения ссылок
    local EditSliders = nil
    local EditBoundsInfo = nil
    local EditCurrentTarget = nil
    local EditCurrentPos = nil
    local EditCurrentAng = nil
    local EditValidatorId = nil
    local EditValidatorData = nil

    -- Функция для обновления списка валидаторов
    local function RefreshValidatorList()
        if IsValid(MAIN_VEHICLE) then
            net.Start("svas_refresh_validators")
                net.WriteEntity(MAIN_VEHICLE)
            net.SendToServer()
        end
    end

    -- Функция для создания списка валидаторов
    local function CreateValidatorList(parent, validators)
        parent:Clear()
        
        if not validators or #validators == 0 then
            local emptyLabel = vgui.Create("DLabel", parent)
            emptyLabel:SetText("Нет созданных валидаторов")
            emptyLabel:SetTextColor(THEME.text)
            emptyLabel:SetFont("DermaDefault")
            emptyLabel:SetPos(10, 10)
            emptyLabel:SizeToContents()
            return
        end

        local y = 10

        for i, data in ipairs(validators) do
            local block = vgui.Create("DPanel", parent)
            block:SetPos(10, y)
            block:SetSize(430, 155)
            block.Paint = function(self, w, h)
                draw.RoundedBox(6, 0, 0, w, h, THEME.secondary)
                draw.SimpleText("Валидатор #" .. i, "DermaDefaultBold", 15, 10, THEME.accentLight)
                draw.SimpleText("ID: " .. (data.validatorID or "N/A"), "DermaDefault", 200, 10, Color(150, 150, 150))
                draw.SimpleText("Модель: " .. (data.model or "неизвестно"), "DermaDefault", 15, 35, THEME.text)
                
                local targetText = data.target == "trailer" and "Прицеп" or "Машина"
                draw.SimpleText("Цель: " .. targetText, "DermaDefault", 15, 52, THEME.accentLight)
                
                if data.position then
                    draw.SimpleText(
                        "Позиция: " .. string.format("%.1f", data.position.x) .. " " ..
                        string.format("%.1f", data.position.y) .. " " ..
                        string.format("%.1f", data.position.z),
                        "DermaDefault", 15, 69, THEME.text
                    )
                end
                
                if data.angles then
                    draw.SimpleText(
                        "Угол: " .. string.format("%.1f", data.angles.p) .. " " ..
                        string.format("%.1f", data.angles.y) .. " " ..
                        string.format("%.1f", data.angles.r),
                        "DermaDefault", 15, 86, THEME.text
                    )
                end
            end

            local editBtn = vgui.Create("DButton", block)
            editBtn:SetPos(15, 110)
            editBtn:SetSize(195, 28)
            editBtn:SetText("")
            editBtn.Paint = function(self, w, h)
                draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and THEME.accentLight or THEME.accent)
                draw.SimpleText("РЕДАКТИРОВАТЬ #" .. i, "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            editBtn.DoClick = function()
                net.Start("svas_edit_validator")
                    net.WriteEntity(MAIN_VEHICLE)
                    net.WriteInt(i, 32)
                net.SendToServer()
            end

            local removeBtn = vgui.Create("DButton", block)
            removeBtn:SetPos(220, 110)
            removeBtn:SetSize(195, 28)
            removeBtn:SetText("")
            removeBtn.Paint = function(self, w, h)
                draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and Color(255,50,50) or THEME.error)
                draw.SimpleText("УДАЛИТЬ #" .. i, "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            removeBtn.DoClick = function()
                net.Start("svas_remove_validator")
                    net.WriteEntity(MAIN_VEHICLE)
                    net.WriteInt(i, 32)
                net.SendToServer()
                
                timer.Simple(0.2, function()
                    RefreshValidatorList()
                end)
            end

            y = y + 165
        end
    end

    -- Функция для обновления границ слайдеров
    local function UpdateSliderBounds(bounds)
        if not EditSliders then return end
        
        if EditSliders.x and IsValid(EditSliders.x.slider) then
            EditSliders.x.slider:SetMin(bounds.minX)
            EditSliders.x.slider:SetMax(bounds.maxX)
            if IsValid(EditSliders.x.wang) then
                EditSliders.x.wang:SetMin(bounds.minX)
                EditSliders.x.wang:SetMax(bounds.maxX)
            end
        end
        
        if EditSliders.y and IsValid(EditSliders.y.slider) then
            EditSliders.y.slider:SetMin(bounds.minY)
            EditSliders.y.slider:SetMax(bounds.maxY)
            if IsValid(EditSliders.y.wang) then
                EditSliders.y.wang:SetMin(bounds.minY)
                EditSliders.y.wang:SetMax(bounds.maxY)
            end
        end
        
        if EditSliders.z and IsValid(EditSliders.z.slider) then
            EditSliders.z.slider:SetMin(bounds.minZ)
            EditSliders.z.slider:SetMax(bounds.maxZ)
            if IsValid(EditSliders.z.wang) then
                EditSliders.z.wang:SetMin(bounds.minZ)
                EditSliders.z.wang:SetMax(bounds.maxZ)
            end
        end
        
        -- Обновляем информацию о границах
        if IsValid(EditBoundsInfo) then
            EditBoundsInfo:SetText(string.format("Границы: X[%.0f, %.0f] Y[%.0f, %.0f] Z[%.0f, %.0f]", 
                bounds.minX, bounds.maxX, bounds.minY, bounds.maxY, bounds.minZ, bounds.maxZ))
            EditBoundsInfo:SizeToContents()
        end
    end

    -- Функция для запроса границ с сервера
    local function RequestBounds(modelName, target)
        if not IsValid(MAIN_VEHICLE) then return end
        
        net.Start("svas_get_validator_bounds")
            net.WriteEntity(MAIN_VEHICLE)
            net.WriteString(modelName or "aqsi_cube")
            net.WriteString(target or "vehicle")
        net.SendToServer()
    end

    -- Функция для открытия окна редактирования с динамическими границами
    local function OpenEditValidatorFrame(validatorId, validatorData)
        if IsValid(EditFrame) then
            EditFrame:Remove()
        end

        -- Сохраняем данные в глобальные переменные
        EditValidatorId = validatorId
        EditValidatorData = validatorData
        EditCurrentPos = Vector(validatorData.position.x, validatorData.position.y, validatorData.position.z)
        EditCurrentAng = Angle(validatorData.angles.p, validatorData.angles.y, validatorData.angles.r)
        EditCurrentTarget = validatorData.target or "vehicle"

        EditFrame = vgui.Create("DFrame")
        EditFrame:SetSize(550, 750)
        EditFrame:Center()
        EditFrame:SetTitle("")
        EditFrame:SetDraggable(true)
        EditFrame:ShowCloseButton(false)
        EditFrame:MakePopup()

        EditFrame.Paint = function(self, w, h)
            draw.RoundedBox(8, 0, 0, w, h, THEME.background)
            draw.RoundedBox(8, 0, 0, w, 40, THEME.secondary)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
            draw.SimpleText("РЕДАКТИРОВАНИЕ ВАЛИДАТОРА #" .. validatorId, "DermaDefaultBold", 15, 12, THEME.accentLight)
        end

        -- Функция очистки при закрытии
        local function CleanupEditFrame()
            EditSliders = nil
            EditBoundsInfo = nil
            EditCurrentTarget = nil
            EditCurrentPos = nil
            EditCurrentAng = nil
            EditValidatorId = nil
            EditValidatorData = nil
            if IsValid(EditFrame) then
                EditFrame:Remove()
            end
        end

        local close = vgui.Create("DButton", EditFrame)
        close:SetSize(30, 28)
        close:SetPos(EditFrame:GetWide() - 38, 6)
        close:SetText("")
        close.Paint = function(self, w, h)
            if self:IsHovered() then
                draw.RoundedBox(4, 0, 0, w, h, THEME.error)
            else
                draw.RoundedBox(4, 0, 0, w, h, Color(0, 0, 0, 0))
            end
            draw.SimpleText("X", "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        close.DoClick = function()
            CleanupEditFrame()
        end

        local y = 55
        local spacing = 45

        -- Информационная панель
        local infoPanel = vgui.Create("DPanel", EditFrame)
        infoPanel:SetPos(15, y)
        infoPanel:SetSize(520, 100)
        infoPanel.Paint = function(self, w, h)
            draw.RoundedBox(6, 0, 0, w, h, THEME.secondary)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
        end
        
        local modelIcon = vgui.Create("DLabel", infoPanel)
        modelIcon:SetPos(15, 15)
        modelIcon:SetText("Модель:")
        modelIcon:SetTextColor(THEME.text)
        modelIcon:SetFont("DermaDefaultBold")
        modelIcon:SizeToContents()
        
        local modelValue = vgui.Create("DLabel", infoPanel)
        modelValue:SetPos(80, 15)
        modelValue:SetText(validatorData.model or "aqsi_cube")
        modelValue:SetTextColor(THEME.accentLight)
        modelValue:SetFont("DermaDefault")
        modelValue:SizeToContents()

        local hasTrailer = IsValid(CURRENT_TRAILER)
        
        local targetLabel = vgui.Create("DLabel", infoPanel)
        targetLabel:SetPos(15, 42)
        targetLabel:SetText("Цель:")
        targetLabel:SetTextColor(THEME.text)
        targetLabel:SetFont("DermaDefaultBold")
        targetLabel:SizeToContents()

        local targetCombo = vgui.Create("DComboBox", infoPanel)
        targetCombo:SetPos(80, 38)
        targetCombo:SetSize(200, 22)
        targetCombo:SetValue(EditCurrentTarget == "trailer" and "Прицеп" or "Машина")
        targetCombo:AddChoice("Машина")
        if hasTrailer then
            targetCombo:AddChoice("Прицеп")
        end
        targetCombo:SetTextColor(THEME.text)
        targetCombo.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.background)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
        end
        targetCombo.OnSelect = function(panel, index, value)
            local newTarget = value == "Прицеп" and "trailer" or "vehicle"
            if newTarget ~= EditCurrentTarget then
                EditCurrentTarget = newTarget
                -- Запрашиваем новые границы при смене цели
                RequestBounds(validatorData.model or "aqsi_cube", EditCurrentTarget)
            end
        end

        -- Информация о границах
        EditBoundsInfo = vgui.Create("DLabel", infoPanel)
        EditBoundsInfo:SetPos(15, 70)
        EditBoundsInfo:SetText("Границы: загрузка...")
        EditBoundsInfo:SetTextColor(Color(150, 150, 150))
        EditBoundsInfo:SetFont("DermaDefault")
        EditBoundsInfo:SizeToContents()
        
        y = y + 115

        -- Заголовок позиции
        local posTitle = vgui.Create("DPanel", EditFrame)
        posTitle:SetPos(15, y)
        posTitle:SetSize(520, 30)
        posTitle.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(0, 120, 210, 40))
            draw.SimpleText("ПОЗИЦИЯ (ограничена коллизией транспорта)", "DermaDefaultBold", 15, h/2, THEME.accentLight, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        y = y + 40

        -- Функция для создания панели с слайдером
        local function CreateSliderPanel(parent, yPos, label, min, max, currentVal, onChanged)
            local panel = vgui.Create("DPanel", parent)
            panel:SetPos(15, yPos)
            panel:SetSize(520, 35)
            panel.Paint = function(self, w, h)
                draw.RoundedBox(4, 0, 0, w, h, Color(40, 40, 45, 255))
            end

            local lbl = vgui.Create("DLabel", panel)
            lbl:SetPos(15, 9)
            lbl:SetText(label .. ":")
            lbl:SetTextColor(THEME.text)
            lbl:SetFont("DermaDefaultBold")
            lbl:SizeToContents()

            local slider = vgui.Create("DNumSlider", panel)
            slider:SetPos(50, 2)
            slider:SetSize(380, 25)
            slider:SetText("")
            slider:SetMin(min)
            slider:SetMax(max)
            slider:SetDecimals(1)
            slider:SetValue(currentVal)

            local wang = vgui.Create("DNumberWang", panel)
            wang:SetPos(440, 5)
            wang:SetSize(65, 22)
            wang:SetMin(min)
            wang:SetMax(max)
            wang:SetDecimals(1)
            wang:SetValue(currentVal)

            slider.OnValueChanged = function(sl, val)
                wang:SetValue(val)
                onChanged(val)
            end

            wang.OnValueChanged = function(wng, val)
                slider:SetValue(val)
                onChanged(val)
            end

            return {panel = panel, slider = slider, wang = wang}
        end

        -- Создаем слайдеры с большими временными границами
        EditSliders = {}
        
        EditSliders.x = CreateSliderPanel(EditFrame, y, "X (вперед-назад)", -500, 500, EditCurrentPos.x, function(val) EditCurrentPos.x = val end)
        y = y + spacing
        EditSliders.y = CreateSliderPanel(EditFrame, y, "Y (влево-вправо)", -500, 500, EditCurrentPos.y, function(val) EditCurrentPos.y = val end)
        y = y + spacing
        EditSliders.z = CreateSliderPanel(EditFrame, y, "Z (вверх-вниз)", -500, 500, EditCurrentPos.z, function(val) EditCurrentPos.z = val end)
        y = y + spacing + 10

        -- Запрашиваем реальные границы с сервера (они обновят слайдеры)
        RequestBounds(validatorData.model or "aqsi_cube", EditCurrentTarget)

        -- Заголовок углов
        local angTitle = vgui.Create("DPanel", EditFrame)
        angTitle:SetPos(15, y)
        angTitle:SetSize(520, 30)
        angTitle.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(0, 120, 210, 40))
            draw.SimpleText("УГЛЫ (Без ограничений)", "DermaDefaultBold", 15, h/2, THEME.accentLight, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        y = y + 40

        CreateSliderPanel(EditFrame, y, "Pitch", -180, 180, EditCurrentAng.p, function(val) EditCurrentAng.p = val end)
        y = y + spacing
        CreateSliderPanel(EditFrame, y, "Yaw", -180, 180, EditCurrentAng.y, function(val) EditCurrentAng.y = val end)
        y = y + spacing
        CreateSliderPanel(EditFrame, y, "Roll", -180, 180, EditCurrentAng.r, function(val) EditCurrentAng.r = val end)
        y = y + spacing + 20

        -- Кнопка Сохранить
        local saveBtn = vgui.Create("DButton", EditFrame)
        saveBtn:SetPos(15, y)
        saveBtn:SetSize(250, 40)
        saveBtn:SetText("")
        saveBtn.Paint = function(self, w, h)
            if self:IsHovered() then
                draw.RoundedBox(6, 0, 0, w, h, THEME.accentLight)
            else
                draw.RoundedBox(6, 0, 0, w, h, THEME.success)
            end
            draw.SimpleText("СОХРАНИТЬ", "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        saveBtn.DoClick = function()
            net.Start("svas_update_validator")
                net.WriteEntity(MAIN_VEHICLE)
                net.WriteInt(EditValidatorId, 32)
                net.WriteVector(EditCurrentPos)
                net.WriteAngle(EditCurrentAng)
                net.WriteString(EditCurrentTarget)
            net.SendToServer()
            
            CleanupEditFrame()
            
            timer.Simple(0.2, function()
                RefreshValidatorList()
            end)
        end

        -- Кнопка Отмена
        local cancelBtn = vgui.Create("DButton", EditFrame)
        cancelBtn:SetPos(285, y)
        cancelBtn:SetSize(250, 40)
        cancelBtn:SetText("")
        cancelBtn.Paint = function(self, w, h)
            if self:IsHovered() then
                draw.RoundedBox(6, 0, 0, w, h, Color(255, 80, 80))
            else
                draw.RoundedBox(6, 0, 0, w, h, THEME.error)
            end
            draw.SimpleText("ОТМЕНА", "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        cancelBtn.DoClick = function()
            CleanupEditFrame()
        end
        
        -- Таймер для повторного запроса границ, если первый не дошел
        timer.Simple(0.5, function()
            if IsValid(EditFrame) and EditSliders then
                -- Проверяем, обновились ли границы (если мин и макс все еще -500 и 500)
                if EditSliders.x and IsValid(EditSliders.x.slider) then
                    local currentMin = EditSliders.x.slider:GetMin()
                    if currentMin <= -500 then
                        -- Границы не обновились, пробуем еще раз
                        RequestBounds(validatorData.model or "aqsi_cube", EditCurrentTarget)
                    end
                end
            end
        end)
    end

    -- Создание вкладки добавления валидатора
    local function CreateAddValidatorTab(parent)
        local panel = vgui.Create("DPanel", parent)
        panel:Dock(FILL)
        panel.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.secondary)
        end

        local modelLabel = vgui.Create("DLabel", panel)
        modelLabel:SetPos(20, 20)
        modelLabel:SetSize(380, 20)
        modelLabel:SetText("Выберите модель валидатора:")
        modelLabel:SetTextColor(THEME.text)
        modelLabel:SetFont("DermaDefault")

        local modelCombo = vgui.Create("DComboBox", panel)
        modelCombo:SetPos(20, 50)
        modelCombo:SetSize(380, 30)
        modelCombo:SetValue("aqsi_cube")
        modelCombo:AddChoice("aqsi_cube")
        modelCombo:AddChoice("bm20")
        modelCombo:SetTextColor(THEME.text)
        modelCombo.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.background)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
        end

        local hasTrailer = IsValid(CURRENT_TRAILER)
        
        local targetLabel = vgui.Create("DLabel", panel)
        targetLabel:SetPos(20, 100)
        targetLabel:SetSize(380, 20)
        targetLabel:SetText("Выберите цель:")
        targetLabel:SetTextColor(THEME.text)
        targetLabel:SetFont("DermaDefault")

        local targetCombo = vgui.Create("DComboBox", panel)
        targetCombo:SetPos(20, 130)
        targetCombo:SetSize(380, 30)
        targetCombo:SetValue("Машина")
        targetCombo:AddChoice("Машина")
        
        if hasTrailer then
            targetCombo:AddChoice("Прицеп")
        end
        
        targetCombo:SetTextColor(THEME.text)
        targetCombo.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.background)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
        end

        if not hasTrailer then
            local noTrailerLabel = vgui.Create("DLabel", panel)
            noTrailerLabel:SetPos(20, 165)
            noTrailerLabel:SetSize(380, 20)
            noTrailerLabel:SetText("Прицеп отсутствует")
            noTrailerLabel:SetTextColor(THEME.disabled)
            noTrailerLabel:SetFont("DermaDefault")
        end

        -- Информация о границах
        local boundsInfoLabel = vgui.Create("DLabel", panel)
        boundsInfoLabel:SetPos(20, 195)
        boundsInfoLabel:SetSize(380, 60)
        boundsInfoLabel:SetText("Границы: загрузка...")
        boundsInfoLabel:SetTextColor(Color(150, 150, 150))
        boundsInfoLabel:SetFont("DermaDefault")
        
        -- Обновление информации о границах при изменении модели или цели
        local function UpdateBoundsInfo()
            local selectedModel = string.lower(modelCombo:GetValue())
            local target = targetCombo:GetValue() == "Прицеп" and "trailer" or "vehicle"
            
            net.Start("svas_get_validator_bounds")
                net.WriteEntity(MAIN_VEHICLE)
                net.WriteString(selectedModel)
                net.WriteString(target)
            net.SendToServer()
        end
        
        modelCombo.OnSelect = function(panel, index, value)
            UpdateBoundsInfo()
        end
        
        targetCombo.OnSelect = function(panel, index, value)
            UpdateBoundsInfo()
        end
        
        -- Обработчик получения границ для панели добавления
        net.Receive("svas_validator_bounds_info", function()
            if not IsValid(boundsInfoLabel) then return end
            
            local bounds = net.ReadTable()
            boundsInfoLabel:SetText(string.format("Границы перемещения:\nX: [%.0f, %.0f] | Y: [%.0f, %.0f] | Z: [%.0f, %.0f]", 
                bounds.minX, bounds.maxX, bounds.minY, bounds.maxY, bounds.minZ, bounds.maxZ))
            boundsInfoLabel:SizeToContents()
        end)

        local add = vgui.Create("DButton", panel)
        add:SetPos(20, 270)
        add:SetSize(380, 40)
        add:SetText("")
        add.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and THEME.accentLight or THEME.accent)
            draw.SimpleText("СОЗДАТЬ ВАЛИДАТОР", "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        add.DoClick = function()
            local selectedModel = string.lower(modelCombo:GetValue())
            if selectedModel == "" then return end

            local target = targetCombo:GetValue() == "Прицеп" and "trailer" or "vehicle"

            net.Start("svas_create_validator")
                net.WriteEntity(MAIN_VEHICLE)
                net.WriteString(selectedModel)
                net.WriteString(target)
            net.SendToServer()
            
            timer.Simple(0.2, function()
                RefreshValidatorList()
            end)
        end

        -- Начальное обновление информации
        UpdateBoundsInfo()

        return panel
    end

    local function SerializeTemplateValidators(validators)
        local result = {}
        for _, item in ipairs(validators or {}) do
            if istable(item) and isvector(item.position) and isangle(item.angles) then
                result[#result + 1] = {
                    model = item.model,
                    position = {item.position.x, item.position.y, item.position.z},
                    angles = {item.angles.p, item.angles.y, item.angles.r},
                    target = item.target == "trailer" and "trailer" or "vehicle"
                }
            end
        end
        return result
    end

    local function DeserializeTemplateValidators(items)
        local result = {}
        for _, item in ipairs(items or {}) do
            if istable(item) and (item.model == "aqsi_cube" or item.model == "bm20")
                and istable(item.position) and istable(item.angles) then
                result[#result + 1] = {
                    model = item.model,
                    position = Vector(tonumber(item.position[1]) or 0, tonumber(item.position[2]) or 0, tonumber(item.position[3]) or 0),
                    angles = Angle(tonumber(item.angles[1]) or 0, tonumber(item.angles[2]) or 0, tonumber(item.angles[3]) or 0),
                    target = item.target == "trailer" and "trailer" or "vehicle"
                }
            end
        end
        return result
    end

    local function RefreshTemplateChoices(combo, serverTemplates)
        if not IsValid(combo) then return end
        combo:Clear()
        combo:SetValue("Выберите шаблон")
        file.CreateDir("svas")
        file.CreateDir("svas/templates")
        local files = file.Find("svas/templates/*.json", "DATA")
        for _, filename in ipairs(files or {}) do
            local raw = file.Read("svas/templates/" .. filename, "DATA")
            local template = raw and util.JSONToTable(raw)
            if istable(template) and isstring(template.name) and istable(template.validators) then
                combo:AddChoice("[Личный] " .. template.name, {kind = "local", data = template})
            end
        end
        for _, template in ipairs(serverTemplates or {}) do
            combo:AddChoice("[Сервер] " .. template.name, {kind = "server", id = template.id})
        end
    end

    local function CreateTemplatesTab()
        local panel = vgui.Create("DPanel")
        panel.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.secondary)
        end

        local nameEntry = vgui.Create("DTextEntry", panel)
        nameEntry:SetPos(15, 15)
        nameEntry:SetSize(430, 28)
        nameEntry:SetPlaceholderText("Название шаблона")

        local selectedTemplate = vgui.Create("DComboBox", panel)
        selectedTemplate:SetPos(15, 55)
        selectedTemplate:SetSize(430, 28)
        selectedTemplate:SetValue("Выберите шаблон")
        local selectedTemplateData = nil
        selectedTemplate.OnSelect = function(_, _, _, data)
            selectedTemplateData = data
        end

        local status = vgui.Create("DLabel", panel)
        status:SetPos(15, 90)
        status:SetSize(430, 35)
        status:SetText("Личные шаблоны хранятся у вас, серверные — на сервере.")
        status:SetTextColor(THEME.text)
        status:SetWrap(true)

        local function Refresh()
            file.CreateDir("svas")
            file.CreateDir("svas/templates")
            net.Start("svas_templates_list")
                net.WriteString(MAIN_VEHICLE:GetClass())
            net.SendToServer()
            RefreshTemplateChoices(selectedTemplate, {})
        end

        local saveLocal = vgui.Create("DButton", panel)
        saveLocal:SetPos(15, 140)
        saveLocal:SetSize(210, 34)
        saveLocal:SetText("СОХРАНИТЬ ЛИЧНЫЙ")
        saveLocal.DoClick = function()
            if not IsValid(MAIN_VEHICLE) then return end
            local name = string.Trim(nameEntry:GetValue())
            if name == "" or #name > 48 then status:SetText("Введите название (до 48 символов).") return end
            local validators = SerializeTemplateValidators(CURRENT_VALIDATORS or {})
            if #validators == 0 then status:SetText("На транспорте нет валидаторов.") return end
            local id = util.CRC(string.lower(MAIN_VEHICLE:GetClass()) .. ":" .. name .. ":" .. tostring(os.time()) .. ":" .. tostring(SysTime()) .. ":" .. tostring(math.random()))
            local template = {
                version = 1,
                name = name,
                vehicleClass = MAIN_VEHICLE:GetClass(),
                validators = validators
            }
            file.CreateDir("svas")
            file.CreateDir("svas/templates")
            file.Write("svas/templates/" .. id .. ".json", util.TableToJSON(template, true))
            status:SetText("Личный шаблон сохранён.")
            Refresh()
        end

        local saveServer = vgui.Create("DButton", panel)
        saveServer:SetPos(235, 140)
        saveServer:SetSize(210, 34)
        saveServer:SetText("СОХРАНИТЬ НА СЕРВЕР")
        saveServer.DoClick = function()
            if not IsValid(MAIN_VEHICLE) then return end
            local name = string.Trim(nameEntry:GetValue())
            if name == "" or #name > 48 then status:SetText("Введите название (до 48 символов).") return end
            net.Start("svas_templates_save")
                net.WriteEntity(MAIN_VEHICLE)
                net.WriteString(name)
            net.SendToServer()
            status:SetText("Отправлен запрос на сохранение серверного шаблона.")
        end

        local apply = vgui.Create("DButton", panel)
        apply:SetPos(15, 185)
        apply:SetSize(430, 34)
        apply:SetText("ПРИМЕНИТЬ ВЫБРАННЫЙ ШАБЛОН")
        apply.DoClick = function()
            if not IsValid(MAIN_VEHICLE) then return end
            local choice = selectedTemplateData
            if not istable(choice) then status:SetText("Сначала выберите шаблон.") return end
            if choice.kind == "local" then
                local template = choice.data
                if template.vehicleClass ~= MAIN_VEHICLE:GetClass() then
                    status:SetText("Шаблон предназначен для другого класса транспорта.")
                    return
                end
                net.Start("svas_templates_apply_local")
                    net.WriteEntity(MAIN_VEHICLE)
                    net.WriteTable(template.validators or {})
                net.SendToServer()
            else
                net.Start("svas_templates_apply_server")
                    net.WriteEntity(MAIN_VEHICLE)
                    net.WriteUInt(tonumber(choice.id) or 0, 32)
                net.SendToServer()
            end
            status:SetText("Отправлен запрос на применение шаблона.")
        end

        local refresh = vgui.Create("DButton", panel)
        refresh:SetPos(15, 230)
        refresh:SetSize(430, 30)
        refresh:SetText("ОБНОВИТЬ СПИСОК")
        refresh.DoClick = Refresh

        net.Receive("svas_templates_list_response", function()
            local templates = net.ReadTable() or {}
            RefreshTemplateChoices(selectedTemplate, templates)
        end)
        net.Receive("svas_templates_status", function()
            if not IsValid(status) then return end
            status:SetText(net.ReadString())
        end)

        Refresh()
        return panel
    end

    -- Создание главного окна
    local function CreateMainFrame(data)
        CURRENT_ENTITY = data.entity
        CURRENT_TRAILER = data.trailerEntity
        MAIN_VEHICLE = data.mainVehicle
        CURRENT_VALIDATORS = data.validators or {}

        if IsValid(SVAS_Frame) then
            SVAS_Frame:Remove()
        end

        SVAS_Frame = vgui.Create("DFrame")
        SVAS_Frame:SetSize(500, 600)
        SVAS_Frame:Center()
        SVAS_Frame:SetTitle("")
        SVAS_Frame:ShowCloseButton(false)
        SVAS_Frame:MakePopup()

        SVAS_Frame.Paint = function(self, w, h)
            draw.RoundedBox(8, 0, 0, w, h, THEME.background)
            draw.RoundedBox(8, 0, 0, w, 35, THEME.secondary)
            draw.SimpleText("SVAS VALIDATOR MANAGER", "DermaDefaultBold", 15, 10, THEME.accentLight)
            surface.SetDrawColor(THEME.border)
            surface.DrawOutlinedRect(0, 0, w, h)
        end

        local close = vgui.Create("DButton", SVAS_Frame)
        close:SetSize(30, 25)
        close:SetPos(460, 5)
        close:SetText("")
        close.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and THEME.error or Color(0,0,0,0))
            draw.SimpleText("X", "DermaDefaultBold", w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        close.DoClick = function()
            SVAS_Frame:Remove()
        end

        local info = vgui.Create("DPanel", SVAS_Frame)
        info:SetPos(15, 50)
        info:SetSize(470, 100)
        info.Paint = function(self, w, h)
            draw.RoundedBox(6, 0, 0, w, h, THEME.secondary)
            draw.SimpleText("Транспорт: " .. data.vehicleClass, "DermaDefaultBold", 15, 20, THEME.text)
            draw.SimpleText("Название: " .. data.vehicleName, "DermaDefault", 15, 45, THEME.text)
            
            local trailerText = data.trailerClass ~= "" and data.trailerClass or "отсутствует"
            if IsValid(CURRENT_TRAILER) then
                trailerText = trailerText .. " (прикреплен)"
            end
            draw.SimpleText("Трейлер: " .. trailerText, "DermaDefault", 15, 70, THEME.text)
        end

        MAIN_TABS = vgui.Create("DPropertySheet", SVAS_Frame)
        MAIN_TABS:SetPos(15, 165)
        MAIN_TABS:SetSize(470, 415)

        VALIDATOR_LIST_PANEL = vgui.Create("DScrollPanel")
        CreateValidatorList(VALIDATOR_LIST_PANEL, data.validators)
        
        local addTab = CreateAddValidatorTab()

        local settings = vgui.Create("DPanel")
        settings.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, THEME.secondary)
            draw.SimpleText("Настройки транспорта", "DermaDefaultBold", w/2, h/2, THEME.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        MAIN_TABS:AddSheet("Валидаторы", VALIDATOR_LIST_PANEL, "icon16/group.png")
        MAIN_TABS:AddSheet("Добавить", addTab, "icon16/add.png")
        local templatesTab = CreateTemplatesTab()
        MAIN_TABS:AddSheet("Настройки", settings, "icon16/cog.png")
        MAIN_TABS:AddSheet("Шаблоны", templatesTab, "icon16/application_view_list.png")
    end

    -- Обработчик получения границ для редактора
    net.Receive("svas_validator_bounds_response", function()
        local newBounds = net.ReadTable()
        
        -- Обновляем слайдеры и информацию
        UpdateSliderBounds(newBounds)
        
        -- Проверяем, не выходит ли текущая позиция за новые границы
        if EditCurrentPos then
            EditCurrentPos.x = math.Clamp(EditCurrentPos.x, newBounds.minX, newBounds.maxX)
            EditCurrentPos.y = math.Clamp(EditCurrentPos.y, newBounds.minY, newBounds.maxY)
            EditCurrentPos.z = math.Clamp(EditCurrentPos.z, newBounds.minZ, newBounds.maxZ)
            
            -- Обновляем значения слайдеров
            if EditSliders then
                if EditSliders.x and IsValid(EditSliders.x.slider) then
                    EditSliders.x.slider:SetValue(EditCurrentPos.x)
                end
                if EditSliders.y and IsValid(EditSliders.y.slider) then
                    EditSliders.y.slider:SetValue(EditCurrentPos.y)
                end
                if EditSliders.z and IsValid(EditSliders.z.slider) then
                    EditSliders.z.slider:SetValue(EditCurrentPos.z)
                end
            end
        end
    end)

    -- Сетевые обработчики
    net.Receive("svas_refresh_validators_response", function()
        if IsValid(VALIDATOR_LIST_PANEL) then
            local validators = net.ReadTable()
            CURRENT_VALIDATORS = validators or {}
            CreateValidatorList(VALIDATOR_LIST_PANEL, CURRENT_VALIDATORS)
        end
    end)

    net.Receive("validator_open_menu", function()
        local entity = net.ReadEntity()
        local vehicleClass = net.ReadString()
        local vehicleName = net.ReadString()
        local trailerClass = net.ReadString()
        local trailerEntity = net.ReadEntity()
        local mainVehicle = net.ReadEntity()
        local validators = net.ReadTable()

        CreateMainFrame({
            entity = entity,
            vehicleClass = vehicleClass,
            vehicleName = vehicleName,
            trailerClass = trailerClass,
            trailerEntity = trailerEntity,
            mainVehicle = mainVehicle,
            validators = validators
        })
    end)

    net.Receive("svas_open_edit_menu", function()
        local entity = net.ReadEntity()
        local validatorId = net.ReadInt(32)
        local validatorData = net.ReadTable()

        MAIN_VEHICLE = entity
        CURRENT_ENTITY = entity
        
        if IsValid(entity) then
            CURRENT_TRAILER = entity.SVASTrailer or nil
        end
        OpenEditValidatorFrame(validatorId, validatorData)
    end)

end

if SERVER then

    util.AddNetworkString("validator_open_menu")
    util.AddNetworkString("svas_create_validator")
    util.AddNetworkString("svas_remove_validator")
    util.AddNetworkString("svas_edit_validator")
    util.AddNetworkString("svas_update_validator")
    util.AddNetworkString("svas_open_edit_menu")
    util.AddNetworkString("svas_refresh_validators")
    util.AddNetworkString("svas_refresh_validators_response")
    util.AddNetworkString("svas_get_validator_bounds")
    util.AddNetworkString("svas_validator_bounds_response")
    util.AddNetworkString("svas_validator_bounds_info")
    util.AddNetworkString("svas_templates_list")
    util.AddNetworkString("svas_templates_list_response")
    util.AddNetworkString("svas_templates_save")
    util.AddNetworkString("svas_templates_apply_local")
    util.AddNetworkString("svas_templates_apply_server")
    util.AddNetworkString("svas_templates_status")

    local VALIDATOR_ID_COUNTER = 0

    local function GenerateValidatorID()
        VALIDATOR_ID_COUNTER = VALIDATOR_ID_COUNTER + 1
        return util.CRC(game.GetMap() .. ":" .. tostring(os.time()) .. ":" .. tostring(SysTime()) .. ":" .. tostring(VALIDATOR_ID_COUNTER) .. ":" .. tostring(math.random()))
    end

    local STORAGE_TABLE = "svas_legacy_validator_placements"
    local TEMPLATE_TABLE = "svas_validator_templates"

    sql.Query("CREATE TABLE IF NOT EXISTS " .. STORAGE_TABLE .. " (vehicle_key TEXT PRIMARY KEY, vehicle_class TEXT NOT NULL, map_name TEXT NOT NULL, payload TEXT NOT NULL, updated_at INTEGER NOT NULL)")
    sql.Query("CREATE TABLE IF NOT EXISTS " .. TEMPLATE_TABLE .. " (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, vehicle_class TEXT NOT NULL, payload TEXT NOT NULL, created_by TEXT NOT NULL, created_at INTEGER NOT NULL)")

    local function GetVehicleStorageKey(ent)
        if not IsValid(ent) then return nil end
        local mapID = ent:MapCreationID()
        if not isnumber(mapID) or mapID < 0 then return nil end
        return game.GetMap() .. ":" .. tostring(mapID)
    end

    local function SaveValidatorData(ent, data)
        local key = GetVehicleStorageKey(ent)

        local serialized = {}
        for _, item in ipairs(data or {}) do
            if istable(item) and isvector(item.position) and isangle(item.angles) then
                serialized[#serialized + 1] = {
                    model = item.model,
                    position = {item.position.x, item.position.y, item.position.z},
                    angles = {item.angles.p, item.angles.y, item.angles.r},
                    target = item.target or "vehicle",
                    immedenabled = item.immedenabled == true,
                    validatorID = item.validatorID
                }
            end
        end

        local payload = util.TableToJSON(serialized, false) or "[]"

        -- Spawned addon vehicles usually have no MapCreationID. Do not block
        -- placement for them: keep their state for the lifetime of this entity.
        ent:SetNW2String("SVAS_Validators", payload)
        if not key then return true end

        local query = "REPLACE INTO " .. STORAGE_TABLE ..
            " (vehicle_key, vehicle_class, map_name, payload, updated_at) VALUES (" ..
            sql.SQLStr(key) .. ", " .. sql.SQLStr(ent:GetClass()) .. ", " ..
            sql.SQLStr(game.GetMap()) .. ", " .. sql.SQLStr(payload) .. ", " .. os.time() .. ")"
        local queryResult = sql.Query(query)
        local err = sql.LastError()
        if queryResult == false or (err and err ~= "") then
            ErrorNoHalt("[SVAS] Failed to save validator placements: " .. tostring(err) .. "\n")
            return false
        end

        return true
    end

    local function GetMaxValidators(vehicleClass)
        local query = "SELECT value_valid FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(vehicleClass)
        local result = sql.Query(query)
        
        if result and result[1] and result[1].value_valid then
            return math.Clamp(math.floor(tonumber(result[1].value_valid) or 5), 0, 6)
        end

        return 5
    end

    local function FindTrailer(vehicle)
        if not IsValid(vehicle) then return nil end
        
        local children = vehicle:GetChildren()
        for _, child in ipairs(children) do
            if IsValid(child) then
                local childClass = child:GetClass()
                
                local query = "SELECT class FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(childClass)
                local result = sql.Query(query)
                
                if result and result[1] then
                    local trailerQuery = "SELECT trailer_class FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(childClass)
                    local trailerResult = sql.Query(trailerQuery)
                    
                    if trailerResult and trailerResult[1] and (trailerResult[1].trailer_class == "" or trailerResult[1].trailer_class == nil) then
                        return child
                    end
                end
            end
        end
        
        local vehicleClass = vehicle:GetClass()
        local query = "SELECT trailer_class FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(vehicleClass)
        local result = sql.Query(query)
        
        if result and result[1] and result[1].trailer_class and result[1].trailer_class != "" then
            local trailerClass = result[1].trailer_class
            
            local nearbyEnts = ents.FindInSphere(vehicle:GetPos(), 500)
            for _, ent in ipairs(nearbyEnts) do
                if IsValid(ent) and ent != vehicle then
                    if ent:GetClass() == trailerClass then
                        return ent
                    end
                end
            end
            
            for _, child in ipairs(children) do
                if IsValid(child) and child:GetClass() == trailerClass then
                    return child
                end
            end
        end
        
        local constraints = constraint.GetTable(vehicle)
        if constraints then
            for _, c in ipairs(constraints) do
                local other = nil
                if c.Ent1 == vehicle then
                    other = c.Ent2
                elseif c.Ent2 == vehicle then
                    other = c.Ent1
                end
                
                if IsValid(other) and other != vehicle then
                    local otherClass = other:GetClass()
                    
                    local checkQuery = "SELECT class FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(otherClass)
                    local checkResult = sql.Query(checkQuery)
                    
                    if checkResult and checkResult[1] then
                        local trailerCheckQuery = "SELECT trailer_class FROM " .. TABLE_SERVER .. " WHERE class = " .. sql.SQLStr(otherClass)
                        local trailerCheckResult = sql.Query(trailerCheckQuery)
                        
                        if trailerCheckResult and trailerCheckResult[1] and (trailerCheckResult[1].trailer_class == "" or trailerCheckResult[1].trailer_class == nil) then
                            return other
                        end
                    end
                end
            end
        end
        
        return nil
    end

    local function FindMainVehicle(ent)
        if not IsValid(ent) then return nil end
        
        local entClass = ent:GetClass()
        
        local query = "SELECT class FROM " .. TABLE_SERVER .. " WHERE trailer_class = " .. sql.SQLStr(entClass)
        local result = sql.Query(query)
        
        if result and result[1] then
            local mainClass = result[1].class
            
            local parent = ent:GetParent()
            if IsValid(parent) and parent:GetClass() == mainClass then
                return parent
            end
            
            local constraints = constraint.GetTable(ent)
            if constraints then
                for _, c in ipairs(constraints) do
                    local other = nil
                    if c.Ent1 == ent then
                        other = c.Ent2
                    elseif c.Ent2 == ent then
                        other = c.Ent1
                    end
                    
                    if IsValid(other) and other:GetClass() == mainClass then
                        return other
                    end
                end
            end
            
            local nearbyEnts = ents.FindInSphere(ent:GetPos(), 500)
            for _, nearby in ipairs(nearbyEnts) do
                if IsValid(nearby) and nearby:GetClass() == mainClass then
                    return nearby
                end
            end
        end
        
        return ent
    end

    local function GetMainVehicle(ent)
        if not IsValid(ent) then return nil end
        if IsValid(ent.SVASMainVehicle) then
            return ent.SVASMainVehicle
        end
        
        local mainVehicle = FindMainVehicle(ent)
        
        if IsValid(mainVehicle) then
            mainVehicle.SVASMainVehicle = mainVehicle
            ent.SVASMainVehicle = mainVehicle
            
            if mainVehicle != ent then
                mainVehicle.SVASTrailer = ent
                ent.SVASTrailer = ent
            end
            
            return mainVehicle
        end
        
        return ent
    end

    local function CanManageValidators(ply, vehicle)
        if not IsValid(ply) or not ply:IsPlayer() or not ply:IsAdmin() then return false end
        if not IsValid(vehicle) then return false end
        local allowed = sql.Query(
            "SELECT class FROM " .. TABLE_SERVER ..
            " WHERE class = " .. sql.SQLStr(vehicle:GetClass()) ..
            " OR trailer_class = " .. sql.SQLStr(vehicle:GetClass()) .. " LIMIT 1"
        )
        if not allowed or not allowed[1] then return false end
        return ply:GetPos():DistToSqr(vehicle:GetPos()) <= 512 * 512
    end

    local function IsFiniteCoordinate(value)
        return isnumber(value) and value == value and value > -100000 and value < 100000
    end

    local function IsValidTransform(pos, ang)
        return isvector(pos) and isangle(ang)
            and IsFiniteCoordinate(pos.x) and IsFiniteCoordinate(pos.y) and IsFiniteCoordinate(pos.z)
            and IsFiniteCoordinate(ang.p) and IsFiniteCoordinate(ang.y) and IsFiniteCoordinate(ang.r)
    end

    local function GetValidatorModelSize(modelName)
        local modelSizes = {
            ["aqsi_cube"] = Vector(25, 25, 30),
            ["bm20"] = Vector(35, 35, 40)
        }
        
        return modelSizes[string.lower(modelName)] or Vector(30, 30, 30)
    end

    local function CalculateValidatorBounds(vehicle, validatorModel)
        local mins, maxs = vehicle:GetCollisionBounds()
        local validatorSize = GetValidatorModelSize(validatorModel)
        
        local bounds = {
            minX = mins.x - validatorSize.x / 2,
            maxX = maxs.x + validatorSize.x / 2,
            minY = mins.y - validatorSize.y / 2,
            maxY = maxs.y + validatorSize.y / 2,
            minZ = mins.z - validatorSize.z / 2,
            maxZ = maxs.z + validatorSize.z / 2
        }
        
        local margin = 5
        bounds.minX = bounds.minX + margin
        bounds.maxX = bounds.maxX - margin
        bounds.minY = bounds.minY + margin
        bounds.maxY = bounds.maxY - margin
        bounds.minZ = bounds.minZ + margin
        bounds.maxZ = bounds.maxZ - margin
        
        bounds.minX = math.Round(bounds.minX, 1)
        bounds.maxX = math.Round(bounds.maxX, 1)
        bounds.minY = math.Round(bounds.minY, 1)
        bounds.maxY = math.Round(bounds.maxY, 1)
        bounds.minZ = math.Round(bounds.minZ, 1)
        bounds.maxZ = math.Round(bounds.maxZ, 1)
        
        return bounds
    end

    local function FindValidatorByID(mainVehicle, validatorId)
        local allEnts = ents.GetAll()
        for _, ent in ipairs(allEnts) do
            if IsValid(ent) and ent.ValidatorData and ent.ValidatorData.validatorID == validatorId then
                if ent.ValidatorData.parentVehicle == mainVehicle then
                    return ent
                end
            end
        end
        return nil
    end

    local function SpawnValidatorOnVehicle(vehicle, validatorData)
        local entityClass = string.lower(validatorData.model) == "bm20" and "bm20" or "aqsi_cube"
        
        local mainVehicle = GetMainVehicle(vehicle)
        
        local parentEnt = mainVehicle
        if validatorData.target == "trailer" then
            local trailer = mainVehicle.SVASTrailer
            if not IsValid(trailer) then
                trailer = FindTrailer(mainVehicle)
                if IsValid(trailer) then
                    mainVehicle.SVASTrailer = trailer
                    trailer.SVASMainVehicle = mainVehicle
                end
            end
            
            if IsValid(trailer) then
                parentEnt = trailer
            end
        end
        
        local worldPos = parentEnt:LocalToWorld(validatorData.position)
        local worldAng = parentEnt:LocalToWorldAngles(validatorData.angles)
        
        local validatorEnt = ents.Create(entityClass)
        if not IsValid(validatorEnt) then 
            return nil
        end
        
        validatorEnt:SetPos(worldPos)
        validatorEnt:SetAngles(worldAng)
        validatorEnt:Spawn()
        validatorEnt:Activate()
        
        validatorEnt:SetMoveType(MOVETYPE_NONE)
        validatorEnt:SetSolid(SOLID_VPHYSICS)
        
        local phys = validatorEnt:GetPhysicsObject()
        if IsValid(phys) then
            phys:EnableGravity(false)
            phys:EnableDrag(false)
            phys:Wake()
        end
        
        validatorEnt:SetParent(parentEnt)
        validatorEnt:SetLocalPos(validatorData.position)
        validatorEnt:SetLocalAngles(validatorData.angles)
        
        constraint.Weld(parentEnt, validatorEnt, 0, 0, 0, true, false)
        
        if not validatorData.validatorID then
            validatorData.validatorID = GenerateValidatorID()
        end
        
        validatorEnt.ValidatorData = {
            model = validatorData.model,
            position = validatorData.position,
            angles = validatorData.angles,
            target = validatorData.target or "vehicle",
            parentVehicle = mainVehicle,
            actualParent = parentEnt,
            validatorID = validatorData.validatorID
        }
        
        return validatorEnt
    end

    local function LoadValidatorData(vehicle)
        local key = GetVehicleStorageKey(vehicle)
        if not key then return false end

        local allowed = sql.Query(
            "SELECT class FROM " .. TABLE_SERVER ..
            " WHERE class = " .. sql.SQLStr(vehicle:GetClass()) ..
            " OR trailer_class = " .. sql.SQLStr(vehicle:GetClass()) .. " LIMIT 1"
        )
        if not allowed or not allowed[1] then return false end

        local row = sql.QueryRow(
            "SELECT payload FROM " .. STORAGE_TABLE .. " WHERE vehicle_key = " .. sql.SQLStr(key)
        )
        if not row or not isstring(row.payload) then return false end

        local decoded = util.JSONToTable(row.payload)
        if not istable(decoded) then return false end

        vehicle.Validators = {}
        for _, item in ipairs(decoded) do
            if istable(item) and (item.model == "aqsi_cube" or item.model == "bm20") then
                local pos = item.position
                local ang = item.angles
                if istable(pos) and istable(ang) then
                    local entry = {
                        model = item.model,
                        position = Vector(tonumber(pos[1]) or 0, tonumber(pos[2]) or 0, tonumber(pos[3]) or 0),
                        angles = Angle(tonumber(ang[1]) or 0, tonumber(ang[2]) or 0, tonumber(ang[3]) or 0),
                        target = item.target == "trailer" and "trailer" or "vehicle",
                        immedenabled = item.immedenabled == true,
                        validatorID = item.validatorID or GenerateValidatorID()
                    }
                    vehicle.Validators[#vehicle.Validators + 1] = entry
                end
            end
        end

        for _, entry in ipairs(vehicle.Validators) do
            SpawnValidatorOnVehicle(vehicle, entry)
        end
        return true
    end

    hook.Add("InitPostEntity", "SVAS_RestoreValidatorPlacements", function()
        timer.Simple(0, function()
            for _, vehicle in ipairs(ents.GetAll()) do
                if IsValid(vehicle) and GetVehicleStorageKey(vehicle) then
                    LoadValidatorData(vehicle)
                end
            end
        end)
    end)

    local function RemoveValidatorByID(mainVehicle, validatorId)
        local validatorEnt = FindValidatorByID(mainVehicle, validatorId)
        if IsValid(validatorEnt) then
            constraint.RemoveConstraints(validatorEnt, "Weld")
            validatorEnt:SetParent(nil)
            validatorEnt:Remove()
        end
    end

    function addorrm(com, model, imen, ent, num, updateData)
        local mainVehicle = GetMainVehicle(ent)
        
        if com == "add" then
            if IsValid(mainVehicle) then
                if not mainVehicle.Validators then
                    mainVehicle.Validators = {}
                end
                
                local maxValidators = GetMaxValidators(mainVehicle:GetClass())
                
                if #mainVehicle.Validators < maxValidators then
                    local localPos = Vector(0, 0, 0)
                    local localAng = Angle(0, 0, 0)
                    
                    local base = {
                        ["model"] = string.lower(model),
                        ["position"] = localPos,
                        ["angles"] = localAng,
                        ["immedenabled"] = imen,
                        ["target"] = updateData or "vehicle",
                        ["validatorID"] = GenerateValidatorID()
                    }
                    table.insert(mainVehicle.Validators, base)
                    if not SaveValidatorData(mainVehicle, mainVehicle.Validators) then
                        table.remove(mainVehicle.Validators)
                        return false
                    end

                    local spawned = SpawnValidatorOnVehicle(mainVehicle, base)
                    if not IsValid(spawned) then
                        table.remove(mainVehicle.Validators)
                        SaveValidatorData(mainVehicle, mainVehicle.Validators)
                        return false
                    end

                    return true
                else
                    return false
                end
            else
                return false
            end
        elseif com == "rm" then
            if IsValid(mainVehicle) and mainVehicle.Validators then
                if num and mainVehicle.Validators[num] then
                    local validatorData = mainVehicle.Validators[num]
                    
                    if validatorData.validatorID then
                        RemoveValidatorByID(mainVehicle, validatorData.validatorID)
                    end
                    
                    table.remove(mainVehicle.Validators, num)
                    if not SaveValidatorData(mainVehicle, mainVehicle.Validators) then
                        table.insert(mainVehicle.Validators, num, validatorData)
                        SpawnValidatorOnVehicle(mainVehicle, validatorData)
                        return false
                    end

                    return true
                end
            end
            return false
        end
        
        return false
    end

    net.Receive("svas_get_validator_bounds", function(_, ply)
        local vehicle = net.ReadEntity()
        local modelName = net.ReadString()
        local target = net.ReadString() or "vehicle"
        
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end
        if target ~= "vehicle" and target ~= "trailer" then return end

        local targetEnt = mainVehicle
        if target == "trailer" then
            local trailer = mainVehicle.SVASTrailer or FindTrailer(mainVehicle)
            if not IsValid(trailer) then return end
            targetEnt = trailer
        end

        if modelName ~= "aqsi_cube" and modelName ~= "bm20" then return end
        local bounds = CalculateValidatorBounds(targetEnt, modelName)
        
        -- Отправляем оба ответа
        net.Start("svas_validator_bounds_response")
            net.WriteTable(bounds)
        net.Send(ply)
        
        net.Start("svas_validator_bounds_info")
            net.WriteTable(bounds)
        net.Send(ply)
    end)

    net.Receive("svas_refresh_validators", function(_, ply)
        local vehicle = net.ReadEntity()
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end

        if not mainVehicle.Validators then
            mainVehicle.Validators = {}
        end
        
        net.Start("svas_refresh_validators_response")
            net.WriteTable(mainVehicle.Validators)
        net.Send(ply)
    end)

    net.Receive("svas_create_validator", function(_, ply)
        local vehicle = net.ReadEntity()
        local validatorType = net.ReadString()
        local target = net.ReadString() or "vehicle"
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end
        if validatorType ~= "aqsi_cube" and validatorType ~= "bm20" then return end
        if target ~= "vehicle" and target ~= "trailer" then return end
        if target == "trailer" and not IsValid(mainVehicle.SVASTrailer or FindTrailer(mainVehicle)) then return end

        local success = addorrm("add", validatorType, false, mainVehicle, nil, target)
        
        if success then
            ply:ChatPrint("[SVAS] Валидатор создан на " .. (target == "trailer" and "прицепе" or "машине") .. ".")
        else
            ply:ChatPrint("[SVAS] Не удалось создать валидатор.")
        end
    end)

    net.Receive("svas_remove_validator", function(_, ply)
        local vehicle = net.ReadEntity()
        local num = net.ReadInt(32)
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end
        if not isnumber(num) or num < 1 or num ~= math.floor(num) then return end

        local success = addorrm("rm", nil, nil, mainVehicle, num)
        
        if success then
            ply:ChatPrint("[SVAS] Валидатор #" .. num .. " удален.")
        else
            ply:ChatPrint("[SVAS] Не удалось удалить валидатор.")
        end
    end)

    net.Receive("svas_edit_validator", function(_, ply)
        local vehicle = net.ReadEntity()
        local num = net.ReadInt(32)
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end
        if not isnumber(num) or num < 1 or num ~= math.floor(num) then return end

        if not mainVehicle.Validators then
            mainVehicle.Validators = {}
        end

        if mainVehicle.Validators[num] then
            net.Start("svas_open_edit_menu")
                net.WriteEntity(mainVehicle)
                net.WriteInt(num, 32)
                net.WriteTable(mainVehicle.Validators[num])
            net.Send(ply)
        else
            ply:ChatPrint("[SVAS] Валидатор #" .. num .. " не найден!")
        end
    end)

    net.Receive("svas_update_validator", function(_, ply)
        local vehicle = net.ReadEntity()
        local num = net.ReadInt(32)
        local newPos = net.ReadVector()
        local newAng = net.ReadAngle()
        local newTarget = net.ReadString() or "vehicle"
        local mainVehicle = GetMainVehicle(vehicle)
        if not CanManageValidators(ply, mainVehicle) then return end
        if not isnumber(num) or num < 1 or num ~= math.floor(num) then return end
        if newTarget ~= "vehicle" and newTarget ~= "trailer" then return end
        if not IsValidTransform(newPos, newAng) then return end
        if newTarget == "trailer" and not IsValid(mainVehicle.SVASTrailer or FindTrailer(mainVehicle)) then return end

        if not mainVehicle.Validators then
            mainVehicle.Validators = {}
        end

        if mainVehicle.Validators[num] then
            local validatorData = mainVehicle.Validators[num]
            
            local targetEnt = mainVehicle
            if newTarget == "trailer" then
                local trailer = mainVehicle.SVASTrailer or FindTrailer(mainVehicle)
                if IsValid(trailer) then
                    targetEnt = trailer
                end
            end
            local bounds = CalculateValidatorBounds(targetEnt, validatorData.model)
            
            -- Применяем ограничения на сервере
            newPos.x = math.Clamp(newPos.x, bounds.minX, bounds.maxX)
            newPos.y = math.Clamp(newPos.y, bounds.minY, bounds.maxY)
            newPos.z = math.Clamp(newPos.z, bounds.minZ, bounds.maxZ)
            
            local previousPosition = validatorData.position
            local previousAngles = validatorData.angles
            local previousTarget = validatorData.target

            validatorData.position = newPos
            validatorData.angles = newAng
            validatorData.target = newTarget

            if not SaveValidatorData(mainVehicle, mainVehicle.Validators) then
                validatorData.position = previousPosition
                validatorData.angles = previousAngles
                validatorData.target = previousTarget
                ply:ChatPrint("[SVAS] Не удалось сохранить изменения. Транспорт должен быть создан на карте.")
                return
            end

            local targetChanged = (previousTarget ~= newTarget)

            local validatorEnt = nil
            if validatorData.validatorID then
                validatorEnt = FindValidatorByID(mainVehicle, validatorData.validatorID)
            end
            
            if IsValid(validatorEnt) then
                if targetChanged then
                    local newParent = mainVehicle
                    if newTarget == "trailer" then
                        local trailer = mainVehicle.SVASTrailer or FindTrailer(mainVehicle)
                        if IsValid(trailer) then
                            newParent = trailer
                        end
                    end
                    
                    if validatorEnt:GetParent() ~= newParent then
                        constraint.RemoveConstraints(validatorEnt, "Weld")
                        validatorEnt:SetParent(newParent)
                        constraint.Weld(newParent, validatorEnt, 0, 0, 0, true, false)
                        validatorEnt.ValidatorData.actualParent = newParent
                    end
                end
                
                validatorEnt:SetLocalPos(newPos)
                validatorEnt:SetLocalAngles(newAng)
                
                validatorEnt.ValidatorData.position = newPos
                validatorEnt.ValidatorData.angles = newAng
                validatorEnt.ValidatorData.target = newTarget
            else
                SpawnValidatorOnVehicle(mainVehicle, validatorData)
            end
            
            ply:ChatPrint("[SVAS] Валидатор #" .. num .. " обновлен!")
        else
            ply:ChatPrint("[SVAS] Валидатор #" .. num .. " не найден!")
        end
    end)

    local function SendTemplateStatus(ply, message)
        net.Start("svas_templates_status")
            net.WriteString(message)
        net.Send(ply)
    end

    local function TemplatePayloadFromVehicle(vehicle)
        local serialized = {}
        for _, item in ipairs(vehicle.Validators or {}) do
            if istable(item) and isvector(item.position) and isangle(item.angles)
                and (item.model == "aqsi_cube" or item.model == "bm20") then
                serialized[#serialized + 1] = {
                    model = item.model,
                    position = {item.position.x, item.position.y, item.position.z},
                    angles = {item.angles.p, item.angles.y, item.angles.r},
                    target = item.target == "trailer" and "trailer" or "vehicle"
                }
            end
        end
        return util.TableToJSON(serialized, false), #serialized
    end

    local function SendServerTemplates(ply, vehicleClass)
        local rows = sql.Query(
            "SELECT id, name, vehicle_class FROM " .. TEMPLATE_TABLE ..
            " WHERE vehicle_class = " .. sql.SQLStr(vehicleClass) .. " ORDER BY name COLLATE NOCASE"
        ) or {}
        net.Start("svas_templates_list_response")
            net.WriteTable(rows)
        net.Send(ply)
    end

    net.Receive("svas_templates_list", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local vehicleClass = net.ReadString()
        if not isstring(vehicleClass) or #vehicleClass > 128 then return end
        SendServerTemplates(ply, vehicleClass)
    end)

    net.Receive("svas_templates_save", function(_, ply)
        local vehicle = GetMainVehicle(net.ReadEntity())
        local name = string.Trim(net.ReadString() or "")
        if not CanManageValidators(ply, vehicle) then return end
        if name == "" or #name > 48 then SendTemplateStatus(ply, "Название шаблона должно содержать от 1 до 48 символов.") return end
        local payload, count = TemplatePayloadFromVehicle(vehicle)
        if count < 1 then SendTemplateStatus(ply, "Нельзя сохранить пустой шаблон.") return end
        if count > GetMaxValidators(vehicle:GetClass()) then SendTemplateStatus(ply, "В шаблоне превышен лимит валидаторов.") return end
        local result = sql.Query(
            "INSERT INTO " .. TEMPLATE_TABLE .. " (name, vehicle_class, payload, created_by, created_at) VALUES (" ..
            sql.SQLStr(name) .. ", " .. sql.SQLStr(vehicle:GetClass()) .. ", " .. sql.SQLStr(payload) .. ", " ..
            sql.SQLStr(ply:SteamID()) .. ", " .. os.time() .. ")"
        )
        if result == false then SendTemplateStatus(ply, "Ошибка SQLite при сохранении шаблона.") return end
        SendTemplateStatus(ply, "Серверный шаблон сохранён.")
        SendServerTemplates(ply, vehicle:GetClass())
    end)

    local function ApplyTemplateData(ply, vehicle, rawEntries)
        if not CanManageValidators(ply, vehicle) then return false end
        if not istable(rawEntries) or #rawEntries < 1 or #rawEntries > GetMaxValidators(vehicle:GetClass()) then return false end
        local normalized = {}
        for _, item in ipairs(rawEntries) do
            if not istable(item) or (item.model ~= "aqsi_cube" and item.model ~= "bm20")
                or not istable(item.position) or not istable(item.angles) then return false end
            local pos = Vector(tonumber(item.position[1]) or 0, tonumber(item.position[2]) or 0, tonumber(item.position[3]) or 0)
            local ang = Angle(tonumber(item.angles[1]) or 0, tonumber(item.angles[2]) or 0, tonumber(item.angles[3]) or 0)
            if not IsValidTransform(pos, ang) then return false end
            local target = item.target == "trailer" and "trailer" or "vehicle"
            if target == "trailer" and not IsValid(vehicle.SVASTrailer or FindTrailer(vehicle)) then return false end
            local targetEnt = target == "trailer" and (vehicle.SVASTrailer or FindTrailer(vehicle)) or vehicle
            local bounds = CalculateValidatorBounds(targetEnt, item.model)
            pos.x = math.Clamp(pos.x, bounds.minX, bounds.maxX)
            pos.y = math.Clamp(pos.y, bounds.minY, bounds.maxY)
            pos.z = math.Clamp(pos.z, bounds.minZ, bounds.maxZ)
            normalized[#normalized + 1] = {
                model = item.model,
                position = pos,
                angles = ang,
                target = target,
                immedenabled = false,
                validatorID = GenerateValidatorID()
            }
        end

        local previous = table.Copy(vehicle.Validators or {})
        for _, item in ipairs(previous) do
            if item.validatorID then RemoveValidatorByID(vehicle, item.validatorID) end
        end
        vehicle.Validators = normalized
        for _, item in ipairs(normalized) do
            if not IsValid(SpawnValidatorOnVehicle(vehicle, item)) then
                for _, failedItem in ipairs(normalized) do
                    if failedItem.validatorID then RemoveValidatorByID(vehicle, failedItem.validatorID) end
                end
                vehicle.Validators = previous
                for _, oldItem in ipairs(previous) do SpawnValidatorOnVehicle(vehicle, oldItem) end
                return false
            end
        end
        if not SaveValidatorData(vehicle, vehicle.Validators) then
            for _, item in ipairs(normalized) do RemoveValidatorByID(vehicle, item.validatorID) end
            vehicle.Validators = previous
            for _, oldItem in ipairs(previous) do SpawnValidatorOnVehicle(vehicle, oldItem) end
            return false
        end
        return true
    end

    net.Receive("svas_templates_apply_local", function(_, ply)
        local vehicle = GetMainVehicle(net.ReadEntity())
        local entries = net.ReadTable()
        if not ApplyTemplateData(ply, vehicle, entries) then
            SendTemplateStatus(ply, "Не удалось применить личный шаблон: проверьте права, транспорт и состав шаблона.")
            return
        end
        SendTemplateStatus(ply, "Личный шаблон успешно применён.")
    end)

    net.Receive("svas_templates_apply_server", function(_, ply)
        local vehicle = GetMainVehicle(net.ReadEntity())
        local templateID = net.ReadUInt(32)
        if not CanManageValidators(ply, vehicle) or templateID < 1 then return end
        local row = sql.QueryRow(
            "SELECT vehicle_class, payload FROM " .. TEMPLATE_TABLE .. " WHERE id = " .. templateID
        )
        if not row or row.vehicle_class ~= vehicle:GetClass() then
            SendTemplateStatus(ply, "Шаблон не найден или предназначен для другого транспорта.")
            return
        end
        local entries = util.JSONToTable(row.payload or "")
        if not ApplyTemplateData(ply, vehicle, entries) then
            SendTemplateStatus(ply, "Не удалось применить серверный шаблон.")
            return
        end
        SendTemplateStatus(ply, "Серверный шаблон успешно применён.")
    end)

    function TOOL:LeftClick(trace)
        local ply = self:GetOwner()
        if not IsValid(ply) or not ply:IsAdmin() then return false end
        local ent = trace.Entity

        if not IsValid(ent) then
            return false
        end

        local mainVehicle = GetMainVehicle(ent)
        if not CanManageValidators(ply, mainVehicle) then
            ply:ChatPrint("[SVAS] Недостаточно прав или вы слишком далеко от транспорта.")
            return false
        end

        if not IsValid(mainVehicle) then
            ply:ChatPrint("[SVAS] Не удалось определить основную машину.")
            return false
        end

        local mainClass = mainVehicle:GetClass()

        local query =
            "SELECT * FROM " .. TABLE_SERVER ..
            " WHERE class = " .. sql.SQLStr(mainClass) ..
            " OR trailer_class = " .. sql.SQLStr(mainClass)

        local rows = sql.Query(query)

        if not rows or not rows[1] then
            ply:ChatPrint("[SVAS] Этот транспорт не разрешен.")
            return true
        end

        local row = rows[1]

        if not mainVehicle.Validators then
            mainVehicle.Validators = {}
        end

        local trailer = FindTrailer(mainVehicle)
        if IsValid(trailer) then
            mainVehicle.SVASTrailer = trailer
            trailer.SVASMainVehicle = mainVehicle
        else
            mainVehicle.SVASTrailer = nil
        end

        local validators = mainVehicle.Validators

        net.Start("validator_open_menu")
            net.WriteEntity(ent)
            net.WriteString(row.class or mainClass)
            net.WriteString(row.name or mainClass)
            net.WriteString(row.trailer_class or "")
            net.WriteEntity(mainVehicle.SVASTrailer or NULL)
            net.WriteEntity(mainVehicle)
            net.WriteTable(validators)
        net.Send(ply)

        return true
    end

end