///|
/// All source offsets are UTF-16 code units, as in HTMLInputElement. Never
/// place the cursor between the high and low half of a supplementary character.
fn boundary(s : String, n : Int32) -> Int32 {
  if n <= 0 {
    return 0
  }
  if n >= s.length() {
    return s.length()
  }
  if s.get_char(n) is None {
    n - 1
  } else {
    n
  }
}

///|
fn previous(s : String, n : Int32) -> Int32 {
  boundary(s, n - 1)
}

///|
fn following(s : String, n : Int32) -> Int32 {
  match s.get_char(n) {
    Some(c) => if c.is_bmp() { n + 1 } else { n + 2 }
    None => s.length()
  }
}

///|
fn part(s : String, start : Int32, end : Int32) -> String {
  s[start:end].to_owned()
}

///|
fn word_end(s : String, start : Int32) -> Int32 {
  let mut i = start
  while s.get_char(i) is Some(ch) && ch.is_ascii_alphabetic() {
    i += 1
  }
  i
}

///|
fn command_end(s : String, start : Int32) -> Int32 {
  let end = word_end(s, start + 1)
  if end == start + 1 {
    following(s, end)
  } else {
    end
  }
}

///|
fn builtin(s : String) -> Bool {
  match s {
    "sin"
    | "cos"
    | "tan"
    | "cot"
    | "sec"
    | "csc"
    | "arcsin"
    | "arccos"
    | "arctan"
    | "exp"
    | "ln"
    | "log"
    | "min"
    | "max"
    | "sinh"
    | "cosh"
    | "tanh" => true
    _ => false
  }
}

///|
/// Expand calculator notation for a LaTeX consumer, preserving the original
/// source for editing and copy. Never substitute inside control words.
/// Plain sqrt(...) and abs(...) use operatorname to preserve the extent
/// of nested parentheses without guessing a closing brace.
pub fn to_latex(source : String) -> String {
  let s = source.trim().to_owned()
  let n = s.length()
  let buf = StringBuilder()
  let mut i = 0
  while i < n {
    let ch = s.get_char(i).unwrap()
    if ch == '\\' {
      let end = command_end(s, i)
      let cmd = part(s, i, end)
      // Text and named operators must survive calculator shorthand.
      if cmd is ("\\text" | "\\operatorname" | "\\mathrm" | "\\begin" | "\\end") &&
        s.get_char(end) == Some('{') {
        let mut j = end + 1
        let mut level = 1
        while j < n && level > 0 {
          match s.get_char(j) {
            Some('\\') => {
              j = command_end(s, j)
              continue
            }
            Some('{') => level += 1
            Some('}') => level -= 1
            _ => ()
          }
          j = following(s, j)
        }
        buf.write_string(part(s, i, j))
        i = j
        continue
      }
      match cmd {
        "\\(" | "\\)" | "\\[" | "\\]" => ()
        "\\sqrt" if s.get_char(end) == Some('(') =>
          buf.write_string("\\operatorname{sqrt}")
        _ => buf.write_string(cmd)
      }
      i = end
    } else if ch.is_ascii_alphabetic() {
      let end = word_end(s, i)
      let name = part(s, i, end)
      let call = s.get_char(end) == Some('(')
      if name == "pi" ||
        (
          builtin(name) &&
          (call || s.get_char(end) == Some(' ') || s.get_char(end) == Some('^'))
        ) {
        buf.write_char('\\')
        buf.write_string(name)
      } else if call &&
        (name == "sqrt" || name == "abs" || name == "floor" || name == "ceil") {
        buf.write_string("\\operatorname{" + name + "}")
      } else {
        buf.write_string(name)
      }
      i = end
    } else {
      match ch {
        '$' => if i != 0 && i + 1 != n { buf.write_char(ch) }
        '−' | '–' => buf.write_char('-')
        '×' | '⋅' | '·' => buf.write_char('*')
        '÷' => buf.write_char('/')
        'π' => buf.write_string("\\pi ")
        '∞' => buf.write_string("\\infty ")
        '≥' => buf.write_string("\\ge ")
        '≤' => buf.write_string("\\le ")
        '≠' => buf.write_string("\\ne ")
        '^' if s.get_char(i + 1) is Some(d) &&
          d.is_ascii_digit() &&
          s.get_char(i + 2) is Some(next) &&
          next.is_ascii_digit() => {
          // Structured bare scripts bind one TeX atom. Keep a following
          // baseline digit separate from a calculator's number token.
          buf.write_string("^{" + d.to_string() + "}")
          i += 1
        }
        '²' => buf.write_string("^{2}")
        '³' => buf.write_string("^{3}")
        '√' =>
          match s.get_char(i + 1) {
            Some('(') => buf.write_string("\\operatorname{sqrt}")
            Some('{') => buf.write_string("\\sqrt")
            Some(c) if c.is_ascii_alphabetic() || c.is_ascii_digit() => {
              let mut end = i + 2
              if c.is_ascii_digit() {
                while s.get_char(end) is Some(v) &&
                      (v.is_ascii_digit() || v == '.') {
                  end += 1
                }
              }
              buf.write_string("\\sqrt{" + part(s, i + 1, end) + "}")
              i = end
              continue
            }
            _ => buf.write_string("\\sqrt ")
          }
        '<' | '>' if s.get_char(i + 1) == Some('=') => {
          buf.write_string(if ch == '<' { "\\le " } else { "\\ge " })
          i += 1
        }
        _ => buf.write_char(ch)
      }
      i += if ch.is_bmp() { 1 } else { 2 }
    }
  }
  buf.to_string()
}
