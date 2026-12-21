import 'package:flutter/services.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

import 'package:nextcolor/utils/helper.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/screens/auth_screen.dart';
import 'package:provider/provider.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';

import 'constants/constants_design.dart';
import 'constants/constants_general.dart';

import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/providers/provider_events.dart';
import 'package:nextcolor/config/app_mode.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final GoogleMapsFlutterPlatform mapsImplementation =
      GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
    try {
      await mapsImplementation
          .initializeWithRenderer(AndroidMapRenderer.latest);
    } catch (_) {
      // Renderer already initialized (e.g. on hot restart) — safe to ignore.
    }
  }

  await selectBackendFromSavedMode();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  runApp(const RestartableApp(child: NxtclrApp()));
}

class NxtclrApp extends StatelessWidget {
  const NxtclrApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData lightTheme = FlexThemeData.light(
      useMaterial3: true,
      scheme: FlexScheme.brandBlue,
    );

    final ThemeData darkTheme = FlexThemeData.dark(
      useMaterial3: true,
      scheme: FlexScheme.brandBlue,
    );

    final FilledButtonThemeData buttonTheme = FilledButtonThemeData(
      style: ButtonStyle(
        padding: WidgetStateProperty.all(const EdgeInsets.fromLTRB(5, 0, 5, 0)),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );

    const CardThemeData cardTheme = CardThemeData(color: Colors.white12);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AppData()),
        ChangeNotifierProvider(create: (context) => AppUser()),
        ChangeNotifierProxyProvider<AppUser, Sessions>(
            create: (_) => Sessions(),
            update: (_, appUser, sessions) => sessions!..updateUser(appUser)),
        ChangeNotifierProxyProvider<AppUser, LocationPresets>(
            create: (_) => LocationPresets(),
            update: (_, appUser, locationPresets) =>
                locationPresets!..updateUser(appUser)),
        ChangeNotifierProxyProvider<AppUser, ActivityPresets>(
            create: (_) => ActivityPresets(),
            update: (_, appUser, activityPreset) =>
                activityPreset!..updateUser(appUser)),
        ChangeNotifierProxyProvider<AppUser, NotificationsProvider>(
            create: (_) => NotificationsProvider(),
            update: (_, appUser, notifications) =>
                notifications!..updateUser(appUser)),
        ChangeNotifierProxyProvider<AppUser, EventsProvider>(
            create: (_) => EventsProvider(),
            update: (_, appUser, events) => events!..updateUser(appUser)),
      ],
      child: MaterialApp(
        scaffoldMessengerKey: rootMessengerKey,
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: lightTheme.copyWith(
          filledButtonTheme: buttonTheme,
          scrollbarTheme: ScrollbarThemeData(
            thumbColor:
                WidgetStateProperty.all(designPrimaryLight), // custom override
          ),
        ),
        darkTheme: darkTheme.copyWith(
          filledButtonTheme: buttonTheme,
          cardTheme: cardTheme,
          scrollbarTheme: ScrollbarThemeData(
            thumbColor:
                WidgetStateProperty.all(designPrimaryDark), // custom override
          ),
        ),
        themeMode: ThemeMode.system,

        // theme: ThemeData(
        //     useMaterial3: true,
        //     colorScheme: ColorScheme.fromSeed(
        //       seedColor: Colors.,
        //       brightness: Brightness.dark,
        //     ),
        //     filledButtonTheme: FilledButtonThemeData(
        //         style: ButtonStyle(
        //       //minimumSize: MaterialStatePropertyAll<Size>(Size(16, 36)),
        //       //backgroundColor: MaterialStatePropertyAll<Color>(Colors.grey),
        //       padding:
        //           MaterialStateProperty.all(EdgeInsets.fromLTRB(5, 0, 5, 0)),
        //       shape: MaterialStateProperty.all(
        //         RoundedRectangleBorder(
        //           borderRadius: BorderRadSizedBox(child: AuthScreen())(8),
        //         ),
        //       ),
        //     ))),
        home: const AuthScreen(),
      ),
    );
  }
}
