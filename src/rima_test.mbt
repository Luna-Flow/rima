///|
fn type_chars(s : String) -> @rima.Field {
  let mut f = @rima.Field::new("")
  for c in s {
    f = f.type_key(c.to_string())
  }
  f
}

///|
test "shorthand, escaped control words and nested arguments" {
  inspect(
    @rima.to_latex("π×sin(x)−√12÷2"),
    content="\\pi *\\sin(x)-\\sqrt{12}/2",
  )
  inspect(
    @rima.to_latex("\\sin(x)+cos(π)+x²<=pi"),
    content="\\sin(x)+\\cos(\\pi )+x^{2}\\le \\pi",
  )
  inspect(
    @rima.to_latex("sqrt(abs(-x)+1)"),
    content="\\operatorname{sqrt}(\\operatorname{abs}(-x)+1)",
  )
  inspect(@rima.to_latex("\\(\\frac{\\pi}{2}\\)"), content="\\frac{\\pi}{2}")
  inspect(@rima.to_latex("spin(x)"), content="spin(x)")
}

///|
test "fraction smart numerator and undo" {
  let f = type_chars("y=3+12.5/2")
  inspect(f.source, content="y=3+\\frac{12.5}{2}")
  inspect(f.undo().undo().source, content="y=3+12.5")
  inspect(f.undo().redo().source, content=f.source)
  assert_false(f.undo().insert("x").can_redo())
  inspect(type_chars("y=x^2/3").source, content="y=\\frac{x^{2}}{3}")
  inspect(type_chars("(x+1)/2").source, content="\\frac{(x+1)}{2}")
}

///|
test "templates, selection and slot navigation" {
  let f = @rima.Field::new("").fraction()
  inspect(f.source, content="\\frac{}{}")
  inspect(f.erase().source, content="")
  let den = f.insert("x").tab().unwrap()
  inspect(den.insert("y").source, content="\\frac{x}{y}")
  inspect(den.tab(backward=true).unwrap().selected(), content="x")
  let g = @rima.Field::new("a+b").select(3, 0)
  inspect(
    g.template("\\sqrt{#@}+#?").insert("2").source,
    content="\\sqrt{a+b}+2",
  )
  inspect(g.wrap("(", ")").source, content="(a+b)")
  inspect(type_chars("sqrt(x+1)+2").source, content="\\sqrt{x+1}+2")
  inspect(type_chars("sin(x^2)+1").latex(), content="\\sin(x^{2})+1")
}

///|
test "commands and Unicode scalars are atomic cursor stops" {
  let field = @rima.Field::new("x𝜋\\alpha")
  inspect(field.place(2).head, content="1")
  inspect(field.step(false).head, content="3")
  inspect(field.step(false).step(false).head, content="1")
  inspect(field.erase().erase().source, content="x")
  inspect(field.select(1, 3).insert("y").source, content="xy\\alpha")
  inspect(field.place(-22).head, content="0")
  inspect(field.place(100000).head, content="9")
}

///|
test "lossless layout tolerates partial commands, deeply nested input and empty slots" {
  for
    s in [
      "", "\\", "\\frac", "\\frac{x}{", "\\sqrt[3]{x}", "\\left(", "x^{𝜋}", "\\sqrt{}",
      "}{_",
    ] {
    let f = @rima.Field::new(s)
    assert_eq(f.tree.start, 0)
    assert_eq(f.tree.end, s.length())
    let mut next = f.place(0)
    while next.head < s.length() {
      let before = next.head
      next = next.step(true)
      assert_true(next.head > before)
    }
  }
  let deep = "\\sqrt{".repeat(2000)
  assert_eq(@rima.layout(deep).end, deep.length())
}

///|
test "limits and cases preserve argument offsets and edit boundaries" {
  let sum = @rima.Field::new("\\sum_{k=0}^{n} x^k")
  guard sum.tree.shape is Row([first, ..]) &&
    first.shape is Limits(symbol, end, scripts) else {
    fail("missing sum")
  }
  assert_eq(symbol, "∑")
  assert_eq(end, 4)
  assert_eq(scripts.length(), 2)
  inspect(sum.place(0).tab().unwrap().selected(), content="k=0")
  let cases = @rima.layout(
    "\\begin{cases} \\frac{1}{x}& x>0 \\\\ 0&\\text{otherwise}\\end{cases}",
  )
  guard cases.shape is Row([item]) && item.shape is Cases(rows) else {
    fail("missing cases")
  }
  assert_eq(rows.length(), 2)
  assert_true(rows[0].0.end < rows[0].1.start)
  assert_true(rows[0].1.end < rows[1].0.start)
  assert_true(rows[1].1.end < cases.end)
  let end = @rima.Field::new("\\sqrt{")
  assert_true(end.tab() is None)
}

///|
test "deterministic editing including incomplete commands and Unicode" {
  let tokens = [
    "a", "π", "𝜋", "🙂", "√", "\\", "^", "^", "/", "{", "}", "[", "]", "(",
    ")", "-", "3", "x", "⟂", " ", "+",
  ]
  let mut state = 1203
  fn random(n : Int32) -> Int32 {
    state = (state * 3301 + 743) % 65521
    state % n
  }
  let mut f = @rima.Field::new("")
  for i = 0; i < 2500; i = i + 1 {
    let n = f.source.length()
    if n > 250 {
      f = @rima.Field::new("𝜋")
    }
    let old = f
    f = match random(22) {
      0 => f.step(true)
      1 => f.step(false)
      2 => f.erase()
      3 => f.erase(forward=true)
      4 => f.tab().unwrap_or(f)
      5 => f.undo()
      6 => f.redo()
      7 => f.tab(backward=true).unwrap_or(f)
      8 => f.place(random(n + 2))
      9 => f.select(random(n + 2), random(n + 2))
      10 => f.wrap("\\sqrt{", "}")
      11 => f.insert("\\frac{}{}")
      _ => f.type_key(tokens[random(tokens.length())])
    }
    assert_eq(f.tree.start, 0)
    assert_eq(f.tree.end, f.source.length())
    assert_true(f.tree == @rima.layout(f.source))
    for pos in [f.head, f.anchor] {
      assert_true(pos >= 0 && pos <= f.source.length())
      if pos < f.source.length() {
        assert_true(f.source.get_char(pos) is Some(_))
      }
    }
    ignore(f.latex())
    if f.source != old.source && i % 10 == 0 {
      let start = f.place(0)
      let mut cur = start
      while cur.head < cur.source.length() {
        let next = cur.step(true)
        assert_eq(next.position(), cur.position() + 1)
        assert_true(next.head >= cur.head)
        if next.head == cur.head {
          assert_true(next.active_slot() != cur.active_slot())
        }
        assert_eq(next.step(false).position(), cur.position())
        cur = next
      }
    }
  }
}
