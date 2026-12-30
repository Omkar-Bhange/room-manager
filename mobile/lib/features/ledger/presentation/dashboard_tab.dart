import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bucket_style.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/whatsapp.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_models.dart';
import '../data/ledger_repository.dart';
import '../state/ledger_controller.dart';
import 'add_expense_sheet.dart';
import 'board_tab.dart';
import 'duties_screen.dart';
import 'member_ledger_detail_screen.dart';
import 'payment_refund_sheets.dart';

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.room,
    required this.onRefresh,
    required this.onOpenApprovals,
    required this.onOpenSpending,
  });

  final RoomDetail room;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenApprovals;
  final VoidCallback onOpenSpending;

  Future<void> _shareRoomSummary(BuildContext context) async {
    try {
      final text = await context.read<LedgerRepository>().getRoomWhatsAppSummary(room.id);
      if (text.isNotEmpty) {
        await SharePlus.instance.share(ShareParams(text: text));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _shareMemberSummary(BuildContext context, MemberBalance member) async {
    try {
      final text = await context
          .read<LedgerRepository>()
          .getMemberWhatsAppSummary(room.id, member.memberId);
      if (text.isNotEmpty) {
        await openWhatsAppDirect(phone: member.phone, message: text);
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openMemberDetail(
    BuildContext context,
    MemberBalance member, {
    int initialTab = 0,
    String? initialCategory,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemberLedgerDetailScreen(
          roomId: room.id,
          memberId: member.memberId,
          memberName: member.name,
          room: room,
          initialTab: initialTab,
          initialCategory: initialCategory,
          onChanged: onRefresh,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ledger = context.watch<LedgerController>();
    final dash = ledger.dashboard;

    if (ledger.isLoading && dash == null) {
      return const Center(child: CircularProgressIndicator());
    }

    MemberBalance? myBalance;
    if (dash != null) {
      for (final m in dash.members) {
        if (m.memberId == room.myMemberId) {
          myBalance = m;
          break;
        }
      }
    }

    final myWaterTurn = ledger.isMyWaterTurn(room.myMemberId);
    final myGarbageTurn = ledger.isMyGarbageTurn(room.myMemberId);
    final hasAnyMyDuty = myWaterTurn || myGarbageTurn;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
            children: [
              if (ledger.error != null) ...[
                ErrorBanner(message: ledger.error!, onDismiss: ledger.clearError),
                const SizedBox(height: 14),
              ],
              if (room.isManager && dash != null)
                _ManagerHeroCard(
                  dash: dash,
                  pendingCount: ledger.pendingApprovalCount,
                  hasWaterTurn: myWaterTurn,
                  hasGarbageTurn: myGarbageTurn,
                  onOpenDuties: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => DutiesScreen(room: room)),
                  ),
                  onShare: () => _shareRoomSummary(context),
                  onOpenApprovals: onOpenApprovals,
                )
              else if (myBalance != null)
                _MemberHeroCard(
                  balance: myBalance,
                  hasWaterTurn: myWaterTurn,
                  hasGarbageTurn: myGarbageTurn,
                  onOpenDuties: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => DutiesScreen(room: room)),
                  ),
                  onViewStatement: () => _openMemberDetail(context, myBalance!),
                  onPay: () async {
                    final ok = await RecordPaymentSheet.show(
                      context,
                      room: room,
                      initialBucket: _suggestPayBucket(myBalance!.summary),
                    );
                    if (ok) await onRefresh();
                  },
                  onWithdrawAdvance: () async {
                    final advBucket = _suggestAdvanceBucket(myBalance!.summary);
                    final ok = await RefundPayoutSheet.show(
                      context,
                      room: room,
                      initialBucket: advBucket,
                      availableAdvancePaise: myBalance.summary.totalBucketAdvancePaise > 0
                          ? myBalance.summary.totalBucketAdvancePaise
                          : myBalance.summary.advanceCreditPaise,
                    );
                    if (ok) await onRefresh();
                  },
                ),
              // Member-first separate account wallet grid!
              if (!room.isManager && myBalance != null) ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('My separate accounts', style: Theme.of(context).textTheme.titleMedium),
                    TextButton(
                      onPressed: () => _openMemberDetail(context, myBalance!, initialTab: 2),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                        minimumSize: const Size(0, 28),
                      ),
                      child: const Text('By month →', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _MyBucketGrid(
                  summary: myBalance.summary,
                  monthHighlights: myBalance.bucketMonthHighlights,
                  onTapBucket: (bucketKey) => _openMemberDetail(
                    context,
                    myBalance!,
                    initialTab: 3,
                    initialCategory: bucketKey,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SectionCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => DutiesScreen(room: room)),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.water_drop_outlined,
                            size: 19,
                            color: hasAnyMyDuty ? AppColors.warning : AppColors.advance,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Water & Garbage',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (hasAnyMyDuty)
                                  Text(
                                    myWaterTurn && myGarbageTurn
                                        ? 'Your turn: Water & Garbage'
                                        : (myWaterTurn ? 'Your turn: Water' : 'Your turn: Garbage'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.warning,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SectionCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NoticeBoardAndPollsScreen(room: room),
                        ),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: const Row(
                        children: [
                          Icon(Icons.poll_outlined, size: 19, color: AppColors.parcel),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Board & Polls',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (ledger.spending != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: SectionCard(
                        onTap: onOpenSpending,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.restaurant_outlined, size: 15, color: AppColors.cooking),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Cooking · Week',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Money.formatPaise(ledger.spending!.thisWeek.cookingTotalPaise),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.cooking,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SectionCard(
                        onTap: onOpenSpending,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.calendar_month_outlined, size: 15, color: AppColors.rent),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Room · Month',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Money.formatPaise(ledger.spending!.monthBreakdown.totalSpentPaise),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
              ],
              if (room.isManager) ...[
                Text('Quick actions', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _QuickActionChip(
                      icon: Icons.home_outlined,
                      label: 'Rent',
                      color: AppColors.rent,
                      onTap: () async {
                        if (await AddExpenseSheet.show(context, room: room, initialCategory: 'RENT')) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.bolt_rounded,
                      label: 'Light bill',
                      color: AppColors.electricity,
                      onTap: () async {
                        if (await AddExpenseSheet.show(context, room: room, initialCategory: 'ELECTRICITY')) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.restaurant_outlined,
                      label: 'Cooking',
                      color: AppColors.cooking,
                      onTap: () async {
                        if (await AddExpenseSheet.show(context, room: room, initialCategory: 'COOKING')) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.lunch_dining_outlined,
                      label: 'Parcel',
                      color: AppColors.parcel,
                      onTap: () async {
                        if (await AddExpenseSheet.show(context, room: room, initialCategory: 'PARCEL')) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.payments_outlined,
                      label: 'Record pay',
                      color: AppColors.settled,
                      onTap: () async {
                        if (await RecordPaymentSheet.show(context, room: room)) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.swap_horiz_rounded,
                      label: 'Transfer',
                      color: AppColors.primary,
                      onTap: () async {
                        if (await TransferBucketSheet.show(context, room: room)) {
                          await onRefresh();
                        }
                      },
                    ),
                    _QuickActionChip(
                      icon: Icons.currency_exchange_rounded,
                      label: 'Refund',
                      color: AppColors.advance,
                      onTap: () async {
                        if (await RefundPayoutSheet.show(
                          context,
                          room: room,
                          availableAdvancePaise: myBalance?.summary.totalBucketAdvancePaise ?? 0,
                        )) {
                          await onRefresh();
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 22),
              ],
              if (dash != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      room.isManager ? 'Member balances' : 'Roommates overview',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${dash.members.length} members',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...dash.members.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MemberBalanceCard(
                      member: m,
                      isWaterTurn: ledger.isMyWaterTurn(m.memberId),
                      isGarbageTurn: ledger.isMyGarbageTurn(m.memberId),
                      onTap: () => _openMemberDetail(context, m),
                      onWhatsApp: () => _shareMemberSummary(context, m),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _suggestPayBucket(MemberLedgerSummary s) {
    for (final k in BucketStyle.primaryKeys) {
      final b = s.bucketOf(k);
      if (b != null && b.amountDuePaise > 0) return k;
    }
    return 'RENT';
  }

  String _suggestAdvanceBucket(MemberLedgerSummary s) {
    for (final k in BucketStyle.allKeys) {
      final b = s.bucketOf(k);
      if (b != null && b.advanceCreditPaise > 0) return k;
    }
    return 'RENT';
  }
}

class _DutyBadge extends StatelessWidget {
  const _DutyBadge({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF92400E)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF92400E),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyBucketGrid extends StatelessWidget {
  const _MyBucketGrid({
    required this.summary,
    this.monthHighlights = const [],
    required this.onTapBucket,
  });

  final MemberLedgerSummary summary;
  final List<BucketMonthTag> monthHighlights;
  final ValueChanged<String> onTapBucket;

  @override
  Widget build(BuildContext context) {
    final keys = [...BucketStyle.primaryKeys];
    final gen = summary.bucketOf('GENERAL');
    if (gen != null && (gen.netBalancePaise != 0 || gen.chargesPaise > 0 || gen.verifiedPaymentsPaise > 0)) {
      keys.add('GENERAL');
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: keys.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.48,
      ),
      itemBuilder: (_, i) {
        final key = keys[i];
        final meta = BucketStyle.of(key);
        final b = summary.bucketOf(key);
        final net = b?.netBalancePaise ?? 0;
        final (valueText, statusText, statusColor) = switch (b?.balanceStatus ?? 'SETTLED') {
          'OWES' => (Money.formatPaise(net.abs()), 'Due', AppColors.due),
          'ADVANCE_CREDIT' => (Money.formatPaise(net.abs()), 'Advance', AppColors.advance),
          _ => ('₹0.00', 'Settled', AppColors.settled),
        };
        final matchingMonths = monthHighlights.where((m) => m.bucket == key).toList();
        final monthCaption = matchingMonths.isEmpty
            ? null
            : matchingMonths
                .take(2)
                .map((m) => '${m.monthLabel}: ${m.netPaise > 0 ? 'Due' : 'Adv'}')
                .join(' · ');

        return SectionCard(
          onTap: () => onTapBucket(key),
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: meta.softColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(meta.icon, size: 15, color: meta.color),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      meta.label,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          valueText,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                  if (monthCaption != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      monthCaption,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ManagerHeroCard extends StatelessWidget {
  const _ManagerHeroCard({
    required this.dash,
    required this.pendingCount,
    required this.hasWaterTurn,
    required this.hasGarbageTurn,
    required this.onOpenDuties,
    required this.onShare,
    required this.onOpenApprovals,
  });

  final RoomBalanceDashboard dash;
  final int pendingCount;
  final bool hasWaterTurn;
  final bool hasGarbageTurn;
  final VoidCallback onOpenDuties;
  final VoidCallback onShare;
  final VoidCallback onOpenApprovals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.midnight, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.midnight.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'TOTAL TO COLLECT',
                style: TextStyle(
                  color: Color(0xFFB5D6D6),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              IconButton(
                tooltip: 'Share WhatsApp summary',
                onPressed: onShare,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.share_rounded, size: 18),
              ),
            ],
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                Money.formatPaise(dash.totalToCollectPaise),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (hasWaterTurn)
                _DutyBadge(
                  icon: Icons.water_drop_rounded,
                  label: 'Water Turn',
                  onTap: onOpenDuties,
                ),
              if (hasGarbageTurn)
                _DutyBadge(
                  icon: Icons.delete_rounded,
                  label: 'Garbage Turn',
                  onTap: onOpenDuties,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Advance held: ${Money.formatPaise(dash.totalAdvanceCreditPaise)}',
                  style: const TextStyle(color: Color(0xFFD5E8E8), fontSize: 13),
                ),
              ),
              if (pendingCount > 0)
                InkWell(
                  onTap: onOpenApprovals,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$pendingCount pending',
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberHeroCard extends StatelessWidget {
  const _MemberHeroCard({
    required this.balance,
    required this.hasWaterTurn,
    required this.hasGarbageTurn,
    required this.onOpenDuties,
    required this.onViewStatement,
    required this.onPay,
    required this.onWithdrawAdvance,
  });

  final MemberBalance balance;
  final bool hasWaterTurn;
  final bool hasGarbageTurn;
  final VoidCallback onOpenDuties;
  final VoidCallback onViewStatement;
  final VoidCallback onPay;
  final VoidCallback onWithdrawAdvance;

  @override
  Widget build(BuildContext context) {
    final s = balance.summary;
    final hasMixed = s.hasMixedBalances;
    final primaryHeadline = hasMixed
        ? 'MY PAYABLE (SEPARATE ACCOUNTS)'
        : switch (s.balanceStatus) {
            'OWES' => 'MY PAYABLE AMOUNT',
            'ADVANCE_CREDIT' => 'MY ADVANCE CREDIT',
            _ => 'ALL SETTLED',
          };
    final primaryAmount = hasMixed
        ? Money.formatPaise(s.totalBucketDuePaise)
        : Money.formatPaise(s.netBalancePaise.abs());
    final canWithdraw = s.totalBucketAdvancePaise > 0 || s.advanceCreditPaise > 0;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: hasMixed
              ? [AppColors.midnight, const Color(0xFF0F4C5C)]
              : switch (s.balanceStatus) {
                  'OWES' => [const Color(0xFF3E1818), AppColors.due],
                  'ADVANCE_CREDIT' => [const Color(0xFF14244F), AppColors.advance],
                  _ => [AppColors.midnight, AppColors.settled],
                },
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            primaryHeadline,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 6),
          // Payable amount + live Water / Garbage duty badges side-by-side!
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                primaryAmount,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (hasWaterTurn)
                _DutyBadge(
                  icon: Icons.water_drop_rounded,
                  label: 'Water Turn',
                  onTap: onOpenDuties,
                ),
              if (hasGarbageTurn)
                _DutyBadge(
                  icon: Icons.delete_rounded,
                  label: 'Garbage Turn',
                  onTap: onOpenDuties,
                ),
            ],
          ),
          if (hasMixed) ...[
            const SizedBox(height: 6),
            Text(
              'Also holding ${Money.formatPaise(s.totalBucketAdvancePaise)} separate advance credit',
              style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
          if (balance.bucketMonthHighlights.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: balance.bucketMonthHighlights.take(6).map((h) {
                final isDue = h.netPaise > 0;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isDue
                          ? const Color(0xFFFCA5A5).withValues(alpha: 0.5)
                          : const Color(0xFF93C5FD).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    '${BucketStyle.of(h.bucket).shortLabel} · ${h.monthLabel}: '
                    '${Money.formatPaise(h.netPaise.abs())} ${isDue ? 'Due' : 'Adv'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (s.pendingPaymentsPaise > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Pending payment approval: ${Money.formatPaise(s.pendingPaymentsPaise)}',
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onViewStatement,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              ),
              icon: const Icon(Icons.receipt_long_rounded, size: 17),
              label: const Text(
                'View my detailed statement →',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onPay,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.textPrimary,
                  ),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Pay now', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              if (canWithdraw) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onWithdrawAdvance,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    icon: const Icon(Icons.currency_exchange_rounded, size: 18),
                    label: const Text('Take back', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 7),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberBalanceCard extends StatelessWidget {
  const _MemberBalanceCard({
    required this.member,
    required this.isWaterTurn,
    required this.isGarbageTurn,
    required this.onTap,
    required this.onWhatsApp,
  });

  final MemberBalance member;
  final bool isWaterTurn;
  final bool isGarbageTurn;
  final VoidCallback onTap;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final s = member.summary;
    final (accent, pill) = s.hasMixedBalances
        ? (AppColors.primary, StatusPill.warning('Split'))
        : switch (s.balanceStatus) {
            'OWES' => (AppColors.due, StatusPill.due('Due')),
            'ADVANCE_CREDIT' => (AppColors.advance, StatusPill.advance('Advance')),
            _ => (AppColors.settled, StatusPill.settled('Settled')),
          };
    final fullAvatar = member.avatarUrl == null
        ? null
        : (member.avatarUrl!.startsWith('http')
            ? member.avatarUrl!
            : '${AppConfig.apiBaseUrl}${member.avatarUrl!}');

    final nonZeroBuckets = s.bucketBalances
        .where((b) => b.netBalancePaise != 0)
        .toList();

    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: accent.withValues(alpha: 0.12),
            backgroundImage: fullAvatar != null ? NetworkImage(fullAvatar) : null,
            child: fullAvatar == null
                ? Text(
                    member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                    style: TextStyle(fontWeight: FontWeight.w800, color: accent),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      member.name,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    pill,
                    if (isWaterTurn)
                      const Icon(Icons.water_drop_rounded, size: 14, color: AppColors.advance),
                    if (isGarbageTurn)
                      const Icon(Icons.delete_rounded, size: 14, color: AppColors.cooking),
                  ],
                ),
                const SizedBox(height: 5),
                if (nonZeroBuckets.isNotEmpty)
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: nonZeroBuckets.map((b) {
                      final meta = BucketStyle.of(b.bucket);
                      final isDue = b.netBalancePaise > 0;
                      final col = isDue ? AppColors.due : AppColors.advance;
                      final bg = isDue ? AppColors.dueSoft : AppColors.advanceSoft;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${meta.shortLabel} ${isDue ? '+' : '-'}${Money.formatPaise(b.netBalancePaise.abs())}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: col,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    }).toList(),
                  )
                else
                  const Text(
                    'All category accounts settled',
                    style: TextStyle(fontSize: 11.8, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                s.hasMixedBalances
                    ? Money.formatPaise(s.totalBucketDuePaise)
                    : Money.formatPaise(s.netBalancePaise.abs()),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: s.hasMixedBalances ? AppColors.due : accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                s.hasMixedBalances ? 'due + adv' : 'Details',
                style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
            ],
          ),
          IconButton(
            tooltip: member.phone != null ? 'Direct WhatsApp' : 'Share summary',
            icon: const Icon(Icons.chat_outlined, size: 19, color: AppColors.settled),
            onPressed: onWhatsApp,
          ),
        ],
      ),
    );
  }
}
