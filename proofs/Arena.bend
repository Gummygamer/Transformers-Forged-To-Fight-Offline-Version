import Base

# Inputs to deterministic arena and time selection. Empty means use the fallback.
type Selection is Data:
  Fallback{}
  Draw{pool: List<&2, String>, seed: Nat}

def defaults() -> List<&2, String>:
  ["chicago", "hongkong", "karnak", "mine", "rust"]

def resolve(vary: Bool, pool: List<&2, String>) -> List<&2, String>:
  match vary:
    case False{}:
      []
    case True{}:
      match pool:
        case Nil{}:
          defaults()
        case Con{h, t}:
          Con{h, t}

# 1.1.2 folds to 112 + 11 + 1 = 124.
def preview(pool: List<&2, String>, row: Nat) -> Selection:
  match pool:
    case Nil{}:
      Fallback{}
    case Con{h, t}:
      Draw{Con{h, t}, Nat.add(Nat.add(Nat.mul(124n, 31n), Nat.mul(row, 17n)), 7n)}

def battle(vary: Bool, pool: List<&2, String>, x: Nat) -> Selection:
  match vary:
    case False{}:
      Fallback{}
    case True{}:
      match pool:
        case Nil{}:
          Draw{defaults(), Nat.add(Nat.add(3844n, Nat.mul(x, 17n)), 7n)}
        case Con{h, t}:
          Draw{Con{h, t}, Nat.add(Nat.add(3844n, Nat.mul(x, 17n)), 7n)}
