import 'package:flutter_test/flutter_test.dart';

import 'package:smart_fridge/main.dart';

void main() {
  testWidgets('SmartFridgeApp renders inventory screen title', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SmartFridgeApp());

    // Verify that app bar title 'Мой Холодильник' is present.
    expect(find.text('Мой Холодильник'), findsOneWidget);
  });
}
