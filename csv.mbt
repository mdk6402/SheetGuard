///|
enum CsvState {
  FieldStart
  Plain
  Quoted
  Closed
}

///|
/// A quote in Closed escapes the preceding quote. Only unquoted newlines end a record.
fn parse_csv(text : String, name : String) -> Table raise InputError {
  let records : Array[Array[String]] = []
  let mut row : Array[String] = []
  let value = StringBuilder()
  let mut state = FieldStart
  let mut skip_lf = false
  let mut first = true
  for c in text {
    if first {
      first = false
      if c == '\uFEFF' {
        continue
      }
    }
    if skip_lf {
      skip_lf = false
      if c == '\n' {
        continue
      }
    }
    if state is Quoted {
      if c == '"' {
        state = Closed
      } else {
        value.write_char(c)
      }
      continue
    }
    if c == ',' || c == '\r' || c == '\n' {
      skip_lf = c == '\r'
      if c != ',' && row.is_empty() && state is FieldStart {
        continue
      }
      row.push(value.to_string())
      value.reset()
      state = FieldStart
      if c != ',' {
        records.push(row)
        row = []
      }
      continue
    }
    if c == '"' {
      match state {
        FieldStart => state = Quoted
        Closed => {
          value.write_char('"')
          state = Quoted
        }
        _ =>
          raise Invalid(
            "\{name} 第\{records.length()+1}条记录：引号位置错误",
          )
      }
    } else {
      if state is Closed {
        raise Invalid(
          "\{name} 第\{records.length()+1}条记录：引号后有多余字符",
        )
      }
      state = Plain
      value.write_char(c)
    }
  }
  if state is Quoted {
    raise Invalid("\{name} 第\{records.length()+1}条记录：引号未闭合")
  }
  if !row.is_empty() || !(state is FieldStart) {
    row.push(value.to_string())
    records.push(row)
  }
  guard records.length() > 1 else {
    raise Invalid("\{name} 缺少表头或数据")
  }
  for i, fields in records {
    if fields.length() != records[0].length() {
      raise Invalid("\{name} 第\{i+1}条记录：列数与表头不一致")
    }
  }
  { header: records[0], rows: records[1:].to_owned(), }
}
