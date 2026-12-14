import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/debt_record.dart';
import '../services/debt_storage_service.dart';
import '../theme/app_theme.dart';
import 'debt_detail_page.dart';
import 'debt_form_page.dart';

enum DebtFilter { semua, utang, piutang, lunas }

class DebtListPage extends StatefulWidget {
  const DebtListPage({
    super.key,
    required this.themeController,
    this.storageService,
    this.onOpenAddForm,
    this.onOpenDetail,
  });

  final AppThemeController themeController;
  final DebtStorageService? storageService;
  final Future<bool?> Function(BuildContext context, List<DebtRecord> records)?
  onOpenAddForm;
  final Future<bool?> Function(
    BuildContext context,
    DebtRecord record,
    List<DebtRecord> records,
  )?
  onOpenDetail;

  @override
  State<DebtListPage> createState() => _DebtListPageState();
}

class _DebtListPageState extends State<DebtListPage> {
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
  final TextEditingController _searchController = TextEditingController();

  List<DebtRecord> _records = <DebtRecord>[];
  DebtFilter _selectedFilter = DebtFilter.semua;
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isDeleting = false;
  bool _isDebtAmountHidden = false;
  bool _isReceivableAmountHidden = false;
  String? _errorMessage;
  List<DebtRecord>? _pendingDeletedSnapshot;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? DebtStorageService();
    _loadRecords();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecords() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final loaded = await _storageService.loadRecords();
      if (!mounted) {
        return;
      }
      setState(() {
        _records = loaded;
        _isLoading = false;
      });
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat memuat data catatan.';
        _isLoading = false;
      });
    }
  }

  int get _totalUnpaidDebt => _records
      .where((record) => record.isDebt && !record.isPaid)
      .fold<int>(0, (sum, record) => sum + record.remainingAmount);

  int get _totalUnpaidReceivable => _records
      .where((record) => record.isReceivable && !record.isPaid)
      .fold<int>(0, (sum, record) => sum + record.remainingAmount);

  List<DebtRecord> get _filteredRecords {
    final query = _searchQuery.trim().toLowerCase();
    return _records
        .where((record) {
          final matchesFilter = switch (_selectedFilter) {
            DebtFilter.semua => true,
            DebtFilter.utang => record.isDebt && !record.isPaid,
            DebtFilter.piutang => record.isReceivable && !record.isPaid,
            DebtFilter.lunas => record.isPaid,
          };
          if (!matchesFilter) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          return record.friendName.toLowerCase().contains(query) ||
              record.note.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  String _formatAmountNumber(int amount) => _rupiahNumberFormat.format(amount);

  String _formatDate(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) {
      return isoDate;
    }
    final month = _indonesianMonths[parsed.month - 1];
    return '${parsed.day} $month ${parsed.year}';
  }

  void _resetSearchAndFilter() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = DebtFilter.semua;
    });
  }

  Future<void> _handleOpenAddForm() async {
    final bool? changed;
    if (widget.onOpenAddForm != null) {
      changed = await widget.onOpenAddForm!(
        context,
        List<DebtRecord>.unmodifiable(_records),
      );
    } else {
      changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => DebtFormPage(
            themeController: widget.themeController,
            storageService: _storageService,
          ),
        ),
      );
    }

    if (changed == true && mounted) {
      await _loadRecords();
    }
  }

  Future<void> _handleOpenDetail(DebtRecord record) async {
    final bool? changed;
    if (widget.onOpenDetail != null) {
      changed = await widget.onOpenDetail!(
        context,
        record,
        List<DebtRecord>.unmodifiable(_records),
      );
    } else {
      changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => DebtDetailPage(
            record: record,
            themeController: widget.themeController,
            storageService: _storageService,
          ),
        ),
      );
    }

    if (changed == true && mounted) {
      await _loadRecords();
    }
  }

  Future<bool> _confirmAndDeleteRecord(DebtRecord record) async {
    if (_isDeleting) {
      return false;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = AppTheme.colorsOf(dialogContext);
        return AlertDialog(
          title: const Text('Hapus Catatan?'),
          content: Text(
            'Catatan ${record.friendName} sebesar '
            'Rp${_formatAmountNumber(record.amount)} akan dihapus permanen.',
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

    if (confirmed != true || !mounted) {
      return false;
    }

    _isDeleting = true;
    try {
      final latestRecords = await _storageService.loadRecords();
      final updatedRecords = latestRecords
          .where((item) => item.id != record.id)
          .toList(growable: false);
      await _storageService.saveRecords(updatedRecords);
      _pendingDeletedSnapshot = updatedRecords;
      return true;
    } on DebtStorageException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Terjadi kesalahan saat menghapus catatan.'),
            ),
          );
      }
      return false;
    } finally {
      _isDeleting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);
    final filtered = _filteredRecords;

    return Scaffold(
      appBar: FloatingAppHeader(
        title: 'Catatan Utang Piutang',
        isDarkMode: widget.themeController.isDarkMode,
        onToggleTheme: widget.themeController.toggleThemeMode,
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_record_fab'),
        onPressed: _handleOpenAddForm,
        tooltip: 'Tambah Catatan',
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _SummaryRow(
                debtTotalText: 'Rp${_formatAmountNumber(_totalUnpaidDebt)}',
                receivableTotalText:
                    'Rp${_formatAmountNumber(_totalUnpaidReceivable)}',
                isDebtHidden: _isDebtAmountHidden,
                isReceivableHidden: _isReceivableAmountHidden,
                onToggleDebtHidden: () {
                  setState(() {
                    _isDebtAmountHidden = !_isDebtAmountHidden;
                  });
                },
                onToggleReceivableHidden: () {
                  setState(() {
                    _isReceivableAmountHidden = !_isReceivableAmountHidden;
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SearchPill(
                controller: _searchController,
                query: _searchQuery,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                onClear: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            _FilterPills(
              selectedFilter: _selectedFilter,
              onSelected: (filter) {
                setState(() {
                  _selectedFilter = filter;
                });
              },
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildContentArea(context, colors, filtered)),
          ],
        ),
      ),
    );
  }

  Widget _buildContentArea(
    BuildContext context,
    AppColors colors,
    List<DebtRecord> filtered,
  ) {
    if (_isLoading) {
      return Center(
        key: const Key('list_loading_state'),
        child: CircularProgressIndicator(
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }

    if (_errorMessage != null) {
      return _StateMessageCard(
        key: const Key('list_error_state'),
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat data',
        subtitle: _errorMessage!,
        actionLabel: 'Coba Lagi',
        onAction: _loadRecords,
        isError: true,
      );
    }

    if (_records.isEmpty) {
      return const _StateMessageCard(
        key: Key('list_empty_state'),
        icon: Icons.receipt_long_outlined,
        title: 'Belum ada catatan',
        subtitle: 'Tekan tombol + untuk menambah catatan utang atau piutang.',
      );
    }

    if (filtered.isEmpty) {
      return _StateMessageCard(
        key: const Key('list_empty_search_state'),
        icon: Icons.search_off_rounded,
        title: 'Tidak ada catatan yang cocok',
        subtitle: 'Coba ubah kata kunci pencarian atau filter yang dipilih.',
        actionLabel: 'Reset Filter',
        onAction: _resetSearchAndFilter,
      );
    }

    return ListView.builder(
      key: const Key('debt_records_list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 104),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final record = filtered[index];
        return Padding(
          padding: EdgeInsets.only(
            bottom: index == filtered.length - 1 ? 0 : 12,
          ),
          child: Dismissible(
            key: ValueKey<String>('dismiss_${record.id}'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: colors.debtBackground,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    color: colors.debtForeground,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Hapus',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colors.debtForeground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            confirmDismiss: (_) => _confirmAndDeleteRecord(record),
            onDismissed: (_) {
              final nextRecords =
                  _pendingDeletedSnapshot ??
                  _records
                      .where((item) => item.id != record.id)
                      .toList(growable: false);
              _pendingDeletedSnapshot = null;
              setState(() {
                _records = nextRecords;
              });
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Catatan berhasil dihapus.')),
                );
            },
            child: _DebtRecordCard(
              record: record,
              formattedAmountNumber: _formatAmountNumber(
                record.isPaid ? record.amount : record.remainingAmount,
              ),
              formattedDate: _formatDate(record.date),
              onTap: () => _handleOpenDetail(record),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.debtTotalText,
    required this.receivableTotalText,
    required this.isDebtHidden,
    required this.isReceivableHidden,
    required this.onToggleDebtHidden,
    required this.onToggleReceivableHidden,
  });

  final String debtTotalText;
  final String receivableTotalText;
  final bool isDebtHidden;
  final bool isReceivableHidden;
  final VoidCallback onToggleDebtHidden;
  final VoidCallback onToggleReceivableHidden;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            cardKey: const Key('summary_debt_card'),
            toggleKey: const Key('toggle_hide_debt_amount'),
            label: 'Utang saya',
            amountText: debtTotalText,
            isHidden: isDebtHidden,
            onToggleHidden: onToggleDebtHidden,
            accentColor: colors.debtForeground,
            badgeBackground: colors.debtBackground,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryCard(
            cardKey: const Key('summary_receivable_card'),
            toggleKey: const Key('toggle_hide_receivable_amount'),
            label: 'Piutang saya',
            amountText: receivableTotalText,
            isHidden: isReceivableHidden,
            onToggleHidden: onToggleReceivableHidden,
            accentColor: colors.receivableForeground,
            badgeBackground: colors.receivableBackground,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.cardKey,
    required this.toggleKey,
    required this.label,
    required this.amountText,
    required this.isHidden,
    required this.onToggleHidden,
    required this.accentColor,
    required this.badgeBackground,
  });

  final Key cardKey;
  final Key toggleKey;
  final String label;
  final String amountText;
  final bool isHidden;
  final VoidCallback onToggleHidden;
  final Color accentColor;
  final Color badgeBackground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      key: cardKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Tooltip(
                message: isHidden ? 'Tampilkan nominal' : 'Sembunyikan nominal',
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: toggleKey,
                    onTap: onToggleHidden,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        isHidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              isHidden ? 'Rp••••••' : amountText,
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return TextField(
      key: const Key('search_field'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama atau keterangan...',
        prefixIcon: Icon(Icons.search_rounded, color: colors.textSecondary),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                key: const Key('search_clear_button'),
                onPressed: onClear,
                tooltip: 'Hapus pencarian',
                icon: Icon(Icons.close_rounded, color: colors.textSecondary),
              ),
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: colors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: colors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _FilterPills extends StatelessWidget {
  const _FilterPills({required this.selectedFilter, required this.onSelected});

  final DebtFilter selectedFilter;
  final ValueChanged<DebtFilter> onSelected;

  String _labelFor(DebtFilter filter) {
    return switch (filter) {
      DebtFilter.semua => 'Semua',
      DebtFilter.utang => 'Utang',
      DebtFilter.piutang => 'Piutang',
      DebtFilter.lunas => 'Lunas',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final filter in DebtFilter.values) ...[
            Expanded(
              child: _FilterPillItem(
                pillKey: Key('filter_${filter.name}'),
                label: _labelFor(filter),
                selected: selectedFilter == filter,
                selectedBackground: theme.colorScheme.primary,
                selectedForeground: theme.colorScheme.onPrimary,
                unselectedBackground: colors.pill,
                unselectedForeground: colors.textPrimary,
                onTap: () => onSelected(filter),
              ),
            ),
            if (filter != DebtFilter.values.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FilterPillItem extends StatelessWidget {
  const _FilterPillItem({
    required this.pillKey,
    required this.label,
    required this.selected,
    required this.selectedBackground,
    required this.selectedForeground,
    required this.unselectedBackground,
    required this.unselectedForeground,
    required this.onTap,
  });

  final Key pillKey;
  final String label;
  final bool selected;
  final Color selectedBackground;
  final Color selectedForeground;
  final Color unselectedBackground;
  final Color unselectedForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? selectedBackground : unselectedBackground,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: pillKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? selectedForeground : unselectedForeground,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DebtRecordCard extends StatelessWidget {
  const _DebtRecordCard({
    required this.record,
    required this.formattedAmountNumber,
    required this.formattedDate,
    required this.onTap,
  });

  final DebtRecord record;
  final String formattedAmountNumber;
  final String formattedDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPaid = record.isPaid;

    final cardBackground = isPaid ? colors.paidSurface : colors.surface;
    final primaryTextColor = isPaid ? colors.textSecondary : colors.textPrimary;
    final secondaryTextColor = colors.textSecondary;

    final String statusLabel;
    final Color statusForeground;
    final Color statusBackground;
    if (isPaid) {
      statusLabel = 'Lunas';
      statusForeground = colors.textSecondary;
      statusBackground = colors.pill;
    } else if (record.isDebt) {
      statusLabel = 'Utang';
      statusForeground = colors.debtForeground;
      statusBackground = colors.debtBackground;
    } else {
      statusLabel = 'Piutang';
      statusForeground = colors.receivableForeground;
      statusBackground = colors.receivableBackground;
    }

    return Container(
      key: Key('record_card_${record.id}'),
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.divider),
        boxShadow: isPaid
            ? const <BoxShadow>[]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colors.pill,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.receipt_long_outlined,
                            size: 20,
                            color: primaryTextColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.friendName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: primaryTextColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                record.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: secondaryTextColor,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.42,
                          ),
                          child: Column(
                            key: Key('amount_column_${record.id}'),
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Rp',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: secondaryTextColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  formattedAmountNumber,
                                  maxLines: 1,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: primaryTextColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.divider,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusBackground,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              statusLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: statusForeground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (record.isPartiallyPaid)
                            Container(
                              key: Key('partial_badge_${record.id}'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.pill,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Dibayar Sebagian',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formattedDate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: secondaryTextColor,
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

class _StateMessageCard extends StatelessWidget {
  const _StateMessageCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isError ? colors.debtBackground : colors.pill,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isError ? colors.debtForeground : colors.textSecondary,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
