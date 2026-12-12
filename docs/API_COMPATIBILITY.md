# API compatibility record

Reviewed on **2026-12-12** for WoW: Forever's live **1.60.1** branch, interface **16001**.
No Retail-to-Classic interface-number heuristic is used. Forever shares the modern
Mainline architecture; the Classic `UnitAura`, `GetSpellInfo`, specialization APIs,
and combat-log parser are not used.

The API review uses the extracted Blizzard UI source mirrored by Gethe at commit
[`733304ddcbc8d5253be566457fd2e95f59985d76`](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76)
on the `forever` branch. This is a compatibility reference, not a live-client test.
No Blizzard implementation files are copied into this repository or its package.

| Contract used | Reference file under `Interface/AddOns/` |
| --- | --- |
| `CreateFrame("AuraContainer", ..., "CustomAuraContainerTemplate")` | `Blizzard_AuraContainer/Blizzard_CustomAuraContainer.xml` |
| `SetUnit`, `SetEnabled`, `UpdateAllAuras` | `Blizzard_AuraContainer/Blizzard_AuraContainer.lua` |
| `SetEditModePreviewEnabled` | `Blizzard_AuraContainer/Blizzard_ManagedAuraContainer.lua` |
| `AddAuraSlot(key, filterString, options)` | `Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua` |
| `candidateFilters.includeSpellIDs` is an ID-to-boolean map | Same file; `ValidateCandidateFilters` |
| `initializeFrame(button)` runs before native access restrictions | `Blizzard_AuraContainer/Blizzard_AuraContainerFrameProviders.lua` |
| `SetIcon`, `SetSpellName`, `SetDurationText`, `SetDurationCooldown` | `Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua` |
| `AddPandemicRegion`, `AddPandemicActiveAnimation` | Same file; transitions and timing remain in Blizzard code |
| Learned spells, localized names, replacements and ranks | `Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua` |

Fixed slots are allocated outside combat. A static missing-state row sits behind
each native button. Blizzard hides or shows the opaque native button as it assigns
auras, so the missing row is revealed without addon code querying protected state.
Native buttons are not retained, read, hooked, or queried after initialization.
The native container owns matching, ownership filtering, timers, refresh indicators,
and aura lifecycle handling. The addon only supplies presentation and static filters.

Only the native display receives aura updates. The addon listens for target changes
to request `UpdateAllAuras()`, spellbook changes to rebuild learned spell choices,
and combat transitions to close its sample preview and apply deferred layout updates.
The addon has no polling loop or combat-log subscriptions.

Visibility is controlled by a secure state driver using supported macro conditions
(`combat`, `harm`, `nodead`). Configuration, position changes and spellbook scans are
blocked or deferred during combat. The preview is a separate unprotected frame with
sample values and no access to native state.

The native refresh API uses the client's carry-over duration. A zero or absent
carry-over value produces no refresh window. This avoids silently applying Retail
refresh rules to Forever spells. The spell family IDs match Forever's documented
rank IDs; learned replacement IDs and localized spellbook names extend each family.

References:

- [Forever API notes, including Blizzard's statement about secrets](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes/notes)
- [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534)
- [Extracted Forever aura-container API](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuraContainer)
- [Forever Bane of Agony ranks](https://www.foreverdb.app/en/forever/spells/980/bane-of-agony)
- [Forever Siphon Life ranks](https://questing.wiki/wow-forever/spells/18879/)
- [Forever Immolate ranks](https://www.foreverdb.app/en/forever/spells/707/immolate)
