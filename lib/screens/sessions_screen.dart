import 'dart:developer';

import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/constants/constants_ircra.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/widgets/gym_grading_display.dart';
import 'package:nextcolor/widgets/sessions_filter_sheet.dart';
import 'package:provider/provider.dart';

import 'package:nextcolor/providers/provider_sessions.dart';

import 'package:nextcolor/screens/session_screen.dart';

class SessionsSwipeScreen extends StatelessWidget {
  final List<String> sessionsNames;
  final String selectedSessionName;

  const SessionsSwipeScreen(this.sessionsNames, this.selectedSessionName,
      {super.key});

  @override
  Widget build(BuildContext context) {
    final controller =
        PageController(initialPage: sessionsNames.indexOf(selectedSessionName));
    final pages = [
      for (final sessionName in sessionsNames)
        SessionScreen(session: sessionName),
    ];
    return PageView(
      controller: controller,
      children: pages,
    );
  }
}

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final dateFormatter = DateFormat('yyyy-MM-dd');

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  SessionFilters _filters = SessionFilters();
  int _filtersVersion = 0;

  List<AutocompleteEntry> _autocompleteEntries = [];

  List<Widget> sessionsList = <Widget>[];

  Sessions sessions = Sessions();

  int loadInterval = 20;
  int _sessionsToDisplay = 0;
  late ScrollController _controller;
  bool _hasMoreSessions = true;

  int _lastSessionsCount = -1;
  String _lastSearchText = '';
  int _lastFiltersVersion = -1;

  bool _filterSession(Session session) {
    final query = _searchController.text;
    if (query.isNotEmpty) {
      final q = removeDiacritics(query).toLowerCase();
      bool found =
          removeDiacritics(session.location.name).toLowerCase().contains(q);
      if (!found) {
        outer:
        for (final activity in session.activities) {
          if (removeDiacritics(activity.name).toLowerCase().contains(q)) {
            found = true;
            break;
          }
          for (final workout in activity.workouts) {
            if (removeDiacritics(workout.name).toLowerCase().contains(q)) {
              found = true;
              break outer;
            }
            for (final exercise in workout.exercises) {
              if (removeDiacritics(exercise.name).toLowerCase().contains(q)) {
                found = true;
                break outer;
              }
            }
          }
          for (final board in activity.boards) {
            if (removeDiacritics(board.name).toLowerCase().contains(q)) {
              found = true;
              break outer;
            }
          }
          final allSents = [
            ...activity.sents,
            ...activity.boards.expand((b) => b.sents),
          ];
          for (final sent in allSents) {
            if (removeDiacritics(sent.grade).toLowerCase().contains(q) ||
                (sent.name.isNotEmpty &&
                    removeDiacritics(sent.name).toLowerCase().contains(q))) {
              found = true;
              break outer;
            }
          }
        }
      }
      if (!found && session.notes.isNotEmpty) {
        found = removeDiacritics(session.notes).toLowerCase().contains(q);
      }
      if (!found) return false;
    }

    if (_filters.dateFrom != null) {
      final from = DateTime(_filters.dateFrom!.year, _filters.dateFrom!.month,
          _filters.dateFrom!.day);
      if (session.date.isBefore(from)) return false;
    }
    if (_filters.dateTo != null) {
      final to = DateTime(_filters.dateTo!.year, _filters.dateTo!.month,
          _filters.dateTo!.day, 23, 59, 59);
      if (session.date.isAfter(to)) return false;
    }

    if (_filters.locationTypes.isNotEmpty) {
      if (!_filters.locationTypes
          .any((t) => session.location.type.contains(t))) {
        return false;
      }
    }

    if (_filters.activities.isNotEmpty) {
      if (!_filters.activities
          .any((a) => session.getActivityNames().contains(a))) {
        return false;
      }
    }

    if (_filters.workouts.isNotEmpty) {
      final sessionWorkouts = session.activities
          .expand((a) => a.workouts)
          .map((w) => w.name)
          .toSet();
      if (!_filters.workouts.any((w) => sessionWorkouts.contains(w))) {
        return false;
      }
    }

    if (session.duration == null) {
      if (!_filters.includeDurationNotSet) return false;
    } else {
      if (session.duration! < _filters.durationMin ||
          session.duration! > _filters.durationMax) {
        return false;
      }
    }

    if (session.exertionLevel == null) {
      if (!_filters.includeExertionNotSet) return false;
    } else {
      if (session.exertionLevel! < _filters.exertionMin ||
          session.exertionLevel! > _filters.exertionMax) {
        return false;
      }
    }

    if (_filters.sentTypes.isNotEmpty) {
      final allSents = session.activities.expand((a) => [
            ...a.sents,
            ...a.boards.expand((b) => b.sents),
          ]);
      if (!allSents.any((s) => _filters.sentTypes.contains(s.style))) {
        return false;
      }
    }

    if (_filters.exercises.isNotEmpty) {
      final sessionExercises = session.activities
          .expand((a) => a.workouts)
          .expand((w) => w.exercises)
          .map((e) => e.name)
          .toSet();
      if (!_filters.exercises.any((e) => sessionExercises.contains(e))) {
        return false;
      }
    }

    return true;
  }

  int _sessionBestSentScore(Session session) {
    int best = -1;
    for (final activity in session.activities) {
      for (final sent in [
        ...activity.sents,
        ...activity.boards.expand((b) => b.sents),
      ]) {
        if (_filters.sentTypes.isNotEmpty &&
            !_filters.sentTypes.contains(sent.style)) {
          continue;
        }
        final s = convertToIRCRA(sent.grade, sent.gradeSystem) ?? -1;
        if (s > best) best = s;
      }
    }
    return best;
  }

  List<Session> _filteredAndSorted() {
    final list = sessions.sessions.where(_filterSession).toList();
    switch (_filters.sortOrder) {
      case SessionSortOrder.newestFirst:
        list.sort((a, b) => b.date.compareTo(a.date));
      case SessionSortOrder.oldestFirst:
        list.sort((a, b) => a.date.compareTo(b.date));
      case SessionSortOrder.highestSent:
        list.sort((a, b) =>
            _sessionBestSentScore(b).compareTo(_sessionBestSentScore(a)));
    }
    return list;
  }

  List<AutocompleteEntry> _buildAutocompleteEntries() {
    final entries = <AutocompleteEntry>{};
    for (final session in sessions.sessions) {
      if (session.location.name.isNotEmpty) {
        entries.add(AutocompleteEntry(session.location.name, 'location'));
      }
      for (final activity in session.activities) {
        if (activity.name.isNotEmpty) {
          entries.add(AutocompleteEntry(activity.name, 'activity'));
        }
        for (final workout in activity.workouts) {
          if (workout.name.isNotEmpty) {
            entries.add(AutocompleteEntry(workout.name, 'workout'));
          }
          for (final exercise in workout.exercises) {
            if (exercise.name.isNotEmpty) {
              entries.add(AutocompleteEntry(exercise.name, 'exercise'));
            }
          }
        }
        for (final board in activity.boards) {
          if (board.name.isNotEmpty) {
            entries.add(AutocompleteEntry(board.name, 'board'));
          }
        }
        final allSents = [
          ...activity.sents,
          ...activity.boards.expand((b) => b.sents),
        ];
        for (final sent in allSents) {
          if (sent.grade.isNotEmpty) {
            entries.add(AutocompleteEntry(sent.grade, 'grade'));
          }
          if (sent.name.isNotEmpty) {
            entries.add(AutocompleteEntry(sent.name, 'route'));
          }
        }
      }
    }
    return entries.toList()..sort((a, b) => a.text.compareTo(b.text));
  }

  void _onFiltersChanged(SessionFilters newFilters) {
    setState(() {
      _filters = newFilters.deepCopy();
      _filtersVersion++;
    });
  }

  void _showFilterSheet() {
    final allSents = sessions.sessions
        .expand((s) => s.activities)
        .expand((a) => [...a.sents, ...a.boards.expand((b) => b.sents)]);

    final maxDuration = sessions.sessions
        .map((s) => s.duration ?? 0.0)
        .fold(0.0, (a, b) => a > b ? a : b)
        .ceilToDouble();

    final availableLocationTypes = sessions.sessions
        .expand((s) => s.location.type)
        .toSet()
        .toList()
      ..sort();
    final availableSentTypes = allSents
        .map((s) => s.style)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final availableActivities = sessions.sessions
        .expand((s) => s.getActivityNames())
        .toSet()
        .toList()
      ..sort();
    final availableWorkouts = sessions.sessions
        .expand((s) => s.activities)
        .expand((a) => a.workouts)
        .map((w) => w.name)
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final availableExercises = sessions.sessions
        .expand((s) => s.activities)
        .expand((a) => a.workouts)
        .expand((w) => w.exercises)
        .map((e) => e.name)
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SessionsFilterSheet(
        initialFilters: _filters.deepCopy(),
        maxDuration: maxDuration > 0 ? maxDuration : 12.0,
        availableLocationTypes: availableLocationTypes,
        availableSentTypes: availableSentTypes,
        availableActivities: availableActivities,
        availableWorkouts: availableWorkouts,
        availableExercises: availableExercises,
        onChanged: _onFiltersChanged,
      ),
    );
  }

  Future<String?> deleteSessionDialog(Session session) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text("Delete Session?"),
            content: Text(
                "Do you want to delete the session on ${dateFormatter.format(session.date)} at ${session.location.name}?"),
            actions: [
              TextButton(
                child: const Text("Delete"),
                onPressed: () async {
                  sessions.removeSessionFB(session);
                  Navigator.of(context).pop();
                },
              ),
              TextButton(
                child: const Text("Cancel"),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  sentButton(Sent sent, int count) {
    String countText = count > 1 ? "${count}x " : "";
    return FilledButton(
      onPressed: null,
      style: FilledButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: Theme.of(context).brightness == Brightness.light
            ? designSelectionColorLight
            : designSelectionColorDark,
        minimumSize: const Size(32, 32),
      ),
      child: sent.name.isNotEmpty
          ? Text("$countText${sent.grade} ${sent.style} ${sent.name}")
          : Text("$countText${sent.grade} ${sent.style}"),
    );
  }

  Widget buildSentList(Session session, List<Sent> sents) {
    var sentWidgets = <Widget>[];

    sents.sort((a, b) {
      int gradeSystemCompare = a.gradeSystem.compareTo(b.gradeSystem);
      if (gradeSystemCompare != 0) return gradeSystemCompare;
      List<String> aGrades = getBoulderingGradingSystemList(a.gradeSystem)
          .followedBy(getClimbingGradingSystemList(a.gradeSystem))
          .toList();
      List<String> bGrades = getBoulderingGradingSystemList(b.gradeSystem)
          .followedBy(getClimbingGradingSystemList(b.gradeSystem))
          .toList();
      return aGrades.indexOf(a.grade).compareTo(bGrades.indexOf(b.grade));
    });

    Map<String, Map<String, List<Sent>>> groupedByGradeAndSystem = {};
    for (var sent in sents) {
      groupedByGradeAndSystem
          .putIfAbsent(sent.grade + sent.gradeSystem, () => {})
          .putIfAbsent(sent.hash, () => [])
          .add(sent);
    }

    groupedByGradeAndSystem.forEach((key, sentHash) {
      sentHash.forEach((style, sentGrade) {
        int count = sentGrade.length;
        Sent representativeSent = sentGrade.first;
        sentWidgets.add(Container(
            padding: const EdgeInsets.all(3),
            child: sentButton(representativeSent, count)));
      });
    });

    if (sentWidgets.isEmpty) return Container();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: sentWidgets,
    );
  }

  List<Widget> buildSentLists(Session session) {
    List<Widget> sentLists = [];
    for (Activity activity in session.activities) {
      List<Widget> rowList = [];
      if (activity.sents.isNotEmpty) {
        rowList.add(Text("${activity.name}: "));
        rowList.add(buildSentList(session, activity.sents));
      }
      if (rowList.isNotEmpty) {
        sentLists.add(Row(children: rowList));
        rowList = [];
      }
      if (activity.boards.isNotEmpty) {
        for (Board board in activity.boards) {
          rowList.add(Text("${board.name}: "));
          rowList.add(buildSentList(session, board.sents));
          if (rowList.isNotEmpty) {
            sentLists.add(Row(children: rowList));
            rowList = [];
          }
        }
      }
    }
    if (sentLists.isEmpty) sentLists.add(Container());
    return sentLists;
  }

  Widget boulderingColors(Session session) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Center(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [GymGradingDisplay(session, scale: 0.9)],
          ),
        ),
      ),
    );
  }

  List<Widget> buildSessionsList() {
    final filtered = _filteredAndSorted();
    final list = <Widget>[];

    for (final session in filtered) {
      list.add(
        Card(
          child: ListTile(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => sessionPages(session.id, sessions)),
              );
            },
            onLongPress: () {
              deleteSessionDialog(session);
            },
            title: Text(session.location.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${dateFormatter.format(session.date)}  "
                  "${session.date.hour.toString().padLeft(2, '0')}:"
                  "${session.date.minute.toString().padLeft(2, '0')}",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                session.activities.isNotEmpty
                    ? Text(
                        'A: ${session.activities.map((a) => a.name).join(', ')}',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        softWrap: false,
                      )
                    : Container(),
                session.activities.expand((a) => a.workouts).isNotEmpty
                    ? Text(
                        'W: ${session.activities.expand((a) => a.workouts).map((w) => w.name).toSet().join(', ')}',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        softWrap: false,
                      )
                    : Container(),
                (session.getActivity(jsonActivityTypeBouldering).isSelected &&
                            session.location.type
                                .contains(jsonLocationTypeGymGrading)) &&
                        session.activities
                            .any((a) => a.name == jsonActivityTypeBouldering)
                    ? boulderingColors(session..editMode = false)
                    : Container(),
                SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: buildSentLists(session))),
              ],
            ),
          ),
        ),
      );
    }

    if (list.isEmpty) {
      list.add(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 48),
          Icon(
            Icons.calendar_today_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          const Center(child: Text("No sessions yet")),
          Center(
            child: Text(
              "Log your first session using the + tab",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ));
    } else {
      list.add(const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Center(child: Text("end of list"))],
      ));
    }

    return list;
  }

  Widget sessionPages(String sessionId, Sessions sessions) {
    final filtered = _filteredAndSorted();
    int initialPage = 0;
    final pages = <Widget>[];

    for (int i = 0; i < filtered.length; i++) {
      pages.add(SessionScreen(session: filtered[i].id));
      if (filtered[i].id == sessionId) initialPage = i;
    }

    return PageView(
      controller: PageController(initialPage: initialPage),
      children: pages,
    );
  }

  void _loadMore() {
    if (_hasMoreSessions && _controller.position.extentAfter < 300) {
      setState(() {
        setSessionsToDisplay();
      });
    }
  }

  void setSessionsToDisplay({bool reset = false}) {
    if (reset) {
      _sessionsToDisplay = loadInterval;
      _hasMoreSessions = true;
    } else {
      _sessionsToDisplay += loadInterval;
    }
    if (_sessionsToDisplay > sessionsList.length) {
      _sessionsToDisplay = sessionsList.length;
      _hasMoreSessions = false;
    } else {
      _hasMoreSessions = true;
    }
  }

  Widget _searchAndFilterRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: RawAutocomplete<AutocompleteEntry>(
              textEditingController: _searchController,
              focusNode: _searchFocusNode,
              displayStringForOption: (e) => e.text,
              optionsBuilder: (textEditingValue) {
                if (textEditingValue.text.isEmpty) return const [];
                final q = removeDiacritics(textEditingValue.text).toLowerCase();
                return _autocompleteEntries
                    .where((e) =>
                        removeDiacritics(e.text).toLowerCase().contains(q))
                    .take(10);
              },
              onSelected: (entry) {
                _searchController.text = entry.text;
                setState(() {});
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    onFieldSubmitted();
                    setState(() {});
                  },
                  decoration: InputDecoration(
                    hintText: 'Search sessions...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final entry = options.elementAt(index);
                          return ListTile(
                            dense: true,
                            title: Text(entry.text),
                            subtitle: Text(entry.type,
                                style: const TextStyle(fontSize: 11)),
                            onTap: () => onSelected(entry),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          Badge(
            isLabelVisible: _filters.activeCount > 0,
            label: Text('${_filters.activeCount}'),
            child: IconButton(
              icon: const Icon(Icons.tune_rounded),
              onPressed: _showFilterSheet,
              style: _filters.activeCount > 0
                  ? IconButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget sessionsDisplay() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _searchAndFilterRow(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ListView.builder(
              controller: _controller,
              itemCount: _sessionsToDisplay,
              itemBuilder: (context, index) => sessionsList[index],
            ),
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    _controller = ScrollController()..addListener(_loadMore);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<Sessions>(
      builder: (context, consumerSessions, child) {
        sessions = consumerSessions;
        sessionsList = buildSessionsList();

        if (consumerSessions.sessions.length != _lastSessionsCount) {
          _autocompleteEntries = _buildAutocompleteEntries();
        }
        if (consumerSessions.sessions.length != _lastSessionsCount ||
            _searchController.text != _lastSearchText ||
            _filtersVersion != _lastFiltersVersion) {
          _lastSessionsCount = consumerSessions.sessions.length;
          _lastSearchText = _searchController.text;
          _lastFiltersVersion = _filtersVersion;
          setSessionsToDisplay(reset: true);
        }

        return RefreshIndicator(
          onRefresh: () {
            log("refresh");
            return sessions.getSessionsFB();
          },
          child: sessionsDisplay(),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
}
