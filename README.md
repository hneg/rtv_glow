# h- Stuff: GLOW

**G**eneric **L**oot **O**utlining **W**idget. Yes, another loot highlighter.

Highlights loose loot and containers that have something in them, and shows what's in a container before you open it.

## Features

- **Loose loot** is highlighted within a set distance, coloured by rarity.
- **Containers** with loot are highlighted, and looking at one shows its contents: `Wooden Crate [3 items, 2.4 kg, 12% full]` or `[Empty]`. Use the highlight, the text, or both.
- **Accurate contents.** The game sometimes rolls items that are too big for a container and deletes them when you open it. GLOW leaves those out, so a trash pile holding only a mattress that can't fit shows as Empty instead of 100% full.
- **Doubled garbage piles fixed.** The game places some piles twice in the same spot, each with its own loot, and only one can be opened. The extra one is removed and its loot is kept if the other is empty. Can be switched off.
- **Five styles:** outline, pulsing outline, rainbow outline, glow and glint.
- **Only what you can take.** Living NPCs' weapons, traders' display goods and vehicles are never highlighted. Nothing is visible through walls.
- **Delay after a kill.** A dead NPC's body, gun and backpack are highlighted after 10 seconds (adjustable).
- **Off in shelters** by default, recognised by map type, so new shelters work without an update.

## Settings (Mod Configuration Menu)

- **General:** on/off, toggle key (F7), only with flashlight or NVG, highlight in shelters, delay after a kill
- **Look:** style, brightness, outline thickness, loose loot distance, container distance
- **Colours:** by rarity or a single colour, plus a colour for containers
- **Containers:** highlight and/or text, hide contents until opened ("Unchecked"), include corpses, item count, weight, how full, text in shelters, fix doubled containers

## Requirements

- Metro Mod Loader 3.5.0 or later
- Mod Configuration Menu (optional; without it the defaults are used)

## Compatibility

- Does the same job as Loose Loot Highlighter, LootLight and ShowEmptiness. Disable those.
- Uses only Metro post hooks: `Pickup._ready`, `LootContainer._ready / Storage / UpdateTooltip`. No game scripts are replaced.
- Nothing is saved, so it can be added or removed at any time.

## Credits

Written from scratch, inspired by Loose Loot Highlighter (exacocgi), LootLight (r1pchen) and ShowEmptiness (DrShikura).

## Install

Drop `hneg_glow.vmz` into `<Steam>\steamapps\common\Road to Vostok\mods\`.
