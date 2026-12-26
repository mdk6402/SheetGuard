///|
test "same prices, different owners" {
  let a = [
    ("S01", 69L),
    ("S02", 35L),
    ("S03", 98L),
    ("S04", 49L),
    ("S05", 88L),
    ("S06", 55L),
  ]
  let b = [
    ("S01", 35L),
    ("S02", 49L),
    ("S03", 55L),
    ("S04", 69L),
    ("S05", 88L),
    ("S06", 98L),
  ]
  assert_true(diagnose(a, b) == SortedPermutation)
  assert_true(diagnose(a, a.rev()) == Unchanged)
}

///|
test "changed price, duplicate keys, repeated prices" {
  let a = [("X", 9L), ("Y", 7L), ("Z", 7L)]
  assert_true(diagnose(a, [("X", 7L), ("Y", 7L), ("Z", 10L)]) == ValuesChanged)
  assert_true(invalid_keys(a, [("X", 7L), ("X", 7L), ("Z", 9L)]))
  assert_true(
    diagnose(a, [("X", 7L), ("Y", 7L), ("Z", 9L)]) == SortedPermutation,
  )
  assert_true(diagnose(a, [("X", 7L), ("Y", 9L), ("Z", 7L)]) == Permutation)
}

///|
test "price fixtures and independent stock edit" {
  let base = load_column("fixtures/baseline.csv", 2)
  assert_true(
    diagnose(base, load_column("fixtures/whole-rows-sorted.csv", 2)) ==
    Unchanged,
  )
  assert_true(invalid_keys(base, load_column("fixtures/duplicate-key.csv", 2)))
  assert_true(
    diagnose(base, load_column("fixtures/real-edit.csv", 2)) == ValuesChanged,
  )
  assert_true(
    diagnose(base, load_column("fixtures/suspect.csv", 2)) == SortedPermutation,
  )
  assert_true(
    diagnose(
      load_column("fixtures/baseline.csv", 3),
      load_column("fixtures/suspect.csv", 3),
    ) ==
    ValuesChanged,
  )
}

///|
test "invalid file, missing fields and overflow report input errors" {
  assert_true(
    (Some(load_table("fixtures/missing.csv")) catch { _ => None }) is None,
  )
  assert_true((Some(parse_csv("a,b\nx", "input")) catch { _ => None }) is None)
  let t = parse_csv("SKU,p\n001,92233720368547759", "input")
  assert_true((Some(column(t, 1, "input")) catch { _ => None }) is None)
  assert_true((Some(column(t, 2, "input")) catch { _ => None }) is None)
}

///|
test "custom headers are matched independently and keys stay textual" {
  let a = parse_csv("编号,价格\n001,3\n1,8", "a")
  let b = parse_csv("价格,编号\n3,001\n8,1", "b")
  let flags = ["--price", "价格", "--key", "编号"]
  let opts = options(flags[:])
  let selected = select_prices(a, opts, "a")
  assert_true(selected[0].0 == "001")
  assert_true(diagnose(selected, select_prices(b, opts, "b")) == Unchanged)
  assert_true(
    (Some(field_index(a, "missing", "a")) catch { _ => None }) is None,
  )
  let invalid = ["--price", "SKU"]
  assert_true((Some(options(invalid[:])) catch { _ => None }) is None)
}

///|
test "reject empty, duplicate, added and missing keys without positional fallback" {
  let a = [("001", 10L), ("1", 20L)]
  assert_true(diagnose(a, a.rev()) == Unchanged)
  for
    b in [
      [(" ", 10L), ("1", 20L)],
      [("001", 10L), ("001", 20L)],
      [("001", 10L)],
      [("001", 10L), ("1", 20L), ("X", 30L)],
    ] {
    assert_true(invalid_keys(a, b))
    assert_true(invalid_keys(b, a))
  }
  let error = try {
    ignore(align(a, [("1", 1L), ("1", 2L)]))
    ""
  } catch {
    Invalid(s) => s
  }
  assert_true(error.contains("第3条") && error.contains("第2条"))
}

///|
test "report follows current order and retains both source positions" {
  let report = analyze([("A", 125L), ("B", 800L), ("C", 900L)], [
    ("B", 400L),
    ("C", 900L),
    ("A", 500L),
  ])
  assert_true(report.total == 3 && report.changes.length() == 2)
  let first = report.changes[0]
  assert_true(
    first.sku == "B" && first.old_record == 3 && first.new_record == 2,
  )
  assert_true(first.old_value == "8.00" && first.new_value == "4.00")
  assert_true(report.changes[1].sku == "A")
}

///|
test "distinguish descending duplicates from changed counts and equal totals" {
  let a = [("A", 7L), ("B", 9L), ("C", 7L)]
  let down = analyze(a, [("A", 9L), ("B", 7L), ("C", 7L)])
  assert_true(
    down.signal == SortedPermutation &&
    down.same_multiset &&
    down.order == "降序",
  )
  let counts = analyze(a, [("A", 7L), ("B", 9L), ("C", 9L)])
  assert_true(counts.signal == ValuesChanged && !counts.same_multiset)
  assert_true(
    diagnose([("A", 10L), ("B", 20L)], [("A", 12L), ("B", 18L)]) ==
    ValuesChanged,
  )
  assert_true(analyze(a, a).order == "非单调")
  assert_true(price_order([("A", 7L), ("B", 7L)]) == "全部相同")
}

///|
fn load_column(
  path : String,
  col : Int32,
) -> Array[(String, Int64)] raise InputError {
  column(load_table(path), col, path)
}

///|
fn analyze(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Report raise InputError {
  analyze_aligned(
    before,
    after,
    align(before, after),
    price_index(before, after),
    10000,
  )
}

///|
fn diagnose(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Signal raise InputError {
  analyze(before, after).signal
}

///|
fn invalid_keys(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Bool {
  ignore(align(before, after)) catch {
    _ => return true
  }
  false
}
