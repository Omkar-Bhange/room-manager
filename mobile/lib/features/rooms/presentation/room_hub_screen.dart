import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/state/auth_controller.dart';
import '../state/room_controller.dart';
import 'create_room_sheet.dart';
import 'join_room_sheet.dart';

class RoomHubScreen extends StatelessWidget {
  const RoomHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final roomCtrl = context.watch<RoomController>();
    final userName = auth.user?.name.split(' ').first ?? 'there';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Your rooms'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              roomCtrl.reset();
              await auth.logout();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: RefreshIndicator(
              onRefresh: () => roomCtrl.loadRooms(autoSelectLast: false),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                children: [
                  Text(
                    'Hi, $userName',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 26),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Choose a room to open its live ledger, or set up a new one.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  if (roomCtrl.error != null) ...[
                    ErrorBanner(message: roomCtrl.error!),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Create room',
                          icon: Icons.add_rounded,
                          onPressed: () => CreateRoomSheet.show(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          label: 'Join room',
                          icon: Icons.vpn_key_outlined,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => JoinRoomSheet.show(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (roomCtrl.isLoading)
                    const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (roomCtrl.rooms.isEmpty)
                    SectionCard(
                      child: EmptyState(
                        icon: Icons.meeting_room_outlined,
                        title: 'No rooms yet',
                        message:
                            'Create a room if you manage rent and bills, or join with the invite code your Manager shares.',
                        actionLabel: 'Create your first room',
                        onAction: () => CreateRoomSheet.show(context),
                      ),
                    )
                  else
                    ...roomCtrl.rooms.map(
                      (room) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SectionCard(
                          onTap: () => roomCtrl.selectRoom(room.roomId),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.home_work_outlined,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            room.name,
                                            style: const TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        room.isManager
                                            ? StatusPill.brand('MANAGER')
                                            : StatusPill.neutral('MEMBER'),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'Rent ${Money.formatPaise(room.monthlyRentPaise)} · Due day ${room.rentDueDay}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
