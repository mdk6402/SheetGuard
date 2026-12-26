///|
/// Small non-resolving XML reader for SpreadsheetML parts. Retain UTF-16 offsets
/// so exporting a workbook only replaces the selected <c> elements.
struct Element {
  name : String
  attrs : Map[String, String]
  children : Array[Element]
  mut text : String
  start : Int32
  mut end : Int32
}

///|
fn Element::attr(self : Element, name : String) -> String {
  self.attrs.get(name).unwrap_or("")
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
  let body = s[start + 1:end - 1].trim().trim_end(chars="/").trim_end()
  let split = body.find_by(c => c.to_int() <= 32).unwrap_or(body.length())
  let name = body[:split].to_owned()
  guard name != "" else { raise Invalid("空 XML 标签") }
  let mut rest = body[split:].trim_start()
  let attrs : Map[String, String] = Map([])
  while rest.length() > 0 {
    guard rest.split_once("=") is Some((key, value)) else {
      raise Invalid("无效的 XML 属性")
    }
    let quoted = value.trim_start()
    guard quoted.length() > 1 && (quoted[0] == 34 || quoted[0] == 39) else {
      raise Invalid("缺少 XML 引号")
    }
    guard quoted[1:].find_code_unit(quoted[0]) is Some(n) else {
      raise Invalid("未闭合的 XML 属性")
    }
    let attr = key.trim_end().to_owned()
    if attr == "" || attrs.contains(attr) {
      raise Invalid("空白或重复的 XML 属性")
    }
    attrs[attr] = unescape_xml(quoted[1:1 + n])
    rest = quoted[n + 2:].trim_start()
  }
  { name: local_name(name), attrs, children: [], text: "", start, end, }
}

///|
fn parse_xml(s : String) -> Element raise InputError {
  let root : Element = {
    name: "",
    attrs: Map([]),
    children: [],
    text: "",
    start: 0,
    end: 0,
  }
  let stack = [root]
  let mut pos = 0
  let mut nodes = 0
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
    if s[pos:].has_prefix("<?") || s[pos:].has_prefix("<!--") {
      let marker = if s[pos + 1] == 63 { "?>" } else { "-->" }
      guard s[pos:].find(marker) is Some(offset) else {
        raise Invalid("XML 注释或声明未闭合")
      }
      pos += offset + marker.length()
      continue
    }
    if s[pos:].has_prefix("<!") {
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
    } else {
      nodes += 1
      if nodes > 400000 || stack.length() > 64 {
        raise Invalid("工作表 XML 超过处理上限")
      }
      let el = xml_element(s, start, pos)
      parent.children.push(el)
      if s[pos - 2] != 47 {
        stack.push(el)
      }
    }
  }
  guard stack.length() == 1 && root.children.length() == 1 else {
    raise Invalid("XML 结构不完整")
  }
  root.children[0]
}
