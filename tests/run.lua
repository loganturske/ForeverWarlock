-- SPDX-License-Identifier: MIT
-- Run from the repository root with stock Lua 5.1. No external test framework.
local passed, failed = 0, 0

local function equal(actual, expected, message)
    if actual ~= expected then
        error((message or "Unexpected value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function check(condition, message)
    if not condition then
        error(message or "Assertion failed", 2)
    end
end

local function test(name, callback)
    local ok, problem = pcall(callback)
    if ok then
        passed = passed + 1
        io.write("PASS ", name, "\n")
    else
        failed = failed + 1
        io.write("FAIL ", name, "\n  ", tostring(problem), "\n")
    end
end

local ns = {}
local function loadAddon(file, target)
    assert(loadfile("ForeverWarlock/" .. file .. ".lua"))("ForeverWarlock", target or ns)
end
loadAddon("Config")
local Config = ns.Config

test("corrupted saved settings are sanitized without shared defaults", function()
    local first = Config.Normalize({
        enabled = "yes", scale = 0 / 0, bane = "both", tracked = false,
        position = { point = "BAD", relativePoint = 3, x = math.huge, y = "oops" },
    })
    equal(first.enabled, true)
    equal(first.scale, 1)
    equal(first.bane, "agony")
    equal(first.position.point, "CENTER")
    equal(first.position.relativePoint, "CENTER")
    equal(first.position.x, 0)
    equal(first.position.y, -150)
    first.tracked.immolate = false
    equal(Config.Normalize().tracked.immolate, true)
    equal(Config.Normalize("corrupt").schemaVersion, 1)
end)

test("valid saved character choices survive normalization", function()
    local settings = Config.Normalize({ enabled = false, combatOnly = false, bane = "doom", scale = 1.4,
        tracked = { immolate = false }, position = { point = "TOP", relativePoint = "TOP", x = 10, y = -20 } })
    equal(settings.enabled, false)
    equal(settings.combatOnly, false)
    equal(settings.tracked.immolate, false)
    equal(settings.position.x, 10)
    equal(settings.bane, "doom")
    equal(settings.scale, 1.4)
end)

test("commands accept explicit on/off values and preserve unrelated choices", function()
    local original = Config.Normalize()
    local updated, action = Config.Command(original, " TRACK  IMMOLATE  off ")
    equal(action, "apply")
    equal(updated.tracked.immolate, false)
    equal(updated.tracked.corruption, true)
    equal(original.tracked.immolate, true)
    updated = Config.Command(updated, "combat off")
    equal(updated.combatOnly, false)
    updated = Config.Command(updated, "bane doom")
    equal(updated.bane, "doom")
    updated = Config.Command(updated, "scale 0.7")
    equal(updated.scale, 0.7)
    updated = Config.Command(updated, "scale 1.8")
    equal(updated.scale, 1.8)
end)

test("invalid commands cannot alter settings", function()
    local original = Config.Normalize()
    for _, command in ipairs({ "scale -1", "scale 1e999", "scale 0", "scale 1.81", "scale 1 junk",
        "bane both", "track agony on", "track unknown off", "combat maybe", "reset now", "typo" }) do
        local result, action = Config.Command(original, command)
        equal(result, nil, command)
        equal(action, "error", command)
    end
    equal(original.bane, "agony")
end)

test("reset restores independent default settings", function()
    local settings = Config.Normalize({ enabled = false, bane = "off", scale = 1.7 })
    local reset, action = Config.Command(settings, "reset")
    equal(action, "apply")
    equal(reset.enabled, true)
    equal(reset.bane, "agony")
    equal(reset.scale, 1)
    equal(settings.enabled, false)
end)

-- A spellbook fixture has learned, future, passive, off-spec, flyout, replacement,
-- downranked and localized entries. These model documented API results, not auras.
Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1, Flyout = 2 } }
local spellNames = {
    [172] = "Corruption", [6222] = "Corruption", [980] = "Bane of Agony",
    [603] = "Bane of Doom", [18265] = "Siphon Life", [18879] = "Siphon Life", [348] = "Immolate",
}
local spellItems, known = {}, {}
C_Spell = { GetSpellInfo = function(id)
    if spellNames[id] then
        return { name = spellNames[id] }
    end
end }
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #spellItems } end,
    GetSpellBookItemInfo = function(index, bank)
        equal(bank, Enum.SpellBookSpellBank.Player)
        return spellItems[index]
    end,
    IsSpellKnown = function(id, bank)
        equal(bank, Enum.SpellBookSpellBank.Player)
        return known[id] == true
    end,
}

local function book(items)
    spellItems, known = {}, {}
    for _, item in ipairs(items) do
        local entry = { actionID = item[1], spellID = item[1], name = item[2], iconID = 123,
            itemType = Enum.SpellBookItemType.Spell, isPassive = false, isOffSpec = false }
        for key, value in pairs(item.extra or {}) do
            entry[key] = value
        end
        spellItems[#spellItems + 1] = entry
        known[entry.spellID] = item.known ~= false
    end
end
loadAddon("Spells")

test("only learned enabled spell families create reminders", function()
    book({ { 172, "Corruption" }, { 980, "Bane of Agony" }, { 18265, "Siphon Life", known = false },
        { 348, "Immolate", extra = { isPassive = true } }, { 603, "Bane of Doom" } })
    local entries = ns.Spells.Build(Config.Normalize())
    equal(#entries, 2)
    equal(entries[1].key, "corruption")
    equal(entries[2].key, "agony")
end)

test("rank families and spellbook replacements share one row", function()
    book({ { 172, "Corruption" }, { 6222, "Corruption" },
        { 999001, "Corruption", extra = { actionID = 6222 } } })
    local entries = ns.Spells.Build(Config.Normalize())
    equal(#entries, 1)
    check(entries[1].spellIDs[172])
    check(entries[1].spellIDs[6222])
    check(entries[1].spellIDs[999001])
end)

test("localized names discover additional learned rank IDs", function()
    local previous = spellNames[172]
    spellNames[172] = "Verderbnis"
    book({ { 999002, "Verderbnis" } })
    local entries = ns.Spells.Build(Config.Normalize())
    spellNames[172] = previous
    equal(#entries, 1)
    equal(entries[1].name, "Verderbnis")
    check(entries[1].spellIDs[999002])
end)

test("off-spec and flyout entries are ignored", function()
    book({ { 172, "Corruption", extra = { isOffSpec = true } },
        { 348, "Immolate", extra = { itemType = Enum.SpellBookItemType.Flyout } } })
    equal(#ns.Spells.Build(Config.Normalize()), 0)
end)

test("Bane selection never requests Agony and Doom together", function()
    book({ { 980, "Bane of Agony" }, { 603, "Bane of Doom" } })
    for _, selection in ipairs({ "agony", "doom", "off" }) do
        local entries = ns.Spells.Build(Config.Normalize({ bane = selection }))
        if selection == "off" then
            equal(#entries, 0)
        else
            equal(#entries, 1)
            equal(entries[1].key, selection)
        end
    end
end)

test("higher-rank Siphon Life and Immolate work without knowing rank one", function()
    book({ { 18879, "Siphon Life" }, { 11668, "Immolate" } })
    local entries = ns.Spells.Build(Config.Normalize())
    equal(#entries, 2)
    equal(entries[1].key, "siphon")
    equal(entries[2].key, "immolate")
    check(entries[1].spellIDs[18265])
    check(entries[2].spellIDs[348])
end)

-- Strict native API contract doubles. They deliberately do not simulate auras or
-- prove Blizzard's rendering. Once initialized, native buttons reject all access.
local frames, drivers, calls, timers = {}, {}, {}, {}
local combat, playerClass = false, "WARLOCK"
local messages = {}
local function record(name)
    calls[name] = (calls[name] or 0) + 1
end
local methods = {}
local function object(kind, parent)
    return setmetatable({
        kind = kind, parent = parent, scripts = {}, events = {}, nativeSlots = {}, level = 1, shown = true,
    }, {
        __index = function(self, key)
            if rawget(self, "nativeLocked") then
                error("Native aura button accessed after initialization: " .. key)
            end
            local method = methods[key]
            if not method then
                error("Undocumented/unmodeled method: " .. key)
            end
            return method
        end,
    })
end
for _, name in ipairs({ "SetClampedToScreen", "SetFrameStrata", "SetAllPoints", "SetUnit",
    "SetEditModePreviewEnabled", "SetEnabled", "SetSize", "SetFont", "SetJustifyH", "SetTextColor",
    "SetWidth", "SetTexture", "SetTexCoord", "SetDesaturated", "SetColorTexture", "SetDrawEdge",
    "SetHideCountdownNumbers", "SetLooping", "SetFromAlpha", "SetToAlpha", "SetDuration",
    "SetMovable", "EnableMouse", "RegisterForDrag", "StopMovingOrSizing", "StartMoving" }) do
    methods[name] = function() record(name) end
end
function methods:SetPoint(...) self.point = { ... } end
function methods:GetPoint() return "CENTER", UIParent, "CENTER", 15, -25 end
function methods:ClearAllPoints() self.point = nil end
function methods:SetScale(value) self.scale = value end
function methods:SetText(value) self.value = value end
function methods:SetFrameLevel(value) self.level = value end
function methods:GetFrameLevel() return self.level end
function methods:CreateFontString() return object("FontString", self) end
function methods:CreateTexture() return object("Texture", self) end
function methods:CreateAnimationGroup() return object("AnimationGroup", self) end
function methods:CreateAnimation() return object("Alpha", self) end
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
function methods:SetScript(name, callback) self.scripts[name] = callback end
function methods:RegisterEvent(name) self.events = self.events or {}; self.events[name] = true end
function methods:UnregisterAllEvents() self.events = {} end
function methods:UpdateAllAuras() record("UpdateAllAuras") end
for _, name in ipairs({ "SetIcon", "SetSpellName", "SetDurationText", "SetDurationCooldown",
    "AddPandemicRegion", "AddPandemicActiveAnimation" }) do
    methods[name] = function(self, child)
        check(child ~= nil)
        local ancestor = child.parent
        while ancestor and ancestor ~= self do
            ancestor = ancestor.parent
        end
        check(ancestor == self, "Native presentation bindings must belong to the aura button")
        record(name)
    end
end
function methods:AddAuraSlot(key, filter, options)
    check(not combat, "Slots must be allocated outside combat")
    equal(filter, "HARMFUL|PLAYER")
    equal(options.candidateFilters.isFromPlayerOrPlayerPet, true)
    check(type(options.candidateFilters.includeSpellIDs) == "table")
    check(options.templateNames == nil, "The container supplies CustomAuraButtonTemplate itself")
    self.nativeSlots = self.nativeSlots or {}
    check(self.nativeSlots[key] == nil, "Duplicate native slot")
    local button = object("AuraButton", self)
    options.initializeFrame(button)
    button.nativeLocked = true
    self.nativeSlots[key] = { button = button, options = options, enabled = true }
    record("AddAuraSlot")
    return button
end
function methods:SetAuraSlotEnabled(key, value)
    check(not combat, "Slot configuration must be deferred in combat")
    self.nativeSlots[key].enabled = value
end
function methods:SetAuraSlotCandidateFilters(key, filters)
    check(not combat, "Filter changes must be deferred in combat")
    check(self.nativeSlots[key] ~= nil)
    self.nativeSlots[key].filters = filters
end
function CreateFrame(kind, name, parent, template)
    local frame = object(kind, parent)
    frame.name, frame.template = name, template
    frames[#frames + 1] = frame
    return frame
end
UIParent = object("Frame")
STANDARD_TEXT_FONT = "Fonts/test.ttf"
function RegisterStateDriver(frame, state, condition)
    check(not combat, "Visibility driver changes must be deferred in combat")
    equal(state, "visibility")
    drivers[frame] = condition
end
function InCombatLockdown() return combat end
function GetBuildInfo() return "1.60.1", "fixture", "date", 16001 end
function UnitClass() return playerClass, playerClass end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, value) messages[#messages + 1] = value end }
C_Timer = { NewTimer = function(_, callback)
    timers[#timers + 1] = callback
    return {}
end }
SlashCmdList = {}
loadAddon("Display")

test("visibility excludes disabled, untrained, friendly, and dead-target displays", function()
    local settings = Config.Normalize()
    equal(ns.Display.Visibility(settings, 0), "hide")
    equal(ns.Display.Visibility(settings, 3), "[combat,harm,nodead] show; hide")
    settings.combatOnly = false
    equal(ns.Display.Visibility(settings, 3), "[harm,nodead] show; hide")
    settings.enabled = false
    equal(ns.Display.Visibility(settings, 3), "hide")
end)

test("native slots bind timers and refresh cues without reading aura data", function()
    book({ { 172, "Corruption" }, { 980, "Bane of Agony" } })
    ns.Display:Configure(ns.Spells.Build(Config.Normalize()), Config.Normalize())
    equal(calls.AddAuraSlot, 2)
    equal(calls.SetDurationText, 2)
    equal(calls.SetDurationCooldown, 2)
    equal(calls.AddPandemicRegion, 4)
    equal(calls.AddPandemicActiveAnimation, 2)
    equal(drivers[ns.Display.root], "[combat,harm,nodead] show; hide")
    ns.Display:RefreshTarget()
    equal(calls.UpdateAllAuras, 1)
end)

test("reconfiguration reuses fixed slots and never accesses restricted buttons", function()
    local settings = Config.Normalize({ tracked = { corruption = false } })
    ns.Display:Configure(ns.Spells.Build(settings), settings)
    equal(calls.AddAuraSlot, 2)
    equal(ns.Display.container.nativeSlots.corruption.enabled, false)
    equal(ns.Display.container.nativeSlots.agony.enabled, true)
    settings.tracked.corruption = true
    ns.Display:Configure(ns.Spells.Build(settings), settings)
    equal(calls.AddAuraSlot, 2)
    equal(ns.Display.container.nativeSlots.corruption.enabled, true)
end)

local eventFrame
local function event(name, ...)
    eventFrame.scripts.OnEvent(eventFrame, name, ...)
end
local function flushTimers()
    local pendingTimers = timers
    timers = {}
    for _, callback in ipairs(pendingTimers) do callback() end
end
ForeverWarlockDB = nil
loadAddon("Core")
eventFrame = frames[#frames]

test("login loads per-character settings and repeated spell events are coalesced", function()
    event("ADDON_LOADED", "ForeverWarlock")
    event("PLAYER_LOGIN")
    check(ForeverWarlockDB.enabled)
    event("SPELLS_CHANGED")
    event("SPELLS_CHANGED")
    equal(#timers, 1)
    flushTimers()
    SlashCmdList.FOREVERWARLOCK("status")
    check(string.find(messages[#messages], "carry%-over") ~= nil)
end)

test("combat settings are blocked and pending spell changes apply after combat", function()
    combat = true
    SlashCmdList.FOREVERWARLOCK("disable")
    equal(ForeverWarlockDB.enabled, true)
    book({ { 172, "Corruption" }, { 348, "Immolate" } })
    event("SPELLS_CHANGED")
    equal(#timers, 0)
    equal(ns.Display.container.nativeSlots.immolate, nil)
    event("PLAYER_TARGET_CHANGED")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    check(ns.Display.container.nativeSlots.immolate.enabled)
    equal(ns.Display.container.nativeSlots.agony.enabled, false)
end)

test("preview closes at combat start without changing protected layout", function()
    SlashCmdList.FOREVERWARLOCK("unlock")
    equal(ForeverWarlockDB.locked, false)
    check(ns.Display.preview.shown)
    combat = true
    event("PLAYER_REGEN_DISABLED")
    equal(ns.Display.preview.shown, false)
    combat = false
    SlashCmdList.FOREVERWARLOCK("lock")
    equal(ForeverWarlockDB.locked, true)
end)

test("preview position persists and reset recovers offscreen settings", function()
    SlashCmdList.FOREVERWARLOCK("unlock")
    ns.Display.preview.scripts.OnDragStop()
    equal(ForeverWarlockDB.position.x, 15)
    equal(ForeverWarlockDB.position.y, -25)
    SlashCmdList.FOREVERWARLOCK("reset")
    equal(ForeverWarlockDB.position.x, 0)
    equal(ForeverWarlockDB.position.y, -150)
    equal(ForeverWarlockDB.locked, true)
end)

test("non-Warlock characters never initialize native UI", function()
    local isolated = { Config = Config, Spells = ns.Spells, Display = {
        Configure = function() error("Non-Warlock must not configure display") end,
    } }
    playerClass = "MAGE"
    loadAddon("Core", isolated)
    local frame = frames[#frames]
    frame.scripts.OnEvent(frame, "ADDON_LOADED", "ForeverWarlock")
    frame.scripts.OnEvent(frame, "PLAYER_LOGIN")
    equal(next(frame.events), nil)
    playerClass = "WARLOCK"
end)

test("native initialization failure closes the display and stops repeated allocation", function()
    local attempts, closed = 0, 0
    local isolated = { Config = Config, Spells = ns.Spells, Display = {
        Configure = function() attempts = attempts + 1; error("Missing native contract") end,
        Disable = function() closed = closed + 1 end,
    } }
    loadAddon("Core", isolated)
    local frame = frames[#frames]
    frame.scripts.OnEvent(frame, "ADDON_LOADED", "ForeverWarlock")
    frame.scripts.OnEvent(frame, "PLAYER_LOGIN")
    equal(closed, 1)
    frame.scripts.OnEvent(frame, "SPELLS_CHANGED")
    flushTimers()
    equal(attempts, 1)
    SlashCmdList.FOREVERWARLOCK("status")
    check(string.find(messages[#messages], "Missing native contract", 1, true))
end)

test("TOC loads every module in order and targets Forever", function()
    local file = assert(io.open("ForeverWarlock/ForeverWarlock.toc", "r"))
    local contents = file:read("*a")
    file:close()
    check(string.find(contents, "## Interface: 16001", 1, true))
    check(string.find(contents, "## Dependencies: Blizzard_AuraContainer", 1, true))
    check(string.find(contents, "## SavedVariablesPerCharacter: ForeverWarlockDB", 1, true))
    local declared = {}
    for line in string.gmatch(contents, "[^\r\n]+") do
        if string.match(line, "%.lua$") then declared[#declared + 1] = line end
    end
    equal(table.concat(declared, ","), "Config.lua,Spells.lua,Display.lua,Core.lua")
end)

io.write("\n", passed, " passed; ", failed, " failed\n")
if failed > 0 then os.exit(1) end
