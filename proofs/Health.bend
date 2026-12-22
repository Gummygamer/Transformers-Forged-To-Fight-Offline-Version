import Base

# Model of the durable bot health and the finite repair items: Server/fakeserver.lbl
# record_quest_fight, healed_health, apply_consumable, use_game_store_response,
# changed_count and grant_clear_rewards, over the store gamedata.lbl bot_health keeps.
# Health is in hundredths of full health: 0 = knocked out, 100 = full.

type Mode is Data:
  Quest{}
  Arena{}
  RaidFight{}
  Alliance{}

# fakeserver.lbl reported_health: a standing winner keeps what it reported, within [0.01, 1.0].
def reported(+v: Nat) -> Nat:
  Nat.max(Nat.min(v, 100n), 1n)

def after_quest(won: Bool, v: Nat) -> Nat:
  match won:
    case True{}:
      reported(v)
    case False{}:
      0n

# fakeserver.lbl record_quest_fight: only a quest fight writes the health store.
def after_fight(m: Mode, won: Bool, v: Nat, hp: Nat) -> Nat:
  match m:
    case Quest{}:
      after_quest(won, v)
    case Arena{}:
      hp
    case RaidFight{}:
      hp
    case Alliance{}:
      hp

type Item is Data:
  Repair{}
  TeamRepair{}
  Revive{}

# What one item restores. gen_data.py checks these against fakeserver.lbl.
def per(i: Item) -> Nat:
  match i:
    case Repair{}:
      30n
    case TeamRepair{}:
      20n
    case Revive{}:
      50n

def raised(full: Bool, +gain: Nat, +hp: Nat, +top: Nat) -> Nat:
  match full:
    case True{}:
      hp
    case False{}:
      Nat.min(Nat.add(hp, gain), top)

# A repair: nothing for a knocked out or full bot, otherwise the gain up to full health.
def repaired(+gain: Nat, hp: Nat) -> Nat:
  match hp:
    case 0n:
      0n
    case 1n+(+p):
      raised(Nat.is_ge(1n+p, 100n), gain, 1n+p, 100n)

def revived(hp: Nat) -> Nat:
  match hp:
    case 0n:
      per(Revive{})
    case 1n+p:
      1n+p

# fakeserver.lbl healed_health
def healed(i: Item, +q: Nat, hp: Nat) -> Nat:
  match i:
    case Repair{}:
      repaired(Nat.mul(q, per(Repair{})), hp)
    case TeamRepair{}:
      repaired(Nat.mul(q, per(TeamRepair{})), hp)
    case Revive{}:
      revived(hp)

def heal_all(+i: Item, +q: Nat, hps: List<&2, Nat>) -> List<&2, Nat>:
  match hps:
    case Nil{}:
      []
    case Con{h, rest}:
      healed(i, q, h) <> heal_all(i, q, rest)

# fakeserver.lbl apply_consumable: true when any target changed.
def changed(+i: Item, +q: Nat, hps: List<&2, Nat>) -> Bool:
  match hps:
    case Nil{}:
      False{}
    case Con{+h, rest}:
      Bool.or(Bool.not(Nat.is_eq(healed(i, q, h), h)), changed(i, q, rest))

# The bots an item acts on (one bot, or the squad for a Team Repair Kit) and the count of
# that item. granted and used are ghost counters for the laws: every item ever given and spent.
type Kit is Data:
  K{hps: List<&2, Nat>, stock: Nat, granted: Nat, used: Nat}

def stock(k: Kit) -> Nat:
  match k:
    case K{hps, stock, granted, used}:
      stock

def hps(k: Kit) -> List<&2, Nat>:
  match k:
    case K{hps, stock, granted, used}:
      hps

# use_game_store_response: some of the item, no more than is owned, and it must change a bot.
def accepted(+i: Item, +q: Nat, +k: Kit) -> Bool:
  Bool.and(changed(i, q, hps(k)), Bool.and(Nat.is_ge(q, 1n), Nat.is_le(q, stock(k))))

def use_if(ok: Bool, +i: Item, +q: Nat, k: Kit) -> Kit:
  match ok:
    case False{}:
      k
    case True{}:
      match k:
        case K{hps, stock, granted, used}:
          K{heal_all(i, q, hps), Nat.sub(stock, q), granted, Nat.add(q, used)}

def use(+i: Item, +q: Nat, +k: Kit) -> Kit:
  use_if(accepted(i, q, k), i, q, k)

# The most of one item a profile holds (fakeserver.lbl changed_count). A saved count of
# sentinel or more is an old save with unlimited kits, which reads as the starting grant.
def max_count() -> Nat:
  998n

def sentinel() -> Nat:
  999n

def add_one(+c: Nat) -> Nat:
  Nat.min(1n+c, max_count())

def reward(k: Kit) -> Kit:
  match k:
    case K{hps, stock, granted, used}:
      K{hps, add_one(stock), 1n+granted, used}

# fakeserver.lbl record_win, grant_clear_rewards: what one won encounter gives.
def boss_only(boss: Bool) -> Nat:
  match boss:
    case True{}:
      1n
    case False{}:
      0n

def clear_reward(first: Bool, boss: Bool, i: Item) -> Nat:
  match first:
    case False{}:
      0n
    case True{}:
      match i:
        case Repair{}:
          1n
        case TeamRepair{}:
          boss_only(boss)
        case Revive{}:
          boss_only(boss)

# The bot in one place of the list ends a quest fight.
def fight_at(hps: List<&2, Nat>, place: Nat, +won: Bool, +v: Nat) -> List<&2, Nat>:
  match hps:
    case Nil{}:
      []
    case Con{h, rest}:
      match place:
        case 0n:
          after_quest(won, v) <> rest
        case 1n+p:
          h <> fight_at(rest, p, won, v)

type KitEvent is Data:
  Fight{place: Nat, won: Bool, reported: Nat}
  Use{amount: Nat}
  Reward{}

def fought(place: Nat, +won: Bool, +v: Nat, k: Kit) -> Kit:
  match k:
    case K{hps, stock, granted, used}:
      K{fight_at(hps, place, won, v), stock, granted, used}

def apply(+i: Item, e: KitEvent, +k: Kit) -> Kit:
  match e:
    case Fight{place, won, reported}:
      fought(place, won, reported, k)
    case Use{amount}:
      use(i, amount, k)
    case Reward{}:
      reward(k)

def run(es: List<&2, KitEvent>, +i: Item, +k: Kit) -> Kit:
  match es:
    case Nil{}:
      k
    case Con{e, rest}:
      run(rest, i, apply(i, e, k))

# What the laws check of a whole history.
def all_bounded(hps: List<&2, Nat>) -> Bool:
  match hps:
    case Nil{}:
      True{}
    case Con{h, rest}:
      Bool.and(Nat.is_le(h, 100n), all_bounded(rest))

def bounded(k: Kit) -> Bool:
  all_bounded(hps(k))

def funded(k: Kit) -> Bool:
  match k:
    case K{hps, stock, granted, used}:
      Nat.is_le(Nat.add(stock, used), granted)
