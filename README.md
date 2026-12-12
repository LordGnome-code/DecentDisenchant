# DecentDisenchant

DecentDisenchant adds a tab to the Auction House for finding uncommon (green) armor and weapons whose expected disenchant value is higher than their buyout price.

## Features

- Search Auction House listings from the Disenchant tab.
- Search armor and weapons separately, then keep only green Auction House listings.
- Sort results by expected disenchant profit, highest first.
- Filter results by the Dream Dust / Nether Essence tier or the Illusion Dust / Eternal Essence tier.
- Show each auction's per-item buyout, estimated disenchant value, and expected profit.
- Use cached Auction House material prices to estimate disenchant values.

## Use

1. Open the Auction House and select **Disenchant**.
2. Enter an optional item name and click **Search**. Leave it empty to search all listings.
3. Choose a disenchant tier filter, or leave **All tiers** selected.
4. Wait for the armor and weapon searches to finish. Use **Previous** and **Next** to move through matching auctions. Listings are sorted by expected profit.
5. Select a result to open its Auction House listing; hover an item name to inspect it.

## Value estimates

The estimate uses average uncommon-item disenchant yields and Auctionator's saved Auction House scan or sale-history prices. Results are ranked by estimated disenchant value minus the per-item buyout. If the price for any possible disenchant material is unavailable, the estimate is marked unknown.

The two tier filters group items by the materials in their expected disenchant yields. Dream Dust / Nether Essence includes items whose yields include Dream Dust, Nether Essence, or related shard outcomes. Illusion Dust / Eternal Essence includes items whose yields include Illusion Dust, Eternal Essence, or related shard outcomes.

## Install

Copy the entire `DecentDisenchant` project folder into the game's `Interface\AddOns` folder. The installed layout should be `Interface\AddOns\DecentDisenchant\DecentDisenchant.toc` and `Interface\AddOns\DecentDisenchant\DecentDisenchant.lua`. Do not copy only the Lua file or put the `.toc` one folder deeper. Restart the client and enable **Load out of date AddOns** if it is still marked incompatible.
