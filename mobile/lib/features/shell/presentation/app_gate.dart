import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../auth/presentation/login_screen.dart';
import '../../auth/state/auth_controller.dart';
import '../../rooms/presentation/room_hub_screen.dart';
import '../../rooms/state/room_controller.dart';
import 'home_shell.dart';

class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  String? _loadedForUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthController>();
    final roomCtrl = context.read<RoomController>();
    if (auth.status == AuthStatus.authenticated && auth.user != null) {
      if (_loadedForUserId != auth.user!.id) {
        _loadedForUserId = auth.user!.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) roomCtrl.loadRooms();
        });
      }
    } else if (auth.status == AuthStatus.unauthenticated && _loadedForUserId != null) {
      _loadedForUserId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final roomCtrl = context.watch<RoomController>();

    if (auth.status == AuthStatus.checking) {
      return const Scaffold(
        backgroundColor: AppColors.canvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(size: 62),
              SizedBox(height: 18),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
              ),
            ],
          ),
        ),
      );
    }

    if (auth.status == AuthStatus.unauthenticated) {
      return const LoginScreen();
    }

    if (roomCtrl.activeRoom != null) {
      return const HomeShell();
    }

    return const RoomHubScreen();
  }
}
