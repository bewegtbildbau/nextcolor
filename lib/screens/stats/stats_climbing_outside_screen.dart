import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/widgets/sent_chart.dart';

class StatsClimbingOutsideScreen extends StatefulWidget {
  const StatsClimbingOutsideScreen({super.key});

  @override
  State<StatsClimbingOutsideScreen> createState() =>
      _StatsClimbingOutsideScreenState();
}

class _StatsClimbingOutsideScreenState
    extends State<StatsClimbingOutsideScreen> {
  // Maps to store aggregated sent data for bouldering, keyed by location and then grade system.
  Map<String, Map<String, List<TotalSent>>> boulderingSents = {};

  // Maps to store aggregated sent data for climbing, keyed by location and then grade system.
  Map<String, Map<String, List<TotalSent>>> climbingSents = {};

  // Maps to store the count of climbing sessions per location and grade system.
  Map<String, Map<String, int>> climbingSessionCount = {};

  // Maps to store the count of bouldering sessions per location and grade system.
  Map<String, Map<String, int>> boulderingSessionCount = {};

  List<Trip> boulderingTrips = [];
  List<Trip> climbingTrips = [];

  List<TotalSent> allSents = [];
  Set<DateTime> allDates = {};

  List<Trip> buildTrips(type) {
    List<Trip> trips = [];
    final sessions = context.read<Sessions>();
    Trip newTrip(Session session) =>
        Trip(sessions.locationName(session.location),
            locationKey: sessions.locationKey(session.location));

    context.read<Sessions>().sessions.forEach((Session session) {
      DateTime sessionDate =
          DateTime(session.date.year, session.date.month, session.date.day);

      final statsYear = context.watch<AppData>().statsYear;
      if (session.location.type.contains(jsonLocationTypeCrag) &&
          session.activities.any((activity) => activity.name == type) &&
          (statsYear == 0 || session.date.year == statsYear)) {
        Activity activity =
            session.activities.firstWhere((activity) => activity.name == type);

        // If no trips exist yet, create the first one
        if (trips.isEmpty) {
          trips.add(newTrip(session));
          trips.last.days.add(sessionDate);
          for (var sent in activity.sents) {
            trips.last.sents.putIfAbsent(sessionDate, () => []).add(sent);
          }
        } else {
          // Check if this session belongs to the last trip
          if (sessions.locationKey(session.location) ==
              trips.last.locationKey) {
            // Same day - just add sents to existing day
            if (sessionDate == trips.last.days.last) {
              for (var sent in activity.sents) {
                trips.last.sents.putIfAbsent(sessionDate, () => []).add(sent);
              }
            }
            // Within 5 days - add to existing trip
            else if (daysBetween(trips.last.days.last, sessionDate).abs() < 5) {
              trips.last.days.add(sessionDate);
              for (var sent in activity.sents) {
                trips.last.sents.putIfAbsent(sessionDate, () => []).add(sent);
              }
            }
            // More than 5 days away - new trip at same location
            else {
              trips.add(newTrip(session));
              trips.last.days.add(sessionDate);
              for (var sent in activity.sents) {
                trips.last.sents.putIfAbsent(sessionDate, () => []).add(sent);
              }
            }
          } else {
            // Different location - always a new trip
            trips.add(newTrip(session));
            trips.last.days.add(sessionDate);
            for (var sent in activity.sents) {
              trips.last.sents.putIfAbsent(sessionDate, () => []).add(sent);
            }
          }
        }
      }
    });

    return trips;
  }

  List<Trip> buildUniqueTripNames(List<Trip> trips) {
    Map<String, int> nameCounts = {};
    for (var trip in trips) {
      nameCounts[trip.name] = (nameCounts[trip.name] ?? 0) + 1;
    }

    Map<String, int> nameIterator = {};
    for (var trip in trips.reversed) {
      if (nameCounts[trip.name]! > 1) {
        nameIterator[trip.name] = (nameIterator[trip.name] ?? 0) + 1;
        trip.name = '${trip.name} ${nameIterator[trip.name]}';
      }
    }
    return trips;
  }

  void initData() {
    boulderingTrips =
        buildUniqueTripNames(buildTrips(jsonActivityTypeBouldering));
    climbingTrips = buildUniqueTripNames(buildTrips(jsonActivityTypeClimbing));

    allSents = [];
    allDates = {};

    boulderingSents = {};
    climbingSents = {};

    climbingSessionCount = {};
    boulderingSessionCount = {};

    final statsYear = context.watch<AppData>().statsYear;
    for (Session session in context.read<Sessions>().sessions) {
      if (statsYear == 0 || session.date.year == statsYear) {
        // climbing
        if (session.location.type.contains(jsonLocationTypeCrag) &&
            session.activities
                .any((activity) => activity.name == jsonActivityTypeClimbing)) {
          allDates.add(DateTime(
              session.date.year, session.date.month, session.date.day));
          Activity activity = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeClimbing);
          createTotalSents(
            activity.sents,
            session.date,
            context.read<Sessions>().locationName(session.location),
            jsonActivityTypeClimbing,
            climbingSents,
            climbingSessionCount,
          );
        }
        // bouldering
        if (session.location.type.contains(jsonLocationTypeCrag) &&
            session.activities.any(
                (activity) => activity.name == jsonActivityTypeBouldering)) {
          allDates.add(DateTime(
              session.date.year, session.date.month, session.date.day));
          Activity activity = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeBouldering);
          createTotalSents(
            activity.sents,
            session.date,
            context.read<Sessions>().locationName(session.location),
            jsonActivityTypeBouldering,
            boulderingSents,
            boulderingSessionCount,
          );
        }
      }
    }

    // Sort the sents within each grade system list by grade
    sentSorting(boulderingSents);
    sentSorting(climbingSents);

    boulderingSents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        allSents.addAll(sents);
      });
    });
    climbingSents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        allSents.addAll(sents);
      });
    });
  }

  void sentSorting(sents) {
    sents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        sents.sort((a, b) {
          List<String> aGrades = getBoulderingGradingSystemList(a.gradeSystem)
              .followedBy(getClimbingGradingSystemList(a.gradeSystem))
              .toList();
          List<String> bGrades = getBoulderingGradingSystemList(b.gradeSystem)
              .followedBy(getClimbingGradingSystemList(b.gradeSystem))
              .toList();
          return aGrades.indexOf(a.grade).compareTo(bGrades.indexOf(b.grade));
        });
      });
    });
  }

  void createTotalSents(
      List<Sent> sents,
      DateTime date,
      String chartGroupName,
      String type,
      Map<String, Map<String, List<TotalSent>>> mapSents,
      Map<String, Map<String, int>> mapCounts) {
    Set<String> gradeSystemsInSession = sents.map((s) => s.gradeSystem).toSet();

    // workaround for bouldering without gradesystem ... should not have happened
    if (gradeSystemsInSession.isEmpty) {
      gradeSystemsInSession.add(boulderingGradingSystems.first);
    }

    for (String gradeSystem in gradeSystemsInSession) {
      mapCounts.putIfAbsent(chartGroupName, () => {});
      mapCounts[chartGroupName]!
          .update(gradeSystem, (value) => value + 1, ifAbsent: () => 1);
    }

    final dateKey = DateTime(date.year, date.month, date.day);

    for (Sent sent in sents) {
      // workaround for bouldering without gradesystem ... should not have happened
      if (sent.gradeSystem == "") {
        sent.gradeSystem = boulderingGradingSystems.first;
      }

      mapSents.putIfAbsent(chartGroupName, () => {});
      mapSents[chartGroupName]!.putIfAbsent(sent.gradeSystem, () => []);
      List<TotalSent> currentSents =
          mapSents[chartGroupName]![sent.gradeSystem]!;
      if (currentSents.any((totalSent) =>
          sent.gradeSystem == totalSent.gradeSystem &&
          sent.grade == totalSent.grade &&
          dateKey == totalSent.date)) {
        TotalSent totalSent = currentSents.firstWhere((totalSent) =>
            sent.gradeSystem == totalSent.gradeSystem &&
            sent.grade == totalSent.grade &&
            dateKey == totalSent.date);
        if (totalSent.styleAmount.containsKey(sent.style)) {
          totalSent.styleAmount[sent.style] =
              totalSent.styleAmount[sent.style]! + 1;
        } else {
          totalSent.styleAmount[sent.style] = 1;
        }
      } else {
        currentSents.add(TotalSent(sent.grade, sent.gradeSystem,
            style: sent.style, activity: type, date: dateKey));
      }
    }
  }

  List<Widget> chartBuilder(BuildContext context, trips, String type) {
    List<Widget> statsWidgets = [];

    Map<String, Map<String, List<TotalSent>>> mapSents = {};

    Map<String, Map<String, int>> mapCounts = {};

    int count = 0;

    trips.sort((Trip a, Trip b) => a.days.first.compareTo(b.days.first));

    for (Trip trip in trips) {
      mapSents = {};
      mapCounts = {};

      trip.sents.forEach((date, sents) {
        createTotalSents(sents, date, trip.name, type, mapSents, mapCounts);
      });

      sentSorting(mapSents);

      trip.days.sort((a, b) => a.compareTo(b));

      String text = "";

      if (trip.days.isNotEmpty) {
        final statsYear = context.read<AppData>().statsYear;
        final showYear = statsYear == 0;
        int tripLength = trip.days.last.difference(trip.days.first).inDays + 1;
        final startFmt = showYear
            ? DateFormat('MMM yyyy').format(trip.days.first)
            : DateFormat('MMM').format(trip.days.first);
        final endFmt = showYear
            ? DateFormat('MMM yyyy').format(trip.days.last)
            : DateFormat('MMM').format(trip.days.last);
        if (trip.days.first.month == trip.days.last.month &&
            trip.days.first.year == trip.days.last.year) {
          text =
              "$startFmt / $tripLength ${tripLength == 1 ? "day trip" : "days trip"} / ${trip.days.length} ${trip.days.length == 1 ? "active day" : "active days"}";
        } else {
          text =
              "$startFmt to $endFmt / $tripLength ${tripLength == 1 ? "day trip" : "days trip"} / ${trip.days.length} ${trip.days.length == 1 ? "active day" : "active days"}";
        }
      }

      List<Widget> widgets = [];

      mapSents.forEach((tripName, gradeSystemMap) {
        gradeSystemMap.forEach((gradeSystem, sents) {
          count++;
          widgets.add(SentBarChart(
              key: ValueKey(
                  '$type-$tripName-$gradeSystem-${context.watch<AppData>().statsYear}-{$count)}'),
              tripName,
              text,
              false,
              sents));
        });
      });

      if (mapSents.isEmpty) {
        widgets.add(SentBarChart(
            key: ValueKey(
                '$type-${trip.name}-${context.watch<AppData>().statsYear}-{$count)}'),
            trip.name,
            text,
            false,
            const []));
      }

      if (widgets.isNotEmpty) {
        statsWidgets.addAll(widgets);
      }
    }
    return statsWidgets;
  }

  List<Widget> buildBoulderingByGradeSystem() {
    List<Widget> widgets = [];

    // Aggregate all bouldering sents by grade system
    Map<String, List<TotalSent>> allBoulderingSents = {};

    boulderingSents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        allBoulderingSents.putIfAbsent(gradeSystem, () => []);
        allBoulderingSents[gradeSystem]!.addAll(sents);
      });
    });

    // Create a chart for each grade system
    allBoulderingSents.forEach((gradeSystem, sents) {
      // Sort sents by grade
      sents.sort((a, b) {
        List<String> grades = getBoulderingGradingSystemList(gradeSystem);
        return grades.indexOf(a.grade).compareTo(grades.indexOf(b.grade));
      });

      Set<DateTime> uniqueDates = {};
      for (var sent in sents) {
        uniqueDates.add(sent.date);
      }
      int sessionCount = uniqueDates.length;

      widgets.add(SentBarChart(
          key: ValueKey(
              'bouldering-$gradeSystem-${context.watch<AppData>().statsYear}'),
          gradeSystem,
          '$sessionCount ${sessionCount == 1 ? "session" : "sessions"}',
          false,
          sents));
    });

    return widgets;
  }

  List<Widget> buildClimbingByGradeSystem() {
    List<Widget> widgets = [];

    // Aggregate all climbing sents by grade system
    Map<String, List<TotalSent>> allClimbingSents = {};

    climbingSents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        allClimbingSents.putIfAbsent(gradeSystem, () => []);
        allClimbingSents[gradeSystem]!.addAll(sents);
      });
    });

    // Create a chart for each grade system
    allClimbingSents.forEach((gradeSystem, sents) {
      // Sort sents by grade
      sents.sort((a, b) {
        List<String> grades = getClimbingGradingSystemList(gradeSystem);
        return grades.indexOf(a.grade).compareTo(grades.indexOf(b.grade));
      });

      // Calculate session count for this grade system (count unique dates)
      Set<DateTime> uniqueDates = {};
      for (var sent in sents) {
        uniqueDates.add(sent.date);
      }
      int sessionCount = uniqueDates.length;

      widgets.add(SentBarChart(
          key: ValueKey(
              'climbing-$gradeSystem-${context.watch<AppData>().statsYear}'),
          gradeSystem,
          '$sessionCount ${sessionCount == 1 ? "session" : "sessions"}',
          false,
          sents));
    });

    return widgets;
  }

  List<Widget> buildCharts() {
    List<Widget> statsWidgets = [];

    if (allSents.isNotEmpty) {
      statsWidgets.add(SentBarChart(
          key: ValueKey('combined-${context.watch<AppData>().statsYear}'),
          "Combined graph",
          "${allDates.length} ${allDates.length == 1 ? "active day" : "active days"}",
          true,
          allSents,
          showGradeSystemSelector: true));
    }

    List<Widget> boulderingWidgets = buildBoulderingByGradeSystem();

    List<Widget> boulderingTripsWidgets =
        chartBuilder(context, boulderingTrips, jsonActivityTypeBouldering);

    if (boulderingTripsWidgets.isNotEmpty) {
      boulderingWidgets.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: ExpansionTile(
              shape: const Border(),
              title: const Text(
                "Bouldering Trips",
              ),
              children: boulderingTripsWidgets,
            ),
          ),
        ),
      );
    }

    if (boulderingWidgets.isNotEmpty) {
      statsWidgets.add(const Card(
        child: Center(
            child: Padding(
          padding: EdgeInsets.all(8.0),
          child: Text(
            "Bouldering",
            textScaler: TextScaler.linear(2),
          ),
        )),
      ));

      statsWidgets.addAll(boulderingWidgets);
    }

    List<Widget> climbingWidgets = buildClimbingByGradeSystem();

    List<Widget> climbingTripsWidgets =
        chartBuilder(context, climbingTrips, jsonActivityTypeClimbing);

    if (climbingTripsWidgets.isNotEmpty) {
      climbingWidgets.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: ExpansionTile(
              shape: const Border(),
              title: const Text(
                "Climbing Trips",
              ),
              children: climbingTripsWidgets,
            ),
          ),
        ),
      );
    }

    if (climbingWidgets.isNotEmpty) {
      statsWidgets.add(const Card(
        child: Center(
            child: Padding(
          padding: EdgeInsets.all(8.0),
          child: Text(
            "Climbing",
            textScaler: TextScaler.linear(2),
          ),
        )),
      ));

      statsWidgets.addAll(climbingWidgets);
    }

    if (statsWidgets.isEmpty) {
      statsWidgets.add(SizedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 48),
            Icon(
              Icons.calendar_today_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            const Center(child: Text("No outside climbing/bouldering yet")),
            Center(
              child: Text(
                "Log your sessions using the + tab",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ));
    }

    return statsWidgets;
  }

  @override
  Widget build(BuildContext context) {
    initData();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Card(
              child: Center(
                  child: Padding(
                padding: EdgeInsets.all(8.0),
                child: Text(
                  "Climbing Outside",
                  textScaler: TextScaler.linear(2),
                ),
              )),
            ),
          ),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              YearSelector(),
            ],
          ),
          Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: buildCharts()),
        ],
      ),
    );
  }
}
