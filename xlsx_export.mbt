///|
/// Patch selected cells in document order. Only the chosen worksheet changes.
/// Use inline text for text cells so shared-string references elsewhere are intact.
fn save_workbook(
  book : Workbook,
  sheet : Worksheet,
  a : Table,
  opts : Options,
  selected : Array[String],
) -> Bytes raise InputError {
  let replacements = repair_values(a, sheet.table, opts, selected)
  let col = field_index(sheet.table, opts.price, "当前表")
  let out = StringBuilder()
  let mut cursor = 0
  for i, row in sheet.cells {
    guard replacements.get(i) is Some(price) else { continue }
    guard row.get(col) is Some(cell) else {
      raise Invalid("缺少待修复的价格单元格")
    }
    let addr = cell.attr("r")
    if addr == "" || !sheet.xml[cell.start:].has_prefix("<c ") {
      raise Invalid("仅支持含明确坐标的标准单元格导出")
    }
    let style = cell.attr("s")
    let style_attr = if style == "" {
      ""
    } else {
      " s=\"\{parse_nat(style,"单元格样式")}\""
    }
    out.write_view(sheet.xml[cursor:cell.start])
    let is_number = cell.attr("t") == "" || cell.attr("t") == "n"
    if is_number {
      if price
        .replace_all(old=".", new="")
        .trim_start(chars="0")
        .trim_end(chars="0")
        .length() >
        15 {
        raise Invalid("目标金额超出 Excel 数字精度")
      }
      out.write_string(
        "<c r=\"\{addr}\"\{style_attr} t=\"n\"><v>\{price}</v></c>",
      )
    } else {
      out.write_string(
        "<c r=\"\{addr}\"\{style_attr} t=\"inlineStr\"><is><t>\{price}</t></is></c>",
      )
    }
    cursor = cell.end
  }
  out.write_view(sheet.xml[cursor:])
  let copy = book.archive.copy()
  guard copy.replace(sheet.path, @utf8.encode(out.to_string())) else {
    raise Invalid("无法更新当前表")
  }
  let bytes = @zip.write(copy, preserve=true, max_output_bytes=16777216) catch {
    _ => raise Invalid("无法生成 XLSX 副本，请检查文件大小")
  }
  let verified = read_sheet(open_book(bytes), sheet_name(book, sheet.path)).table
  if verified.header != sheet.table.header ||
    verified.rows.length() != sheet.table.rows.length() {
    raise Invalid("副本结构校验未通过")
  }
  for i, row in verified.rows {
    for j, v in row {
      let original = sheet.table.rows[i][j]
      if j == col && replacements.get(i) is Some(target) {
        if cents(v, "副本") != cents(target, "历史表") {
          raise Invalid("副本价格校验未通过")
        }
      } else if original != v {
        raise Invalid("副本其他字段校验未通过")
      }
    }
  }
  bytes
}

///|
fn sheet_name(book : Workbook, path : String) -> String raise InputError {
  for name in book.names {
    if book.sheets[name] == path {
      return name
    }
  }
  raise Invalid("未找到所选工作表")
}
