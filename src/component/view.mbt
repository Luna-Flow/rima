///|
fn Options::context(o : Options, m : State) -> String {
  if m.raw {
    return o.tr("LaTeX source", "LaTeX 源码")
  }
  if !m.focused {
    return o.label
  }
  match m.field.context() {
    "numerator" => o.tr("Numerator", "分子")
    "denominator" => o.tr("Denominator", "分母")
    "superscript" => o.tr("Superscript", "上标")
    "subscript" => o.tr("Subscript", "下标")
    "degree" => o.tr("Root index", "根指数")
    "radicand" => o.tr("Radicand", "被开方数")
    "upper" => o.tr("Upper limit", "上限")
    "lower" => o.tr("Lower limit", "下限")
    "case-condition" => o.tr("Condition", "条件")
    "case-value" => o.tr("Case value", "分段值")
    "group" => o.tr("Group", "分组")
    _ => o.label
  }
}

///|
fn Options::render(o : Options, m : State, emit : Emit[Action]) -> Html {
  let field = @field.input(
    id=o.id,
    m.field,
    emit.map(e => Edit(e)),
    label=o.label,
    editing=m.focused,
    raw=m.raw,
    native_keyboard=true,
    placeholder=o.tr("Enter an expression", "输入公式"),
  )
  let source = o.tr("Edit LaTeX", "编辑 LaTeX")
  let mode = o.tr("Math", "公式")
  let toolbar = div(class="rima-toolbar", [
    span(class="rima-context", o.context(m)),
    button(
      class="rima-undo",
      disabled=!m.field.can_undo(),
      on_click=emit(Edit(Undo)),
      o.tr("Undo", "撤销"),
    ),
    button(
      class="rima-redo",
      disabled=!m.field.can_redo(),
      on_click=emit(Edit(Redo)),
      o.tr("Redo", "重做"),
    ),
    button(
      class="rima-mode",
      on_click=emit(Source),
      if m.raw {
        mode
      } else {
        source
      },
    ),
  ])
  let keys = [
    ("frac", "a⁄b", "Fraction", "分式"),
    ("power", "xⁿ", "Power", "幂"),
    ("sqrt", "√", "Square root", "平方根"),
    ("cube", "∛", "Cube root", "立方根"),
    ("sum", "∑", "Sum", "求和"),
    ("prod", "∏", "Product", "连乘"),
    ("pi", "π", "Pi", "圆周率"),
    ("sin", "sin", "Sine", "正弦"),
    ("cos", "cos", "Cosine", "余弦"),
    ("left", "←", "Move left", "光标左移"),
    ("right", "→", "Move right", "光标右移"),
    ("erase", "⌫", "Backspace", "退格"),
  ]
  let buttons : Array[Html] = []
  for (key, name, en, zh) in keys {
    let title = o.tr(en, zh)
    buttons.push(
      button(
        attrs=Attrs::build().aria_label(title).attribute("data-key", key),
        title~,
        on_click=emit(Key(key)),
        name,
      ),
    )
  }
  let formats : Array[@field.Format] = [Latex, Typst, MathML, Svg]
  let exports = formats.map(fmt => {
    let copy = o.tr("Copy ", "复制 ") + fmt.label()
    let save = o.tr("Download ", "下载 ") + fmt.label()
    let disabled = m.field.source.is_empty()
    div(class="rima-format", [
      button(
        on_click=emit(Send(fmt, false)),
        attrs=Attrs::build().aria_label(copy),
        title=copy,
        disabled~,
        fmt.label(),
      ),
      button(
        class="rima-save",
        on_click=emit(Send(fmt, true)),
        attrs=Attrs::build().aria_label(save),
        title=save,
        disabled~,
        "↓",
      ),
    ])
  })
  div(
    class="rima-editor",
    attrs=Attrs::build()
      .lang(if o.chinese { "zh-CN" } else { "en" })
      .role("group")
      .aria_label(o.label),
    [
      toolbar,
      field,
      div(class="rima-keys", buttons),
      div(class="rima-export-header", [
        span(o.tr("Copy formula", "复制公式")),
        span(class="rima-status", attrs=Attrs::build().role("status"), m.notice),
      ]),
      div(class="rima-exports", exports),
    ],
  )
}
