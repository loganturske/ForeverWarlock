# ForeverWarlock

A small, free Warlock DoT reminder panel for **World of Warcraft: Forever**.
Version **0.1.0**, targeting Forever **1.60.1 / interface 16001**.

The panel shows your learned **Corruption**, **Bane of Agony**, **Siphon Life**,
and **Immolate** on your current living hostile target. Choose **Bane of Doom**
instead of Agony when appropriate for your playstyle. Settings belong to each character.

| Display | Meaning |
| --- | --- |
| Orange `MISSING / CHECK DOT` row | Your selected DoT is absent from the native aura display; consider applying it. |
| Green `ACTIVE` row with timer and icon sweep | Your DoT is applied; Blizzard updates its remaining duration. |
| Gold pulsing line and `REFRESH WINDOW` | The client reports a refresh carry-over window for that aura. |

These are **visual alerts**. There is no sound, automatic casting, target selection,
or rotation optimizer. A missing DoT is not always worth applying to a short-lived
or immune enemy. You decide whether to cast it.

## Install

1. Download the packaged `ForeverWarlock-0.1.0.zip`.
2. Exit WoW. Extract the ZIP into your Forever client's `Interface/AddOns` folder.
   A typical path is `World of Warcraft/_forever_/Interface/AddOns`.
3. Check that the result is exactly:
   `Interface/AddOns/ForeverWarlock/ForeverWarlock.toc`.
4. Start Forever and enable **ForeverWarlock** in the AddOns list. Log in on your Warlock.
5. Type `/fwl test` to see sample states, then `/fwl lock` to close the preview.

For a GitHub **source ZIP**, copy its inner `ForeverWarlock` directory into `AddOns`;
the repository's outer directory is not the installable addon.

By default the live panel appears only **in combat with a living hostile target**.
It stays hidden on other classes and omits spells you have not learned. The preview
contains labeled sample data; it works without a target and closes when combat starts.

## Configure

| Command | Action |
| --- | --- |
| `/fwl unlock` | Open the movable preview; drag it to position the live panel. |
| `/fwl lock` | Lock the position and close the preview. |
| `/fwl test` | Show sample missing, active, and refresh states. |
| `/fwl enable` / `/fwl disable` | Enable or disable the live panel. |
| `/fwl combat off` | Also show reminders before combat when targeting a living enemy. |
| `/fwl combat on` | Return to combat-only display. |
| `/fwl scale 1.2` | Set scale, from `0.7` to `1.8`. |
| `/fwl bane agony` / `doom` / `off` | Select one Bane or hide Bane reminders. |
| `/fwl track immolate off` | Hide Immolate; `on` restores it. Also accepts `corruption` or `siphon`. |
| `/fwl status` | Show client build, tracked learned spells, settings, and any startup error. |
| `/fwl reset` | Restore every default, including position. |

`/fwlock` is an alias for `/fwl`. Change settings outside combat. Learned spells
and ranks update automatically; changes received during combat are applied afterward.
The addon never asks you to apply Agony and Doom together.

## Refresh behavior and current limits

Forever uses the modern aura security model. This addon uses Blizzard's native
`CustomAuraContainerTemplate` and `CustomAuraButtonTemplate`; it never reads secret
combat data or infers it from native frame visibility, text, animations, or timers.

**A refresh highlight appears only if the client reports a carry-over window.**
There is no assumed 30% Pandemic rule and no fixed early-refresh threshold. Some
Forever DoTs should run to expiration; their timers will count down without a gold
highlight, and the missing reminder appears after the aura ends. The talent called
Pandemic is not used to infer refresh behavior.

The panel follows only your current target and your own harmful auras. It does not
predict enemy lifetime, immunity, range, mana, global cooldowns, cast completion,
or the best DPS rotation. A newly cast DoT may briefly remain missing until the
server reports its aura. If the client withholds an aura from native display, this
addon cannot independently verify its presence. Check the default target frame
when a reminder disagrees with what you see.

This initial version has **automated Lua and API-contract tests, but has not been
verified in a running Forever client**. Follow the [in-game acceptance checklist](docs/TESTING.md)
before relying on it in a raid. A client/API mismatch disables the panel and reports
the reason through `/fwl status`; update the addon and `/reload` after correcting it.
The exact source revision used for the API review is in [API compatibility](docs/API_COMPATIBILITY.md).

## Development

The addon has no third-party runtime dependencies, embedded libraries, downloaded
artwork, or bundled game files. Icons and fonts are referenced from the installed client.
Original addon code and tests were authored with OpenAI Codex assistance.

From the repository root, with Lua 5.1 and Luacheck installed:

```sh
lua5.1 tests/run.lua
luacheck ForeverWarlock
luac5.1 -p ForeverWarlock/Config.lua ForeverWarlock/Spells.lua ForeverWarlock/Display.lua ForeverWarlock/Core.lua
```

On Windows, the equivalent interpreter may be named `lua.exe` or `lua5.1.exe`.
Package using PowerShell 7 or Windows PowerShell:

```powershell
./tools/package.ps1
```

This creates an installable ZIP and SHA-256 sidecar in `dist/`, with a single
`ForeverWarlock/` top-level folder and the license and README included.
GitHub Actions runs syntax checks, lint, regression tests, and packaging on pushes
and pull requests. Runtime source is in `ForeverWarlock/`; test doubles are never packaged.

## Policy and license

Distributed free with unobfuscated source under the [MIT license](LICENSE).
There are no advertisements, donation prompts, telemetry, network requests, chat
broadcasts, external companion processes, automation, or security bypasses in the addon.
MIT covers the original project code; distribution and use within WoW must also
follow [Blizzard's UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534)
and the applicable game terms. This project is not approved by or affiliated with Blizzard.
World of Warcraft and related game assets belong to Blizzard Entertainment.
