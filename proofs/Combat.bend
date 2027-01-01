import Base
import ./Abilities.bend as A

# Model of the combat numbers in Server/gamedata.lbl: class_ring, next_class,
# class_attack_bonus, class_attack_penalty and fighter_combat_pairs. The values themselves
# are generated into Data.bend, in hundredths.

type Edge is Data:
  Beats{winner: String, loser: String}

# Who beats whom as the game's own loading tips tell the player (ID_LOADING_TIPS_20 to 25).
def tips() -> List<&2, Edge>:
  [Beats{"scou", "tech"}, Beats{"tech", "demo"}, Beats{"demo", "tact"}, Beats{"tact", "braw"}, Beats{"braw", "warr"}, Beats{"warr", "scou"}]

# gamedata.lbl next_class: each class beats the next one of the ring, the last beats the first.
def wheel_from(ring: List<&2, String>, +first: String) -> List<&2, Edge>:
  match ring:
    case Nil{}:
      []
    case Con{+a, rest}:
      match rest:
        case Nil{}:
          [Beats{a, first}]
        case Con{+b, +more}:
          Con{Beats{a, b}, wheel_from(Con{b, more}, first)}

def wheel(ring: List<&2, String>) -> List<&2, Edge>:
  match ring:
    case Nil{}:
      []
    case Con{+a, +rest}:
      wheel_from(Con{a, rest}, a)

def winners(es: List<&2, Edge>) -> List<&2, String>:
  match es:
    case Nil{}:
      []
    case Con{Beats{w, l}, rest}:
      Con{w, winners(rest)}

def losers(es: List<&2, Edge>) -> List<&2, String>:
  match es:
    case Nil{}:
      []
    case Con{Beats{w, l}, rest}:
      Con{l, losers(rest)}

def beats(es: List<&2, Edge>, +a: String, +b: String) -> Bool:
  match es:
    case Nil{}:
      False{}
    case Con{Beats{w, l}, rest}:
      Bool.and(String.eq(w, a), String.eq(l, b)) || beats(rest, a, b)

# No edge of es has its reverse in all.
def one_way(es: List<&2, Edge>, +all: List<&2, Edge>) -> Bool:
  match es:
    case Nil{}:
      True{}
    case Con{Beats{+w, +l}, rest}:
      Bool.not(beats(all, l, w)) && one_way(rest, all)

type Matchup is Data:
  Strong{}
  Even{}
  Weak{}

# The client multiplies attack by 1 + class_power * bonus. In hundredths, with class_power 1.
def share(m: Matchup, +bonus: Nat, +penalty: Nat) -> Nat:
  match m:
    case Strong{}:
      Nat.add(100n, bonus)
    case Even{}:
      100n
    case Weak{}:
      Nat.sub(100n, penalty)

def damage(+attack: Nat, m: Matchup, +bonus: Nat, +penalty: Nat) -> Nat:
  Nat.mul(attack, share(m, bonus, penalty))

def within(+low: Nat, +x: Nat, +high: Nat) -> Bool:
  Nat.is_le(low, x) && Nat.is_le(x, high)
