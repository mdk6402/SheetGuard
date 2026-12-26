///|
fn report_json(diff : Comparison, limit : Int32) -> Json {
  let r = diff.report
  let status = match r.signal {
    Unchanged => "unchanged"
    ValuesChanged => "values_changed"
    Permutation => "permutation"
    SortedPermutation => "sorted_permutation"
  }
  {
    "status": @json.to_json(status),
    "total": @json.to_json(r.total),
    "interval": match r.interval {
      None => @json.null
      Some(area) => @json.to_json(area)
    },
    "order": @json.to_json(r.order),
    "same_multiset": @json.to_json(r.same_multiset),
    "link_count": @json.to_json(diff.flows.links.length()),
    "price_links": @json.to_json(diff.flows.links.iter().take(limit).collect()),
    "ambiguous_count": @json.to_json(diff.flows.ambiguous.length()),
    "ambiguous_prices": @json.to_json(
      diff.flows.ambiguous.iter().take(limit).collect(),
    ),
    "change_count": @json.to_json(r.changes.length()),
    "changes": @json.to_json(r.changes.iter().take(limit).collect()),
    "other_count": @json.to_json(diff.other.length()),
    "other": @json.to_json(diff.other.iter().take(limit).collect()),
    "skipped_count": @json.to_json(diff.skipped.length()),
    "skipped": @json.to_json(diff.skipped.iter().take(limit).collect()),
  }
}
