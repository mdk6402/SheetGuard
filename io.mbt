///|
extern "js" fn read_text(path : String) -> String =
  #| (path) => process.getBuiltinModule("fs").readFileSync(path, "utf8")

///|
/// 只读取 fixtures 下的简单样例。实际产品需要支持带引号字段与小数。
fn load_column(path : String, col : Int32) -> Array[(String, Int32)] {
  let out = []
  for i, line in read_text("fixtures/" + path).split("\n").collect() {
    if i == 0 || line.trim().length() == 0 {
      continue
    }
    let fields = line.trim().split(",").collect()
    let value = fields[col]
    let mut n = 0
    for c in value {
      guard c >= '0' && c <= '9' else { abort("样例只接受非负整数") }
      n = n * 10 + c.to_int() - 48
    }
    out.push((fields[0].to_owned(), n))
  }
  out
}
