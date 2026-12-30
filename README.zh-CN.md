# RIMA 数学公式编辑器

RIMA 是 Rich Input for Mathematical Authoring 的缩写。可以把它作为完整的 MoonBit Rabbita 组件嵌入网页，也可以只用无 DOM 依赖的编辑模型。

[English](README.md) · [光标与编辑规范](docs/editing.md) · [完整组件](src/component) · [示例](src/demo/main.mbt)

![左侧编辑公式和 LaTeX，右侧使用数学键盘](demo.zh-CN.png)

- **编辑**　点公式直接输入，或点下方的 LaTeX 源码修改。编辑源码时，上方公式会同步更新。
- **键盘**　用 `123` 输入数字和常用运算符，切到 `ƒ(x)` 输入函数、求和或不等式，切到 `ABC` 输入字母。窄屏上键盘移到编辑区下方。
- **导出**　LaTeX、Typst、MathML 和 SVG 各有两个按钮。点双页图标复制，点带托盘的向下箭头下载文件。

## 构建离线编辑器

准备 Git、近期版本的 MoonBit 和 Node.js 20 或更高版本。在已有 MoonBit 工作区之外的目录中执行以下命令。

```sh
git clone https://github.com/Luna-Flow/rima.git
cd rima
npm ci
npm run build
```

双击 `dist/RIMA.zh-CN.html` 打开中文版，或打开 `dist/RIMA.html` 使用英文版。如果 Windows PowerShell 拦截 `npm.ps1`，可将命令中的 `npm` 换成 `npm.cmd`。

运行 `npm test` 检查编辑核心和浏览器交互。浏览器测试需要 Chrome、Edge 或 Chromium，安装在非默认位置时请将 `BROWSER_PATH` 指向可执行文件。只测试核心可用 `moon test --target native src`，也可将目标换成 `wasm` 或 `wasm-gc`。

如果使用 [LunaGraph 中的 RIMA 子模块](https://github.com/Luna-Flow/luna_graph/blob/main/README.zh-CN.md#从源码构建)，请在 **luna_graph/** 根目录运行 `npm ci` 和 `npm run standalone`，编辑器和计算器会一起生成在 `dist/` 下。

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

上图展示的是[独立演示页](src/demo/main.mbt)，它启用 `workspace=true` 并加载[独立页面样式](scripts/workspace.css)。上面的嵌入示例默认使用紧凑布局，同一页面可放置多个实例。

## 输入与导出

- 光标随上标、分子和根指数缩短，底色标记当前输入区域。左右键跨越结构，Tab 切换到下一处可编辑参数。按空格可从参数末尾退出。
- `/` 把前一个操作数或选区变成分子。`^`、`_` 和括号支持结构输入。LaTeX 模式可直接修改源码。
- 支持 `asin`、`acos`、`atan`、`asinh`、`acosh`、`atanh`、`hypot` 和 `atan2` 等计算器写法。导出时 `asin(x)` 对应 `\arcsin(x)`，`atan2(y,x)` 对应 `\operatorname{atan2}(y,x)`。编辑中的原文与光标位置不变。源码模式的多位指数用花括号，如 `x^{12}`。
- 公式可以复制、下载为 LaTeX、Typst、MathML 和 SVG。SVG 使用文本和矢量线条，单独导出时使用黑色。接收端缺少相同字体时字形可能变化。
- 适用范围是常见数学 LaTeX 子集。原始输入用 `field.source` 保存。公式求值、符号运算和定义域判断由宿主承担。
