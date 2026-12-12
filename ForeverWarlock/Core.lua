-- SPDX-License-Identifier: MIT
local addonName, ns = ...
local events = CreateFrame("Frame")
local settings, initialized, pending, refreshTimer
local failure, trackedNames

local function printMessage(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffbd9affForeverWarlock:|r " .. message)
end

local function save(value)
    settings = ns.Config.Normalize(value)
    ForeverWarlockDB = settings
end

local function apply()
    if not initialized or failure then
        return
    end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    local ok, problem = pcall(function()
        local entries = ns.Spells.Build(settings)
        ns.Display:Configure(entries, settings)
        trackedNames = {}
        for _, entry in ipairs(entries) do
            trackedNames[#trackedNames + 1] = entry.name
        end
    end)
    if not ok then
        ns.Display:Disable()
        if not failure then
            printMessage("Native display unavailable; reminders disabled. /fwl status shows the error.")
        end
        failure = tostring(problem)
    end
end

local function queueRefresh()
    if not initialized then
        return
    end
    if InCombatLockdown() then
        pending = true
    elseif not refreshTimer then
        refreshTimer = C_Timer.NewTimer(0.15, function()
            refreshTimer = nil
            apply()
        end)
    end
end

local function status()
    local version, build, _, interface = GetBuildInfo()
    printMessage("v0.1.0 / client " .. version .. " (" .. build .. ") / interface " .. interface)
    if failure then
        printMessage("Unavailable: " .. failure)
        return
    end
    printMessage((settings.enabled and "Enabled" or "Disabled") .. "; bane=" .. settings.bane
        .. "; combat-only=" .. tostring(settings.combatOnly) .. "; scale=" .. settings.scale)
    printMessage("Tracked learned spells: " .. (#trackedNames > 0 and table.concat(trackedNames, ", ") or "none yet"))
    printMessage("Visual reminders; refresh highlights use only client-reported carry-over windows.")
end

local function help()
    printMessage("/fwl test | unlock | lock | enable | disable | status | reset")
    printMessage("/fwl combat on|off / /fwl scale 0.7..1.8 / /fwl bane agony|doom|off")
    printMessage("/fwl track corruption|siphon|immolate on|off")
end

local function command(message)
    if not initialized then
        printMessage("Available after login on a Warlock with the Forever native aura APIs.")
        return
    end
    local nextSettings, action, response = ns.Config.Command(settings, message)
    if action == "help" then
        help()
    elseif action == "status" then
        status()
    elseif action == "error" then
        printMessage(response)
    elseif InCombatLockdown() then
        printMessage("Change settings or preview after combat.")
    elseif action == "test" or action == "preview" then
        save(nextSettings)
        ns.Display:ShowPreview(settings, function(newPosition)
            settings.position = newPosition
            save(settings)
            apply()
        end)
        if response then
            printMessage(response)
        end
        printMessage("Sample preview open; /fwl lock closes it. Preview closes when combat starts.")
    else
        save(nextSettings)
        ns.Display:HidePreview()
        apply()
        if response then
            printMessage(response)
        end
    end
end

SLASH_FOREVERWARLOCK1 = "/fwl"
SLASH_FOREVERWARLOCK2 = "/fwlock"
SlashCmdList.FOREVERWARLOCK = command

events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        save(ForeverWarlockDB)
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        if class ~= "WARLOCK" then
            events:UnregisterAllEvents()
            return
        end
        if not ns.Spells.HasAPIs() or type(RegisterStateDriver) ~= "function" then
            printMessage("Required Forever APIs are missing; update your client and addon.")
            events:UnregisterAllEvents()
            return
        end
        initialized = true
        trackedNames = {}
        apply()
        printMessage("Loaded. /fwl test previews the visual reminders; /fwl help lists settings.")
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Display:HidePreview()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then
            apply()
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        ns.Display:RefreshTarget()
    elseif event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        queueRefresh()
    end
end)

for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
    "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}) do
    events:RegisterEvent(event)
end
