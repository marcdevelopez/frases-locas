import 'package:flutter_test/flutter_test.dart';

import 'package:frases_locas/main.dart';

void main() {
  testWidgets('Frases Locas base screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const FrasesLocasApp());

    expect(find.text('Frases Locas'), findsOneWidget);
    expect(find.text('Cantidad de frases (N)'), findsOneWidget);
    expect(find.text('Generar tanda'), findsOneWidget);
  });
}
