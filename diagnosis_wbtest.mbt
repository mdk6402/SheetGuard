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
  let base = load_column("baseline.csv", 2)
  assert_true(
    diagnose(base, load_column("whole-rows-sorted.csv", 2)) == Unchanged,
  )
  assert_true(
    diagnose(base, load_column("duplicate-key.csv", 2)) == InvalidKeys,
  )
  assert_true(diagnose(base, load_column("real-edit.csv", 2)) == ValuesChanged)
  assert_true(
    diagnose(base, load_column("suspect.csv", 2)) == SortedPermutation,
  )
  assert_true(
    diagnose(load_column("baseline.csv", 3), load_column("suspect.csv", 3)) ==
    ValuesChanged,
  )
}
