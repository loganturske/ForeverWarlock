# Contributing

Keep changes small, Lua 5.1 compatible, and limited to supported WoW UI APIs.
Run the README's syntax, lint, and test commands before opening a pull request.
Use `docs/TESTING.md` for native UI changes and report the exact game build tested.

Never infer secret combat information from hidden frames, animation callbacks,
timers, text, alpha, return values, or protected API errors. Do not add automatic
gameplay actions, combat-log workarounds, advertisements, telemetry, or paywalls.
Do not assume a fixed refresh percentage for Forever spells. Keep all code readable
and freely accessible, and include license attribution for any contributed dependency.

The fixed-slot layout deliberately avoids hooks on native aura buttons. New native
bindings must be configured at allocation time and left under Blizzard's control.
Regression tests must describe behavior and failure cases; test doubles do not
establish in-game compatibility.
