# Catalog Pixel

Local catalog for Anime Pixel Legends. Version 2.0.0. The Shop tab is intentionally empty.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/refs/heads/main/load.lua"))()
```

Run after the game HUD loads. The client uses the current game's own Inventory, Heroes, Pets, Gear and Trade modules in an isolated local data context. Catalog actions do not grant server items, change real equipment, submit trades or provide a real friend bonus. Bot invitations and the Friends badge are local previews.

- Drag the header to move the panel. P toggles it while not typing. The draggable CP logo also toggles it. The controller stays above native modals.
- Units: separate quantities for Inventory copies and Heroes spawns. Native fighter inventory items are available for fighters which have such an item in the game. Extra Heroes copies are available for native grade upgrades.
- Pets: Divine-first order, native S/A/B/C/D rolls, 0–5 stars, shiny toggle, all four Wish Dragon shiny forms or random form, quantity spawn and random pet spawn. Native Equip replaces the visible pet locally.
- Gear: all native definitions, quantity spawn, Base/+10, X/S/A/B/C/D. Stats use native grade thresholds and random percentiles. Native Equip replaces a hero's displayed slot.
- Items: native icons and quantity addition into Inventory.
- Trade: named local bot, join notification, native incoming invite and Accept/Decline, native offer pickers for spawned gear/pets/items, Ready/Cancel.
- More: local HUD display controls with reset.

Requires `decompile`, `debug.getupvalues`, `loadstring` and `setfenv` in the attached test client. Decompiled game source is read at runtime and is not included in this repository. Game updates can require adapter changes.

Local changes persist in `CatalogPixel-v2-<UserId>.json`. Existing v1 settings are migrated without changing the v1 file. The loader caches an exact version and pins its client to an immutable Git commit. X cleans the current preview and restores the real pet and edited HUD labels.

[Validation](validation.json). Desktop input automation did not reliably deliver keyboard/drag events to this Roblox session; manual mouse/touch and P checks remain a validation limitation.
