import Base
import ./Stats.bend as S

# Model of bot upgrades: Server/upgrades.lbl levelled, upgrade_hero, evolve_hero, owns_all and
# change_counts, with hero_max_rank, hero_max_level and hero_xp_to_next of gamedata.lbl.
# gen_data.py refuses to run if one of those rules changes there.

def max_rank() -> Nat:
  5n

def cap(+rank: Nat) -> Nat:
  Nat.mul(10n, Nat.max(1n, rank))

def need(+level: Nat) -> Nat:
  Nat.mul(100n, Nat.max(1n, level))

# A bot after gaining experience. used and lost are ghost counters for the laws: the experience
# levels were bought with, and the rest thrown away at the level cap.
type Grown is Data:
  G{level: Nat, xp: Nat, used: Nat, lost: Nat}

def level(g: Grown) -> Nat:
  match g:
    case G{level, xp, used, lost}:
      level

def xp(g: Grown) -> Nat:
  match g:
    case G{level, xp, used, lost}:
      xp

def lost(g: Grown) -> Nat:
  match g:
    case G{level, xp, used, lost}:
      lost

def total(g: Grown) -> Nat:
  match g:
    case G{level, xp, used, lost}:
      Nat.add(Nat.add(xp, lost), used)

def ready(+l: Nat, +x: Nat) -> Bool:
  Nat.is_le(need(l), x)

# The loop of upgrades.lbl levelled. room is the number of levels left below the cap, go is
# whether the experience x pays for the next level.
def climb(room: Nat, go: Bool, +l: Nat, +x: Nat, +used: Nat) -> Grown:
  match room:
    case 0n:
      G{l, 0n, used, x}
    case 1n+k:
      match go:
        case False{}:
          G{l, x, used, 0n}
        case True{}:
          climb(k, ready(1n+l, Nat.sub(x, need(l))), 1n+l, Nat.sub(x, need(l)), Nat.add(need(l), used))

def levelled(room: Nat, +l: Nat, +x: Nat) -> Grown:
  climb(room, ready(l, x), l, x, 0n)

type Bot is Data:
  B{rank: Nat, level: Nat, xp: Nat}

def fresh() -> Bot:
  B{1n, 1n, 0n}

def grown_bot(+rank: Nat, g: Grown) -> Bot:
  match g:
    case G{level, xp, used, lost}:
      B{rank, level, xp}

def feed_if(ok: Bool, +gain: Nat, b: Bot) -> Bot:
  match ok:
    case False{}:
      b
    case True{}:
      match b:
        case B{+r, +l, +x}:
          grown_bot(r, levelled(Nat.sub(cap(r), l), l, Nat.add(x, gain)))

# upgrades.lbl upgrade_hero: refused at the level cap.
def feed(+gain: Nat, +b: Bot) -> Bot:
  match b:
    case B{+r, +l, +x}:
      feed_if(Nat.is_lt(l, cap(r)), gain, B{r, l, x})

def rank_if(ok: Bool, b: Bot) -> Bot:
  match ok:
    case False{}:
      b
    case True{}:
      match b:
        case B{r, l, x}:
          B{1n+r, l, 0n}

def can_rank_up(paid: Bool, +r: Nat, +l: Nat) -> Bool:
  Bool.and(Nat.is_lt(r, max_rank()), Bool.and(Nat.is_le(cap(r), l), paid))

# upgrades.lbl evolve_hero: paid is whether the inventory holds the whole recipe. The level is kept.
def rank_up(paid: Bool, +b: Bot) -> Bot:
  match b:
    case B{+r, +l, +x}:
      rank_if(can_rank_up(paid, r, l), B{r, l, x})

type BotEvent is Data:
  Feed{gain: Nat}
  RankUp{paid: Bool}

def bot_apply(e: BotEvent, +b: Bot) -> Bot:
  match e:
    case Feed{+gain}:
      feed(gain, b)
    case RankUp{paid}:
      rank_up(paid, b)

def bot_run(es: List<&2, BotEvent>, +b: Bot) -> Bot:
  match es:
    case Nil{}:
      b
    case Con{e, rest}:
      bot_run(rest, bot_apply(e, b))

# The stat factor of a bot (Stats.bend): its health and attack are fixed numbers times this.
def power(b: Bot) -> Nat:
  match b:
    case B{+r, +l, x}:
      S.factor(r, l)

# gamedata.lbl kept_level: the level read from a save, where an old rank up may have reset it.
def kept_level(+rank: Nat, +l: Nat) -> Nat:
  Nat.max(l, Nat.mul(10n, S.steps(rank)))

# Rank 1 to the highest, level 1 to the cap of the rank.
def bot_ok(b: Bot) -> Bool:
  match b:
    case B{+r, +l, x}:
      Bool.and(Bool.and(Nat.is_le(1n, r), Nat.is_le(r, max_rank())), Bool.and(Nat.is_le(1n, l), Nat.is_le(l, cap(r))))

# One kind of upgrade item. given and used are ghost counters: every item ever granted, and
# every item ever spent.
type Bag is Data:
  I{stock: Nat, given: Nat, used: Nat}

type BagEvent is Data:
  Win{n: Nat}
  Spend{n: Nat}

def stock(b: Bag) -> Nat:
  match b:
    case I{stock, given, used}:
      stock

def spend_if(ok: Bool, +n: Nat, b: Bag) -> Bag:
  match ok:
    case False{}:
      b
    case True{}:
      match b:
        case I{s, g, u}:
          I{Nat.sub(s, n), g, Nat.add(n, u)}

# owns_all, then change_counts: a use the inventory does not cover is refused.
def spend(+n: Nat, b: Bag) -> Bag:
  match b:
    case I{+s, +g, +u}:
      spend_if(Nat.is_le(n, s), n, I{s, g, u})

def bag_apply(e: BagEvent, b: Bag) -> Bag:
  match e:
    case Win{+n}:
      match b:
        case I{s, g, u}:
          I{Nat.add(n, s), Nat.add(n, g), u}
    case Spend{+n}:
      spend(n, b)

def bag_run(es: List<&2, BagEvent>, b: Bag) -> Bag:
  match es:
    case Nil{}:
      b
    case Con{e, rest}:
      bag_run(rest, bag_apply(e, b))

def balanced(b: Bag) -> Bool:
  match b:
    case I{+s, +g, +u}:
      Nat.is_eq(Nat.add(s, u), g)
