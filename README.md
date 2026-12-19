# Catalog Pixel



```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/minztung24-pixel/Catalog-Pixel/refs/heads/main/catalog-pixel-2.3.3.lua"))()
```

- Shop > Bot / Storage shares one Join/Remove bot with Trade. The bot appears in the native Gift recipient list with @username and avatar; Removing refreshes the list, cancels a pending gift, and removes only its extra 5% display bonus.
- Bigger Bag and More Pet Storage have Use controls. They enable the native local capacities of 350 Gear slots and 200 Pet slots, persist across reloads and never stack. Reset keeps genuinely owned passes. Buying either for yourself also applies it; gifting does not grant it to the sender.
- Applied Blue/Paid gems share the HUD and Shop data. Buying Paid Gems adds the native first-purchase bonus once per pack, then the normal amount, and saves both the balance and purchase record. Cancellation grants nothing. These remain local display balances.
- Purple Full/Mini panel, draggable header and CP logo, P to toggle. Catalog pages contain at most 16 cards to reduce active UI effects.
- Quantity shortcuts are 1, 10, 20, 50, 70 and 100 for Unit Bag copies and Pet/Gear/Item/Skin. Heroes has only 1 and 5. A shortcut fills and highlights the numeric field; Add/Spawn remains a separate action. Manual entry is retained, chosen values persist, and shortcut clicks do not reset selection scrolling.
- Dupe rows show native icons and local quantities. Click a row, then Clear selected to remove only that type (for example, all 106 local Abyssal Carapaces). The selected name and count are shown above the button. Clear ALL still clears the whole category; Undo restores the last clear. Genuine server inventory is preserved.
- Pet and Gear have independent storage display pins. ON clamps the chosen numerator to native capacity while additions continue. Header colors and FULL warnings follow the pinned count. OFF restores the actual count, including overflow. Headers are now registered even when initially empty, fixing pins that failed after opening Heroes before Gear. Pet index/egg captions are left alone. Observers only watch the relevant headers, with no per-frame UI scan.
- Gear has two team preset slots showing icons and names. Select another catalog gear and press Use selected in the target slot to configure it. When Equip team is ON, that slot changes for the current four heroes. When OFF, choosing a type does not spawn copies. The team preset supports X and S, always +10, with native S rolls. It defaults to Golden Dragon Cannon and Abyssal Carapace. Separate copies are used for each slot and hero; free matching copies are reused. Team changes restore outgoing heroes, and OFF restores prior slots. Combat statistics retain their genuine sources. Clearing or trading a managed preset item disables the switch so removed copies do not reappear.
- Item uses native Inventory definitions for resources, all three XP scroll sizes and shop vouchers as well as stack items. Unit stack entries stay under Units. Catalog icons do not have a sample ×1 badge. Current runtime definitions yield 45 non-unit item entries, including the newly exposed resources.
- Successful local trades now remove the exact outgoing gear, pets and item quantities, add incoming copies, clear affected display equipment and save the result. Validation happens before any change, and cancellation does not transfer items.
- Hero grade caps at +5. Extra Heroes copies cannot leave Apply +1 visible at the cap. Bag copies remain distinct from Heroes copies. Spawn supports levels 1–80.
- Pet Equip hides the original pet appearance and displays the selected local pet. Its renderer now serializes cold initialization and rapid skin changes, owns one separate display layer, and cleans up legacy duplicate pet sprites at the local pet's position. Replacing a skin destroys the previous cosmetic view; closing the catalog removes the entire owned layer and restores the native pet. Combat statistics continue using genuine equipment and pet sources. Unit skins are reapplied through the native form rebuild path, including respawns.
- Roblox Plus ON/OFF is a local preview. Plus displays the discounted price and original price with a strike-through; 199 becomes 180, saving 19. Savings is above Buy and expands into Subtotal, Roblox Plus and Total with a shared right-aligned currency column. Without Plus, the subscription offer is below Buy. Checkout keeps the title Buy item, aligns wallet glyph and amount, and uses explicit hover colors for X, Buy and Plus. The modal backdrop does not activate actions. Insufficient local balance cannot complete a purchase.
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

[2.3.0 validation](validation-2.3.0.json) records focused and regression checks. Native checkout was viewed live at the same resolution for comparison; its protected CoreGui descendants do not expose all layout properties, so this does not claim a pixel-exact CoreGui implementation. Hover callbacks are checked programmatically. All test changes to saved settings are restored afterward.

[2.3.1 validation](validation-2.3.1.json) covers the delayed empty-header case in both Gear and Pet, overflow colors and OFF behavior, exactly four equipped heroes, team changes, stat isolation, click-to-select Dupe cleanup of 106 copies, all cleanup categories, persistence and regression checks. Test settings are restored afterward.

[2.3.2 validation](validation-2.3.2.json) covers quantity shortcuts reaching the existing Add/Spawn actions, manual entry and persistence, both layouts, team X/S grade changes, manual team slots, rapid skin swaps with one visible pet, skin/pet conservation, cold initialization and closing during an in-flight render. Runtime test settings and the temporary slow-load source cache are restored afterward.

[2.3.3 validation](validation-2.3.3.json) covers capacity upgrades and pins, native Gift bot rows and checkout cancellation, synchronized gem balances and first-purchase bonus, reload persistence and the existing regression suites.
