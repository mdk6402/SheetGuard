///|
test "local window includes interior unchanged prices, never infers a mixed edit" {
  let a = [("A", 80L), ("B", 40L), ("C", 30L), ("D", 20L), ("E", 10L)]
  let b = [("A", 80L), ("B", 20L), ("C", 30L), ("D", 40L), ("E", 10L)]
  let report = analyze(a, b)
  assert_true(
    report.interval ==
    Some({ first_record: 3, last_record: 5, order: "升序", }),
  )
  assert_true(analyze(b, a).interval == None)
  let reordered = [("E", 10L), ("B", 20L), ("C", 30L), ("D", 40L), ("A", 80L)]
  assert_true(analyze(a, reordered).interval == None)
  b[2] = ("C", 35L)
  assert_true(analyze(a, b).interval == None)
}

///|
test "descending subrange and disjoint changes" {
  let a = [("A", 10L), ("B", 20L), ("C", 30L), ("D", 40L), ("E", 50L)]
  let b = [("A", 10L), ("B", 40L), ("C", 30L), ("D", 20L), ("E", 50L)]
  assert_true(
    analyze(a, b).interval ==
    Some({ first_record: 3, last_record: 5, order: "降序", }),
  )
  let mixed = [("A", 20L), ("B", 10L), ("C", 30L), ("D", 50L), ("E", 40L)]
  assert_true(analyze(a, mixed).interval == None)
}
