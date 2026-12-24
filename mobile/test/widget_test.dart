import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:room_manager/core/network/api_client.dart';
import 'package:room_manager/core/storage/token_storage.dart';
import 'package:room_manager/core/theme/app_theme.dart';
import 'package:room_manager/features/auth/data/auth_repository.dart';
import 'package:room_manager/features/auth/presentation/login_screen.dart';
import 'package:room_manager/features/auth/state/auth_controller.dart';

void main() {
  testWidgets('LoginScreen validates empty email and password', (tester) async {
    final storage = TokenStorage();
    final apiClient = ApiClient(tokenStorage: storage);
    final authRepo = AuthRepository(apiClient: apiClient, tokenStorage: storage);
    final authCtrl = AuthController(authRepository: authRepo, tokenStorage: storage);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthController>.value(
        value: authCtrl,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });
}
