# December 14, 2026 ideas: what was approved, and how it is built

The owner reviewed three rounds on https://claude.ai/artifact/3zKaznyx6KKpk8rZp7WeHf (marks in its
db collections `ideas1`, `ideas2`, `ideas3`). Everything below was approved. On December 15 the
owner asked for all of it to be built, with 3D models, effects and sounds where they fit, and to
feel good to use. This file is the spec and the tracker; tick items as they land.

Every UI change is made in the desk and the phone layout together (CLAUDE.md). Player text:
serial comma, US spelling, "Tap" not "Click", plain words.

## Status

- [x] L Deadly-face marks (round 1)
- [x] K3 Remembered keystones in the Rift (round 1)
- [x] O_R2 The Dead Man's Kit, reworked (round 1)
- [x] X1 Death recap (round 1)
- [x] X2 The Sparring Pit (round 1)
- [x] X3 Loadout presets (round 1)
- [x] X4 Party pings (round 1)
- [x] R4 The Oath Stone, kept carats last the run (round 2)
- [x] R8 A Delver Coming Up (round 2)
- [x] R11 The Old Prospector leaves the deck (round 2)
- [x] R1 Fool's Bones (round 3)
- [x] R2 Under the Cracked Roof, with the crown, replacing A Glittering Seam (round 3)
- [x] R3 Pets: the Stray room, the roster, the die, fights, feeding and rest, falling (round 3)
- [x] R9 The Jeweled Lock (round 3)
- [x] N1 Every oddity room its own piece, and the phone framing (round 3)
- [x] Sounds for all of the above (recipes in view/audio/sound_bank.gd and tools/sound/)

Built December 15, 2026: the rules in sim/oddities.gd, sim/descent.gd, sim/battle.gd and
sim/pets.gd (DeepPets); the room views in view/run/parts/dec15_rooms.gd; pets in a fight in
view/battle/pet_view.gd; pings in view/battle/ping_view.gd; tests in tests/test_dec15_rooms.gd.
Two calls made while building, against the review text:
- Creature blows land on every delver, so a pet would take every one in full and fall in its
  first fight. It takes half of each (`pets.hit_share`), and its health is half again the
  reviewed numbers (Rail Rat 21, not 14). Hiding (Cower, Blink) keeps it out of the next blow.
- A stray is one to a room: once it follows someone, the bait is all that is left.

## Round 1

### L Deadly-face marks
- L1 rule. Red: the face takes you to 0 on its own. Amber: only if another creature's thrown
  face lands too (the pair is named in the hover words). Counted after your rail fires, as the
  hand stands: Block, healing, kills, stuns and Binds from your gems; multi-hit faces,
  Strength, Enrage, the laws (Rot, Shatter, Finale) and the end-of-turn ticks (Poison, Burn,
  Seep). A face Lifeline would catch is not deadly. Worked out again whenever the hand changes
  (a reroll, a lock, a new target). Built on `DeepBattle.forecast`.
- L2 marks on the faces, NO words on them (owner: "No text - maybe just show on hover"):
  desk, a deadly face's pill on the creature's tag takes a skull and its ledger row a strip;
  phone, the tag takes one strip and the ledger rows theirs. The words ("Kills you", "Kills
  you with Bite", "Lifeline saves you") show on hover, or a hold on the phone.
- L3 no chance number (option c).
- L6 mine only: nothing about mates (option b).
- L7 only my rails count (option b).
- L8 a switch in Settings, under Fight beside Fight speed, on by default (option b).
- From round 3 (R3D): a face that would kill your own pet carries the mark too, in the pet's
  gold (yours only).
- Built December 15, 2026. The sim: `DeepBattle.deadly_faces(state, player_id, watch_id = "")`
  (sim/battle.gd, beside `forecast`), {creature id: {move: {kind "kill" | "pair" | "saved",
  faces [[die, face]], partners [{unit, name, move}]}}}. It plays the rail as `forecast` does
  (`forecast` takes an optional `keep` dictionary that is handed its copy) and the rail's close,
  then the creatures' half of the turn on copies of that with chosen faces landing and the rest
  blank (`_forced_roll`, `foe.forced_faces` on a copy only), ticks and laws included. A fall the
  turn brings with nothing landing marks nothing. `watch_id` asks about any unit on the party's
  side (players, `state.pets`); the copies carry `deadly_watch` for anything that picks a target
  at random. A screen works a reading through a few tries a frame (`deadly_job`,
  `deadly_step`); pairs that only take health and cannot reach the health left are not tried.
  The view: view/battle/deadly_marks.gd (the keeper under the battle screen, the pill and row
  marks, the phone's tag strip, the words); creature_tag.gd `set_deadly`, enemy_panel.gd
  `set_deadly`; Settings `deadly_marks`; the sound `deadly_mark` once a turn when marks first
  show (skipped while the bank does not know it). Tests: tests/test_deadly.gd.

### K3 Remembered keystones
The Rift's bosses are the bosses of the mines the run passed by. When one falls, its mine's
keystone cracks out of its hide and stands in the hall: Take it (one more law), Swap it in (it
takes the place of one you carry, whose law ends), or Leave it. The tracker counts laws
instead of "3 of 3". No payoff for carrying more (option c): a law is its own reason.

### O_R2 The Dead Man's Kit
A miner's kit, half buried in a rockfall. Choices: Take the loupe (appraise up to two raw
stones, free); Take the map (every dark tunnel left in this mine is lit on your chart); Dig
out the rest (lose 6 HP: the loupe and the map, and 30 pyrite from his purse); Leave it.

### X1 Death recap
When you fall, the run's end page names the blow that did it and the turn's damage line by
line. (No chance number: L3 is "no number".) A pet that fell this run is listed there too.
- Built December 15, 2026. The fight keeps what hurt each unit on the party's side this turn
  (`unit.hurts`, written by `_note_hurt` in `_damage`, `_note_tick_hurt` in `_tick_wound` and
  `_note_price` for a gem's blood price), and the turn as it stood when one went down
  (`unit.fall` {turn, depth, hp_from, blow, lines}); `DeepDescent._settle_fight` carries `fall`
  to the run's player. The run's end opens a fall on its own tab, "The fall"
  (view/run/parts/fall_recap.gd): the turn's lines down the left (a run of the same blow on one
  line, past six the rest summed), the blow that did it on a card at the right, then the pets
  lost (`unit.pets_lost`, `_pets_lost`, waiting on the pets build). Desk and phone; held to the
  screen in tests/test_fit.gd and tests/test_fit_phone.gd.

### X2 The Sparring Pit
A room at home: fight any creature you have met in the Bestiary with your current loadout.
No rewards, no risk. Leave at any time.

Built (December 15, 2026): `sim/sparring.gd` (DeepSparring), `view/run/spar_pit.gd`, the
`App.spar*` functions, `DeepSession.start_spar`. A creature met shows a Spar key at the right
end of its strip on the Bestiary (desk and phone; alone only, a party gets the reason). A bout
is an ordinary run state marked `spar`, standing in one room with one fight on the real battle
screen: the creature's home mine, at the deepest floor of it the player met it on (a Warden at
its landing, a final boss in its hall, as the mine breeds them there), the loadout as it
stands, no Hazard tier, no keystones. The bell (`spar_bell`) and a card ("The Sparring Pit",
the creature, where it stands) cover the change of screens. Never saved (`_checkpoint`), never
told to a party, no fare; when the fight ends `DeepDescent.step` hands it to
`DeepSparring.settle` instead of `_settle_fight`, so no pay, spoils, salvage, hoard, records or
Bestiary counts. The title row (phone: the strip's place line) says "The Sparring Pit"; the
end titles are "You won the bout" and "Beaten". Then a plate: Won or Beaten, in how many
turns, dealt and taken, Spar again, Back to the Bestiary. "Leave the pit" stands in the room's
corner during the bout and in the menu (one press). Tests: `tests/test_presets_pit.gd`.

### X3 Loadout presets
Save up to three socket setups per delver and switch in one press at home.

Built (December 15, 2026): `sim/presets.gd` (DeepPresets), `view/home/presets_row.gd`. A preset
is `characters.<key>.presets[slot] = {rail: [skill | null], birthstone, saved}`; an old save
reads as three empty slots. Desk: a band of three plates and Save under the socket cards (the
number, In use / Saved / Empty / N missing, each socket's stone as its emblem in its color, an
empty socket a ring, a stone no longer held a coral cross, the Birthstone after a gap). Phone:
three chips (the number and a dot a socket) and Save in the sockets page's head row, a hold for
the whole of one. A press on a saved slot switches to it through `DeepProfile.set_rail` (fits,
carat cap, one opal or Transcendent, open sockets only); a stone the vault no longer holds is
left out and said, its socket empty. Save, then a slot, keeps the sockets as they stand there
(over what it held); an empty slot pressed saves at once; Escape puts a waiting Save away. A
switch clicks each moved stone into its socket in turn; a save stamps SAVED on the slot.

### X4 Party pings
Hold a creature (right-click on the desk) to mark it for your party: Mine, Focus, Stun it.
Your seat color over its tag until the turn ends. Party fights only.

## Round 2

### R4 The Oath Stone (option a)
A standing stone scored with old promises. Swear one of three vows until this mine's boss
falls, drawn from: no rerolls, win by turn 3, no healing, no Block, one die fewer. Pledge one
gem. Each fight won while keeping the vow, the gem gains a carat (two vows: 2 carats a fight).
A pill beside the turn keeps the vow in view, and anything that would break it says so (the
Reroll key, a heal, a Block gem). Break it and the gem loses every carat the oath gave. Keep it
to the boss and the carats stay for the rest of the run (never home: option a). Walk past.

### R8 A Delver Coming Up
One of the delvers you aren't playing climbs past. Swap Birthstones: wear theirs, with its
rules, passive and count, until this mine's boss falls; your gems and dice stay yours. Trade
blind: one stone from your bag for one of theirs, unseen. Walk on.

### R11 The Old Prospector leaves the deck.

## Round 3

### R1 Fool's Bones
A bone die as tall as you on a slab scratched with old tallies. Every face starts white and
pays once; a face that has paid turns black and takes instead. Both grow with the throw count
n (every throw so far, this one included):

| Face | White: pays | Black: takes |
|---|---|---|
| 1 | +4n max HP | 10n HP (never your last: stops at 1) |
| 2 | 40n pyrite | 10n% of your pyrite |
| 3 | +n carats on a random rail gem, for the run | every gem -n carats, for the run (never below 1) |
| 4 | your biggest die n sizes bigger (a d100 is skipped for the next) | your smallest die n sizes smaller (a d2 is skipped) |
| 5 | a raw stone, luck +n | lose a random raw stone |
| 6 | a random Void gem, luck +n | a random appraised gem destroyed (never one lent from the Vault) |

The first throw is always white. Throw again or walk away between any two. Once all six faces
are black the room shuts. In a party each delver throws their own die. Name: Fool's Bones
(option a). The die is a real 3D piece in the room, thrown on each press; paid faces go coal
black with their red mark.

### R2 Under the Cracked Roof (replaces A Glittering Seam, key SEAM)
A pocket of stones under a split beam, held up by a die wedged in the break. One face wears a
crown. Dig: the first find is safe (two small stones). Each dig cracks one more whole face.
Every later dig throws the beam's die first: a cracked face brings the roof down (the pile is
buried, 12 HP); the crown (never cracks) makes that dig find one gem of three, appraised, one
of which can be an opal; otherwise the dig's find. Finds by dig: two small stones, a raw
stone, a heavy raw stone (+3 carats), an appraised gem a Cut finer, then one gem of three. A
crown find goes on the pile like any other. Take the pile and go whenever you like. In a party
everyone digs under one roof: the cracks are shared and anyone's fall buries every pile.

### R3 Pets
- The room (A Stray): the mine's stray in a snare. Free it (it comes with a name; a tap on the
  name draws another), Take the bait (a small raw stone), Leave it. One pet at a time: with
  one at your heel the room offers Take this one (yours goes free) or Give yours the bait (a
  free feed).
- Roster (Quarry-scale HP; HP and numbers grow with the mine like a creature's):
  Rail Rat (Quarry, 14 HP) Gnaw: 6 Block off your target, then 2 damage; d20 Gnaw Through: all
  its Block, then 8. Cave Crayfish (Seeps, 18) Grip: 3 damage and the target skips its next
  throw; d20 Vise: every creature skips its next throw. Echo Sprite (Glass Veins, 10) Echo:
  the last gem your rail fired, again, at a quarter; d20 Chorus: at half. Puffball (Warrens,
  20) Spores: 2 Poison on every creature; d20 Bloom: 6. Slag Hound (Furnace, 16) Hackles: 4
  Thorns on you until your next turn; d20 Stand Guard: 10 Block and 6 Thorns on you. Gilded
  Magpie (Hollow, 12) Snatch: 12 pyrite after the fight; d20 Hoard: a raw stone after the
  fight. Riftling (Rift, 12) Blink: 6 damage and nothing aims at it until your next turn; d20
  Fold: 12 damage to every creature.
- The die: d4, d6, d8, d10, d12, d16, d20, one size per stone fed:
  d4 Bite x2, Nip, Cower. d6 Bite x2, Nip, Pounce, Guard, Cower. d8 + Fetch, its own move.
  d10 Bite x2, Nip, Pounce x2, Guard, Lick, Fetch, own, Cower. d12 Bite x2, Pounce x2, Guard
  x2, Lick, Fetch, own x2, Maul, Cower. d16 Bite x3, Pounce x2, Guard x2, Lick x2, Fetch, own
  x2, Maul x2, Rampage, Cower. d20 Bite x3, Pounce x3, Guard x2, Lick x2, Fetch, own x2, Maul
  x2, Rampage, Shelter, Dig Up, its big move, Cower.
  Bite 4, Nip 2, Pounce 8, Maul 14, Rampage 6 to every creature, Guard 4 Block on you, Shelter
  10 Block on you and on it, Lick heals you 4, Fetch 6 pyrite after the fight, Dig Up a raw
  stone after the fight, Cower: nothing aims at it until your next turn. Its die is its own:
  no gem reads it. At d20, each stone fed adds +4 max HP and +10% to every number.
- In a fight: it stands on your side of the room with its own tag (name, HP, die) and a chip on
  top of your plate in the dock. After your rail fires it throws at your target, before the
  creatures act. A creature picking one target draws your pet at half a delver's chance; a hit
  on every delver hits it too; a creature aimed at it says so on its tag. Gems that heal or
  Block an ally (Aegis, Bastion, Shelter, Bezel, Bloom, Lifeline, Afterglow) can pick it. In a
  party every delver can have one.
- Feeding and rest: tap its chip outside a fight for its sheet (name, HP, die and faces, what
  the next stone gives). Feed it one stone (raw or appraised, never one lent from the Vault):
  one die size up, +4 max HP, healed as much as a rest heals you (a quarter). Landings and the
  Rest Stop heal it by the share they heal you.
- When it falls: gone for the rest of the run. It goes grey where it fell; at the end of the
  fight a fanfare and a card name it (owner's note on R3F): its name, where you found it,
  fights together, damage, hits it took that were meant for you. Listed on the run's page and
  in the death recap.

### R9 The Jeweled Lock (the Strongbox, rethemed; party only)
A strongbox with a keyhole for each of you and a gem set in the lock, shown by name. Everyone
picks in secret; the picks show together. Every key turns: a raw stone and 40 pyrite each.
One pries: the gem is theirs and the box jams for the rest. Two or more pry: the gem cracks in
its setting, 10 HP each, nobody gets anything. The gem is drawn as a hoard draws one; 1 in 5
it is an opal.

### N1 Room pieces
Each oddity room stands a piece of its own where the plinth stood (built with the card_props
kit, low poly and angular). New rooms: the big die on its slab (Fool's Bones), the beam held by
its die over a heap and the pile (Cracked Roof), the stray in its snare (the mine's creature
model), the strongbox with the real gem in its lock (Jeweled Lock), a standing stone cut with
vows (Oath Stone), the delver's pack and lantern by the rail (A Delver Coming Up; the delver
stays a 2D portrait). Old rooms: Acid Bath a smoking vat; The Crucible a crucible on coals;
Geode the rock on a sledge; Shrine a rune stone, its pattern lit; The Idol the idol in a rock
face, a cracked gem for an eye; Echo Chamber a ring of standing crystals; The Collector her
case on a trestle; Dead Man's Kit the open kit on a crate, lantern lit; The Tumbler the drum on
its stand; The Vat a sunken glowing vat; The Hollow the hole rimmed with stones.
Phone: the card row covers the room's middle, so in a card room the view tips down (the eye
looks lower) so the piece stands between the room's line and the cards; the room's line is
cut to one sentence (a hold shows the rest); a piece too tall for that gap stands left of the
cards.

Built December 15, 2026: `view/battle/oddity_props.gd` (extends card_props.gd; its head lists
every piece's `set_state` and moments), stood by `MineStage.shrine`; the room code reaches it
with `MineStage.piece()`, `piece_state(info)` and `piece_moment(method, args, done)` (which calls
`done` at once where there is no piece, as in a headless run). The stray's moment is
`release(done)` (`free` is every Object's own). `collapse` also answers the stage retiring the
piece (`collapse(fx)`: it sinks). Fool's Bones' face marks live in `OddityProps.BONES_MARKS`.
Phone: `MineStage.PHONE_CARD_LOOK`, the line cut in `rooms.gd` `_show_oddity`, and
`OddityProps.PHONE_SPOT` / `PHONE_SCALE`; where three cards or a room's panels fill the left,
a piece stands in the column over the way-out key instead (docs/PHONE_UI.md). Shot rig:
`build/pieces_dec15/` (`s.sh`, `all.sh`, `shot.gd` with STATE, MOMENT, FRAMES, RETIRE knobs).

## Data contracts (shared by the sim and the views)

- Pet, on the run's player: `unit.pet = {key, name, die, feeds, hp, max_hp, base_hp, scale,
  found_mine, found_depth, fights, damage, guarded, fell}`. `die` is a DeepDice tier ("D4" ..
  "D20"). Fallen pets move to `unit.pets_lost`. Content: section `pets` in deep_cut.json.
- Pet, in a fight: `state.pets` = units with `side: "pet"`, `owner`, `hp`, `max_hp`, `block`,
  `statuses`, `die`, `face` (the face thrown this turn), `cower`.
- Fool's Bones: `chamber.tries[unit] = {throws, spent: [faces], won: [...]}`.
- Cracked Roof: `chamber.roof = {cracked: [faces], crown, fallen}`, `chamber.tries[unit] = {digs, pile: [stones]}`.
- Jeweled Lock: `chamber.offer.stone` is the gem; `chamber.lock = {unit_id: "turn" | "pry"}`.
- Oath: `unit.run_mods.oath = {vows, stone_id, gained, mine, broken}`.
- Borrowed Birthstone: `unit.borrowed = {character, mine}`.
