import 'package:cmrg_data_collect/features/splash/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows CMRG identity and completes its animation under 1.5s', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(onAnimationComplete: () => completed = true),
      ),
    );

    expect(find.text('CMRG Data Collect'), findsOneWidget);
    expect(find.text('Afolabi Oluwadamilare Simeon & Team'), findsOneWidget);
    expect(find.text('CEO of SimeonJRStudios'), findsOneWidget);
    expect(find.text('RC37852'), findsOneWidget);
    expect(find.text('Initializing offline vault...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1250));
    expect(completed, isTrue);
  });
}
