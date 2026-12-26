///|
test "price links connect old and current owners of the same exact amount" {
  let opts = options([][:])
  let a = load_table("fixtures/baseline.csv")
  let links = compare_tables(
      a,
      load_table("fixtures/suspect.csv"),
      opts,
      "a",
      "b",
    ).flows.links
  assert_true(links.length() == 5)
  let first = links[0]
  assert_true(
    first.amount == "69.00" && first.from_sku == "S01" && first.to_sku == "S04",
  )
  assert_true(first.from_name == "电脑包" && first.to_name == "收纳包")
  assert_true(first.from_record == 2 && first.to_record == 5)
  for name in ["real-edit", "whole-rows-sorted"] {
    let flows = compare_tables(
        a,
        load_table("fixtures/" + name + ".csv"),
        opts,
        "a",
        "b",
      ).flows
    assert_true(flows.links.is_empty() && flows.ambiguous.is_empty())
  }
}

///|
test "duplicate prices include unchanged rows and never fabricate a single source" {
  let a = parse_csv("SKU,标价_元\n001,0.10\n002,0.1\n003,0.20", "a")
  let b = parse_csv("SKU,标价_元\n002,0.10\n003,0.10\n001,0.20", "b")
  let flows = compare_tables(a, b, options([][:]), "a", "b").flows
  assert_true(
    flows.links.length() == 1 &&
    flows.links[0].from_sku == "003" &&
    flows.links[0].to_sku == "001",
  )
  assert_true(
    flows.ambiguous.length() == 1 &&
    flows.ambiguous[0].amount == "0.10" &&
    flows.ambiguous[0].occurrences == 2,
  )
}

///|
test "when all changed prices repeat only grouped evidence is reported" {
  let a = parse_csv("SKU,标价_元\nA,4\nB,3\nC,4\nD,3", "a")
  let b = parse_csv("SKU,标价_元\nA,3\nB,3\nC,4\nD,4", "b")
  let flows = compare_tables(a, b, options([][:]), "a", "b").flows
  assert_true(flows.links.is_empty() && flows.ambiguous.length() == 2)
}
