# RIMA

**Rich Input for Mathematical Authoring** is a MoonBit math editor. Start with a complete [Rabbita](https://github.com/moonbit-community/rabbita) component or bring your own UI. A formula keeps its editable source even while a denominator or an exponent is missing.

[简体中文](README.zh-CN.md) · [Editing contract](docs/editing.md) · [Core API](src/pkg.generated.mbti) · [Browser adapter](src/field/pkg.generated.mbti)

![Formula and LaTeX source on the left, math keypad on the right](demo.png)

- **Edit** the formula directly or click the LaTeX source below it. The formula updates as you type.
- **Switch keypads** with `123` for numbers and common operators, `ƒ(x)` for functions, sums and inequalities, or `ABC` for letters. On narrow screens the keypad moves below the editor.
- **Export** as LaTeX, Typst, MathML or SVG. Next to each format, click the overlapping pages to copy or the arrow pointing into a tray to download a file.

## Run the offline editor

Use Git, a recent MoonBit toolchain and Node.js 20 or later. For a standalone checkout, run the following from a directory outside any MoonBit workspace.

```sh
git clone https://github.com/Luna-Flow/rima.git
cd rima
npm ci
npm run build
```

Open `dist/RIMA.html` (English) or `dist/RIMA.zh-CN.html` (simplified Chinese) directly in a browser. On Windows, use `npm.cmd` if PowerShell blocks `npm.ps1`.

Run `npm test` for the core and browser tests. Install Chrome, Edge or Chromium and set `BROWSER_PATH` to its executable if it lives outside the standard paths. The core tests also run with `moon test --target native src`, `moon test --target wasm src` or `moon test --target wasm-gc src`.

When RIMA is the [LunaGraph submodule](https://github.com/Luna-Flow/luna_graph#build-from-source), run `npm ci` and `npm run standalone` from **luna_graph/**. That workspace writes the editor and the calculator to the same `dist/` directory.

## Rabbita component

The module is in preview. Add this checkout to the host's `moon.work`, import `"Luna-Flow/rima@0.1.0"` and `"moonbit-community/rabbita@0.20.0"` in `moon.mod`, then import `"Luna-Flow/rima/component"` and `"moonbit-community/rabbita"` in the JS package. Link [rima.css](rima.css) in your page and mount once.

```moonbit
fn main {
  @rabbita.new(fn() {
    @component.editor(id="formula", value="f(x)=\\frac{x^2}{4}-2")
  }).mount("app")
}
```

Each instance needs a unique input ID. `value` sets the initial source. `label` is the accessible name. `chinese=true` switches labels to simplified Chinese. Optional `on_change` and `on_submit` functions receive the source and return a Rabbita command. The component includes structural keys, source mode, undo, redo, and copy and download actions.

The [standalone demo](src/demo/main.mbt) shown above uses `workspace=true` and the [standalone stylesheet](scripts/workspace.css). The embedding example uses the default compact layout and supports multiple instances on one page.

## Editing model

The `Luna-Flow/rima` package uses no DOM. Keep `source` for editable storage. Use the presentation tree for display.

```moonbit
test "fill both slots" {
  let numerator = @rima.Field::new("").fraction().insert("x")
  let complete = numerator.tab().unwrap().insert("y")
  inspect(complete.source, content="\\frac{x}{y}")
  inspect(complete.typst(), content="$ frac(x, y) $")
}
```

| Task | API |
| --- | --- |
| Adopt a native edit | `replace(source, anchor, head)` or `adopt(source, at)` |
| Type, paste or use a shortcut | `type_key(key)`, `insert(text)`, `keypad(key)` |
| Transform a selection | `fraction()`, `wrap(prefix, suffix)`, `template(pattern)` |
| Navigate | `place(offset)`, `hit(offset, slot)`, `step(forward)`, `vertical(up)`, `tab()` |
| Locate the caret | `position()`, `caret_offset()`, `context()`, `active_slot()` |
| Restore | `undo()`, `redo()` |
| Export | `latex()`, `typst()`, `mathml()`, browser `@field.svg(id)` |

For a custom host, `Luna-Flow/rima/field` provides `input` and `typeset`. Apply `Transform(op)` to the latest model, handle host actions and synchronize focus with `@field.focus`. Use `structured_selection` before leaving source mode. See the [component implementation](src/component/editor.mbt) for the complete event contract. The web field uses a 2,048 UTF-16 unit input limit. The core accepts longer strings.

## Supported notation

RIMA covers a practical subset of mathematical LaTeX, including fractions, roots, scripts, sum and product limits, cases, named functions and common Unicode shortcuts. The [MathLive commands](https://mathlive.io/mathfield/guides/commands/) and [shortcuts](https://mathlive.io/mathfield/guides/shortcuts/) informed the interactions. RIMA has an independent implementation and does not expand arbitrary TeX macros or evaluate mathematics.

Calculator spellings include `asin`, `acos`, `atan`, `asinh`, `acosh`, `atanh`, `hypot` and `atan2`. For example, `asin(x)` exports as `\arcsin(x)` and `atan2(y,x)` as `\operatorname{atan2}(y,x)`. The editable source and its caret offsets stay intact. Use braces for a multi-digit TeX superscript, as in `x^{12}`.

Outputs include normalized LaTeX, [Typst math](https://typst.app/docs/reference/math/), [presentation MathML](https://www.w3.org/TR/mathml-core/) and standalone SVG. Typst and MathML describe the displayed structure. A complete formula gives the most portable output. SVG uses text and vector rules. A receiving system with different math fonts may substitute glyphs. Clipboard permissions and vector paste support depend on the browser and receiving application.

Apache-2.0 · [License](LICENSE) · [Notices](NOTICE)
