///|
/// Small non-resolving XML reader for SpreadsheetML parts. Retain UTF-16 offsets
/// so exporting a workbook only replaces the selected <c> elements.
struct Element {
  name : String
  attrs : Array[(String, String)]
  children : Array[Element]
  mut text : String
  start : Int32
  mut end : Int32
}

///|
fn Element::attr(self : Element, name : String) -> String {
  for attr in self.attrs {
    if attr.0 == name {
      return attr.1
    }
  }
  ""
}

///|
fn Element::child(self : Element, name : String) -> Element? {
  for node in self.children {
    if node.name == name {
      return Some(node)
    }
  }
  None
}

///|
fn Element::require_child(
  self : Element,
  name : String,
) -> Element raise InputError {
  guard self.child(name) is Some(node) else {
    raise Invalid("XLSX 缺少 \{name}")
  }
  node
}

///|
fn parse_nat(
  s : String,
  label : String,
  radix~ : Int32 = 10,
) -> Int32 raise InputError {
  guard s != "" else { raise Invalid("\{label}为空") }
  let mut value = 0
  for c in s {
    let d = if c >= '0' && c <= '9' {
      c.to_int() - 48
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 87
    } else if c >= 'A' && c <= 'F' {
      c.to_int() - 55
    } else {
      radix
    }
    if d >= radix || value > (2147483647 - d) / radix {
      raise Invalid("\{label}不是有效整数")
    }
    value = value * radix + d
  }
  value
}

///|
fn unescape_xml(s : StringView) -> String raise InputError {
  if !s.contains("&") {
    return s.to_owned()
  }
  let out = StringBuilder()
  for i, chunk in s.split("&").collect() {
    if i == 0 {
      out.write_view(chunk)
      continue
    }
    guard chunk.split_once(";") is Some((code, rest)) else {
      raise Invalid("无效的 XML 实体")
    }
    let ch = match code.to_owned() {
      "amp" => '&'
      "lt" => '<'
      "gt" => '>'
      "quot" => '"'
      "apos" => '\''
      _ => {
        let n = if code.strip_prefix("#x") is Some(hex) {
          parse_nat(hex.to_owned(), "XML 码位", radix=16)
        } else if code.strip_prefix("#") is Some(num) {
          parse_nat(num.to_owned(), "XML 码位")
        } else {
          raise Invalid("不支持的 XML 实体")
        }
        guard n.to_char() is Some(value) else {
          raise Invalid("无效的 XML 码位")
        }
        value
      }
    }
    out.write_char(ch)
    out.write_view(rest)
  }
  out.to_string()
}

///|
fn local_name(name : String) -> String {
  if name.split_once(":") is Some((_, short_name)) {
    short_name.to_owned()
  } else {
    name
  }
}

///|
fn xml_element(
  s : String,
  start : Int32,
  end : Int32,
) -> Element raise InputError {
  // Names and delimiters are ASCII. Slice only completed tokens, including
  // quoted attribute values, so non-ASCII text stays intact.
  let mut i = start + 1
  let stop = if s[end - 2] == 47 { end - 2 } else { end - 1 }
  while i < stop && s[i] > 32 {
    i += 1
  }
  if i == start + 1 {
    raise Invalid("空 XML 标签")
  }
  let name = s[start + 1:i].to_owned()
  let attrs : Array[(String, String)] = []
  while i < stop {
    while i < stop && s[i] <= 32 {
      i += 1
    }
    if i == stop {
      break
    }
    let key_start = i
    while i < stop && s[i] != 61 && s[i] > 32 {
      i += 1
    }
    let key = s[key_start:i].to_owned()
    while i < stop && s[i] <= 32 {
      i += 1
    }
    if i >= stop || s[i] != 61 || key == "" {
      raise Invalid("无效的 XML 属性")
    }
    i += 1
    while i < stop && s[i] <= 32 {
      i += 1
    }
    if i >= stop || (s[i] != 34 && s[i] != 39) {
      raise Invalid("缺少 XML 引号")
    }
    let quote = s[i]
    i += 1
    let value_start = i
    while i < stop && s[i] != quote {
      i += 1
    }
    if i == stop {
      raise Invalid("未闭合的 XML 属性")
    }
    if attrs.length() >= 256 || attrs.any(a => a.0 == key) {
      raise Invalid("XML 属性重复或过多")
    }
    attrs.push((key, unescape_xml(s[value_start:i])))
    i += 1
  }
  { name: local_name(name), attrs, children: [], text: "", start, end, }
}

///|
/// Consume sheet rows or shared strings as soon as each subtree closes.
/// Metadata parsing keeps the normal tree and its original element budget.
fn parse_xml(
  s : String,
  stream~ : String = "",
  consume~ : (Element) -> Unit raise InputError = fn(_) { () },
) -> Element raise InputError {
  let root : Element = {
    name: "",
    attrs: [],
    children: [],
    text: "",
    start: 0,
    end: 0,
  }
  let stack = [root]
  let mut pos = 0
  let mut nodes = 0
  let mut retained = 0
  let mut checkpoint = 0
  let max_nodes = if stream == "" { 400000 } else { 3500000 }
  fn streamed(parent : Element, el : Element) -> Bool {
    stream != "" &&
    parent.name == stream &&
    (
      (stream == "sheetData" && el.name == "row" && stack.length() == 3) ||
      (stream == "sst" && el.name == "si" && stack.length() == 2)
    )
  }
  fn complete(el : Element) -> Unit raise InputError {
    let parent = stack[stack.length() - 1]
    if streamed(parent, el) {
      consume(el)
      retained = checkpoint
    } else {
      parent.children.push(el)
    }
  }
  while pos < s.length() {
    let parent = stack[stack.length() - 1]
    if s[pos] != 60 {
      let stop = pos + s[pos:].find("<").unwrap_or(s.length() - pos)
      let raw = s[pos:stop]
      if parent.name == "t" || parent.name == "v" {
        parent.text += unescape_xml(raw)
      } else if stack.length() == 1 && raw.trim().length() > 0 {
        raise Invalid("XML 根节点外有内容")
      }
      pos = stop
      continue
    }
    if pos + 1 >= s.length() {
      raise Invalid("XML 标签未闭合")
    }
    if s[pos + 1] == 63 || (s[pos + 1] == 33 && s[pos:].has_prefix("<!--")) {
      let marker = if s[pos + 1] == 63 { "?>" } else { "-->" }
      guard s[pos:].find(marker) is Some(offset) else {
        raise Invalid("XML 注释或声明未闭合")
      }
      pos += offset + marker.length()
      continue
    }
    if s[pos + 1] == 33 {
      raise Invalid("不支持 XML 声明或外部实体")
    }
    let start = pos
    let mut quote = 0
    while pos < s.length() {
      let c = s[pos].to_int()
      pos += 1
      if quote != 0 {
        if c == quote {
          quote = 0
        }
      } else if c == 34 || c == 39 {
        quote = c
      } else if c == 62 {
        break
      }
    }
    if s[pos - 1] != 62 || pos - start < 3 || quote != 0 {
      raise Invalid("XML 标签未闭合")
    }
    if s[start + 1] == 47 {
      guard stack.length() > 1 &&
        local_name(s[start + 2:pos - 1].trim().to_owned()) == parent.name else {
        raise Invalid("XML 标签不匹配")
      }
      parent.end = pos
      ignore(stack.pop())
      complete(parent)
    } else {
      nodes += 1
      retained += 1
      if nodes > max_nodes || retained > 400000 || stack.length() > 64 {
        raise Invalid("工作表 XML 超过处理上限")
      }
      let el = xml_element(s, start, pos)
      if streamed(parent, el) {
        checkpoint = retained - 1
      }
      if s[pos - 2] != 47 {
        stack.push(el)
      } else {
        complete(el)
      }
    }
  }
  guard stack.length() == 1 && root.children.length() == 1 else {
    raise Invalid("XML 结构不完整")
  }
  root.children[0]
}
