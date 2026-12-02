import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'controller.dart';
import 'platform.dart';
import 'store.dart';
import 'views.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PersonalAssistant());
}

Future<WorkspaceController> openWorkspace() async {
  final file = path.join(await getDatabasesPath(), 'personal_assistant.sqlite');
  final store = await SqlStore.open(databaseFactory, file);
  return WorkspaceController(
    store,
    const Pbkdf2Hasher(nativeAndroid: true),
    AndroidReminders(FlutterLocalNotificationsPlugin()),
  );
}

class PersonalAssistant extends StatefulWidget {
  const PersonalAssistant({super.key});
  @override
  State<PersonalAssistant> createState() => _PersonalAssistantState();
}

class _PersonalAssistantState extends State<PersonalAssistant> {
  late Future<WorkspaceController> workspace = openWorkspace();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Personal Assistant',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff11685b)),
      scaffoldBackgroundColor: const Color(0xfff7f9f6),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: FutureBuilder<WorkspaceController>(
      future: workspace,
      builder: (context, snapshot) {
        final controller = snapshot.data;
        if (controller != null) return Home(controller: controller);
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not open your local workspace.'),
                      FilledButton(
                        onPressed: () =>
                            setState(() => workspace = openWorkspace()),
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                : const CircularProgressIndicator(
                    semanticsLabel: 'Opening workspace',
                  ),
          ),
        );
      },
    ),
  );
}
