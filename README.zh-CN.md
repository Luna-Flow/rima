# RIMA 数学公式编辑器

RIMA 是 Rich Input for Mathematical Authoring 的缩写。可以把它作为完整的 MoonBit Rabbita 组件嵌入网页，也可以只用无 DOM 依赖的编辑模型。

[English](README.md) · [光标与编辑规范](docs/editing.md) · [完整组件](src/component) · [示例](src/demo/main.mbt)

![公式编辑器中的上标光标和输入源码](demo.zh-CN.png)

## 试用

在独立仓库中使用近期版本的 MoonBit 和 Node.js 20 或更高版本，执行 `npm ci` 和 `npm run build`。打开 `dist/RIMA.zh-CN.html` 即可离线编辑。`npm test` 会运行核心和浏览器测试。浏览器装在非标准路径时，请设置 `BROWSER_PATH`。

## 嵌入

将模块加入宿主的 `moon.work`，在 `moon.mod` 中引用 `Luna-Flow/rima@0.1.0` 和 `moonbit-community/rabbita@0.20.0`，在 JS 包中导入 `Luna-Flow/rima/component` 和 `moonbit-community/rabbita`。加载 [rima.css](rima.css)，给每个实例分配唯一的输入框 ID。

```moonbit
fn main {
  @rabbita.new(fn() {
    @component.editor(id="formula", chinese=true, value="x^{2}+1")
  }).mount("app")
}
```

`on_change` 接收修改后的源码，`on_submit` 接收回车提交的源码，两者返回 Rabbita 命令。需要自行设计键盘或工具栏时可以使用 `Luna-Flow/rima/field`。源文本、结构、光标与撤销历史由 `Luna-Flow/rima` 维护。

## 输入与导出

- 光标随上标、分子和根指数缩短，底色标记当前输入区域。左右键跨越结构，Tab 切换到下一处可编辑参数。按空格可从参数末尾退出。
- `/` 把前一个操作数或选区变成分子。`^`、`_` 和括号支持结构输入。LaTeX 模式可直接修改源码。
- 支持 `asin`、`acos`、`atan`、`asinh`、`acosh`、`atanh`、`hypot` 和 `atan2` 等计算器写法。导出时 `asin(x)` 对应 `\arcsin(x)`，`atan2(y,x)` 对应 `\operatorname{atan2}(y,x)`。编辑中的原文与光标位置不变。源码模式的多位指数用花括号，如 `x^{12}`。
- 公式可以复制、下载为 LaTeX、Typst、MathML 和 SVG。SVG 使用文本和矢量线条，单独导出时使用黑色。接收端缺少相同字体时字形可能变化。
- 适用范围是常见数学 LaTeX 子集。原始输入用 `field.source` 保存。公式求值、符号运算和定义域判断由宿主承担。
