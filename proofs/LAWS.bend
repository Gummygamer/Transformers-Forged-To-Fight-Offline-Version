import Base
import ./Arena.bend as AR
import ./Raid.bend as R
import ./Board.bend as B
import ./Abilities.bend as A
import ./Data.bend as D
import ./Walk.bend as WK
import ./Stats.bend as S
import ./Campaign.bend as C
import ./Gacha.bend as GC
import ./Health.bend as H
import ./Combat.bend as CB
import ./Names.bend as N
import ./Upgrades.bend as U

# ---- Raids (Server/raid.lbl) ----

# A raid never both waits on a fight and lets the attacker walk on:
# the defender in front must be beaten before the next step.
law raid_pending_blocks_step:
  for r: R.Raid
  {Bool.and(R.fight_pending(r), R.can_advance(r)) == False{} : Bool}

# Only a forward step moves the attacker.
law raid_only_forward:
  for r: R.Raid
  {R.take_step(False{}, r) == r : R.Raid}

# A lost fight keeps the progression: the defender stays unbeaten.
law raid_loss_keeps_progress:
  for r: R.Raid
  {R.fight(False{}, r) == r : R.Raid}

# Any sequence of steps and fights from a fresh raid stays in a valid state:
# beaten <= pos <= beaten + 1 and pos <= count.
law raid_always_ok:
  for count: Nat
  for es: List<&2, R.RaidEvent>
  {R.ok(R.run(es, R.start(count))) == True{} : Bool}

# Health is a fraction of full health, whatever the client reports.
law raid_hero_health_bounded:
  for won: Bool
  for my: Nat
  {Nat.is_le(R.hero_after(won, my), 100n) == True{} : Bool}

law raid_defender_health_bounded:
  for won: Bool
  for their: Nat
  {Nat.is_le(R.defender_after(won, their), 100n) == True{} : Bool}

# A bot that wins a fight is still standing afterwards.
law raid_winner_stands:
  for my: Nat
  {Nat.is_ge(R.hero_after(True{}, my), 1n) == True{} : Bool}

# ---- Story boards (Server/gamedata.lbl maps, quest_can_move; fakeserver.lbl moved_offsets) ----

# The server accepts exactly the moves the client offers: a drawn link, or re-entering
# the tile the player stands on. No skipped nodes, no refused links.
law board_server_agrees_with_client:
  for b: B.Board
  {B.disagreements(b) == [] : List<&2, B.Move>}

# Every link joins two walkable tiles one step apart.
law board_links_are_steps:
  for b: B.Board
  {B.bad_links(b) == [] : List<&2, B.Move>}

# Every walkable tile can be reached from the start by following links.
law board_all_reachable:
  for b: B.Board
  {B.unreachable(b) == [] : List<&2, B.Pos>}

# The map's walkableCount is the number of tiles the player can stand on.
law board_walkable_count:
  for b: B.Board
  {List.length(&2, B.Pos, B.walkable_tiles(b)) == B.walkable_count(b) : Nat}

# ---- Ability assignment (Server/gamedata.lbl kit_abilities, Server/data/stat_modifiers.json) ----

# The kit of a bot, for any bot id.
def kit(+bid: String) -> List<&2, String>:
  A.lookup(D.kits(), bid)

# Every ability a bot carries is a row of the statMods catalog the client receives.
law abilities_exist:
  for +bid: String
  {A.all_known(D.catalog(), kit(bid)) == True{} : Bool}

# No bot carries the same ability twice.
law abilities_distinct:
  for +bid: String
  {A.distinct(kit(bid)) == True{} : Bool}

# Every ability a bot carries sits in one of the working ta x mt cells, and a damage
# effect lands on the opponent as a debuff.
law abilities_coherent:
  for +bid: String
  {A.all_sound(D.catalog(), kit(bid)) == True{} : Bool}

# Every ability a bot carries has a card (statModAppears) with a title, a description and
# one icon-font glyph, and the card tells the truth: every number it quotes is the row's,
# it states the row's strength and duration, and it names no moment the row does not fire on.
law abilities_carded:
  for +bid: String
  {A.all_carded(D.mags(), D.cards(), kit(bid)) == True{} : Bool}

# The kit table names only bots of the roster, each once: a misspelt bot id would grant
# nothing, and a second branch for a bot would never be read.
law kits_name_roster_bots:
  {A.all_in(D.roster(), A.bids(D.kits())) == True{} : Bool}

law kits_name_each_bot_once:
  {A.distinct(A.bids(D.kits())) == True{} : Bool}

# Shipped kits carry only effect classes verified in a live fight (proofs/effect_status.json):
# the other classes have never run, and a kit is no place to find out what they do.
law kits_carry_verified_effects:
  for +bid: String
  {C.all_verified(D.catalog(), D.verified(), kit(bid)) == True{} : Bool}

# ---- The verification campaign (Server/data/campaign.json, campaign_batches.json) ----

# The campaign switched off serves exactly the shipped kits.
law campaign_off_ships_kits:
  for +bid: String
  {C.carried(D.kits(), D.batches(), D.campaign_bot(), "", bid) == kit(bid) : List<&2, String>}

# While a batch is active, no bot but the probe bot carries anything, so whatever
# registers in the fight is attributable to the batch.
law campaign_only_the_probe_bot:
  for +active: String
  for +bid: String
  {C.stray(D.kits(), D.batches(), D.campaign_bot(), active, bid) == [] : List<&2, String>}

# The switch is off or names a batch, and the probe bot is one of the roster.
law campaign_active_is_a_batch:
  {Bool.or(String.eq(D.campaign_active(), ""), A.has(C.batch_names(D.batches()), D.campaign_active())) == True{} : Bool}

law campaign_bot_on_roster:
  {A.has(D.roster(), D.campaign_bot()) == True{} : Bool}

# A batch varies one axis: an effect batch tests unverified classes, each once, all on the
# proven trigger (onHit at 100%); a trigger batch tests triggers, each once, all with a
# verified class. A test that changes two unknowns at once cannot be read.
law batches_vary_one_axis:
  {C.all_one_axis(D.verified(), D.batches()) == True{} : Bool}

# A batch holding an interfering class (disable_sp*, disable_run, state_disable, swap_ai,
# ai_rage_mod) holds nothing else: it would silently poison every other result.
law batches_isolate_interfering:
  {C.all_isolated(D.batches()) == True{} : Bool}

# A batch has one to ten rows: about what one fight registers (tier T1).
law batches_fit_a_fight:
  {C.all_fit(D.batches()) == True{} : Bool}

# Probe rows are new rows, each with its own id: serving a batch adds rows to statMods and
# never replaces a shipped one.
law batches_add_new_rows:
  {Bool.and(C.none_known(D.catalog(), C.all_probe_ids(D.batches())), A.distinct(C.all_probe_ids(D.batches()))) == True{} : Bool}

law batches_named_once:
  {A.distinct(C.batch_names(D.batches())) == True{} : Bool}

# Every probe row sits in a working ta x mt cell, like a kit row.
law batches_sound:
  {C.all_batches_sound(D.batches()) == True{} : Bool}

# ---- The story walk (Server/fakeserver.lbl moved_offsets, position_after_win) ----

# While a fight is open the player cannot move.
law walk_open_fight_blocks_moves:
  for b: B.Board
  for n: B.Pos
  for s: B.Pos
  for c: Bool
  for cl: List<&2, B.Pos>
  for left: List<&2, B.Pos>
  {WK.move(b, n, WK.W{s, True{}, c, cl, left}) == WK.W{s, True{}, c, cl, left} : WK.Walk}

# Whatever the player taps, wins or loses, every encounter tile it has walked off is
# one it has won: no fight is ever walked past.
law walk_never_skips_a_fight:
  for +b: B.Board
  for +es: List<&2, WK.WalkEvent>
  {WK.left_ok(b, WK.run(es, b, WK.start(b))) == True{} : Bool}

# Standing on an encounter it has not won means that fight is open, and a tile marked
# completed is a cleared one.
law walk_unwon_encounter_is_open:
  for +b: B.Board
  for +es: List<&2, WK.WalkEvent>
  {WK.ok(b, WK.run(es, b, WK.start(b))) == True{} : Bool}

# ---- Hero stats and specials (Server/gamedata.lbl base_stats, special_damage_ratios) ----

# A bot one level higher is never weaker.
law stats_level_never_weaker:
  for +r: Nat
  for +l: Nat
  {Nat.is_le(S.factor(r, l), S.factor(r, 1n+l)) == True{} : Bool}

# A bot one rank higher is never weaker.
law stats_rank_never_weaker:
  for +r: Nat
  for +l: Nat
  {Nat.is_le(S.factor(r, l), S.factor(1n+r, l)) == True{} : Bool}

# There is one damage ratio per special bar, each special hits harder than the one
# before it, and every special hits harder than a plain hit (ratio 1.0).
law specials_one_per_bar:
  {List.length(&2, Nat, D.special_ratios()) == D.max_special_attacks() : Nat}

law specials_escalate:
  {S.increasing(D.special_ratios()) == True{} : Bool}

law specials_beat_a_hit:
  {S.all_above(100n, D.special_ratios()) == True{} : Bool}

# ---- Crystals (Server/gacha.lbl claim_free_at, pick_with, prize_items) ----

# No crystal is made or lost: from a fresh box, after any claims and opens at any times,
# the unopened crystals are exactly the claimed ones less the opened ones.
law gacha_ledger:
  for +period: Nat
  for +es: List<&2, GC.BoxEvent>
  {GC.balanced(GC.run(es, period, GC.fresh())) == True{} : Bool}

# A claim adds exactly one crystal when the free one is ready, and none otherwise.
law gacha_claim_adds_one_when_ready:
  for +now: Nat
  for +period: Nat
  for +b: GC.Box
  {GC.count(GC.claim(now, period, b)) == Nat.add(GC.one_if(GC.claimable(now, GC.free(b))), GC.count(b)) : Nat}

# A free crystal cannot be claimed twice in the same second: a second claim changes nothing.
law gacha_no_double_claim:
  for +now: Nat
  for +p: Nat
  for +b: GC.Box
  {GC.claim(now, 1n+p, GC.claim(now, 1n+p, b)) == GC.claim(now, 1n+p, b) : GC.Box}

# After a claim, the next free crystal is ready once its period has passed.
law gacha_ready_after_period:
  for +now: Nat
  for +period: Nat
  for +b: GC.Box
  for +ready: {GC.claimable(now, GC.free(b)) == True{} : Bool}
  {GC.claimable(1n+Nat.add(now, period), GC.free(GC.claim(now, period, b))) == True{} : Bool}

# Opening more crystals than are held is refused and changes nothing.
law gacha_pick_needs_tokens:
  for +k: Nat
  for +b: GC.Box
  {GC.pick(1n+Nat.add(GC.count(b), k), b) == b : GC.Box}

# Opening no crystal, or more than one request allows, is refused and changes nothing.
law gacha_pick_zero_refused:
  for +b: GC.Box
  {GC.pick(0n, b) == b : GC.Box}

law gacha_pick_too_many_refused:
  for +k: Nat
  for +b: GC.Box
  {GC.pick(11n+k, b) == b : GC.Box}

# An allowed open opens exactly the crystals asked for.
law gacha_pick_opens_exactly:
  for +n: Nat
  for +b: GC.Box
  for +ok: {GC.affordable(n, GC.count(b)) == True{} : Bool}
  {GC.opened(GC.pick(n, b)) == Nat.add(n, GC.opened(b)) : Nat}

# Every opened crystal shows one prize, and every prize gives between one and five items.
law gacha_one_prize_per_crystal:
  for +k: GC.Crystal
  for +rolls: List<&2, Nat>
  {List.length(&2, Nat, GC.prizes(k, rolls)) == List.length(&2, Nat, rolls) : Nat}

law gacha_prize_never_empty:
  for +k: GC.Crystal
  for +roll: Nat
  {Nat.is_ge(GC.items(k, roll), 1n) == True{} : Bool}

law gacha_prize_bounded:
  for +k: GC.Crystal
  for +roll: Nat
  {Nat.is_le(GC.items(k, roll), 5n) == True{} : Bool}

# ---- Durable health and repair items (Server/fakeserver.lbl record_quest_fight, healed_health,
# use_game_store_response, grant_clear_rewards; gamedata.lbl bot_health) ----

# Arena, raid and alliance fights never touch the health a bot carries between missions.
law durable_arena_leaves_health:
  for won: Bool
  for v: Nat
  for hp: Nat
  {H.after_fight(H.Arena{}, won, v, hp) == hp : Nat}

law durable_raid_leaves_health:
  for won: Bool
  for v: Nat
  for hp: Nat
  {H.after_fight(H.RaidFight{}, won, v, hp) == hp : Nat}

law durable_alliance_leaves_health:
  for won: Bool
  for v: Nat
  for hp: Nat
  {H.after_fight(H.Alliance{}, won, v, hp) == hp : Nat}

# Losing a quest fight knocks the bot out; winning one leaves it standing.
law durable_loss_knocks_out:
  for v: Nat
  for hp: Nat
  {H.after_fight(H.Quest{}, False{}, v, hp) == 0n : Nat}

law durable_winner_stands:
  for v: Nat
  for hp: Nat
  {Nat.is_ge(H.after_fight(H.Quest{}, True{}, v, hp), 1n) == True{} : Bool}

# A winner that reports a real health (1 to 100) keeps exactly that health.
law durable_damage_is_kept:
  for +v: Nat
  for +hp: Nat
  for +low: {Nat.is_ge(v, 1n) == True{} : Bool}
  for +high: {Nat.is_le(v, 100n) == True{} : Bool}
  {H.after_fight(H.Quest{}, True{}, v, hp) == v : Nat}

# No item ever lowers a bot's health.
law durable_items_never_harm:
  for +i: H.Item
  for +q: Nat
  for +hp: Nat
  {Nat.is_le(hp, H.healed(i, q, hp)) == True{} : Bool}

# Only a Revive brings back a knocked out bot, at half health, and it does nothing else.
law durable_repair_never_revives:
  for +q: Nat
  {H.healed(H.Repair{}, q, 0n) == 0n : Nat}

law durable_team_repair_never_revives:
  for +q: Nat
  {H.healed(H.TeamRepair{}, q, 0n) == 0n : Nat}

law durable_revive_restores_half:
  for +q: Nat
  {H.healed(H.Revive{}, q, 0n) == 50n : Nat}

law durable_revive_only_knocked_out:
  for +q: Nat
  for +p: Nat
  {H.healed(H.Revive{}, q, 1n+p) == 1n+p : Nat}

# A use that would change no bot is refused: health and items stay as they were.
law durable_useless_use_is_free:
  for +i: H.Item
  for +q: Nat
  for +k: H.Kit
  for +idle: {H.changed(i, q, H.hps(k)) == False{} : Bool}
  {H.use(i, q, k) == k : H.Kit}

# So no item is spent without healing or reviving a bot.
law durable_no_item_wasted:
  for +i: H.Item
  for +q: Nat
  for +k: H.Kit
  {Bool.or(H.changed(i, q, H.hps(k)), Nat.is_eq(H.stock(H.use(i, q, k)), H.stock(k))) == True{} : Bool}

# Using more items than are owned is refused.
law durable_use_needs_items:
  for +i: H.Item
  for +more: Nat
  for +k: H.Kit
  {H.use(i, 1n+Nat.add(H.stock(k), more), k) == k : H.Kit}

# Items are never made from nothing: after any history of fights, uses and rewards, the items
# held and the items spent are together no more than the items given. from is the starting grant.
law durable_items_are_funded:
  for +i: H.Item
  for +from: Nat
  for +hps: List<&2, Nat>
  for +es: List<&2, H.KitEvent>
  {H.funded(H.run(es, i, H.K{hps, from, from, 0n})) == True{} : Bool}

# Through any such history no bot goes above full health.
law durable_health_always_bounded:
  for +i: H.Item
  for +es: List<&2, H.KitEvent>
  for +k: H.Kit
  for +start: {H.bounded(k) == True{} : Bool}
  {H.bounded(H.run(es, i, k)) == True{} : Bool}

# A reward never pushes a count to the value that marks an old save with unlimited kits,
# which would reset the count to the starting grant.
law durable_count_below_old_saves:
  for +c: Nat
  {Nat.is_lt(H.add_one(c), H.sentinel()) == True{} : Bool}

# Only the first clear of an encounter gives items, it always gives a Repair Kit, and a final
# boss gives one of every item.
law durable_repeat_gives_nothing:
  for boss: Bool
  for i: H.Item
  {H.clear_reward(False{}, boss, i) == 0n : Nat}

law durable_clear_gives_repair_kit:
  for boss: Bool
  {H.clear_reward(True{}, boss, H.Repair{}) == 1n : Nat}

law durable_boss_gives_every_item:
  for i: H.Item
  {H.clear_reward(True{}, True{}, i) == 1n : Nat}

# Karma Six previews use the same pool and seed as the battle for every row.
law arena_preview_matches_battle:
  for +vary: Bool
  for +pool: List<&2, String>
  for +row: Nat
  {AR.preview(AR.resolve(vary, pool), row) == AR.battle(vary, pool, row) : AR.Selection}

law arena_disabled:
  for pool: List<&2, String>
  for row: Nat
  {AR.preview(AR.resolve(False{}, pool), row) == AR.Fallback{} : AR.Selection}

law arena_default_pool:
  {AR.resolve(True{}, []) == AR.defaults() : List<&2, String>}

law arena_custom_pool:
  for +h: String
  for +t: List<&2, String>
  {AR.resolve(True{}, Con{h, t}) == Con{h, t} : List<&2, String>}

# ---- The class wheel and combat numbers (Server/gamedata.lbl class_ring, build_hero_classes,
# fighter_combat_pairs) ----

# The server's wheel says what the game's own loading tips say about who beats whom.
law class_wheel_matches_tips:
  {CB.wheel(D.class_ring()) == CB.tips() : List<&2, CB.Edge>}

# Every class beats exactly one class and loses to exactly one.
law class_each_beats_one:
  {CB.winners(CB.wheel(D.class_ring())) == D.class_ring() : List<&2, String>}

law class_each_loses_to_one:
  {Bool.and(A.distinct(CB.losers(CB.wheel(D.class_ring()))), A.all_in(CB.losers(CB.wheel(D.class_ring())), D.class_ring())) == True{} : Bool}

law class_named_once:
  {A.distinct(D.class_ring()) == True{} : Bool}

# No two classes beat each other.
law class_advantage_is_one_way:
  {CB.one_way(CB.wheel(D.class_ring()), CB.wheel(D.class_ring())) == True{} : Bool}

# Every bot of the roster has a class of the wheel.
law class_every_bot_on_wheel:
  {A.all_in(D.class_ring(), D.roster_classes()) == True{} : Bool}

# Whatever the attack, a class advantage adds damage and a disadvantage takes some away,
# but never all of it.
law class_advantage_hits_harder:
  for +attack: Nat
  {Nat.is_lt(CB.damage(1n+attack, CB.Even{}, D.class_bonus(), D.class_penalty()), CB.damage(1n+attack, CB.Strong{}, D.class_bonus(), D.class_penalty())) == True{} : Bool}

law class_disadvantage_hits_softer:
  for +attack: Nat
  {Nat.is_lt(CB.damage(1n+attack, CB.Weak{}, D.class_bonus(), D.class_penalty()), CB.damage(1n+attack, CB.Even{}, D.class_bonus(), D.class_penalty())) == True{} : Bool}

law class_disadvantage_still_hurts:
  for +attack: Nat
  {Nat.is_ge(CB.damage(1n+attack, CB.Weak{}, D.class_bonus(), D.class_penalty()), 1n) == True{} : Bool}

# A zero in one of these switches the feature off in the client without an error, as it did
# up to launcher 1.3: each is above zero. A block stops at most the whole hit, the class bonus
# counts in full, and a critical hit is a chance: the client divides the rating by 111.
law combat_block_works:
  {CB.within(1n, D.block_proficiency(), 100n) == True{} : Bool}

law combat_class_bonus_counts_in_full:
  {D.class_power() == 100n : Nat}

law combat_crit_is_a_chance:
  {CB.within(1n, D.crit_rate(), 11100n) == True{} : Bool}

law combat_crit_adds_damage:
  {Nat.is_ge(D.crit_damage(), 1n) == True{} : Bool}

# ---- Name limits (Server/fakeserver.lbl clean_nickname; social.lbl letter_count, valid_fields) ----

# The limits count letters: rewriting a name in a script whose letters take more bytes never
# changes whether it is accepted.
law names_nick_any_script:
  for +extra: Nat
  for +xs: List<&2, N.Letter>
  {N.nick_ok(N.widen(extra, xs)) == N.nick_ok(xs) : Bool}

law names_alliance_any_script:
  for +extra: Nat
  for +creating: Bool
  for +name: List<&2, N.Letter>
  for +tag: List<&2, N.Letter>
  {N.alliance_ok(creating, N.Given{N.widen(extra, name)}, N.Given{N.widen(extra, tag)}) == N.alliance_ok(creating, N.Given{name}, N.Given{tag}) : Bool}

# A nickname of 3 to 16 letters without a separator is kept as it is.
law names_good_nick_is_kept:
  for +xs: List<&2, N.Letter>
  for +plain: {N.has_separator(xs) == False{} : Bool}
  for +fits: {N.within(3n, N.letters(xs), 16n) == True{} : Bool}
  {N.clean(xs) == xs : List<&2, N.Letter>}

# A stored nickname never holds a separator, so it cannot break the files that keep it,
# and never has more than 16 letters.
law names_stored_nick_is_safe:
  for +xs: List<&2, N.Letter>
  {N.has_separator(N.clean(xs)) == False{} : Bool}

law names_stored_nick_is_short:
  for +xs: List<&2, N.Letter>
  {Nat.is_le(N.letters(N.clean(xs)), 16n) == True{} : Bool}

# A new alliance needs a name and a tag; an edit may leave both as they are.
law names_new_alliance_needs_name:
  for tag: N.Field
  {N.alliance_ok(True{}, N.Absent{}, tag) == False{} : Bool}

law names_new_alliance_needs_tag:
  for +name: N.Field
  {N.alliance_ok(True{}, name, N.Absent{}) == False{} : Bool}

law names_edit_may_keep_both:
  {N.alliance_ok(False{}, N.Absent{}, N.Absent{}) == True{} : Bool}

# ---- Bot upgrades (Server/upgrades.lbl levelled, upgrade_hero, evolve_hero, change_counts) ----

# Experience never lowers a level and never lifts it past the cap. room: levels left below the cap.
law upgrades_level_never_drops:
  for +room: Nat
  for +l: Nat
  for +x: Nat
  {Nat.is_le(l, U.level(U.levelled(room, l, x))) == True{} : Bool}

law upgrades_level_within_cap:
  for +room: Nat
  for +l: Nat
  for +x: Nat
  {Nat.is_le(U.level(U.levelled(room, l, x)), Nat.add(l, room)) == True{} : Bool}

# All experience is accounted for: kept, spent on levels, or thrown away at the cap.
law upgrades_xp_accounted:
  for +room: Nat
  for +l: Nat
  for +x: Nat
  {U.total(U.levelled(room, l, x)) == x : Nat}

# Experience is only ever thrown away at the cap.
law upgrades_xp_lost_only_at_cap:
  for +room: Nat
  for +l: Nat
  for +x: Nat
  {Bool.or(Nat.is_eq(U.level(U.levelled(room, l, x)), Nat.add(l, room)), Nat.is_eq(U.lost(U.levelled(room, l, x)), 0n)) == True{} : Bool}

# A bot takes every level it can pay for: below the cap, what is left does not buy the next one.
law upgrades_every_level_taken:
  for +room: Nat
  for +l: Nat
  for +x: Nat
  {Bool.or(Nat.is_eq(U.level(U.levelled(room, l, x)), Nat.add(l, room)), Bool.not(U.ready(U.level(U.levelled(room, l, x)), U.xp(U.levelled(room, l, x))))) == True{} : Bool}

# After any history of Ore-13 and rank ups, paid or not, a bot is at a rank from 1 to 5 and
# a level from 1 to the cap of that rank.
law upgrades_bot_always_valid:
  for +es: List<&2, U.BotEvent>
  {U.bot_ok(U.bot_run(es, U.fresh())) == True{} : Bool}

# A rank up without the Sparks changes nothing, nor does one at the highest rank.
law upgrades_rank_up_needs_sparks:
  for +b: U.Bot
  {U.rank_up(False{}, b) == b : U.Bot}

law upgrades_rank_up_stops_at_top:
  for paid: Bool
  for +l: Nat
  for +x: Nat
  {U.rank_up(paid, U.B{5n, l, x}) == U.B{5n, l, x} : U.Bot}

# Spending more items than are held is refused and changes nothing.
law upgrades_spend_needs_items:
  for +more: Nat
  for +b: U.Bag
  {U.spend(1n+Nat.add(U.stock(b), more), b) == b : U.Bag}

# No item is made or lost: after any wins and uses, the items held and spent are exactly
# the items given. from is the starting stash.
law upgrades_items_ledger:
  for +from: Nat
  for +es: List<&2, U.BagEvent>
  {U.balanced(U.bag_run(es, U.I{from, from, 0n})) == True{} : Bool}

# A bot at the cap of the next rank is never weaker than one at the cap of this rank.
law upgrades_next_cap_never_weaker:
  for +r: Nat
  {Nat.is_le(S.factor(r, U.cap(r)), S.factor(1n+r, U.cap(1n+r))) == True{} : Bool}

# A rank up makes a bot stronger at once, and nothing a player does to a bot ever makes it weaker.
law upgrades_rank_up_is_stronger:
  for +r: Nat
  for +l: Nat
  for +x: Nat
  for +ok: {U.can_rank_up(True{}, 1n+r, l) == True{} : Bool}
  {Nat.is_lt(U.power(U.B{1n+r, l, x}), U.power(U.rank_up(True{}, U.B{1n+r, l, x}))) == True{} : Bool}

law upgrades_never_weaken:
  for +es: List<&2, U.BotEvent>
  for +b: U.Bot
  {Nat.is_le(U.power(b), U.power(U.bot_run(es, b))) == True{} : Bool}

# A bot whose level an old rank up reset is read back at least as strong as it was at the cap before.
law upgrades_old_reset_is_repaired:
  for +r: Nat
  for +l: Nat
  {Nat.is_le(S.factor(1n+r, U.cap(1n+r)), S.factor(2n+r, U.kept_level(2n+r, l))) == True{} : Bool}
