import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

class _DelayedDebtStorageService extends DebtStorageService {
  _DelayedDebtStorageService(this.completer);

  final Completer<List<DebtRecord>> completer;

  @override
  Future<List<DebtRecord>> loadRecords() => completer.future;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'T05: Daftar tanpa data menampilkan pesan kosong dan kedua total Rp0',
    (WidgetTester tester) async {
      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada catatan'), findsOneWidget);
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
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('Tambah Catatan'), findsOneWidget);
    },
  );

  testWidgets(
    'T24: Pencarian nama/keterangan dan filter pill sesuai aturan tanpa mengubah ringkasan global',
    (WidgetTester tester) async {
      final records = <DebtRecord>[
        const DebtRecord(
          id: 'rec_1',
          friendName: 'Made',
          type: DebtRecord.typeSayaBerutang,
          amount: 100000,
          date: '2026-12-14',
          note: 'Makan siang warung',
        ),
        const DebtRecord(
          id: 'rec_2',
          friendName: 'Putu',
          type: DebtRecord.typeTemanBerutang,
          amount: 250000,
          date: '2026-12-13',
          note: 'Talangan buku kuliah',
        ),
        const DebtRecord(
          id: 'rec_3',
          friendName: 'Komang',
          type: DebtRecord.typeSayaBerutang,
          amount: 75000,
          date: '2026-12-12',
          note: 'Bensin motor',
          isPaid: true,
        ),
      ];
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(
          records.map((r) => r.toJson()).toList(),
        ),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      // Ringkasan global hanya menghitung yang belum lunas.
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

      // Semua menampilkan seluruh 3 catatan; catatan lunas berwarna abu-abu.
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Made'), findsOneWidget);
      expect(find.text('Putu'), findsOneWidget);
      expect(find.text('Komang'), findsOneWidget);

      final paidCard = tester.widget<Container>(
        find.byKey(const Key('record_card_rec_3')),
      );
      final paidDecoration = paidCard.decoration! as BoxDecoration;
      expect(paidDecoration.color, AppColors.light.paidSurface);

      // Filter Utang: hanya Saya Berutang belum lunas (Made).
      await tester.tap(find.byKey(const Key('filter_utang')));
      await tester.pumpAndSettle();
      expect(find.text('Made'), findsOneWidget);
      expect(find.text('Putu'), findsNothing);
      expect(find.text('Komang'), findsNothing);

      // Filter Piutang: hanya Teman Berutang belum lunas (Putu).
      await tester.tap(find.byKey(const Key('filter_piutang')));
      await tester.pumpAndSettle();
      expect(find.text('Putu'), findsOneWidget);
      expect(find.text('Made'), findsNothing);
      expect(find.text('Komang'), findsNothing);

      // Filter Lunas: seluruh catatan lunas (Komang).
      await tester.tap(find.byKey(const Key('filter_lunas')));
      await tester.pumpAndSettle();
      expect(find.text('Komang'), findsOneWidget);
      expect(find.text('Made'), findsNothing);
      expect(find.text('Putu'), findsNothing);

      // Kembali ke Semua lalu cari berdasarkan keterangan ("buku").
      await tester.tap(find.byKey(const Key('filter_semua')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search_field')), 'buku');
      await tester.pumpAndSettle();
      expect(find.text('Putu'), findsOneWidget);
      expect(find.text('Made'), findsNothing);

      // Ringkasan global tidak berubah akibat pencarian/filter.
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

      // Hasil pencarian kosong dibedakan jelas dari state tanpa data.
      await tester.enterText(
        find.byKey(const Key('search_field')),
        'tidak-ada-nama',
      );
      await tester.pumpAndSettle();
      expect(find.text('Tidak ada catatan yang cocok'), findsOneWidget);
      expect(find.text('Belum ada catatan'), findsNothing);
    },
  );

  testWidgets(
    'T25: Nominal 250000 dan nominal panjang tampil dua baris rata kanan tanpa overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final records = <DebtRecord>[
        const DebtRecord(
          id: 'rec_norm',
          friendName: 'Surya Pratama Wijaya',
          type: DebtRecord.typeTemanBerutang,
          amount: 250000,
          date: '2026-12-14',
          note: 'Biaya praktikum semester',
        ),
        const DebtRecord(
          id: 'rec_long',
          friendName: 'I Gede Agus Mahendra',
          type: DebtRecord.typeSayaBerutang,
          amount: 1250000000,
          date: '2026-12-13',
          note: 'Nominal sangat panjang untuk uji layout fleksibel',
        ),
      ];
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(
          records.map((r) => r.toJson()).toList(),
        ),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: CatatanUtangPiutangApp(themeController: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final normColumn = tester.widget<Column>(
        find.byKey(const Key('amount_column_rec_norm')),
      );
      expect(normColumn.crossAxisAlignment, CrossAxisAlignment.end);
      expect(
        find.descendant(
          of: find.byKey(const Key('amount_column_rec_norm')),
          matching: find.text('Rp'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('amount_column_rec_norm')),
          matching: find.text('250.000'),
        ),
        findsOneWidget,
      );
      expect(find.text('Rp250.000'), findsOneWidget); // hanya pada summary card

      final longColumn = tester.widget<Column>(
        find.byKey(const Key('amount_column_rec_long')),
      );
      expect(longColumn.crossAxisAlignment, CrossAxisAlignment.end);
      expect(
        find.descendant(
          of: find.byKey(const Key('amount_column_rec_long')),
          matching: find.text('1.250.000.000'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Loading state dan error state (JSON rusak) tampil jelas tanpa menimpa data',
    (WidgetTester tester) async {
      final completer = Completer<List<DebtRecord>>();
      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(
          themeController: controller,
          storageService: _DelayedDebtStorageService(completer),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('list_loading_state')), findsOneWidget);

      completer.complete(<DebtRecord>[]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('list_empty_state')), findsOneWidget);

      // Uji error state saat JSON rusak.
      const corruptRaw = '[rusak';
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: corruptRaw,
      });

      await tester.pumpWidget(
        CatatanUtangPiutangApp(
          key: const ValueKey<String>('corrupt_app'),
          themeController: controller,
          storageService: DebtStorageService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('list_error_state')), findsOneWidget);
      expect(find.text('Gagal memuat data'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(DebtStorageService.storageKey), corruptRaw);
    },
  );

  testWidgets(
    'Fitur hide/show menyembunyikan dan menampilkan kembali jumlah utang dan piutang',
    (WidgetTester tester) async {
      const records = <DebtRecord>[
        DebtRecord(
          id: 'rec_h1',
          friendName: 'Made',
          type: DebtRecord.typeSayaBerutang,
          amount: 100000,
          date: '2026-12-14',
          note: 'Makan',
        ),
        DebtRecord(
          id: 'rec_h2',
          friendName: 'Putu',
          type: DebtRecord.typeTemanBerutang,
          amount: 250000,
          date: '2026-12-13',
          note: 'Buku',
        ),
      ];
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(
          records.map((r) => r.toJson()).toList(),
        ),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      // Awalnya nominal tampil.
      expect(find.text('Rp100.000'), findsOneWidget);
      expect(find.text('Rp250.000'), findsOneWidget);

      // Sembunyikan nominal Utang saya.
      await tester.tap(find.byKey(const Key('toggle_hide_debt_amount')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp••••••'),
        ),
        findsOneWidget,
      );
      expect(find.text('Rp250.000'), findsOneWidget);

      // Sembunyikan nominal Piutang saya.
      await tester.tap(find.byKey(const Key('toggle_hide_receivable_amount')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp••••••'),
        ),
        findsOneWidget,
      );

      // Tampilkan kembali nominal Utang saya.
      await tester.tap(find.byKey(const Key('toggle_hide_debt_amount')));
      await tester.pumpAndSettle();
      expect(find.text('Rp100.000'), findsOneWidget);
    },
  );
}
