import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/firebase_options.dart';
import 'package:nextcolor/data/catalog_export.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/utils/file_helper.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/widgets/logo_widget.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/providers/provider_locations.dart';

/// Developer tools for admins. Reached from the admin section of the drawer.
class AdminToolsScreen extends StatefulWidget {
  const AdminToolsScreen({super.key});

  @override
  State<AdminToolsScreen> createState() => _AdminToolsScreenState();
}

class _AdminToolsScreenState extends State<AdminToolsScreen> {
  bool _resetRunning = false;

  loadFromFB(BuildContext context) async {
    if (context.read<AppUser>().initialized) {
      await context.read<Sessions>().getSessionsFB();
      if (context.mounted) {
        await context.read<ActivityPresets>().getActivitiesFB();
        if (context.mounted) {
          await context.read<LocationPresets>().getLocationsFB();
        }
      }
    } else {
      log("user not initialized");
    }
  }

  clearCache() async {
    await FirebaseFirestore.instance.terminate();
    await FirebaseFirestore.instance.clearPersistence();
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  }

  wipeMemory() async {
    context.read<Sessions>().deleteSessionsInMemory();
    context.read<LocationPresets>().deleteLocationsInMemory();
    context.read<ActivityPresets>().deleteActivitiesInMemory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text("Admin tools"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => const Dialog(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: NextColorLogo(size: 200, animate: true),
                        ),
                      ),
                    );
                  },
                  label: const Text("Preview logo (animated)"),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.image_outlined),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => const Dialog(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: NextColorLogo(size: 360, animate: false),
                        ),
                      ),
                    );
                  },
                  label: const Text("Preview logo (static)"),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.inventory_2_outlined),
                  onPressed: () => exportCatalog(),
                  label: const Text("Export catalog for local mode"),
                ),
                const Divider(),
                Text("${context.read<Sessions>().length()} sessions in memory"),
                Text(
                    "${context.read<LocationPresets>().length()} locations in memory"),
                Text(
                    "${context.read<ActivityPresets>().length(false)} activities in memory"),
                const Divider(),
                FilledButton.icon(
                  icon: const Icon(Icons.folder),
                  onPressed: () {
                    context.read<Sessions>().readFileToFB();
                    context.read<LocationPresets>().readFileToFB();
                    context.read<ActivityPresets>().readUserFileToFB();
                  },
                  label: const Text("import from app folder"),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.save),
                  onPressed: () async {
                    await context.read<Sessions>().writeToFile();
                    if (context.mounted) {
                      await context.read<LocationPresets>().writeToFile();
                    }
                    if (context.mounted) {
                      await context.read<ActivityPresets>().writeUserToFile();
                    }
                  },
                  label: const Text("write to app folder"),
                ),
                const Divider(),
                FilledButton.icon(
                  icon: const Icon(Icons.import_export),
                  onPressed: () async {
                    List<String> filePaths = await loadJsonFiles();
                    if (context.mounted) {
                      for (String filePath in filePaths) {
                        if (filePath.split('/').last.contains(fileSessions)) {
                          log("load session file: $filePath");
                          context
                              .read<Sessions>()
                              .readFileToFB(filepath: filePath);
                        }
                        if (filePath.split('/').last.contains(fileActivities)) {
                          log("load activities file: $filePath");
                          context
                              .read<ActivityPresets>()
                              .readUserFileToFB(filepath: filePath);
                        }
                        if (filePath.split('/').last.contains(fileLocations)) {
                          log("load locations file: $filePath");
                          context
                              .read<LocationPresets>()
                              .readFileToFB(filepath: filePath);
                        }
                      }
                    }
                  },
                  label: const Text("import data"),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.cleaning_services),
                  onPressed: () {
                    String result = "";
                    log("User Activities");
                    result +=
                        "User Activities:\n${checkForDuplicates(context.read<ActivityPresets>().userActivities)}\n\n";
                    log("Public Activities");
                    result +=
                        "Public Activities:\n${checkForDuplicates(context.read<ActivityPresets>().publicActivities)}\n\n";
                    log("User Sessions");
                    result += "User Sessions:\n";
                    for (Session session in context.read<Sessions>().sessions) {
                      String temp = checkForDuplicates(session.activities);
                      if (temp.isNotEmpty) {
                        result += "Session ${session.id}:\n$temp\n";
                      }
                    }
                    showDialog(
                      context: context,
                      builder: (BuildContext context) {
                        return AlertDialog(
                          title: const Text('Duplicate Check Results'),
                          content: SingleChildScrollView(child: Text(result)),
                          actions: <Widget>[
                            TextButton(
                                child: const Text('OK'),
                                onPressed: () => Navigator.of(context).pop()),
                          ],
                        );
                      },
                    );
                  },
                  label: const Text("Check for duplicates"),
                ),
                FilledButton.icon(
                  icon: _resetRunning == false
                      ? const Icon(Icons.refresh_rounded)
                      : const NextColorLoader(size: 20, label: "Reloading..."),
                  onPressed: () async {
                    setState(() {
                      _resetRunning = true;
                    });
                    await clearCache();
                    await wipeMemory();
                    if (context.mounted) {
                      await loadFromFB(context);
                    }
                    setState(() {
                      _resetRunning = false;
                    });
                  },
                  label: const Text("clear and reload everything from cloud"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
