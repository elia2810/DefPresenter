import 'package:defpresenter_remote/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('l\'app si apre', (tester) async {
    await tester.pumpWidget(const RemoteApp());

    expect(find.text('DefPresenter'), findsOneWidget);
  });
}
