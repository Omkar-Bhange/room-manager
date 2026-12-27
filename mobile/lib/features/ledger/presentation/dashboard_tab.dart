import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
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
                  onShare: () => _shareRoomSummary(context),
                  onOpenApprovals: onOpenApprovals,
                )
              else if (myBalance != null)
                _MemberHeroCard(
                  balance: myBalance,
                  onViewStatement: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MemberLedgerDetailScreen(
                        roomId: room.id,
                        memberId: myBalance!.memberId,
                        memberName: myBalance.name,
                      ),
                    ),
                  ),
                  onPay: () async {
                    final ok = await RecordPaymentSheet.show(context, room: room);
                    if (ok) await onRefresh();
                  },
                  onWithdrawAdvance: () async {
                    final ok = await RefundPayoutSheet.show(
                      context,
                      room: room,
                      availableAdvancePaise: myBalance!.summary.advanceCreditPaise,
                    );
                    if (ok) await onRefresh();
                  },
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SectionCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => DutiesScreen(room: room)),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: const Row(
                        children: [
                          Icon(Icons.water_drop_outlined, size: 19, color: AppColors.advance),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Water & Garbage',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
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
              const SizedBox(height: 18),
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
                      icon: Icons.currency_exchange_rounded,
                      label: 'Refund',
                      color: AppColors.advance,
                      onTap: () async {
                        if (await RefundPayoutSheet.show(
                          context,
                          room: room,
                          availableAdvancePaise: myBalance?.summary.advanceCreditPaise ?? 0,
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
                    Text('Member balances', style: Theme.of(context).textTheme.titleMedium),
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
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MemberLedgerDetailScreen(
                            roomId: room.id,
                            memberId: m.memberId,
                            memberName: m.name,
                          ),
                        ),
                      ),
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
}

class _ManagerHeroCard extends StatelessWidget {
  const _ManagerHeroCard({
    required this.dash,
    required this.pendingCount,
    required this.onShare,
    required this.onOpenApprovals,
  });

  final RoomBalanceDashboard dash;
  final int pendingCount;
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
    required this.onViewStatement,
    required this.onPay,
    required this.onWithdrawAdvance,
  });

  final MemberBalance balance;
  final VoidCallback onViewStatement;
  final VoidCallback onPay;
  final VoidCallback onWithdrawAdvance;

  @override
  Widget build(BuildContext context) {
    final s = balance.summary;
    final headline = switch (s.balanceStatus) {
      'OWES' => 'YOU OWE MANAGER',
      'ADVANCE_CREDIT' => 'ADVANCE CREDIT',
      _ => 'ALL SETTLED',
    };
    final amountText = Money.formatPaise(s.netBalancePaise.abs());

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: switch (s.balanceStatus) {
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
            headline,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            amountText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (s.pendingPaymentsPaise > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Pending payment approval: ${Money.formatPaise(s.pendingPaymentsPaise)}',
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 10),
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
              if (s.advanceCreditPaise > 0) ...[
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
    required this.onTap,
    required this.onWhatsApp,
  });

  final MemberBalance member;
  final VoidCallback onTap;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final s = member.summary;
    final (accent, pill) = switch (s.balanceStatus) {
      'OWES' => (AppColors.due, StatusPill.due('Due')),
      'ADVANCE_CREDIT' => (AppColors.advance, StatusPill.advance('Advance')),
      _ => (AppColors.settled, StatusPill.settled('Settled')),
    };
    final fullAvatar = member.avatarUrl == null
        ? null
        : (member.avatarUrl!.startsWith('http')
            ? member.avatarUrl!
            : '${AppConfig.apiBaseUrl}${member.avatarUrl!}');

    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.name,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    pill,
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Rent ${Money.formatPaise(s.rentChargesPaise)} · Cook ${Money.formatPaise(s.cookingChargesPaise)} · Parcel ${Money.formatPaise(s.parcelChargesPaise)}',
                  style: const TextStyle(fontSize: 11.8, color: AppColors.textMuted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Money.formatPaise(s.netBalancePaise.abs()),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Text(
                'Details',
                style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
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
