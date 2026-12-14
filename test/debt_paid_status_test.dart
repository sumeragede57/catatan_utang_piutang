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

void main() {
  const unpaidDebt = DebtRecord(
    id: 'rec_debt_100',
    friendName: 'Made',
    type: DebtRecord.typeSayaBerutang,
    amount: 100000,
    date: '2026-12-14',
    note: 'Patungan makan',
  );
  const unpaidReceivable = DebtRecord(
    id: 'rec_recv_250',
    friendName: 'Putu',
    type: DebtRecord.typeTemanBerutang,
    amount: 250000,
    date: '2026-12-13',
    note: 'Talangan buku',
  );

  Future<void> pumpWithInitialRecords(
    WidgetTester tester,
    List<DebtRecord> records,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      DebtStorageService.storageKey: jsonEncode(
        records.map((record) => record.toJson()).toList(),
      ),
    });

    final controller = AppThemeController();
    await controller.loadThemeMode();

    await tester.pumpWidget(
      CatatanUtangPiutangApp(themeController: controller),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'T12–T14: Ringkasan terpisah, tandai utang lunas (abu-abu), dan tandai piutang lunas tetap tersimpan',
    (WidgetTester tester) async {
      await pumpWithInitialRecords(tester, const <DebtRecord>[
        unpaidDebt,
        unpaidReceivable,
      ]);

      // T12: Ringkasan utang Rp100.000 dan piutang Rp250.000 terpisah.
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

      // T13: Buka detail utang Rp100.000 lalu tandai lunas.
      await tester.tap(find.byKey(const Key('record_card_rec_debt_100')));
      await tester.pumpAndSettle();
      expect(find.byType(DebtDetailPage), findsOneWidget);

      final markPaidBtn = find.byKey(const Key('detail_mark_paid_button'));
      await tester.ensureVisible(markPaidBtn);
      await tester.tap(markPaidBtn);
      await tester.pumpAndSettle();

      expect(find.text('Tandai Lunas?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_mark_paid_button')));
      await tester.pumpAndSettle();

      // Tombol Tandai Lunas hilang setelah lunas.
      expect(find.byKey(const Key('detail_mark_paid_button')), findsNothing);
      expect(find.text('Catatan berhasil ditandai lunas.'), findsOneWidget);
      expect(find.text('Lunas'), findsWidgets);

      // Kembali ke daftar: utang Rp0, piutang tetap Rp250.000, card utang abu-abu.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      expect(find.byType(DebtListPage), findsOneWidget);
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

      final paidDebtCard = tester.widget<Container>(
        find.byKey(const Key('record_card_rec_debt_100')),
      );
      final paidDebtDecoration = paidDebtCard.decoration! as BoxDecoration;
      expect(paidDebtDecoration.color, AppColors.light.paidSurface);

      // T14: Tandai piutang Rp250.000 lunas -> piutang Rp0, catatan tetap tersimpan.
      await tester.tap(find.byKey(const Key('record_card_rec_recv_250')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('detail_mark_paid_button')),
      );
      await tester.tap(find.byKey(const Key('detail_mark_paid_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_mark_paid_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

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
          matching: find.text('Rp0'),
        ),
        findsOneWidget,
      );
      expect(find.text('Made'), findsOneWidget);
      expect(find.text('Putu'), findsOneWidget);

      final stored = await DebtStorageService().loadRecords();
      expect(stored, hasLength(2));
      expect(stored.every((record) => record.isPaid), isTrue);
    },
  );

  testWidgets('T15: Batal pelunasan tidak mengubah status dan total', (
    WidgetTester tester,
  ) async {
    await pumpWithInitialRecords(tester, const <DebtRecord>[
      unpaidDebt,
      unpaidReceivable,
    ]);

    await tester.tap(find.byKey(const Key('record_card_rec_debt_100')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('detail_mark_paid_button')),
    );
    await tester.tap(find.byKey(const Key('detail_mark_paid_button')));
    await tester.pumpAndSettle();

    expect(find.text('Tandai Lunas?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_cancel_paid_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('detail_mark_paid_button')), findsOneWidget);
    expect(find.text('Belum Lunas'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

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
    final debtRecord = stored.firstWhere((r) => r.id == 'rec_debt_100');
    expect(debtRecord.isPaid, isFalse);
  });
}
