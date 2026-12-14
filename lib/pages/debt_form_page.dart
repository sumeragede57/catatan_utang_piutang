import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/debt_record.dart';
import '../services/debt_storage_service.dart';
import '../theme/app_theme.dart';

class DebtFormPage extends StatefulWidget {
  const DebtFormPage({
    super.key,
    required this.themeController,
    this.storageService,
    this.initialRecord,
  });

  final AppThemeController themeController;
  final DebtStorageService? storageService;
  final DebtRecord? initialRecord;

  bool get isEditMode => initialRecord != null;

  @override
  State<DebtFormPage> createState() => _DebtFormPageState();
}

class _DebtFormPageState extends State<DebtFormPage> {
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');
  static final NumberFormat _rupiahNumberFormat = NumberFormat(
    '#,##0',
    'id_ID',
  );

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final DebtStorageService _storageService;
  late final TextEditingController _friendNameController;
  late final TextEditingController _amountController;
  late final TextEditingController _dateController;
  late final TextEditingController _noteController;

  late String _selectedType;
  late DateTime _selectedDate;
  bool _isConfirmDialogOpen = false;
  bool _isSaving = false;

  bool get _isReadOnlyPaid => widget.initialRecord?.isPaid == true;
  bool get _hasLockedFinancialFields =>
      widget.initialRecord?.hasPayments == true && !_isReadOnlyPaid;
  bool get _isFormDisabled => _isSaving || _isReadOnlyPaid;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? DebtStorageService();

    final record = widget.initialRecord;
    _selectedType = record?.type ?? DebtRecord.typeSayaBerutang;
    _selectedDate =
        (record != null ? DateTime.tryParse(record.date) : null) ??
        DateTime.now();

    _friendNameController = TextEditingController(
      text: record?.friendName ?? '',
    );
    _amountController = TextEditingController(
      text: record != null ? record.amount.toString() : '',
    );
    _dateController = TextEditingController(
      text: _isoDateFormat.format(_selectedDate),
    );
    _noteController = TextEditingController(text: record?.note ?? '');
  }

  @override
  void dispose() {
    _friendNameController.dispose();
    _amountController.dispose();
    _dateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (_isFormDisabled) {
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDate = picked;
      _dateController.text = _isoDateFormat.format(picked);
    });
  }

  String? _validateFriendName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama teman wajib diisi.';
    }
    return null;
  }

  String? _validateAmount(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Jumlah wajib diisi.';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Jumlah harus berupa angka bulat yang valid.';
    }
    if (parsed <= 0) {
      return 'Jumlah harus lebih dari 0.';
    }
    return null;
  }

  String? _validateDate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Tanggal wajib dipilih.';
    }
    return null;
  }

  String? _validateNote(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Keterangan wajib diisi.';
    }
    return null;
  }

  Future<void> _onSubmitPressed() async {
    if (_isSaving || _isConfirmDialogOpen) {
      return;
    }
    if (_isReadOnlyPaid) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Catatan yang sudah lunas tidak dapat diedit. '
              'Batalkan pelunasan terlebih dahulu.',
            ),
          ),
        );
      return;
    }
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final friendName = _friendNameController.text.trim();
    final amount = int.parse(_amountController.text.trim());
    final date = _dateController.text.trim();
    final note = _noteController.text.trim();

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            widget.isEditMode ? 'Simpan Perubahan?' : 'Simpan Catatan?',
          ),
          content: Text(
            'Pastikan data sudah benar:\n'
            'Nama: $friendName\n'
            'Jenis: $_selectedType\n'
            'Jumlah: Rp${_rupiahNumberFormat.format(amount)}\n'
            'Tanggal: $date',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_save_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    await _saveRecord(
      friendName: friendName,
      type: _selectedType,
      amount: amount,
      date: date,
      note: note,
    );
  }

  Future<void> _saveRecord({
    required String friendName,
    required String type,
    required int amount,
    required String date,
    required String note,
  }) async {
    if (_isSaving) {
      return;
    }
    setState(() {
      _isSaving = true;
    });

    try {
      final existing = widget.initialRecord;
      if (existing != null) {
        if (existing.isPaid) {
          throw const DebtStorageException(
            'Catatan yang sudah lunas bersifat hanya-baca dan tidak dapat diedit. '
            'Batalkan pelunasan terlebih dahulu.',
          );
        }
        final edited = existing.copyWith(
          friendName: friendName,
          type: type,
          amount: amount,
          date: date,
          note: note,
        );
        await _storageService.updateRecord(edited);
      } else {
        final currentRecords = await _storageService.loadRecords();
        final newId = _storageService.generateUniqueId(currentRecords);
        final newRecord = DebtRecord(
          id: newId,
          friendName: friendName,
          type: type,
          amount: amount,
          date: date,
          note: note,
        );
        final updatedRecords = <DebtRecord>[newRecord, ...currentRecords];
        await _storageService.saveRecords(updatedRecords);
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              existing != null
                  ? 'Perubahan catatan berhasil disimpan.'
                  : 'Catatan berhasil ditambahkan.',
            ),
          ),
        );
      Navigator.of(context).pop(true);
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat menyimpan catatan.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Scaffold(
      appBar: FloatingAppHeader(
        title: widget.isEditMode ? 'Ubah Catatan' : 'Tambah Catatan',
        showBackButton: true,
        isDarkMode: widget.themeController.isDarkMode,
        onToggleTheme: widget.themeController.toggleThemeMode,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.divider),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isReadOnlyPaid) ...[
                    Container(
                      key: const Key('form_paid_readonly_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.pill,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Catatan lunas bersifat hanya-baca. Batalkan pelunasan terlebih dahulu untuk mengedit.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ] else if (_hasLockedFinancialFields) ...[
                    Container(
                      key: const Key('form_partial_lock_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.pill,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Nominal awal dan jenis transaksi terkunci selama ada riwayat pembayaran. Batalkan pembayaran terlebih dahulu untuk mengubahnya.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    'Nama Teman',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('form_friend_name'),
                    controller: _friendNameController,
                    enabled: !_isFormDisabled,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      hintText: 'Masukkan nama teman',
                    ),
                    validator: _validateFriendName,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Jenis Catatan',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: colors.background,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: colors.divider),
                    ),
                    child: RadioGroup<String>(
                      groupValue: _selectedType,
                      onChanged: (value) {
                        if (_isFormDisabled ||
                            _hasLockedFinancialFields ||
                            value == null) {
                          return;
                        }
                        setState(() {
                          _selectedType = value;
                        });
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            key: const Key('radio_saya_berutang'),
                            value: DebtRecord.typeSayaBerutang,
                            enabled:
                                !_isFormDisabled && !_hasLockedFinancialFields,
                            title: const Text(DebtRecord.typeSayaBerutang),
                            activeColor: theme.colorScheme.primary,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: colors.divider,
                          ),
                          RadioListTile<String>(
                            key: const Key('radio_teman_berutang'),
                            value: DebtRecord.typeTemanBerutang,
                            enabled:
                                !_isFormDisabled && !_hasLockedFinancialFields,
                            title: const Text(DebtRecord.typeTemanBerutang),
                            activeColor: theme.colorScheme.primary,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Jumlah (Rp)',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('form_amount'),
                    controller: _amountController,
                    enabled: !_isFormDisabled && !_hasLockedFinancialFields,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: 50000',
                      prefixText: 'Rp ',
                    ),
                    validator: _validateAmount,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tanggal',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('form_date'),
                    controller: _dateController,
                    enabled: !_isFormDisabled,
                    readOnly: true,
                    onTap: _pickDate,
                    decoration: InputDecoration(
                      hintText: 'yyyy-MM-dd',
                      suffixIcon: IconButton(
                        key: const Key('form_date_picker_button'),
                        onPressed: _isFormDisabled ? null : _pickDate,
                        tooltip: 'Pilih Tanggal',
                        icon: Icon(
                          Icons.calendar_today_outlined,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    validator: _validateDate,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Keterangan',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('form_note'),
                    controller: _noteController,
                    enabled: !_isFormDisabled,
                    minLines: 3,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      hintText: 'Tulis keterangan catatan...',
                      alignLabelWithHint: true,
                    ),
                    validator: _validateNote,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      key: const Key('form_submit_button'),
                      onPressed: _isFormDisabled ? null : _onSubmitPressed,
                      child: _isSaving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onPrimary,
                              ),
                            )
                          : Text(
                              widget.isEditMode
                                  ? 'Simpan Perubahan'
                                  : 'Simpan Catatan',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
