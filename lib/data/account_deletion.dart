import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/data/doc_store.dart';

/// The per-user collections under `users/<uid>`.
const _userCollections = [
  firebaseSessions,
  firebaseActivities,
  firebaseLocations,
  firebaseNotifications,
];

/// Deletes everything stored for [uid] under `users/<uid>`: sessions, the
/// user's own activities and locations, notifications and the user document.
///
/// Reads from the server, so it fails right away when offline instead of
/// leaving documents behind that only the local cache didn't know about.
/// Shared content (public activities and locations, submissions for review)
/// is not touched.
Future<void> deleteUserData(String uid) async {
  for (final name in _userCollections) {
    final collection = backend.collection('$firebaseUsers/$uid/$name');
    final docs = await collection.getAll(source: ReadSource.server);
    await collection.deleteAll(docs.map((doc) => doc.id));
  }
  await backend.collection(firebaseUsers).delete(uid);
}
