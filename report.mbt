///|
fn report_json(diff : Comparison, compact~ : Bool = false) -> Json {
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
    "link_count": @json.to_json(diff.flows.link_count),
    "price_links": if compact {
      @json.to_json(diff.flows.links.iter().take(8).collect())
    } else {
      @json.to_json(diff.flows.links)
    },
    "ambiguous_count": @json.to_json(diff.flows.ambiguous_count),
    "ambiguous_prices": if compact {
      @json.to_json(diff.flows.ambiguous.iter().take(4).collect())
    } else {
      @json.to_json(diff.flows.ambiguous)
    },
    "change_count": @json.to_json(r.change_count),
    "changes": if compact {
      []
    } else {
      @json.to_json(r.changes)
    },
    "other_count": @json.to_json(diff.other_count),
    "other": if compact {
      []
    } else {
      @json.to_json(diff.other)
    },
    "skipped_count": @json.to_json(diff.skipped_count),
    "skipped": @json.to_json(diff.skipped),
  }
}
