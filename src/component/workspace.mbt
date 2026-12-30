///|
fn Options::keypad_button(
  o : Options,
  m : State,
  name : String,
  emit : Emit[Action],
) -> Html {
  let (content, label) : (Html, String) = match name {
    "left" => (@html.text("←"), o.tr("Move left", "光标左移"))
    "right" => (@html.text("→"), o.tr("Move right", "光标右移"))
    "erase" => (@html.text("⌫"), o.tr("Backspace", "退格"))
    "enter" => (@html.text("↵"), o.tr("Done", "完成"))
    "squared" => (span(class="math-symbol", "x²"), o.tr("Square", "平方"))
    "power" => (span(class="math-symbol", "xⁿ"), o.tr("Power", "幂"))
    "sqrt" => (@html.text("√"), o.tr("Square root", "平方根"))
    "cube" => (@html.text("∛"), o.tr("Cube root", "立方根"))
    "frac" =>
      (
        span(class="fraction-key", [span("a"), span("b")]),
        o.tr("Fraction", "分式"),
      )
    "abs" =>
      (span(class="math-symbol", "|x|"), o.tr("Absolute value", "绝对值"))
    "pi" => (@html.text("π"), "π")
    "sum" => (@html.text("∑"), o.tr("Sum", "求和"))
    "prod" => (@html.text("∏"), o.tr("Product", "连乘"))
    "logbase" => (@html.text("logₙ"), o.tr("Log base", "对数底"))
    "-" => (@html.text("−"), "−")
    "*" => (@html.text("×"), "×")
    "/" => (@html.text("÷"), "÷")
    _ if name == "x" || name == "y" || name == "e" || m.page == 2 =>
      (span(class="math-symbol", name), name)
    _ => (@html.text(name), name)
  }
  let style = match name {
    "enter" => " enter"
    "left" | "right" | "erase" => " nav"
    "+" | "-" | "*" | "/" | "=" | "<" | ">" | "≥" | "≤" => " op"
    _ if name.length() > 2 &&
      name != "sqrt" &&
      name != "cube" &&
      name != "frac" &&
      name != "sum" &&
      name != "prod" => " fn"
    _ => ""
  }
  button(
    class="key" + style,
    title=label,
    attrs=Attrs::build()
      .aria_label(label)
      .attribute("data-key", name)
      .on_mousedown(e => {
        e.prevent_default()
        none
      }),
    on_click=emit(Key(name)),
    [content],
  )
}

///|
fn Options::workspace_keyboard(
  o : Options,
  m : State,
  emit : Emit[Action],
) -> Html {
  let keys = match m.page {
    1 =>
      [
        "sin", "cos", "tan", "ln", "log", "erase", "arcsin", "arccos", "arctan",
        "exp", "logbase", "e", "abs", "sqrt", "cube", "power", "sum", "prod", "<",
        "≤", "=", "≥", ">", "!", "x", "(", ")", "left", "right", "enter",
      ]
    2 =>
      [
        "a", "b", "c", "d", "e", "erase", "f", "g", "h", "i", "j", "k", "l", "m",
        "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "left",
        "right", "enter",
      ]
    _ =>
      [
        "x", "squared", "power", "sqrt", "frac", "erase", "7", "8", "9", "/", "(",
        ")", "4", "5", "6", "*", "sin", "cos", "1", "2", "3", "-", "pi", "=", "0",
        ".", "+", "left", "right", "enter",
      ]
  }
  let tabs = []
  for i, name in ["123", "ƒ(x)", "ABC"] {
    tabs.push(
      button(
        class="key-tab" + (if m.page == i { " current" } else { "" }),
        attrs=Attrs::build()
          .aria_pressed((i == m.page).to_string())
          .on_mousedown(e => {
            e.prevent_default()
            none
          }),
        on_click=emit(Page(i)),
        name,
      ),
    )
  }
  div(class="keyboard", [
    div(class="key-tabs", tabs),
    div(class="rima-keys", keys.map(k => o.keypad_button(m, k, emit))),
  ])
}

///|
let export_formats : Array[@field.Format] = [Latex, Typst, MathML, Svg]
