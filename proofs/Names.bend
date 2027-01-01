import Base

# Model of the name limits: Server/fakeserver.lbl clean_nickname and Server/social.lbl
# letter_count and valid_fields, on text that is already trimmed. A letter has a code point
# and a width, the bytes UTF-8 needs for it (1 Latin, 2 Cyrillic, 3 Chinese). The client
# limits letters, so no rule may look at the width.
type Letter is Data:
  L{code: Nat, width: Nat}

def letters(xs: List<&2, Letter>) -> Nat:
  match xs:
    case Nil{}:
      0n
    case Con{x, rest}:
      1n+letters(rest)

# The same text in a script whose letters take extra more bytes.
def widen(+extra: Nat, xs: List<&2, Letter>) -> List<&2, Letter>:
  match xs:
    case Nil{}:
      []
    case Con{L{c, w}, rest}:
      Con{L{c, Nat.add(extra, w)}, widen(extra, rest)}

def one_of(+c: Nat, xs: List<&2, Nat>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{x, rest}:
      Nat.is_eq(x, c) || one_of(c, rest)

# The characters clean_nickname refuses: space | , newline return tab " and backslash.
# | and newline separate the fields and lines of the files that store the name.
def separators() -> List<&2, Nat>:
  [32n, 124n, 44n, 10n, 13n, 9n, 34n, 92n]

def has_separator(xs: List<&2, Letter>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{L{c, w}, rest}:
      one_of(c, separators()) || has_separator(rest)

def within(+low: Nat, +n: Nat, +high: Nat) -> Bool:
  Nat.is_le(low, n) && Nat.is_le(n, high)

def nick_ok(+xs: List<&2, Letter>) -> Bool:
  Bool.not(has_separator(xs)) && within(3n, letters(xs), 16n)

def keep_if(ok: Bool, xs: List<&2, Letter>) -> List<&2, Letter>:
  match ok:
    case False{}:
      []
    case True{}:
      xs

# fakeserver.lbl clean_nickname: the name itself, or nothing when it is refused.
def clean(+xs: List<&2, Letter>) -> List<&2, Letter>:
  keep_if(nick_ok(xs), xs)

# A field of an alliance request: absent, or a text.
type Field is Data:
  Absent{}
  Given{text: List<&2, Letter>}

def field_ok(creating: Bool, f: Field, +low: Nat, +high: Nat) -> Bool:
  match creating f:
    case False{} Absent{}:
      True{}
    case True{} Absent{}:
      within(low, 0n, high)
    case _ Given{xs}:
      within(low, letters(xs), high)

# social.lbl valid_fields: a name of 1 to 24 letters and a tag of 2 to 5. Only an edit may leave one out.
def alliance_ok(+creating: Bool, name: Field, tag: Field) -> Bool:
  field_ok(creating, name, 1n, 24n) && field_ok(creating, tag, 2n, 5n)
