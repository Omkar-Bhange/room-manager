import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../state/ledger_controller.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LedgerController>().loadNotifications();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ledger = context.watch<LedgerController>();
    final items = ledger.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (items.any((n) => !n.read))
            TextButton(
              onPressed: ledger.markAllNotificationsRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: ledger.loadNotifications,
        child: items.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications yet',
                    message: 'You will get alerts for expenses, payments, approvals, and opening balances here.',
                  ),
                ],
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
                    itemCount: items.length,
                    itemBuilder: (_, idx) {
                      final n = items[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SectionCard(
                          color: n.read ? AppColors.surface : AppColors.primarySoft,
                          borderColor: n.read ? AppColors.border : AppColors.primary.withValues(alpha: 0.25),
                          onTap: n.read ? null : () => ledger.markNotificationRead(n.id),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                margin: const EdgeInsets.only(top: 6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: n.read ? Colors.transparent : AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(n.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 4),
                                    Text(n.body, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.35)),
                                    const SizedBox(height: 6),
                                    Text(
                                      Money.formatDate(n.createdAt.toLocal()),
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
