import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const DesktopApp());
}

class DesktopApp extends StatelessWidget {
  const DesktopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'DefPresenter',
      home: Scaffold(body: Center(child: Text('DefPresenter'))),
    );
  }
}
