import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/domain/events/hash_chain.dart';
import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/expense_category.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:fairtrail/domain/services/version_diff.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEvent _event(String id, String payload, {String? ref}) => LedgerEvent(
  id: id,
  familyId: 'f',
  seq: 1,
  type: ref == null ? EventType.expenseCreated : EventType.expenseCorrected,
  actorId: 'a',
  refEventId: ref,
  createdAt: DateTime.utc(2026, 12, 1),
  payload: payload,
  prevHash: genesisHash,
  hash: 'x',
);

String _payload(String category, {String? label}) => buildExpensePayload(
  amountMinor: 1000,
  currency: 'USD',
  date: DateTime(2026, 12, 1),
  childId: 'c',
  category: category,
  categoryLabel: label,
  payerSharePercent: 50,
);

void main() {
  group('CategoryRef', () {
    test('fixed wires keep their labels forever', () {
      for (final c in ExpenseCategory.values) {
        final r = CategoryRef.resolve(c.wire);
        expect(r.label, c.label);
        expect(r.isCustom, isFalse);
      }
    });

    test('custom name becomes custom:<slug> with the typed label', () {
      final r = CategoryRef.custom('  After-school   Care ')!;
      expect(r.wire, 'custom:after-school-care');
      expect(r.label, 'After-school Care');
      expect(r.isCustom, isTrue);
    });

    test('a name matching a fixed category is that category', () {
      expect(CategoryRef.custom('School')!.wire, 'school');
      expect(CategoryRef.custom('other')!.isCustom, isFalse);
    });

    test('blank or symbol-only names are rejected', () {
      expect(CategoryRef.custom('   '), isNull);
      expect(CategoryRef.custom('---'), isNull);
    });

    test('non-Latin and accented names stay distinct', () {
      final a = CategoryRef.custom('Café')!;
      final b = CategoryRef.custom('Caf')!;
      expect(a.wire, isNot(b.wire));
      expect(CategoryRef.custom('学校')!.wire, startsWith('custom:'));
    });

    test('resolve: missing label falls back to the slug, junk to Other', () {
      expect(CategoryRef.resolve('custom:swim-club').label, 'Swim club');
      expect(
        CategoryRef.resolve('custom:swim-club', label: 'Swim Club').label,
        'Swim Club',
      );
      expect(CategoryRef.resolve('custom:').label, 'Other');
      expect(CategoryRef.resolve('spaceship').label, 'Other');
    });

    test('customCategoriesOf: latest label wins, fixed are skipped', () {
      final list = customCategoriesOf([
        (category: 'school', label: null),
        (category: 'custom:swim', label: 'swim'),
        (category: 'custom:swim', label: 'Swim'),
        (category: 'custom:art', label: 'Art'),
      ]);
      expect([for (final c in list) c.label], ['Art', 'Swim']);
    });
  });

  group('payload and fold', () {
    test('fixed category writes no label, so old payloads are unchanged', () {
      expect(
        _payload('school', label: 'ignored'),
        isNot(contains('category_label')),
      );
    });

    test('custom category round-trips through the fold', () {
      final r = CategoryRef.custom('Swim Club')!;
      final state = foldLedger([
        _event('e1', _payload(r.wire, label: r.label)),
      ]);
      final v = state.expenses.single.current;
      expect(v.category, 'custom:swim-club');
      expect(v.categoryName, 'Swim Club');
    });

    test('old event with an unknown wire still folds and reads as Other', () {
      final state = foldLedger([_event('e1', _payload('spaceship'))]);
      expect(state.expenses.single.current.categoryName, 'Other');
    });

    test('changing the category shows up in the correction diff', () {
      final state = foldLedger([
        _event('e1', _payload('school')),
        _event('e2', _payload('custom:swim', label: 'Swim'), ref: 'e1'),
      ]);
      final e = state.expenses.single;
      expect(
        changedFields(e.versions[0], e.versions[1]),
        contains(ExpenseField.category),
      );
    });
  });
}
