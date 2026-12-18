# Catalog Pixel

Version 2.2.2 for Anime Pixel Legends.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/refs/heads/main/catalog-pixel-2.2.2.lua"))()
```

- Purple Full/Mini panel, draggable header and CP logo, P to toggle. Catalog pages contain at most 16 cards to reduce active UI effects.
- Dupe lists local copies by Units, Pet, Gear, Item and Skin, with per-kind quantities and totals. Clear ALL applies only to the selected group. Undo last clear restores the previous local changes. Genuine server inventory is preserved.
- Successful local trades now remove the exact outgoing gear, pets and item quantities, add incoming copies, clear affected display equipment and save the result. Validation happens before any change, and cancellation does not transfer items.
- Hero grade caps at +5. Extra Heroes copies cannot leave Apply +1 visible at the cap. Bag copies remain distinct from Heroes copies. Spawn supports levels 1–80.
- Pet Equip hides the original pet appearance and displays the selected local pet. Combat statistics continue using genuine equipment and pet sources. Unit skins are reapplied through the native form rebuild path, including respawns.
- Roblox Plus ON/OFF is a local preview. Plus displays the discounted price and original price with a strike-through; 199 becomes 180, saving 19. Its savings row expands into Subtotal, Roblox Plus and Total with a shared right-aligned currency column. Checkout keeps the title Buy item. Insufficient local balance cannot complete a purchase.
- Gift selection keeps Checking visible before Confirm. Paid Gift shows the completion dialog, then native GIFT SENT only after Done or closing the completion dialog. Closing Gift during Checking cancels the pending selection.
- Shop cards show native product icons. Robux display has Apply and Reset controls; Apply persists the entered amount for Buy/Gift, and Reset sets the local balance to zero. Join notices always show @username, never DisplayName.
- Shop and Gift reuse the game's native ShopUI and GiftUI at runtime. All 24 current products have a Gift selector. Buy and Send Gift open a local checkout with the Roblox Plus row and the completion view reused from Catalog Blox Fruits. No real payment or gift is submitted.
- Open buttons and the original game shortcuts share local inventory data. Add and Spawn do not open windows. Pet skins support Wear, Vanity and Take Off through native UI.
- Real data updates are coalesced. Hidden native windows are not rebuilt. Batched additions write one settings file, and owned input/menu listeners are disconnected on close. Decompilation and selected-product metadata are cached for the current session. These changes reduce unnecessary work; FPS depends on the game and device.
- Bot join uses a sanitized archive of Roblox's SocialContextToast. The Friends display adds 5% to the genuine current percentage. Accept makes the bot Ready after two seconds; both Ready completes the native countdown.

All inventory, cosmetic, friend-bonus, purchase and trade changes are local previews. They do not grant server ownership, send a real gift/trade, change Robux or alter real combat statistics.

Existing `CatalogPixel-v2-<UserId>.json` settings are retained. X restores routed methods and original visuals. The loader uses a versioned cache and an immutable client revision. Native game source is inspected at runtime and is not redistributed.

[Runtime validation](validation.json). The run covers trade quantities, cap behavior, clear/undo, pet/stat isolation, skin rebuilds, all Gift selectors, local checkout, batched writes and listener cleanup. P/drag validation through desktop automation remains limited.

[2.2.1 focused validation](validation-2.2.1.json) covers all 24 product icons, balance controls, Buy/Gift deduction, reload persistence and @username join notices.

[2.2.2 focused validation](validation-2.2.2.json) covers checkout sizing and typography, Plus pricing/expansion and amount alignment, Gift stage order, cancellation and insufficient balance. The checkout is reconstructed locally from the supplied reference and the live Roblox prompt; it is not a real CoreGui purchase or subscription.
