import 'package:defpresenter_desktop/src/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('se la libreria non si apre lo dice', (tester) async {
    await tester.pumpWidget(
      const StartupError(
        message: 'Il file è rovinato',
        path: r'C:\libreria.db',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Non riesco ad aprire la libreria'), findsOneWidget);
    expect(find.text('Il file è rovinato'), findsOneWidget);
    expect(find.text(r'C:\libreria.db'), findsOneWidget);
  });
}
