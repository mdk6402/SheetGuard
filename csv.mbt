///|
/// Scan UTF-16 boundaries for ASCII delimiters. Slice a field just once unless
/// doubled quotes need unescaping. Quoted newlines remain part of the field.
fn parse_csv(
  text : String,
  name : String,
  progress~ : (Int32) -> Unit = fn(_) { () },
) -> Table raise InputError {
  let records : Array[Array[String]] = []
  let mut row : Array[String] = []
  let end = text.length()
  let mut i = if text.has_prefix("\uFEFF") { 1 } else { 0 }
  // Report input position at field boundaries, at most once per percent.
  let step = end / 100 + 1
  let mut checkpoint = step
  while i < end {
    if i >= checkpoint {
      progress(i / step)
      checkpoint = (i / step + 1) * step
    }
    if row.is_empty() && (text[i] == 13 || text[i] == 10) {
      i += 1
      continue
    }
    if text[i] == 34 {
      i += 1
      let start = i
      let mut escaped = false
      while true {
        if i >= end {
          raise Invalid(
            "\{name} 第\{records.length()+1}条记录第\{row.length()+1}列：引号未闭合",
          )
        }
        if text[i] != 34 {
          i += 1
        } else if i + 1 < end && text[i + 1] == 34 {
          escaped = true
          i += 2
        } else {
          break
        }
      }
      let field = text[start:i].to_owned()
      row.push(
        if escaped {
          field.replace_all(old="\"\"", new="\"")
        } else {
          field
        },
      )
      i += 1
      if i < end && text[i] != 44 && text[i] != 13 && text[i] != 10 {
        raise Invalid(
          "\{name} 第\{records.length()+1}条记录第\{row.length()+1}列：引号后有多余字符",
        )
      }
    } else {
      let start = i
      while i < end {
        let c = text[i]
        if c == 44 || c == 13 || c == 10 {
          break
        }
        if c == 34 {
          raise Invalid(
            "\{name} 第\{records.length()+1}条记录第\{row.length()+1}列：引号位置错误",
          )
        }
        i += 1
      }
      row.push(text[start:i].to_owned())
    }
    if i == end || text[i] != 44 {
      records.push(row)
      row = []
    } else if i + 1 == end {
      row.push("")
      records.push(row)
    }
    i += 1
  }
  validated_table(records, name)
}

///|
fn validated_table(
  records : Array[Array[String]],
  name : String,
) -> Table raise InputError {
  guard records.length() > 1 else {
    raise Invalid("\{name} 缺少表头或数据")
  }
  let columns : Map[String, Int32] = Map([])
  for j, title in records[0] {
    if title.trim().length() == 0 {
      raise Invalid("\{name} 表头第\{j+1}列为空")
    }
    if columns.get(title) is Some(prev) {
      raise Invalid(
        "\{name} 表头第\{j+1}列与第\{prev+1}列重名：\{title}",
      )
    }
    columns[title] = j
  }
  for i, fields in records {
    if fields.length() != records[0].length() {
      raise Invalid(
        "\{name} 第\{i+1}条记录：应有\{records[0].length()}列，实际\{fields.length()}列",
      )
    }
  }
  { columns, header: records[0], rows: records[1:].to_owned(), }
}
