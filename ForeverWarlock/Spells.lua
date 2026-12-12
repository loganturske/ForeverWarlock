-- SPDX-License-Identifier: MIT
local _, ns = ...
local Spells = {}
ns.Spells = Spells

-- Family IDs identify spells; durations and refresh rules always come from the client.
-- The live spellbook also contributes replacement IDs and localized rank matches.
local families = {
    { key = "corruption", ids = { 172, 6222, 6223, 7648, 11671, 11672, 25311 } },
    { key = "agony", ids = { 980, 1014, 6217, 11711, 11712, 11713 } },
    { key = "doom", ids = { 603 } },
    { key = "siphon", ids = { 18265, 18879, 18880, 18881 } },
    { key = "immolate", ids = { 348, 707, 1094, 2941, 11665, 11667, 11668, 25309 } },
}

function Spells.HasAPIs()
    return C_Spell and type(C_Spell.GetSpellInfo) == "function"
        and C_SpellBook and type(C_SpellBook.GetNumSpellBookSkillLines) == "function"
        and type(C_SpellBook.GetSpellBookSkillLineInfo) == "function"
        and type(C_SpellBook.GetSpellBookItemInfo) == "function"
        and type(C_SpellBook.IsSpellKnown) == "function"
        and Enum and Enum.SpellBookSpellBank and Enum.SpellBookItemType
end

-- Called only outside combat. No aura, health, cooldown, or combat-log data is read.
function Spells.Build(settings)
    local byID, byName, entries = {}, {}, {}
    for _, family in ipairs(families) do
        local entry = { key = family.key, spellIDs = {} }
        entries[#entries + 1] = entry
        for _, id in ipairs(family.ids) do
            byID[id] = entry
            entry.spellIDs[id] = true
            local info = C_Spell.GetSpellInfo(id)
            if info and info.name and info.name ~= "" then
                byName[info.name] = entry
            end
        end
    end

    local bank = Enum.SpellBookSpellBank.Player
    for lineIndex = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local line = C_SpellBook.GetSpellBookSkillLineInfo(lineIndex)
        if line then
            for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive
                    and not item.isOffSpec and item.spellID and C_SpellBook.IsSpellKnown(item.spellID, bank) then
                    local entry = byID[item.spellID] or byID[item.actionID] or byName[item.name]
                    if entry then
                        entry.spellIDs[item.spellID] = true
                        if item.actionID then
                            entry.spellIDs[item.actionID] = true
                        end
                        entry.known = true
                        entry.name = item.name
                        entry.icon = item.iconID
                    end
                end
            end
        end
    end

    local selected = {}
    for _, entry in ipairs(entries) do
        local enabled = settings.tracked[entry.key] == true or settings.bane == entry.key
        if entry.known and enabled then
            selected[#selected + 1] = entry
        end
    end
    return selected
end
