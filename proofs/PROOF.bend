import Base
import ./Arena.bend as AR
import ./LAWS.bend as L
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

def L.raid_only_forward(r):
  {==}

def L.raid_loss_keeps_progress(r):
  {==}

# is_eq(b, p) and is_eq(b, p + 1) never hold together.
law eq_next_excl:
  for +b: Nat
  for +p: Nat
  for +x: Bool
  {Bool.and(Nat.is_eq(b, p), Bool.and(x, Nat.is_eq(b, 1n+p))) == False{} : Bool}

def eq_next_excl(b, p, x):
  match b p:
    case 0n 0n:
      match x:
        case False{}:
          {==}
        case True{}:
          {==}
    case 0n 1n+q:
      {==}
    case 1n+c 0n:
      {==}
    case 1n+c 1n+q:
      eq_next_excl(c, q, x)

def L.raid_pending_blocks_step(r):
  match r:
    case R.Raid{count, pos, beaten}:
      match pos:
        case 0n:
          {==}
        case 1n+p:
          match p:
            case 0n:
              eq_next_excl(beaten, 0n, Nat.is_lt(1n, count))
            case 1n+(+q):
              eq_next_excl(beaten, 1n+q, Nat.is_lt(2n+q, count))

law min_le_r:
  for +a: Nat
  for +b: Nat
  {Nat.is_le(Nat.min(a, b), b) == True{} : Bool}

def min_le_r(a, b):
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      {==}
    case 1n+p 0n:
      {==}
    case 1n+p 1n+q:
      min_le_r(p, q)

law max_zero:
  for +a: Nat
  {a == Nat.max(a, 0n) : Nat}

def max_zero(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      {==}

# A clamped health is never above full.
law health_le_full:
  for +v: Nat
  {Nat.is_le(R.health(v), 100n) == True{} : Bool}

def health_le_full(v):
  match v:
    case 0n:
      {==}
    case 1n+(+m):
      %max_zero(Nat.min(m, 99n)) : {Nat.is_le(1n+_, 100n) == True{} : Bool}
      min_le_r(m, 99n)

def L.raid_hero_health_bounded(won, my):
  match won:
    case False{}:
      {==}
    case True{}:
      health_le_full(my)

def L.raid_defender_health_bounded(won, their):
  match won:
    case True{}:
      {==}
    case False{}:
      health_le_full(their)

def L.raid_winner_stands(my):
  match my:
    case 0n:
      {==}
    case 1n+0n:
      {==}
    case 1n+1n+(+k):
      %max_zero(Nat.min(1n+k, 99n)) : {Nat.is_ge(1n+_, 1n) == True{} : Bool}
      {==}

# ---- raid_always_ok: the state invariant survives every event ----

law imp_refl:
  for +x: Bool
  {WK.imp(x, x) == True{} : Bool}

def imp_refl(x):
  match x:
    case False{}:
      {==}
    case True{}:
      {==}

def bdisc(b: Bool) -> Type:
  match b:
    case False{}:
      Unit
    case True{}:
      Empty

law ft_absurd:
  for +e: {False{} == True{} : Bool}
  Empty

def ft_absurd(e):
  %e : bdisc(_)
  Unit{}

law ex_falso:
  for -G: Type
  for +e: Empty
  G

def ex_falso(G, e):
  match e:

law imp_trans:
  for +x: Bool
  for +y: Bool
  for +z: Bool
  for +xy: {WK.imp(x, y) == True{} : Bool}
  for +yz: {WK.imp(y, z) == True{} : Bool}
  {WK.imp(x, z) == True{} : Bool}

def imp_trans(x, y, z, xy, yz):
  match x y:
    case False{} _:
      {==}
    case True{} False{}:
      ex_falso({WK.imp(True{}, z) == True{} : Bool}, ft_absurd(xy))
    case True{} True{}:
      yz

law and_false_r:
  for +x: Bool
  {False{} == Bool.and(x, False{}) : Bool}

def and_false_r(x):
  match x:
    case False{}:
      {==}
    case True{}:
      {==}

# A step from a valid state where the attacker may advance lands in a valid state.
law step_core:
  for +c: Nat
  for +p: Nat
  for +b: Nat
  {WK.imp(Bool.and(R.can_advance(R.Raid{c, p, b}), R.ok(R.Raid{c, p, b})), R.ok(R.Raid{c, 1n+p, b})) == True{} : Bool}

def step_core(c, p, b):
  match c p b:
    case 0n 0n _:
      {==}
    case 0n 1n+q _:
      {==}
    case 1n+0n 0n 0n:
      {==}
    case 1n+1n+e 0n 0n:
      {==}
    case 1n+d 0n 1n+a:
      {==}
    case 1n+(+d) 1n+(+q) 0n:
      %and_false_r(Nat.is_lt(q, d)) : {WK.imp(Bool.and(_, R.ok(R.Raid{1n+d, 1n+q, 0n})), R.ok(R.Raid{1n+d, 2n+q, 0n})) == True{} : Bool}
      {==}
    case 1n+d 1n+q 1n+a:
      step_core(d, q, a)

law le_refl:
  for +p: Nat
  {True{} == Nat.is_le(p, p) : Bool}

def le_refl(p):
  match p:
    case 0n:
      {==}
    case 1n+q:
      le_refl(q)

law le_succ:
  for +p: Nat
  {True{} == Nat.is_le(p, 1n+p) : Bool}

def le_succ(p):
  match p:
    case 0n:
      {==}
    case 1n+q:
      le_succ(q)

law imp_and3:
  for +x: Bool
  for +y: Bool
  for +z: Bool
  {WK.imp(Bool.and(Bool.and(x, y), z), z) == True{} : Bool}

def imp_and3(x, y, z):
  match x y z:
    case False{} _ _:
      {==}
    case True{} False{} _:
      {==}
    case True{} True{} False{}:
      {==}
    case True{} True{} True{}:
      {==}

# A fight from a valid state lands in a valid state, won or lost.
law fight_ok:
  for +c: Nat
  for +p: Nat
  for +b: Nat
  for +k: Bool
  {WK.imp(R.ok(R.Raid{c, p, b}), R.ok(R.beat_if(k, R.Raid{c, p, b}))) == True{} : Bool}

def fight_ok(c, p, b, k):
  match k:
    case False{}:
      imp_refl(R.ok(R.Raid{c, p, b}))
    case True{}:
      %le_refl(p) : {WK.imp(R.ok(R.Raid{c, p, b}), Bool.and(Bool.and(_, Nat.is_le(p, 1n+p)), Nat.is_le(p, c))) == True{} : Bool}
      %le_succ(p) : {WK.imp(R.ok(R.Raid{c, p, b}), Bool.and(Bool.and(True{}, _), Nat.is_le(p, c))) == True{} : Bool}
      imp_and3(Nat.is_le(b, p), Nat.is_le(p, 1n+b), Nat.is_le(p, c))

law adv_ok:
  for +c: Nat
  for +p: Nat
  for +b: Nat
  for +k: Bool
  for +h: {WK.imp(k, R.can_advance(R.Raid{c, p, b})) == True{} : Bool}
  {WK.imp(R.ok(R.Raid{c, p, b}), R.ok(R.advance_if(k, R.Raid{c, p, b}))) == True{} : Bool}

def adv_ok(c, p, b, k, h):
  match k:
    case False{}:
      imp_refl(R.ok(R.Raid{c, p, b}))
    case True{}:
      %h : {WK.imp(Bool.and(_, R.ok(R.Raid{c, p, b})), R.ok(R.Raid{c, 1n+p, b})) == True{} : Bool}
      step_core(c, p, b)

law apply_ok:
  for +e: R.RaidEvent
  for +r: R.Raid
  {WK.imp(R.ok(r), R.ok(R.apply(e, r))) == True{} : Bool}

def apply_ok(e, r):
  match e r:
    case R.Step{False{}} _:
      imp_refl(R.ok(r))
    case R.Step{True{}} R.Raid{+c, +p, +b}:
      adv_ok(c, p, b, R.can_advance(R.Raid{c, p, b}), imp_refl(R.can_advance(R.Raid{c, p, b})))
    case R.Fight{False{}} _:
      imp_refl(R.ok(r))
    case R.Fight{True{}} R.Raid{+c, +p, +b}:
      fight_ok(c, p, b, R.fight_pending(R.Raid{c, p, b}))

law run_ok:
  for +es: List<&2, R.RaidEvent>
  for +r: R.Raid
  {WK.imp(R.ok(r), R.ok(R.run(es, r))) == True{} : Bool}

def run_ok(es, r):
  match es:
    case Nil{}:
      imp_refl(R.ok(r))
    case Con{+e, +rest}:
      imp_trans(R.ok(r), R.ok(R.apply(e, r)), R.ok(R.run(rest, R.apply(e, r))), apply_ok(e, r), run_ok(rest, R.apply(e, r)))

def L.raid_always_ok(count, es):
  match count:
    case 0n:
      run_ok(es, R.start(0n))
    case 1n+k:
      run_ok(es, R.start(1n+k))

def L.board_server_agrees_with_client(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

def L.board_links_are_steps(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

def L.board_all_reachable(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

def L.board_walkable_count(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

# ---- Ability assignment ----

law and_l:
  for +x: Bool
  for -y: Bool
  for +h: {Bool.and(x, y) == True{} : Bool}
  {x == True{} : Bool}

def and_l(x, y, h):
  match x:
    case False{}:
      h
    case True{}:
      {==}

law and_r:
  for +x: Bool
  for -y: Bool
  for +h: {Bool.and(x, y) == True{} : Bool}
  {y == True{} : Bool}

def and_r(x, y, h):
  match x:
    case False{}:
      ex_falso({y == True{} : Bool}, ft_absurd(h))
    case True{}:
      h

law pick_ok:
  for +c: Bool
  for +a: List<&2, String>
  for +b: List<&2, String>
  for +ha: {A.kit_ok(D.catalog(), a) == True{} : Bool}
  for +hb: {A.kit_ok(D.catalog(), b) == True{} : Bool}
  {A.kit_ok(D.catalog(), A.pick(c, a, b)) == True{} : Bool}

def pick_ok(c, a, b, ha, hb):
  match c:
    case True{}:
      ha
    case False{}:
      hb

# Whatever bot is looked up, its kit satisfies kit_ok when every branch of the table does.
law lookup_ok:
  for +table: List<&2, A.Kit>
  for +bid: String
  for +h: {A.table_ok(D.catalog(), table) == True{} : Bool}
  {A.kit_ok(D.catalog(), A.lookup(table, bid)) == True{} : Bool}

def lookup_ok(table, bid, h):
  match table:
    case Nil{}:
      {==}
    case Con{A.Kit{+k, +abilities}, +rest}:
      pick_ok(String.eq(k, bid), abilities, A.lookup(rest, bid), and_l(A.kit_ok(D.catalog(), abilities), A.table_ok(D.catalog(), rest), h), lookup_ok(rest, bid, and_r(A.kit_ok(D.catalog(), abilities), A.table_ok(D.catalog(), rest), h)))

# The shipped table passes, checked by computation over the generated data.
law kit_holds:
  for +bid: String
  {A.kit_ok(D.catalog(), L.kit(bid)) == True{} : Bool}

def kit_holds(bid):
  lookup_ok(D.kits(), bid, {==})

def L.abilities_exist(bid):
  and_l(A.all_known(D.catalog(), L.kit(bid)), A.distinct(L.kit(bid)), and_l(Bool.and(A.all_known(D.catalog(), L.kit(bid)), A.distinct(L.kit(bid))), A.all_sound(D.catalog(), L.kit(bid)), kit_holds(bid)))

def L.abilities_distinct(bid):
  and_r(A.all_known(D.catalog(), L.kit(bid)), A.distinct(L.kit(bid)), and_l(Bool.and(A.all_known(D.catalog(), L.kit(bid)), A.distinct(L.kit(bid))), A.all_sound(D.catalog(), L.kit(bid)), kit_holds(bid)))

def L.abilities_coherent(bid):
  and_r(Bool.and(A.all_known(D.catalog(), L.kit(bid)), A.distinct(L.kit(bid))), A.all_sound(D.catalog(), L.kit(bid)), kit_holds(bid))

law pick_carded:
  for +c: Bool
  for +a: List<&2, String>
  for +b: List<&2, String>
  for +ha: {A.all_carded(D.mags(), D.cards(), a) == True{} : Bool}
  for +hb: {A.all_carded(D.mags(), D.cards(), b) == True{} : Bool}
  {A.all_carded(D.mags(), D.cards(), A.pick(c, a, b)) == True{} : Bool}

def pick_carded(c, a, b, ha, hb):
  match c:
    case True{}:
      ha
    case False{}:
      hb

# Whatever bot is looked up, its kit is carded when every branch of the table is.
law lookup_carded:
  for +table: List<&2, A.Kit>
  for +bid: String
  for +h: {A.cards_table_ok(D.mags(), D.cards(), table) == True{} : Bool}
  {A.all_carded(D.mags(), D.cards(), A.lookup(table, bid)) == True{} : Bool}

def lookup_carded(table, bid, h):
  match table:
    case Nil{}:
      {==}
    case Con{A.Kit{+k, +abilities}, +rest}:
      pick_carded(String.eq(k, bid), abilities, A.lookup(rest, bid), and_l(A.all_carded(D.mags(), D.cards(), abilities), A.cards_table_ok(D.mags(), D.cards(), rest), h), lookup_carded(rest, bid, and_r(A.all_carded(D.mags(), D.cards(), abilities), A.cards_table_ok(D.mags(), D.cards(), rest), h)))

def L.abilities_carded(bid):
  lookup_carded(D.kits(), bid, {==})

def L.kits_name_roster_bots():
  {==}

def L.kits_name_each_bot_once():
  {==}

law pick_verified:
  for +c: Bool
  for +a: List<&2, String>
  for +b: List<&2, String>
  for +ha: {C.all_verified(D.catalog(), D.verified(), a) == True{} : Bool}
  for +hb: {C.all_verified(D.catalog(), D.verified(), b) == True{} : Bool}
  {C.all_verified(D.catalog(), D.verified(), A.pick(c, a, b)) == True{} : Bool}

def pick_verified(c, a, b, ha, hb):
  match c:
    case True{}:
      ha
    case False{}:
      hb

# Whatever bot is looked up, its kit is verified when every branch of the table is.
law lookup_verified:
  for +table: List<&2, A.Kit>
  for +bid: String
  for +h: {C.verified_table(D.catalog(), D.verified(), table) == True{} : Bool}
  {C.all_verified(D.catalog(), D.verified(), A.lookup(table, bid)) == True{} : Bool}

def lookup_verified(table, bid, h):
  match table:
    case Nil{}:
      {==}
    case Con{A.Kit{+k, +abilities}, +rest}:
      pick_verified(String.eq(k, bid), abilities, A.lookup(rest, bid), and_l(C.all_verified(D.catalog(), D.verified(), abilities), C.verified_table(D.catalog(), D.verified(), rest), h), lookup_verified(rest, bid, and_r(C.all_verified(D.catalog(), D.verified(), abilities), C.verified_table(D.catalog(), D.verified(), rest), h)))

def L.kits_carry_verified_effects(bid):
  lookup_verified(D.kits(), bid, {==})

def L.campaign_off_ships_kits(bid):
  {==}

# Whatever the two switches read, a bot that is not the probe bot carries nothing while a
# batch is active.
law stray_empty:
  for +c1: Bool
  for +c2: Bool
  for +k: List<&2, String>
  for +p: List<&2, String>
  {A.pick(c1, [], A.pick(c2, [], A.pick(c1, k, A.pick(c2, p, [])))) == [] : List<&2, String>}

def stray_empty(c1, c2, k, p):
  match c1 c2:
    case True{} _:
      {==}
    case False{} True{}:
      {==}
    case False{} False{}:
      {==}

def L.campaign_only_the_probe_bot(active, bid):
  stray_empty(String.eq(active, ""), String.eq(bid, D.campaign_bot()), A.lookup(D.kits(), bid), C.probe_ids(C.probes_named(D.batches(), active)))

def L.campaign_active_is_a_batch():
  {==}

def L.campaign_bot_on_roster():
  {==}

def L.batches_vary_one_axis():
  {==}

def L.batches_isolate_interfering():
  {==}

def L.batches_fit_a_fight():
  {==}

def L.batches_add_new_rows():
  {==}

def L.batches_named_once():
  {==}

def L.batches_sound():
  {==}

# ---- The story walk ----

def L.walk_open_fight_blocks_moves(b, n, s, c, cl, left):
  {==}

law imp_intro:
  for +x: Bool
  for -y: Bool
  for f: {x == True{} : Bool} -> {y == True{} : Bool}
  {WK.imp(x, y) == True{} : Bool}

def imp_intro(x, y, f):
  match x:
    case False{}:
      {==}
    case True{}:
      f({==})

law imp_elim:
  for +x: Bool
  for -y: Bool
  for +h: {WK.imp(x, y) == True{} : Bool}
  for +hx: {x == True{} : Bool}
  {y == True{} : Bool}

def imp_elim(x, y, h, hx):
  match x:
    case False{}:
      ex_falso({y == True{} : Bool}, ft_absurd(hx))
    case True{}:
      h

law or_intro_l:
  for +x: Bool
  for -y: Bool
  for +hx: {x == True{} : Bool}
  {Bool.or(x, y) == True{} : Bool}

def or_intro_l(x, y, hx):
  match x:
    case False{}:
      ex_falso({Bool.or(False{}, y) == True{} : Bool}, ft_absurd(hx))
    case True{}:
      {==}

law or_intro_r:
  for +x: Bool
  for -y: Bool
  for +hy: {y == True{} : Bool}
  {Bool.or(x, y) == True{} : Bool}

def or_intro_r(x, y, hy):
  match x:
    case False{}:
      hy
    case True{}:
      {==}

law imp_or_mono:
  for +a: Bool
  for -x: Bool
  for -y: Bool
  for +h: {WK.imp(x, y) == True{} : Bool}
  {WK.imp(Bool.or(a, x), Bool.or(a, y)) == True{} : Bool}

def imp_or_mono(a, x, y, h):
  match a:
    case True{}:
      {==}
    case False{}:
      h

law imp_or_elim:
  for +x: Bool
  for -y: Bool
  for -z: Bool
  for +hx: {WK.imp(x, z) == True{} : Bool}
  for +hy: {WK.imp(y, z) == True{} : Bool}
  {WK.imp(Bool.or(x, y), z) == True{} : Bool}

def imp_or_elim(x, y, z, hx, hy):
  match x:
    case False{}:
      hy
    case True{}:
      hx

law nat_eq_refl:
  for +a: Nat
  {Nat.is_eq(a, a) == True{} : Bool}

def nat_eq_refl(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      nat_eq_refl(p)

law nat_eq_sound:
  for +a: Nat
  for +b: Nat
  for +h: {Nat.is_eq(a, b) == True{} : Bool}
  {a == b : Nat}

def nat_eq_sound(a, b, h):
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      ex_falso({0n == 1n+q : Nat}, ft_absurd(h))
    case 1n+p 0n:
      ex_falso({1n+p == 0n : Nat}, ft_absurd(h))
    case 1n+(+p) 1n+(+q):
      %nat_eq_sound(p, q, h) : {1n+p == 1n+_ : Nat}
      {==}

law pos_eq_refl:
  for +p: B.Pos
  {B.Pos.eq(p, p) == True{} : Bool}

def pos_eq_refl(p):
  match p:
    case B.P{+x, +y}:
      %Equal.sym(Bool, Nat.is_eq(x, x), True{}, nat_eq_refl(x)) : {Bool.and(_, Nat.is_eq(y, y)) == True{} : Bool}
      nat_eq_refl(y)

law pos_eq_sound:
  for +a: B.Pos
  for +b: B.Pos
  for +h: {B.Pos.eq(a, b) == True{} : Bool}
  {a == b : B.Pos}

def pos_eq_sound(a, b, h):
  match a b:
    case B.P{+ax, +ay} B.P{+bx, +by}:
      %nat_eq_sound(ax, bx, and_l(Nat.is_eq(ax, bx), Nat.is_eq(ay, by), h)) : {B.P{ax, ay} == B.P{_, by} : B.Pos}
      %nat_eq_sound(ay, by, and_r(Nat.is_eq(ax, bx), Nat.is_eq(ay, by), h)) : {B.P{ax, ay} == B.P{ax, _} : B.Pos}
      {==}

law has_append_self:
  for +cl: List<&2, B.Pos>
  for +s: B.Pos
  {B.has(List.append(&2, B.Pos, cl, [s]), s) == True{} : Bool}

def has_append_self(cl, s):
  match cl:
    case Nil{}:
      or_intro_l(B.Pos.eq(s, s), False{}, pos_eq_refl(s))
    case Con{+h, +t}:
      or_intro_r(B.Pos.eq(h, s), B.has(List.append(&2, B.Pos, t, [s]), s), has_append_self(t, s))

law has_append_mono:
  for +cl: List<&2, B.Pos>
  for +s: B.Pos
  for +n: B.Pos
  {WK.imp(B.has(cl, n), B.has(List.append(&2, B.Pos, cl, [s]), n)) == True{} : Bool}

def has_append_mono(cl, s, n):
  match cl:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      imp_or_mono(B.Pos.eq(h, n), B.has(t, n), B.has(List.append(&2, B.Pos, t, [s]), n), has_append_mono(t, s, n))

law keep_or_add_mono:
  for +k: Bool
  for +s: B.Pos
  for +cl: List<&2, B.Pos>
  for +n: B.Pos
  {WK.imp(B.has(cl, n), B.has(WK.keep_or_add(k, s, cl), n)) == True{} : Bool}

def keep_or_add_mono(k, s, cl, n):
  match k:
    case True{}:
      imp_refl(B.has(cl, n))
    case False{}:
      has_append_mono(cl, s, n)

law keep_or_add_self:
  for +k: Bool
  for +s: B.Pos
  for +cl: List<&2, B.Pos>
  for +e: {k == B.has(cl, s) : Bool}
  {B.has(WK.keep_or_add(k, s, cl), s) == True{} : Bool}

def keep_or_add_self(k, s, cl, e):
  match k:
    case True{}:
      Equal.sym(Bool, True{}, B.has(cl, s), e)
    case False{}:
      has_append_self(cl, s)

# The state after arriving is valid once the arrival flag implies the tile is cleared.
law arrive_bool:
  for +en: Bool
  for +h: Bool
  for +r: Bool
  for +hr: {WK.imp(r, h) == True{} : Bool}
  {Bool.and(WK.imp(Bool.and(en, Bool.not(h)), Bool.and(en, Bool.not(r))), WK.imp(r, h)) == True{} : Bool}

def arrive_bool(en, h, r, hr):
  match en h r:
    case False{} False{} False{}:
      {==}
    case False{} False{} True{}:
      hr
    case False{} True{} _:
      match r:
        case False{}:
          {==}
        case True{}:
          {==}
    case True{} False{} False{}:
      {==}
    case True{} False{} True{}:
      ex_falso({Bool.and(WK.imp(True{}, False{}), WK.imp(True{}, False{})) == True{} : Bool}, ft_absurd(hr))
    case True{} True{} False{}:
      {==}
    case True{} True{} True{}:
      {==}

# Re-entering a completed tile: it was cleared, so it stays cleared.
law revisit_cleared:
  for +b: B.Board
  for +n: B.Pos
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +hc: {WK.imp(c, B.has(cl, s)) == True{} : Bool}
  for +h2: {Bool.and(c, B.Pos.eq(n, s)) == True{} : Bool}
  {B.has(WK.cleared_with_start(b, s, cl), n) == True{} : Bool}

def revisit_cleared(b, n, s, c, cl, hc, h2):
  %Equal.sym(B.Pos, n, s, pos_eq_sound(n, s, and_r(c, B.Pos.eq(n, s), h2))) : {B.has(WK.cleared_with_start(b, s, cl), _) == True{} : Bool}
  imp_elim(B.has(cl, s), B.has(WK.cleared_with_start(b, s, cl), s), keep_or_add_mono(Bool.or(WK.encounter(b, s), B.has(cl, s)), s, cl, s), imp_elim(c, B.has(cl, s), hc, and_l(c, B.Pos.eq(n, s), h2)))

law arrive_ok:
  for +b: B.Board
  for +n: B.Pos
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +left: List<&2, B.Pos>
  for +hpre: {WK.ok(b, WK.W{s, False{}, c, cl, left}) == True{} : Bool}
  {WK.ok(b, WK.moved(True{}, b, n, WK.W{s, False{}, c, cl, left})) == True{} : Bool}

def arrive_ok(b, n, s, c, cl, left, hpre):
  arrive_bool(WK.encounter(b, n), B.has(WK.cleared_with_start(b, s, cl), n), Bool.or(B.has(cl, n), Bool.and(c, B.Pos.eq(n, s))), imp_or_elim(B.has(cl, n), Bool.and(c, B.Pos.eq(n, s)), B.has(WK.cleared_with_start(b, s, cl), n), keep_or_add_mono(Bool.or(WK.encounter(b, s), B.has(cl, s)), s, cl, n), imp_intro(Bool.and(c, B.Pos.eq(n, s)), B.has(WK.cleared_with_start(b, s, cl), n), h2 => revisit_cleared(b, n, s, c, cl, and_r(WK.imp(Bool.and(WK.encounter(b, s), Bool.not(B.has(cl, s))), False{}), WK.imp(c, B.has(cl, s)), hpre), h2))))

law moved_ok:
  for +k: Bool
  for +b: B.Board
  for +n: B.Pos
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +left: List<&2, B.Pos>
  {WK.imp(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.ok(b, WK.moved(k, b, n, WK.W{s, False{}, c, cl, left}))) == True{} : Bool}

def moved_ok(k, b, n, s, c, cl, left):
  match k:
    case False{}:
      imp_refl(WK.ok(b, WK.W{s, False{}, c, cl, left}))
    case True{}:
      imp_intro(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.ok(b, WK.moved(True{}, b, n, WK.W{s, False{}, c, cl, left})), hpre => arrive_ok(b, n, s, c, cl, left, hpre))

law win_bool:
  for +x: Bool
  for +e: Bool
  {WK.imp(x, WK.ok_parts(e, True{}, False{}, True{})) == True{} : Bool}

def win_bool(x, e):
  match x e:
    case False{} _:
      {==}
    case True{} False{}:
      {==}
    case True{} True{}:
      {==}

law win_ok:
  for +b: B.Board
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +left: List<&2, B.Pos>
  {WK.imp(WK.ok(b, WK.W{s, True{}, c, cl, left}), WK.ok(b, WK.win(WK.W{s, True{}, c, cl, left}))) == True{} : Bool}

def win_ok(b, s, c, cl, left):
  %Equal.sym(Bool, B.has(WK.keep_or_add(B.has(cl, s), s, cl), s), True{}, keep_or_add_self(B.has(cl, s), s, cl, {==})) : {WK.imp(WK.ok(b, WK.W{s, True{}, c, cl, left}), WK.ok_parts(WK.encounter(b, s), _, False{}, True{})) == True{} : Bool}
  win_bool(WK.ok(b, WK.W{s, True{}, c, cl, left}), WK.encounter(b, s))

law walk_apply_ok:
  for +b: B.Board
  for +e: WK.WalkEvent
  for +w: WK.Walk
  {WK.imp(WK.ok(b, w), WK.ok(b, WK.apply(b, e, w))) == True{} : Bool}

def walk_apply_ok(b, e, w):
  match e w:
    case WK.Go{+n} WK.W{+s, True{}, +c, +cl, +left}:
      imp_refl(WK.ok(b, WK.W{s, True{}, c, cl, left}))
    case WK.Go{+n} WK.W{+s, False{}, +c, +cl, +left}:
      moved_ok(B.server_accepts(b, s, n), b, n, s, c, cl, left)
    case WK.Victory{} WK.W{+s, False{}, +c, +cl, +left}:
      imp_refl(WK.ok(b, WK.W{s, False{}, c, cl, left}))
    case WK.Victory{} WK.W{+s, True{}, +c, +cl, +left}:
      win_ok(b, s, c, cl, left)
    case WK.Defeat{} _:
      imp_refl(WK.ok(b, w))

law walk_run_ok:
  for +es: List<&2, WK.WalkEvent>
  for +b: B.Board
  for +w: WK.Walk
  {WK.imp(WK.ok(b, w), WK.ok(b, WK.run(es, b, w))) == True{} : Bool}

def walk_run_ok(es, b, w):
  match es:
    case Nil{}:
      imp_refl(WK.ok(b, w))
    case Con{+e, +rest}:
      imp_trans(WK.ok(b, w), WK.ok(b, WK.apply(b, e, w)), WK.ok(b, WK.run(rest, b, WK.apply(b, e, w))), walk_apply_ok(b, e, w), walk_run_ok(rest, b, WK.apply(b, e, w)))

law walk_start_ok:
  for +b: B.Board
  {WK.ok(b, WK.start(b)) == True{} : Bool}

def walk_start_ok(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

law and_tt:
  for +x: Bool
  for +y: Bool
  for +hx: {x == True{} : Bool}
  for +hy: {y == True{} : Bool}
  {Bool.and(x, y) == True{} : Bool}

def and_tt(x, y, hx, hy):
  match x:
    case False{}:
      ex_falso({Bool.and(False{}, y) == True{} : Bool}, ft_absurd(hx))
    case True{}:
      hy

law imp_and_r:
  for +x: Bool
  for +y: Bool
  {WK.imp(Bool.and(x, y), y) == True{} : Bool}

def imp_and_r(x, y):
  match x y:
    case False{} _:
      {==}
    case True{} False{}:
      {==}
    case True{} True{}:
      {==}

law imp_and_both:
  for +x: Bool
  for +y: Bool
  for +x2: Bool
  for +y2: Bool
  for +hx: {WK.imp(x, x2) == True{} : Bool}
  for +hy: {WK.imp(Bool.and(x, y), y2) == True{} : Bool}
  {WK.imp(Bool.and(x, y), Bool.and(x2, y2)) == True{} : Bool}

def imp_and_both(x, y, x2, y2, hx, hy):
  match x y:
    case False{} _:
      {==}
    case True{} False{}:
      {==}
    case True{} True{}:
      and_tt(x2, y2, hx, hy)

law imp_imp_mono:
  for +e: Bool
  for +h: Bool
  for +h2: Bool
  for +hh: {WK.imp(h, h2) == True{} : Bool}
  {WK.imp(WK.imp(e, h), WK.imp(e, h2)) == True{} : Bool}

def imp_imp_mono(e, h, h2, hh):
  match e:
    case False{}:
      {==}
    case True{}:
      hh

law imp_pair:
  for +x: Bool
  for +y: Bool
  for +x2: Bool
  for +y2: Bool
  for +hx: {WK.imp(x, x2) == True{} : Bool}
  for +hy: {WK.imp(y, y2) == True{} : Bool}
  {WK.imp(Bool.and(x, y), Bool.and(x2, y2)) == True{} : Bool}

def imp_pair(x, y, x2, y2, hx, hy):
  match x y:
    case False{} _:
      {==}
    case True{} False{}:
      {==}
    case True{} True{}:
      and_tt(x2, y2, hx, hy)

law open_or_cleared:
  for +e: Bool
  for +h: Bool
  for +k: {WK.imp(Bool.and(e, Bool.not(h)), False{}) == True{} : Bool}
  {WK.imp(e, h) == True{} : Bool}

def open_or_cleared(e, h, k):
  match e h:
    case False{} _:
      {==}
    case True{} False{}:
      ex_falso({WK.imp(True{}, False{}) == True{} : Bool}, ft_absurd(k))
    case True{} True{}:
      {==}

# Clearing more tiles keeps every walked-off encounter cleared.
law all_ok_mono:
  for +b: B.Board
  for +ps: List<&2, B.Pos>
  for +cl: List<&2, B.Pos>
  for +k: Bool
  for +s: B.Pos
  {WK.imp(WK.all_ok(b, ps, cl), WK.all_ok(b, ps, WK.keep_or_add(k, s, cl))) == True{} : Bool}

def all_ok_mono(b, ps, cl, k, s):
  match ps:
    case Nil{}:
      {==}
    case Con{+p, +rest}:
      imp_pair(WK.imp(WK.encounter(b, p), B.has(cl, p)), WK.all_ok(b, rest, cl), WK.imp(WK.encounter(b, p), B.has(WK.keep_or_add(k, s, cl), p)), WK.all_ok(b, rest, WK.keep_or_add(k, s, cl)), imp_imp_mono(WK.encounter(b, p), B.has(cl, p), B.has(WK.keep_or_add(k, s, cl), p), keep_or_add_mono(k, s, cl, p)), all_ok_mono(b, rest, cl, k, s))

law all_ok_append:
  for +b: B.Board
  for +ps: List<&2, B.Pos>
  for +cl: List<&2, B.Pos>
  for +s: B.Pos
  for +h1: {WK.all_ok(b, ps, cl) == True{} : Bool}
  for +h2: {WK.imp(WK.encounter(b, s), B.has(cl, s)) == True{} : Bool}
  {WK.all_ok(b, List.append(&2, B.Pos, ps, [s]), cl) == True{} : Bool}

def all_ok_append(b, ps, cl, s, h1, h2):
  match ps:
    case Nil{}:
      and_tt(WK.imp(WK.encounter(b, s), B.has(cl, s)), True{}, h2, {==})
    case Con{+p, +rest}:
      and_tt(WK.imp(WK.encounter(b, p), B.has(cl, p)), WK.all_ok(b, List.append(&2, B.Pos, rest, [s]), cl), and_l(WK.imp(WK.encounter(b, p), B.has(cl, p)), WK.all_ok(b, rest, cl), h1), all_ok_append(b, rest, cl, s, and_r(WK.imp(WK.encounter(b, p), B.has(cl, p)), WK.all_ok(b, rest, cl), h1), h2))

# Walking off a tile: no fight is open there, so if it holds an encounter it is cleared.
law left_move_ok:
  for +b: B.Board
  for +n: B.Pos
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +left: List<&2, B.Pos>
  for +h: {WK.inv(b, WK.W{s, False{}, c, cl, left}) == True{} : Bool}
  {WK.left_ok(b, WK.moved(True{}, b, n, WK.W{s, False{}, c, cl, left})) == True{} : Bool}

def left_move_ok(b, n, s, c, cl, left, h):
  all_ok_append(b, left, WK.cleared_with_start(b, s, cl), s, imp_elim(WK.all_ok(b, left, cl), WK.all_ok(b, left, WK.cleared_with_start(b, s, cl)), all_ok_mono(b, left, cl, Bool.or(WK.encounter(b, s), B.has(cl, s)), s), and_r(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.W{s, False{}, c, cl, left}), h)), imp_trans(WK.encounter(b, s), B.has(cl, s), B.has(WK.cleared_with_start(b, s, cl), s), open_or_cleared(WK.encounter(b, s), B.has(cl, s), and_l(WK.imp(Bool.and(WK.encounter(b, s), Bool.not(B.has(cl, s))), False{}), WK.imp(c, B.has(cl, s)), and_l(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.W{s, False{}, c, cl, left}), h))), keep_or_add_mono(Bool.or(WK.encounter(b, s), B.has(cl, s)), s, cl, s)))

law left_moved:
  for +k: Bool
  for +b: B.Board
  for +n: B.Pos
  for +s: B.Pos
  for +c: Bool
  for +cl: List<&2, B.Pos>
  for +left: List<&2, B.Pos>
  {WK.imp(WK.inv(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.moved(k, b, n, WK.W{s, False{}, c, cl, left}))) == True{} : Bool}

def left_moved(k, b, n, s, c, cl, left):
  match k:
    case False{}:
      imp_and_r(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.W{s, False{}, c, cl, left}))
    case True{}:
      imp_intro(WK.inv(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.moved(True{}, b, n, WK.W{s, False{}, c, cl, left})), h => left_move_ok(b, n, s, c, cl, left, h))

law walk_left_apply:
  for +b: B.Board
  for +e: WK.WalkEvent
  for +w: WK.Walk
  {WK.imp(WK.inv(b, w), WK.left_ok(b, WK.apply(b, e, w))) == True{} : Bool}

def walk_left_apply(b, e, w):
  match e w:
    case WK.Go{+n} WK.W{+s, True{}, +c, +cl, +left}:
      imp_and_r(WK.ok(b, WK.W{s, True{}, c, cl, left}), WK.left_ok(b, WK.W{s, True{}, c, cl, left}))
    case WK.Go{+n} WK.W{+s, False{}, +c, +cl, +left}:
      left_moved(B.server_accepts(b, s, n), b, n, s, c, cl, left)
    case WK.Victory{} WK.W{+s, False{}, +c, +cl, +left}:
      imp_and_r(WK.ok(b, WK.W{s, False{}, c, cl, left}), WK.left_ok(b, WK.W{s, False{}, c, cl, left}))
    case WK.Victory{} WK.W{+s, True{}, +c, +cl, +left}:
      imp_trans(WK.inv(b, WK.W{s, True{}, c, cl, left}), WK.all_ok(b, left, cl), WK.all_ok(b, left, WK.keep_or_add(B.has(cl, s), s, cl)), imp_and_r(WK.ok(b, WK.W{s, True{}, c, cl, left}), WK.left_ok(b, WK.W{s, True{}, c, cl, left})), all_ok_mono(b, left, cl, B.has(cl, s), s))
    case WK.Defeat{} _:
      imp_and_r(WK.ok(b, w), WK.left_ok(b, w))

law walk_inv_apply:
  for +b: B.Board
  for +e: WK.WalkEvent
  for +w: WK.Walk
  {WK.imp(WK.inv(b, w), WK.inv(b, WK.apply(b, e, w))) == True{} : Bool}

def walk_inv_apply(b, e, w):
  imp_and_both(WK.ok(b, w), WK.left_ok(b, w), WK.ok(b, WK.apply(b, e, w)), WK.left_ok(b, WK.apply(b, e, w)), imp_trans(WK.ok(b, w), WK.ok(b, w), WK.ok(b, WK.apply(b, e, w)), imp_refl(WK.ok(b, w)), walk_apply_ok(b, e, w)), walk_left_apply(b, e, w))

law walk_inv_run:
  for +es: List<&2, WK.WalkEvent>
  for +b: B.Board
  for +w: WK.Walk
  {WK.imp(WK.inv(b, w), WK.inv(b, WK.run(es, b, w))) == True{} : Bool}

def walk_inv_run(es, b, w):
  match es:
    case Nil{}:
      imp_refl(WK.inv(b, w))
    case Con{+e, +rest}:
      imp_trans(WK.inv(b, w), WK.inv(b, WK.apply(b, e, w)), WK.inv(b, WK.run(rest, b, WK.apply(b, e, w))), walk_inv_apply(b, e, w), walk_inv_run(rest, b, WK.apply(b, e, w)))

law walk_start_inv:
  for +b: B.Board
  {WK.inv(b, WK.start(b)) == True{} : Bool}

def walk_start_inv(b):
  match b:
    case B.Linear{}:
      {==}
    case B.Custom{}:
      {==}
    case B.Standalone{}:
      {==}
    case B.Act3{}:
      {==}
    case B.Motormaster{}:
      {==}

law walk_inv_reached:
  for +b: B.Board
  for +es: List<&2, WK.WalkEvent>
  {WK.inv(b, WK.run(es, b, WK.start(b))) == True{} : Bool}

def walk_inv_reached(b, es):
  imp_elim(WK.inv(b, WK.start(b)), WK.inv(b, WK.run(es, b, WK.start(b))), walk_inv_run(es, b, WK.start(b)), walk_start_inv(b))

def L.walk_never_skips_a_fight(b, es):
  and_r(WK.ok(b, WK.run(es, b, WK.start(b))), WK.left_ok(b, WK.run(es, b, WK.start(b))), walk_inv_reached(b, es))

def L.walk_unwon_encounter_is_open(b, es):
  and_l(WK.ok(b, WK.run(es, b, WK.start(b))), WK.left_ok(b, WK.run(es, b, WK.start(b))), walk_inv_reached(b, es))

# ---- Hero stats and specials ----

law le_zero:
  for +c: Nat
  {Nat.is_le(0n, c) == True{} : Bool}

def le_zero(c):
  match c:
    case 0n:
      {==}
    case 1n+q:
      {==}

law le_refl_f:
  for +p: Nat
  {Nat.is_le(p, p) == True{} : Bool}

def le_refl_f(p):
  Equal.sym(Bool, True{}, Nat.is_le(p, p), le_refl(p))

law le_succ_f:
  for +p: Nat
  {Nat.is_le(p, 1n+p) == True{} : Bool}

def le_succ_f(p):
  Equal.sym(Bool, True{}, Nat.is_le(p, 1n+p), le_succ(p))

law le_trans:
  for +a: Nat
  for +b: Nat
  for +c: Nat
  for +hab: {Nat.is_le(a, b) == True{} : Bool}
  for +hbc: {Nat.is_le(b, c) == True{} : Bool}
  {Nat.is_le(a, c) == True{} : Bool}

def le_trans(a, b, c, hab, hbc):
  match a b c:
    case 0n _ _:
      le_zero(c)
    case 1n+x 0n _:
      ex_falso({Nat.is_le(1n+x, c) == True{} : Bool}, ft_absurd(hab))
    case 1n+x 1n+y 0n:
      ex_falso({Nat.is_le(1n+x, 0n) == True{} : Bool}, ft_absurd(hbc))
    case 1n+x 1n+y 1n+z:
      le_trans(x, y, z, hab, hbc)

law le_add_front:
  for +a: Nat
  for +x: Nat
  {Nat.is_le(x, Nat.add(a, x)) == True{} : Bool}

def le_add_front(a, x):
  match a:
    case 0n:
      le_refl_f(x)
    case 1n+p:
      le_trans(x, Nat.add(p, x), 1n+Nat.add(p, x), le_add_front(p, x), le_succ_f(Nat.add(p, x)))

law add_mono_r:
  for +k: Nat
  for +x: Nat
  for +y: Nat
  for +h: {Nat.is_le(x, y) == True{} : Bool}
  {Nat.is_le(Nat.add(k, x), Nat.add(k, y)) == True{} : Bool}

def add_mono_r(k, x, y, h):
  match k:
    case 0n:
      h
    case 1n+p:
      add_mono_r(p, x, y, h)

law add_mono_l:
  for +x: Nat
  for +y: Nat
  for +k: Nat
  for +h: {Nat.is_le(x, y) == True{} : Bool}
  {Nat.is_le(Nat.add(x, k), Nat.add(y, k)) == True{} : Bool}

def add_mono_l(x, y, k, h):
  match x y:
    case 0n 0n:
      le_refl_f(k)
    case 0n 1n+q:
      le_trans(k, Nat.add(q, k), 1n+Nat.add(q, k), le_add_front(q, k), le_succ_f(Nat.add(q, k)))
    case 1n+p 0n:
      ex_falso({Nat.is_le(Nat.add(1n+p, k), Nat.add(0n, k)) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      add_mono_l(p, q, k, h)

law mul_mono_r:
  for +a: Nat
  for +x: Nat
  for +y: Nat
  for +h: {Nat.is_le(x, y) == True{} : Bool}
  {Nat.is_le(Nat.mul(a, x), Nat.mul(a, y)) == True{} : Bool}

def mul_mono_r(a, x, y, h):
  match a:
    case 0n:
      {==}
    case 1n+p:
      le_trans(Nat.add(x, Nat.mul(p, x)), Nat.add(y, Nat.mul(p, x)), Nat.add(y, Nat.mul(p, y)), add_mono_l(x, y, Nat.mul(p, x), h), add_mono_r(y, Nat.mul(p, x), Nat.mul(p, y), mul_mono_r(p, x, y, h)))

law mul_mono_l:
  for +x: Nat
  for +y: Nat
  for +k: Nat
  for +h: {Nat.is_le(x, y) == True{} : Bool}
  {Nat.is_le(Nat.mul(x, k), Nat.mul(y, k)) == True{} : Bool}

def mul_mono_l(x, y, k, h):
  match x y:
    case 0n _:
      le_zero(Nat.mul(y, k))
    case 1n+p 0n:
      ex_falso({Nat.is_le(Nat.mul(1n+p, k), 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      add_mono_r(k, Nat.mul(p, k), Nat.mul(q, k), mul_mono_l(p, q, k, h))

law steps_succ:
  for +k: Nat
  {S.steps(1n+k) == k : Nat}

def steps_succ(k):
  match k:
    case 0n:
      {==}
    case 1n+q:
      {==}

def L.stats_level_never_weaker(r, l):
  match l:
    case 0n:
      le_refl_f(S.factor(r, 0n))
    case 1n+k:
      %Equal.sym(Nat, S.steps(1n+k), k, steps_succ(k)) : {Nat.is_le(Nat.mul(S.rank_num(r), Nat.add(40n, _)), S.factor(r, 2n+k)) == True{} : Bool}
      %Equal.sym(Nat, S.steps(2n+k), 1n+k, steps_succ(1n+k)) : {Nat.is_le(Nat.mul(S.rank_num(r), Nat.add(40n, k)), Nat.mul(S.rank_num(r), Nat.add(40n, _))) == True{} : Bool}
      mul_mono_r(S.rank_num(r), Nat.add(40n, k), Nat.add(40n, 1n+k), le_succ_f(k))

def L.stats_rank_never_weaker(r, l):
  match r:
    case 0n:
      le_refl_f(S.factor(0n, l))
    case 1n+k:
      %Equal.sym(Nat, S.steps(1n+k), k, steps_succ(k)) : {Nat.is_le(Nat.mul(Nat.add(20n, Nat.mul(7n, _)), S.level_num(l)), S.factor(2n+k, l)) == True{} : Bool}
      %Equal.sym(Nat, S.steps(2n+k), 1n+k, steps_succ(1n+k)) : {Nat.is_le(Nat.mul(Nat.add(20n, Nat.mul(7n, k)), S.level_num(l)), Nat.mul(Nat.add(20n, Nat.mul(7n, _)), S.level_num(l))) == True{} : Bool}
      mul_mono_l(Nat.add(20n, Nat.mul(7n, k)), Nat.add(20n, Nat.mul(7n, 1n+k)), S.level_num(l), add_mono_r(20n, Nat.mul(7n, k), Nat.mul(7n, 1n+k), mul_mono_r(7n, k, 1n+k, le_succ_f(k))))

def L.specials_one_per_bar():
  {==}

def L.specials_escalate():
  {==}

def L.specials_beat_a_hit():
  {==}

# ---- Crystals ----

law add_succ_r:
  for +a: Nat
  for +b: Nat
  {Nat.add(a, 1n+b) == 1n+Nat.add(a, b) : Nat}

def add_succ_r(a, b):
  match a:
    case 0n:
      {==}
    case 1n+p:
      %add_succ_r(p, b) : {1n+Nat.add(p, 1n+b) == 1n+_ : Nat}
      {==}

# Spending moves crystals from count to opened, one by one, and never touches claimed.
law spend_conserves:
  for +n: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  {Nat.add(c, o) == Nat.add(GC.count(GC.spend(n, c, f, k, o)), GC.opened(GC.spend(n, c, f, k, o))) : Nat}

def spend_conserves(n, c, f, k, o):
  match n c:
    case 0n _:
      {==}
    case 1n+p 0n:
      {==}
    case 1n+p 1n+q:
      %add_succ_r(q, o) : {_ == Nat.add(GC.count(GC.spend(p, q, f, k, 1n+o)), GC.opened(GC.spend(p, q, f, k, 1n+o))) : Nat}
      spend_conserves(p, q, f, k, 1n+o)

law spend_claimed:
  for +n: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  {k == GC.claimed(GC.spend(n, c, f, k, o)) : Nat}

def spend_claimed(n, c, f, k, o):
  match n c:
    case 0n _:
      {==}
    case 1n+p 0n:
      {==}
    case 1n+p 1n+q:
      spend_claimed(p, q, f, k, 1n+o)

law claim_bal:
  for +ok: Bool
  for +now: Nat
  for +period: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  {WK.imp(GC.balanced(GC.G{c, f, k, o}), GC.balanced(GC.claim_if(ok, now, period, GC.G{c, f, k, o}))) == True{} : Bool}

def claim_bal(ok, now, period, c, f, k, o):
  match ok:
    case False{}:
      imp_refl(GC.balanced(GC.G{c, f, k, o}))
    case True{}:
      imp_refl(GC.balanced(GC.G{c, f, k, o}))

law pick_bal:
  for +ok: Bool
  for +n: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  {WK.imp(GC.balanced(GC.G{c, f, k, o}), GC.balanced(GC.pick_if(ok, n, GC.G{c, f, k, o}))) == True{} : Bool}

def pick_bal(ok, n, c, f, k, o):
  match ok:
    case False{}:
      imp_refl(GC.balanced(GC.G{c, f, k, o}))
    case True{}:
      %spend_conserves(n, c, f, k, o) : {WK.imp(Nat.is_eq(Nat.add(c, o), k), Nat.is_eq(_, GC.claimed(GC.spend(n, c, f, k, o)))) == True{} : Bool}
      %spend_claimed(n, c, f, k, o) : {WK.imp(Nat.is_eq(Nat.add(c, o), k), Nat.is_eq(Nat.add(c, o), _)) == True{} : Bool}
      imp_refl(Nat.is_eq(Nat.add(c, o), k))

law apply_bal:
  for +period: Nat
  for +e: GC.BoxEvent
  for +b: GC.Box
  {WK.imp(GC.balanced(b), GC.balanced(GC.apply(period, e, b))) == True{} : Bool}

def apply_bal(period, e, b):
  match e b:
    case GC.Claim{+now} GC.G{+c, +f, +k, +o}:
      claim_bal(GC.claimable(now, f), now, period, c, f, k, o)
    case GC.Pick{+n} GC.G{+c, +f, +k, +o}:
      pick_bal(GC.affordable(n, c), n, c, f, k, o)

law run_bal:
  for +es: List<&2, GC.BoxEvent>
  for +period: Nat
  for +b: GC.Box
  {WK.imp(GC.balanced(b), GC.balanced(GC.run(es, period, b))) == True{} : Bool}

def run_bal(es, period, b):
  match es:
    case Nil{}:
      imp_refl(GC.balanced(b))
    case Con{+e, +rest}:
      imp_trans(GC.balanced(b), GC.balanced(GC.apply(period, e, b)), GC.balanced(GC.run(rest, period, GC.apply(period, e, b))), apply_bal(period, e, b), run_bal(rest, period, GC.apply(period, e, b)))

def L.gacha_ledger(period, es):
  run_bal(es, period, GC.fresh())

law claim_count:
  for +ok: Bool
  for +now: Nat
  for +period: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  {GC.count(GC.claim_if(ok, now, period, GC.G{c, f, k, o})) == Nat.add(GC.one_if(ok), c) : Nat}

def claim_count(ok, now, period, c, f, k, o):
  match ok:
    case False{}:
      {==}
    case True{}:
      {==}

def L.gacha_claim_adds_one_when_ready(now, period, b):
  match b:
    case GC.G{+c, +f, +k, +o}:
      claim_count(GC.claimable(now, f), now, period, c, f, k, o)

law eq_ahead:
  for +now: Nat
  for +p: Nat
  {False{} == Nat.is_eq(Nat.add(now, 1n+p), 0n) : Bool}

def eq_ahead(now, p):
  match now:
    case 0n:
      {==}
    case 1n+m:
      {==}

law lt_ahead:
  for +now: Nat
  for +p: Nat
  {False{} == Nat.is_lt(Nat.add(now, 1n+p), now) : Bool}

def lt_ahead(now, p):
  match now:
    case 0n:
      {==}
    case 1n+m:
      lt_ahead(m, p)

# A box whose timer ends after now is not claimable now.
law not_claimable_ahead:
  for +now: Nat
  for +p: Nat
  {False{} == GC.claimable(now, Nat.add(now, 1n+p)) : Bool}

def not_claimable_ahead(now, p):
  %eq_ahead(now, p) : {False{} == Bool.or(_, Nat.is_lt(Nat.add(now, 1n+p), now)) : Bool}
  lt_ahead(now, p)

law double_claim:
  for +now: Nat
  for +p: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  for +ok: Bool
  for +h: {ok == GC.claimable(now, f) : Bool}
  {GC.claim(now, 1n+p, GC.claim_if(ok, now, 1n+p, GC.G{c, f, k, o})) == GC.claim_if(ok, now, 1n+p, GC.G{c, f, k, o}) : GC.Box}

def double_claim(now, p, c, f, k, o, ok, h):
  match ok:
    case False{}:
      %h : {GC.claim_if(_, now, 1n+p, GC.G{c, f, k, o}) == GC.G{c, f, k, o} : GC.Box}
      {==}
    case True{}:
      %not_claimable_ahead(now, p) : {GC.claim_if(_, now, 1n+p, GC.G{1n+c, Nat.add(now, 1n+p), 1n+k, o}) == GC.G{1n+c, Nat.add(now, 1n+p), 1n+k, o} : GC.Box}
      {==}

def L.gacha_no_double_claim(now, p, b):
  match b:
    case GC.G{+c, +f, +k, +o}:
      double_claim(now, p, c, f, k, o, GC.claimable(now, f), {==})

law lt_succ:
  for +x: Nat
  {True{} == Nat.is_lt(x, 1n+x) : Bool}

def lt_succ(x):
  match x:
    case 0n:
      {==}
    case 1n+m:
      lt_succ(m)

law or_true_r:
  for +x: Bool
  {Bool.or(x, True{}) == True{} : Bool}

def or_true_r(x):
  match x:
    case False{}:
      {==}
    case True{}:
      {==}

def L.gacha_ready_after_period(now, period, b, ready):
  match b:
    case GC.G{+c, +f, +k, +o}:
      %Equal.sym(Bool, GC.claimable(now, f), True{}, ready) : {GC.claimable(1n+Nat.add(now, period), GC.free(GC.claim_if(_, now, period, GC.G{c, f, k, o}))) == True{} : Bool}
      %lt_succ(Nat.add(now, period)) : {Bool.or(Nat.is_eq(Nat.add(now, period), 0n), _) == True{} : Bool}
      or_true_r(Nat.is_eq(Nat.add(now, period), 0n))

law le_over:
  for +c: Nat
  for +k: Nat
  {False{} == Nat.is_le(1n+Nat.add(c, k), c) : Bool}

def le_over(c, k):
  match c:
    case 0n:
      {==}
    case 1n+m:
      le_over(m, k)

def L.gacha_pick_needs_tokens(k, b):
  match b:
    case GC.G{+c, +f, +cl, +o}:
      %le_over(c, k) : {GC.pick_if(Bool.and(_, Bool.and(Nat.is_ge(1n+Nat.add(c, k), 1n), Nat.is_le(1n+Nat.add(c, k), GC.max_spins()))), 1n+Nat.add(c, k), GC.G{c, f, cl, o}) == GC.G{c, f, cl, o} : GC.Box}
      {==}

def L.gacha_pick_zero_refused(b):
  match b:
    case GC.G{+c, +f, +k, +o}:
      match c:
        case 0n:
          {==}
        case 1n+m:
          {==}

def L.gacha_pick_too_many_refused(k, b):
  match b:
    case GC.G{+c, +f, +cl, +o}:
      %and_false_r(Nat.is_le(11n+k, c)) : {GC.pick_if(_, 11n+k, GC.G{c, f, cl, o}) == GC.G{c, f, cl, o} : GC.Box}
      {==}

law and_left:
  for +x: Bool
  for +y: Bool
  for +h: {Bool.and(x, y) == True{} : Bool}
  {x == True{} : Bool}

def and_left(x, y, h):
  match x:
    case False{}:
      ex_falso({False{} == True{} : Bool}, ft_absurd(h))
    case True{}:
      {==}

# Spending n crystals with at least n held opens exactly n.
law spend_opens:
  for +n: Nat
  for +c: Nat
  for +f: Nat
  for +k: Nat
  for +o: Nat
  for +h: {Nat.is_le(n, c) == True{} : Bool}
  {GC.opened(GC.spend(n, c, f, k, o)) == Nat.add(n, o) : Nat}

def spend_opens(n, c, f, k, o, h):
  match n c:
    case 0n _:
      {==}
    case 1n+p 0n:
      ex_falso({GC.opened(GC.spend(1n+p, 0n, f, k, o)) == Nat.add(1n+p, o) : Nat}, ft_absurd(h))
    case 1n+p 1n+q:
      %add_succ_r(p, o) : {GC.opened(GC.spend(p, q, f, k, 1n+o)) == _ : Nat}
      spend_opens(p, q, f, k, 1n+o, h)

def L.gacha_pick_opens_exactly(n, b, ok):
  match b:
    case GC.G{+c, +f, +k, +o}:
      %Equal.sym(Bool, GC.affordable(n, c), True{}, ok) : {GC.opened(GC.pick_if(_, n, GC.G{c, f, k, o})) == Nat.add(n, o) : Nat}
      spend_opens(n, c, f, k, o, and_left(Nat.is_le(n, c), Bool.and(Nat.is_ge(n, 1n), Nat.is_le(n, GC.max_spins())), ok))

def L.gacha_one_prize_per_crystal(k, rolls):
  match rolls:
    case Nil{}:
      {==}
    case Con{+r, +rest}:
      %L.gacha_one_prize_per_crystal(k, rest) : {1n+List.length(&2, Nat, GC.prizes(k, rest)) == 1n+_ : Nat}
      {==}

law ore_never_empty:
  for +a: Bool
  for +b: Bool
  for +c: Bool
  {Nat.is_ge(GC.ore_quantity(a, b, c), 1n) == True{} : Bool}

def ore_never_empty(a, b, c):
  match a b c:
    case True{} _ _:
      {==}
    case False{} True{} _:
      {==}
    case False{} False{} True{}:
      {==}
    case False{} False{} False{}:
      {==}

law ore_bounded:
  for +a: Bool
  for +b: Bool
  for +c: Bool
  {Nat.is_le(GC.ore_quantity(a, b, c), 5n) == True{} : Bool}

def ore_bounded(a, b, c):
  match a b c:
    case True{} _ _:
      {==}
    case False{} True{} _:
      {==}
    case False{} False{} True{}:
      {==}
    case False{} False{} False{}:
      {==}

def L.gacha_prize_never_empty(k, roll):
  match k:
    case GC.Ore{}:
      ore_never_empty(Nat.is_lt(roll, 40n), Nat.is_lt(roll, 70n), Nat.is_lt(roll, 90n))
    case GC.Spark{}:
      {==}
    case GC.Bot{}:
      {==}

def L.gacha_prize_bounded(k, roll):
  match k:
    case GC.Ore{}:
      ore_bounded(Nat.is_lt(roll, 40n), Nat.is_lt(roll, 70n), Nat.is_lt(roll, 90n))
    case GC.Spark{}:
      {==}
    case GC.Bot{}:
      {==}

# ---- Durable health and repair items ----

def L.durable_arena_leaves_health(won, v, hp):
  {==}

def L.durable_raid_leaves_health(won, v, hp):
  {==}

def L.durable_alliance_leaves_health(won, v, hp):
  {==}

def L.durable_loss_knocks_out(v, hp):
  {==}

def L.durable_winner_stands(v, hp):
  L.raid_winner_stands(v)

law min_below:
  for +a: Nat
  for +c: Nat
  for +h: {Nat.is_le(a, c) == True{} : Bool}
  {a == Nat.min(a, c) : Nat}

def min_below(a, c, h):
  match a c:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      {==}
    case 1n+p 0n:
      ex_falso({1n+p == 0n : Nat}, ft_absurd(h))
    case 1n+p 1n+q:
      %min_below(p, q, h) : {1n+p == 1n+_ : Nat}
      {==}

def L.durable_damage_is_kept(v, hp, low, high):
  match v:
    case 0n:
      ex_falso({1n == 0n : Nat}, ft_absurd(low))
    case 1n+(+p):
      %min_below(p, 99n, high) : {Nat.max(1n+_, 1n) == 1n+p : Nat}
      %max_zero(p) : {1n+_ == 1n+p : Nat}
      {==}

# A gain capped at top is no loss for a bot below top.
law capped_no_loss:
  for +a: Nat
  for +g: Nat
  for +c: Nat
  for +h: {Nat.is_ge(a, c) == False{} : Bool}
  {Nat.is_le(a, Nat.min(Nat.add(a, g), c)) == True{} : Bool}

def capped_no_loss(a, g, c, h):
  match a c:
    case 0n _:
      le_zero(Nat.min(g, c))
    case 1n+p 0n:
      ex_falso({Nat.is_le(1n+p, 0n) == True{} : Bool}, ft_absurd(Equal.sym(Bool, True{}, False{}, h)))
    case 1n+p 1n+q:
      capped_no_loss(p, g, q, h)

law raised_no_loss:
  for +full: Bool
  for +g: Nat
  for +a: Nat
  for +c: Nat
  for +h: {Nat.is_ge(a, c) == full : Bool}
  {Nat.is_le(a, H.raised(full, g, a, c)) == True{} : Bool}

def raised_no_loss(full, g, a, c, h):
  match full:
    case True{}:
      le_refl_f(a)
    case False{}:
      capped_no_loss(a, g, c, h)

law repaired_no_loss:
  for +g: Nat
  for +hp: Nat
  {Nat.is_le(hp, H.repaired(g, hp)) == True{} : Bool}

def repaired_no_loss(g, hp):
  match hp:
    case 0n:
      {==}
    case 1n+(+p):
      raised_no_loss(Nat.is_ge(1n+p, 100n), g, 1n+p, 100n, {==})

def L.durable_items_never_harm(i, q, hp):
  match i:
    case H.Repair{}:
      repaired_no_loss(Nat.mul(q, 30n), hp)
    case H.TeamRepair{}:
      repaired_no_loss(Nat.mul(q, 20n), hp)
    case H.Revive{}:
      match hp:
        case 0n:
          {==}
        case 1n+(+p):
          le_refl_f(1n+p)

def L.durable_repair_never_revives(q):
  {==}

def L.durable_team_repair_never_revives(q):
  {==}

def L.durable_revive_restores_half(q):
  {==}

def L.durable_revive_only_knocked_out(q, p):
  {==}

def L.durable_useless_use_is_free(i, q, k, idle):
  %Equal.sym(Bool, H.changed(i, q, H.hps(k)), False{}, idle) : {H.use_if(Bool.and(_, Bool.and(Nat.is_ge(q, 1n), Nat.is_le(q, H.stock(k)))), i, q, k) == k : H.Kit}
  {==}

law no_waste:
  for +ch: Bool
  for +rest: Bool
  for +i: H.Item
  for +q: Nat
  for +k: H.Kit
  {Bool.or(ch, Nat.is_eq(H.stock(H.use_if(Bool.and(ch, rest), i, q, k)), H.stock(k))) == True{} : Bool}

def no_waste(ch, rest, i, q, k):
  match ch:
    case True{}:
      {==}
    case False{}:
      nat_eq_refl(H.stock(k))

def L.durable_no_item_wasted(i, q, k):
  no_waste(H.changed(i, q, H.hps(k)), Bool.and(Nat.is_ge(q, 1n), Nat.is_le(q, H.stock(k))), i, q, k)

def L.durable_use_needs_items(i, more, k):
  %le_over(H.stock(k), more) : {H.use_if(Bool.and(H.changed(i, 1n+Nat.add(H.stock(k), more), H.hps(k)), Bool.and(Nat.is_ge(1n+Nat.add(H.stock(k), more), 1n), _)), i, 1n+Nat.add(H.stock(k), more), k) == k : H.Kit}
  %and_false_r(Nat.is_ge(1n+Nat.add(H.stock(k), more), 1n)) : {H.use_if(Bool.and(H.changed(i, 1n+Nat.add(H.stock(k), more), H.hps(k)), _), i, 1n+Nat.add(H.stock(k), more), k) == k : H.Kit}
  %and_false_r(H.changed(i, 1n+Nat.add(H.stock(k), more), H.hps(k))) : {H.use_if(_, i, 1n+Nat.add(H.stock(k), more), k) == k : H.Kit}
  {==}

# durable_items_are_funded: each event keeps stock + used <= granted.
law and_right:
  for +x: Bool
  for +y: Bool
  for +h: {Bool.and(x, y) == True{} : Bool}
  {y == True{} : Bool}

def and_right(x, y, h):
  match x:
    case False{}:
      ex_falso({y == True{} : Bool}, ft_absurd(h))
    case True{}:
      h

law sub_moves:
  for +q: Nat
  for +s: Nat
  for +u: Nat
  for +h: {Nat.is_le(q, s) == True{} : Bool}
  {Nat.add(s, u) == Nat.add(Nat.sub(s, q), Nat.add(q, u)) : Nat}

def sub_moves(q, s, u, h):
  match q s:
    case 0n 0n:
      {==}
    case 0n 1n+m:
      {==}
    case 1n+p 0n:
      ex_falso({u == 1n+Nat.add(p, u) : Nat}, ft_absurd(h))
    case 1n+p 1n+m:
      %Equal.sym(Nat, Nat.add(Nat.sub(m, p), 1n+Nat.add(p, u)), 1n+Nat.add(Nat.sub(m, p), Nat.add(p, u)), add_succ_r(Nat.sub(m, p), Nat.add(p, u))) : {1n+Nat.add(m, u) == _ : Nat}
      %sub_moves(p, m, u, h) : {1n+Nat.add(m, u) == 1n+_ : Nat}
      {==}

law use_funded:
  for +ok: Bool
  for +i: H.Item
  for +q: Nat
  for +hs: List<&2, Nat>
  for +s: Nat
  for +g: Nat
  for +u: Nat
  for +e: {ok == H.accepted(i, q, H.K{hs, s, g, u}) : Bool}
  for +h: {Nat.is_le(Nat.add(s, u), g) == True{} : Bool}
  {H.funded(H.use_if(ok, i, q, H.K{hs, s, g, u})) == True{} : Bool}

def use_funded(ok, i, q, hs, s, g, u, e, h):
  match ok:
    case False{}:
      h
    case True{}:
      %sub_moves(q, s, u, and_right(Nat.is_ge(q, 1n), Nat.is_le(q, s), and_right(H.changed(i, q, hs), Bool.and(Nat.is_ge(q, 1n), Nat.is_le(q, s)), Equal.sym(Bool, True{}, H.accepted(i, q, H.K{hs, s, g, u}), e)))) : {Nat.is_le(_, g) == True{} : Bool}
      h

# Capping a count keeps it funded.
law cap_le:
  for +s: Nat
  for +c: Nat
  for +u: Nat
  {Nat.is_le(Nat.add(Nat.min(s, c), u), Nat.add(s, u)) == True{} : Bool}

def cap_le(s, c, u):
  match s c:
    case 0n 0n:
      le_refl_f(u)
    case 0n 1n+q:
      le_refl_f(u)
    case 1n+p 0n:
      le_add_front(1n+p, u)
    case 1n+p 1n+q:
      cap_le(p, q, u)

law apply_funded:
  for +i: H.Item
  for +e: H.KitEvent
  for +k: H.Kit
  for +h: {H.funded(k) == True{} : Bool}
  {H.funded(H.apply(i, e, k)) == True{} : Bool}

def apply_funded(i, e, k, h):
  match e:
    case H.Fight{+place, +won, +v}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          h
    case H.Use{+q}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          use_funded(H.accepted(i, q, H.K{hs, s, g, u}), i, q, hs, s, g, u, {==}, h)
    case H.Reward{}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          le_trans(Nat.add(Nat.min(s, 997n), u), Nat.add(s, u), g, cap_le(s, 997n, u), h)

law run_funded:
  for +es: List<&2, H.KitEvent>
  for +i: H.Item
  for +k: H.Kit
  for +h: {H.funded(k) == True{} : Bool}
  {H.funded(H.run(es, i, k)) == True{} : Bool}

def run_funded(es, i, k, h):
  match es:
    case Nil{}:
      h
    case Con{+e, +rest}:
      run_funded(rest, i, H.apply(i, e, k), apply_funded(i, e, k, h))

law add_zero_le:
  for +a: Nat
  {Nat.is_le(Nat.add(a, 0n), a) == True{} : Bool}

def add_zero_le(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      add_zero_le(p)

def L.durable_items_are_funded(i, from, hps, es):
  run_funded(es, i, H.K{hps, from, from, 0n}, add_zero_le(from))

# durable_health_always_bounded
law and_both:
  for +x: Bool
  for +y: Bool
  for +a: {x == True{} : Bool}
  for +b: {y == True{} : Bool}
  {Bool.and(x, y) == True{} : Bool}

def and_both(x, y, a, b):
  match x:
    case False{}:
      ex_falso({False{} == True{} : Bool}, ft_absurd(a))
    case True{}:
      b

law raised_bounded:
  for +full: Bool
  for +g: Nat
  for +a: Nat
  for +h: {Nat.is_le(a, 100n) == True{} : Bool}
  {Nat.is_le(H.raised(full, g, a, 100n), 100n) == True{} : Bool}

def raised_bounded(full, g, a, h):
  match full:
    case True{}:
      h
    case False{}:
      min_le_r(Nat.add(a, g), 100n)

law repaired_bounded:
  for +g: Nat
  for +hp: Nat
  for +h: {Nat.is_le(hp, 100n) == True{} : Bool}
  {Nat.is_le(H.repaired(g, hp), 100n) == True{} : Bool}

def repaired_bounded(g, hp, h):
  match hp:
    case 0n:
      {==}
    case 1n+(+p):
      raised_bounded(Nat.is_ge(1n+p, 100n), g, 1n+p, h)

law healed_bounded:
  for +i: H.Item
  for +q: Nat
  for +hp: Nat
  for +h: {Nat.is_le(hp, 100n) == True{} : Bool}
  {Nat.is_le(H.healed(i, q, hp), 100n) == True{} : Bool}

def healed_bounded(i, q, hp, h):
  match i:
    case H.Repair{}:
      repaired_bounded(Nat.mul(q, 30n), hp, h)
    case H.TeamRepair{}:
      repaired_bounded(Nat.mul(q, 20n), hp, h)
    case H.Revive{}:
      match hp:
        case 0n:
          {==}
        case 1n+(+p):
          h

law heal_all_bounded:
  for +i: H.Item
  for +q: Nat
  for +hs: List<&2, Nat>
  for +h: {H.all_bounded(hs) == True{} : Bool}
  {H.all_bounded(H.heal_all(i, q, hs)) == True{} : Bool}

def heal_all_bounded(i, q, hs, h):
  match hs:
    case Nil{}:
      {==}
    case Con{+a, +rest}:
      and_both(Nat.is_le(H.healed(i, q, a), 100n), H.all_bounded(H.heal_all(i, q, rest)), healed_bounded(i, q, a, and_left(Nat.is_le(a, 100n), H.all_bounded(rest), h)), heal_all_bounded(i, q, rest, and_right(Nat.is_le(a, 100n), H.all_bounded(rest), h)))

law quest_bounded:
  for +won: Bool
  for +v: Nat
  {Nat.is_le(H.after_quest(won, v), 100n) == True{} : Bool}

def quest_bounded(won, v):
  match won:
    case True{}:
      health_le_full(v)
    case False{}:
      {==}

law fight_at_bounded:
  for +hs: List<&2, Nat>
  for +place: Nat
  for +won: Bool
  for +v: Nat
  for +h: {H.all_bounded(hs) == True{} : Bool}
  {H.all_bounded(H.fight_at(hs, place, won, v)) == True{} : Bool}

def fight_at_bounded(hs, place, won, v, h):
  match hs:
    case Nil{}:
      {==}
    case Con{+a, +rest}:
      match place:
        case 0n:
          and_both(Nat.is_le(H.after_quest(won, v), 100n), H.all_bounded(rest), quest_bounded(won, v), and_right(Nat.is_le(a, 100n), H.all_bounded(rest), h))
        case 1n+(+p):
          and_both(Nat.is_le(a, 100n), H.all_bounded(H.fight_at(rest, p, won, v)), and_left(Nat.is_le(a, 100n), H.all_bounded(rest), h), fight_at_bounded(rest, p, won, v, and_right(Nat.is_le(a, 100n), H.all_bounded(rest), h)))

law use_bounded:
  for +ok: Bool
  for +i: H.Item
  for +q: Nat
  for +hs: List<&2, Nat>
  for +s: Nat
  for +g: Nat
  for +u: Nat
  for +h: {H.all_bounded(hs) == True{} : Bool}
  {H.bounded(H.use_if(ok, i, q, H.K{hs, s, g, u})) == True{} : Bool}

def use_bounded(ok, i, q, hs, s, g, u, h):
  match ok:
    case False{}:
      h
    case True{}:
      heal_all_bounded(i, q, hs, h)

law apply_bounded:
  for +i: H.Item
  for +e: H.KitEvent
  for +k: H.Kit
  for +h: {H.bounded(k) == True{} : Bool}
  {H.bounded(H.apply(i, e, k)) == True{} : Bool}

def apply_bounded(i, e, k, h):
  match e:
    case H.Fight{+place, +won, +v}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          fight_at_bounded(hs, place, won, v, h)
    case H.Use{+q}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          use_bounded(H.accepted(i, q, H.K{hs, s, g, u}), i, q, hs, s, g, u, h)
    case H.Reward{}:
      match k:
        case H.K{+hs, +s, +g, +u}:
          h

def L.durable_health_always_bounded(i, es, k, start):
  match es:
    case Nil{}:
      start
    case Con{+e, +rest}:
      L.durable_health_always_bounded(i, rest, H.apply(i, e, k), apply_bounded(i, e, k, start))

law min_lt_next:
  for +a: Nat
  for +b: Nat
  {Nat.is_lt(Nat.min(a, b), 1n+b) == True{} : Bool}

def min_lt_next(a, b):
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      {==}
    case 1n+p 0n:
      {==}
    case 1n+p 1n+q:
      min_lt_next(p, q)

def L.durable_count_below_old_saves(c):
  min_lt_next(c, 997n)

def L.durable_repeat_gives_nothing(boss, i):
  {==}

def L.durable_clear_gives_repair_kit(boss):
  {==}

def L.durable_boss_gives_every_item(i):
  match i:
    case H.Repair{}:
      {==}
    case H.TeamRepair{}:
      {==}
    case H.Revive{}:
      {==}

def L.arena_preview_matches_battle(vary, pool, row):
  match vary:
    case False{}:
      {==}
    case True{}:
      match pool:
        case Nil{}:
          {==}
        case Con{h, t}:
          {==}

def L.arena_disabled(pool, row):
  {==}

def L.arena_default_pool():
  {==}

def L.arena_custom_pool(h, t):
  {==}

# ---- The class wheel and combat numbers ----

def L.class_wheel_matches_tips():
  {==}

def L.class_each_beats_one():
  {==}

def L.class_each_loses_to_one():
  {==}

def L.class_named_once():
  {==}

def L.class_advantage_is_one_way():
  {==}

def L.class_every_bot_on_wheel():
  {==}

# One more point of attack keeps a strict gap between two shares x < y.
law mul_strict:
  for +a: Nat
  for +x: Nat
  for +y: Nat
  for +h: {Nat.is_le(1n+x, y) == True{} : Bool}
  {Nat.is_le(1n+Nat.mul(1n+a, x), Nat.mul(1n+a, y)) == True{} : Bool}

def mul_strict(a, x, y, h):
  le_trans(Nat.add(1n+x, Nat.mul(a, x)), Nat.add(y, Nat.mul(a, x)), Nat.add(y, Nat.mul(a, y)), add_mono_l(1n+x, y, Nat.mul(a, x), h), add_mono_r(y, Nat.mul(a, x), Nat.mul(a, y), mul_mono_r(a, x, y, le_trans(x, 1n+x, y, le_succ_f(x), h))))

law lt_of_le:
  for +x: Nat
  for +y: Nat
  for +h: {Nat.is_le(1n+x, y) == True{} : Bool}
  {Nat.is_lt(x, y) == True{} : Bool}

def lt_of_le(x, y, h):
  match x y:
    case 0n 0n:
      ex_falso({Nat.is_lt(0n, 0n) == True{} : Bool}, ft_absurd(h))
    case 0n 1n+q:
      {==}
    case 1n+p 0n:
      ex_falso({Nat.is_lt(1n+p, 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      lt_of_le(p, q, h)

def L.class_advantage_hits_harder(attack):
  lt_of_le(Nat.mul(1n+attack, 100n), Nat.mul(1n+attack, 125n), mul_strict(attack, 100n, 125n, {==}))

def L.class_disadvantage_hits_softer(attack):
  lt_of_le(Nat.mul(1n+attack, 80n), Nat.mul(1n+attack, 100n), mul_strict(attack, 80n, 100n, {==}))

def L.class_disadvantage_still_hurts(attack):
  le_zero(Nat.add(79n, Nat.mul(attack, 80n)))

def L.combat_block_works():
  {==}

def L.combat_class_bonus_counts_in_full():
  {==}

def L.combat_crit_is_a_chance():
  {==}

def L.combat_crit_adds_damage():
  {==}

# ---- Name limits ----

law widen_letters:
  for +extra: Nat
  for +xs: List<&2, N.Letter>
  {N.letters(xs) == N.letters(N.widen(extra, xs)) : Nat}

def widen_letters(extra, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{N.L{+c, +w}, +rest}:
      %widen_letters(extra, rest) : {1n+N.letters(rest) == 1n+_ : Nat}
      {==}

law widen_separators:
  for +extra: Nat
  for +xs: List<&2, N.Letter>
  {N.has_separator(xs) == N.has_separator(N.widen(extra, xs)) : Bool}

def widen_separators(extra, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{N.L{+c, +w}, +rest}:
      %widen_separators(extra, rest) : {Bool.or(N.one_of(c, N.separators()), N.has_separator(rest)) == Bool.or(N.one_of(c, N.separators()), _) : Bool}
      {==}

def L.names_nick_any_script(extra, xs):
  %widen_letters(extra, xs) : {Bool.and(Bool.not(N.has_separator(N.widen(extra, xs))), N.within(3n, _, 16n)) == N.nick_ok(xs) : Bool}
  %widen_separators(extra, xs) : {Bool.and(Bool.not(_), N.within(3n, N.letters(xs), 16n)) == N.nick_ok(xs) : Bool}
  {==}

law field_any_script:
  for +extra: Nat
  for +creating: Bool
  for +xs: List<&2, N.Letter>
  for +low: Nat
  for +high: Nat
  {N.field_ok(creating, N.Given{xs}, low, high) == N.field_ok(creating, N.Given{N.widen(extra, xs)}, low, high) : Bool}

def field_any_script(extra, creating, xs, low, high):
  match creating:
    case False{}:
      %widen_letters(extra, xs) : {N.within(low, N.letters(xs), high) == N.within(low, _, high) : Bool}
      {==}
    case True{}:
      %widen_letters(extra, xs) : {N.within(low, N.letters(xs), high) == N.within(low, _, high) : Bool}
      {==}

def L.names_alliance_any_script(extra, creating, name, tag):
  %field_any_script(extra, creating, name, 1n, 24n) : {Bool.and(_, N.field_ok(creating, N.Given{N.widen(extra, tag)}, 2n, 5n)) == N.alliance_ok(creating, N.Given{name}, N.Given{tag}) : Bool}
  %field_any_script(extra, creating, tag, 2n, 5n) : {Bool.and(N.field_ok(creating, N.Given{name}, 1n, 24n), _) == N.alliance_ok(creating, N.Given{name}, N.Given{tag}) : Bool}
  {==}

def L.names_good_nick_is_kept(xs, plain, fits):
  %Equal.sym(Bool, N.has_separator(xs), False{}, plain) : {N.keep_if(Bool.and(Bool.not(_), N.within(3n, N.letters(xs), 16n)), xs) == xs : List<&2, N.Letter>}
  %Equal.sym(Bool, N.within(3n, N.letters(xs), 16n), True{}, fits) : {N.keep_if(_, xs) == xs : List<&2, N.Letter>}
  {==}

law not_true:
  for +b: Bool
  for +h: {Bool.not(b) == True{} : Bool}
  {b == False{} : Bool}

def not_true(b, h):
  match b:
    case False{}:
      {==}
    case True{}:
      ex_falso({True{} == False{} : Bool}, ft_absurd(h))

law kept_safe:
  for +ok: Bool
  for +xs: List<&2, N.Letter>
  for +e: {ok == N.nick_ok(xs) : Bool}
  {N.has_separator(N.keep_if(ok, xs)) == False{} : Bool}

def kept_safe(ok, xs, e):
  match ok:
    case False{}:
      {==}
    case True{}:
      not_true(N.has_separator(xs), and_left(Bool.not(N.has_separator(xs)), N.within(3n, N.letters(xs), 16n), Equal.sym(Bool, True{}, N.nick_ok(xs), e)))

def L.names_stored_nick_is_safe(xs):
  kept_safe(N.nick_ok(xs), xs, {==})

law kept_short:
  for +ok: Bool
  for +xs: List<&2, N.Letter>
  for +e: {ok == N.nick_ok(xs) : Bool}
  {Nat.is_le(N.letters(N.keep_if(ok, xs)), 16n) == True{} : Bool}

def kept_short(ok, xs, e):
  match ok:
    case False{}:
      {==}
    case True{}:
      and_right(Nat.is_le(3n, N.letters(xs)), Nat.is_le(N.letters(xs), 16n), and_right(Bool.not(N.has_separator(xs)), N.within(3n, N.letters(xs), 16n), Equal.sym(Bool, True{}, N.nick_ok(xs), e)))

def L.names_stored_nick_is_short(xs):
  kept_short(N.nick_ok(xs), xs, {==})

def L.names_new_alliance_needs_name(tag):
  {==}

def L.names_new_alliance_needs_tag(name):
  Equal.sym(Bool, False{}, N.alliance_ok(True{}, name, N.Absent{}), and_false_r(N.field_ok(True{}, name, 1n, 24n)))

def L.names_edit_may_keep_both():
  {==}

# ---- Bot upgrades ----

law add_zero_r:
  for +a: Nat
  {Nat.add(a, 0n) == a : Nat}

def add_zero_r(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      %Equal.sym(Nat, Nat.add(p, 0n), p, add_zero_r(p)) : {1n+_ == 1n+p : Nat}
      {==}

law climb_rises:
  for +room: Nat
  for +go: Bool
  for +l: Nat
  for +x: Nat
  for +used: Nat
  {Nat.is_le(l, U.level(U.climb(room, go, l, x, used))) == True{} : Bool}

def climb_rises(room, go, l, x, used):
  match room go:
    case 0n _:
      le_refl_f(l)
    case 1n+k False{}:
      le_refl_f(l)
    case 1n+k True{}:
      le_trans(l, 1n+l, U.level(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), le_succ_f(l), climb_rises(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used)))

def L.upgrades_level_never_drops(room, l, x):
  climb_rises(room, U.ready(l, x), l, x, 0n)

law le_add_back:
  for +a: Nat
  for +x: Nat
  {Nat.is_le(a, Nat.add(a, x)) == True{} : Bool}

def le_add_back(a, x):
  match a:
    case 0n:
      le_zero(x)
    case 1n+p:
      le_add_back(p, x)

law climb_capped:
  for +room: Nat
  for +go: Bool
  for +l: Nat
  for +x: Nat
  for +used: Nat
  {Nat.is_le(U.level(U.climb(room, go, l, x, used)), Nat.add(l, room)) == True{} : Bool}

def climb_capped(room, go, l, x, used):
  match room go:
    case 0n _:
      le_add_back(l, 0n)
    case 1n+k False{}:
      le_add_back(l, 1n+k)
    case 1n+k True{}:
      %Equal.sym(Nat, Nat.add(l, 1n+k), 1n+Nat.add(l, k), add_succ_r(l, k)) : {Nat.is_le(U.level(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), _) == True{} : Bool}
      climb_capped(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))

def L.upgrades_level_within_cap(room, l, x):
  climb_capped(room, U.ready(l, x), l, x, 0n)

law climb_total:
  for +room: Nat
  for +go: Bool
  for +l: Nat
  for +x: Nat
  for +used: Nat
  for +e: {go == U.ready(l, x) : Bool}
  {U.total(U.climb(room, go, l, x, used)) == Nat.add(x, used) : Nat}

def climb_total(room, go, l, x, used, e):
  match room go:
    case 0n _:
      {==}
    case 1n+k False{}:
      %Equal.sym(Nat, Nat.add(x, 0n), x, add_zero_r(x)) : {Nat.add(_, used) == Nat.add(x, used) : Nat}
      {==}
    case 1n+k True{}:
      Equal.trans(Nat, U.total(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), Nat.add(Nat.sub(x, U.need(l)), Nat.add(U.need(l), used)), Nat.add(x, used), climb_total(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used), {==}), Equal.sym(Nat, Nat.add(x, used), Nat.add(Nat.sub(x, U.need(l)), Nat.add(U.need(l), used)), sub_moves(U.need(l), x, used, Equal.sym(Bool, True{}, U.ready(l, x), e))))

def L.upgrades_xp_accounted(room, l, x):
  Equal.trans(Nat, U.total(U.levelled(room, l, x)), Nat.add(x, 0n), x, climb_total(room, U.ready(l, x), l, x, 0n, {==}), add_zero_r(x))

law eq_add_zero:
  for +a: Nat
  {Nat.is_eq(a, Nat.add(a, 0n)) == True{} : Bool}

def eq_add_zero(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      eq_add_zero(p)

law climb_lost:
  for +room: Nat
  for +go: Bool
  for +l: Nat
  for +x: Nat
  for +used: Nat
  {Bool.or(Nat.is_eq(U.level(U.climb(room, go, l, x, used)), Nat.add(l, room)), Nat.is_eq(U.lost(U.climb(room, go, l, x, used)), 0n)) == True{} : Bool}

def climb_lost(room, go, l, x, used):
  match room go:
    case 0n _:
      or_intro_l(Nat.is_eq(l, Nat.add(l, 0n)), Nat.is_eq(x, 0n), eq_add_zero(l))
    case 1n+k False{}:
      or_true_r(Nat.is_eq(l, Nat.add(l, 1n+k)))
    case 1n+k True{}:
      %Equal.sym(Nat, Nat.add(l, 1n+k), 1n+Nat.add(l, k), add_succ_r(l, k)) : {Bool.or(Nat.is_eq(U.level(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), _), Nat.is_eq(U.lost(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), 0n)) == True{} : Bool}
      climb_lost(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))

def L.upgrades_xp_lost_only_at_cap(room, l, x):
  climb_lost(room, U.ready(l, x), l, x, 0n)

law climb_settles:
  for +room: Nat
  for +go: Bool
  for +l: Nat
  for +x: Nat
  for +used: Nat
  for +e: {go == U.ready(l, x) : Bool}
  {Bool.or(Nat.is_eq(U.level(U.climb(room, go, l, x, used)), Nat.add(l, room)), Bool.not(U.ready(U.level(U.climb(room, go, l, x, used)), U.xp(U.climb(room, go, l, x, used))))) == True{} : Bool}

def climb_settles(room, go, l, x, used, e):
  match room go:
    case 0n _:
      or_intro_l(Nat.is_eq(l, Nat.add(l, 0n)), Bool.not(U.ready(l, 0n)), eq_add_zero(l))
    case 1n+k False{}:
      %e : {Bool.or(Nat.is_eq(l, Nat.add(l, 1n+k)), Bool.not(_)) == True{} : Bool}
      or_true_r(Nat.is_eq(l, Nat.add(l, 1n+k)))
    case 1n+k True{}:
      %Equal.sym(Nat, Nat.add(l, 1n+k), 1n+Nat.add(l, k), add_succ_r(l, k)) : {Bool.or(Nat.is_eq(U.level(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), _), Bool.not(U.ready(U.level(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used))), U.xp(U.climb(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used)))))) == True{} : Bool}
      climb_settles(k, U.ready(1n+l, Nat.sub(x, U.need(l))), 1n+l, Nat.sub(x, U.need(l)), Nat.add(U.need(l), used), {==})

def L.upgrades_every_level_taken(room, l, x):
  climb_settles(room, U.ready(l, x), l, x, 0n, {==})

law add_sub:
  for +l: Nat
  for +c: Nat
  for +h: {Nat.is_lt(l, c) == True{} : Bool}
  {Nat.add(l, Nat.sub(c, l)) == c : Nat}

def add_sub(l, c, h):
  match l c:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      {==}
    case 1n+p 0n:
      ex_falso({1n+Nat.add(p, Nat.sub(0n, 1n+p)) == 0n : Nat}, ft_absurd(h))
    case 1n+p 1n+q:
      %Equal.sym(Nat, Nat.add(p, Nat.sub(q, p)), q, add_sub(p, q, h)) : {1n+_ == 1n+q : Nat}
      {==}

law max_zero_mono:
  for +p: Nat
  for +q: Nat
  for +h: {Nat.is_le(p, q) == True{} : Bool}
  {Nat.is_le(Nat.max(0n, p), Nat.max(0n, q)) == True{} : Bool}

def max_zero_mono(p, q, h):
  match p q:
    case 0n _:
      le_zero(Nat.max(0n, q))
    case 1n+m 0n:
      ex_falso({Nat.is_le(1n+m, 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+m 1n+n:
      h

law max_one_mono:
  for +a: Nat
  for +b: Nat
  for +h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(Nat.max(1n, a), Nat.max(1n, b)) == True{} : Bool}

def max_one_mono(a, b, h):
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      le_zero(Nat.max(0n, q))
    case 1n+p 0n:
      ex_falso({Nat.is_le(Nat.max(1n, 1n+p), 1n) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      max_zero_mono(p, q, h)

law cap_mono:
  for +a: Nat
  for +b: Nat
  for +h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(U.cap(a), U.cap(b)) == True{} : Bool}

def cap_mono(a, b, h):
  mul_mono_r(10n, Nat.max(1n, a), Nat.max(1n, b), max_one_mono(a, b, h))

law feed_high:
  for +r: Nat
  for +l: Nat
  for +x: Nat
  for +h: {Nat.is_lt(l, U.cap(r)) == True{} : Bool}
  {Nat.is_le(U.level(U.levelled(Nat.sub(U.cap(r), l), l, x)), U.cap(r)) == True{} : Bool}

def feed_high(r, l, x, h):
  %add_sub(l, U.cap(r), h) : {Nat.is_le(U.level(U.levelled(Nat.sub(U.cap(r), l), l, x)), _) == True{} : Bool}
  L.upgrades_level_within_cap(Nat.sub(U.cap(r), l), l, x)

# A valid rank with a level range is a valid bot.
law grown_ok:
  for +r: Nat
  for +g: U.Grown
  for +hr: {Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())) == True{} : Bool}
  for +low: {Nat.is_le(1n, U.level(g)) == True{} : Bool}
  for +high: {Nat.is_le(U.level(g), U.cap(r)) == True{} : Bool}
  {U.bot_ok(U.grown_bot(r, g)) == True{} : Bool}

def grown_ok(r, g, hr, low, high):
  match g:
    case U.G{+l, +x, +used, +lost}:
      and_both(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r))), hr, and_both(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r)), low, high))

law feed_ok:
  for +ok: Bool
  for +gain: Nat
  for +r: Nat
  for +l: Nat
  for +x: Nat
  for +e: {ok == Nat.is_lt(l, U.cap(r)) : Bool}
  for +h: {U.bot_ok(U.B{r, l, x}) == True{} : Bool}
  {U.bot_ok(U.feed_if(ok, gain, U.B{r, l, x})) == True{} : Bool}

def feed_ok(ok, gain, r, l, x, e, h):
  match ok:
    case False{}:
      h
    case True{}:
      grown_ok(r, U.levelled(Nat.sub(U.cap(r), l), l, Nat.add(x, gain)), and_left(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r))), h), le_trans(1n, l, U.level(U.levelled(Nat.sub(U.cap(r), l), l, Nat.add(x, gain))), and_left(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r)), and_right(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r))), h)), L.upgrades_level_never_drops(Nat.sub(U.cap(r), l), l, Nat.add(x, gain))), feed_high(r, l, Nat.add(x, gain), Equal.sym(Bool, True{}, Nat.is_lt(l, U.cap(r)), e)))

law le_of_lt:
  for +x: Nat
  for +y: Nat
  for +h: {Nat.is_lt(x, y) == True{} : Bool}
  {Nat.is_le(1n+x, y) == True{} : Bool}

def le_of_lt(x, y, h):
  match x y:
    case 0n 0n:
      ex_falso({Nat.is_le(1n, 0n) == True{} : Bool}, ft_absurd(h))
    case 0n 1n+q:
      le_zero(q)
    case 1n+p 0n:
      ex_falso({Nat.is_le(2n+p, 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      le_of_lt(p, q, h)

law rank_ok:
  for +ok: Bool
  for +rest: Bool
  for +r: Nat
  for +l: Nat
  for +x: Nat
  for +e: {ok == Bool.and(Nat.is_lt(r, U.max_rank()), rest) : Bool}
  for +h: {U.bot_ok(U.B{r, l, x}) == True{} : Bool}
  {U.bot_ok(U.rank_if(ok, U.B{r, l, x})) == True{} : Bool}

def rank_ok(ok, rest, r, l, x, e, h):
  match ok:
    case False{}:
      h
    case True{}:
      grown_ok(1n+r, U.G{l, 0n, 0n, 0n}, and_both(Nat.is_le(1n, 1n+r), Nat.is_le(1n+r, 5n), le_zero(r), le_of_lt(r, 5n, and_left(Nat.is_lt(r, 5n), rest, Equal.sym(Bool, True{}, Bool.and(Nat.is_lt(r, 5n), rest), e)))), and_left(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r)), and_right(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r))), h)), le_trans(l, U.cap(r), U.cap(1n+r), and_right(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r)), and_right(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, U.max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, U.cap(r))), h)), cap_mono(r, 1n+r, le_succ_f(r))))

law bot_apply_ok:
  for +e: U.BotEvent
  for +b: U.Bot
  for +h: {U.bot_ok(b) == True{} : Bool}
  {U.bot_ok(U.bot_apply(e, b)) == True{} : Bool}

def bot_apply_ok(e, b, h):
  match e:
    case U.Feed{+gain}:
      match b:
        case U.B{+r, +l, +x}:
          feed_ok(Nat.is_lt(l, U.cap(r)), gain, r, l, x, {==}, h)
    case U.RankUp{+paid}:
      match b:
        case U.B{+r, +l, +x}:
          rank_ok(Bool.and(Nat.is_lt(r, U.max_rank()), Bool.and(Nat.is_le(U.cap(r), l), paid)), Bool.and(Nat.is_le(U.cap(r), l), paid), r, l, x, {==}, h)

law bot_run_ok:
  for +es: List<&2, U.BotEvent>
  for +b: U.Bot
  for +h: {U.bot_ok(b) == True{} : Bool}
  {U.bot_ok(U.bot_run(es, b)) == True{} : Bool}

def bot_run_ok(es, b, h):
  match es:
    case Nil{}:
      h
    case Con{+e, +rest}:
      bot_run_ok(rest, U.bot_apply(e, b), bot_apply_ok(e, b, h))

def L.upgrades_bot_always_valid(es):
  bot_run_ok(es, U.fresh(), {==})

def L.upgrades_rank_up_needs_sparks(b):
  match b:
    case U.B{+r, +l, +x}:
      %and_false_r(Nat.is_le(U.cap(r), l)) : {U.rank_if(Bool.and(Nat.is_lt(r, U.max_rank()), _), U.B{r, l, x}) == U.B{r, l, x} : U.Bot}
      %and_false_r(Nat.is_lt(r, U.max_rank())) : {U.rank_if(_, U.B{r, l, x}) == U.B{r, l, x} : U.Bot}
      {==}

def L.upgrades_rank_up_stops_at_top(paid, l, x):
  {==}

def L.upgrades_spend_needs_items(more, b):
  match b:
    case U.I{+s, +g, +u}:
      %le_over(s, more) : {U.spend_if(_, 1n+Nat.add(s, more), U.I{s, g, u}) == U.I{s, g, u} : U.Bag}
      {==}

law spend_balanced:
  for +ok: Bool
  for +n: Nat
  for +s: Nat
  for +g: Nat
  for +u: Nat
  for +e: {ok == Nat.is_le(n, s) : Bool}
  for +h: {Nat.is_eq(Nat.add(s, u), g) == True{} : Bool}
  {U.balanced(U.spend_if(ok, n, U.I{s, g, u})) == True{} : Bool}

def spend_balanced(ok, n, s, g, u, e, h):
  match ok:
    case False{}:
      h
    case True{}:
      %sub_moves(n, s, u, Equal.sym(Bool, True{}, Nat.is_le(n, s), e)) : {Nat.is_eq(_, g) == True{} : Bool}
      h

law win_balanced:
  for +n: Nat
  for +s: Nat
  for +g: Nat
  for +u: Nat
  for +h: {Nat.is_eq(Nat.add(s, u), g) == True{} : Bool}
  {Nat.is_eq(Nat.add(Nat.add(n, s), u), Nat.add(n, g)) == True{} : Bool}

def win_balanced(n, s, g, u, h):
  match n:
    case 0n:
      h
    case 1n+p:
      win_balanced(p, s, g, u, h)

law bag_apply_ok:
  for +e: U.BagEvent
  for +b: U.Bag
  for +h: {U.balanced(b) == True{} : Bool}
  {U.balanced(U.bag_apply(e, b)) == True{} : Bool}

def bag_apply_ok(e, b, h):
  match e:
    case U.Win{+n}:
      match b:
        case U.I{+s, +g, +u}:
          win_balanced(n, s, g, u, h)
    case U.Spend{+n}:
      match b:
        case U.I{+s, +g, +u}:
          spend_balanced(Nat.is_le(n, s), n, s, g, u, {==}, h)

law bag_run_ok:
  for +es: List<&2, U.BagEvent>
  for +b: U.Bag
  for +h: {U.balanced(b) == True{} : Bool}
  {U.balanced(U.bag_run(es, b)) == True{} : Bool}

def bag_run_ok(es, b, h):
  match es:
    case Nil{}:
      h
    case Con{+e, +rest}:
      bag_run_ok(rest, U.bag_apply(e, b), bag_apply_ok(e, b, h))

law eq_zero_add:
  for +a: Nat
  {Nat.is_eq(Nat.add(a, 0n), a) == True{} : Bool}

def eq_zero_add(a):
  match a:
    case 0n:
      {==}
    case 1n+p:
      eq_zero_add(p)

def L.upgrades_items_ledger(from, es):
  bag_run_ok(es, U.I{from, from, 0n}, eq_zero_add(from))

law steps_mono:
  for +a: Nat
  for +b: Nat
  for +h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(S.steps(a), S.steps(b)) == True{} : Bool}

def steps_mono(a, b, h):
  match a b:
    case 0n _:
      le_zero(S.steps(b))
    case 1n+p 0n:
      ex_falso({Nat.is_le(S.steps(1n+p), 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+p 1n+q:
      %Equal.sym(Nat, S.steps(1n+p), p, steps_succ(p)) : {Nat.is_le(_, S.steps(1n+q)) == True{} : Bool}
      %Equal.sym(Nat, S.steps(1n+q), q, steps_succ(q)) : {Nat.is_le(p, _) == True{} : Bool}
      h

def L.upgrades_next_cap_never_weaker(r):
  le_trans(S.factor(r, U.cap(r)), S.factor(1n+r, U.cap(r)), S.factor(1n+r, U.cap(1n+r)), L.stats_rank_never_weaker(r, U.cap(r)), mul_mono_r(S.rank_num(1n+r), S.level_num(U.cap(r)), S.level_num(U.cap(1n+r)), add_mono_r(40n, S.steps(U.cap(r)), S.steps(U.cap(1n+r)), steps_mono(U.cap(r), U.cap(1n+r), cap_mono(r, 1n+r, le_succ_f(r))))))

# A strictly larger first factor gives a strictly larger product.
law mul_strict_l:
  for +x: Nat
  for +y: Nat
  for +j: Nat
  for +h: {Nat.is_le(1n+x, y) == True{} : Bool}
  {Nat.is_le(1n+Nat.mul(x, 1n+j), Nat.mul(y, 1n+j)) == True{} : Bool}

def mul_strict_l(x, y, j, h):
  match y:
    case 0n:
      ex_falso({Nat.is_le(1n+Nat.mul(x, 1n+j), 0n) == True{} : Bool}, ft_absurd(h))
    case 1n+q:
      le_trans(Nat.mul(x, 1n+j), Nat.add(j, Nat.mul(x, 1n+j)), Nat.add(j, Nat.mul(q, 1n+j)), le_add_front(j, Nat.mul(x, 1n+j)), add_mono_r(j, Nat.mul(x, 1n+j), Nat.mul(q, 1n+j), mul_mono_l(x, q, 1n+j, h)))

law rank_num_rises:
  for +r: Nat
  {Nat.is_le(1n+S.rank_num(1n+r), S.rank_num(2n+r)) == True{} : Bool}

def rank_num_rises(r):
  %Equal.sym(Nat, S.steps(1n+r), r, steps_succ(r)) : {Nat.is_le(1n+Nat.add(20n, Nat.mul(7n, _)), S.rank_num(2n+r)) == True{} : Bool}
  %Equal.sym(Nat, S.steps(2n+r), 1n+r, steps_succ(1n+r)) : {Nat.is_le(1n+Nat.add(20n, Nat.mul(7n, r)), Nat.add(20n, Nat.mul(7n, _))) == True{} : Bool}
  mul_strict(6n, r, 1n+r, le_refl_f(1n+r))

def L.upgrades_rank_up_is_stronger(r, l, x, ok):
  %Equal.sym(Bool, U.can_rank_up(True{}, 1n+r, l), True{}, ok) : {Nat.is_lt(S.factor(1n+r, l), U.power(U.rank_if(_, U.B{1n+r, l, x}))) == True{} : Bool}
  lt_of_le(S.factor(1n+r, l), S.factor(2n+r, l), mul_strict_l(S.rank_num(1n+r), S.rank_num(2n+r), Nat.add(39n, S.steps(l)), rank_num_rises(r)))

law factor_level_mono:
  for +r: Nat
  for +a: Nat
  for +b: Nat
  for +h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(S.factor(r, a), S.factor(r, b)) == True{} : Bool}

def factor_level_mono(r, a, b, h):
  mul_mono_r(S.rank_num(r), S.level_num(a), S.level_num(b), add_mono_r(40n, S.steps(a), S.steps(b), steps_mono(a, b, h)))

law grown_power:
  for +r: Nat
  for +l: Nat
  for +g: U.Grown
  for +h: {Nat.is_le(l, U.level(g)) == True{} : Bool}
  {Nat.is_le(S.factor(r, l), U.power(U.grown_bot(r, g))) == True{} : Bool}

def grown_power(r, l, g, h):
  match g:
    case U.G{+l2, +x, +used, +lost}:
      factor_level_mono(r, l, l2, h)

law feed_power:
  for +ok: Bool
  for +gain: Nat
  for +r: Nat
  for +l: Nat
  for +x: Nat
  {Nat.is_le(S.factor(r, l), U.power(U.feed_if(ok, gain, U.B{r, l, x}))) == True{} : Bool}

def feed_power(ok, gain, r, l, x):
  match ok:
    case False{}:
      le_refl_f(S.factor(r, l))
    case True{}:
      grown_power(r, l, U.levelled(Nat.sub(U.cap(r), l), l, Nat.add(x, gain)), L.upgrades_level_never_drops(Nat.sub(U.cap(r), l), l, Nat.add(x, gain)))

law rank_power:
  for +ok: Bool
  for +r: Nat
  for +l: Nat
  for +x: Nat
  {Nat.is_le(S.factor(r, l), U.power(U.rank_if(ok, U.B{r, l, x}))) == True{} : Bool}

def rank_power(ok, r, l, x):
  match ok:
    case False{}:
      le_refl_f(S.factor(r, l))
    case True{}:
      L.stats_rank_never_weaker(r, l)

law bot_apply_power:
  for +e: U.BotEvent
  for +b: U.Bot
  {Nat.is_le(U.power(b), U.power(U.bot_apply(e, b))) == True{} : Bool}

def bot_apply_power(e, b):
  match e:
    case U.Feed{+gain}:
      match b:
        case U.B{+r, +l, +x}:
          feed_power(Nat.is_lt(l, U.cap(r)), gain, r, l, x)
    case U.RankUp{+paid}:
      match b:
        case U.B{+r, +l, +x}:
          rank_power(U.can_rank_up(paid, r, l), r, l, x)

def L.upgrades_never_weaken(es, b):
  match es:
    case Nil{}:
      le_refl_f(U.power(b))
    case Con{+e, +rest}:
      le_trans(U.power(b), U.power(U.bot_apply(e, b)), U.power(U.bot_run(rest, U.bot_apply(e, b))), bot_apply_power(e, b), L.upgrades_never_weaken(rest, U.bot_apply(e, b)))

law max_right:
  for +a: Nat
  for +b: Nat
  {Nat.is_le(b, Nat.max(a, b)) == True{} : Bool}

def max_right(a, b):
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+q:
      le_refl_f(1n+q)
    case 1n+p 0n:
      le_zero(1n+p)
    case 1n+p 1n+q:
      max_right(p, q)

law cap_is_floor:
  for +r: Nat
  {Nat.mul(10n, S.steps(2n+r)) == U.cap(1n+r) : Nat}

def cap_is_floor(r):
  match r:
    case 0n:
      {==}
    case 1n+k:
      {==}

def L.upgrades_old_reset_is_repaired(r, l):
  %cap_is_floor(r) : {Nat.is_le(S.factor(1n+r, _), S.factor(2n+r, U.kept_level(2n+r, l))) == True{} : Bool}
  le_trans(S.factor(1n+r, Nat.mul(10n, S.steps(2n+r))), S.factor(2n+r, Nat.mul(10n, S.steps(2n+r))), S.factor(2n+r, U.kept_level(2n+r, l)), L.stats_rank_never_weaker(1n+r, Nat.mul(10n, S.steps(2n+r))), factor_level_mono(2n+r, Nat.mul(10n, S.steps(2n+r)), U.kept_level(2n+r, l), max_right(l, Nat.mul(10n, S.steps(2n+r)))))
