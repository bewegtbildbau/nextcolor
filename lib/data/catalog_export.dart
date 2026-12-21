import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:share_plus/share_plus.dart';

import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/data/local_backend.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_location.dart';

/// Writes the shared activities and locations of the current (Firebase)
/// backend as catalog files for local mode and opens the share sheet. Replace
/// `assets/catalog/*.json` with the shared files to update the catalog.
///
/// Documents go through the models, so only fields the app knows are kept.
Future<void> exportCatalog() async {
  final directory = await getTemporaryDirectory();

  final activities = await backend
      .collection(firebasePublicActivities)
      .getAll(source: ReadSource.server);
  final locations = await backend
      .collection(firebasePublicLocations)
      .getAll(source: ReadSource.server);

  final activitiesFile = File('${directory.path}/public_activities.json');
  await activitiesFile.writeAsString(encodeDocs({
    for (final doc in activities)
      doc.id: Activity.fromJsonFB(doc.data, importID: doc.id)
          .toJsonFB(saveAsPreset: true, updateTimeStamp: false)
        ..remove(jsonID),
  }, pretty: true));

  final locationsFile = File('${directory.path}/public_locations.json');
  await locationsFile.writeAsString(encodeDocs({
    for (final doc in locations)
      doc.id: Location.fromJsonFB(doc.data, importID: doc.id)
          .toJsonFB(updateTimeStamp: false)
        ..remove(jsonID),
  }, pretty: true));

  await Share.shareXFiles(
      [XFile(activitiesFile.path), XFile(locationsFile.path)],
      text: 'Catalog for $catalogActivitiesAsset and $catalogLocationsAsset');
}
