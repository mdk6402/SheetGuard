///|
/// Keep the original parsed data in the dedicated worker. Only small JSON
/// replies cross the bridge during review, never an entire worksheet.
extern "js" fn install_worker(
  load : (Int32, Bytes, String, String, (Int32) -> Unit) -> String,
  choose : (Int32, String, (Int32) -> Unit) -> String,
  analyze : (String, String, (Int32) -> Unit) -> String,
  filter_rows : (String, String, String) -> String,
  range : (String, Int32, Int32) -> String,
  export_copy : (FixedArray[String], Bool) -> String,
) -> Bool =
  #| (load, choose, analyze, filterRows, range, save) => {
  #|   if (typeof WorkerGlobalScope === 'undefined' || !(self instanceof WorkerGlobalScope)) return false
  #|   self.engine = { load, choose, analyze, filterRows, range, save }
  #|   return true
  #| }

///|
fn register_worker() -> Bool {
  let books : Array[Workbook?] = [None, None]
  let tables : Array[Table?] = [None, None]
  let sheets = ["", ""]
  let mut reviewed : (Options, Comparison)? = None

  let mut prices : Array[Change] = []
  let mut edits : Array[Edit] = []
  fn invalidate() -> Unit {
    prices = []
    edits = []
    reviewed = None
  }

  fn load(
    i : Int32,
    bytes : Bytes,
    text : String,
    label : String,
    progress : (Int32) -> Unit,
  ) -> String {
    invalidate()
    books[i] = None
    tables[i] = None
    try {
      if bytes.length() > 0 {
        let book = open_book(bytes)
        books[i] = Some(book)
        @json.to_json(book.names).stringify()
      } else {
        tables[i] = Some(parse_csv(text, label, progress~))
        "[]"
      }
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  fn choose(i : Int32, name : String, progress : (Int32) -> Unit) -> String {
    invalidate()
    try {
      if books[i] is Some(book) && (sheets[i] != name || tables[i] is None) {
        tables[i] = None
        tables[i] = Some(read_sheet(book, name, progress~).table)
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

  fn analyze(key : String, price : String, stage : (Int32) -> Unit) -> String {
    invalidate()
    guard tables[0] is Some(a) && tables[1] is Some(b) else {
      return web_error("请先选择两份表格")
    }
    try {
      // Keep the review in the worker. CLI and legacy bridge limits are unchanged.
      let flags = options(["--key", key, "--price", price][:])
      let opts = { ..flags, limit: 2147483647, }
      let diff = compare_tables(a, b, opts, "历史表", "当前表", stage~)
      reviewed = Some((opts, diff))
      report_json(diff, compact=true).stringify()
    } catch {
      Invalid(reason) => web_error(reason)
    }
  }

  fn filter_rows(kind : String, text : String, rule : String) -> String {
    guard reviewed is Some((opts, diff)) &&
      tables[0] is Some(a) &&
      tables[1] is Some(b) else {
      return web_error("请重新复核")
    }
    if kind == "fields" {
      let seen : Map[String, Bool] = Map([])
      let fields = []
      for item in diff.other {
        if !seen.contains(item.field) {
          seen[item.field] = true
          fields.push(item.field)
        }
      }
      return @json.to_json(fields).stringify()
    }
    let query = text.trim().to_owned().to_lower()
    let names = matching_names(a, b, opts, query)
    match kind {
      "prices" => {
        if rule != "" && rule != "up" && rule != "down" {
          return web_error("无效的价格方向")
        }
        prices = filter_prices(diff.report.changes, names, query, rule)
        prices.length().to_string()
      }
      "others" => {
        edits = filter_edits(diff.other, names, query, rule)
        edits.length().to_string()
      }
      _ => web_error("未知筛选类型")
    }
  }

  fn range(kind : String, start : Int32, count : Int32) -> String {
    guard reviewed is Some((_, diff)) else {
      return web_error("请重新复核")
    }
    match kind {
      "prices" => web_slice(diff.report.changes, start, count)
      "others" => web_slice(diff.other, start, count)
      "filtered-prices" => web_slice(prices, start, count)
      "filtered-others" => web_slice(edits, start, count)
      "ambiguous" => web_slice(diff.flows.ambiguous, start, count)
      "links" => web_slice(diff.flows.links, start, count)
      _ => web_error("未知明细类型")
    }
  }

  fn save(selected : FixedArray[String], all : Bool) -> String {
    guard reviewed is Some((opts, diff)) &&
      tables[0] is Some(a) &&
      tables[1] is Some(b) else {
      return web_error("请重新复核")
    }
    try {
      let ids = if all {
        let excluded : Map[String, Bool] = Map([])
        for id in selected {
          excluded[id] = true
        }
        let ids = []
        for change in diff.report.changes {
          if !excluded.contains(change.sku) {
            ids.push(change.sku)
          }
        }
        ids
      } else {
        selected.iter().collect()
      }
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

  install_worker(load, choose, analyze, filter_rows, range, save)
}

///|
fn[T : ToJson] web_slice(
  items : Array[T],
  start : Int32,
  count : Int32,
) -> String {
  if start < 0 || start > items.length() || count < 1 || count > 256 {
    return web_error("无效的明细范围")
  }
  let end = start +
    (if count > items.length() - start {
      items.length() - start
    } else {
      count
    })
  @json.to_json(items[start:end].to_owned()).stringify()
}
