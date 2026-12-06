import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'player.dart';
import 'shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'dev.musicplayer.aurora_player.audio',
    androidNotificationChannelName: 'Воспроизведение',
    androidNotificationOngoing: true,
  );
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: C.clear,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.clear,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  ));

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => LibraryController()..load()),
      ChangeNotifierProvider(create: (_) => PlayerController()),
    ],
    child: const AuroraApp(),
  ));
}

class AuroraApp extends StatelessWidget {
  const AuroraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoApp(
      title: 'Аврора',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      scrollBehavior: CupertinoScrollBehavior(), // «резиновая» прокрутка как на iOS
      home: HomeShell(),
    );
  }
}
