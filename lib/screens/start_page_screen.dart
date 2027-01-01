import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:nextcolor/config/app_config.dart';
import 'package:nextcolor/config/app_mode.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/providers/provider_activities.dart' hide logger;
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/screens/firestorehelper_screen.dart';
import 'package:nextcolor/screens/session_screen.dart';
import 'package:nextcolor/screens/admin_tools_screen.dart';
import 'package:nextcolor/screens/user_profile_screen.dart';
import 'package:nextcolor/screens/grade_conversion_screen.dart';
import 'package:nextcolor/screens/notifications_screen.dart';
import 'package:nextcolor/screens/onboarding_screen.dart';
import 'package:nextcolor/providers/provider_notifications.dart' hide logger;
import 'package:nextcolor/providers/provider_events.dart' hide logger;
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/widgets/logo_widget.dart';

import 'package:provider/provider.dart';

import 'package:nextcolor/providers/provider_appdata.dart';

import 'package:nextcolor/screens/stats/stats_screen.dart';
import 'package:nextcolor/screens/sessions_screen.dart';
import 'package:nextcolor/screens/location_list_screen.dart';
import 'package:nextcolor/screens/activity_list_screen.dart';
import 'package:nextcolor/screens/admin_events_screen.dart';
import 'package:nextcolor/screens/import_activity_screen.dart';
import 'package:nextcolor/screens/bulk_import_screen.dart';
import 'package:nextcolor/models/core_importedactivity.dart';
import 'package:nextcolor/utils/file_helper.dart';
import 'package:nextcolor/utils/fit_parser.dart';

class StartPageScreen extends StatefulWidget {
  const StartPageScreen({super.key});

  @override
  State<StartPageScreen> createState() => _StartPageScreenState();
}

class _StartPageScreenState extends State<StartPageScreen> {
  bool _hasCheckedOnboarding = false;

  GlobalKey<SessionScreenController> _sessionScreenKey =
      GlobalKey<SessionScreenController>();
  int _sessionIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newIndex = context.watch<AppData>().sessionIndex;
    if (newIndex != _sessionIndex) {
      _sessionIndex = newIndex;
      _sessionScreenKey = GlobalKey<SessionScreenController>();
    }
  }

  final navigationScreens = ['Add', 'Sessions', 'Stats'];

  final navigationScreenIcons = [
    const Icon(Icons.add),
    const Icon(Icons.history_rounded),
    const Icon(Icons.insert_chart),
  ];

  Widget bottomNavigationUI(BuildContext context) {
    var navigationItems = <NavigationDestination>[];

    for (var i = 0; i < navigationScreens.length; i++) {
      navigationItems.add(
        NavigationDestination(
          icon: navigationScreenIcons[i],
          label: navigationScreens[i],
        ),
      );
    }

    return NavigationBar(
      destinations: navigationItems,
      selectedIndex: context.watch<AppData>().navigationBarIndex,
      onDestinationSelected: (int index) async {
        if (index == 0 && context.read<AppData>().navigationBarIndex == 0) {
          final inEditMode =
              _sessionScreenKey.currentState?.session.editMode ?? false;
          if (inEditMode) {
            await alertDialogOKCancel(context, "Clear Session?",
                "Do you want to clear the current session and start a new one?",
                () {
              context.read<AppData>().resetSession();
            });
          } else {
            context.read<AppData>().resetSession();
          }
        } else {
          context.read<AppData>().setNavigationBarIndex(index);
          if (index == 0) {
            if (_sessionScreenKey.currentState != null) {
              if (!_sessionScreenKey.currentState!.session.editMode) {
                context.read<AppData>().resetSession();
              }
            }
          }
        }
      },
    );
  }

  Widget navigationScreenStack(BuildContext context) {
    return IndexedStack(
      index: context.watch<AppData>().navigationBarIndex,
      children: [
        SessionScreen(
          key: _sessionScreenKey,
        ),
        const SessionsScreen(),
        const StatScreen(),
      ],
    );
  }

  Future<void> _importFit(BuildContext context) async {
    final files = await pickFitFiles();
    if (files.isEmpty || !context.mounted) return;

    if (files.length > 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BulkImportScreen(files)),
      );
      return;
    }

    ImportedActivity imported;
    try {
      imported = parseFit(files.first.bytes);
    } on FitParseException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read FIT file.')));
      }
      return;
    }

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ImportActivityScreen(imported)),
    );
  }

  Widget drawerSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
      ),
    );
  }

  ListTile drawerScreenTile(
      BuildContext context, Widget icon, String title, WidgetBuilder builder) {
    return ListTile(
      leading: icon,
      title: Text(title),
      onTap: () {
        Navigator.pop(context);
        Navigator.push(context, MaterialPageRoute(builder: builder));
      },
    );
  }

  Future<void> _exportData(BuildContext context) async {
    await context.read<Sessions>().writeToFile();
    if (context.mounted) {
      await context.read<LocationPresets>().writeToFile();
    }
    if (context.mounted) {
      await context.read<ActivityPresets>().writeUserToFile();
    }
    if (context.mounted) {
      await shareJsonFiles();
    }
  }

  /// Imports files written by [_exportData] (sessions.json, activities.json,
  /// locations.json) into the current mode. Entries that already exist are
  /// skipped, so importing the same files twice is harmless.
  Future<void> _importData(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final sessions = context.read<Sessions>();
    final activities = context.read<ActivityPresets>();
    final locations = context.read<LocationPresets>();

    final filePaths = await loadJsonFiles();
    if (filePaths.isEmpty) return;

    int sessionCount = 0, activityCount = 0, locationCount = 0;
    final ignored = <String>[];
    for (final filePath in filePaths) {
      final name = filePath.split('/').last.toLowerCase();
      if (name.contains(fileSessions)) {
        sessionCount += await sessions.readFileToFB(filepath: filePath);
      } else if (name.contains(fileActivities)) {
        activityCount += await activities.readUserFileToFB(filepath: filePath);
      } else if (name.contains(fileLocations)) {
        locationCount += await locations.readFileToFB(filepath: filePath);
      } else {
        ignored.add(filePath.split('/').last);
      }
    }

    var message = "Imported $sessionCount sessions, $activityCount activities "
        "and $locationCount locations.";
    if (ignored.isNotEmpty) {
      message += "\nNot recognised: ${ignored.join(', ')}";
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Drawer buildDrawer(BuildContext context) {
    final appUser = context.read<AppUser>();
    final appData = context.read<AppData>();
    final linkStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        decoration: TextDecoration.underline);

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const NextColorLogoInline(animate: false),
                const SizedBox(height: 8),
                Text(appUser.name,
                    style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          if (accountMode) ...[
            Consumer<NotificationsProvider>(
              builder: (context, notifications, _) => drawerScreenTile(
                context,
                Badge(
                  isLabelVisible: notifications.unreadCount > 0,
                  label: Text('${notifications.unreadCount}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                'Notifications',
                (_) => const NotificationsScreen(),
              ),
            ),
            const Divider(),
          ] else if (useFirebase) ...[
            ListTile(
              leading: const Icon(Icons.login_rounded),
              title: const Text('Sign in or create account'),
              subtitle: const Text('Sync and share your data'),
              onTap: () {
                Navigator.pop(context);
                switchMode(context, localOnly: false);
              },
            ),
            const Divider(),
          ],
          drawerSectionHeader(context, 'Tools'),
          drawerScreenTile(context, const Icon(Icons.swap_horiz),
              'Grade conversion', (_) => const GradeConversionScreen()),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Import .fit files'),
            onTap: () {
              Navigator.pop(context);
              _importFit(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Export your data'),
            onTap: () {
              Navigator.pop(context);
              _exportData(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_rounded),
            title: const Text('Import your data'),
            onTap: () {
              Navigator.pop(context);
              _importData(context);
            },
          ),
          const Divider(),
          if (accountMode) ...[
            drawerSectionHeader(context, 'Privacy'),
            StatefulBuilder(
              builder: (context, setTileState) => SwitchListTile(
                secondary: const Icon(Icons.bug_report_outlined),
                title: const Text('Send crash reports'),
                value: crashReportsChoice == true,
                onChanged: (allowed) async {
                  await setCrashReportsChoice(allowed);
                  if (context.mounted) setTileState(() {});
                },
              ),
            ),
            const Divider(),
          ],
          drawerSectionHeader(context, 'Help & feedback'),
          drawerScreenTile(context, const Icon(Icons.help_outline_rounded),
              'App tour', (_) => const OnboardingScreen()),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('Send feedback'),
            onTap: () {
              launchUrl(Uri.parse(
                  'mailto:feedback@nextcolor.app?subject=Nextcolor%20Feedback'));
            },
          ),
          ListTile(
            leading: const Icon(Icons.star_outline),
            title: const Text('Rate the app'),
            onTap: () async {
              final inAppReview = InAppReview.instance;
              if (await inAppReview.isAvailable()) {
                inAppReview.requestReview();
              } else {
                inAppReview.openStoreListing(
                    appStoreId: 'app.nextcolor.nextcolor');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.newspaper_outlined),
            title: const Text('Newsletter'),
            onTap: () {
              launchUrl(Uri.parse(
                  'https://8b521a94.sibforms.com/serve/MUIFACyughiRKgD8qsYQg-IofD1liuKXSFF1SB-GfKzSdZ98P9lQJ0Od0pZQEPsthfemvS42TXnBBELhbVK3T-REjrVZQSxJ_hlsMYtpFinpWYHUdhemifjclJo92tp6FAmL1QcMu4h49a7ycF_94lnBWaizZ6wwp_F9rr9ARwt1uQVqgDhccHTmpI1-VQslmD0yzolXtlJEsu7YCQ=='));
            },
          ),
          if (appUser.isAdmin()) ...[
            const Divider(),
            Consumer<EventsProvider>(
              builder: (context, events, _) => ExpansionTile(
                initiallyExpanded: true,
                shape: const Border(),
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Admin'),
                childrenPadding: const EdgeInsets.only(left: 16),
                children: [
                  drawerScreenTile(
                    context,
                    Badge(
                      isLabelVisible: events.events.isNotEmpty,
                      label: Text('${events.events.length}'),
                      backgroundColor: Colors.blue,
                      child: const Icon(Icons.newspaper_rounded),
                    ),
                    'Events',
                    (_) => const AdminEventsScreen(),
                  ),
                  drawerScreenTile(context, const Icon(Icons.list),
                      'Activities', (_) => const ActivityScreen()),
                  drawerScreenTile(context, const Icon(Icons.location_pin),
                      'Locations', (_) => const LocationListScreen()),
                  drawerScreenTile(
                      context,
                      const Icon(Icons.local_fire_department_rounded),
                      'FireStore',
                      (_) => const FireStoreHelper()),
                  drawerScreenTile(context, const Icon(Icons.build_outlined),
                      'Admin tools', (_) => const AdminToolsScreen()),
                ],
              ),
            ),
          ],
          if (accountMode) ...[
            const Divider(),
            const SignOutButton(),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${appData.appName} ${appData.version}+${appData.buildNumber} (beta)",
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  children: [
                    for (final (label, url) in [
                      ('Privacy', 'https://nextcolor.app/privacy-policy.html'),
                      ('Terms', 'https://nextcolor.app/terms-of-service.html'),
                      ('Impressum', 'https://nextcolor.app/impressum.html'),
                      (
                        'Data from OpenStreetMap',
                        'https://www.openstreetmap.org/copyright'
                      ),
                    ])
                      InkWell(
                        onTap: () => launchUrl(Uri.parse(url)),
                        child: Text(label, style: linkStyle),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    context.read<AppUser>().init();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppUser>(
      builder: (context, consumerUser, child) {
        if (context.read<AppUser>().initialized) {
          final loading = context.watch<Sessions>().dataLoading ||
              context.watch<LocationPresets>().dataLoading ||
              context.watch<ActivityPresets>().dataLoading;
          if (loading) {
            logger.d("loading data ...");
            return const Scaffold(
              body: Center(
                child: NextColorLoader(size: 30, label: "Loading your data..."),
              ),
            );
          }
          logger.d("show UI");
          if (!_hasCheckedOnboarding &&
              context.read<AppUser>().onboardingLoaded &&
              !context.read<AppUser>().hasSeenOnboarding) {
            _hasCheckedOnboarding = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const OnboardingScreen()),
              );
            });
          }
          return Scaffold(
            appBar: AppBar(
              centerTitle: true,
              title: const NextColorLogoInline(animate: false),
              leading: Builder(builder: (context) {
                return Consumer2<NotificationsProvider, EventsProvider>(
                  builder: (context, notifications, events, _) {
                    final isAdmin = context.read<AppUser>().isAdmin();
                    return Badge(
                      isLabelVisible: notifications.unreadCount > 0,
                      label: Text('${notifications.unreadCount}'),
                      backgroundColor: Colors.red,
                      offset: const Offset(4, 4),
                      child: Badge(
                        isLabelVisible: isAdmin && events.events.isNotEmpty,
                        label: Text('${events.events.length}'),
                        backgroundColor: Colors.blue,
                        offset: const Offset(-4, 4),
                        child: IconButton(
                          icon: const Icon(Icons.menu),
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                    );
                  },
                );
              }),
              actions: [
                if (accountMode)
                  IconButton(
                    icon: (context.read<AppUser>().isAdmin()
                        ? const Icon(publicIcon)
                        : const Icon(userIcon)),
                    onPressed: () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const UserProfileScreen()));
                    },
                  ),
                const SizedBox(width: 10),
              ],
            ),
            body: navigationScreenStack(context), // Changed this line
            bottomNavigationBar: bottomNavigationUI(context),
            drawer: buildDrawer(context),
          );
        }
        return const Scaffold(
          body: Center(
            child: NextColorLoader(size: 30, label: "Signing you in..."),
          ),
        );
      },
    );
  }
}
