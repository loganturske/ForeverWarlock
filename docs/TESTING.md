# In-game acceptance checklist

Automated tests exercise project logic and the documented native API contract with
test doubles. They cannot reproduce WoW's taint system, secret values, rendering,
server aura events, or game rules. **The checks below have not yet been run in game.**

Use a Warlock in the current Forever live client. Start with the default UI and
this addon only; record `/fwl status` with any issue. Enable Lua error display using
the game's supported interface tools or `/console scriptErrors 1` while testing.

- [ ] Addon is listed without an incompatible-interface warning; no login Lua errors.
- [ ] `/fwl test` shows three labeled sample states without needing a target.
- [ ] `/fwl unlock`, drag, `/fwl lock`, and `/reload` preserve position and scale.
- [ ] Default live panel stays hidden before combat and with no target, a friendly
  target, a dead enemy, or a non-Warlock character.
- [ ] Enter combat with a living enemy. Only learned, enabled spells appear.
- [ ] Apply Corruption. Its missing reminder becomes an active row with a timer.
- [ ] Let it expire or have it dispelled. The missing reminder reappears.
- [ ] Cast each learned rank, including a lower rank; all map to the same row.
- [ ] Another Warlock's Corruption does not satisfy your Corruption reminder.
- [ ] Change targets during combat; rows follow the new target immediately.
- [ ] For spells with client-supported carry-over windows, the gold indicator
  appears and pulses at the native window, then clears on refresh/expiration.
- [ ] A spell without carry-over does not get an invented early-refresh highlight.
- [ ] `/fwl bane doom` replaces Agony when Doom is learned. `/fwl bane off` hides both.
- [ ] Disable a spell row and verify other rows continue working.
- [ ] Learn a rank or change talents out of combat; rows update without `/reload`.
- [ ] Spellbook changes during combat are applied only after combat ends.
- [ ] Start combat with a preview open; it closes without blocked-action errors.
- [ ] Repeated combat, deaths, target changes, zoning and UI reloads cause no errors.
- [ ] `/fwl disable` hides the panel; `/fwl enable` restores it.
- [ ] A second character has independent settings.
- [ ] Re-enable other addons and check for conflicts.

If the native API cannot initialize, the panel must remain hidden. `/fwl status`
reports the first error; correct the compatibility problem and `/reload`. Do not
work around native restrictions by reading protected frame state or reconstructing
restricted combat information.
