///|
/// Paths remain inside the in-memory archive. Do not resolve external relationships.
struct Workbook {
  archive : @zip.Archive
  names : Array[String]
  sheets : Map[String, String]
}

///|
struct Worksheet {
  table : Table
  xml : String
  path : String
  price_cells : Array[Element?]
}

///|
fn xml_part(archive : @zip.Archive, path : String) -> String raise InputError {
  guard archive.get(path) is Some(bytes) else {
    raise Invalid("XLSX 缺少 \{path}")
  }
  @utf8.decode(bytes, ignore_bom=true) catch {
    _ => raise Invalid("XLSX 部件不是 UTF-8：\{path}")
  }
}

///|
fn open_book(bytes : Bytes) -> Workbook raise InputError {
  let limits = @zip.ReadLimits(
    max_package_bytes=16777216,
    max_entries=1024,
    max_entry_uncompressed_bytes=33554432,
    max_total_uncompressed_bytes=50331648,
  )
  let archive = @zip.read_all(bytes, limits~) catch {
    _ =>
      raise Invalid(
        "无法读取 XLSX，请检查文件是否损坏、加密或过大",
      )
  }
  if archive.get("xl/vbaProject.bin") is Some(_) {
    raise Invalid("不支持带宏的工作簿")
  }
  let rels = parse_xml(xml_part(archive, "xl/_rels/workbook.xml.rels"))
  let paths : Map[String, String] = Map([])
  for rel in rels.children {
    if rel.attr("Type").has_suffix("/worksheet") &&
      rel.attr("TargetMode") != "External" {
      let target = rel.attr("Target")
      let path = if target.strip_prefix("/") is Some(value) {
        value.to_owned()
      } else {
        "xl/" + target
      }
      if path.contains("..") || !path.has_prefix("xl/") {
        raise Invalid("工作表路径无效")
      }
      paths[rel.attr("Id")] = path
    }
  }
  let book = parse_xml(xml_part(archive, "xl/workbook.xml"))
  let sheets : Map[String, String] = Map([])
  let names = []
  for sheet in book.require_child("sheets").children {
    let name = sheet.attr("name")
    if paths.get(sheet.attr("r:id")) is Some(path) {
      if name == "" || sheets.contains(name) {
        raise Invalid("工作表名为空或重复")
      }
      sheets[name] = path
      names.push(name)
    }
  }
  if names.is_empty() {
    raise Invalid("没有可读取的工作表")
  }
  { archive, names, sheets, }
}

///|
fn rich_text(el : Element) -> String {
  if el.children.length() == 1 && el.children[0].name == "t" {
    return el.children[0].text
  }
  let out = StringBuilder()
  for node in el.children {
    if node.name == "t" {
      out.write_string(node.text)
    }
    if node.name == "r" && node.child("t") is Some(t) {
      out.write_string(t.text)
    }
  }
  out.to_string()
}

///|
fn zero_formats(archive : @zip.Archive) -> Map[String, Int32] raise InputError {
  let widths : Map[String, Int32] = Map([])
  if archive.get("xl/styles.xml") is None {
    return widths
  }
  let styles = parse_xml(xml_part(archive, "xl/styles.xml"))
  let formats : Map[String, Int32] = Map([])
  if styles.child("numFmts") is Some(list) {
    for fmt in list.children {
      let code = fmt.attr("formatCode")
      if code.length() <= 64 &&
        code.length() > 1 &&
        code.trim(chars="0").length() == 0 {
        formats[fmt.attr("numFmtId")] = code.length()
      }
    }
  }
  if styles.child("cellXfs") is Some(list) {
    for i, style in list.children {
      if formats.get(style.attr("numFmtId")) is Some(width) {
        widths[i.to_string()] = width
      }
    }
  }
  widths
}

///|
fn cell_text(
  cell : Element,
  shared : Array[String],
  widths : Map[String, Int32],
) -> String raise InputError {
  let address = cell.attr("r")
  if cell.child("f") is Some(_) {
    raise Invalid("\{address} 含公式，请先在副本中粘贴为值")
  }
  let raw = if cell.child("v") is Some(v) { v.text } else { "" }
  match cell.attr("t") {
    "inlineStr" => if cell.child("is") is Some(v) { rich_text(v) } else { "" }
    "s" => {
      let index = parse_nat(raw, "\{address} 共享字符串索引")
      guard shared.get(index) is Some(s) else {
        raise Invalid("\{address} 字符串索引越界")
      }
      s
    }
    "e" => raise Invalid("\{address} 是错误单元格")
    "str" | "d" => raw
    "b" => if raw == "1" { "TRUE" } else { "FALSE" }
    "n" | "" =>
      if raw != "" &&
        widths.get(cell.attr("s")) is Some(width) &&
        raw.trim(chars="0123456789").length() == 0 {
        raw.pad_start(width, '0')
      } else {
        raw
      }
    _ => raise Invalid("\{address} 的单元格类型不受支持")
  }
}

///|
fn col_number(address : String, row : Int32) -> Int32 raise InputError {
  let mut n = 0
  let mut digits = 0
  for ch in address {
    if ch < 'A' || ch > 'Z' {
      break
    }
    n = n * 26 + ch.to_int() - 64
    digits += 1
    if n > 16384 {
      raise Invalid("列超出范围：\{address}")
    }
  }
  guard n > 0 && address[digits:].to_owned() == row.to_string() else {
    raise Invalid("单元格坐标无效：\{address}")
  }
  n - 1
}

///|
fn read_sheet(
  book : Workbook,
  name : String,
  repair_column~ : String = "",
  progress~ : (Int32) -> Unit = fn(_) { () },
) -> Worksheet raise InputError {
  let chosen = if name == "" && book.names.length() == 1 {
    book.names[0]
  } else {
    name
  }
  guard book.sheets.get(chosen) is Some(path) else {
    raise Invalid("请指定工作表，可选：\{book.names.join("、")}")
  }
  let xml = xml_part(book.archive, path)
  let shared = []
  if book.archive.get("xl/sharedStrings.xml") is Some(_) {
    ignore(
      parse_xml(xml_part(book.archive, "xl/sharedStrings.xml"), stream="sst", consume=fn(
        item,
      ) {
        shared.push(rich_text(item))
      }),
    )
  }
  let widths = zero_formats(book.archive)
  let records : Array[Array[String]] = []
  let price_cells : Array[Element?] = []
  let mut price_index = -1
  let mut previous = 0
  let step = xml.length() / 100 + 1
  let mut checkpoint = step
  fn accept_row(row : Element) -> Unit raise InputError {
    if row.end >= checkpoint {
      progress(row.end / step)
      checkpoint = (row.end / step + 1) * step
    }
    let rownum = if row.attr("r") == "" {
      previous + 1
    } else {
      parse_nat(row.attr("r"), "工作表行号")
    }
    guard rownum > previous && rownum <= 1048576 else {
      raise Invalid("工作表行号无效")
    }
    previous = rownum
    let mut price_cell = None
    let fields : Array[String] = []
    let mut last = -1
    for cell in row.children {
      if cell.name != "c" {
        continue
      }
      let col = if cell.attr("r") == "" {
        last + 1
      } else {
        col_number(cell.attr("r"), rownum)
      }
      guard col > last else {
        raise Invalid("第\{rownum}行存在重复或乱序单元格")
      }
      last = col
      let value = cell_text(cell, shared, widths)
      if value == "" {
        continue
      }
      if col >= 1024 {
        raise Invalid("工作表超过 1024 列")
      }
      while fields.length() < col {
        fields.push("")
      }
      fields.push(value)
      if records.is_empty() && repair_column != "" && value == repair_column {
        price_index = col
      }
      if col == price_index {
        price_cell = Some(cell)
      }
    }
    if fields.is_empty() {
      return
    }
    if !records.is_empty() {
      if fields.length() > records[0].length() {
        raise Invalid("\{chosen} 第\{rownum}行超出表头列数")
      }
      if (records.length() + 1) * records[0].length() > 1000000 {
        raise Invalid("工作表超过 100 万单元格")
      }
      while fields.length() < records[0].length() {
        fields.push("")
      }
      if repair_column != "" {
        price_cells.push(price_cell)
      }
    }
    records.push(fields)
  }
  let sheet = parse_xml(xml, stream="sheetData", consume=accept_row)
  ignore(sheet.require_child("sheetData"))
  if sheet.child("mergeCells") is Some(_) {
    raise Invalid("请先在副本中取消合并单元格")
  }
  { xml, path, price_cells, table: validated_table(records, chosen), }
}
