-- SPDX-License-Identifier: MIT
local addonName, ns = ...
local Display = { slots = {} }
ns.Display = Display

local WIDTH, ROW_HEIGHT, GAP, HEADER = 320, 44, 5, 39

local function text(parent, size, x, y, value, r, g, b)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    label:SetText(value)
    label:SetTextColor(r or 1, g or 1, b or 1)
    return label
end

local function fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints(parent)
    texture:SetColorTexture(r, g, b, a or 1)
    return texture
end

local function icon(parent, textureID, desaturated)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetSize(32, 32)
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -6)
    texture:SetTexture(textureID)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    texture:SetDesaturated(desaturated)
    return texture
end

local function position(frame, settings)
    local p = settings.position
    frame:SetScale(settings.scale)
    frame:ClearAllPoints()
    frame:SetPoint(p.point, UIParent, p.relativePoint, p.x, p.y)
end

local function title(frame, preview)
    fill(frame, "BACKGROUND", 0.025, 0.028, 0.04, 0.96)
    text(frame, 14, 12, -9, preview and "FOREVER WARLOCK / PREVIEW" or "FOREVER WARLOCK", 0.8, 0.65, 1)
    local subtitle = preview and "Sample states / drag when unlocked"
        or "Your target DoTs / choose what is worth applying"
    text(frame, 10, 12, -26, subtitle, 0.7, 0.72, 0.78)
end

function Display.Visibility(settings, spellCount)
    if not settings.enabled or spellCount == 0 then
        return "hide"
    end
    if settings.combatOnly then
        return "[combat,harm,nodead] show; hide"
    end
    return "[harm,nodead] show; hide"
end

function Display:Create()
    if self.root then
        return
    end
    self.root = CreateFrame("Frame", addonName .. "Frame", UIParent, "SecureHandlerStateTemplate")
    self.root:SetClampedToScreen(true)
    self.root:SetFrameStrata("MEDIUM")
    title(self.root, false)

    self.container = CreateFrame("AuraContainer", nil, self.root, "CustomAuraContainerTemplate")
    self.container:SetAllPoints(self.root)
    self.container:SetUnit("target")
    self.container:SetEditModePreviewEnabled(false)
    self.container:SetEnabled(true)
    RegisterStateDriver(self.root, "visibility", "hide")
end

function Display:CreateSlot(entry)
    local holder = CreateFrame("Frame", nil, self.root)
    holder:SetSize(WIDTH - 20, ROW_HEIGHT)
    holder:SetFrameLevel(self.root:GetFrameLevel() + 1)
    fill(holder, "BACKGROUND", 0.14, 0.055, 0.055)
    local missingIcon = icon(holder, entry.icon, true)
    local missingName = text(holder, 12, 47, -7, entry.name)
    missingName:SetWidth(235)
    text(holder, 10, 47, -25, "MISSING / CHECK DOT", 1, 0.6, 0.35)

    -- This callback runs during allocation, before Blizzard applies access restrictions.
    -- It receives a frame, never live aura values. All bindings and transitions below
    -- are driven by Blizzard's secure code. Keep no reference to the native button.
    self.container:AddAuraSlot(entry.key, "HARMFUL|PLAYER", {
        candidateFilters = { includeSpellIDs = entry.spellIDs, isFromPlayerOrPlayerPet = true },
        initializeFrame = function(button)
            button:SetAllPoints(holder)
            button:SetFrameLevel(holder:GetFrameLevel() + 2)
            fill(button, "BACKGROUND", 0.045, 0.055, 0.07)
            button:SetIcon(icon(button, entry.icon, false))
            local name = text(button, 12, 47, -7, "")
            name:SetWidth(185)
            button:SetSpellName(name)
            text(button, 10, 47, -25, "ACTIVE", 0.5, 0.9, 0.65)

            local duration = text(button, 14, 240, -6, "")
            duration:SetWidth(54)
            duration:SetJustifyH("RIGHT")
            button:SetDurationText(duration)

            local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
            cooldown:SetSize(32, 32)
            cooldown:SetPoint("TOPLEFT", button, "TOPLEFT", 6, -6)
            cooldown:SetDrawEdge(false)
            cooldown:SetHideCountdownNumbers(true)
            button:SetDurationCooldown(cooldown)

            local glow = button:CreateTexture(nil, "BORDER")
            glow:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
            glow:SetSize(WIDTH - 20, 3)
            glow:SetColorTexture(1, 0.75, 0.15, 1)
            button:AddPandemicRegion(glow)
            local refresh = text(button, 10, 168, -25, "REFRESH WINDOW", 1, 0.8, 0.3)
            button:AddPandemicRegion(refresh)

            local pulse = glow:CreateAnimationGroup()
            pulse:SetLooping("BOUNCE")
            local alpha = pulse:CreateAnimation("Alpha")
            alpha:SetFromAlpha(0.25)
            alpha:SetToAlpha(1)
            alpha:SetDuration(0.65)
            button:AddPandemicActiveAnimation(pulse)
        end,
    })

    local slot = { holder = holder, icon = missingIcon, name = missingName }
    self.slots[entry.key] = slot
    return slot
end

function Display:Configure(entries, settings)
    self:Create()
    -- Settings and layout are updated only outside combat. We do not read any
    -- native button's visibility, text, alpha, animations, or aura assignments.
    for key, slot in pairs(self.slots) do
        self.container:SetAuraSlotEnabled(key, false)
        slot.holder:Hide()
    end
    for index, entry in ipairs(entries) do
        local slot = self.slots[entry.key] or self:CreateSlot(entry)
        slot.holder:ClearAllPoints()
        slot.holder:SetPoint("TOPLEFT", self.root, "TOPLEFT", 10, -HEADER - (index - 1) * (ROW_HEIGHT + GAP))
        slot.icon:SetTexture(entry.icon)
        slot.name:SetText(entry.name)
        slot.holder:Show()
        self.container:SetAuraSlotCandidateFilters(entry.key, {
            includeSpellIDs = entry.spellIDs, isFromPlayerOrPlayerPet = true,
        })
        self.container:SetAuraSlotEnabled(entry.key, true)
    end
    self.root:SetSize(WIDTH, HEADER + #entries * (ROW_HEIGHT + GAP) + 6)
    position(self.root, settings)
    RegisterStateDriver(self.root, "visibility", Display.Visibility(settings, #entries))
end

function Display:RefreshTarget()
    if self.container then
        self.container:UpdateAllAuras()
    end
end

function Display:HidePreview()
    if self.preview then
        self.preview:StopMovingOrSizing()
        self.preview:Hide()
    end
end

-- A separate, unprotected sample panel. It never samples the secure display.
function Display:ShowPreview(settings, savePosition)
    if not self.preview then
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetFrameStrata("HIGH")
        frame:SetClampedToScreen(true)
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetSize(WIDTH, HEADER + 3 * (ROW_HEIGHT + GAP) + 6)
        title(frame, true)
        local states = {
            { "Corruption", "MISSING / CHECK DOT", 1, 0.6, 0.35 },
            { "Bane of Agony", "ACTIVE / 12s", 0.5, 0.9, 0.65 },
            { "Siphon Life", "REFRESH WINDOW (sample)", 1, 0.8, 0.3 },
        }
        for index, state in ipairs(states) do
            local row = CreateFrame("Frame", nil, frame)
            row:SetSize(WIDTH - 20, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -HEADER - (index - 1) * (ROW_HEIGHT + GAP))
            fill(row, "BACKGROUND", 0.06, 0.065, 0.09)
            text(row, 12, 10, -7, state[1])
            text(row, 10, 10, -25, state[2], state[3], state[4], state[5])
        end
        frame:SetScript("OnDragStart", function()
            if not InCombatLockdown() and not self.previewSettings.locked then
                frame:StartMoving()
            end
        end)
        frame:SetScript("OnDragStop", function()
            frame:StopMovingOrSizing()
            if not InCombatLockdown() then
                local point, _, relativePoint, x, y = frame:GetPoint(1)
                self.savePosition({ point = point, relativePoint = relativePoint, x = x, y = y })
            end
        end)
        self.preview = frame
    end
    self.previewSettings = settings
    self.savePosition = savePosition
    position(self.preview, settings)
    self.preview:Show()
end

function Display:Disable()
    if self.root then
        RegisterStateDriver(self.root, "visibility", "hide")
    end
    self:HidePreview()
end
