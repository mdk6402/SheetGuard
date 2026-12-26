///|
/// Only install in the standalone web page. The CLI never accesses browser APIs.
extern "js" fn register_web(
  headers : (String, String) -> String,
  export_copy : (String, String, String, String, FixedArray[String]) -> String,
  compare : (String, String, String, String) -> String,
  workbook : (Bytes, String) -> String,
  save : (String, Bytes, String, String, String, FixedArray[String]) -> String,
) -> Bool =
  #| (headers, exportCopy, compare, workbook, saveBook) => {
  #|   if (typeof document === 'undefined') return false
  #|   globalThis.SheetGuard = { headers, compare, exportCopy, workbook, saveBook }
  #|   return true
  #| }

///|
fn web_error(reason : String) -> String {
  let response : Json = { "error": @json.to_json(reason) }
  response.stringify()
}

///|
fn web_headers(text : String, label : String) -> String {
  let table = parse_csv(text, label) catch {
    Invalid(reason) => return web_error(reason)
  }
  @json.to_json(table.header).stringify()
}

///|
fn web_compare(a : String, b : String, key : String, price : String) -> String {
  try {
    let opts = options(["--key", key, "--price", price][:])
    let report = compare_tables(
      parse_csv(a, "历史表"),
      parse_csv(b, "当前表"),
      opts,
      "历史表",
      "当前表",
    )
    report_json(report, 10000).stringify()
  } catch {
    Invalid(reason) => web_error(reason)
  }
}

///|
fn web_export(
  a : String,
  b : String,
  key : String,
  price : String,
  selected : FixedArray[String],
) -> String {
  try {
    let opts = options(["--key", key, "--price", price][:])
    let csv = repair(
      parse_csv(a, "历史表"),
      parse_csv(b, "当前表"),
      opts,
      selected.iter().collect(),
    )
    let response : Json = { "csv": @json.to_json(csv) }
    response.stringify()
  } catch {
    Invalid(reason) => web_error(reason)
  }
}

///|
fn web_book(bytes : Bytes, name : String) -> String {
  try {
    let book = open_book(bytes)
    if name == "" {
      return @json.to_json(book.names).stringify()
    }
    let t = read_sheet(book, name).table
    let data : Json = {
      "header": @json.to_json(t.header),
      "rows": @json.to_json(t.rows),
    }
    data.stringify()
  } catch {
    Invalid(reason) => web_error(reason)
  }
}

///|
fn web_save_book(
  a : String,
  bytes : Bytes,
  sheet : String,
  key : String,
  price : String,
  selected : FixedArray[String],
) -> String {
  try {
    let opts = options(["--key", key, "--price", price][:])
    let book = open_book(bytes)
    let copy = save_workbook(
      book,
      read_sheet(book, sheet),
      parse_csv(a, "历史表"),
      opts,
      selected.iter().collect(),
    )
    let response : Json = { "xlsx": @json.to_json(@base64.encode(copy)) }
    response.stringify()
  } catch {
    Invalid(reason) => web_error(reason)
  }
}
