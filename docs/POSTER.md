# The Poster look

November 27, 2026. After eleven rounds of mockups on the design canvas (https://claude.ai/artifact/1g6m7oMB2umz7sxQy7vBDu), the owner picked the "Poster" base for the whole game: the menu backdrop K1, the hotbar J1 with his three changes, the wide light B, the Rift's Void background with V2's outlines, and the flat creased dice. The picks are written out in `build/poster_impl/DECISIONS.md`; the mockups are in `build/poster_impl/targets/` and their HTML in `build/poster_impl/boards/`. This file records the look's rules, the kit pieces that carry them, and where each screen's own work lives. It replaces `docs/FACET.md` (the restyle the Poster base grew from).

## The rules

1. **Bold flat color.** A context has one color, shown as a field (`DeepUi.field`): one flat color with halftone dots, a leaning edge, often a paper sliver off it. The tones a field, a card head or a banner takes come from `DeepUi.family(tone)` for a named family, a gem's color or any color, never from literals.
   - The workshop's places: Descend gold, Delvers red, Vault violet, Market green, Bestiary blue.
   - The run's own chrome takes the mine's tint. A delver's block takes their Birthstone's tint. A foe is coral. A room takes its kind's color (`CHAMBER_colorS`). A stone or a die takes its own color on its own card.
2. **Opaque ink plates** with a hard shadow (no soft shadow, no glass, no thin outlines): `DeepUi.plate`, the shadow in the plate's tone's shade. A sheet over the game (Menu, Settings) is ink in a thick paper frame (`sheet_style`).
3. **Type.** Names, titles and big numbers are the display face (Jaro), leaning, over a hard offset shadow: paper over ink on a field, paper over the tone's shade on ink (`facet_name`). A title strip (`title_strip`) carries a subtitle under a giant name. Small labels are bold capitals with air (`small_label`), a leaning slash before them where they head a card. Sentences stay upright Barlow.
4. **One green main action a screen** (`go_button`, or `primary`, green by default): display capitals, a lighter left share, a hard green shadow; it lifts on hover and sinks when pressed. Everything else is quiet (`quiet_button`, `menu_button`, `price_button`). The way out is always the corner key (`way_out`), small and to one side.
5. **Choices are headed cards** (`headed_card`): a head band in the thing's color with a kicker and a name, an ink body, a foot strip saying what pressing it does. A moment gets a banner (`banner`) that slams in.
6. **Motion** is short and never moves a target from under the pointer: a face lifts (`LIFT`, `CARD_LIFT`) while the control stays put; banners and names slam in (`slam`); a field re-inks with a wipe (`wipe`); numbers pop (`pulse`, `spring`).
7. **Ease of use.** Nothing a player needs hides behind a hover; every pressable piece answers hover, press, keyboard focus (a 3 px paper ring) and disabled; on the phone a hold (`Tips.hold`) or a tap does what a hover or a right-click does on the desk.

Standing notes from the owner: delvers will get painted portraits (every delver frame suits a square picture; never build around the crest's shape); Resonance is the Aurora in the fight's bar (it replaced the strands on December 1, 2026; docs/UI_REDO.md); no screenshot of a 3D room in a panel, no mode switch beside a page title, no ornament that does nothing, no cards skewed at odd angles, no crowding; Play together is four seats near the top right; creature models stay low poly and angular.

## The kit (`view/ui_kit.gd`)

The full list, with signatures, states, phone forms and the mockup class each stands for, is `docs/POSTER_KIT.md`. In short:

- **Tokens:** the mockups' colors as constants (`GO*`, `GOLD*`, `CORAL*`, `DANGER`, `HP_FILL`, `HP_TRACK`, `HP_WELL`, `POISON_VIOLET`, `BLOCK_HI`, `RES_GREY`, `RES_LAV`, `SEAT_COLORS`, `BONE`, `TEAL*`, `VOID_*`, ...), `FAMILIES` and `family()`. `MUTED` and `DIM` moved to the mockups' brighter values.
- **Boxes:** `PosterBox` (a scripted StyleBox: flat face, lean or cut corners, hard shadow, sheen, dots, outline, ring, top bar, slash; the face moves for hover and press), `poster_box`, `plate_style` / `plate`, `sheet_style`, `focus_box`.
- **Names:** `field` (flat now; `sliver`, `family_tone`), `facet_name`, `title_strip`, `facet_strip`, `small_label`.
- **Buttons:** `go_button`, `primary` (green by default), `quiet_button`, `menu_button`, `price_button`, `priced`, `tab_button` (paper when open, a round count badge), `count_badge`, `way_out`, `search_box`; the theme's switch (gold on, slate off) and slider (gold taken, a leaning paper knob); `selected_style` (paper with ink words when asked plainly).
- **Cards and moments:** `headed_card` (HeadedCard: rest, hover, chosen, taken, passed, cannot), `banner` (Banner: diamond badge, aside box, line, `slam`).
- **Gauges and chips:** `health_bar` (HealthBar: lean or cut, block riding or at the end, poison hatched, low throb), `chip_tone`, `chip_style`, `chip_ink`, `draw_turns`, `status_chip`.
- **Motion:** `slam`, `wipe`, and the kept `pop_in`, `stagger`, `pulse`, `spring`, `juice`, `breathe`, `shake`.

Kept from Facet and still in use: `LEAN_*`, `lean`, `top_bar`, `slab`, `is_loud`, `tones`, `on_field`, `halftone`, `name_look`, `lean_material`.

## Where each screen's own work lives

(Gathered from every lane's notes. The long form is in the builder's own `build/poster_impl/lanes/<lane>/NOTES.md`, outside the repository; how a page sits in the shell is `docs/POSTER_SHELL.md`; what the owner decided, in his words, is `docs/POSTER_DECISIONS.md`.)

**The workshop's shell** (`view/home/home_screen.gd`): `areas`, `set_tone`/`tone`, `panel_name`, `panel_strip`, `panel_actions` and `ink_under_go` (the ink plate under a green action on a field), `place_status`, `_render`, `_draw_bar`, `_purse`; `view/home/shell_rail.gd` (Frame, PlaceRow, RailItem, the foot: Player and the gear); `view/home/cave_backdrop.gd` (the K1 cave, re-inked with the wipe); `view/home/party_dock.gd` (the four seats, the party popover). Its contract for pages: `build/poster_impl/lanes/shell/SHELL.md`.

- **Home (Descend)**: `view/home/descend_page.gd` (desk), `view/phone/descend_phone.gd`.
- **Delvers and the loadout**: `view/home/delvers_page.gd` (`_dossier`, `_info_card`, `_stats_card`, `_birth_card`, `SocketCard`, `_vault_picker`, the Birthstone reading and Unlock / Wear), `view/home/roster.gd`, `view/home/home_parts.gd` (`swap_tile`, `BirthSwap`); phone `view/phone/delvers_phone.gd`.
- **Vault**: `view/home/vault_page.gd` (regions `vault_lamp`, `vault_tools`, `vault_stones`; `VaultTile`, `_info`, `_stats`, `_actions`), `view/home/stone_browser.gd` (the Poster drop-down `_drop`/`_open_list`, `swatches`, `unfound_switch`, `sort_controls`, `rarity_dropdown`, `search_box` use); phone `view/phone/vault_phone.gd`.
- **Coming home and the unappraised tray**: `view/home/haul_table.gd` (`_build_desk`, the cards, and since December 8, 2026 the haul's summary on the panel, `_summary_desk` / `_summary_phone`, in place of the report page), `view/home/homecoming.gd`, `view/gems/spotlight.gd`, `view/gems/appraisal.gd` (one green choice), `view/gems/geode.gd`.
- **Market** (Geodes, the case, the bench and commissions, the Wheel, the Oven, the trade-up contract): `view/home/market_page.gd` (`go_price`, `_row_button`, `_commission_card` (the Wanted cards), `_rework_page`), `view/gems/rework.gd`; phone `view/phone/market_phone.gd`.
- **Bestiary**: `view/home/bestiary_page.gd` (the list banded like the map, `card_need`/`_lay`, BigName), phone `view/phone/bestiary_phone.gd`.
- **Player**: `view/home/profile_page.gd` (panel_name, who row, records tiles, showcase, mine chips, the runs pager), phone `view/phone/profile_phone.gd`.
- **The game's menu, Settings, Controls**: `view/menu/game_menu.gd` (the sheet, `menu_button` rows, armed rows).
- **The lift**: `view/home/lift.gd`.
- **The run's strip, banners, cards, spoils, run end**: `view/run/descent_screen.gd` (`_sync_strip`, `_lay_strip`, `_banner_plate`, `OfferCard`, `_show_spoils`, `_page_over*`, `OverBand`, `WayList`).
- **Tunnels, the chart, the merchant, the landing**: `view/run/mine_stage.gd` (`FacetTag`, `_sync_names`, `_place_mouth_tag`, `_lay_mouth_tags`), `view/run/shaft_map.gd`, `view/battle/mouth.gd`, `view/battle/stall.gd`, `view/battle/lift_hall.gd`; `descent_screen.gd` `_show_crossroads`, `_show_stall`, `_show_landing`.
- **The bag**: `view/run/bench_panel.gd`, `view/run/run_dock.gd` (drawer), `view/run/ask_sheet.gd`.
- **The fight's hotbar (J1)**: `view/battle/battle_screen.gd` (dock), `view/battle/dock_look.gd` (the mockups' tokens, socket cards); Birthstone acts in `view/battle/birth/`.
- **Foes**: `view/battle/creature_tag.gd` (a tag with its rolled die), `view/battle/creature_look.gd` (2D marks), `view/inspect/creature_ledger.gd`.
- **Inspector and the conquest sheet**: `view/inspect/inspector.gd`, `view/inspect/conquest_sheet.gd`. Since December 3, 2026 the conquest sheet is the run's planned route as a full screen (`Inspector._frame_route`; docs/RUN_SHAPE.md "The planned route"): the route map down the left (cleared plates gold with the boss in color, your pick in a gold frame, kept open teal, given up and passed by grey, the places past the choice in hand faded), the title on the right ("THE QUARRY" plain, CONQUERED cut by `DeepUi.cut_title`), the page of the mine picked, and two leaning Poster buttons, Return home in mint and Dig in gold (violet "Descend into the Rift" once the run is won). Home's Expedition card (S4) is "Every run" (`DescendPage.route_row`), the record of mines beaten (`_record_tile`) and the best run; the run strip (S5) carries the route marks.
- **Lighting B and the rooms**: `view/battle/looks.gd` (look "poster", "poster_void"), `view/battle/biomes.gd` (`POSTER`, `poster()`), `view/battle/chamber.gd`, `view/battle/lowpoly.gd`, `view/battle/room_look.gd`, `view/battle/tunnel.gd`; creature recolors in `view/creatures/crystal_creature.gd`; the Rift's Void and V2 outlines in `looks.gd` ("poster_void") fed by `mine_stage.gd`.
- **Dice (B+C with the crease)**: `view/dice/dice_style.gd`, `view/dice/dice_geometry.gd` (`rounded`), `view/dice/dice_view.gd`, `view/dice/dice_icons.gd`.

**Touch input** (`view/app.gd _input`, November 30, 2026): every control answers the mouse events the engine makes from a finger; the raw `InputEventScreenTouch` is kept from the controls after every node's own `_input` has seen it (it landed on half-built pages: a tap closing the phone's party sheet pressed "Descend as ..." and set out).

## Checks

`tests/test_fit.gd` and `tests/test_fit_phone.gd` hold every page to the screen; `test_screens`, `test_run_ui`, `test_enemy_ui`, `test_void_dock`, `test_menu_navigation`, `test_haul`, `test_birth_acts` and `test_render` cover the rest of the interface. `test_view` keeps its 49 older failures about delver faces. The kit's own gallery (every piece in every state, desk and phone, text scale 1.0 and 0.64) is `build/poster_impl/lanes/kit/gallery.gd`.
