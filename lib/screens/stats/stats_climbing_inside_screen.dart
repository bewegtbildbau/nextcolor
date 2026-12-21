import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/widgets/sent_chart.dart';

class StatsClimbingInsideScreen extends StatefulWidget {
  const StatsClimbingInsideScreen({super.key});

  @override
  State<StatsClimbingInsideScreen> createState() =>
      _StatsClimbingInsideScreenState();
}

class _StatsClimbingInsideScreenState extends State<StatsClimbingInsideScreen> {
  // Maps to store aggregated sent data for bouldering, keyed by location and then grade system.
  Map<String, Map<String, List<TotalSent>>> boulderingSents = {};

  // Maps to store aggregated sent data for climbing, keyed by location and then grade system.
  Map<String, Map<String, List<TotalSent>>> climbingSents = {};

  // Maps to store aggregated sent data for training boards, keyed by board name and then grade system.
  Map<String, Map<String, List<TotalSent>>> trainingBoardSents = {};

  // Maps to store the count of climbing sessions per location and grade system.
  Map<String, Map<String, int>> climbingSessionCount = {};

  // Maps to store the count of bouldering sessions per location and grade system.
  Map<String, Map<String, int>> boulderingSessionCount = {};

  // Maps to store the count of training board sessions per board name and grade system.
  Map<String, Map<String, int>> trainingBoardSessionCount = {};

  List<TotalSent> allSents = [];
  Set<DateTime> allDates = {};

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
      // workaround for bouldering without gradesystem ... should not have happened
      if (gradeSystem == "") {
        gradeSystem = boulderingGradingSystems.first;
      }
      mapCounts.putIfAbsent(chartGroupName, () => {});
      mapCounts[chartGroupName]!.putIfAbsent(gradeSystem, () => 0);
      mapCounts[chartGroupName]!.update(gradeSystem, (value) => value + 1);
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

  void initData() {
    boulderingSents = {};
    climbingSents = {};
    trainingBoardSents = {};

    climbingSessionCount = {};
    boulderingSessionCount = {};
    trainingBoardSessionCount = {};

    allSents = [];
    allDates = {};

    final statsYear = context.watch<AppData>().statsYear;
    for (Session session in context.read<Sessions>().sessions) {
      if (statsYear == 0 || session.date.year == statsYear) {
        // climbing
        if (session.activities
                .any((activity) => activity.name == jsonActivityTypeClimbing) &&
            !session.location.type.contains(jsonLocationTypeCrag)) {
          allDates.add(DateTime(
              session.date.year, session.date.month, session.date.day));
          Activity activity = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeClimbing);
          createTotalSents(
            activity.sents,
            session.date,
            session.location.name,
            jsonActivityTypeClimbing,
            climbingSents,
            climbingSessionCount,
          );
        }
        // bouldering
        if (session.activities.any(
                (activity) => activity.name == jsonActivityTypeBouldering) &&
            session.location.type.contains(jsonLocationTypeBoulderingGrades) &&
            session.location.type.contains(jsonLocationTypeGym)) {
          Activity activity = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeBouldering);
          createTotalSents(
            activity.sents,
            session.date,
            session.location.name,
            jsonActivityTypeBouldering,
            boulderingSents,
            boulderingSessionCount,
          );
        }
        // training board
        if (session.activities.any(
            (activity) => activity.name == jsonActivityTypeTrainingBoard)) {
          allDates.add(DateTime(
              session.date.year, session.date.month, session.date.day));
          Activity activity = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeTrainingBoard);
          for (Board board in activity.boards) {
            createTotalSents(
              board.sents,
              session.date,
              board.name,
              jsonActivityTypeTrainingBoard,
              trainingBoardSents,
              trainingBoardSessionCount,
            );
          }
        }
      }
    }

    // Sort the sents within each grade system list by grade
    sentSorting(boulderingSents);
    sentSorting(climbingSents);
    sentSorting(trainingBoardSents);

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
    trainingBoardSents.forEach((board, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        allSents.addAll(sents);
      });
    });
  }

  List<Widget> buildCharts() {
    List<Widget> statWidgets = [];

    if (allSents.isNotEmpty) {
      statWidgets.add(SentBarChart(
          key: ValueKey('combined-${context.watch<AppData>().statsYear}'),
          "Combined graph",
          "${allDates.length} ${allDates.length == 1 ? "active day" : "active days"}",
          true,
          allSents,
          showGradeSystemSelector: true));
    }

    if (boulderingSents.isNotEmpty) {
      List<Widget> boulderingWidgets = [];
      boulderingSents.forEach((location, gradeSystemMap) {
        gradeSystemMap.forEach((gradeSystem, sents) {
          if (sents.isNotEmpty) {
            boulderingWidgets.add(SentBarChart(
                key: ValueKey(
                    '$location-$gradeSystem-${context.watch<AppData>().statsYear}'),
                location,
                "$gradeSystem (${boulderingSessionCount[location]![gradeSystem] ?? 0} sessions)",
                false,
                sents));
          }
        });
      });

      if (boulderingWidgets.isNotEmpty) {
        statWidgets.add(
          const Card(
            child: Center(
                child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                "Bouldering",
                textScaler: TextScaler.linear(2),
              ),
            )),
          ),
        );
        statWidgets.addAll(boulderingWidgets);
      }
    }

    List<Widget> climbingWidgets = [];

    climbingSents.forEach((location, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        if (sents.isNotEmpty) {
          climbingWidgets.add(SentBarChart(
              key: ValueKey(
                  '$location-$gradeSystem-${context.watch<AppData>().statsYear}'),
              location,
              "$gradeSystem (${climbingSessionCount[location]![gradeSystem] ?? 0} sessions)",
              false,
              sents));
        }
      });
    });

    if (climbingWidgets.isNotEmpty) {
      statWidgets.add(const Card(
        child: Center(
            child: Padding(
          padding: EdgeInsets.all(8.0),
          child: Text(
            "Climbing",
            textScaler: TextScaler.linear(2),
          ),
        )),
      ));
      statWidgets.addAll(climbingWidgets);
    }

    List<Widget> trainingBoardWidgets = [];

    trainingBoardSents.forEach((boardName, gradeSystemMap) {
      gradeSystemMap.forEach((gradeSystem, sents) {
        if (sents.isNotEmpty) {
          trainingBoardWidgets.add(SentBarChart(
              key: ValueKey(
                  '$boardName-$gradeSystem-${context.watch<AppData>().statsYear}'),
              boardName,
              "$gradeSystem (${trainingBoardSessionCount[boardName]![gradeSystem] ?? 0} sessions)",
              false,
              sents));
        }
      });
    });

    if (trainingBoardSents.isNotEmpty) {
      statWidgets.add(
        const Card(
          child: Center(
              child: Padding(
            padding: EdgeInsets.all(8.0),
            child: Text(
              "Training Board",
              textScaler: TextScaler.linear(2),
            ),
          )),
        ),
      );
      statWidgets.addAll(trainingBoardWidgets);
    }

    if (statWidgets.isEmpty) {
      statWidgets.add(SizedBox(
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
            const Center(child: Text("No inside climbing/bouldering yet")),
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

    return statWidgets;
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
                  "Climbing Inside",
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
