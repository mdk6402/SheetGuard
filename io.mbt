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
extern "js" fn read_book_bytes(path : String) -> Bytes? =
  #| path => {
  #|   try {
  #|     const fs=process.getBuiltinModule("fs")
  #|     if(fs.statSync(path).size>16777216) return undefined
  #|     return new Uint8Array(fs.readFileSync(path))
  #|   } catch {return undefined}
  #| }

///|
fn load_table(path : String, sheet~ : String = "") -> Table raise InputError {
  if path.to_lower().has_suffix(".xlsx") {
    guard read_book_bytes(path) is Some(bytes) else {
      raise Invalid("无法读取 XLSX 或文件超过 16 MiB：\{path}")
    }
    let table = read_sheet(open_book(bytes), sheet).table catch {
        Invalid(reason) => raise Invalid("\{path}：\{reason}")
      }
    return table
  }
  if path.to_lower().has_suffix(".xls") || path.to_lower().has_suffix(".xlsm") {
    raise Invalid("仅支持 .xlsx 与 UTF-8 CSV")
  }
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
    let amount = cents(value, "") catch {
      Invalid(reason) =>
        raise Invalid(
          "\{name} 第\{i+2}条记录，列 \{table.header[col]}\{reason}",
        )
    }
    out.push((fields[key], amount))
  }
  out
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
