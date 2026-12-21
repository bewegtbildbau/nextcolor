import 'dart:async';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppData extends ChangeNotifier {
  String appName = "";
  String packageName = "";
  String version = "";
  String buildNumber = "";

  int statsYear = DateTime.now().year;
  String userSourceSelection =
      "all"; // can be "all", "public", "user", "previous"

  int navigationBarIndex = 0;

  int sessionIndex = 0;

  List<String> _pinnedBoulderGyms = [];

  AppData() {
    _initPackageInfo();
  }

  List<String> get pinnedBoulderGyms => _pinnedBoulderGyms;

  void setPinnedBoulderGyms(List<String> gyms) {
    _pinnedBoulderGyms = gyms;
    notifyListeners();
  }

  void togglePinnedBoulderGym(String locationName) {
    if (_pinnedBoulderGyms.contains(locationName)) {
      _pinnedBoulderGyms.remove(locationName);
    } else {
      _pinnedBoulderGyms.add(locationName);
    }
    notifyListeners();
  }

  bool checkPublicUserSelection(bool public) {
    return (userSourceSelection == "all" ||
        (userSourceSelection == "public" && public) ||
        (userSourceSelection == "user" && !public));
  }

  void setUserSourceSelection(String userSourceSelection) {
    this.userSourceSelection = userSourceSelection;
    notifyListeners();
  }

  void setStatsYear(int year) {
    statsYear = year;
    notifyListeners();
  }

  void setNavigationBarIndex(int index) {
    navigationBarIndex = index;
    notifyListeners();
  }

  void resetSession() {
    sessionIndex++;
    notifyListeners();
  }

  Future<void> _initPackageInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    appName = packageInfo.appName;
    packageName = packageInfo.packageName;
    version = packageInfo.version;
    buildNumber = packageInfo.buildNumber;
    notifyListeners();
  }
}
