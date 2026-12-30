///|
test "one source offset distinguishes exponent from enclosing numerator" {
  let raw = "g(x)=\\frac{x^2}{4}-2"
  let f = @rima.Field::new(raw).place(12)
  let left = f.step(true)
  let right = left.step(true)
  let out = right.step(true)
  assert_eq(f.context(), "numerator")
  assert_eq(left.context(), "superscript")
  assert_eq(right.context(), "superscript")
  assert_eq(out.context(), "numerator")
  assert_eq(right.head, out.head)
  assert_eq(out.position(), right.position() + 1)
  assert_true(right.step(false) == left)
  assert_eq(out.source, raw)
  assert_eq(left.type_key("3").source, "g(x)=\\frac{x^{32}}{4}-2")
  assert_eq(right.type_key("3").source, "g(x)=\\frac{x^{23}}{4}-2")
  assert_eq(out.type_key("3").source, "g(x)=\\frac{x^{2}3}{4}-2")
  assert_eq(
    left.adopt("g(x)=\\frac{x^42}{4}-2", 14).source,
    "g(x)=\\frac{x^{42}}{4}-2",
  )
  let edit = right.type_key("3")
  assert_eq(edit.context(), "superscript")
  assert_eq(edit.undo().source, raw)
  assert_eq(edit.undo().context(), "superscript")
  assert_eq(edit.undo().position(), right.position())
  assert_eq(edit.undo().redo().source, edit.source)
  assert_eq(out.erase().context(), "superscript")
  assert_eq(out.erase().erase().source, "g(x)=\\frac{x^{}}{4}-2")
  assert_eq(out.erase().erase().erase().source, "g(x)=\\frac{x}{4}-2")
}

///|
test "braced and Unicode powers expose the same four positions" {
  for text in ["x^2", "x^{2}", "x²"] {
    let start = @rima.Field::new(text).place(0).step(true)
    let before = start.step(true)
    let after = before.step(true)
    let end = after.step(true)
    assert_eq(before.type_key("3").source, "x^{32}")
    assert_eq(after.type_key("3").source, "x^{23}")
    assert_eq(before.context(), "superscript")
    assert_eq(after.context(), "superscript")
    assert_eq(start.context(), "formula")
    assert_eq(end.context(), "formula")
    assert_eq(end.source, text)
    assert_eq(end.step(false).position(), after.position())
    assert_eq(before.erase(forward=true).source, "x^{}")
    assert_eq(after.erase().source, "x^{}")
  }
}

///|
test "bare command arguments keep their group when edited" {
  let a = @rima.Field::new("\\frac12")
  let num = a.step(false).step(false).step(false)
  assert_eq(num.context(), "numerator")
  assert_eq(num.insert("0").source, "\\frac{10}2")
  let den = num.step(true)
  assert_eq(den.context(), "denominator")
  assert_eq(den.insert("3").source, "\\frac1{32}")
  assert_eq(den.step(true).insert("3").source, "\\frac1{23}")
  let root = @rima.Field::new("\\sqrt2").step(false)
  assert_eq(root.context(), "radicand")
  assert_eq(root.insert("5").source, "\\sqrt{25}")
  let sub = @rima.Field::new("a_i").step(false)
  assert_eq(sub.context(), "subscript")
  assert_eq(sub.insert("j").source, "a_{ij}")
  assert_eq(
    @rima.Field::new("\\frac").step(false).insert("y").source,
    "\\frac{}{y}",
  )
  assert_eq(
    @rima.Field::new("\\frac").step(false).step(false).insert("x").source,
    "\\frac{x}{}",
  )
}

///|
test "vertical navigation, Tab, and structural selections" {
  let f = @rima.Field::new("a+\\frac{x^2}{41}-b").place(9)
  assert_eq(f.context(), "numerator")
  assert_eq(f.vertical(true).unwrap().context(), "superscript")
  assert_eq(f.vertical(false).unwrap().context(), "denominator")
  let den = f.vertical(false).unwrap()
  assert_eq(den.vertical(true).unwrap().context(), "numerator")
  assert_eq(f.tab().unwrap().selected(), "2")
  assert_eq(f.tab().unwrap().tab().unwrap().selected(), "41")
  let reverse = den.step(false, selecting=true)
  assert_true(reverse.selected() != "")
  let start = @rima.Field::new("c+\\frac{x}{y}").place(2)
  let sel = start.step(true, selecting=true)
  assert_eq(sel.selected(), "\\frac{x}{y}")
  assert_eq(sel.erase().source, "c+")
  assert_eq(sel.step(false, selecting=true).head, start.head)
  let x = @rima.Field::new("x^2").step(false)
  assert_eq(x.step(false, selecting=true).selected(), "2")
  assert_eq(x.step(false, selecting=true).insert("4").source, "x^{4}")
  let limits = @rima.Field::new("\\sum_{i=0}^n").step(false)
  assert_eq(limits.context(), "upper")
  assert_eq(limits.vertical(false).unwrap().context(), "lower")
  let cases = @rima.Field::new("\\begin{cases}x&1\\\\y&2\\end{cases}")
    .place(0)
    .step(true)
  assert_eq(cases.context(), "case-value")
  assert_eq(
    cases
    .vertical(false)
    .unwrap()
    .step(true)
    .step(false, selecting=true)
    .selected(),
    "y",
  )
}
