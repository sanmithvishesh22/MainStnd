// T-312 — per-item own-cost matching, pure and Firebase-free.
//
// Joins a schedule item against service history by the same key rule
// T-305 stores: `itemType` when the schedule item carries one, else
// the item label. Returns matching recorded costs in record order as
// a LIST — callers display each, never sum them.

import 'models/service_interval_rule.dart';
import 'models/service_record.dart';

/// Recorded costs for [item] across [records]: every non-null `costInr`
/// on records whose stored identifiers contain the item's key.
List<num> costsForItem({
  required MaintenanceItem item,
  required List<ServiceRecord> records,
}) {
  final key = item.itemType ?? item.item;
  return [
    for (final record in records)
      if (record.maintenanceItems.contains(key) &&
          record.costInr != null)
        record.costInr!,
  ];
}
