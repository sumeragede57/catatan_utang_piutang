import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/debt_record.dart';
import '../services/debt_storage_service.dart';
import '../theme/app_theme.dart';
import 'debt_form_page.dart';

class DebtDetailPage extends StatefulWidget {
  const DebtDetailPage({
    super.key,
    required this.record,
    required this.themeController,
    this.storageService,
  });

  final DebtRecord record;
  final AppThemeController themeController;
  final DebtStorageService? storageService;

  @override
  State<DebtDetailPage> createState() => _DebtDetailPageState();
}

class _DebtDetailPageState extends State<DebtDetailPage> {
  static final NumberFormat _rupiahNumberFormat = NumberFormat(
    '#,##0',
    'id_ID',
  );
  static const List<String> _indonesianMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  late final DebtStorageService _storageService;
  late DebtRecord _record;
  bool _hasChanges = false;
  bool _isBusy = false;
  bool _isConfirmDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? DebtStorageService();
    _record = widget.record;
  }

  String _formatDate(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) {
      return isoDate;
    }
    final month = _indonesianMonths[parsed.month - 1];
    return '${parsed.day} $month ${parsed.year}';
  }

  Future<void> _reloadRecord() async {
    try {
      final records = await _storageService.loadRecords();
      if (!mounted) {
        return;
      }
      final matchIndex = records.indexWhere((item) => item.id == _record.id);
      if (matchIndex != -1) {
        setState(() {
          _record = records[matchIndex];
        });
      }
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openEditForm() async {
    if (_isBusy || _record.isPaid) {
      return;
    }
    setState(() {
      _isBusy = true;
    });

    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => DebtFormPage(
            themeController: widget.themeController,
            storageService: _storageService,
            initialRecord: _record,
          ),
        ),
      );
      if (changed == true && mounted) {
        _hasChanges = true;
        await _reloadRecord();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _markAsPaid() async {
    if (_isBusy || _isConfirmDialogOpen || _record.isPaid) {
      return;
    }

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Tandai Lunas?'),
          content: Text(
            'Tandai catatan ${_record.friendName} sebesar '
            'Rp${_rupiahNumberFormat.format(_record.amount)} sebagai lunas?',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_paid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_mark_paid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Tandai Lunas'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final updatedRecord = await _storageService.setPaidStatus(
        _record.id,
        isPaid: true,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _record = updatedRecord;
        _hasChanges = true;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Catatan berhasil ditandai lunas.')),
        );
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat memperbarui status lunas.'),
          ),
        );
    }
  }

  Future<void> _cancelPaidStatus() async {
    if (_isBusy || _isConfirmDialogOpen || !_record.isPaid) {
      return;
    }

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Batalkan Pelunasan?'),
          content: Text(
            'Catatan ${_record.friendName} sebesar '
            'Rp${_rupiahNumberFormat.format(_record.amount)} akan dikembalikan '
            'ke status belum lunas, dapat diedit kembali, dan masuk ke ringkasan.',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_unpaid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_unpaid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Batalkan Pelunasan'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final updatedRecord = await _storageService.setPaidStatus(
        _record.id,
        isPaid: false,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _record = updatedRecord;
        _hasChanges = true;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Pelunasan catatan berhasil dibatalkan.'),
          ),
        );
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat membatalkan pelunasan.'),
          ),
        );
    }
  }

  Future<void> _deleteRecord() async {
    if (_isBusy || _isConfirmDialogOpen) {
      return;
    }

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = AppTheme.colorsOf(dialogContext);
        return AlertDialog(
          title: const Text('Hapus Catatan?'),
          content: Text(
            'Catatan ${_record.friendName} sebesar '
            'Rp${_rupiahNumberFormat.format(_record.amount)} akan dihapus permanen.',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_delete_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.debtBackground,
                foregroundColor: colors.debtForeground,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final records = await _storageService.loadRecords();
      final updatedRecords = records
          .where((item) => item.id != _record.id)
          .toList(growable: false);
      await _storageService.saveRecords(updatedRecords);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Catatan berhasil dihapus.')),
        );
      Navigator.of(context).pop(true);
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat menghapus catatan.'),
          ),
        );
    }
  }

  void _popWithResult() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop(_hasChanges);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final isPaid = _record.isPaid;

    final String statusLabel;
    final Color statusForeground;
    final Color statusBackground;
    if (isPaid) {
      statusLabel = 'Lunas';
      statusForeground = colors.textSecondary;
      statusBackground = colors.pill;
    } else if (_record.isDebt) {
      statusLabel = 'Utang';
      statusForeground = colors.debtForeground;
      statusBackground = colors.debtBackground;
    } else {
      statusLabel = 'Piutang';
      statusForeground = colors.receivableForeground;
      statusBackground = colors.receivableBackground;
    }

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _popWithResult();
        }
      },
      child: Scaffold(
        appBar: FloatingAppHeader(
          title: 'Detail Catatan',
          showBackButton: true,
          onBack: _popWithResult,
          isDarkMode: widget.themeController.isDarkMode,
          onToggleTheme: widget.themeController.toggleThemeMode,
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isPaid ? colors.paidSurface : colors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: statusBackground,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              statusLabel,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: statusForeground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            _formatDate(_record.date),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Rp',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _rupiahNumberFormat.format(_record.amount),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: isPaid
                                ? colors.textSecondary
                                : colors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.divider,
                        ),
                      ),
                      _DetailInfoRow(
                        label: 'Nama Teman',
                        value: _record.friendName,
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(label: 'Jenis', value: _record.type),
                      const SizedBox(height: 12),
                      _DetailInfoRow(
                        label: 'Tanggal',
                        value: '${_formatDate(_record.date)} (${_record.date})',
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(
                        label: 'Status',
                        value: isPaid ? 'Lunas' : 'Belum Lunas',
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(label: 'Keterangan', value: _record.note),
                    ],
                  ),
                ),
                if (isPaid) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('detail_paid_readonly_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.pill,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Catatan lunas bersifat hanya-baca. Batalkan pelunasan untuk mengedit.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  key: const Key('detail_action_row'),
                  children: [
                    if (!isPaid) ...[
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            key: const Key('detail_mark_paid_button'),
                            onPressed: _isBusy ? null : _markAsPaid,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Lunas',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('detail_edit_button'),
                            onPressed: _isBusy ? null : _openEditForm,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Edit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('detail_cancel_paid_button'),
                            onPressed: _isBusy ? null : _cancelPaidStatus,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.undo_rounded, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Batalkan Pelunasan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          key: const Key('detail_delete_button'),
                          onPressed: _isBusy ? null : _deleteRecord,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: colors.debtForeground,
                            backgroundColor: colors.debtBackground,
                            side: BorderSide(
                              color: colors.debtForeground.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'Hapus',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
