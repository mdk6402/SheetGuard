///|
extern "js" fn args() -> FixedArray[String] =
  #| () => process.argv.slice(2)

///|
extern "js" fn fail_cli(message : String) -> Unit =
  #| message => { console.error(message); process.exitCode = 2 }

///|
fn usage() -> String {
  "用法：moon run . -- check <历史.csv> <当前.csv> [--key SKU] [--price 标价_元] [--limit 20]"
}

///|
struct Options {
  key : String
  price : String
  limit : Int32
}

///|
fn options(flags : ArrayView[String]) -> Options raise InputError {
  let mut limit = None
  let mut key = None
  let mut price = None
  for i = 0; i < flags.length(); i = i + 2 {
    guard i + 1 < flags.length() && flags[i + 1].trim().length() > 0 else {
      raise Invalid(usage())
    }
    match flags[i] {
      "--limit" if limit is None => {
        let mut n = 0
        for c in flags[i + 1] {
          guard c >= '0' && c <= '9' else {
            raise Invalid("--limit 需要 0 到 10000 的整数")
          }
          n = n * 10 + c.to_int() - 48
          if n > 10000 {
            raise Invalid("--limit 最大为 10000")
          }
        }
        limit = Some(n)
      }
      "--key" if key is None => key = Some(flags[i + 1])
      "--price" if price is None => price = Some(flags[i + 1])
      _ => raise Invalid(usage())
    }
  }
  let key = key.unwrap_or("SKU")
  let price = price.unwrap_or("标价_元")
  if key == price {
    raise Invalid("主键列与价格列必须不同")
  }
  { key, price, limit: limit.unwrap_or(20), }
}

///|
fn run_cli(argv : Array[String]) -> Unit raise InputError {
  match argv {
    [] => demo()
    ["--help"] | ["-h"] => println(usage())
    ["check", before, after, ..] => {
      let opts = options(argv[3:])
      let a = load_table(before)
      let b = load_table(after)
      show_result(after, compare_tables(a, b, opts, before, after), opts.limit)
    }
    _ => raise Invalid(usage())
  }
}

///|
fn main {
  run_cli(args().iter().collect()) catch {
    Invalid(message) => fail_cli(display(message))
  }
}
