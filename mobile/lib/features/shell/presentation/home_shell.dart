import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/section_card.dart';
import '../../auth/state/auth_controller.dart';
import '../../ledger/presentation/add_expense_sheet.dart';
import '../../ledger/presentation/approvals_tab.dart';
import '../../ledger/presentation/dashboard_tab.dart';
import '../../ledger/presentation/history_tab.dart';
import '../../ledger/presentation/notifications_screen.dart';
import '../../ledger/presentation/spending_tab.dart';
import '../../ledger/state/ledger_controller.dart';
import '../../opening_balances/presentation/opening_balances_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../rooms/presentation/room_setup_screen.dart';
import '../../rooms/state/room_controller.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  String? _loadedRoomId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final room = context.watch<RoomController>().activeRoom;
    if (room != null && _loadedRoomId != room.id) {
      _loadedRoomId = room.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  Future<void> _refresh() async {
    final room = context.read<RoomController>().activeRoom;
    if (room == null) return;
    await context.read<LedgerController>().refreshAll(room.id, isManager: room.isManager);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final roomCtrl = context.watch<RoomController>();
    final ledger = context.watch<LedgerController>();
    final room = roomCtrl.activeRoom!;

    final isManager = room.isManager;
    final pages = [
      DashboardTab(
        room: room,
        onRefresh: _refresh,
        onOpenApprovals: () {
          if (isManager) setState(() => _tabIndex = 3);
        },
        onOpenSpending: () => setState(() => _tabIndex = 1),
      ),
      SpendingTab(room: room, onRefresh: _refresh),
      HistoryTab(room: room, onRefresh: _refresh),
      if (isManager) ApprovalsTab(roomId: room.id, onRefresh: _refresh),
      _SettingsTab(
        roomName: room.name,
        monthlyRentPaise: room.monthlyRentPaise,
        onSwitchRoom: () {
          ledger.reset();
          roomCtrl.leaveToHub();
        },
        onLogout: () async {
          ledger.reset();
          roomCtrl.reset();
          await auth.logout();
        },
      ),
    ];

    final safeIndex = _tabIndex.clamp(0, pages.length - 1);

    final destinations = [
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard_rounded),
        label: 'Home',
      ),
      const NavigationDestination(
        icon: Icon(Icons.pie_chart_outline_rounded),
        selectedIcon: Icon(Icons.pie_chart_rounded),
        label: 'Spending',
      ),
      const NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long_rounded),
        label: 'History',
      ),
      if (isManager)
        NavigationDestination(
          icon: Badge(
            isLabelVisible: ledger.pendingApprovalCount > 0,
            label: Text('${ledger.pendingApprovalCount}'),
            child: const Icon(Icons.verified_outlined),
          ),
          selectedIcon: Badge(
            isLabelVisible: ledger.pendingApprovalCount > 0,
            label: Text('${ledger.pendingApprovalCount}'),
            child: const Icon(Icons.verified_rounded),
          ),
          label: 'Approvals',
        ),
      const NavigationDestination(
        icon: Icon(Icons.tune_outlined),
        selectedIcon: Icon(Icons.tune_rounded),
        label: 'Settings',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(room.name),
        leading: IconButton(
          tooltip: 'Switch room',
          icon: const Icon(Icons.grid_view_rounded),
          onPressed: () {
            ledger.reset();
            roomCtrl.leaveToHub();
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
              );
              await _refresh();
            },
            icon: Badge(
              isLabelVisible: ledger.unreadCount > 0,
              label: Text('${ledger.unreadCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: safeIndex, children: pages),
      floatingActionButton: isManager && safeIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await AddExpenseSheet.show(context, room: room);
                if (ok) await _refresh();
              },
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add expense', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: destinations,
      ),
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({
    required this.roomName,
    required this.monthlyRentPaise,
    required this.onSwitchRoom,
    required this.onLogout,
  });

  final String roomName;
  final int monthlyRentPaise;
  final VoidCallback onSwitchRoom;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            SectionCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              ),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.person_outline_rounded, color: AppColors.primary),
                title: Text('My profile', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Photo, display name, WhatsApp number & password'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RoomSetupScreen()),
              ),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.groups_rounded, color: AppColors.primary),
                title: Text('Members & groups', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Invite code, cooking group & daily parcel'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const OpeningBalancesScreen()),
              ),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.account_balance_rounded, color: AppColors.advance),
                title: Text('Opening balances', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Starting dues & advances (confirm/lock)'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.home_work_outlined, color: AppColors.textSecondary),
                title: Text(roomName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Default monthly rent: ${Money.formatPaise(monthlyRentPaise)}'),
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              onTap: onSwitchRoom,
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.swap_horiz_rounded, color: AppColors.textPrimary),
                title: Text('Switch room', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              onTap: onLogout,
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout_rounded, color: AppColors.due),
                title: Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.due)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
