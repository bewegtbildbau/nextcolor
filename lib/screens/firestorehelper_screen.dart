import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_sessions.dart';

import 'package:provider/provider.dart';

class FireStoreHelper extends StatefulWidget {
  const FireStoreHelper({super.key});

  @override
  State<FireStoreHelper> createState() => _FireStoreHelperState();
}

class _FireStoreHelperState extends State<FireStoreHelper> {
  late Future<bool> sessionsLoaded;

  Future<void> copyLocations(BuildContext context) async {
    context.read<LocationPresets>().addLocationsFB();
  }

  Future<void> copyActivities(BuildContext context) async {
    context.read<ActivityPresets>().addActivitiesFB(true);
    context.read<ActivityPresets>().addActivitiesFB(false);
  }

  Future<void> copySessions(BuildContext context) async {
    context.read<Sessions>().addSessionsFB();
  }

  loadFromFB(BuildContext context) {
    if (context.read<AppUser>().initialized) {
      context.read<Sessions>().getSessionsFB();
      context.read<ActivityPresets>().getActivitiesFB();
      context.read<LocationPresets>().getLocationsFB();
    } else {
      log("user not initialized");
    }
  }

  clearCache() async {
    await FirebaseFirestore.instance.terminate();
    await FirebaseFirestore.instance.clearPersistence();
  }

  wipeMemory() async {
    context.read<Sessions>().deleteSessionsInMemory();
    context.read<LocationPresets>().deleteLocationsInMemory();
    context.read<ActivityPresets>().deleteActivitiesInMemory();
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text("Settings"),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () {
                copyLocations(context);
                copyActivities(context);
                copySessions(context);
              },
              label: const Text("add everything from memory to FB"),
            ),
            const Divider(),
            FilledButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () {
                copyLocations(context);
              },
              label: const Text("add all locations from memory to FB"),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () {
                copyActivities(context);
              },
              label: const Text("add all activities from memory to FB"),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () {
                copySessions(context);
              },
              label: const Text("add all sessions from memory to FB"),
            ),
            const Divider(),
            FilledButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () {
                loadFromFB(context);
              },
              label: const Text("load everything from FB to memory"),
            ),
            const Divider(),
            FilledButton.icon(
              icon: const Icon(Icons.delete_rounded),
              onPressed: () {
                clearCache();
              },
              label: const Text("clear firestore cache"),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.delete_rounded),
              onPressed: () {
                wipeMemory();
              },
              label: const Text("wipe memory"),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pop(context);
        },
        label: Text((() {
          return "back";
        })()),
        icon: const Icon(Icons.save),
      ),
    );
  }
}
