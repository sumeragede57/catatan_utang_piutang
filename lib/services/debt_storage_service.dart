import 'dart:convert';
import 'dart:math';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/debt_record.dart';

class DebtStorageException implements Exception {
  const DebtStorageException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'DebtStorageException: $message';
}

class DebtStorageService {
  DebtStorageService({
    Future<SharedPreferences> Function()? preferencesProvider,
    Random? random,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance,
       _random = random ?? Random();

  static const String storageKey = 'debt_records';
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');
  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final Future<SharedPreferences> Function() _preferencesProvider;
  final Random _random;

  Future<List<DebtRecord>> loadRecords() async {
    final SharedPreferences prefs;
    try {
      prefs = await _preferencesProvider();
    } catch (error) {
      throw DebtStorageException('Gagal membuka penyimpanan lokal.', error);
    }

    final rawJson = prefs.getString(storageKey);
    if (rawJson == null) {
      return <DebtRecord>[];
    }

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List<dynamic>) {
        throw const FormatException('Data penyimpanan bukan JSON array.');
      }

      final records = <DebtRecord>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Item catatan bukan objek JSON.');
        }
        records.add(DebtRecord.fromJson(item));
      }
      return records;
    } catch (error) {
      // Jangan menimpa data lama jika JSON rusak; laporkan error ke pemanggil.
      throw DebtStorageException(
        'Data catatan tidak dapat dibaca karena format JSON rusak.',
        error,
      );
    }
  }

  Future<void> saveRecords(List<DebtRecord> records) async {
    try {
      final prefs = await _preferencesProvider();
      final encoded = jsonEncode(
        records.map((record) => record.toJson()).toList(growable: false),
      );
      final saved = await prefs.setString(storageKey, encoded);
      if (!saved) {
        throw const DebtStorageException(
          'Gagal menyimpan catatan ke penyimpanan lokal.',
        );
      }
    } on DebtStorageException {
      rethrow;
    } catch (error) {
      throw DebtStorageException(
        'Gagal menyimpan catatan ke penyimpanan lokal.',
        error,
      );
    }
  }

  Future<List<DebtRecord>> updateRecord(DebtRecord updatedRecord) async {
    final currentRecords = await loadRecords();
    final index = currentRecords.indexWhere(
      (item) => item.id == updatedRecord.id,
    );
    if (index == -1) {
      throw const DebtStorageException(
        'Catatan yang akan diubah tidak ditemukan.',
      );
    }

    final existing = currentRecords[index];
    if (existing.isPaid) {
      throw const DebtStorageException(
        'Catatan yang sudah lunas bersifat hanya-baca dan tidak dapat diedit. '
        'Batalkan pelunasan terlebih dahulu.',
      );
    }

    if (existing.hasPayments &&
        (updatedRecord.amount != existing.amount ||
            updatedRecord.type != existing.type)) {
      throw const DebtStorageException(
        'Nominal awal dan jenis transaksi tidak dapat diubah selama masih ada '
        'riwayat pembayaran. Batalkan pembayaran terlebih dahulu.',
      );
    }

    final sanitized = existing.copyWith(
      friendName: updatedRecord.friendName,
      type: existing.hasPayments ? existing.type : updatedRecord.type,
      amount: existing.hasPayments ? existing.amount : updatedRecord.amount,
      date: updatedRecord.date,
      note: updatedRecord.note,
      payments: existing.effectivePayments,
    );
    final updatedRecords = List<DebtRecord>.of(currentRecords)
      ..[index] = sanitized;
    await saveRecords(updatedRecords);
    return updatedRecords;
  }

  Future<DebtRecord> addPayment(
    String recordId, {
    required int amount,
    required String date,
  }) async {
    if (amount <= 0) {
      throw const DebtStorageException(
        'Nominal pembayaran harus lebih dari 0.',
      );
    }
    if (!_datePattern.hasMatch(date)) {
      throw const DebtStorageException(
        'Tanggal pembayaran harus berformat yyyy-MM-dd.',
      );
    }

    final currentRecords = await loadRecords();
    final index = currentRecords.indexWhere((item) => item.id == recordId);
    if (index == -1) {
      throw const DebtStorageException('Catatan tidak ditemukan.');
    }

    final existing = currentRecords[index];
    if (existing.isPaid || existing.remainingAmount <= 0) {
      throw const DebtStorageException('Catatan ini sudah lunas.');
    }
    if (amount > existing.remainingAmount) {
      throw const DebtStorageException(
        'Nominal pembayaran tidak boleh melebihi sisa tagihan.',
      );
    }

    final existingPayments = existing.effectivePayments;
    final newPayment = PaymentRecord(
      id: generateUniquePaymentId(existingPayments),
      amount: amount,
      date: date,
    );
    final updatedRecord = existing.copyWith(
      payments: <PaymentRecord>[...existingPayments, newPayment],
    );
    final updatedRecords = List<DebtRecord>.of(currentRecords)
      ..[index] = updatedRecord;
    await saveRecords(updatedRecords);
    return updatedRecord;
  }

  Future<DebtRecord> payRemaining(String recordId, {String? date}) async {
    final currentRecords = await loadRecords();
    final index = currentRecords.indexWhere((item) => item.id == recordId);
    if (index == -1) {
      throw const DebtStorageException('Catatan tidak ditemukan.');
    }

    final existing = currentRecords[index];
    if (existing.isPaid || existing.remainingAmount <= 0) {
      throw const DebtStorageException('Catatan ini sudah lunas.');
    }

    final paymentDate = date ?? _isoDateFormat.format(DateTime.now());
    return addPayment(
      recordId,
      amount: existing.remainingAmount,
      date: paymentDate,
    );
  }

  Future<DebtRecord> cancelLastPayment(String recordId) async {
    final currentRecords = await loadRecords();
    final index = currentRecords.indexWhere((item) => item.id == recordId);
    if (index == -1) {
      throw const DebtStorageException('Catatan tidak ditemukan.');
    }

    final existing = currentRecords[index];
    final existingPayments = existing.effectivePayments;
    if (existingPayments.isEmpty) {
      throw const DebtStorageException(
        'Belum ada riwayat pembayaran yang dapat dibatalkan.',
      );
    }

    final remainingPayments = existingPayments.sublist(
      0,
      existingPayments.length - 1,
    );
    final updatedRecord = existing.copyWith(payments: remainingPayments);
    final updatedRecords = List<DebtRecord>.of(currentRecords)
      ..[index] = updatedRecord;
    await saveRecords(updatedRecords);
    return updatedRecord;
  }

  Future<DebtRecord> setPaidStatus(
    String recordId, {
    required bool isPaid,
    String? date,
  }) async {
    if (isPaid) {
      return payRemaining(recordId, date: date);
    }
    return cancelLastPayment(recordId);
  }

  String generateUniqueId(Iterable<DebtRecord> existingRecords) {
    final existingIds = existingRecords.map((record) => record.id).toSet();
    while (true) {
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final suffix = _random.nextInt(1 << 20).toRadixString(36);
      final candidate = 'rec_${timestamp}_$suffix';
      if (!existingIds.contains(candidate)) {
        return candidate;
      }
    }
  }

  String generateUniquePaymentId(Iterable<PaymentRecord> existingPayments) {
    final existingIds = existingPayments.map((payment) => payment.id).toSet();
    while (true) {
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final suffix = _random.nextInt(1 << 20).toRadixString(36);
      final candidate = 'pay_${timestamp}_$suffix';
      if (!existingIds.contains(candidate)) {
        return candidate;
      }
    }
  }
}
