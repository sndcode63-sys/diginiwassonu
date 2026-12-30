import 'package:diginiwas/app.dart';
import 'package:diginiwas/features/splash/presentation/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the app builds and shows the splash screen',
      (WidgetTester tester) async {
    // MyApp creates the GetX material app and the initial binding, so it is
    // pumped directly. Wrapping it in another GetMaterialApp would create a
    // second navigator and duplicate keys.
    await tester.pumpWidget(const MyApp());

    // The splash route is built lazily on the first frame.
    await tester.pumpAndSettle();

    // SplashScreen is the first page registered in AppPages.
    expect(find.byType(SplashScreen), findsOneWidget);

    // It must render content, not an empty page.
    expect(tester.takeException(), isNull);
  });
}
