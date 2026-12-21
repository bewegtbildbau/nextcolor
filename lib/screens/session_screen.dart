import 'dart:developer';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/screens/location_screen.dart';
import 'package:nextcolor/screens/stats/stats_bouldering_colors_screen.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/utils/stats_dialogs.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/widgets/activities_display.dart';
import 'package:nextcolor/widgets/activity_fields_display.dart';
import 'package:nextcolor/widgets/exercises_display.dart';
import 'package:nextcolor/widgets/gym_grading_display.dart';
import 'package:nextcolor/widgets/location_dialog.dart';
import 'package:nextcolor/widgets/sent_chart.dart';
import 'package:nextcolor/widgets/workouts_display.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/logo_widget.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:nextcolor/utils/file_helper.dart';

class SessionScreen extends StatefulWidget {
  final String session;

  const SessionScreen({super.key, this.session = ""});

  @override
  State<SessionScreen> createState() => SessionScreenController();
}

class SessionScreenController extends State<SessionScreen>
    with WidgetsBindingObserver {
  Session session = Session();

  final notesController = TextEditingController();
  final locationSearchController = TextEditingController();
  bool locationSearchControllerFocus = false;

  final boardSearchController = TextEditingController();
  bool boardControllerFocus = false;

  late Future<Location> positionLocation;

  Sessions sessions = Sessions();
  late final Sessions _sessions;

  Map<String, int> activeBoardSourceIndex = {};

  bool _locationDialogPending = false;
  bool _positionFailed = false;

  bool _isDirty = false;
  bool saving = false;
  String isSaved = "";
  String focusActivityName = "";
  String focusWorkoutName = "";
  String focusBoardName = "";

  void setFocus(bool focus) {
    setState(() {
      boardControllerFocus = focus;
    });
  }

  void updateState() {
    _isDirty = true;
    setState(() {});
  }

  void _clearFocusActivity(String activityName) {
    if (session.focusActivity.name == activityName) {
      session.focusActivity = Activity("");
    }
  }

  void _autoManageLocationActivity({
    required List<String> locationTypes,
    required String activityName,
    required bool Function(Activity) isEmpty,
  }) {
    if (session.location.type.any((type) => locationTypes.contains(type))) {
      Activity activity =
          context.read<ActivityPresets>().getActivity(activityName, true);
      session.addActivity(activity);
      session.getActivity(activityName).isSelected = true;
    } else {
      if (session.activities.any((a) => a.name == activityName)) {
        if (isEmpty(session.getActivity(activityName))) {
          session.removeActivity(activityName);
          _clearFocusActivity(activityName);
        }
      }
    }
  }

  void autoAddActivities() {
    if (session.editMode && widget.session.isEmpty) {
      List<Activity> autoActivities = context
          .read<Sessions>()
          .getTopActivitiesWithTopWorkouts(session.location);

      for (Activity activity in autoActivities) {
        activity.isSelected = false;
        for (Board board in activity.boards) {
          board.isSelected = false;
        }
        for (Workout workout in activity.workouts) {
          workout.isSelected = false;
          for (Exercise exercise in workout.exercises) {
            exercise.isSelected = false;
          }
        }
      }

      // Replace unselected auto-suggested activities with fresh versions
      for (Activity autoActivity in autoActivities) {
        Activity existing = session.getActivity(autoActivity.name);
        bool userSelected =
            existing.isSelected || existing.workouts.any((w) => w.isSelected);
        if (!userSelected) {
          session.removeActivity(autoActivity.name);
          _clearFocusActivity(autoActivity.name);
        }
      }

      session.addActivities(autoActivities);

      _autoManageLocationActivity(
        locationTypes: [
          jsonLocationTypeGymGrading,
          jsonLocationTypeBoulderingGrades
        ],
        activityName: jsonActivityTypeBouldering,
        isEmpty: (a) => a.gymGradingEmpty() && a.sents.isEmpty,
      );

      _autoManageLocationActivity(
        locationTypes: [jsonLocationTypeClimbing],
        activityName: jsonActivityTypeClimbing,
        isEmpty: (a) => a.sents.isEmpty,
      );
    }
  }

  void autoSelect() {
    // select first or climbing or bouldering .. also select a workout

    if (session.focusActivity.name.isEmpty) {
      if (session.activities.length == 1) {
        session.activities.first.isSelected = true;
        session.focusActivity = session.activities.first;
      }
      if (session.location.type
          .any((type) => type == jsonLocationTypeClimbing)) {
        session.getActivity(jsonActivityTypeClimbing).isSelected = true;
        session.focusActivity = session.getActivity(jsonActivityTypeClimbing);
      }
      if (session.location.type.any((type) =>
          type == jsonLocationTypeGymGrading ||
          type == jsonLocationTypeBoulderingGrades)) {
        session.getActivity(jsonActivityTypeBouldering).isSelected = true;
        session.focusActivity = session.getActivity(jsonActivityTypeBouldering);
      }
      if (session.focusActivity.workouts.isNotEmpty) {
        session.focusActivity.workouts.first.isSelected = true;
        session.focusWorkout = session.focusActivity.workouts.first;
      }
    }

    // check if any activity has a training board and select the first one
    if (session.focusBoard.name.isEmpty) {
      for (Activity activity in session.activities) {
        if (activity.name == jsonActivityTypeTrainingBoard &&
            activity.boards.isNotEmpty) {
          activity.boards.first.isSelected = true;
          session.focusBoard = activity.boards.first;
          session.selectedGradingSystem = session.focusBoard.gradingSystem;
          break; // only do it for the first one found
        }
      }
    }

    // make sure lists for bouldering colors have the right length

    if (session.getActivityNames().contains(jsonActivityTypeBouldering) &&
        session.location.type.contains(jsonLocationTypeGymGrading)) {
      Activity bouldering = session.getActivity(jsonActivityTypeBouldering);
      if (bouldering.gymGradingSents.length !=
          session.location.gymGradingColors.length) {
        bouldering.fillGymGrading(session.location.gymGradingColors.length);
      }
      if (bouldering.gymSpecialsSents.length !=
          session.location.gymSpecialsColors.length) {
        bouldering.fillGymSpecials(session.location.gymSpecialsColors.length);
      }
    }
  }

  void autoSetLocation(snapshot) {
    if (snapshot.hasError) {
      if (session.location.name.isEmpty) {
        session.location =
            context.read<Sessions>().getLastLocation().copyWith();
        log("Fallback get last location: ${session.location.name}");
        autoAddActivities();
        autoSelect();
      }
    }
    if (snapshot.hasData) {
      Location location = snapshot.data!;
      if (location.name.isNotEmpty && session.location.name.isEmpty) {
        session.location = location.copyWith();
        log("Get location via initial menu: ${session.location.name}");
        autoAddActivities();
        autoSelect();
      }
    }
  }

  Future<Location> initialLoading() async {
    Location location = Location("");

    if (mounted) {
      if (widget.session.isNotEmpty) {
        // load the session that was given
        session = context.read<Sessions>().getSession(widget.session);
        notesController.text = session.notes;
        session.editMode = false;
        autoSelect();
      } else {
        // Check for an unsaved draft from a previous session
        final draft = await _loadDraftData();
        if (draft != null && mounted) {
          final restore = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Restore unsaved session?'),
              content: const Text('You have an unsaved session from before.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Discard'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Restore'),
                ),
              ],
            ),
          );
          await _deleteDraft();
          if (restore == true && mounted) {
            setState(() {
              session = draft;
              notesController.text = session.notes;
              _isDirty = true;
            });
            return session.location.copyWith();
          }
        }

        // Step 1: silently try GPS + registered location match
        bool positionFailed = false;
        try {
          session.currentPosition =
              await getPosition().timeout(const Duration(seconds: 5));
          if (mounted) {
            location = context
                .read<LocationPresets>()
                .getLocationFromPosition(session.currentPosition)
                .copyWith();
            log("Silent location detection: ${location.name}");
          }
        } catch (_) {
          positionFailed = true;
        }

        // Step 2: fall back to dialog if no registered location found
        // Skip if onboarding is active to avoid appearing over it
        if (location.name.isEmpty &&
            mounted &&
            context.read<AppUser>().hasSeenOnboarding) {
          _locationDialogPending = true;
          _positionFailed = positionFailed;
          await _showLocationDialog();
          location = session.location.copyWith();
        }
      }
    }
    return location;
  }

  /// Sents of [year] (0 = all years) for the focused activity, grouped per
  /// day: climbing/bouldering at this location, or the focused training board.
  /// The current session is taken from the screen so unsaved sents show up.
  List<TotalSent> sentHistory(int year) {
    final activityName = session.focusActivity.name;
    final isBoard = activityName == jsonActivityTypeTrainingBoard;

    List<Sent> sessionSents(Session s) {
      if (!s.activities.any((a) => a.name == activityName)) return [];
      final activity = s.getActivity(activityName);
      if (!isBoard) return activity.sents;
      return activity.boards
          .where((b) => b.name == session.focusBoard.name)
          .expand((b) => b.sents)
          .toList();
    }

    final relevantSessions = [
      ...sessions.sessions.where((s) =>
          s.id != session.id &&
          (year == 0 || s.date.year == year) &&
          (isBoard || sessions.isSameLocation(s.location, session.location))),
      if (year == 0 || session.date.year == year) session,
    ];

    final List<TotalSent> totalSents = [];
    for (Session s in relevantSessions) {
      final dateKey = DateTime(s.date.year, s.date.month, s.date.day);
      for (Sent sent in sessionSents(s)) {
        final gradeSystem = sent.gradeSystem.isEmpty
            ? boulderingGradingSystems.first
            : sent.gradeSystem;
        final existing = totalSents.cast<TotalSent?>().firstWhere(
            (ts) =>
                ts!.grade == sent.grade &&
                ts.gradeSystem == gradeSystem &&
                ts.date == dateKey,
            orElse: () => null);
        if (existing == null) {
          totalSents.add(TotalSent(sent.grade, gradeSystem,
              style: sent.style, activity: activityName, date: dateKey));
        } else {
          existing.styleAmount
              .update(sent.style, (v) => v + 1, ifAbsent: () => 1);
        }
      }
    }
    return totalSents;
  }

  void changeBoardName(Board board, additionalState) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: board.name),
        "Change board name",
        "enter new board name here",
        "Change");
    if (mounted) {
      if (newName != null) {
        if (board.public || board.previous) {
          // on a change it will be saved as user board
          board = board.toUser().copyWith(name: newName, previous: false);
          context
              .read<ActivityPresets>()
              .addBoard(session.focusActivity, board);
        } else {
          context
              .read<ActivityPresets>()
              .changeBoardName(session.focusActivity, board, newName);
          board.name = newName;
        }
      }
      updateState();
      additionalState(() {});
    }
  }

  void removeBoard(Board board, additionalState) async {
    if (!board.public && !board.previous) {
      // only gets removed if user board
      await context
          .read<ActivityPresets>()
          .removeBoard(session.focusActivity, board);
    }
    if (session.focusBoard == board) {
      session.focusBoard = Board("");
    }

    session
        .getActivity(jsonActivityTypeTrainingBoard)
        .removeBoard(board.name, board.public);
    updateState();
    additionalState(() {});
  }

  void selectBoard(Board board, bool selected) {
    if (session.editMode) {
      if (session.focusBoard.name == board.name || selected) {
        board.isSelected = selected;
      }
    }
    if (board.isSelected && session.focusBoard.name != board.name) {
      session.focusBoard = board;
    } else {
      session.focusBoard = Board("");
    }
    session.selectedGradingSystem = session.focusBoard.gradingSystem;
    updateState();
  }

  void deselectBoard(Board board, additionalState) {
    session
        .getActivity(jsonActivityTypeTrainingBoard)
        .removeBoard(board.name, board.public);
    if (session.focusBoard.name == board.name) {
      session.focusBoard = Board("");
    }
    updateState();
    additionalState(() {});
  }

  void addBoard(Board? board, {String name = ""}) async {
    log("add board");
    if (board != null) {
      if (board.name == "add board") {
        if (name.isEmpty) {
          final newName = await textInputDialog(context,
              TextEditingController(), "Add board", "Training board", "Add");
          if (newName != null) {
            name = newName;
          }
        }
        if (mounted) {
          if (name.isNotEmpty) {
            await context.read<ActivityPresets>().addBoard(
                session.getActivity(jsonActivityTypeTrainingBoard),
                Board(name));
            if (mounted) {
              session
                  .getActivity(jsonActivityTypeTrainingBoard)
                  .addBoard(Board(name));
              Navigator.of(context).pop();
              updateState();
            }
          }
        }
      } else {
        if (session.focusActivity.boardIsDuplicate(board)) {
          alertDialogOK(context, "${board.name} already in list",
              "A board with the name ${board.name} is already in the list.");
        } else {
          session.focusActivity.addBoard(board);
          session.focusBoard = session.focusActivity.boards
              .firstWhere((singleBoard) => board.name == singleBoard.name);
          session.focusActivity.boards
              .firstWhere((singleBoard) => board.name == singleBoard.name)
              .isSelected = true;
          Navigator.of(context).pop();
          updateState();
        }
      }
    }
  }

  void addSent(String grade) {
    if (session.editMode) {
      if (session.selectedStyle.isNotEmpty &&
          session.selectedGradingSystem.isNotEmpty) {
        if (session.focusActivity.name != jsonActivityTypeTrainingBoard) {
          session.focusActivity.sents.add(Sent(
              grade, session.selectedGradingSystem, session.selectedStyle));
        } else {
          if (session.focusBoard.name.isNotEmpty) {
            session.focusBoard.sents.add(Sent(
                grade, session.selectedGradingSystem, session.selectedStyle));
          }
        }
      }
    }
    updateState();
  }

  void addSentName(Sent sent) async {
    if (session.editMode) {
      final newName = await textInputDialog(
          context,
          TextEditingController(text: sent.name),
          "Route name",
          "enter name here",
          "Save");
      if (newName != null) {
        sent.name = newName;
      }
    }
    updateState();
  }

  void removeSent(Sent sent) {
    if (session.editMode) {
      if (session.focusActivity.name != jsonActivityTypeTrainingBoard) {
        session.focusActivity.sents.remove(sent);
      } else {
        if (session.focusBoard.name.isNotEmpty) {
          session.focusBoard.sents.remove(sent);
        }
      }
      updateState();
    }
  }

  List<String> setGradingSystemList() {
    List<String> gradingSystemList = [];
    if (session.focusActivity.name == jsonActivityTypeBouldering) {
      gradingSystemList = boulderingGradingSystems;
      if (!gradingSystemList.contains(session.selectedGradingSystem)) {
        session.selectedGradingSystem = session.location.boulderingGradeSystem;
      }
    }
    if (session.focusActivity.name == jsonActivityTypeClimbing) {
      gradingSystemList = climbingGradingSystems;
      if (!gradingSystemList.contains(session.selectedGradingSystem)) {
        session.selectedGradingSystem = session.location.climbingGradeSystem;
      }
    }
    if (session.focusActivity.name == jsonActivityTypeTrainingBoard) {
      gradingSystemList = boulderingGradingSystems;
      if (!gradingSystemList.contains(session.selectedGradingSystem)) {
        session.selectedGradingSystem = session.focusBoard.gradingSystem;
      }
    }
    if (session.selectedGradingSystem.isEmpty) {
      session.selectedGradingSystem = gradingSystemList.first;
    }
    return gradingSystemList;
  }

  void selectGradingSystem(String gradingSystem) {
    if (session.editMode) {
      session.selectedGradingSystem = gradingSystem;
      if (session.focusActivity.name == jsonActivityTypeTrainingBoard) {
        if (session.focusBoard.name.isNotEmpty) {
          session.focusBoard.gradingSystem = gradingSystem;
          Board newBoard = Board(session.focusBoard.name);
          newBoard.gradingSystem = gradingSystem;
          if (!newBoard.public && !newBoard.previous) {
            // gradingsystem change only gets saved if it is a user board
            context
                .read<ActivityPresets>()
                .changeBoard(session.focusActivity, newBoard);
          }
        }
      }
    }
    updateState();
  }

  List<String> selectStyleList() {
    List<String> styleList = [];

    if (session.focusActivity.name == jsonActivityTypeBouldering ||
        session.focusActivity.name == jsonActivityTypeTrainingBoard) {
      styleList = boulderingStyles;
    }
    if (session.focusActivity.name == jsonActivityTypeClimbing) {
      styleList = climbingStyles;
    }

    if (!styleList.contains(session.selectedStyle) ||
        session.selectedStyle == "") {
      session.selectedStyle = styleList.first;
    }

    return styleList;
  }

  void selectStyle(String style) {
    if (session.editMode) {
      session.selectedStyle = style;
      updateState();
    }
  }

  List<String> setGradeList() {
    List<String> grades = [];
    if (session.focusActivity.name == jsonActivityTypeBouldering) {
      grades = getBoulderingGradingSystemList(session.selectedGradingSystem);
    }
    if (session.focusActivity.name == jsonActivityTypeClimbing) {
      grades = getClimbingGradingSystemList(session.selectedGradingSystem);
    }
    if (session.focusActivity.name == jsonActivityTypeTrainingBoard) {
      grades = getBoulderingGradingSystemList(session.selectedGradingSystem);
    }
    return grades;
  }

  void setLocation() async {
    if (session.editMode) {
      Location? location = await showDialog<Location>(
          context: context,
          builder: (BuildContext context) {
            return LocationDialog(session);
          });
      if (location != null) {
        session.location = location.copyWith();
      }
      autoAddActivities();
      autoSelect();
      updateState();
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => LocationScreen(
                  session.location,
                  editMode: session.editMode,
                )),
      );
    }
  }

  void changeLocation() async {
    if (session.editMode) {
      if (mounted) {
        var selectedLocation = await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (context) => LocationScreen(session.location)),
        );
        if (selectedLocation != null) {
          session.location = selectedLocation;
        }
        autoAddActivities();
        autoSelect();
        updateState();
      }
    }
  }

  void setExertion(double value) {
    if (session.editMode) {
      session.exertionLevel = value;
    }
    updateState();
  }

  void setNotes(String notes) {
    if (session.editMode) {
      session.notes = notes;
    }
    updateState();
  }

  void setDuration(TimeOfDay? result) {
    if (result != null) {
      session.setDuration(result);
      updateState();
    }
  }

  void setTime(TimeOfDay? result) {
    if (result != null) {
      session.setTime(result);
      updateState();
    }
  }

  void setDate(DateTime? result) {
    if (result != null) {
      session.setDate(result);
      updateState();
    }
  }

  bool showSents(Activity activity) {
    return ((activity.name == jsonActivityTypeClimbing) ||
        (activity.name == jsonActivityTypeBouldering &&
            !(session.location.type.contains(jsonLocationTypeGym))) ||
        (activity.name == jsonActivityTypeBouldering &&
            session.location.type.contains(jsonLocationTypeBoulderingGrades)) ||
        (activity.name == jsonActivityTypeTrainingBoard &&
            activity.boards.any((board) => board.isSelected)) ||
        session.focusActivity.sents.isNotEmpty);
  }

  bool showGymGrading() {
    return (session.activities
            .any((a) => a.name == jsonActivityTypeBouldering) &&
        session.getActivity(jsonActivityTypeBouldering).isSelected &&
        session.location.type.contains(jsonLocationTypeGymGrading));
  }

  saveSession() async {
    saving = true;
    updateState();

    // for switching back and forth focus should stay

    focusActivityName = session.focusActivity.name;
    focusWorkoutName = session.focusWorkout.name;
    focusBoardName = session.focusBoard.name;

    // clear some bouldering stuff if it is not displayed
    Activity bouldering = session.getActivity(jsonActivityTypeBouldering);
    if (!showSents(bouldering)) {
      bouldering.sents = [];
    }

    if (!session.location.type.contains(jsonLocationTypeGymGrading)) {
      bouldering.gymGradingFlashes = [];
      bouldering.gymGradingSents = [];
      bouldering.gymGradingAttempts = [];
    }

    // SAVE session
    isSaved = sessions.addSessionFB(session, onError: _handleSaveError);

    // Session was added optimistically in the provider — resolve immediately
    // instead of waiting for the Firestore snapshot (delayed by server timestamp).
    _handleSessionsUpdate();
    updateState();
  }

  /// Called when Firestore rejects a save. Puts the screen back into edit
  /// mode if it still shows that session and offers a retry.
  void _handleSaveError(Session failed, Object error) {
    if (mounted && session.id == failed.id) {
      setState(() {
        saving = false;
        session.editMode = true;
        _isDirty = true;
      });
    }

    final reason = error is FirebaseException ? error.code : error.toString();
    rootMessengerKey.currentState?.showSnackBar(SnackBar(
      content: Text('Session could not be saved ($reason).'),
      duration: const Duration(seconds: 10),
      action: SnackBarAction(
        label: 'Retry',
        onPressed: () {
          if (mounted && session.id == failed.id && session.editMode) {
            saveSession();
          } else {
            sessions.addSessionFB(failed, onError: _handleSaveError);
          }
        },
      ),
    ));
  }

  editSession() async {
    session.editMode = true;

    autoSelect();
    updateState();
  }

  void _handleSessionsUpdate() {
    if (!mounted) return;

    if (saving && sessions.sessionExists(isSaved)) {
      log("ID (switching to view): $isSaved");

      setState(() {
        session = sessions.getSession(isSaved);

        if (focusActivityName.isNotEmpty) {
          session.focusActivity = session.getActivity(focusActivityName);
        }
        if (focusWorkoutName.isNotEmpty) {
          session.focusWorkout =
              session.focusActivity.getWorkout(focusWorkoutName, false);
        }
        if (focusBoardName.isNotEmpty) {
          session.focusBoard = session
              .getActivity(jsonActivityTypeTrainingBoard)
              .getBoard(focusBoardName, false);
        }

        session.editMode = false;
        notesController.text = session.notes;
        autoSelect();
        saving = false;
        _isDirty = false;
      });
      _deleteDraft();
    }
  }

  Future<void> _showLocationDialog() async {
    if (!_locationDialogPending || !mounted) return;
    if (session.location.name.isNotEmpty) {
      _locationDialogPending = false;
      return;
    }
    // Don't show if user is on a different tab
    if (context.read<AppData>().navigationBarIndex != 0) return;
    // Don't show if a screen is pushed on top (settings, user profile, etc.)
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    // Don't show if the drawer is open
    if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) return;

    _locationDialogPending = false;
    Location? selectedLocation = await showDialog<Location>(
        context: context,
        builder: (BuildContext context) {
          return LocationDialog(session, positionFailed: _positionFailed);
        });
    if (mounted && selectedLocation != null) {
      setState(() {
        session.location = selectedLocation.copyWith();
        autoAddActivities();
        autoSelect();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final navIndex = context.read<AppData>().navigationBarIndex;
    // ModalRoute.of registers a route dependency — didChangeDependencies fires
    // when a screen is pushed on top or popped (e.g. settings, user profile)
    final routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (navIndex == 0 && routeIsCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showLocationDialog();
      });
    }
  }

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    notesController.addListener(() {
      if (notesController.text != session.notes) _isDirty = true;
    });
    positionLocation = initialLoading();

    log("Init location: ${session.location.name}");

    _sessions = context.read<Sessions>();
    _sessions.addListener(_handleSessionsUpdate);

    super.initState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && session.editMode && _isDirty) {
      _saveDraft();
    }
  }

  Future<void> _saveDraft() async {
    await writeJson(session.toDraftJson(), fileDraft);
    log("Session draft saved");
  }

  Future<void> _deleteDraft() async {
    final filePath = await path(fileDraft);
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
      log("Session draft deleted");
    }
  }

  Future<Session?> _loadDraftData() async {
    final filePath = await path(fileDraft);
    if (!await File(filePath).exists()) return null;
    final data = await read(filePath);
    if (data.isEmpty) return null;
    return Session.fromDraftJson(Map<String, dynamic>.from(data));
  }

  @override
  build(BuildContext context) {
    context.watch<
        AppData>(); // register dependency so didChangeDependencies fires on nav changes
    return _SessionScreenView(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessions.removeListener(_handleSessionsUpdate);
    locationSearchController.dispose();
    boardSearchController.dispose();
    notesController.dispose();
    super.dispose();
  }
}

class _SessionScreenView extends StatelessWidget {
  final SessionScreenController state;

  const _SessionScreenView(this.state);

  // dialogs

  Future<void> pickDuration() async {
    final currentDuration = state.session.duration ?? 0.0;

    state.setDuration(await showTimePicker(
      helpText: "Pick duration",
      context: state.context,
      initialTime: TimeOfDay(
        hour: currentDuration.truncate(),
        minute:
            ((currentDuration - currentDuration.floorToDouble()) * 60).toInt(),
      ),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    ));
  }

  Future<void> pickTime() async {
    state.setTime(await showTimePicker(
        context: state.context,
        initialTime: TimeOfDay.fromDateTime(state.session.date)));
  }

  Future<void> pickDate() async {
    state.setDate(await showDatePicker(
        context: state.context,
        lastDate: DateTime.now(),
        firstDate: DateTime(2000, 1, 1),
        initialDate: state.session.date));
  }

  Future<Board?> editBoardDialog() {
    return showDialog<Board>(
      context: state.context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            List<Widget> widgets = [];

            widgets.add(const SizedBox(height: 8));

            List<Widget> displayed = [];

            for (Board board in state.session.focusActivity.boards) {
              displayed.add(editBoardButton(
                  [board], board.name.toLowerCase(), additionalState, true));
            }

            if (displayed.isNotEmpty) {
              widgets.add(ExpansionTile(
                title: const Text("Displayed boards"),
                initiallyExpanded: true,
                dense: true,
                children: displayed,
              ));
            }

            List<Widget> boards = [];

            List<Board> allBoards = [];
            for (Activity activity in getAllWorkouts(context)) {
              if (activity.name == jsonActivityTypeTrainingBoard) {
                allBoards.addAll(activity.boards);
              }
            }
            var groupedBoards = groupBySource(
                allBoards, (b) => b.name, (b) => b.public, (b) => b.previous);
            for (var entry in groupedBoards.entries) {
              boards.add(editBoardButton(
                  entry.value, entry.key, additionalState, false));
            }

            if (boards.isNotEmpty) {
              widgets.add(ExpansionTile(
                title: const Text("Boards"),
                initiallyExpanded: true,
                dense: true,
                children: boards,
              ));
            }

            return listDialog(
                "Training boards",
                state.boardSearchController,
                state.setFocus,
                state.boardSearchController.text.isNotEmpty
                    ? 'Add board: ${state.boardSearchController.text}'
                    : 'Add board', () {
              state.addBoard(Board("add board"),
                  name: state.boardSearchController.text);
            }, standardList(widgets), context, additionalState);
          },
        );
      },
    );
  }

  // widget lists

  Widget editBoardButton(List<Board> sources, String groupKey,
      Function additionalState, bool isSelected) {
    final activeIndex = state.activeBoardSourceIndex[groupKey] ?? 0;
    final board = sources[activeIndex.clamp(0, sources.length - 1)];

    List<Widget> iconWidgets = [];
    for (int i = 0; i < sources.length; i++) {
      final isActive = i == activeIndex.clamp(0, sources.length - 1);
      iconWidgets.add(
        GestureDetector(
          onTap: sources.length > 1
              ? () {
                  additionalState(() {
                    state.activeBoardSourceIndex[groupKey] = i;
                  });
                }
              : null,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: isActive
                ? BoxDecoration(
                    color: Theme.of(state.context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Icon(
              sourceIcon(
                  public: sources[i].public, previous: sources[i].previous),
              color: isActive
                  ? Theme.of(state.context).colorScheme.onPrimaryContainer
                  : Theme.of(state.context)
                      .colorScheme
                      .onSurface
                      .withAlpha(100),
              size: 18,
            ),
          ),
        ),
      );
      if (i < sources.length - 1) {
        iconWidgets.add(const SizedBox(width: 2));
      }
    }

    return Card(
      child: ListTile(
        selected: isSelected,
        onTap: () {
          isSelected
              ? state.deselectBoard(board, additionalState)
              : state.addBoard(board);
        },
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...iconWidgets,
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                board.name,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                softWrap: false,
              ),
            )
          ],
        ),
        subtitle: Text(
          "Grading: ${board.gradingSystem}",
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          !board.public && !board.previous
              ? PopupMenuButton<ListTileTitleAlignment>(
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<ListTileTitleAlignment>>[
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: !board.public && !board.previous
                          ? () => state.changeBoardName(board, additionalState)
                          : null,
                      child: const Text("change"),
                    ),
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: () => state.removeBoard(board, additionalState),
                      child: const Text("delete"),
                    ),
                  ],
                )
              : Container()
        ]),
      ),
    );
  }

  sentButton(Sent sent, int count) {
    String countText = "";
    if (count > 1) {
      countText = "${count}x ";
    }
    return FilledButton(
      onPressed: () {
        state.addSentName(sent);
      },
      onLongPress: () {
        state.removeSent(sent);
      },
      style: FilledButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: Theme.of(state.context).brightness == Brightness.light
            ? designSelectionColorLight
            : designSelectionColorDark,
        minimumSize: const Size(32, 32),
      ),
      child: sent.name.isNotEmpty
          ? Text("$countText${sent.grade} ${sent.style} ${sent.name}")
          : Text("$countText${sent.grade} ${sent.style}"),
    );
  }

  Widget buildSentList() {
    var sentWidgets = <Widget>[];

    List<Sent> sents = state.session.focusActivity.sents;

    if (state.session.focusActivity.name == jsonActivityTypeTrainingBoard &&
        state.session.focusBoard.name.isNotEmpty) {
      sents = state.session.focusBoard.sents;
    }

    sents.sort((a, b) {
      int gradeSystemCompare = a.gradeSystem.compareTo(b.gradeSystem);
      if (gradeSystemCompare != 0) {
        return gradeSystemCompare;
      }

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
      List<Widget> rowChildren = [];
      sentHash.forEach((style, sentGrade) {
        int count = sentGrade.length;
        Sent representativeSent = sentGrade.first;
        rowChildren.add(Container(
            padding: const EdgeInsets.all(3),
            child: sentButton(representativeSent, count)));
      });
      if (rowChildren.isNotEmpty) {
        sentWidgets.add(Row(children: rowChildren));
      }
    });

    if (sentWidgets.isEmpty) {
      return Container(
          padding: const EdgeInsets.only(top: 10.0, left: 20.0, right: 20.0),
          child: const Text("(log a sent by selecting a grade below)"));
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: sentWidgets,
      );
    }
  }

  List<Widget> buildSentGradingSystemList() {
    var sentGradingSystemList = <Widget>[];
    List<String> gradingSystemList = state.setGradingSystemList();

    for (var gradingSystem in gradingSystemList) {
      sentGradingSystemList.add(
        Container(
          padding: const EdgeInsets.all(3),
          child: FilterChip(
            label: Text(gradingSystem),
            selected: gradingSystem == state.session.selectedGradingSystem,
            onSelected: (bool selected) {
              state.selectGradingSystem(gradingSystem);
            },
            padding: const EdgeInsets.all(0),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    }
    return sentGradingSystemList;
  }

  List<Widget> buildSentStyleList() {
    var sentStyleList = <Widget>[];
    List<String> styleList = state.selectStyleList();

    for (var style in styleList) {
      sentStyleList.add(
        Container(
          padding: const EdgeInsets.all(3),
          child: FilterChip(
            label: Text(style),
            selected: state.session.selectedStyle == style,
            onSelected: (bool selected) {
              state.selectStyle(style);
            },
            padding: const EdgeInsets.all(0),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    }
    return sentStyleList;
  }

  List<Widget> buildSentGradeList() {
    var sentGradeList = <Widget>[];
    List<String> gradeList = state.setGradeList();

    for (var grade in gradeList) {
      sentGradeList.add(
        Container(
          padding: const EdgeInsets.all(3),
          child: FilledButton(
            onPressed: () {
              state.addSent(grade);
            },
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.all(0),
              minimumSize: const Size(32, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(grade),
          ),
        ),
      );
    }
    return sentGradeList;
  }

  changeModeDialog() {
    alertDialogOKCancel(
        state.context, "Change mode?", "Do you want to switch to edit mode?",
        () {
      state.editSession();
      Navigator.of(state.context).pop();
    });
  }

  Widget generalDateTime() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text("Date/Time:"),
        Wrap(
          spacing: 2.0,
          children: <Widget>[
            FilledButton(
              onPressed:
                  state.session.editMode ? pickDate : () => changeModeDialog(),
              style: state.session.editMode ? null : filledButtonNonEditStyle,
              child: Text(
                  "${state.session.date.year.toString()}-"
                  "${state.session.date.month.toString().padLeft(2, '0')}-"
                  "${state.session.date.day.toString().padLeft(2, '0')} ",
                  style: state.session.editMode ? null : textNonEditStyle),
            ),
            FilledButton(
              onPressed:
                  state.session.editMode ? pickTime : () => changeModeDialog(),
              style: state.session.editMode ? null : filledButtonNonEditStyle,
              child: Text(
                  "${state.session.date.hour.toString().padLeft(2, '0')}:${state.session.date.minute.toString().padLeft(2, '0')}",
                  style: state.session.editMode ? null : textNonEditStyle),
            ),
          ],
        ),
      ],
    );
  }

  Widget generalLocationButton() {
    return Expanded(
        child: Container(
            padding: const EdgeInsets.only(left: 5),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Location:"),
                      state.session.editMode
                          ? TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: const VisualDensity(
                                    horizontal: -4, vertical: -4),
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                state.changeLocation();
                              },
                              child: const Text("edit"))
                          : Container(),
                    ],
                  ),
                  FilledButton(
                      onPressed: state.setLocation,
                      // ,
                      // style: FilledButton.styleFrom(
                      //   backgroundColor: state.session.location.id.isEmpty
                      //       ? warningColor
                      //       : null,
                      // ),
                      child: Row(children: [
                        state.session.location.previous
                            ? const Icon(historyIcon)
                            : state.session.location.public
                                ? const Icon(publicIcon)
                                : state.session.location.id.isEmpty
                                    ? const Icon(geoIcon)
                                    : state.context
                                            .read<LocationPresets>()
                                            .isSaved(state.session.location)
                                        ? const Icon(userIconSaved)
                                        : const Icon(userIconNotSaved),
                        const SizedBox(width: 5),
                        Flexible(
                            child: Text(state.session.location.name,
                                overflow: TextOverflow.ellipsis)),
                      ])),
                ])));
  }

  Widget generalDuration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Duration:"),
        FilledButton(
          onPressed: state.session.editMode ? pickDuration : null,
          child: Text(state.session.duration != null
              ? "${state.session.duration!.truncate()}h${((state.session.duration! - state.session.duration!.floorToDouble()) * 60).toInt()}m"
              : "not set"),
        )
      ],
    );
  }

  Widget generalExertion() {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(state.session.exertionLevel != null
              ? "Exertion: ${borgCR10[state.session.exertionLevel!.toInt() - 1]}"
              : "Exertion: not set"),
          Slider(
            value: state.session.exertionLevel ?? 1,
            min: 1,
            max: 10,
            divisions: 9,
            label: state.session.exertionLevel != null
                ? borgCR10[state.session.exertionLevel!.toInt() - 1]
                : "not set",
            onChanged: state.session.editMode
                ? (double value) => state.setExertion(value)
                : null,
            activeColor:
                state.session.exertionLevel != null ? null : Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget generalNotes() {
    return TextField(
      controller: state.notesController,
      decoration: const InputDecoration(
        labelText: "Notes",
        isDense: true,
      ),
      readOnly: !state.session.editMode,
      onChanged: (String notes) => state.setNotes(notes),
    );
  }

  // main displays

  Widget generalSessionDisplay() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            generalDateTime(),
            generalLocationButton()
            // generalLocationDropdown(),
            // generalLocationEditButton()
          ],
        ),
        (!(state.session.editMode == false &&
                state.session.duration == null &&
                state.session.exertionLevel == null))
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  generalDuration(),
                  generalExertion(),
                ],
              )
            : Container(),
        generalNotes(),
      ],
    );
  }

  Widget chartButton(VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: const Icon(Icons.bar_chart),
    );
  }

  Widget colorChartButton() {
    return chartButton(() => statsDialog(
          state.session.location.name,
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const YearSelector(),
                GymGradingSystemsChart(
                  state.context
                      .read<Sessions>()
                      .locationKey(state.session.location),
                  preferredColors: state.session.location.gymGradingColors,
                  preferredNames: state.session.location.gymGradingNames,
                  showPin: false,
                ),
              ],
            ),
          ),
          state.context,
        ));
  }

  Widget sentChartButton() {
    final isBoard =
        state.session.focusActivity.name == jsonActivityTypeTrainingBoard;
    final title =
        isBoard ? state.session.focusBoard.name : state.session.location.name;

    // history is collected when the chart is built, it copies every session
    return chartButton(() => statsDialog(
          title,
          YearStatsChart((year) {
            final totalSents = state.sentHistory(year);
            final days = totalSents.map((ts) => ts.date).toSet().length;
            return SentBarChart(
              title,
              "${year == 0 ? "all years" : year} "
              "($days ${days == 1 ? "session" : "sessions"})",
              false,
              totalSents,
              showGradeSystemSelector: true,
            );
          }),
          state.context,
        ));
  }

  Widget gymGradingDisplay() {
    Widget colorWidget = const Column();
    if (state.showGymGrading()) {
      colorWidget = Card(
          child: ListTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(child: Text("Gym Grades")),
            colorChartButton(),
            const SizedBox(width: 8),
            const InfoButton(
              title: "Gym Grades",
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow(
                      icon: Icons.flash_on,
                      text: "Flash: completed on the first try"),
                  InfoRow(icon: Icons.flash_off, text: "Sent: completed"),
                  InfoRow(
                      icon: Icons.refresh,
                      text: "Attempt: tried but not completed"),
                  SizedBox(height: 8),
                  Text(
                      "Gym Grades are shown if the location has 'Bouldering with gym grading' enabled."),
                  SizedBox(height: 8),
                  Text("Tap to add."),
                  Text("Long press to remove."),
                ],
              ),
            ),
          ],
        ),
        subtitle: GymGradingDisplay(state.session),
      ));
    }
    return colorWidget;
  }

  Widget trainingBoardDisplay() {
    Widget trainingBoardWidget = Container();

    if (state.session.focusActivity.name == jsonActivityTypeTrainingBoard) {
      List<Widget> trainingBoardsList = [];

      for (var board in state.session.focusActivity.boards) {
        trainingBoardsList.add(Container(
            padding: const EdgeInsets.all(3),
            child: FilterChip(
              label: Row(children: [
                board.previous
                    ? const Icon(historyIcon)
                    : board.public
                        ? const Icon(publicIcon)
                        : state.context
                                .read<ActivityPresets>()
                                .isInUserBoards(board)
                            ? const Icon(userIconSaved)
                            : const Icon(userIconNotSaved),
                Text(board.name)
              ]),
              selected: board.isSelected,
              onSelected: (bool selected) {
                state.selectBoard(board, selected);
              },
              selectedColor: (board == state.session.focusBoard
                  ? Theme.of(state.context).brightness == Brightness.light
                      ? designFocusColorLight
                      : designFocusColorDark
                  : Theme.of(state.context).brightness == Brightness.light
                      ? designSelectionColorLight
                      : designSelectionColorDark),
            )));
      }

      trainingBoardWidget = Card(
          child: ListTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                "Training board",
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                softWrap: false,
              ),
            ),
            if (state.session.editMode) ...[
              InkWell(
                  onTap: () async {
                    await editBoardDialog();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: const Icon(Icons.playlist_add_outlined)),
              const SizedBox(width: 8),
            ],
            const InfoButton(
              title: "Training Board",
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      "Tap a board chip to focus it and log sents for that board."),
                  SizedBox(height: 8),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: "The "),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(Icons.playlist_add_outlined, size: 16),
                    ),
                    TextSpan(
                        text:
                            " button opens the board manager to add or remove boards."),
                  ])),
                  SizedBox(height: 8),
                  Text("Each board stores its own grading system."),
                ],
              ),
            ),
          ],
        ),
        subtitle: SizedBox(
          height: 42,
          child: ListView(
            physics: const ClampingScrollPhysics(),
            shrinkWrap: true,
            scrollDirection: Axis.horizontal,
            children: trainingBoardsList.isNotEmpty
                ? trainingBoardsList
                : [
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Text("(select a board to log sents)"),
                    )
                  ],
          ),
        ),
      ));
    }
    return trainingBoardWidget;
  }

  Widget sentDisplay() {
    Widget sentWidget = Container();
    if (state.showSents(state.session.focusActivity)) {
      sentWidget = Card(
        child: ListTile(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                state.session.focusActivity.name == jsonActivityTypeClimbing
                    ? const Text("Climbing sents")
                    : state.session.focusActivity.name ==
                            jsonActivityTypeBouldering
                        ? const Text("Bouldering sents")
                        : state.session.focusActivity.name ==
                                jsonActivityTypeTrainingBoard
                            ? Text("${state.session.focusBoard.name} sents")
                            : const Text("Sents"),
                const Spacer(),
                sentChartButton(),
                const SizedBox(width: 8),
                const InfoButton(
                  title: "Sents",
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          "Select a grading system and style, then tap a grade button to log a sent."),
                      SizedBox(height: 8),
                      Text("Tap a logged sent to add a route name."),
                      SizedBox(height: 8),
                      Text("Long press a logged sent to delete it."),
                    ],
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: buildSentList(),
                  ),
                ),
                state.session.editMode
                    ? SizedBox(
                        height: 38.0,
                        child: ListView(
                          physics: const ClampingScrollPhysics(),
                          shrinkWrap: true,
                          scrollDirection: Axis.horizontal,
                          children: buildSentGradingSystemList(),
                        ),
                      )
                    : Container(),
                state.session.editMode
                    ? SizedBox(
                        height: 38.0,
                        child: ListView(
                          physics: const ClampingScrollPhysics(),
                          shrinkWrap: true,
                          scrollDirection: Axis.horizontal,
                          children: buildSentStyleList(),
                        ),
                      )
                    : Container(),
                state.session.editMode
                    ? SizedBox(
                        height: 38.0,
                        child: ListView(
                          physics: const ClampingScrollPhysics(),
                          shrinkWrap: true,
                          scrollDirection: Axis.horizontal,
                          children: buildSentGradeList(),
                        ),
                      )
                    : Container(),
              ],
            )),
      );
    }
    return sentWidget;
  }

  Widget sessionForm() {
    return Container(
      padding: const EdgeInsets.only(top: 20.0, left: 20.0, right: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          generalSessionDisplay(),
          gymGradingDisplay(),
          ActivitiesDisplay(state.session, state.updateState),
          ActivityFieldsDisplay(state.session, state.updateState),
          trainingBoardDisplay(),
          sentDisplay(),
          WorkoutsDisplay(state.session, state.updateState),
          ExerciseDisplay(state.session, state.updateState),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
        future: state.positionLocation,
        builder: (BuildContext context, AsyncSnapshot<Location> snapshot) {
          if (snapshot.hasData || snapshot.hasError) {
            state.autoSetLocation(snapshot);
            return Consumer<Sessions>(
                builder: (context, consumerSessions, child) {
              state.sessions = consumerSessions;
              if (!state.saving) {
                return Scaffold(
                  appBar: state.widget.session.isNotEmpty
                      ? AppBar(
                          centerTitle: true,
                          title: state.session.editMode
                              ? const Text("Edit Session")
                              : const Text("View Session"),
                        )
                      : null,
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 80.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          sessionForm(),
                        ],
                      ),
                    ),
                  ),
                  floatingActionButton: FloatingActionButton.extended(
                    // Multiple SessionScreens live side by side in a PageView,
                    // so the default FAB hero tag would collide on route
                    // transitions (e.g. popping back from LocationScreen).
                    heroTag: null,
                    onPressed: () async => state.session.editMode
                        ? state.saveSession()
                        : state.editSession(),
                    label: Text((() {
                      if (state.session.editMode == false) {
                        return "edit session";
                      }
                      if (state.widget.session != "") {
                        return "save session"; // was "change"
                      }
                      return "save session";
                    })()),
                    icon: state.session.editMode
                        ? const Icon(Icons.save)
                        : const Icon(Icons.edit_rounded),
                    //backgroundColor: Colors.white,
                  ),
                );
              } else {
                return const Center(
                  child: NextColorLoader(size: 30, label: "Saving session..."),
                );
              }
            });
          } else {
            log("waiting for location");
            return Center(
              child: NextColorLoader(
                size: 30,
                label: state.widget.session.isEmpty
                    ? "Detecting location..."
                    : "...",
              ),
            );
          }
        });
  }
}
