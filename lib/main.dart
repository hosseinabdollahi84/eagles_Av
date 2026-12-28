import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'app/palette.dart';
import 'app/services.dart';
import 'app/theme.dart';
import 'pages/home_page.dart';
import 'services/settings_service.dart';

// Hossein Abdollahi
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await registerServices();
  runApp(const EaglesApp());
}

class EaglesApp extends StatelessWidget {
  const EaglesApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsService>();
    return Obx(
      () => GetMaterialApp(
        title: 'Eagles AV',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Palette.light, Brightness.light),
        darkTheme: buildTheme(Palette.dark, Brightness.dark),
        themeMode: settings.isDark.value ? ThemeMode.dark : ThemeMode.light,
        defaultTransition: Transition.fadeIn,
        transitionDuration: const Duration(milliseconds: 220),
        home: const HomePage(),
      ),
    );
  }
}
