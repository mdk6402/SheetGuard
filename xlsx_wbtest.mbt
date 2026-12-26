///|
test "XML handles escaped entities once, ignores comments and rejects malformed input" {
  let el = parse_xml(
    "<a:t xmlns:a='urn:test'>A&amp;lt;<!--skip-->&#x4ef7;&#26684;</a:t>",
  )
  assert_true(el.text == "A&lt;价格")
  for
    xml in [
      "<a><b></a>", "<!DOCTYPE test><t/>", "<t>&custom;</t>", "<t>&#x110000;</t>",
      "<f", "<a/> <b/>",
    ] {
    assert_true((Some(parse_xml(xml)) catch { _ => None }) is None)
  }
}

///|
test "Excel coordinates, sparse fields, numeric padding, formulas and shared strings" {
  assert_true(col_number("AA12", 12) == 26)
  for wrong in ["", "A0", "A1", "XFE12"] {
    assert_true((Some(col_number(wrong, 12)) catch { _ => None }) is None)
  }
  let sample = load_table("fixtures/baseline.xlsx", sheet="编号 & 小数")
  assert_true(sample.rows[0] == ["001", "包 & 支架", "19.99", "", ""])
  let opts = options([][:])
  let diff = compare_tables(
    sample,
    load_table("fixtures/suspect.xlsx", sheet="编号 & 小数"),
    opts,
    "a",
    "b",
  )
  assert_true(
    diff.report.signal == SortedPermutation && diff.other.length() == 1,
  )
  let reason = try {
    ignore(load_table("fixtures/suspect.xlsx", sheet="调价记录"))
    ""
  } catch {
    Invalid(s) => s
  }
  assert_true(reason.contains("B1") && reason.contains("公式"))
}

///|
test "export changes only one selected price in a single worksheet" {
  let a = load_table("fixtures/baseline.csv")
  guard read_book_bytes("fixtures/suspect.xlsx") is Some(bytes) else {
    fail("missing fixture")
  }
  let book = open_book(bytes)
  let sheet = read_sheet(book, "价目表")
  let updated = open_book(
    save_workbook(book, "价目表", a, options([][:]), ["S01"]),
  )
  for entry in book.archive.entries() {
    if entry.name() != sheet.path {
      assert_true(
        book.archive.get(entry.name()) == updated.archive.get(entry.name()),
      )
    }
  }
  assert_true(read_sheet(updated, "价目表").table.rows[0][2] == "69")
  assert_true(read_sheet(updated, "价目表").table.rows[1][2] == "49")
  assert_true(read_sheet(book, "价目表").table.rows[0][2] == "35")
}

///|
test "streamed XML consumes direct rows and strings but still validates trailing metadata" {
  let rows = []
  let sheet = parse_xml(
    "<worksheet><sheetData><row r='1'/><row r='2'><c><v>12</v></c></row></sheetData><mergeCells/></worksheet>",
    stream="sheetData",
    consume=fn(row) { rows.push(row.attr("r")) },
  )
  assert_true(rows == ["1", "2"])
  assert_true(sheet.require_child("sheetData").children.is_empty())
  assert_true(sheet.child("mergeCells") is Some(_))
  let strings = []
  let shared = parse_xml(
    "<sst><si><t>一</t></si><si/><si><r><t>二</t></r><r><t>三</t></r></si></sst>",
    stream="sst",
    consume=fn(item) { strings.push(rich_text(item)) },
  )
  assert_true(strings == ["一", "", "二三"] && shared.children.is_empty())
  for
    xml in [
      "<worksheet><sheetData><row/></sheetData></bad>", "<worksheet><sheetData><row r='1' r='2'/></sheetData></worksheet>",
      "<worksheet><sheetData><row/></sheetData><!DOCTYPE x></worksheet>",
    ] {
    assert_true(
      (Some(parse_xml(xml, stream="sheetData")) catch { _ => None }) is None,
    )
  }
}
