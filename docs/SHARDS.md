# Birthstone shards: how a delver is woken

Settled by the owner over the lore page's rounds 10 to 12 (December 17, 2026; page
https://claude.ai/artifact/EJ4MTLDLAVeCb34Qq7cMD9, marks in db `lore10`, `lore11`, `lore12`).
This replaces today's rule, where beating the Nth different mine's boss brings the Nth delver
(`DeepProfile.bosses_to_meet`, `_bring_lapidaries`).

This file starts as the build's spec. The lanes that build it keep it true to what was built.

## The rule (approved)

- Ardor is awake from the start, as now. Every other delver sleeps until their Birthstone is
  whole and the player wakes them.
- A sleeping delver's stone is three pieces, all found in their own hall: the mine whose
  `lapidary` is that delver (`DeepProfile.lapidary_mine`). Vesper's are in the Seeps, Cadence's
  in the Glass Veins, Rue's in the Warrens, Puck's in the Furnace, and Florin's in the Hollow.
- The three pieces come from three places, one each:
  - **The boss's piece:** the first time the player beats that hall's final boss on this save,
    once per save. A save that has already beaten it has this piece when the change comes in.
  - **The vein's piece:** while the player lacks it, each plain vein dug in that hall has
    1 chance in 4 of holding a shard rock, sitting in the vein the way a keystone's rock does
    (`_dig_vein`). It glows in the stone's color. The first swing cracks it, and 1 to 3 more free
    it, each at the vein's own price. A swing at it is never refused.
  - **The elite's piece:** while the player lacks it, each elite fight won in that hall has
    1 chance in 3 of giving it.
- Once a player has a piece, its source stops giving it.
- A piece is kept the moment it is found, whatever happens to the run after.
- In a party, everyone who still lacks that piece gets their own, standing or fallen. It goes on
  their own profile, as found lore lines do.
- The daily dig gives none (it brings nobody today either). Every Hazard tier gives them. The
  Rift gives none (no delver's hall).
- Players who already have delvers keep every one.
- The waking: with the third piece the stone is whole. When the run comes home the workshop opens
  on that delver's page, and the player wakes them by pressing the whole stone ("Wake Vesper").
  That plays the waking still, then today's "A new delver" sheet. Two stones made whole in one
  run wake one at a time, in the order they were finished.
- The only hint in a run is the pips on the fork's map (approved; the landing, fight, and
  Bestiary hints were not picked).
- Pacing, by a rough count: a player who can beat a hall finds all three in two to four runs
  through it. The build measures it (below).

## The screens (approved mocks: build/lore/page11/img/shards_*.jpg)

- **A sleeping delver's page** (`shards_page_d/p`): "Asleep" in place of "Locked", no padlock; the
  frame shows the stone in three pieces, the found ones lit; "N of 3 pieces" with pips in the
  stone's color. The where-to-look plate becomes three lines, one a source, each ticked when found
  (round 12's rule replaced round 11's single Warden). The line-up shows each sleeper's pips and
  "N of 6 awake". Both layouts.
- **The piece's card in a run** (`shards_card_d/p`): the fanfare frame, "A PIECE OF VESPER'S
  STONE", "2 OF 3 · FOUND IN THE SEEPS", pips, "One more piece wakes Vesper, the Rogue.", where it
  came from, and "Kept at the workshop already, even if this run is lost." It waits in line with
  the run's other news.
- **The run's end** (`shards_end_d/p`): the haul card gets a row a piece found: pips, whose stone,
  where it came from, kept. A lost run shows it the same way.
- **The waking** (`shards_whole_d/p`, `shards_wake_d/p`): the line-up tile shows a gold dot and
  "Whole"; the page offers "Wake Vesper" (press or tap the stone; the key 44 pt tall on the phone).
- **The fork's map**: pips on a hall's plate for a sleeping delver whose pieces lie there.
- The conquest sheet's "its boss brings Cadence" goes.

## The stills (approved; mocks build/lore/page11/img/stills_*.jpg)

- **Look:** the game's own hall, darkened, behind the writing; a waking shows the delver's
  Birthstone over their hall with their name and calling. The pictures are renders taken once and
  kept as images; no room is built while a still plays.
- **How they play:** fade in from ink over 0.6 s, writing after; a click, tap, Space, or Enter
  shows the writing at once and then moves on; each also moves on by itself after 4 s plus 1 s for
  every 4 words; Skip is Esc on the desktop and a 44 pt key on the phone.
- **A waking** plays at home, at the moment of waking (above), once a delver. Never in a run.
  Ardor's plays with the opening, which is not built yet (Todo.md: it comes with the tutorial).
- **The gate's still** plays the first time the player opens the Rift's door, after the door's own
  scene, on each player's own screen, holding nobody up; the delver's Rift line waits for it.
- **No replay** (owner, round 12: "Nowhere").
- **The writing** (all approved):

| Still | Writing |
|---|---|
| Ardor, the Knight | Captain of Paragon's gate guard, who trained every recruit in the Quarry. |
| Vesper, the Rogue | A thief who knew the flooded passages beneath Paragon better than the keepers who ran them. |
| Cadence, the Wizard | A scholar of the stones, who spent most of his life studying in the glass halls. |
| Rue, the Apothecary | An apothecary who grew her own herbs in the Warrens and treated half of Paragon. |
| Puck, the Harlequin | A harlequin who played Paragon's market squares for whatever the crowd threw her. |
| Florin, the Gambler | A prince of Paragon, the king's youngest son, and the best card player at court. |
| The gate, first line | With Cadence holding the Wardens back behind him, Florin stood alone at the gate beneath the Hollow. He closed the seal with a working he only half understood, and bet everything on it holding. |
| The gate, second line | The seal answers to the Crown's blood, and yours has just opened it again. |

Player text rules: serial comma, US spelling, straight apostrophes. Nothing tells how the Six
died or alludes to their descent, apart from the gate's first line, which the owner kept.

## Data (in the pack, added December 17, 2026)

- `constants.shard_vein_chance` (25: percent a plain vein in the hall holds the shard rock while
  the vein's piece is wanted), `constants.shard_elite_chance` (33.3: percent an elite win in the
  hall gives the elite's piece while it is wanted), `constants.shard_swings` (`{"1": 40, "2": 40,
  "3": 20}`: swings after the cracking one, weighted as `keystone_swings` is).
- `lore.stills.wakings.<DELVER>` (each waking still's writing) and `lore.stills.gate` (the gate
  still's two lines, in order).

## The build (lanes, December 17, 2026)

The API the lanes share. The sim lane owns it and keeps this list true. Built December 17, 2026
(sim lane; tests/test_shards.gd).

- `DeepProfile` (sim/profile.gd):
  - `SHARD_SOURCES` (`["boss", "vein", "elite"]`); `shard_hall(character)` (the hall,
    `lapidary_mine`; "" for Ardor).
  - `shards(profile, character)` (sources found, in `SHARD_SOURCES` order), `shard_count(profile,
    character)`, `stone_whole(profile, character)` (three found, still asleep), `whole_stones(profile)`
    (whole and asleep, in the order they were finished).
  - `grant_shard(profile, character, source)`: true if new. False for a piece held, an unknown
    source, Ardor, or a delver already awake.
  - `wake(profile, character)`: wakes a whole stone's delver exactly as `unlock_character` did (their
    dice into the bowl, sockets set from the vault, `fresh`) and takes them off the whole list; true
    if woken. The workshop wakes `whole_stones(profile)[0]` first.
  - `shards_wanted(profile)`: `{mine: {character, missing: [sources]}}` for every sleeping delver
    still lacking a piece. The run ignores it on a daily dig. `clean_shards_wanted(value)` is the
    shape check the run and the session use on it.
  - `take_shards(profile, found, player_id)`: the client's grant. Gives this player every piece in
    `found` whose `to` names them (or that has no `to`). A piece already held gives nothing, so it is
    safe on every event. Returns the pieces that were new, each `{character, source, mine, count,
    whole}` (`count` the pieces now held, `whole` true for the third); save the profile when it is
    not empty.
  - Profile fields: `shards: {DELVER: [sources]}` (in the order found) and `shards_whole: [DELVER]`
    (stones made whole and still asleep, in the order they were finished). `repair` mends both.
    `upgrade` gives the boss's piece to every sleeping delver whose hall's final boss the save has
    beaten on any tier (an old save, and a safety net for a boss kill whose event was missed).
  - A boss kill no longer unlocks anyone: `grant_conquest` (and `apply_result`'s `unlocked`) never
    carries `{character}`. `bosses_to_meet`, `_bring_lapidaries` and `lapidary_boss_mine` are gone.
    Delvers already awake stay awake. `apply_result` gives `results.shards[player_id]` again and
    returns `shards`: any piece that was new only at settling.
- `DeepDescent` (sim/descent.gd):
  - Each player's wanted pieces ride on the run as `players[i].shards_wanted` (config
    `players[i].shards_wanted`, cleaned; `{}` on a daily dig).
  - `hall_delver(state)`: the delver whose hall the party is in ("" in the Quarry, the Rift, and on
    the daily dig). `shard_wanted(state, source, unit_id = "")`: whether anyone (or that player)
    still lacks this hall's piece from that source.
  - The shard rock: a plain vein's spot `{kind: "shard", glint: "shard", character, mine, cracked,
    hardness, struck, taken}`, never a motherlode, never the key rock's spot. `shard_rock(state)` is
    `{spot, character, mine, cracked, left, freed}` (`left` -1 until cracked), `shard_bill(state,
    player_id)` is the cost from here as `keystone_bill` says it, `shard_move(state, player_id,
    keep)` is the next swing for a walker (bot, tool, test). A swing at it is never refused and
    floors the striker at 1 health, as at the key rock. Its `vein_strike` events carry `shard:
    {character, mine, cracked, left}` while it holds, and `shard: {character, mine, freed: true,
    left: 0, to}` plus `result: {kind: "shard", character, mine}` when the last swing frees it.
    Walked away from, it is gone with the room.
  - A piece found is `{kind: "shard", character, source, mine, to: [player ids], depth}`. It is
    recorded in `state.shards_found` (read it with `shards_found(state)`) and rides on the event that
    found it as `event.shards` (an array): the `vein_strike` event whose swing freed the rock, and the
    `battle` step event whose fight was won (also on that event's `settle.shards`).
  - `results(state).shards`: `{player_id: [{character, source, mine}]}`, an entry for every player
    (an empty list for one who found none).
  - Every roll draws on the run's own stream for shards (`state.shard_rng`, seeded from the run's
    seed, made the first time it is needed). Nothing is drawn while nobody lacks a piece, and wanting
    one moves no other draw.
- `DeepSession` (net/session.gd): the member field `shards_wanted` (cleaned by
  `clean_member_fields`, kept on the member's record, sent into the run by `start_run`).

### Where the screen lanes call it

- view/app.gd `member()`: add `"shards_wanted": DeepProfile.shards_wanted(profile)`. `_kit()`: add
  `"shards_wanted"` to its list of keys, so the lobby hears the new table after every profile change
  (`_profile_changed`, `_back_home`) and the host's own seat gets it the same way.
- view/app.gd `_on_run_event(event)`, after `_descent.handle(event)` (`session.run` is already the
  new state there, on a guest too):
  `var got: Array = DeepProfile.take_shards(profile, DeepDescent.shards_found(session.run), session.local_id)`,
  and `saves.save_profile(profile)` when `got` is not empty. `got` is what the piece's card shows
  (`count` and `whole` say "2 OF 3" and "One more piece wakes..."); `event.shards` says the same for
  the whole party. Reading the run's record rather than the event also catches a piece found while
  this client was away (a `resync`, a rejoin).
- Settling needs nothing new: `DeepProfile.apply_result` (from `_take_home`) gives
  `results.shards[player_id]` again. The run's end card reads `results.shards[session.local_id]`.
  `_take_home`'s `{character}` branch is dead.
- The workshop: `whole_stones(profile)` (first one) is the page to open; "Wake X" calls
  `DeepProfile.wake(profile, key)` and then `_profile_changed()` (save, and the lobby's kit).

## Pacing (measured December 17, 2026)

`build/shards/sim/pacing.gd` charts each hall for real (`DeepDescent._chart`, `_chart_vein`, the
mine's own room table and the keystone's forced vein, which stops once the first plain vein is
dug) from 400 seeds, as the run's second mine, top to boss, and walks one way down each stretch:
**random** (any way on), **hunter** (a lit plain vein first, then an elite) or **bot** (the
balance bot's tunnel vote at full health). Every elite entered is won and the boss beaten. 20,000
careers then go through the hall run after run (a charted run drawn at random each time): the
boss's piece on the first, each plain vein holding the rock at 25% while it is wanted (and freed),
each elite giving its piece at 33.3% while it is wanted. Runs through that hall until the stone is
whole:

| Hall | Plain veins a run (random / hunter / bot) | Elites a run (random / hunter / bot) | Median runs (random / hunter / bot) | 90th percentile |
|---|---|---|---|---|
| Seeps (Vesper) | 2.4 / 3.7 / 3.4 | 1.6 / 2.4 / 2.5 | 3 / 2 / 2 | 6 / 4 / 4 |
| Glass Veins (Cadence) | 2.2 / 3.5 / 3.1 | 1.7 / 2.6 / 2.9 | 3 / 2 / 2 | 6 / 4 / 4 |
| Warrens (Rue) | 2.1 / 3.3 / 2.9 | 1.8 / 2.7 / 3.1 | 3 / 2 / 2 | 6 / 4 / 4 |
| Furnace (Puck) | 2.0 / 3.0 / 2.6 | 1.9 / 3.0 / 3.3 | 3 / 2 / 2 | 6 / 4 / 4 |
| Hollow (Florin) | 1.8 / 2.8 / 2.4 | 2.1 / 3.3 / 3.6 | 3 / 2 / 2 | 6 / 4 / 4 |

Whole within one run: 17 to 19% (random), 32 to 35% (hunter, bot); within two: about 45% and 68%;
within four: about 80% and 93%. The halls pace alike: the deeper halls chart fewer veins and more
elites, and the two even out.

The balance bot's own whole runs of December 13 (`build/balance/delve/W_k*`, health-aware
choices) won 1.7 (Seeps), 2.4 (Glass Veins), 2.3 (Warrens), 2.7 (Furnace) and 2.6 (Hollow)
elites in a hall it cleared: between the random and full-health rows above. Its logs do not count
veins, and it does not carry wanted pieces down, so it was not run again for this.

## Home and stills (built December 17, 2026, the home-and-stills lane)

Both layouts; tests/test_shards_home.gd, and a block each in tests/test_fit.gd and
tests/test_fit_phone.gd (`_shards_home`).

- **A sleeping delver's page** (view/home/delvers_page.gd `_panel_asleep`, view/phone/delvers_phone.gd
  `_panel_asleep`): the frame holds `Roster.ShardStone`, the first Birthstone cut along two cracks
  into its three pieces (the boss's above, the vein's below left, the elite's below right), a found
  piece drawn as the stone, a missing one as its dark shadow set a little apart. ASLEEP beside it,
  then `pieces_plate` ("2 of 3 pieces", the pips in the stone's color) and `where_plate`: "The
  pieces, in the Seeps" over three lines, one a source (`Roster.source_words`: "Its boss, the first
  time it falls", the boss named once it is met; "A shard rock in one of its veins"; "An elite
  fight won there"), each ticked once found. "Three pieces wake her." closes the plate on the desk
  and stands under the pips on the phone. The padlock and LOCKED are gone.
- **The line-up** (view/home/roster.gd `lineup_tile`, given the profile): a sleeper's tile shows
  `ShardPips` and "2 of 3" ("2/3" on the phone); a whole stone's shows "Whole" in gold and a gold
  dot (`WholeDot`) on the tile's corner. The count reads "N of 6 awake". The phone's tile is 70
  points tall (its foot stood past it at 68). Tooltips at home say "Asleep until her Birthstone is
  whole: three pieces, all in the Seeps" (`Roster.unlock_hint`), never a boss rule.
- **The whole stone**: WHOLE, "3 of 3 pieces", the green Wake <Name> (spark; 44 points tall on the
  phone) and "or press her stone" ("or tap her stone"); the stone rings in its frame (light
  through its cracks, two rings and a third spreading) and is pressed or tapped to wake.
- **The waking** (`DelversPage.wake`): `DeepProfile.wake`, the unlock sound, the page drawn again
  with the delver awake (`profile_changed`, so saved and told to the lobby), the waking still,
  then `Inspector.lapidary` ("A new delver"). Once that sheet is put away the page turns to the
  next whole stone (`next_whole`), so two wake one at a time in the order they were finished.
- **Coming home** (view/home/home_screen.gd `open`, `_whole_to_show`): the workshop opened at
  Descend (by the run coming home, or by the haul settled) opens on `whole_stones(profile)[0]`'s
  page instead, once a session for each stone, so Descend is one press away after.
- **The stills** (view/ui/stills.gd, a CanvasLayer at layer 90): `Stills.play(list, after, host)`
  plays a list of `waking(character)` / `gate()` specs over `host`'s screen. Fade from ink 0.6 s,
  writing over the next 0.45 s; a click, a tap, Space or Enter shows the writing at once, then
  moves on; `reading_time` = 4 s + 1 s for every 4 words; Esc (and a phone's back, a pad's B)
  skips the list; the phone shows a Skip key 44 points tall (the desk shows one only for a list);
  "Click to continue" / "Tap to continue" at the foot. Its clock runs in real time.
- **The pictures** (assets/stills/, about 700 KB of files, about 450 KB imported as lossy WebP):
  `hall_<mine>.jpg` (each delver's `home` hall, its first Warden's hall, darkened),
  `gate_desk.jpg` / `gate_phone.jpg` (the open door, before THE RIFT IS OPEN's band),
  `stone_<delver>.webp` (the first Birthstone, also drawn in the page's pieces). Made by
  build/shards/home/make_stills.py from build/ruins/shoot.gd renders and the door film's frame.
- **The gate's still**: view/run/rift_scene.gd `_finish` calls `Stills.gate_once(self)` for an
  open door; it plays once a profile (`profile.stills_seen` holds `"gate"`, saved as it starts),
  on this player's screen only, the run going on under it. view/run/parts/lore_lines.gd
  `_room_free` is false while a still shows, so the delver's Rift line waits for it.
- view/app.gd `_take_home`: the dead `{character}` branch (a boss bringing a delver) is gone.

## Run screens (built December 17, 2026, the run-screens lane)

Everything a run shows of the shards. Code: view/run/parts/shards.gd (the part: words, grant, card,
ring, the rock's plate and bill, the run end's rows, the fork's pips), view/run/shard_marks.gd (the
drawings), hooks in view/run/descent_screen.gd, view/run/mine_stage.gd, view/battle/vein_face.gd,
view/run/parts/run_end.gd and view/inspect/conquest_sheet.gd. Suite: tests/test_shards_run.gd; fit
blocks `_shards_run` in tests/test_fit.gd and tests/test_fit_phone.gd. Shooter: build/shards/run/shot.gd.

- **The grant, in one place: the run screen.** `handle` hands every event to the part (`heard`: the
  event's `shards`, nested ones too) and `show_state` every state (`sync`: `shards_found(run)`); both
  go through `DeepProfile.take_shards(profile, pieces, local_id)` and save when it returns anything.
  The app calls both on a guest and while the run's screen is hidden, so view/app.gd grants nothing.
  `take_shards` never gives a piece twice, so a piece is never rung or carded twice either.
- **A piece new to this player** rings out where it came from (`ShardMarks.Ring`: the piece in its
  stone's light, rings going out, the tag "A PIECE OF VESPER'S STONE"; over its shard rock in a vein,
  over the room's middle after a fight; the tag steps above the piece where it would meet the room's
  corner key) and its card goes into the run's news (`_news`, kind `shard`), told once the room is
  quiet and its ring has had the room (`after`); dropped once the run is over (the haul card says it).
- **The card** (mocks shards_card_d/p, shards_whole_d/p): ink and rays in the stone's color; the
  title ("A piece of Vesper's stone", the third "Vesper's stone is whole") and on the desk "2 of 3 ·
  found in the Seeps" under it (the phone's eyebrow on the plate); the stone in three pieces, the
  workshop's own drawing (`Roster.ShardStone`, so the run and home show the same stone): a piece a
  source, the boss's the top, the vein's the foot left, the elite's the foot right, a missing one its
  dark shadow, the one just found with a glow behind it, whole: closed up with light in the cracks;
  "Vesper's Birthstone · Thousand Cuts" (desk eyebrow), the pips and "2 of 3 pieces", what it comes to ("Two more pieces wake Vesper, the Rogue.", "One more piece
  wakes ...", "Wake Vesper at the workshop, however this run ends."), where it came from (the boss's
  or elite's portrait and name, "The Seeps' boss, beaten for the first time." / "An elite, beaten in
  the Seeps."; a shard rock: "Cracked open in a vein of the Seeps."), and "Kept at the workshop
  already, even if this run is lost." Go on, Enter, Space, Escape or a tap puts it away. While it is
  up the room's keys and the rest of the news wait (`_reading`, `_keys_covered`).
- **The shard rock**: glows like the key rock in its stone's color. Before its first swing its plate
  says "Glowing rock · Something in it gives off a light of its own." and the swing's price, nothing
  more. Cracked, the piece shows through a crust of rock, more of it each swing, and comes out whole on
  the last; the room's line says "A piece of Vesper's stone is stuck fast in the rock. Two more swings
  free it."; its plate (and on the phone the bill pinned over it) says whose piece, the swings left,
  each price and the whole (`DeepDescent.shard_bill`), and "Never refused: at worst it leaves you at
  1 HP". A cracked shard rock is never shut to a swing on the screen either.
- **The run's end**: the haul card gets a row a stone (a run passes at most two delvers' halls):
  pips, "A piece of Vesper's stone" / "Two pieces of ...", "From the Undertow and a vein · 3 of 3 ·
  kept though the run was lost" (won: "kept"; the phone: "3 of 3 · kept · from ...", whole on a hold).
  With rows the card and the page are set a little tighter so the way home keeps its place.
- **Pips** everywhere in the run (the card, the run's end, the fork) are a pip a source in
  `SHARD_SOURCES` order (boss, vein, elite), the found ones lit, as the workshop's `Roster.ShardPips`.
- **The fork's map** (the conquest sheet): this player's sleepers' pips on their halls' plates, found
  lit (none on a day's dig, nor for an awake delver): on the desk a dark pill with the name, at a mine
  II plate's foot right and under a mine III plate's line; on the phone the pips alone after the
  plate's line (a 28 point hold). Hover (hold on the phone): "Vesper's stone · 2 of 3 pieces. Vesper
  sleeps until the stone is whole. Still to find in the Seeps: its boss beaten for the first time."
- **The old rule is gone** from the conquest sheet: no "its boss brings Cadence", no "joined the
  workshop", no `joins_after`.
