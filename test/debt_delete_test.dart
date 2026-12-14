import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/pages/debt_detail_page.dart';
import 'package:catatan_utang_piutang/pages/debt_list_page.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

class _FailingSaveStorageService extends DebtStorageService {
  @override
  Future<void> saveRecords(List<DebtRecord> records) async {
    throw const DebtStorageException('Simulasi gagal menyimpan ke disk.');
  }
}

void main() {
  const unpaidDebt = DebtRecord(
    id: 'rec_unpaid_debt',
    friendName: 'Made',
    type: DebtRecord.typeSayaBerutang,
    amount: 100000,
    date: '2026-12-14',
    note: 'Patungan makan',
  );
  const unpaidReceivable = DebtRecord(
    id: 'rec_unpaid_recv',
    friendName: 'Putu',
    type: DebtRecord.typeTemanBerutang,
    amount: 250000,
    date: '2026-12-13',
    note: 'Talangan buku',
  );
  const paidDebt = DebtRecord(
    id: 'rec_paid_debt',
    friendName: 'Komang',
    type: DebtRecord.typeSayaBerutang,
    amount: 50000,
    date: '2026-12-10',
    note: 'Bensin',
    isPaid: true,
  );

  Future<void> pumpApp(
    WidgetTester tester,
    List<DebtRecord> records, {
    DebtStorageService? storageService,
    Key? appKey,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      DebtStorageService.storageKey: jsonEncode(
        records.map((record) => record.toJson()).toList(),
      ),
    });

    final controller = AppThemeController();
    await controller.loadThemeMode();

    await tester.pumpWidget(
      CatatanUtangPiutangApp(
        key: appKey,
        themeController: controller,
        storageService: storageService,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'T16: Batal hapus dari detail mempertahankan catatan dan ringkasan',
    (WidgetTester tester) async {
      await pumpApp(tester, const <DebtRecord>[unpaidDebt, unpaidReceivable]);

      await tester.tap(find.byKey(const Key('record_card_rec_unpaid_debt')));
      await tester.pumpAndSettle();
      expect(find.byType(DebtDetailPage), findsOneWidget);

      final deleteBtn = find.byKey(const Key('detail_delete_button'));
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Catatan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_cancel_delete_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DebtDetailPage), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      expect(find.text('Made'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp100.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp250.000'),
        ),
        findsOneWidget,
      );
      expect(await DebtStorageService().loadRecords(), hasLength(2));
    },
  );

  testWidgets(
    'T17: Konfirmasi hapus catatan belum lunas menghilangkan catatan dan mengurangi total terkait',
    (WidgetTester tester) async {
      await pumpApp(tester, const <DebtRecord>[unpaidDebt, unpaidReceivable]);

      await tester.tap(find.byKey(const Key('record_card_rec_unpaid_debt')));
      await tester.pumpAndSettle();

      final deleteBtn = find.byKey(const Key('detail_delete_button'));
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DebtListPage), findsOneWidget);
      expect(find.text('Catatan berhasil dihapus.'), findsOneWidget);
      expect(find.text('Made'), findsNothing);
      expect(find.text('Putu'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp250.000'),
        ),
        findsOneWidget,
      );

      final stored = await DebtStorageService().loadRecords();
      expect(stored, equals(<DebtRecord>[unpaidReceivable]));
    },
  );

  testWidgets('T18: Hapus catatan lunas tidak mengubah total belum lunas', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const <DebtRecord>[
      unpaidDebt,
      unpaidReceivable,
      paidDebt,
    ]);

    final paidCard = find.byKey(const Key('record_card_rec_paid_debt'));
    await tester.drag(
      find.byKey(const Key('debt_records_list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(paidCard);
    await tester.pumpAndSettle();

    final deleteBtn = find.byKey(const Key('detail_delete_button'));
    await tester.ensureVisible(deleteBtn);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm_delete_button')));
    await tester.pumpAndSettle();

    expect(find.byType(DebtListPage), findsOneWidget);
    expect(find.text('Komang'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('summary_debt_card')),
        matching: find.text('Rp100.000'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('summary_receivable_card')),
        matching: find.text('Rp250.000'),
      ),
      findsOneWidget,
    );

    final stored = await DebtStorageService().loadRecords();
    expect(stored, hasLength(2));
    expect(stored.any((r) => r.id == 'rec_paid_debt'), isFalse);
  });

  testWidgets(
    'T26: Swipe kiri batal mempertahankan data; konfirmasi gagal simpan mempertahankan card; konfirmasi sukses menghapus',
    (WidgetTester tester) async {
      // 1. Swipe kiri lalu gagal simpan -> card tidak hilang & error tampil.
      await pumpApp(
        tester,
        const <DebtRecord>[unpaidDebt, unpaidReceivable],
        storageService: _FailingSaveStorageService(),
        appKey: const ValueKey<String>('swipe_fail_app'),
      );

      await tester.drag(
        find.byKey(const Key('record_card_rec_unpaid_debt')),
        const Offset(-500, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hapus Catatan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Simulasi gagal menyimpan ke disk.'), findsOneWidget);
      expect(find.text('Made'), findsOneWidget);
      expect(await DebtStorageService().loadRecords(), hasLength(2));

      // 2. Swipe kiri lalu batal -> data tetap; lalu swipe kiri dan konfirmasi -> terhapus.
      await pumpApp(tester, const <DebtRecord>[
        unpaidDebt,
        unpaidReceivable,
      ], appKey: const ValueKey<String>('swipe_success_app'));

      await tester.drag(
        find.byKey(const Key('record_card_rec_unpaid_debt')),
        const Offset(-500, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hapus Catatan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_cancel_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Made'), findsOneWidget);
      expect(await DebtStorageService().loadRecords(), hasLength(2));

      await tester.drag(
        find.byKey(const Key('record_card_rec_unpaid_debt')),
        const Offset(-500, 0),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Made'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp250.000'),
        ),
        findsOneWidget,
      );
      expect(
        await DebtStorageService().loadRecords(),
        equals(<DebtRecord>[unpaidReceivable]),
      );
    },
  );
}
