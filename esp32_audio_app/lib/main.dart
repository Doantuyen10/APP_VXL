import 'package:esp32_audio_app/screens/main_shell_screen.dart';
import 'package:esp32_audio_app/services/media_notification_service.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final mediaHandler = await initMediaServiceSafely();

  runApp(
    Esp32AudioApp(mediaHandler: mediaHandler),
  );
}

class Esp32AudioApp extends StatelessWidget {
  const Esp32AudioApp({
    super.key,
    required this.mediaHandler,
  });

  final SpeakerMediaHandler mediaHandler;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SpeakerController>(
      create: (_) => SpeakerController(mediaHandler: mediaHandler)..initialize(),
      child: MaterialApp(
        title: 'ESP32-C3 Audio',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const MainShellScreen(),
      ),
    );
  }
}
