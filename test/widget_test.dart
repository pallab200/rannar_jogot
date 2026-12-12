import 'package:flutter_test/flutter_test.dart';
import 'package:rannar_jogot/main.dart';

void main() {
  testWidgets('App launches', (WidgetTester tester) async {
    await tester.pumpWidget(const RannarJogotApp());
    await tester.pump(); // trigger postFrameCallback
    await tester.pump(
      const Duration(seconds: 3),
    ); // allow splash delay to complete
    expect(find.text('Rannar Jogot'), findsOneWidget);
  });
}
