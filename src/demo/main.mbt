///|
extern "js" fn chinese() -> Bool =
  #| () => document.documentElement.lang==='zh-CN'

///|
fn main {
  @rabbita.new(fn() {
    @component.editor(
      id="math",
      value="f(x)=\\frac{x^2+1}{\\sqrt{1+x^2}}",
      chinese=chinese(),
      workspace=true,
    )
  }).mount("app")
}
