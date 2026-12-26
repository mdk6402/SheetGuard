///|
/// Export a new CSV only. Reject risky cell prefixes instead of rewriting unrelated text.
fn emit_row(
  out : StringBuilder,
  fields : Array[String],
  record : Int32,
) -> Unit raise InputError {
  for j, cell in fields {
    let trimmed = cell.trim_start()
    for ch in trimmed {
      match ch {
        '='
        | '+'
        | '-'
        | '@'
        | '＝'
        | '＋'
        | '－'
        | '＠'
        | '\uFEFF'
        | '\u0000' =>
          raise Invalid(
            "记录 \{record} 第\{j+1}列有潜在公式或控制字符，已停止导出。",
          )
        _ => break
      }
    }
    if j > 0 {
      out.write_char(',')
    }
    out.write_char('"')
    out.write_string(cell.replace_all(old="\"", new="\"\""))
    out.write_char('"')
  }
  out.write_string("\r\n")
}

///|
fn repair_values(
  a : Table,
  b : Table,
  opts : Options,
  selected : Array[String],
) -> Map[Int32, String] raise InputError {
  let base = select_prices(a, opts, "历史表")
  let now = select_prices(b, opts, "当前表")
  let index = align(base, now)
  guard price_index(base, now) is Some(_) else {
    raise Invalid(
      "仅在价格归属变化且价格及次数相同时允许导出。",
    )
  }
  guard !selected.is_empty() else {
    raise Invalid("请至少选择一个商品")
  }
  let wanted : Map[String, Bool] = Map([])
  for id in selected {
    wanted[id] = true
  }
  let old_col = field_index(a, opts.price, "历史表")
  let replacements : Map[Int32, String] = Map([])
  // Selection can extend beyond the details shown in the report.
  for i, row in now {
    if wanted.contains(row.0) {
      let old = index[row.0]
      if base[old].1 != row.1 {
        replacements[i] = a.rows[old][old_col]
      }
    }
  }
  if replacements.length() != selected.length() {
    raise Invalid(
      "选择的商品不在变更清单内或存在重复，请重新复核。",
    )
  }
  replacements
}

///|
fn repair(
  a : Table,
  b : Table,
  opts : Options,
  selected : Array[String],
) -> String raise InputError {
  let replacements = repair_values(a, b, opts, selected)
  let new_col = field_index(b, opts.price, "当前表")
  let out = StringBuilder()
  emit_row(out, b.header, 1)
  for i, row in b.rows {
    if replacements.get(i) is Some(price) {
      let copy = row.iter().collect()
      copy[new_col] = price
      emit_row(out, copy, i + 2)
    } else {
      emit_row(out, row, i + 2)
    }
  }
  out.to_string()
}
