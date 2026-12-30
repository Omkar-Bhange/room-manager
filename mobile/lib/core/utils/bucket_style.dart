import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class BucketMeta {
  const BucketMeta({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.color,
    required this.softColor,
  });

  final String key;
  final String label;
  final String shortLabel;
  final IconData icon;
  final Color color;
  final Color softColor;
}

class BucketStyle {
  const BucketStyle._();

  static const List<String> primaryKeys = ['RENT', 'COOKING', 'ELECTRICITY', 'PARCEL'];
  static const List<String> allKeys = ['RENT', 'COOKING', 'ELECTRICITY', 'PARCEL', 'GENERAL'];

  static String normalize(String raw) {
    final u = raw.trim().toUpperCase();
    return switch (u) {
      'RENT' => 'RENT',
      'COOKING' => 'COOKING',
      'ELECTRICITY' => 'ELECTRICITY',
      'PARCEL' => 'PARCEL',
      _ => 'GENERAL',
    };
  }

  static BucketMeta of(String raw) {
    return switch (normalize(raw)) {
      'RENT' => const BucketMeta(
          key: 'RENT',
          label: 'Room Rent',
          shortLabel: 'Rent',
          icon: Icons.home_outlined,
          color: AppColors.rent,
          softColor: AppColors.primarySoft,
        ),
      'COOKING' => const BucketMeta(
          key: 'COOKING',
          label: 'Cooking',
          shortLabel: 'Cook',
          icon: Icons.restaurant_outlined,
          color: AppColors.cooking,
          softColor: Color(0xFFECFDF5),
        ),
      'ELECTRICITY' => const BucketMeta(
          key: 'ELECTRICITY',
          label: 'Electricity',
          shortLabel: 'Light',
          icon: Icons.bolt_rounded,
          color: AppColors.electricity,
          softColor: Color(0xFFFFFBEB),
        ),
      'PARCEL' => const BucketMeta(
          key: 'PARCEL',
          label: 'Daily Parcel',
          shortLabel: 'Parcel',
          icon: Icons.lunch_dining_outlined,
          color: AppColors.parcel,
          softColor: Color(0xFFF5F3FF),
        ),
      _ => const BucketMeta(
          key: 'GENERAL',
          label: 'General',
          shortLabel: 'General',
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.textSecondary,
          softColor: AppColors.surfaceMuted,
        ),
    };
  }

  static String currentMonth() => DateFormat('yyyy-MM').format(DateTime.now());

  static String offsetMonth(int delta) {
    final now = DateTime.now();
    return DateFormat('yyyy-MM').format(DateTime(now.year, now.month + delta, 1));
  }

  static String formatMonth(String? yyyyMm) {
    if (yyyyMm == null || yyyyMm.length < 7) return '';
    final parts = yyyyMm.split('-');
    if (parts.length < 2) return yyyyMm;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (y == null || m == null || m < 1 || m > 12) return yyyyMm;
    return DateFormat('MMM yyyy').format(DateTime(y, m, 1));
  }

  static bool isFutureMonth(String? yyyyMm) {
    if (yyyyMm == null || yyyyMm.length < 7) return false;
    final parts = yyyyMm.split('-');
    if (parts.length < 2) return false;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (y == null || m == null) return false;
    final now = DateTime.now();
    return DateTime(y, m, 1).isAfter(DateTime(now.year, now.month, 1));
  }
}

/// Reusable billing-month picker row ("Prev", "This Month", "Next Month", "Pick…").
class BillingMonthSelector extends StatelessWidget {
  const BillingMonthSelector({
    super.key,
    required this.selectedMonth,
    required this.onChanged,
    this.label = 'For which month?',
  });

  final String selectedMonth;
  final ValueChanged<String> onChanged;
  final String label;

  Future<void> _pickCustom(BuildContext context) async {
    final parts = selectedMonth.split('-');
    final initial = DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? DateTime.now().month) : DateTime.now().month,
      1,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
      helpText: 'Pick any date inside the target month',
    );
    if (picked != null) {
      onChanged(DateFormat('yyyy-MM').format(DateTime(picked.year, picked.month, 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final prev = BucketStyle.offsetMonth(-1);
    final curr = BucketStyle.currentMonth();
    final next = BucketStyle.offsetMonth(1);
    final isCustom = selectedMonth != prev && selectedMonth != curr && selectedMonth != next;
    final isAdv = BucketStyle.isFutureMonth(selectedMonth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            if (isAdv)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.advanceSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'ADVANCE MONTH',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.advance),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: Text(BucketStyle.formatMonth(prev)),
              selected: selectedMonth == prev,
              selectedColor: AppColors.primarySoft,
              onSelected: (_) => onChanged(prev),
            ),
            ChoiceChip(
              label: Text('${BucketStyle.formatMonth(curr)} (Now)'),
              selected: selectedMonth == curr,
              selectedColor: AppColors.primarySoft,
              onSelected: (_) => onChanged(curr),
            ),
            ChoiceChip(
              label: Text('${BucketStyle.formatMonth(next)} (Next)'),
              selected: selectedMonth == next,
              selectedColor: AppColors.advanceSoft,
              onSelected: (_) => onChanged(next),
            ),
            ActionChip(
              avatar: const Icon(Icons.calendar_month_outlined, size: 15),
              label: Text(isCustom ? BucketStyle.formatMonth(selectedMonth) : 'Other'),
              backgroundColor: isCustom ? AppColors.advanceSoft : null,
              onPressed: () => _pickCustom(context),
            ),
          ],
        ),
      ],
    );
  }
}
