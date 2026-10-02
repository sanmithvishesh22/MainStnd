// T-312 — per-item own-cost matching tests, pure unit tests.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/item_costs.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';

MaintenanceItem _item({String item = 'Engine oil', String? itemType}) =>
    MaintenanceItem(
      item: item,
      action: 'replace',
      priority: 'required',
      itemType: itemType,
    );

ServiceRecord _record({
  required List<String> items,
  double? cost = 1200,
}) => ServiceRecord(
  id: 'r-${items.join(',')}-$cost',
  serviceType: 'test',
  odometerKm: 1000,
  serviceDate: DateTime(2026, 1, 1),
  costInr: cost,
  maintenanceItems: items,
);

void main() {
  test('matches by itemType when present', () {
    expect(
      costsForItem(
        item: _item(itemType: 'engineOil'),
        records: [
          _record(items: ['engineOil']),
          _record(items: ['brakePads']),
        ],
      ),
      [1200],
    );
  });

  test('falls back to the item label when itemType is null', () {
    expect(
      costsForItem(
        item: _item(item: 'Chain clean', itemType: null),
        records: [
          _record(items: ['Chain clean']),
        ],
      ),
      [1200],
    );
  });

  test('no matching cost yields empty, not zero or null', () {
    expect(
      costsForItem(
        item: _item(itemType: 'engineOil'),
        records: [_record(items: ['brakePads'])],
      ),
      isEmpty,
    );
  });

  test('multiple matching records list individually, never summed', () {
    expect(
      costsForItem(
        item: _item(itemType: 'engineOil'),
        records: [
          _record(items: ['engineOil'], cost: 1200),
          _record(items: ['engineOil'], cost: 1500),
        ],
      ),
      [1200, 1500],
    );
  });

  test('records without costs are skipped', () {
    expect(
      costsForItem(
        item: _item(itemType: 'engineOil'),
        records: [_record(items: ['engineOil'], cost: null)],
      ),
      isEmpty,
    );
  });
}
