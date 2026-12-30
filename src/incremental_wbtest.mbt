///|
fn compare_edit(f : Field, s : String) -> Unit raise {
  let g = f.replace(s, s.length(), s.length())
  let full = Field::new(s)
  if !(g.tree == full.tree && g.slots == full.slots && g.stops == full.stops) {
    fail("different layout or navigation index for \{f.source} -> \{s}")
  }
  if s != f.source {
    let back = g.undo()
    let again = back.redo()
    assert_true(
      back.tree == f.tree && back.slots == f.slots && back.stops == f.stops,
    )
    assert_true(
      again.tree == full.tree &&
      again.slots == full.slots &&
      again.stops == full.stops,
    )
  }
}

///|
test "reparse only braced innermost terms, rebase all absolute spans on insertion" {
  let many = "abc+5x+".repeat(150)
  let prefix = many + "\\frac{\\sqrt[2]{x^{7+"
  let suffix = "+4}}}{2}+\\sum_{k=1}^{3}x^k+" + many
  let f = Field::new(prefix + "2" + suffix)
  for added in ["9", "19", "", "𝜋", "π"] {
    let s = prefix + added + suffix
    let c = changed_region(f.source, s)
    let tree = c.repair(f.tree, None, 0).unwrap()
    assert_true(tree == layout(s))
    assert_eq(c.scanned, added.length())
    assert_eq(c.same_index(), added == "9")
    compare_edit(f, s)
  }
}

///|
test "replacement near every bracket, word, alignment, bare argument, non-BMP and limit" {
  let inserts = [
    "", "+", "=", "<", ">", "2", "sin", "pi", "\\", "\\frac", "\\sum", "(", "{",
    "}", "]", "^", "_", "𝜋", "🙂", "\\\\", "&", "\\end{cases}",
  ]
  for
    seed in [
      "\\sqrt[3]{x^2+\\dfrac{2+3}{\\sqrt{xy}}}+2",
      "q=\\frac12+\\sum_{i=1}^4x^i",
      "a<2+3<=42>pi+sin(x) +\\left[x\\right]",
      "x+sin^2 a+\\sqrt[abc] x^{y^2}+\\frac 2{}+𝜋🙂",
      "\\begin{cases}x+2&𝜋>0\\\\z+1&\\text{otherwise}\\end{cases}+\\theta",
      "x^{\\sqrt{1+\\frac{2}{3}+4}}+1+\\prod_x^2",
      "\\frac{a}{\\sqrt{\\frac{x}{}+y}^2}+\\sqrt{\\frac",
      "a++\\sqrt[2]{\\left(\\frac{1}{x}\\right)}=\\foo{5}",
      "a+\\frac{3}+2}abcd+\\sqrt[5]{}+\\begin{cases}a&b\\\\c",
      "x+\\sqrt{".repeat(68) + "1" + "}".repeat(68),
    ] {
    let f = Field::new(seed)
    let mut pos = 0
    while pos <= seed.length() {
      let end = following(seed, pos)
      for index, part in inserts {
        if seed.length() < 200 || index < 4 {
          let cut = if index % 2 == 0 { end } else { pos }
          compare_edit(f, seed[:pos].to_owned() + part + seed[cut:].to_owned())
        }
      }
      if pos == seed.length() {
        break
      }
      pos = end
    }
  }
}

///|
test "many arbitrary external replacements including separated edits" {
  let tokens = [
    "\\sqrt", "\\frac", "{", "}", "+", "^", "_", "2", "\\sum", "3", "\\begin{cases}",
    "\\end{cases}", "\\\\", "&", "\\left", "\\right", "(", ")", "x", "z", "sin",
    "a", "pi", "b", "<", "=", ">", "𝜋", "🙂", "😂", "²", "[", "]", "\\",
    " ", "é", "\\text", "\\color",
  ]
  let mut seed = 6303
  fn next(n : Int32) -> Int32 {
    seed = (seed * 9767 + 497) % 86413
    seed % n
  }
  let mut f = Field::new("f(x)=\\frac{1}{\\sqrt{2+x}}+\\frac{x}{4}")
  for i = 0; i < 5000; i = i + 1 {
    let s = f.source
    let a = boundary(s, next(s.length() + 1))
    let b = boundary(
      s,
      (a + next(if s.length() > 130 { 30 } else { 5 })).min(s.length()),
    )
    let t = tokens[next(tokens.length())]
    let tail = if i % 7 == 0 { tokens[next(tokens.length())] } else { "" }
    let edited = part(s, 0, a) + t + part(s, b, s.length()) + tail
    compare_edit(f, edited)
    f = f.replace(edited, a, a)
  }
}
