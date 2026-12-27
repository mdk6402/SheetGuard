///|
extern "js" fn args() -> FixedArray[String] =
  #| () => process.argv.slice(2)

///|
extern "js" fn fail_cli(message : String) -> Unit =
  #| message => { console.error(message); process.exitCode = 2 }

///|
fn usage() -> String {
  "用法：moon run . -- check <历史文件> <当前文件> [--sheet 表名] [--before-sheet 历史表名] [--after-sheet 当前表名] [--key SKU] [--price 标价_元] [--limit 20] [--format text|json]"
}

///|
struct Options {
  before_sheet : String
  after_sheet : String
  key : String
  price : String
  limit : Int32
  json : Bool
}

///|
fn options(flags : ArrayView[String]) -> Options raise InputError {
  let mut sheet = None
  let mut before_sheet = None
  let mut after_sheet = None
  let mut format = None
  let mut limit = None
  let mut key = None
  let mut price = None
  for i = 0; i < flags.length(); i = i + 2 {
    guard i + 1 < flags.length() && flags[i + 1].trim().length() > 0 else {
      raise Invalid(usage())
    }
    match flags[i] {
      "--sheet" if sheet is None => sheet = Some(flags[i + 1])
      "--before-sheet" if before_sheet is None =>
        before_sheet = Some(flags[i + 1])
      "--after-sheet" if after_sheet is None => after_sheet = Some(flags[i + 1])
      "--format" if format is None &&
        (flags[i + 1] == "text" || flags[i + 1] == "json") =>
        format = Some(flags[i + 1])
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
  let fallback = sheet.unwrap_or("")
  {
    before_sheet: before_sheet.unwrap_or(fallback),
    after_sheet: after_sheet.unwrap_or(fallback),
    key,
    price,
    json: format == Some("json"),
    limit: limit.unwrap_or(20),
  }
}

///|
fn run_cli(argv : Array[String]) -> Unit raise InputError {
  match argv {
    [] => demo()
    ["--help"] | ["-h"] => println(usage())
    ["check", before, after, ..] => {
      let opts = options(argv[3:])
      let a = load_table(before, sheet=opts.before_sheet)
      let b = load_table(after, sheet=opts.after_sheet)
      let diff = compare_tables(a, b, opts, before, after)
      if opts.json {
        println(report_json(diff).stringify())
      } else {
        show_result(after, diff)
      }
    }
    _ => raise Invalid(usage())
  }
}

///|
fn main {
  if register_worker() ||
    register_web(web_headers, web_export, web_compare, web_book, web_save_book) {
    return
  }
  run_cli(args().iter().collect()) catch {
    Invalid(message) => fail_cli(display(message))
  }
}
