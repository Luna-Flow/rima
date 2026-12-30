///|
extern "js" fn chinese() -> Bool =
  #| () => document.documentElement.lang==='zh-CN'

///|
extern "js" fn preview(value : String) -> Unit =
  #| value => {document.getElementById('source').textContent=value}

///|
fn main {
  let value = "f(x)=\\frac{x^2+1}{\\sqrt{1+x^2}}"
  preview(value)
  @rabbita.new(fn() {
    @component.editor(id="math", value~, chinese=chinese(), on_change=s => {
      @cmd.custom_cmd(_ => preview(s))
    })
  }).mount("app")
}
