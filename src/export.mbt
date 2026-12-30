///|
/// Export from the inert presentation tree. Literal text is always escaped,
/// including strings that look like markup or Typst code.
fn xml_string(s : String) -> String {
  let out = StringBuilder()
  for c in s {
    match c {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      '"' => out.write_string("&quot;")
      '\'' => out.write_string("&apos;")
      _ if c.to_int() < 32 || (c.to_int() >= 65534 && c.to_int() <= 65535) =>
        out.write_char(' ')
      _ => out.write_char(c)
    }
  }
  out.to_string()
}

///|
fn quoted(s : String) -> String {
  let out = StringBuilder()
  out.write_char('"')
  for ch in s {
    if ch == '"' || ch == '\\' {
      out.write_char('\\')
    }
    out.write_char(if ch.to_int() < 32 { ' ' } else { ch })
  }
  out.write_char('"')
  out.to_string()
}

///|
fn markup(tag : String, content : String) -> String {
  "<" + tag + ">" + content + "</" + tag + ">"
}

///|
fn export_glyph(role : Role, s : String, ml : Bool) -> String {
  if ml {
    return match role {
      Space => if s.is_empty() { "" } else { "<mspace width=\"0.17em\"/>" }
      Variable => markup("mi", xml_string(s))
      Digit if s != "∞" => markup("mn", xml_string(s))
      Function => "<mi mathvariant=\"normal\">" + xml_string(s) + "</mi>"
      Literal => markup("mtext", xml_string(s))
      Large => "<mo largeop=\"true\">" + xml_string(s) + "</mo>"
      _ => markup("mo", xml_string(s))
    }
  }
  match role {
    Space => ""
    Function if s is ("asin" | "acos" | "atan") => "arc" + s[1:].to_owned()
    Function if operator_alias(s) is Some(_) => quoted(s)
    Function if builtin(s) || s is ("sqrt" | "abs" | "ceil" | "floor") => s
    Function | Literal => quoted(s)
    Variable =>
      match s {
        "π" => "pi"
        "θ" => "theta"
        "α" => "alpha"
        "β" => "beta"
        "γ" => "gamma"
        "λ" => "lambda"
        "ω" => "omega"
        "φ" => "phi"
        _ => s
      }
    _ =>
      match s {
        "∑" => "sum"
        "∏" => "product"
        "∫" => "integral"
        "∞" => "infinity"
        "−" => "-"
        "·" => "dot"
        "×" => "times"
        "{" | "}" | "/" | "[" | "]" => "\\" + s
        _ => s
      }
  }
}

///|
/// Attach a pair of scripts to a single base regardless of source order.
/// In MathML sums and products take limits above and below the operator.
fn with_scripts(
  base : String,
  lower : String?,
  upper : String?,
  limit : Bool,
  ml : Bool,
) -> String {
  if !ml {
    let l = match lower {
      Some(t) => "_(" + t + ")"
      None => ""
    }
    let h = match upper {
      Some(t) => "^(" + t + ")"
      None => ""
    }
    return base + l + h
  }
  match (lower, upper) {
    (None, None) => base
    (Some(l), None) => markup(if limit { "munder" } else { "msub" }, base + l)
    (None, Some(h)) => markup(if limit { "mover" } else { "msup" }, base + h)
    (Some(l), Some(h)) =>
      markup(if limit { "munderover" } else { "msubsup" }, base + l + h)
  }
}

///|
fn export_sequence(parts : Array[Layout], ml : Bool) -> String {
  let out = []
  let mut i = 0
  while i < parts.length() {
    let mut base = if ml { "<mrow/>" } else { "\"\"" }
    match parts[i].shape {
      Script(_, _) => ()
      Glyph(Space, _) => {
        let space = export_node(parts[i], ml)
        if !space.is_empty() {
          out.push(space)
        }
        i += 1
        continue
      }
      Glyph(Digit, s) if s != "∞" => {
        let digits = StringBuilder()
        while i < parts.length() &&
              parts[i].shape is Glyph(Digit, d) &&
              d != "∞" {
          digits.write_string(d)
          i += 1
        }
        base = export_glyph(Digit, digits.to_string(), ml)
      }
      _ => {
        base = export_node(parts[i], ml)
        i += 1
      }
    }
    let mut upper = None
    let mut lower = None
    while i < parts.length() && parts[i].shape is Script(body, up) {
      if (up && upper is Some(_)) || (!up && lower is Some(_)) {
        break
      }
      let child = export_node(body, ml)
      if up {
        upper = Some(child)
      } else {
        lower = Some(child)
      }
      i += 1
    }
    out.push(with_scripts(base, lower, upper, false, ml))
  }
  if ml {
    markup("mrow", out.join(""))
  } else {
    out.join(" ")
  }
}

///|
fn export_node(node : Layout, ml : Bool) -> String {
  match node.shape {
    Glyph(role, s) => export_glyph(role, s, ml)
    Row(parts) => export_sequence(parts, ml)
    Fraction(a, b) => {
      let n = export_node(a, ml)
      let d = export_node(b, ml)
      if ml {
        markup("mfrac", n + d)
      } else {
        "frac(" + n + ", " + d + ")"
      }
    }
    Radical(body, index) => {
      let x = export_node(body, ml)
      match index {
        Some(root) => {
          let n = export_node(root, ml)
          if ml {
            markup("mroot", x + n)
          } else {
            "root(" + n + ", " + x + ")"
          }
        }
        None => if ml { markup("msqrt", x) } else { "sqrt(" + x + ")" }
      }
    }
    Group(body) => {
      let x = export_node(body, ml)
      if ml {
        x
      } else {
        "(" + x + ")"
      }
    }
    Script(_, _) => export_sequence([node], ml)
    Limits(symbol, _, scripts) => {
      let mut lower = None
      let mut upper = None
      for script in scripts {
        if script.shape is Script(body, up) {
          let x = export_node(body, ml)
          if up {
            upper = Some(x)
          } else {
            lower = Some(x)
          }
        }
      }
      with_scripts(export_glyph(Large, symbol, ml), lower, upper, true, ml)
    }
    Cases(rows) => {
      let cells = rows.map(pair => {
        let x = export_node(pair.0, ml)
        let condition = export_node(pair.1, ml)
        if ml {
          markup("mtr", markup("mtd", x) + markup("mtd", condition))
        } else {
          x + " & " + condition
        }
      })
      if ml {
        markup(
          "mrow",
          "<mo stretchy=\"true\">{</mo><mtable columnalign=\"left left\">" +
          cells.join("") +
          "</mtable>",
        )
      } else {
        "cases(" + cells.join(", ") + ")"
      }
    }
  }
}

///|
/// A complete block math expression, including the two dollar delimiters.
pub fn Field::typst(self : Field) -> String {
  "$ " + export_node(self.tree, false) + " $"
}

///|
/// Presentation MathML with a self-contained namespace declaration.
pub fn Field::mathml(self : Field) -> String {
  "<math xmlns=\"http://www.w3.org/1998/Math/MathML\" display=\"block\">" +
  export_node(self.tree, true) +
  "</math>"
}
