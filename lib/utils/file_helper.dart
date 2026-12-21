import 'dart:convert';
import 'dart:typed_data';
import 'dart:developer';
import 'package:file_picker/file_picker.dart';

import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:share_plus/share_plus.dart';

import 'package:nextcolor/constants/constants_database.dart';

// File Helper

Future<String> path(String name) async {
  Directory directory = await getApplicationDocumentsDirectory();
  return "${directory.path}/$name.json";
}

Future<Map> read(String name) async {
  try {
    File file = File(name);
    String contents = await file.readAsString();
    return jsonDecode(contents);
  } catch (e) {
    log("error on file reading: $e");
    return {};
  }
}

Future<void> writeJson(Map map, String name) async {
  var encoder = const JsonEncoder.withIndent("    ");
  File file = File(await path(name));

  await file.writeAsString(encoder.convert(map));
}

Future<void> shareJsonFiles() async {
  Share.shareXFiles([
    XFile(await path(fileSessions)),
    XFile(await path(fileLocations)),
    XFile(await path(fileActivities))
  ], text: 'Files Export');
}

Future<List<String>> loadJsonFiles() async {
  await FilePicker.platform.clearTemporaryFiles();
  FilePickerResult? result =
      await FilePicker.platform.pickFiles(allowMultiple: true);
  if (result != null) {
    List<File> files = result.paths.map((path) => File(path!)).toList();
    List<String> filePaths = [];
    for (var file in files) {
      filePaths.add(file.path);
    }
    return filePaths;
  } else {
    // User canceled the picker
    return [];
  }
}

Future<int> sessionJsonLength({String filepath = ""}) async {
  if (filepath.isEmpty) filepath = await path(fileSessions);
  Map sessions = await read(filepath);
  return sessions.length;
}

/// A picked file's name and raw contents.
typedef PickedFileData = ({String name, Uint8List bytes});

/// Lets the user pick one or more files and returns those with a `.fit`
/// extension. Returns an empty list when the picker is cancelled.
Future<List<PickedFileData>> pickFitFiles() async {
  await FilePicker.platform.clearTemporaryFiles();
  FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.any,
    allowMultiple: true,
    withData: true,
  );
  if (result == null) return [];
  final files = <PickedFileData>[];
  for (final picked in result.files) {
    if (picked.extension?.toLowerCase() != 'fit') {
      log("picked file is not a .fit: ${picked.name}");
      continue;
    }
    final bytes = picked.bytes ??
        (picked.path != null ? await File(picked.path!).readAsBytes() : null);
    if (bytes != null) files.add((name: picked.name, bytes: bytes));
  }
  return files;
}
