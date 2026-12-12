-- SPDX-License-Identifier: MIT
local _, ns = ...
local Config = {}
ns.Config = Config

local anchors = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true,
    LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function finiteNumber(value, minimum, maximum, fallback)
    if type(value) == "number" and value == value and value >= minimum and value <= maximum then
        return value
    end
    return fallback
end

local function boolean(value, fallback)
    if type(value) == "boolean" then
        return value
    end
    return fallback
end

-- Copy and validate every saved field; never share a mutable default table.
function Config.Normalize(raw)
    raw = type(raw) == "table" and raw or {}
    local position = type(raw.position) == "table" and raw.position or {}
    local tracked = type(raw.tracked) == "table" and raw.tracked or {}
    local bane = raw.bane
    if bane ~= "agony" and bane ~= "doom" and bane ~= "off" then
        bane = "agony"
    end

    return {
        schemaVersion = 1,
        enabled = boolean(raw.enabled, true),
        locked = boolean(raw.locked, true),
        combatOnly = boolean(raw.combatOnly, true),
        scale = finiteNumber(raw.scale, 0.7, 1.8, 1),
        bane = bane,
        tracked = {
            corruption = boolean(tracked.corruption, true),
            siphon = boolean(tracked.siphon, true),
            immolate = boolean(tracked.immolate, true),
        },
        position = {
            point = anchors[position.point] and position.point or "CENTER",
            relativePoint = anchors[position.relativePoint] and position.relativePoint or "CENTER",
            x = finiteNumber(position.x, -10000, 10000, 0),
            y = finiteNumber(position.y, -10000, 10000, -150),
        },
    }
end

local function onOff(word)
    if word == "on" then
        return true
    elseif word == "off" then
        return false
    end
end

-- Returns a new settings table and an action. Invalid input has no side effects.
function Config.Command(current, message)
    local words = {}
    for word in string.gmatch(string.lower(message or ""), "%S+") do
        words[#words + 1] = word
    end
    local command = words[1] or "help"
    local nextSettings = Config.Normalize(current)

    if #words <= 1 then
        if command == "help" or command == "status" or command == "test" then
            return nextSettings, command
        elseif command == "unlock" then
            nextSettings.locked = false
            return nextSettings, "preview", "Unlocked. Drag the preview header, then /fwl lock."
        elseif command == "lock" then
            nextSettings.locked = true
            return nextSettings, "apply", "Position locked; preview closed."
        elseif command == "enable" or command == "disable" then
            nextSettings.enabled = command == "enable"
            return nextSettings, "apply", "Reminders " .. (nextSettings.enabled and "enabled." or "disabled.")
        elseif command == "reset" then
            return Config.Normalize(), "apply", "Settings and position reset."
        end
    elseif command == "combat" and #words == 2 and onOff(words[2]) ~= nil then
        nextSettings.combatOnly = onOff(words[2])
        return nextSettings, "apply", "Combat-only display " .. words[2] .. "."
    elseif command == "scale" and #words == 2 then
        local scale = tonumber(words[2])
        if finiteNumber(scale, 0.7, 1.8) then
            nextSettings.scale = scale
            return nextSettings, "apply", "Scale set to " .. words[2] .. "."
        end
    elseif command == "bane" and #words == 2 then
        if words[2] == "agony" or words[2] == "doom" or words[2] == "off" then
            nextSettings.bane = words[2]
            return nextSettings, "apply", "Bane selection: " .. words[2] .. "."
        end
    elseif command == "track" and #words == 3 and onOff(words[3]) ~= nil then
        if nextSettings.tracked[words[2]] ~= nil then
            nextSettings.tracked[words[2]] = onOff(words[3])
            return nextSettings, "apply", words[2] .. " reminders " .. words[3] .. "."
        end
    end

    return nil, "error", "Unknown command or invalid value. Type /fwl help."
end
