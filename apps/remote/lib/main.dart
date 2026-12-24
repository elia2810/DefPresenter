import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const RemoteApp());
}

class RemoteApp extends StatelessWidget {
  const RemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'DefPresenter',
      home: Scaffold(body: Center(child: Text('DefPresenter'))),
    );
  }
}
