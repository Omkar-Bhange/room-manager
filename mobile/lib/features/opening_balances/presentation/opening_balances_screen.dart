import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/state/room_controller.dart';
import '../data/opening_balance_models.dart';
import '../data/opening_balance_repository.dart';
import 'opening_balance_sheet.dart';

class OpeningBalancesScreen extends StatefulWidget {
  const OpeningBalancesScreen({super.key});

  @override
  State<OpeningBalancesScreen> createState() => _OpeningBalancesScreenState();
}

class _OpeningBalancesScreenState extends State<OpeningBalancesScreen> {
  List<OpeningBalanceEntry> _entries = const [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final room = context.read<RoomController>().activeRoom;
    if (room == null) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = context.read<OpeningBalanceRepository>();
      final items = await repo.list(room.id);
      if (mounted) setState(() => _entries = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addOrEdit([OpeningBalanceEntry? existing]) async {
    final room = context.read<RoomController>().activeRoom;
    if (room == null) return;
    final repo = context.read<OpeningBalanceRepository>();
    final changed = await OpeningBalanceSheet.show(
      context,
      roomId: room.id,
      members: room.members,
      repository: repo,
      existing: existing,
    );
    if (changed) await _load();
  }

  Future<void> _confirm(OpeningBalanceEntry entry) async {
    try {
      await context.read<OpeningBalanceRepository>().confirm(entry.roomId, entry.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Opening balance confirmed and locked!')),
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _lock(OpeningBalanceEntry entry) async {
    try {
      await context.read<OpeningBalanceRepository>().lock(entry.roomId, entry.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = context.watch<RoomController>().activeRoom;
    if (room == null) {
      return const Scaffold(body: Center(child: Text('No room selected')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Opening balances')),
      floatingActionButton: room.isManager
          ? FloatingActionButton.extended(
              onPressed: () => _addOrEdit(),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add entry', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                if (_error != null) ...[
                  ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
                  const SizedBox(height: 14),
                ],
                SectionCard(
                  color: AppColors.primarySoft,
                  borderColor: AppColors.primary.withValues(alpha: 0.2),
                  padding: const EdgeInsets.all(14),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 19, color: AppColors.primaryDark),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Positive (+) means the member owes the Manager. Negative (−) is an advance credit. Once confirmed or locked, entries stay permanently immutable.',
                          style: TextStyle(fontSize: 12.8, color: AppColors.primaryDark, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_entries.isEmpty)
                  SectionCard(
                    child: EmptyState(
                      icon: Icons.account_balance_outlined,
                      title: 'No opening balances yet',
                      message:
                          'Add starting dues or advance deposits from before launching the app so every member starts accurate.',
                      actionLabel: room.isManager ? 'Add opening balance' : null,
                      onAction: room.isManager ? () => _addOrEdit() : null,
                    ),
                  )
                else
                  ..._entries.map((entry) {
                    final isDue = entry.amountPaise >= 0;
                    final isOwn = entry.memberId == room.myMemberId;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.memberName,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  Money.formatPaise(entry.amountPaise, showPlusSign: true),
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDue ? AppColors.due : AppColors.advance,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusPill.neutral(entry.category),
                                entry.locked
                                    ? StatusPill.settled('LOCKED')
                                    : StatusPill.warning('OPEN'),
                                if (entry.confirmedByMember)
                                  StatusPill.brand('Confirmed', icon: Icons.verified_rounded),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              entry.note,
                              style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'As of ${Money.formatDate(entry.asOfDate)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            if ((!entry.locked && (room.isManager || isOwn))) ...[
                              const SizedBox(height: 12),
                              const Divider(),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (room.isManager) ...[
                                    TextButton.icon(
                                      onPressed: () => _addOrEdit(entry),
                                      icon: const Icon(Icons.edit_outlined, size: 17),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _lock(entry),
                                      icon: const Icon(Icons.lock_outline_rounded, size: 17),
                                      label: const Text('Lock'),
                                    ),
                                  ],
                                  if (isOwn && !entry.confirmedByMember)
                                    FilledButton.icon(
                                      onPressed: () => _confirm(entry),
                                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                                      icon: const Icon(Icons.check_rounded, size: 17),
                                      label: const Text('Confirm'),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
