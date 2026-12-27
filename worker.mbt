///|
/// Keep the original parsed data in the dedicated worker. Only small JSON
/// replies cross the bridge during review, never an entire worksheet.
extern "js" fn install_worker(
  load : (Int32, Bytes, String, String) -> String,
  choose : (Int32, String) -> String,
  analyze : (String, String) -> String,
  export_copy : (FixedArray[String]) -> String,
) -> Bool =
  #| (load, choose, analyze, save) => {
  #|   if (typeof WorkerGlobalScope === 'undefined' || !(self instanceof WorkerGlobalScope)) return false
  #|   self.engine = { load, choose, analyze, save }
  #|   return true
  #| }

///|
fn register_worker() -> Bool {
  let books : Array[Workbook?] = [None, None]
  let tables : Array[Table?] = [None, None]
  let sheets = ["", ""]
  let mut reviewed : Options? = None

  fn load(i : Int32, bytes : Bytes, text : String, label : String) -> String {
    reviewed = None
    books[i] = None
    tables[i] = None
    try {
      if bytes.length() > 0 {
        let book = open_book(bytes)
        books[i] = Some(book)
        @json.to_json(book.names).stringify()
      } else {
        tables[i] = Some(parse_csv(text, label))
        "[]"
      }
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  fn choose(i : Int32, name : String) -> String {
    reviewed = None
    try {
      if books[i] is Some(book) && (sheets[i] != name || tables[i] is None) {
        tables[i] = None
        tables[i] = Some(read_sheet(book, name).table)
        sheets[i] = name
      }
      guard tables[i] is Some(table) else {
        return web_error("请先选择文件")
      }
      @json.to_json(table.header).stringify()
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  fn analyze(key : String, price : String) -> String {
    reviewed = None
    guard tables[0] is Some(a) && tables[1] is Some(b) else {
      return web_error("请先选择两份表格")
    }
    try {
      let opts = options(
        ["--key", key, "--price", price, "--limit", "10000"][:],
      )
      let diff = compare_tables(a, b, opts, "历史表", "当前表")
      reviewed = Some(opts)
      report_json(diff).stringify()
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  fn save(selected : FixedArray[String]) -> String {
    guard reviewed is Some(opts) && tables[0] is Some(a) && tables[1] is Some(b) else {
      return web_error("请重新复核")
    }
    try {
      let ids = selected.iter().collect()
      let response : Json = if books[1] is Some(book) {
        let copy = save_workbook(book, sheets[1], a, opts, ids)
        { "xlsx": @json.to_json(@base64.encode(copy)) }
      } else {
        { "csv": @json.to_json(repair(a, b, opts, ids)) }
      }
      response.stringify()
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  install_worker(load, choose, analyze, save)
}
