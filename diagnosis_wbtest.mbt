///|
test "same prices, different owners" {
  let a = [
    ("S01", 69),
    ("S02", 35),
    ("S03", 98),
    ("S04", 49),
    ("S05", 88),
    ("S06", 55),
  ]
  let b = [
    ("S01", 35),
    ("S02", 49),
    ("S03", 55),
    ("S04", 69),
    ("S05", 88),
    ("S06", 98),
  ]
  assert_true(diagnose(a, b) == SortedPermutation)
  assert_true(diagnose(a, a.rev()) == Unchanged)
}

///|
test "changed price, duplicate keys, repeated prices" {
  let a = [("X", 9), ("Y", 7), ("Z", 7)]
  assert_true(diagnose(a, [("X", 7), ("Y", 7), ("Z", 10)]) == ValuesChanged)
  assert_true(diagnose(a, [("X", 7), ("X", 7), ("Z", 9)]) == InvalidKeys)
  assert_true(diagnose(a, [("X", 7), ("Y", 7), ("Z", 9)]) == SortedPermutation)
  assert_true(diagnose(a, [("X", 7), ("Y", 9), ("Z", 7)]) == Permutation)
}

///|
test "price fixtures and independent stock edit" {
  let base = load_column("fixtures/baseline.csv", 2)
  assert_true(
    diagnose(base, load_column("fixtures/whole-rows-sorted.csv", 2)) ==
    Unchanged,
  )
  assert_true(
    diagnose(base, load_column("fixtures/duplicate-key.csv", 2)) == InvalidKeys,
  )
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
  let t = parse_csv("SKU,p\n001,2147483648", "input")
  assert_true((Some(column(t, 1, "input")) catch { _ => None }) is None)
  assert_true((Some(column(t, 2, "input")) catch { _ => None }) is None)
}
