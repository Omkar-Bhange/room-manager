import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/upload_service.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/state/auth_controller.dart';
import 'features/ledger/data/ledger_repository.dart';
import 'features/ledger/data/room_life_repository.dart';
import 'features/ledger/state/ledger_controller.dart';
import 'features/opening_balances/data/opening_balance_repository.dart';
import 'features/rooms/data/room_repository.dart';
import 'features/rooms/state/room_controller.dart';
import 'features/shell/presentation/app_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorage();
  late final AuthController authController;
  final apiClient = ApiClient(
    tokenStorage: tokenStorage,
    onSessionExpired: () => authController.handleSessionExpired(),
  );

  final pushService = PushNotificationService(apiClient: apiClient);
  await pushService.initialize();

  final uploadService = UploadService(apiClient: apiClient);
  final authRepository = AuthRepository(apiClient: apiClient, tokenStorage: tokenStorage);
  final roomRepository = RoomRepository(apiClient: apiClient);
  final openingBalanceRepository = OpeningBalanceRepository(apiClient: apiClient);
  final ledgerRepository = LedgerRepository(apiClient: apiClient);
  final roomLifeRepository = RoomLifeRepository(api: apiClient);

  authController = AuthController(
    authRepository: authRepository,
    tokenStorage: tokenStorage,
    pushService: pushService,
  )..bootstrap();

  final roomController = RoomController(
    roomRepository: roomRepository,
    tokenStorage: tokenStorage,
  );
  final ledgerController = LedgerController(
    repo: ledgerRepository,
    roomLifeRepo: roomLifeRepository,
  );

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        Provider<TokenStorage>.value(value: tokenStorage),
        Provider<UploadService>.value(value: uploadService),
        Provider<PushNotificationService>.value(value: pushService),
        Provider<AuthRepository>.value(value: authRepository),
        Provider<RoomRepository>.value(value: roomRepository),
        Provider<OpeningBalanceRepository>.value(value: openingBalanceRepository),
        Provider<LedgerRepository>.value(value: ledgerRepository),
        Provider<RoomLifeRepository>.value(value: roomLifeRepository),
        ChangeNotifierProvider<AuthController>.value(value: authController),
        ChangeNotifierProvider<RoomController>.value(value: roomController),
        ChangeNotifierProvider<LedgerController>.value(value: ledgerController),
      ],
      child: const RoomManagerApp(),
    ),
  );
}

class RoomManagerApp extends StatelessWidget {
  const RoomManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AppGate(),
    );
  }
}
