///|
/// Convert a non-negative decimal price to cents without ever rounding.
fn cents(text : String, at : String) -> Int64 raise InputError {
  let mut amount = 0L
  let mut scale = -1
  let mut digits = 0
  for c in text {
    if c == '.' && scale < 0 && digits > 0 {
      scale = 0
      continue
    }
    guard c >= '0' && c <= '9' && scale < 2 else {
      raise Invalid("\{at}：需要非负金额，最多两位小数")
    }
    let d = (c.to_int() - 48).to_int64()
    if amount > (9223372036854775807L - d) / 10L {
      raise Invalid("\{at}：金额溢出")
    }
    amount = amount * 10L + d
    digits += 1
    if scale >= 0 {
      scale += 1
    }
  }
  if digits == 0 || scale == 0 {
    raise Invalid("\{at}：金额为空或不完整")
  }
  let factor = if scale < 0 { 100L } else if scale == 1 { 10L } else { 1L }
  if amount > 9223372036854775807L / factor {
    raise Invalid("\{at}：金额溢出")
  }
  amount * factor
}

///|
fn amount_text(value : Int64) -> String {
  let fraction = value % 100L
  let pad = if fraction < 10L { "0" } else { "" }
  "\{value/100L}.\{pad}\{fraction}"
}
