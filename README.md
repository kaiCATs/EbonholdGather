# Ebonhold Gather

An English-language gathering helper for the Wrath of the Lich King 3.3.5 client.

## What it does

- Records herb, ore, and skinning material locations after the character successfully loots them from a gathering cast.
- Keeps a separate learned-node list for each realm. It does not preload GatherMate_Data or Wowhead node locations.
- Displays learned locations on the world map and minimap, with a tooltip showing the resource and approximate coordinates.
- Builds a simple nearest-node route for the currently selected map.
- Includes Herbalism, Mining, and Skinning leveling suggestions from 1 to 450.
- Uses herb and ore artwork from GatherMate 1.25 and the game's own item icons for skinning materials.

## Use

Type `/ehg` to open or close the window. Choose **Collected Nodes**, **Herbalism**, **Mining**, or **Skinning**. Skinning materials are recorded after a successful skinning cast and loot message; when one cast yields more than one known material, each material is saved at that corpse location. On the **Collected Nodes** tab, resources are grouped by type, with the number of saved locations and zones shown on each row. Click a resource to see its saved locations, zones, coordinates, and successful gather counts. Click a location to open that zone on the map; map pins are filtered to the selected resource. Use **Back** to return to the grouped list. Open a zone map and press **Build Route** to number its learned locations.

The node list begins empty. Its data is learned through actual gathers on the realm and saved by World of Warcraft in `WTF/Account/<account>/SavedVariables/EbonholdGather.lua`.

The leveling suggestions use Wowhead's Classic 1-300 profession routes and Wrath 350-450 zone guides as a baseline; the actual node map in this addon is learned locally on Ebonhold.

- [Herbalism 1-300](https://www.wowhead.com/classic/guide/herbalism-leveling-1-300-wow-classic)
- [Mining 1-300](https://www.wowhead.com/classic/guide/mining-leveling-1-300-wow-classic)
- [Herbalism in Wrath](https://www.wowhead.com/wotlk/guide/professions/herbalism/overview-leveling-routes)
- [Mining in Wrath](https://www.wowhead.com/wotlk/guide/professions/mining/overview-leveling-routes)
- [Skinning in Wrath](https://www.wowhead.com/wotlk/guide/professions/skinning/overview-leveling-routes)

## Profession skill highlighting

The Herbalism, Mining and Skinning guides highlight the stages matching your character's learned profession rank. Opening a profession tab scrolls to the matching stage; the highlight updates as your skill changes. Professions you have not learned are not highlighted. The main window size is unchanged.

## Sharing locations

In **Collected Nodes**, choose **Actions > Export Locations**. Copy all the text with Ctrl+A and Ctrl+C and send it to another EbonholdGather user (for example, in a text file through Discord). Exports include all saved locations on the current realm, regardless of the current filters. Large exports may exceed a chat message limit.

The recipient chooses **Actions > Import Locations**, pastes the complete text and presses **Import**. Imports from multiple players are merged; nearby locations of the same resource are deduplicated using the same distance rule as personal gathers. Existing locations and personal gather counts are preserved. New imported locations start with zero personal gathers and can be used on the maps and in routes immediately.

The exchange format is versioned and checksummed. Damaged data, unknown resources and exports from a different realm are rejected before any locations are added. It does not verify whether a supplied location is accurate in the game. Imports are saved in the normal realm database after logout or a UI reload; no addon files need editing.

## Artwork and license

The herb and mining textures in `Artwork` are copied from GatherMate 1.25 by kagaro, Xinhuan, Ammo, and Nevcairiel. The original license is included as `GatherMate-LICENSE.txt`. This addon and its bundled artwork are distributed under the GNU General Public License, version 2 or later.

