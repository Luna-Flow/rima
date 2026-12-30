///|
/// A lossless source span plus its presentation. The host can render the same
/// nodes with MathML, native glyphs or a UI toolkit. All text is plain text.
#derive(Eq)
pub struct Layout {
  start : Int32
  end : Int32
  shape : Shape
}

///|
#derive(Eq)
pub(all) enum Shape {
  Glyph(Role, String)
  Row(Array[Layout])
  Fraction(Layout, Layout)
  Radical(Layout, Layout?)
  Limits(String, Int32, Array[Layout])
  Cases(Array[(Layout, Layout)])
  Script(Layout, Bool) // true = superscript
  Group(Layout)
}

///|
#derive(Eq)
pub(all) enum Role {
  Variable
  Digit
  Operator
  Relation
  Function
  Delimiter
  Space
  Literal
  Large
}

///|
priv struct Reader {
  s : String
  mut pos : Int32
}

///|
fn command_glyph(name : String) -> Shape {
  match name {
    "pi" => Glyph(Variable, "π")
    "theta" => Glyph(Variable, "θ")
    "alpha" => Glyph(Variable, "α")
    "beta" => Glyph(Variable, "β")
    "gamma" => Glyph(Variable, "γ")
    "lambda" => Glyph(Variable, "λ")
    "omega" => Glyph(Variable, "ω")
    "phi" => Glyph(Variable, "φ")
    "infty" => Glyph(Digit, "∞")
    "exponentialE" => Glyph(Variable, "e")
    "imaginaryI" => Glyph(Variable, "i")
    "cdot" | "cdotp" => Glyph(Operator, "·")
    "times" => Glyph(Operator, "×")
    "div" => Glyph(Operator, "÷")
    "pm" => Glyph(Operator, "±")
    "ne" | "neq" => Glyph(Relation, "≠")
    "le" | "leq" => Glyph(Relation, "≤")
    "ge" | "geq" => Glyph(Relation, "≥")
    "sum" => Glyph(Large, "∑")
    "prod" => Glyph(Large, "∏")
    "int" => Glyph(Large, "∫")
    "lfloor" => Glyph(Delimiter, "⌊")
    "rfloor" => Glyph(Delimiter, "⌋")
    "lceil" => Glyph(Delimiter, "⌈")
    "rceil" => Glyph(Delimiter, "⌉")
    "lvert" | "rvert" | "vert" => Glyph(Delimiter, "|")
    "{" | "}" | "|" => Glyph(Delimiter, name)
    "," | ";" | " " | "!" | "quad" | "qquad" => Glyph(Space, " ")
    "left" | "right" | "displaystyle" => Glyph(Space, "")
    "sqrt" => Glyph(Function, "√")
    _ if builtin(name) => Glyph(Function, name)
    _ => Glyph(Literal, "\\" + name)
  }
}

///|
fn Reader::peek(self : Reader) -> Char? {
  self.s.get_char(self.pos)
}

///|
fn Reader::spaces(self : Reader) -> Unit {
  while self.peek() is Some(c) && c.is_ascii_whitespace() {
    self.pos += 1
  }
}

///|
/// Keep an incomplete group editable. A missing argument is a zero-length
/// row, so a renderer can still draw a slot and return an insertion offset.
fn Reader::argument(self : Reader, depth : Int32) -> Layout {
  self.spaces()
  match self.peek() {
    Some('{') => {
      self.pos += 1
      self.read_row(Some('}'), depth + 1)
    }
    None | Some('}') => { start: self.pos, end: self.pos, shape: Row([]), }
    _ => self.read_atom(depth + 1)
  }
}

///|
fn Reader::command(self : Reader, start : Int32, depth : Int32) -> Shape {
  let s = self.s
  self.pos = command_end(s, start)
  let name = part(s, start + 1, self.pos)
  match name {
    "sum" | "prod" => {
      let end = self.pos
      let scripts = []
      while scripts.length() < 2 && self.peek() is Some('^' | '_') {
        scripts.push(self.read_atom(depth + 1))
      }
      Limits(if name == "sum" { "∑" } else { "∏" }, end, scripts)
    }
    "frac" | "dfrac" | "tfrac" => {
      let a = self.argument(depth)
      let b = self.argument(depth)
      Fraction(a, b)
    }
    "sqrt" => {
      self.spaces()
      let index = if self.peek() == Some('[') {
        self.pos += 1
        Some(self.read_row(Some(']'), depth + 1))
      } else {
        None
      }
      if self.peek() == Some('(') {
        Glyph(Function, "√")
      } else {
        Radical(self.argument(depth), index)
      }
    }
    "left" | "right" if self.peek() is Some('(' | ')' | '[' | ']' | '|' | '.') => {
      let ch = self.peek().unwrap()
      self.pos += 1
      Glyph(Delimiter, if ch == '.' { "" } else { ch.to_string() })
    }
    "operatorname" | "text" | "mathrm" | "begin" | "end" | "placeholder" if self.peek() ==
      Some('{') => {
      let first = self.pos + 1
      self.pos = first
      while self.peek() is Some(c) && c != '}' {
        self.pos = following(s, self.pos)
      }
      let text = part(s, first, self.pos)
      if self.peek() == Some('}') {
        self.pos += 1
      }
      match (name, text) {
        ("begin", "cases") => self.cases(depth + 1)
        ("end", "cases") => Glyph(Space, "")
        ("placeholder", _) => Glyph(Literal, "□")
        _ => Glyph(Function, text)
      }
    }
    _ => command_glyph(name)
  }
}

///|
fn Reader::read_atom(self : Reader, depth : Int32) -> Layout {
  let start = self.pos
  let s = self.s
  let c = self.peek().unwrap()
  self.pos = following(s, self.pos)
  let shape : Shape = if depth >= 64 {
    // Stop recursive descent on untrusted input. Never discard the suffix.
    Glyph(Literal, c.to_string())
  } else {
    match c {
      '\\' => self.command(start, depth)
      '{' => Group(self.read_row(Some('}'), depth + 1))
      '^' | '_' => Script(self.argument(depth), c == '^')
      '²' | '³' =>
        Script(
          {
            start,
            end: self.pos,
            shape: Glyph(Digit, if c == '²' { "2" } else { "3" }),
          },
          true,
        )
      '-' | '−' => Glyph(Operator, "−")
      '*' | '⋅' => Glyph(Operator, "·")
      '+' | '×' | '·' | '÷' | '/' | '±' => Glyph(Operator, c.to_string())
      '<' | '>' if self.peek() == Some('=') => {
        self.pos += 1
        Glyph(Relation, if c == '<' { "≤" } else { "≥" })
      }
      '=' | '≤' | '≥' | '≠' | '<' | '>' => Glyph(Relation, c.to_string())
      '(' | ')' | '[' | ']' | '|' | '}' => Glyph(Delimiter, c.to_string())
      _ if c.is_ascii_digit() || c == '.' => Glyph(Digit, c.to_string())
      _ if c.is_whitespace() => Glyph(Space, " ")
      _ if c.is_ascii_alphabetic() => {
        // Only scan bounded runs so a long identifier cannot cause O(n²) work.
        let mut end = self.pos
        while end - start < 8 &&
              s.get_char(end) is Some(v) &&
              v.is_ascii_alphabetic() {
          end += 1
        }
        end = calculator_end(s, start, end)
        let name = part(s, start, end)
        let begins_word = start == 0 ||
          !(s.get_char(start - 1) is Some(prev) && prev.is_ascii_alphabetic())
        if begins_word && name == "pi" {
          self.pos = end
          Glyph(Variable, "π")
        } else if begins_word &&
          (
            builtin(name) ||
            name == "sqrt" ||
            name == "abs" ||
            name == "floor" ||
            name == "ceil"
          ) &&
          (s.get_char(end) is Some('(' | ' ' | '^') || end == s.length()) {
          self.pos = end
          Glyph(Function, name)
        } else {
          Glyph(Variable, c.to_string())
        }
      }
      'π' | 'θ' | 'α' | 'β' | 'γ' | 'λ' | 'ω' | 'φ' =>
        Glyph(Variable, c.to_string())
      _ => Glyph(Literal, c.to_string())
    }
  }
  { start, end: self.pos, shape, }
}

///|
fn Reader::read_row(self : Reader, stop : Char?, depth : Int32) -> Layout {
  let start = self.pos
  let items = []
  while self.pos < self.s.length() && self.peek() != stop {
    items.push(self.read_atom(depth))
  }
  let end = self.pos
  if self.pos < self.s.length() {
    self.pos += 1
  }
  { start, end, shape: Row(items), }
}

///|
/// Parse presentation only. Incomplete LaTeX is intentionally accepted.
pub fn layout(source : String) -> Layout {
  let reader : Reader = { s: source, pos: 0, }
  reader.read_row(None, 0)
}

///|
/// A case row ends only at an ungrouped alignment or row separator. Nested
/// commands consume their own arguments before we inspect the next token.
fn Reader::cases(self : Reader, depth : Int32) -> Shape {
  let rows = []
  fn cell() -> Layout {
    let start = self.pos
    let items = []
    while self.pos < self.s.length() {
      let tail = self.s[self.pos:]
      if tail.has_prefix("\\\\") ||
        tail.has_prefix("\\end{cases}") ||
        self.peek() == Some('&') {
        break
      }
      items.push(self.read_atom(depth))
    }
    { start, end: self.pos, shape: Row(items), }
  }
  while self.pos < self.s.length() {
    if self.s[self.pos:].has_prefix("\\end{cases}") {
      self.pos += 11
      break
    }
    let value = cell()
    if self.peek() == Some('&') {
      self.pos += 1
    }
    let condition = cell()
    rows.push((value, condition))
    if self.s[self.pos:].has_prefix("\\\\") {
      self.pos += 2
    } else if self.peek() == Some('&') {
      self.pos += 1
    }
  }
  Cases(rows)
}
