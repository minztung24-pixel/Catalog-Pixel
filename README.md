# Catalog Pixel

Version 2.1.0 for Anime Pixel Legends. Shop remains empty.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/refs/heads/main/catalog-pixel-2.1.lua"))()
```

- Compact purple Full/Mini layouts. Switching retains the active tab, selection, input values and scroll position. P and the draggable CP logo toggle the panel.
- Add and Spawn only update the inventory. Open buttons open the matching native window.
- The game's own Bag, Pets, Heroes and Gear shortcuts use the same local display data. Server data updates are merged while retaining local copies and saved choices.
- Units have separate Bag/Heroes quantities, level 1–80, and native Skin ON/OFF where available. The original Cosmetics layout is reused.
- Pet catalog icons omit the sample grade. Spawned pets remain after Equip/reopen. Native rolls, stars, shiny forms and saved equipment are retained. The Skin tab adds all native pet skins; native My Skins supports Wear, Vanity and Take Off.
- Gear supports native grades, Base/+10 and quantity. Equip changes the displayed slot while combat statistics continue using genuine gear and pet sources.
- Bot join uses a sanitized archive of Roblox's own SocialContextToast when the live template is unavailable. The Friends display adds 5% to the genuine current percentage and restores it when removing the bot. The numeric level field is removed.
- Accepting a bot invitation makes the bot Ready after two seconds. Both Ready runs the native three-second countdown and native Trade Complete screen. Removing a bot clears pending invitations.

All inventory, cosmetic, HUD, friend-bonus and bot-trade changes are local display previews. The adapter does not grant server ownership, alter real combat statistics, submit a real trade, or provide a real friend bonus.

Local settings remain in `CatalogPixel-v2-<UserId>.json`; existing v1/v2 data is preserved. X restores routed methods, real pet appearance and edited HUD labels. The loader uses a versioned cache and immutable client revision.

Requires the attached client's `decompile`, `debug.getupvalues`, `loadstring` and `setfenv`. `hookfunction` routes callbacks captured before the script loaded. Native game source is inspected at runtime and is not redistributed. The saved toast archive contains GUI appearance properties with user names and avatar identifiers removed.

[Runtime validation](validation.json). Manual P/drag input remains a validation limitation of the desktop automation.
