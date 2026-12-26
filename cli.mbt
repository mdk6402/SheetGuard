///|
extern "js" fn args() -> FixedArray[String] =
  #| () => process.argv.slice(2)

///|
extern "js" fn fail_cli(message : String) -> Unit =
  #| message => { console.error(message); process.exitCode = 2 }

///|
fn usage() -> String {
  "用法：moon run . -- check <历史.csv> <当前.csv>（首列 SKU，第三列价格）"
}

///|
fn run_cli(argv : Array[String]) -> Unit raise InputError {
  match argv {
    [] => demo()
    ["--help"] | ["-h"] => println(usage())
    ["check", before, after] =>
      show_result(after, load_column(before, 2), load_column(after, 2))
    _ => raise Invalid(usage())
  }
}

///|
fn main {
  run_cli(args().iter().collect()) catch {
    Invalid(message) => fail_cli(message)
  }
}
