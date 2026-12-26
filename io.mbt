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
  columns : Map[String, Int32]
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
) -> Array[(String, Int64)] raise InputError {
  guard col >= 0 && col < table.header.length() else {
    raise Invalid("\{name} 缺少第\{col+1}列")
  }
  let out = []
  for i, fields in table.rows {
    let value = fields[col]
    let at = "\{name} 第\{i+2}条记录，列 \{table.header[col]}"
    out.push((fields[key], cents(value, at)))
  }
  out
}

///|
fn load_column(
  path : String,
  col : Int32,
) -> Array[(String, Int64)] raise InputError {
  column(load_table(path), col, path)
}

///|
fn field_index(
  table : Table,
  title : String,
  name : String,
) -> Int32 raise InputError {
  guard table.columns.get(title) is Some(found) else {
    raise Invalid("\{name} 缺少列：\{title}")
  }
  found
}

///|
fn select_prices(
  table : Table,
  opts : Options,
  name : String,
) -> Array[(String, Int64)] raise InputError {
  let key = field_index(table, opts.key, name)
  column(table, field_index(table, opts.price, name), name, key~)
}
