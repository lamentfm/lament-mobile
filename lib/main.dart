import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/config.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'providers/theme_provider.dart';
import 'screens/main/main_wrapper.dart';
import 'screens/splash_screen.dart';
import 'widgets/cover.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // .env tidak lagi dibundel ke APK. models/track.dart masih membaca LAMENT_CDN_URL lewat dotenv,
  // jadi isi dari config build.
  dotenv.loadFromString(envString: 'LAMENT_CDN_URL=$cdnUrl');

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: const LamentMobileApp(),
    ),
  );
}

class LamentMobileApp extends StatelessWidget {
  const LamentMobileApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          title: 'Lament',
          debugShowCheckedModeBanner: false,
          themeMode: themeProvider.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          builder: (_, child) => TrackTheme(child: child!),
          home: const LamentSplash(child: MainWrapper()),
        );
      },
    );
  }
}
