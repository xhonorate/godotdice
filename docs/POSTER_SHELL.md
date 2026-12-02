# The workshop's shell: what a page gets from it (lane `shell`, November 27, 2026)

For the lanes that build Delvers, Vault, Market, Bestiary, Player (the profile page) and Settings inside the new shell. **The calls in part 1 are fixed from now on: names, arguments, what they hand back.** Their code is in `view/home/home_screen.gd` (the shell) and is filled in over the next hour; until a call is in, a page that uses it will not parse, so check `grep -n "func areas" view/home/home_screen.gd` before your first engine run. Part 3 is the picture of the shell, for reference.

`home` below is the workshop (`HomeScreen`, the `home` your page's `build(home, content)` is handed). Pages stay where they are: `view/home/<place>_page.gd` with `static func build(home: Control, content: VBoxContainer)`, the phone's in `view/phone/<place>_phone.gd`, called from the top of the desk page's `build` as today.

## 1. The calls

### Two areas

```gdscript
func areas(tone: Variant = null, opts: Dictionary = {}) -> Dictionary
```

Call it once, first thing in `build` (desk and phone alike). It hands back:

| key | what |
| --- | --- |
| `panel` | a `Control` over the color panel: the thing on show stands here, on its field. The shell draws the field, its K1 backdrop and its paper edge under it in `tone`. |
| `work` | a `Control` over the working area, on ink: lists, tabs, grids, the work. |
| `panel_box` | `Rect2`, in `panel`'s own coordinates: the box to keep the panel's content inside. |
| `work_box` | `Rect2`, in `work`'s own coordinates: the box to keep the work inside (clear of the gold and seats, and of the phone's safe edges). |

Both areas are plain `Control`s with `mouse_filter = IGNORE` and no clipping: lay your own containers in them (`set_anchors_and_offsets_preset(PRESET_FULL_RECT)` plus margins, or a container placed at `panel_box` / `work_box`), or place things by hand. Do not resize or move the areas themselves. `content` (the old full-page box) stays empty and out of the way once you have called `areas()`; do not add to it.

**Desk (1600 x 900 canvas, numbers in canvas pixels):**

- `panel`: x 120 to 812, y 0 to 900 (692 x 900). Its right edge leans from 812 at the top to 796 at the foot, with a 7 px paper edge. `panel_box` = `Rect2(26, 100, 644, 768)` (canvas x 146 to 790, y 100 to 868). The rail's logo head covers the panel's top-left corner (canvas x 120 to 300, y 0 to 92): nothing goes above y 100 there.
- `work`: x 828 to 1576, y 0 to 900 (748 x 900). The gold and the four seats sit in its top right, work x 398 to 748, y 0 to 80: **keep out of it.** The top row left of them, work x 0 to 380, y 22 to 70, is yours (the Vault's Find, the Market's restock). `work_box` = `Rect2(0, 86, 748, 794)`: the work below that row, to 20 px above the foot. Use the top row as well when you need it; only the gold-and-seats corner is barred.
- `opts.panel_width` (desk only): a panel narrower or wider than 692 (its right edge at 120 + width). The work area then starts 16 px right of it and still ends at 1576.

**Phone (points, `DeepUi.pt`; the canvas is two pixels a point):**

- The rail of places is down the left edge (`DeepUi.safe_left` + 72 pt). `panel` stands right of it, full height, `opts.panel_pt` points wide (default 280 pt); `work` is the rest, to the right safe edge.
- `panel_box` = the panel inset 10 pt each side and `DeepUi.safe_bottom` at the foot; `work_box` = the work area inset 8 pt at the top and left, `DeepUi.safe_right` already outside it, `safe_bottom` at the foot. No gold or seats on a phone page: the rail carries the purse and the party.
- The phone keeps each page's approved structure. If your phone page's structure is one long list or one card, `opts.panel_pt = 0` gives no panel: `work` is the whole page right of the rail, on ink, and the field stays only on the rail's lit place.

### The tone

- `tone` in `areas()`: a kit family name (`"red"`, `"violet"`, `"gold"`, `"blue"`, `"green"`, `"slate"`), a gem color key (`"VIOLET"`, `"OPAL"`), or any `Color` (a delver's tint). `null` means the place's own color: Descend gold, Delvers red, Vault violet, Market green, Bestiary blue, Player gold (`HomeParts.page_tone`).
- The tone of the thing on show is the tone of the panel: the stone picked in the Vault, the delver looked at. Pass it to `areas()` on every build. **When a page is drawn again with a tone (or look) other than the one it was last drawn in, the shell re-inks the cave behind the page by itself: a band of the new color crosses it left to right in about half a second and carries the old cave off. Only the background moves; the page's words and cards stay put (owner, December 2, 2026; the wipe used to sweep the whole panel).** Nothing else to call.
- `func set_tone(tone: Variant, look: String = "") -> void`: changes the panel's tone (re-inking the cave as above) without drawing the page again (a part redrawn with `home.redraw([...])` that changes what is on show).
- `opts.look` in `areas()` (and `look` in `set_tone`): a special field, `CaveBackdrop.LOOKS` (owner, December 2, 2026, the Vault's stone on show, `VaultPage.pick_look`): `"diamond"` a white stone's cool glass (light along the sheets' edges, prismatic fire in the lit facets, twinkles), `"opal"` play of color (each sheet its own pastel, a drifting sheen), `"transcendent"` a night field in the stone's color with gold-edged sheets, an aurora, stars and rising motes (an opal Transcendent's lit in every color).
- `func tone() -> Color`: the field color now on show, for your own words and marks (`DeepUi.family(home.tone())` gives the whole set).
- The rail's lit place keeps its place color whatever the panel shows.

### The page's rhythm (so the six pages line up)

The Vault mockup's rhythm, in `panel` coordinates on the desk: the big name at (26, 100), up to 178 px; the title strip at (48, 262); the content row y 332 to 632; an ink card y 650 to 756; the actions y 776 to 860 (the main action 84 px tall). Three calls place the fixed parts for you, desk and phone:

```gdscript
func panel_name(panel: Control, text: String, size: int = 178) -> Label
## THE big name of the thing on show: paper, leaning, a hard ink shadow (DeepUi.facet_name). Desk: at (26, 100),
## shrunk to fit 644 px down to 120 px, past that cut with an ellipsis and the whole name as its tooltip.
## Phone: at the panel box's top, read at the kit's phone size. It slams in when the page is opened.
func panel_strip(panel: Control, text: String) -> Control
## The ink title strip under it ("the Knight", "Fair Flawless 3-carat"): desk at (48, 262); phone under the name.
func panel_actions(panel: Control) -> HBoxContainer
## The row for the main action and its neighbours: desk at (26, 776), 644 x 84; phone at the panel box's foot,
## 44 pt tall. Put the green main action (DeepUi.go_button) first, then quiet buttons. One green action a screen.
```

Constants on the workshop for the rest, desk, in `panel` coordinates: `PANEL_BODY = Rect2(26, 332, 644, 300)`, `PANEL_CARD = Rect2(26, 650, 644, 106)`. On the phone lay the middle out yourself between the strip and the actions.

A page with no thing on show (Bestiary before a pick, an empty vault) still calls `areas()` and says so on the panel (the kit's words, its own color); it does not leave the field bare.

### The menu: status line and badge

Each place's row on Home's menu (and the rail's status spot under the places) carries a short line read from the profile ("Ardor · 1 of 6", "10 of 105 gems · 3 to appraise") and a count badge. The shell has a default for every place (`home.place_status(key)`). A page lane that wants its own adds to its **desk page script**:

```gdscript
static func place_status(home: Control) -> Dictionary
## {"line": String, "badge": int}: line short ("A · B · C", at most about 34 characters; the rail breaks it at " · "
## into lines); badge > 0 a count, 0 nothing, -1 a dot (something new, no count).
```

The shell calls it whenever it draws the menu or the rail, on any page, so it must be cheap and must only read `home.profile` and `home.lobby`. After a change that draws no page (a stone looked at, a page seen), call `home.touch()` as today: the badges are drawn again.

### What a page never draws

The gold, the seats or anything of the party's, the rail or the menu, the logo, Player, the gear, the version, a page title naming the place (the lit rail item says where you are), a background of its own over the whole page, a mode switch beside a title. Nothing in the work area's top-right corner (work x 398 to 748, y 0 to 80 on the desk).

### Keys, ways out, motion

- Keys 1 to 5 open the places, Escape steps back (`home._step_back`, as today: add your sub-page's step there if your lane owns one, in its own branch), Q and E change the delver on Descend and Delvers. The rail and the menu answer focus and the pad.
- A sub-page's way back is the kit's corner key (`DeepUi.way_out`), as today; Escape does the same.
- Animate in with `home.enter(node, delay)` (only on a fresh open, never on a redraw). `panel_name` slams by itself. The shell's own entrance (the menu narrowing to the rail) takes 0.5 s; start your entrances at delay 0.15 or later so they do not race it.

## 2. Pages that have not moved in yet

A page that does not call `areas()` is drawn as before into `content`, which on the desk now stands right of the rail (canvas x 140 to 1580) and under the gold and seats (y 86 to 880), on ink with no panel; on the phone it is the page right of the rail, as today. It works and fits; it only looks unfinished.

## 3. The shell, for reference (desk)

- **Home (Descend)**: the wide menu column, ink, x 0 to 482 leaning to 458 at the foot, a 9 px paper edge. The cut logo at (28, 22), 118 px. The five places as rows from y 186, 100 apart, 428 x 92: Descend lit as a gold slab; the others their name in display capitals, their color's key bar and mark, the status line, the badge. Player and the gear at y 796, the version beside them. The field (gold) and its backdrop fill x 460 to 1600.
- **Every other place**: the column narrows to the rail (0.5 s): ink x 0 to 120, the logo head x 0 to 300, y 0 to 92 (logo 62 px). Five items 120 x 90 from y 112, 98 apart: the mark in the place's color over its small capital name; the current one a slab of its color with ink on it. The status spot y 620 to 730 shows the current place's status line and, while the pointer or focus is on another place, that place's. Player (lit paper while the profile is open) and the gear at y 760; the version under the gear.
- **Gold and seats**, top right of every place (canvas x 1226 to 1576, y 22 to 70): the gold on an ink slab; four 48 px seats: yours (your delver, a bar of your Birthstone's color under it), then a member's face with their standing mark, or a plus. A press on any seat opens the party (who is in it, ready or not, showcases, host, join, invite, LAN, leave).
- **The backdrop**: the K1 cut-paper cave in the panel's tone, five depths sliding with the cursor, one slow glint, resting still on the phone and under a pad.
- **Settings**: the gear opens the game's menu sheet over the page (the menu lane's).
- **Coming home** (stones on the tray): the rail's places wait (dimmed, not pressable); the status spot says where the run came back from; the haul's table takes the work area whole.

## 4. The workshop review (December 2, 2026)

The owner's marks on the workshop review (artifact db `menu1`), built desk and phone:

- **Start-up (L1, L2, L4, L5).** `view/main.gd` plays the studio's three-second mark (`view/art/studio.ogv`, Ogg Theora made from the owner's xhoGames_sfx.mp4, December 2, 2026; any key, click or tap skips it, `--no-intro` or DEEPCUT_NO_INTRO=1 leaves it out; the boot splash shows only the ink color now) and under it the game's own title (`view/art/title.png`), which stands at least 0.8 s once the mark fades; meanwhile it loads `view/app.gd` on a worker thread under a running gold line; the workshop wipes in behind it. The workshop no longer pulls in the fight or the mine: `SocketRing` is its own file (`view/battle/socket_ring.gd`, `BattleScreen.SocketRing` still names it), the creatures' models load on first use (`CREATURE_STAGE`), and the app makes the run's screen after the workshop is up (`app._ensure_descent`, `_await_descent`, a worker-thread load in `_prewarm`; with no window it is made at once, and `app.descent` makes it for any outside caller). 87 scripts before the first page instead of 147. The warm-up's photographs go one a frame; the phone's page scripts and the creatures' stage load on the worker too. Measured on the release build: the title at about 1 s, the workshop at 5.1 to 5.3 s (6.2 to 6.8 s on a first launch), from 7.2 to 7.4 s.
- **L3.** The shader baker is on in the Windows and iOS export presets (the pck grows about 9 MB).
- **B1.** The Trade-up's slot hint wraps inside its slot; the five slots fit the panel.
- **B2.** `DockLook.LeanBox`, `Lozenge` and `DeepUi.Field` hold their lean to their width and draw nothing at no size (a crossed polygon was logged on every start).
- **U8 (the owner's note).** A leaning label (`DeepUi.lean_material`) that clips its text keeps room on its left for its lean (`DeepUi.lean_room`, applied to every such label the tree takes in by `lean_watch`): the profile's numbers and the big page names lost their feet.
- **U1.** Steam only, no party menu: the top right is your face, a face for each friend (their showcase; the host's right-click sends one home), **Invite** (it opens a friends-only Steam lobby on its first press and the overlay's invite list as soon as Steam says it is open: `app._invite`, `_invite_on_open`) and, in a party, the way out (a host with friends presses twice). The phone's rail key is Invite or Leave. A build without Steam (iOS) shows no party key. The LAN code stays in `net/` with no way into it from the workshop; the menu reopens a run's party on Steam only.
- **U2.** One language for marks: a count on gold is something waiting to be done (to appraise, to collect), a small paper dot something new (`ShellRail.Badges.mark`, `HomeParts.Pip`, the kit's `Badge`).
- **U4.** The lit Descend row in the menu has no arrow.
- **U5.** The Daily dig's par lines are drawn as one bar with today's best on it (`DescendPage.MedalBar`).
- **U6.** The Wheel and the Oven open on a stone (`MarketPage._open_on_a_stone`: the one sent there, else the best kept stone that can go in).
- Rejected: U3 (Market opening on commissions), U7 (stone detail while fitting sockets), U9 (first-launch pointers). Checks: `tests/test_workshop.gd`.

## 5. The workshop, second round (December 2, 2026)

The owner's six requests after the review above, built the same day on both layouts.

- **The loadout's sockets in one row** (desk), as the fight's rail lays them, the Birthstone last and a little apart (`DelversPage.CARD_WIDEST`, `CARD_TALL`, `CARD_GAP`, `BIRTH_GAP`; a card is as wide as the row lets it be). The loadout's panel is wider than the dossier's (`LOADOUT_PANEL` 866 px, the vault grid beside it down to six columns) and the cards stand 3 px apart, so Florin's eight cards are 98 px; a long trigger steps down to fit its card (`_fit_fires`). A long name steps down, then takes a second line; a socket for sale shows its price alone. The phone already laid them in one row.
- **The socket picker is a grid of fixed columns** (desk): it was a flowing row that took a column more or fewer as the foot's words changed with the picked socket, and the page then ended in a gap. The tile is measured in the tree (`DelversPage._grid_shape`), and the foot's words are cut to the room left, never widening the page.
- **The version stands on its own line under the gear** (`ShellRail._foot`).
- **Open seats invite**: the party chip shows your face, then a seat with a plus for each place left; a press opens a Steam lobby if there is none and the overlay's invite list (`PartyDock._open_seat`). The Invite key is gone. The phone rail's party key is a plus named Party.
- **The Birthstone is changed from Descend**: the Birthstone at the end of the sockets strip hangs the delver's three under it, as the loadout's does (`home.socket_strip(..., swap = true)`, both layouts).
- **Press and hold** (`view/ui/hold_press.gd`): a delver's tile in the line-up, held 0.7 s, makes them the one going down; a Birthstone they own and do not wear, held, is put on. The control fills with a leaning green band from the left while the press lasts, and drains if let go early. A quick press is still a look. On a phone the hold takes the press from the card a long press would bring up (`Tips.cancel_press`).

Checks: `tests/test_workshop.gd` (round two part), `tests/test_screens.gd`. Pictures: `build/ws2/shots.gd` (desk, and phone with `DEEPCUT_FORM=phone PHONE_SIZE=1440x664`), which also tries a real held press.

Then, the same day:

- **Menu, not a gear**: the rail's way into the game menu is three leaning bars and the word Menu (glyph `menu` in `gem_icons.gd`, an interface mark, no skill's), as wide as Player on both rails.
- **No version on the rail**: only the game menu says it. On the wide column Player and Menu share the foot half and half (`ShellRail.WIDE_KEY`).
- **The expedition card holds still** when a Hazard tier is turned on or off: its head rows are as tall as the Hazard pill (`DescendPage.HEAD_TALL`), and the card fits its box at every tier, so the run's line is no longer dropped only when a tier is on. (A warning that a tier blocks someone still makes room for itself.)
- **Insurance and the seed stand over the way down**, on one row (insurance left, seed right), and the green Descend is the card's last line. A guest's row says the host picks the seed.
- **The panel slides between widths** (`home_screen._slide_panel`): going between a page and one with a wider or narrower panel (the Delvers dossier and its sockets), the panel's paper edge and the working area move on the menu's own curve and time (`ShellRail.NARROW`), the panel clipped to the edge as it goes. `areas(..., {"field_width": w})` lays the cave as wide as the wider view, so it holds still between them.
