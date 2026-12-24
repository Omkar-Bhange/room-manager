import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_repository.dart';

class AddExpenseSheet extends StatefulWidget {
  const AddExpenseSheet({
    super.key,
    required this.room,
    this.initialCategory = 'COOKING',
  });

  final RoomDetail room;
  final String initialCategory;

  static Future<bool> show(
    BuildContext context, {
    required RoomDetail room,
    String initialCategory = 'COOKING',
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddExpenseSheet(room: room, initialCategory: initialCategory),
    );
    return result ?? false;
  }

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  static const _categories = ['RENT', 'ELECTRICITY', 'COOKING', 'PARCEL', 'OTHER'];

  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _category;
  late String _periodType;
  late DateTime _expenseDate;
  late Set<String> _selectedIds;
  String? _paidByMemberId;
  XFile? _proofFile;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _expenseDate = DateTime.now();
    _category = widget.initialCategory;
    _applyCategoryDefaults(_category);
  }

  void _applyCategoryDefaults(String category) {
    _category = category;
    final members = widget.room.members;
    switch (category) {
      case 'RENT':
        _periodType = 'MONTHLY';
        _titleCtrl.text = 'Monthly Rent - ${DateFormat('yyyy-MM').format(_expenseDate)}';
        _amountCtrl.text = (widget.room.monthlyRentPaise / 100.0).toStringAsFixed(0);
        _selectedIds = members.map((m) => m.id).toSet();
      case 'ELECTRICITY':
        _periodType = 'MONTHLY';
        _titleCtrl.text = 'Electricity Bill - ${DateFormat('MMM yyyy').format(_expenseDate)}';
        _selectedIds = members.map((m) => m.id).toSet();
      case 'COOKING':
        _periodType = 'WEEKLY';
        _titleCtrl.text = 'Weekly Cooking';
        final cooking = members.where((m) => m.inCookingGroup).map((m) => m.id).toSet();
        _selectedIds = cooking.isNotEmpty ? cooking : members.map((m) => m.id).toSet();
      case 'PARCEL':
        _periodType = 'DAILY';
        _titleCtrl.text = 'Daily Parcel';
        if (widget.room.defaultParcelRatePaise != null && widget.room.defaultParcelRatePaise! > 0) {
          _amountCtrl.text = (widget.room.defaultParcelRatePaise! / 100.0).toStringAsFixed(0);
        }
        final parcel = members.where((m) => m.usesDailyParcel).map((m) => m.id).toSet();
        _selectedIds = parcel.isNotEmpty ? {parcel.first} : {members.first.id};
      default:
        _periodType = 'ONE_TIME';
        _titleCtrl.text = '';
        _selectedIds = members.map((m) => m.id).toSet();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _periodLabel() {
    return switch (_periodType) {
      'MONTHLY' => DateFormat('yyyy-MM').format(_expenseDate),
      'WEEKLY' => '${_expenseDate.year}-W${_isoWeekNumber(_expenseDate).toString().padLeft(2, '0')}',
      _ => Money.formatIsoDate(_expenseDate),
    };
  }

  int _isoWeekNumber(DateTime date) {
    final dayOfYear = int.parse(DateFormat('D').format(date));
    return ((dayOfYear - date.weekday + 10) / 7).floor().clamp(1, 53);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() => _expenseDate = picked);
    }
  }

  Future<void> _pickProof() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null && mounted) {
      setState(() => _proofFile = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedIds.isEmpty) {
      setState(() => _error = 'Select at least one member to split with.');
      return;
    }

    final totalPaise = Money.parseRupeesToPaise(_amountCtrl.text);
    if (totalPaise == null || totalPaise <= 0) return;

    setState(() {
      _isBusy = true;
      _error = null;
    });

    final uploadService = context.read<UploadService>();
    final repo = context.read<LedgerRepository>();
    try {
      String? proofUrl;
      if (_proofFile != null) {
        proofUrl = await uploadService.uploadProofImage(_proofFile!);
      }

      if (_category == 'RENT' && _periodType == 'MONTHLY' && _selectedIds.length == widget.room.members.length) {
        await repo.generateMonthlyRent(
          roomId: widget.room.id,
          periodLabel: DateFormat('yyyy-MM').format(_expenseDate),
          totalAmountPaise: totalPaise,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        );
      } else if (_category == 'PARCEL' && _selectedIds.length == 1) {
        await repo.addDailyParcel(
          roomId: widget.room.id,
          memberId: _selectedIds.first,
          amountPaise: totalPaise,
          title: _titleCtrl.text,
          expenseDate: _expenseDate,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          proofUrl: proofUrl,
        );
      } else {
        await repo.createExpense(
          roomId: widget.room.id,
          category: _category,
          periodType: _periodType,
          periodLabel: _periodLabel(),
          title: _titleCtrl.text,
          totalAmountPaise: totalPaise,
          splitMode: _selectedIds.length == 1 ? 'SINGLE_MEMBER' : 'EQUAL_SELECTED',
          selectedMemberIds: _selectedIds.toList(),
          expenseDate: _expenseDate,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          proofUrl: proofUrl,
          paidByMemberId: _paidByMemberId,
        );
      }

      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsedPaise = Money.parseRupeesToPaise(_amountCtrl.text) ?? 0;
    final perHead = _selectedIds.isNotEmpty && parsedPaise > 0
        ? (parsedPaise ~/ _selectedIds.length)
        : 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Add expense', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((cat) {
                  final selected = cat == _category;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.primaryDark : AppColors.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _applyCategoryDefaults(cat)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Title',
                controller: _titleCtrl,
                hint: 'e.g. Weekly Vegetables',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a title' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Total amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 2000',
                prefixIcon: Icons.currency_rupee_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final p = Money.parseRupeesToPaise(v ?? '');
                  if (p == null || p <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Split among',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  if (perHead > 0)
                    Text(
                      '${_selectedIds.length} selected → ${Money.formatPaise(perHead)} each',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.room.members.map((m) {
                  final checked = _selectedIds.contains(m.id);
                  return FilterChip(
                    label: Text(m.name),
                    selected: checked,
                    selectedColor: AppColors.primarySoft,
                    checkmarkColor: AppColors.primaryDark,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: checked ? AppColors.primaryDark : AppColors.textSecondary,
                    ),
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedIds.add(m.id);
                        } else {
                          _selectedIds.remove(m.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined, size: 17, color: AppColors.textMuted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                DateFormat('d MMM yyyy').format(_expenseDate),
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_category != 'RENT' && _category != 'PARCEL') ...[
                const SizedBox(height: 12),
                const Text(
                  'Paid by (auto-credit if roommate bought it)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  initialValue: _paidByMemberId,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Manager (default)'),
                    ),
                    ...widget.room.members
                        .where((m) => !m.isManager)
                        .map(
                          (m) => DropdownMenuItem<String?>(
                            value: m.id,
                            child: Text('${m.name} (auto-credit)'),
                          ),
                        ),
                  ],
                  onChanged: (v) => setState(() => _paidByMemberId = v),
                ),
              ],
              const SizedBox(height: 12),
              AppTextField(
                label: 'Note (optional)',
                controller: _noteCtrl,
                hint: 'e.g. Rohan absent this week',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickProof,
                icon: Icon(_proofFile == null ? Icons.receipt_long_outlined : Icons.check_circle_rounded),
                label: Text(_proofFile == null ? 'Attach bill/receipt photo (optional)' : 'Attached: ${_proofFile!.name}'),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Save expense',
                onPressed: _submit,
                isLoading: _isBusy,
                icon: Icons.check_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
