///|
test "presentation exports preserve script ownership, root index and limits" {
  let f = @rima.Field::new("\\sqrt[3]{x_1^2+0.05}")
  assert_true(
    f.mathml().contains("<msubsup><mi>x</mi><mn>1</mn><mn>2</mn></msubsup>"),
  )
  assert_true(f.mathml().contains("<mroot>"))
  assert_true(f.mathml().contains("<mn>0.05</mn>"))
  assert_eq(f.typst(), "$ root(3, x_(1)^(2) + 0.05) $")
  let s = @rima.Field::new("\\sum_{k=0}^n\\frac{x^k}{k!}")
  assert_true(s.mathml().contains("<munderover>"))
  assert_true(s.typst().contains("frac("))
  let c = @rima.Field::new(
    "\\begin{cases}1&x>0\\\\0&\\text{otherwise}\\end{cases}",
  )
  assert_true(c.mathml().contains("<mtable"))
  assert_true(c.typst().contains("cases("))
}

///|
test "preserve text, escape markup, normalize only live math" {
  let source = "\\text{pi >= sqrt(x)} + pi"
  assert_eq(@rima.to_latex(source), "\\text{pi >= sqrt(x)} + \\pi")
  let f = @rima.Field::new("\\text{a<&\"b#eval}")
  assert_true(f.mathml().contains("a&lt;&amp;&quot;b#eval"))
  assert_true(f.typst().contains("\"a<&\\\"b#eval\""))
  assert_eq(@rima.to_latex("x^23"), "x^{2}3")
  assert_eq(@rima.to_latex("x^{23}"), "x^{23}")
  let atom = @rima.Field::new("x^2").step(false)
  assert_eq(atom.adopt(atom.source, atom.head).context(), "superscript")
  assert_eq(atom.adopt(atom.source, atom.head).source, "x^2")
}

///|
test "calculator inverse names are function atoms and stay aligned across editing and export" {
  for
    (name, tex) in [
      ("asin", "\\arcsin"),
      ("acos", "\\arccos"),
      ("atan", "\\arctan"),
      ("asinh", "\\operatorname{asinh}"),
      ("arcsinh", "\\operatorname{arcsinh}"),
      ("acosh", "\\operatorname{acosh}"),
      ("arccosh", "\\operatorname{arccosh}"),
      ("atanh", "\\operatorname{atanh}"),
      ("arctanh", "\\operatorname{arctanh}"),
      ("hypot", "\\operatorname{hypot}"),
      ("atan2", "\\operatorname{atan2}"),
    ] {
    let arg = if name == "atan2" || name == "hypot" { "(y,x)" } else { "(x)" }
    let source = name + arg
    let mut f = @rima.Field::new("")
    for c in source {
      f = f.insert(c.to_string())
      assert_true(f.tree == @rima.layout(f.source))
    }
    assert_eq(f.latex(), tex + arg)
    assert_eq(f.source, source)
    assert_true(f.mathml().contains("mathvariant=\"normal\">" + name + "</mi>"))
    assert_true(f.type_key("/").source.has_prefix("\\frac{" + source + "}"))
    assert_true(
      f
      .typst()
      .contains(
        if name == "asin" {
          "arcsin"
        } else if name == "acos" {
          "arccos"
        } else if name == "atan" {
          "arctan"
        } else {
          name
        },
      ),
    )
  }
  assert_eq(
    @rima.to_latex("\\text{asin(x)}+basin(x)+\\asin(x)"),
    "\\text{asin(x)}+basin(x)+\\arcsin(x)",
  )
  let old = @rima.Field::new("atan2(y,x)")
  let other = old.adopt("atan3(y,x)", 5)
  assert_true(other.tree == @rima.layout(other.source))
  assert_true(other.adopt(old.source, 5).tree == old.tree)
}
