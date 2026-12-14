import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/pages/debt_detail_page.dart';
import 'package:catatan_utang_piutang/pages/debt_form_page.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

class _DelayedPaymentStorageService extends DebtStorageService {
  _DelayedPaymentStorageService(this.saveCompleter);

  final Completer<void> saveCompleter;
  int addPaymentCalls = 0;

  @override
  Future<DebtRecord> addPayment(
    String recordId, {
    required int amount,
    required String date,
  }) async {
    addPaymentCalls++;
    await saveCompleter.future;
    return super.addPayment(recordId, amount: amount, date: date);
  }
}

void main() {
  const sampleDebt = DebtRecord(
    id: 'rec_cicil_1',
    friendName: 'Made',
    type: DebtRecord.typeSayaBerutang,
    amount: 200000,
    date: '2026-12-10',
    note: 'Pinjam beli jaket',
  );
  const sampleReceivable = DebtRecord(
    id: 'rec_cicil_2',
    friendName: 'Putu',
    type: DebtRecord.typeTemanBerutang,
    amount: 300000,
    date: '2026-12-11',
    note: 'Talangan registrasi',
  );

  Future<void> pumpApp(
    WidgetTester tester,
    List<Map<String, dynamic>> rawJsonRecords, {
    DebtStorageService? storageService,
    Key? appKey,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      DebtStorageService.storageKey: jsonEncode(rawJsonRecords),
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

  Future<void> submitPartialPayment(
    WidgetTester tester,
    String amountText, {
    bool confirm = true,
  }) async {
    final recordBtn = find.byKey(const Key('detail_record_payment_button'));
    await tester.ensureVisible(recordBtn);
    await tester.tap(recordBtn);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('payment_amount_field')),
      amountText,
    );
    await tester.tap(find.byKey(const Key('payment_dialog_next_button')));
    await tester.pumpAndSettle();

    if (confirm) {
      await tester.tap(find.byKey(const Key('confirm_save_payment_button')));
      await tester.pumpAndSettle();
    } else {
      await tester.tap(find.byKey(const Key('confirm_cancel_payment_button')));
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'T29 & T31 & T35: Pembayaran bertahap, pelunasan otomatis, ringkasan, daftar, dan persistensi setelah dibuka ulang',
    (WidgetTester tester) async {
      await pumpApp(tester, <Map<String, dynamic>>[
        sampleDebt.toJson(),
        sampleReceivable.toJson(),
      ]);

      // Buka detail utang Rp200.000.
      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();
      expect(find.byType(DebtDetailPage), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);

      // Cicilan 1: Rp50.000 (25%).
      await submitPartialPayment(tester, '50000');
      expect(find.text('25%'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_total_paid')),
          matching: find.text('Rp50.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_remaining_amount')),
          matching: find.text('Rp150.000'),
        ),
        findsOneWidget,
      );
      expect(find.text('Dibayar Sebagian'), findsWidgets);

      // Tunggu snackbar selesai lalu cicilan 2: Rp70.000 (total Rp120.000 = 60%).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await submitPartialPayment(tester, '70000');
      expect(find.text('60%'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_remaining_amount')),
          matching: find.text('Rp80.000'),
        ),
        findsOneWidget,
      );
      expect(find.text('2x'), findsOneWidget);

      // Kembali ke daftar: nominal utama menampilkan sisa Rp80.000, badge Dibayar Sebagian, ringkasan Rp80.000 & Rp300.000.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('partial_badge_rec_cicil_1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('amount_column_rec_cicil_1')),
          matching: find.text('80.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp80.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp300.000'),
        ),
        findsOneWidget,
      );

      // Simulasi tutup aplikasi dan buka ulang (T35): riwayat & sisa tetap tersimpan.
      final reopenedController = AppThemeController();
      await reopenedController.loadThemeMode();
      await tester.pumpWidget(
        CatatanUtangPiutangApp(
          key: const ValueKey<String>('reopened_partial'),
          themeController: reopenedController,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp80.000'),
        ),
        findsOneWidget,
      );

      // Buka lagi detail lalu bayar sisa Rp80.000 -> otomatis Lunas (T31).
      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();
      await submitPartialPayment(tester, '80000');

      expect(find.text('100%'), findsOneWidget);
      expect(find.byKey(const Key('detail_edit_button')), findsNothing);
      expect(
        find.byKey(const Key('detail_record_payment_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('detail_cancel_paid_button')),
        findsOneWidget,
      );
      expect(find.text('3x'), findsOneWidget);

      // Kembali ke daftar: ringkasan utang Rp0, card menampilkan nominal asli 200.000 warna abu-abu.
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
          of: find.byKey(const Key('amount_column_rec_cicil_1')),
          matching: find.text('200.000'),
        ),
        findsOneWidget,
      );
      final paidCard = tester.widget<Container>(
        find.byKey(const Key('record_card_rec_cicil_1')),
      );
      expect(
        (paidCard.decoration! as BoxDecoration).color,
        AppColors.light.paidSurface,
      );
    },
  );

  testWidgets(
    'T30: Validasi menolak nominal 0, negatif, bukan angka, dan melebihi sisa tagihan',
    (WidgetTester tester) async {
      await pumpApp(tester, <Map<String, dynamic>>[sampleDebt.toJson()]);

      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('detail_record_payment_button')),
      );
      await tester.tap(find.byKey(const Key('detail_record_payment_button')));
      await tester.pumpAndSettle();

      for (final invalid in <String>['', 'abc', '0', '-5000', '250000']) {
        await tester.enterText(
          find.byKey(const Key('payment_amount_field')),
          invalid,
        );
        await tester.tap(find.byKey(const Key('payment_dialog_next_button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Konfirmasi Pembayaran?'),
          findsNothing,
          reason: 'Nominal "$invalid" seharusnya ditolak',
        );
      }

      await tester.tap(find.byKey(const Key('payment_dialog_cancel_button')));
      await tester.pumpAndSettle();

      final stored = await DebtStorageService().loadRecords();
      expect(stored.single.effectivePayments, isEmpty);
    },
  );

  testWidgets(
    'T32: Batalkan Pelunasan hanya membatalkan pembayaran terakhir tanpa menghapus riwayat sebelumnya',
    (WidgetTester tester) async {
      final paidWithHistory = sampleDebt.copyWith(
        payments: const <PaymentRecord>[
          PaymentRecord(id: 'pay_1', amount: 80000, date: '2026-12-11'),
          PaymentRecord(id: 'pay_2', amount: 120000, date: '2026-12-12'),
        ],
      );
      await pumpApp(tester, <Map<String, dynamic>>[paidWithHistory.toJson()]);

      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();
      expect(find.text('2x'), findsOneWidget);

      // Batalkan Pelunasan -> hanya pay_2 dibatalkan, pay_1 tetap ada -> status Dibayar Sebagian, sisa Rp120.000.
      await tester.ensureVisible(
        find.byKey(const Key('detail_cancel_paid_button')),
      );
      await tester.tap(find.byKey(const Key('detail_cancel_paid_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_unpaid_button')));
      await tester.pumpAndSettle();

      expect(find.text('1x'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('Dibayar Sebagian'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_remaining_amount')),
          matching: find.text('Rp120.000'),
        ),
        findsOneWidget,
      );

      // Tunggu snackbar lalu batalkan pembayaran terakhir (pay_1) -> kembali Belum Lunas, sisa Rp200.000.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final cancelLastBtn = find.byKey(
        const Key('detail_cancel_last_payment_button'),
      );
      await tester.ensureVisible(cancelLastBtn);
      await tester.tap(cancelLastBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_cancel_last_payment_ok')));
      await tester.pumpAndSettle();

      expect(find.text('0x'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Belum Lunas'), findsOneWidget);

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp200.000'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T33: Catatan dengan pembayaran mengunci nominal awal dan jenis di UI serta service',
    (WidgetTester tester) async {
      final partialRecord = sampleDebt.copyWith(
        payments: const <PaymentRecord>[
          PaymentRecord(id: 'pay_1', amount: 50000, date: '2026-12-11'),
        ],
      );
      await pumpApp(tester, <Map<String, dynamic>>[partialRecord.toJson()]);

      // Service guard menolak perubahan nominal atau jenis.
      final service = DebtStorageService();
      await expectLater(
        service.updateRecord(partialRecord.copyWith(amount: 250000)),
        throwsA(isA<DebtStorageException>()),
      );
      await expectLater(
        service.updateRecord(
          partialRecord.copyWith(type: DebtRecord.typeTemanBerutang),
        ),
        throwsA(isA<DebtStorageException>()),
      );

      // UI guard mengunci field amount & radio jenis, namun nama/keterangan tetap bisa diubah.
      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('detail_edit_button')));
      await tester.tap(find.byKey(const Key('detail_edit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DebtFormPage), findsOneWidget);
      expect(find.byKey(const Key('form_partial_lock_banner')), findsOneWidget);
      final amountField = tester.widget<TextFormField>(
        find.byKey(const Key('form_amount')),
      );
      expect(amountField.enabled, isFalse);

      await tester.enterText(
        find.byKey(const Key('form_friend_name')),
        'Made Baru',
      );
      await tester.ensureVisible(find.byKey(const Key('form_submit_button')));
      await tester.tap(find.byKey(const Key('form_submit_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      final stored = await service.loadRecords();
      expect(stored.single.friendName, 'Made Baru');
      expect(stored.single.amount, 200000);
      expect(stored.single.totalPaid, 50000);
    },
  );

  testWidgets(
    'T34: Kompatibilitas data lama memigrasikan catatan lunas sebagai pembayaran penuh tanpa mengarang tanggal',
    (WidgetTester tester) async {
      // Format JSON lama tanpa field "payments".
      final legacyRecords = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'legacy_paid_1',
          'friendName': 'Wayan Lama',
          'type': DebtRecord.typeSayaBerutang,
          'amount': 150000,
          'date': '2026-11-01',
          'note': 'Catatan lama sudah lunas',
          'isPaid': true,
        },
        <String, dynamic>{
          'id': 'legacy_unpaid_2',
          'friendName': 'Kadek Lama',
          'type': DebtRecord.typeTemanBerutang,
          'amount': 90000,
          'date': '2026-11-02',
          'note': 'Catatan lama belum lunas',
          'isPaid': false,
        },
      ];

      await pumpApp(tester, legacyRecords);

      final loaded = await DebtStorageService().loadRecords();
      final migratedPaid = loaded.firstWhere((r) => r.id == 'legacy_paid_1');
      expect(migratedPaid.isPaid, isTrue);
      expect(migratedPaid.totalPaid, 150000);
      expect(migratedPaid.remainingAmount, 0);
      expect(migratedPaid.effectivePayments, hasLength(1));
      expect(migratedPaid.effectivePayments.single.date, isNull);

      final migratedUnpaid = loaded.firstWhere(
        (r) => r.id == 'legacy_unpaid_2',
      );
      expect(migratedUnpaid.isPaid, isFalse);
      expect(migratedUnpaid.remainingAmount, 90000);
      expect(migratedUnpaid.effectivePayments, isEmpty);

      // Buka detail catatan lama yang sudah lunas: tanggal historis tidak dikarang.
      await tester.tap(find.byKey(const Key('record_card_legacy_paid_1')));
      await tester.pumpAndSettle();
      expect(find.text('Tanggal historis tidak tercatat'), findsOneWidget);
      expect(find.byKey(const Key('detail_edit_button')), findsNothing);
    },
  );

  testWidgets(
    'T36: Batal modal pembayaran tidak mengubah data dan simpan berulang dicegah',
    (WidgetTester tester) async {
      final completer = Completer<void>();
      final delayedService = _DelayedPaymentStorageService(completer);

      await pumpApp(tester, <Map<String, dynamic>>[
        sampleDebt.toJson(),
      ], storageService: delayedService);

      await tester.tap(find.byKey(const Key('record_card_rec_cicil_1')));
      await tester.pumpAndSettle();

      // Batal pada modal konfirmasi -> tidak menyimpan.
      await submitPartialPayment(tester, '50000', confirm: false);
      expect(delayedService.addPaymentCalls, 0);
      expect(find.text('0%'), findsOneWidget);

      // Konfirmasi simpan lalu coba klik berulang saat proses belum selesai.
      final recordBtn = find.byKey(const Key('detail_record_payment_button'));
      await tester.ensureVisible(recordBtn);
      await tester.tap(recordBtn);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('payment_amount_field')),
        '50000',
      );
      await tester.tap(find.byKey(const Key('payment_dialog_next_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_save_payment_button')));
      await tester.pump();

      // Tekan tombol Catat Pembayaran lagi saat _isBusy == true.
      await tester.tap(recordBtn, warnIfMissed: false);
      await tester.pump();

      completer.complete();
      await tester.pumpAndSettle();

      expect(delayedService.addPaymentCalls, 1);
      final stored = await DebtStorageService().loadRecords();
      expect(stored.single.effectivePayments, hasLength(1));
      expect(stored.single.totalPaid, 50000);
    },
  );
}
