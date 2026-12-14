import 'dart:convert';
import 'dart:math';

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

    final sanitized = existing.copyWith(
      friendName: updatedRecord.friendName,
      type: updatedRecord.type,
      amount: updatedRecord.amount,
      date: updatedRecord.date,
      note: updatedRecord.note,
    );
    final updatedRecords = List<DebtRecord>.of(currentRecords)
      ..[index] = sanitized;
    await saveRecords(updatedRecords);
    return updatedRecords;
  }

  Future<DebtRecord> setPaidStatus(
    String recordId, {
    required bool isPaid,
  }) async {
    final currentRecords = await loadRecords();
    final index = currentRecords.indexWhere((item) => item.id == recordId);
    if (index == -1) {
      throw const DebtStorageException('Catatan tidak ditemukan.');
    }

    final updatedRecord = currentRecords[index].copyWith(isPaid: isPaid);
    final updatedRecords = List<DebtRecord>.of(currentRecords)
      ..[index] = updatedRecord;
    await saveRecords(updatedRecords);
    return updatedRecord;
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
}
