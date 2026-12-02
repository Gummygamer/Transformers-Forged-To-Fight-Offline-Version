import Base

# Model of Server/gacha.lbl: one crystal box, its free timer and its unopened crystals.
# count: unopened crystals (token_count). free: the second the next free crystal can be
# claimed, 0 = ready now (free_time). claimed and opened are ghost counters for the laws
# (the server keeps neither): every crystal ever claimed and every crystal ever opened.
type Box is Data:
  G{count: Nat, free: Nat, claimed: Nat, opened: Nat}

def fresh() -> Box:
  G{0n, 0n, 0n, 0n}

def count(b: Box) -> Nat:
  match b:
    case G{count, free, claimed, opened}:
      count

def free(b: Box) -> Nat:
  match b:
    case G{count, free, claimed, opened}:
      free

def claimed(b: Box) -> Nat:
  match b:
    case G{count, free, claimed, opened}:
      claimed

def opened(b: Box) -> Nat:
  match b:
    case G{count, free, claimed, opened}:
      opened

# gacha.lbl claimable: at == 0 or now > at
def claimable(+now: Nat, +at: Nat) -> Bool:
  Nat.is_eq(at, 0n) || Nat.is_lt(at, now)

def one_if(b: Bool) -> Nat:
  match b:
    case False{}:
      0n
    case True{}:
      1n

def claim_if(ok: Bool, +now: Nat, +period: Nat, b: Box) -> Box:
  match ok:
    case False{}:
      b
    case True{}:
      match b:
        case G{count, free, claimed, opened}:
          G{1n+count, Nat.add(now, period), 1n+claimed, opened}

# gacha.lbl claim_free_at: a ready free crystal adds one token and restarts the timer
# at now + period; a claim before the timer ends is refused and changes nothing.
def claim(+now: Nat, +period: Nat, +b: Box) -> Box:
  claim_if(claimable(now, free(b)), now, period, b)

# The most crystals one request may open (gacha.lbl max_spins).
def max_spins() -> Nat:
  10n

# gacha.lbl pick_with: spins <= token_count and 1 <= spins <= max_spins
def affordable(+n: Nat, +c: Nat) -> Bool:
  Bool.and(Nat.is_le(n, c), Bool.and(Nat.is_ge(n, 1n), Nat.is_le(n, max_spins())))

# Spend n crystals, one at a time: each one leaves count and joins opened.
def spend(n: Nat, c: Nat, +f: Nat, +k: Nat, o: Nat) -> Box:
  match n:
    case 0n:
      G{c, f, k, o}
    case 1n+p:
      match c:
        case 0n:
          G{0n, f, k, o}
        case 1n+q:
          spend(p, q, f, k, 1n+o)

def pick_if(ok: Bool, n: Nat, b: Box) -> Box:
  match ok:
    case False{}:
      b
    case True{}:
      match b:
        case G{count, free, claimed, opened}:
          spend(n, count, free, claimed, opened)

# gacha.lbl pick_with: open n crystals when affordable; otherwise refuse and change nothing.
def pick(+n: Nat, +b: Box) -> Box:
  pick_if(affordable(n, count(b)), n, b)

# The ledger the laws check: unopened crystals are the claimed ones less the opened ones.
def balanced(+b: Box) -> Bool:
  Nat.is_eq(Nat.add(count(b), opened(b)), claimed(b))

type BoxEvent is Data:
  Claim{now: Nat}
  Pick{spins: Nat}

def apply(+period: Nat, e: BoxEvent, +b: Box) -> Box:
  match e:
    case Claim{now}:
      claim(now, period, b)
    case Pick{spins}:
      pick(spins, b)

def run(es: List<&2, BoxEvent>, +period: Nat, +b: Box) -> Box:
  match es:
    case Nil{}:
      b
    case Con{e, rest}:
      run(rest, period, apply(period, e, b))

# Prizes. gacha.lbl ore_prize, spark_prize, bot_prize and prize_items: the items one
# opened crystal puts in the inventory, for a roll from 0 to 99.
type Crystal is Data:
  Ore{}
  Spark{}
  Bot{}

def ore_quantity(a: Bool, b: Bool, c: Bool) -> Nat:
  match a:
    case True{}:
      5n
    case False{}:
      match b:
        case True{}:
          3n
        case False{}:
          match c:
            case True{}:
              2n
            case False{}:
              1n

# ore: < 40 five tier 1, < 70 three tier 2, < 90 two class tier 2, else one tier 3.
# spark: one Spark. bot: a duplicate bot, paid as one Spark of its class.
def items(k: Crystal, +roll: Nat) -> Nat:
  match k:
    case Ore{}:
      ore_quantity(Nat.is_lt(roll, 40n), Nat.is_lt(roll, 70n), Nat.is_lt(roll, 90n))
    case Spark{}:
      1n
    case Bot{}:
      1n

# One shown prize per opened crystal (the items list of the pick reply).
def prizes(+k: Crystal, rolls: List<&2, Nat>) -> List<&2, Nat>:
  match rolls:
    case Nil{}:
      []
    case Con{r, rest}:
      items(k, r) <> prizes(k, rest)
