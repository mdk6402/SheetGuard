///|
test "decimal prices are exact up to the Int64 cent boundary" {
  for s in ["69", "69.0", "069.00"] {
    assert_true(cents(s, "p") == 6900L)
  }
  assert_true(amount_text(cents("0.05", "p")) == "0.05")
  assert_true(
    amount_text(cents("92233720368547758.07", "p")) == "92233720368547758.07",
  )
}

///|
test "reject malformed, overprecise and overflowing prices" {
  for
    s in [
      "", ".1", "1.", "-1", "1,000", "69.009", "1.0.0", "1e2", "92233720368547758.08",
      "92233720368547759", "9223372036854775808",
    ] {
    assert_true((Some(cents(s, "p")) catch { _ => None }) is None)
  }
}
