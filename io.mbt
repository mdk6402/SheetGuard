///|
extern "js" fn read_text(path : String) -> String? =
  #| path => {
  #|   try {
  #|     const bytes = process.getBuiltinModule("fs").readFileSync(path)
  #|     return new TextDecoder("utf-8", {fatal: true}).decode(bytes)
  #|   } catch { return undefined }
  #| }

///|
suberror InputError {
  Invalid(String)
}

///|
struct Table {
  header : Array[String]
  rows : Array[Array[String]]
}

///|
fn load_table(path : String) -> Table raise InputError {
  guard read_text(path) is Some(text) else {
    raise Invalid("无法读取 UTF-8 文件：\{path}")
  }
  parse_csv(text, path)
}

///|
fn column(
  table : Table,
  col : Int32,
  name : String,
  key~ : Int32 = 0,
) -> Array[(String, Int32)] raise InputError {
  guard col >= 0 && col < table.header.length() else {
    raise Invalid("\{name} 缺少第\{col+1}列")
  }
  let out = []
  for i, fields in table.rows {
    let value = fields[col]
    let at = "\{name} 第\{i+2}条记录，列 \{table.header[col]}"
    guard value != "" else { raise Invalid("\{at}：数值为空") }
    let mut n = 0
    for c in value {
      guard c >= '0' && c <= '9' else {
        raise Invalid("\{at}：仅支持非负整数")
      }
      let d = c.to_int() - 48
      if n > (2147483647 - d) / 10 {
        raise Invalid("\{at}：数值溢出")
      }
      n = n * 10 + d
    }
    out.push((fields[key], n))
  }
  out
}

///|
fn load_column(
  path : String,
  col : Int32,
) -> Array[(String, Int32)] raise InputError {
  column(load_table(path), col, path)
}

///|
fn field_index(
  table : Table,
  title : String,
  name : String,
) -> Int32 raise InputError {
  let mut found = -1
  for i, col in table.header {
    if col == title {
      if found >= 0 {
        raise Invalid("\{name} 重复列名：\{title}")
      }
      found = i
    }
  }
  if found < 0 {
    raise Invalid("\{name} 缺少列：\{title}")
  }
  found
}

///|
fn select_prices(
  table : Table,
  opts : Options,
  name : String,
) -> Array[(String, Int32)] raise InputError {
  let key = field_index(table, opts.key, name)
  column(table, field_index(table, opts.price, name), name, key~)
}
