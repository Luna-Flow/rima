///|
/// Find the left operand of a typed slash. Delimited expressions and scripts
/// are units. Keep a leading sign and any additive prefix outside the fraction.
fn operand_start(s : String, pos : Int32) -> Int32 {
  let mut i = pos
  while i > 0 && s.get_char(i - 1) == Some(' ') {
    i -= 1
  }
  let mut count = 0
  while i > 0 {
    let left = previous(s, i)
    let c = s.get_char(left).unwrap()
    if c == '²' || c == '³' {
      i = left
      continue
    }
    if c == ')' || c == '}' || c == ']' {
      let open = if c == ')' { '(' } else if c == '}' { '{' } else { '[' }
      let mut depth = 1
      let mut j = left
      while j > 0 && depth > 0 {
        j = previous(s, j)
        match s.get_char(j) {
          Some(v) if v == c => depth += 1
          Some(v) if v == open => depth -= 1
          _ => ()
        }
      }
      if depth != 0 {
        return pos
      }
      i = j
      if i > 0 && s.get_char(i - 1) is Some('^' | '_') {
        i -= 1
        continue
      }
      if c == '}' && i > 0 && s.get_char(i - 1) == Some('}') && count == 0 {
        count += 1
        continue
      }
      let mut k = if c == ')' &&
        i >= 5 &&
        s.get_char(i - 5) == Some('a') &&
        part(s, i - 5, i) == "atan2" {
        i - 1
      } else {
        i
      }
      while k > 0 && s.get_char(k - 1) is Some(ch) && ch.is_ascii_alphabetic() {
        k -= 1
      }
      if k > 0 && s.get_char(k - 1) == Some('\\') {
        return k - 1
      }
      if k < i && builtin(part(s, k, i)) {
        return k
      }
      return i
    }
    if c.is_ascii_digit() || c == '.' {
      i = left
      while i > 0 &&
            s.get_char(i - 1) is Some(v) &&
            (v.is_ascii_digit() || v == '.') {
        i -= 1
      }
    } else if c.is_ascii_alphabetic() || !c.is_ascii() {
      i = left
      let mut k = left
      while k > 0 && s.get_char(k - 1) is Some(v) && v.is_ascii_alphabetic() {
        k -= 1
      }
      if k > 0 && s.get_char(k - 1) == Some('\\') {
        i = k - 1
      }
      if part(s, k, pos) == "pi" {
        i = k
      }
    } else {
      return pos
    }
    if i > 0 && s.get_char(i - 1) is Some('^' | '_') {
      i -= 1
    } else {
      return i
    }
  }
  i
}

///|
pub fn Field::fraction(self : Field) -> Field {
  let (a, b) = self.range()
  let start = if a == b { operand_start(self.source, a) } else { a }
  if start == b {
    self.template("\\frac{#?}{}")
  } else {
    // Splice against the original field, so undo restores the original caret.
    let value = "\\frac{" + part(self.source, start, b) + "}{}"
    self.splice(start, b, value, value.length() - 1)
  }
}

///|
pub fn Field::wrap(self : Field, prefix : String, suffix : String) -> Field {
  let (a, b) = self.range()
  let middle = self.selected()
  let next = prefix + middle + suffix
  self.splice(a, b, next, if a == b { prefix.length() } else { next.length() })
}

///|
fn Field::at_slot_end(self : Field, kind : String) -> Bool {
  let slot = self.slots[self.active_slot()]
  slot.kind == kind &&
  self.head == slot.end &&
  self.head > slot.start &&
  self.focus_stop + 1 < self.stops.length()
}

///|
/// Handle a single keystroke with calculator conventions. Use insert for
/// programmatic LaTeX, paste and IME commits so they are not interpreted twice.
pub fn Field::type_key(self : Field, key : String) -> Field {
  let s = self.source
  let pos = self.head
  if self.anchor == pos {
    if (key == ")" || key == "}" || key == "]") &&
      s.get_char(pos) == key.get_char(0) {
      return self.place(pos + 1)
    }
    if key == "(" && pos >= 4 && part(s, pos - 4, pos) == "sqrt" {
      let start = if pos >= 5 && s.get_char(pos - 5) == Some('\\') {
        pos - 5
      } else {
        pos - 4
      }
      return self.splice(start, pos, "\\sqrt{}", 6)
    }
    if key == ")" && self.at_slot_end("radicand") {
      return self.step(true)
    }
    if key == " " &&
      self.active_slot() != 0 &&
      self.slots[self.active_slot()].end == pos {
      return self.step(true)
    }
    if key == " " && s.get_char(pos) is Some('}' | ')') {
      return self.step(true)
    }
    if (
        key == "+" ||
        key == "-" ||
        key == "*" ||
        key == "/" ||
        key == "=" ||
        key == ")" ||
        key == "<" ||
        key == ">"
      ) &&
      self.at_slot_end("superscript") {
      return self.step(true).type_key(key)
    }
  }
  match key {
    "/" => self.fraction()
    "(" => self.wrap("(", ")")
    "[" => self.wrap("[", "]")
    "√" => self.wrap("\\sqrt{", "}")
    "^" | "_" if self.anchor == pos => self.wrap(key + "{", "}")
    "^" | "_" => self.template("(#@)" + key + "{#?}")
    _ => self.insert(key)
  }
}

///|
/// Empty structures are removed together. At a nonempty group boundary first
/// enter the group instead of leaving an unmatched structural delimiter.
pub fn Field::erase(self : Field, forward~ : Bool = false) -> Field {
  if self.anchor != self.head {
    return self.insert("")
  }
  let p = self.head
  let s = self.source
  if (!forward && self.focus_stop == 0) ||
    (forward && self.focus_stop == self.stops.length() - 1) {
    return self
  }
  if p > 0 &&
    (s.get_char(p - 1), s.get_char(p))
    is ((Some('('), Some(')')) | (Some('['), Some(']'))) {
    return self.splice(p - 1, p + 1, "", 0)
  }
  if p > 0 && s.get_char(p - 1) == Some('{') && s.get_char(p) == Some('}') {
    if p >= 6 && part(s, p - 6, p) == "\\sqrt{" {
      return self.splice(p - 6, p + 1, "", 0)
    }
    if p >= 2 && s.get_char(p - 2) is Some('^' | '_') {
      return self.splice(p - 2, p + 1, "", 0)
    }
    if p >= 6 && p + 3 <= s.length() && part(s, p - 6, p + 3) == "\\frac{}{}" {
      return self.splice(p - 6, p + 3, "", 0)
    }
    if p >= 8 && part(s, p - 8, p + 1) == "\\frac{}{}" {
      return self.splice(p - 8, p + 1, "", 0)
    }
    // Leave an empty slot editable and let the next key move to its neighbor.
    return self.step(forward)
  }
  let target = self.neighbor(forward)
  if self.stops[target].owner != self.active_slot() {
    return self.move_to(target, false)
  }
  let q = self.stops[target].at
  let (a, b) = if forward { (p, q) } else { (q, p) }
  let removed = part(s, a, b)
  if removed.contains("{") || removed.contains("}") {
    return self.place(q)
  }
  self.splice(a, b, "", 0)
}

///|
/// Apply a named math key or type a literal key in the selected slot.
pub fn Field::keypad(f : Field, key : String) -> Field {
  match key {
    "left" => f.step(false)
    "right" => f.step(true)
    "erase" => f.erase()
    "squared" =>
      if f.head == f.anchor {
        f.insert("^{2}")
      } else {
        f.template("(#@)^{2}")
      }
    "power" => f.type_key("^")
    "frac" => f.fraction()
    "sqrt" => f.wrap("\\sqrt{", "}")
    "cube" => f.wrap("\\sqrt[3]{", "}")
    "abs" => f.wrap("\\left|", "\\right|")
    "pi" => f.insert("\\pi ")
    "sum" => f.template("\\sum_{k=0}^{#?}{}")
    "prod" => f.template("\\prod_{k=1}^{#?}{}")
    "logbase" => f.template("\\log_{#?}(#@)")
    "sin"
    | "cos"
    | "tan"
    | "cot"
    | "arcsin"
    | "arccos"
    | "arctan"
    | "ln"
    | "log"
    | "exp"
    | "min"
    | "max" => f.wrap("\\" + key + "(", ")")
    _ => f.type_key(key)
  }
}
