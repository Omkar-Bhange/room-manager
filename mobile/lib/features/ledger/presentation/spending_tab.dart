import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/spending_models.dart';
import '../state/ledger_controller.dart';
import 'add_expense_sheet.dart';

class SpendingTab extends StatelessWidget {
  const SpendingTab({
    super.key,
    required this.room,
    required this.onRefresh,
  });

  final RoomDetail room;
  final Future<void> Function() onRefresh;

  void _shiftMonth(BuildContext context, String currentMonth, int delta) {
    final parts = currentMonth.split('-');
    final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]) + delta, 1);
    final next = DateFormat('yyyy-MM').format(dt);
    context.read<LedgerController>().selectSpendingMonth(room.id, next);
  }

  String _formatMonthTitle(String ym) {
    final parts = ym.split('-');
    final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
    return DateFormat('MMMM yyyy').format(dt);
  }

  String _shortRange(DateTime start, DateTime end) {
    return '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM').format(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final ledger = context.watch<LedgerController>();
    final spending = ledger.spending;

    if (ledger.isLoading && spending == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (spending == null) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            EmptyState(
              icon: Icons.bar_chart_rounded,
              title: 'No spending data yet',
              message: 'Add rent, electricity, cooking, or parcel entries to see weekly and monthly breakdowns.',
            ),
          ],
        ),
      );
    }

    final week = spending.thisWeek;
    final month = spending.monthBreakdown;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
            children: [
              // ── This Week Snapshot ──
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.midnight, Color(0xFF155E4B)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'THIS WEEK SPEND',
                          style: TextStyle(
                            color: Color(0xFFB7DDD0),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(
                          _shortRange(week.weekStart, week.weekEnd),
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Money.formatPaise(week.totalSpentPaise),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _DarkChip(label: 'Cooking', amount: Money.formatPaise(week.cookingTotalPaise)),
                        _DarkChip(label: 'Rent & bills', amount: Money.formatPaise(week.rentAndBillsTotalPaise)),
                        _DarkChip(label: 'Parcel', amount: Money.formatPaise(week.parcelTotalPaise)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Month Selector ──
              SectionCard(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => _shiftMonth(context, spending.selectedMonth, -1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Column(
                      children: [
                        Text(
                          _formatMonthTitle(spending.selectedMonth),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${month.activeExpenseCount} active expense(s)',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(context, spending.selectedMonth, 1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Monthly Separation: Room Rent & Bills vs Cooking vs Parcel ──
              Text('Monthly breakdown', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total room spend', style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
                        Text(
                          Money.formatPaise(month.totalSpentPaise),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ProportionalBar(
                      rentBills: month.rentAndBillsSubtotalPaise,
                      cooking: month.cookingTotalPaise,
                      parcel: month.parcelTotalPaise,
                    ),
                    const SizedBox(height: 16),
                    _CategoryRow(
                      icon: Icons.home_outlined,
                      color: AppColors.rent,
                      title: 'Room Rent & Bills',
                      subtitle:
                          'Rent ${Money.formatPaise(month.rentTotalPaise)} · Light ${Money.formatPaise(month.electricityTotalPaise)}${month.otherTotalPaise > 0 ? ' · Other ${Money.formatPaise(month.otherTotalPaise)}' : ''}',
                      amountPaise: month.rentAndBillsSubtotalPaise,
                    ),
                    const Divider(height: 22),
                    _CategoryRow(
                      icon: Icons.restaurant_outlined,
                      color: AppColors.cooking,
                      title: 'Cooking Group',
                      subtitle: '${spending.weeklyCooking.length} week(s) logged this month',
                      amountPaise: month.cookingTotalPaise,
                    ),
                    const Divider(height: 22),
                    _CategoryRow(
                      icon: Icons.lunch_dining_outlined,
                      color: AppColors.parcel,
                      title: 'Daily Parcel',
                      subtitle: 'Tracked separately from cooking',
                      amountPaise: month.parcelTotalPaise,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // ── Weekly Cooking Detail (inspired by Mi Notes!) ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Weekly cooking log', style: Theme.of(context).textTheme.titleMedium),
                  if (room.isManager)
                    TextButton.icon(
                      onPressed: () async {
                        if (await AddExpenseSheet.show(context, room: room, initialCategory: 'COOKING')) {
                          await onRefresh();
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add item'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (spending.weeklyCooking.isEmpty)
                SectionCard(
                  child: EmptyState(
                    icon: Icons.restaurant_outlined,
                    title: 'No cooking items in ${_formatMonthTitle(spending.selectedMonth)}',
                    message: 'Add daily or weekly cooking items (vegetables, ghau, oil, eggs, pith) to see automatic week-by-week totals.',
                  ),
                )
              else
                ...spending.weeklyCooking.asMap().entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _WeekCookingCard(
                          week: entry.value,
                          rangeLabel: _shortRange(entry.value.weekStart, entry.value.weekEnd),
                          initiallyExpanded: entry.key == 0,
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DarkChip extends StatelessWidget {
  const _DarkChip({required this.label, required this.amount});
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $amount',
        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ProportionalBar extends StatelessWidget {
  const _ProportionalBar({
    required this.rentBills,
    required this.cooking,
    required this.parcel,
  });

  final int rentBills;
  final int cooking;
  final int parcel;

  @override
  Widget build(BuildContext context) {
    final total = rentBills + cooking + parcel;
    if (total <= 0) {
      return Container(
        height: 10,
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            if (rentBills > 0)
              Expanded(flex: rentBills, child: Container(color: AppColors.rent)),
            if (cooking > 0)
              Expanded(flex: cooking, child: Container(color: AppColors.cooking)),
            if (parcel > 0)
              Expanded(flex: parcel, child: Container(color: AppColors.parcel)),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.amountPaise,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int amountPaise;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          Money.formatPaise(amountPaise),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _WeekCookingCard extends StatelessWidget {
  const _WeekCookingCard({
    required this.week,
    required this.rangeLabel,
    required this.initiallyExpanded,
  });

  final WeeklyCookingBreakdown week;
  final String rangeLabel;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rangeLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${week.weekLabel} · ${week.itemCount} active item(s)',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              Text(
                Money.formatPaise(week.totalPaise),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.cooking,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          children: [
            const Divider(),
            const SizedBox(height: 6),
            ...week.items.map((item) {
              final voided = item.status == 'VOIDED';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        DateFormat('d MMM').format(item.expenseDate),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w600,
                              decoration: voided ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            children: [
                              Text(
                                '${item.splitCount} members · ${Money.formatPaise(item.perHeadPaise)} each',
                                style: const TextStyle(fontSize: 11.8, color: AppColors.textMuted),
                              ),
                              if (voided) StatusPill.due('VOIDED'),
                            ],
                          ),
                          if (item.note != null && item.note!.isNotEmpty)
                            Text(
                              item.note!,
                              style: const TextStyle(fontSize: 11.8, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      Money.formatPaise(item.totalAmountPaise),
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: voided ? AppColors.textMuted : AppColors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
