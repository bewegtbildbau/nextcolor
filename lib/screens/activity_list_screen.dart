import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_pendingactivity.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/constants/constants_general.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenController();
}

class _ActivityScreenController extends State<ActivityScreen> {
  Dialogs dialogs = Dialogs();
  Session session = Session();
  List<PendingActivity> pendingActivities = [];
  List<Activity> publicActivitiesForDiff = [];

  String activeFilter = DataType.pending.name;
  final searchController = TextEditingController();

  void updateState() => setState(() {});

  void changeFilter(String filter) {
    setState(() {
      activeFilter = filter;
    });
    if (filter == "flagged") {
      context.read<ActivityPresets>().loadFlaggedActivitiesFB();
    }
  }

  addActivity() async {
    final newName = await textInputDialog(context, TextEditingController(),
        "Add activity", "enter new activity here", "Add");
    if (mounted) {
      if (newName != null) {
        context.read<ActivityPresets>().addActivityFB(Activity(newName,
            setPublic: activeFilter == DataType.public.name ? true : false));
      }
    }
  }

  changeActivityName(Activity activity) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: activity.name),
        "Change activity name",
        "enter new activity name here",
        "Change");
    if (mounted) {
      if (newName != null) {
        context.read<ActivityPresets>().changeActivityName(activity, newName);
      }
    }
  }

  removeActivity(Activity activity) {
    alertDialogOKCancel(context, "Delete ${activity.name}",
        "Do you want to delete the activity ${activity.name}?", () {
      context.read<ActivityPresets>().removeActivityFB(activity);
    });
  }

  changeBoardName(Activity activity, Board board) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: board.name),
        "Change board name",
        "enter new board name here",
        "Change");
    if (mounted) {
      if (newName != null) {
        context
            .read<ActivityPresets>()
            .changeBoardName(activity, board, newName);
      }
    }
  }

  removeBoard(Activity activity, Board board) {
    alertDialogOKCancel(context, "Delete ${board.name}",
        "Do you want to delete the board ${board.name}?", () {
      context.read<ActivityPresets>().removeBoard(activity, board);
    });
  }

  addBoard(Activity activity) async {
    final newName = await textInputDialog(context, TextEditingController(),
        "Add board", "enter new board here", "Add");
    if (mounted) {
      if (newName != null) {
        Board newBoard = Board(newName);
        newBoard.public = (activeFilter == DataType.public.name);
        context.read<ActivityPresets>().addBoard(activity, newBoard);
      }
    }
  }

  addField(Activity activity, Workout workout, Exercise exercise) async {
    Field field = Field("", FieldType.values.first, "");
    Field? newField = await dialogs.fieldDialog(context, field, "Add field");
    if (mounted && newField != null) {
      context
          .read<ActivityPresets>()
          .addField(activity, workout, exercise, newField);
    }
  }

  changeField(Activity activity, Workout workout, Exercise exercise,
      Field field) async {
    Field? newField =
        await dialogs.fieldDialog(context, field, "Change ${field.name}");
    if (mounted && newField != null) {
      context.read<ActivityPresets>().changeField(
          activity,
          workout,
          exercise,
          field,
          Field(dialogs.fieldController.text, dialogs.fieldType,
              dialogs.fieldValueController.text));
    }
  }

  removeField(
      Activity activity, Workout workout, Exercise exercise, Field field) {
    alertDialogOKCancel(context, "Delete ${field.name}",
        "Do you want to delete the field ${field.name}?", () {
      context
          .read<ActivityPresets>()
          .removeField(activity, workout, exercise, field);
    });
  }

  addExercise(Activity activity, Workout workout) async {
    final newName = await textInputDialog(context, TextEditingController(),
        "Add exercise", "enter new exercise here", "Add");
    if (mounted) {
      if (newName != null) {
        context
            .read<ActivityPresets>()
            .addExercise(activity, workout, Exercise(newName));
      }
    }
  }

  changeExerciseName(
      Activity activity, Workout workout, Exercise exercise) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: exercise.name),
        "Change exercise name",
        "enter new exercise name here",
        "Change");
    if (mounted) {
      if (newName != null) {
        context
            .read<ActivityPresets>()
            .changeExerciseName(activity, workout, exercise, newName);
      }
    }
  }

  removeExercise(Activity activity, Workout workout, Exercise exercise) {
    alertDialogOKCancel(context, "Delete ${exercise.name}",
        "Do you want to delete the exercise ${exercise.name}?", () {
      context
          .read<ActivityPresets>()
          .removeExercise(activity, workout, exercise);
    });
  }

  addWorkout(Activity activity) async {
    final newName = await textInputDialog(context, TextEditingController(),
        "Add workout", "enter new workout here", "Add");
    if (mounted) {
      if (newName != null) {
        context.read<ActivityPresets>().addWorkout(activity,
            Workout(newName, setPublic: activeFilter == DataType.public.name));
      }
    }
  }

  changeWorkoutName(Activity activity, Workout workout) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: workout.name),
        "Change workout name",
        "enter new workout name here",
        "Change");
    if (mounted) {
      if (newName != null) {
        context
            .read<ActivityPresets>()
            .changeWorkoutName(activity, workout, newName);
      }
    }
  }

  removeWorkout(Activity activity, Workout workout) {
    alertDialogOKCancel(context, "Delete ${workout.name}",
        "Do you want to delete the workout ${workout.name}?", () {
      context.read<ActivityPresets>().removeWorkout(activity, workout);
    });
  }

  approvePendingActivity(PendingActivity pendingActivity) async {
    pendingActivity.activity.public = true;
    pendingActivity.activity.pending = false;

    final isDuplicate = await context
        .read<ActivityPresets>()
        .isDuplicateFB(pendingActivity.activity);

    if (!mounted) return;

    final name = pendingActivity.activity.workouts.isNotEmpty
        ? pendingActivity.activity.workouts.first.name
        : pendingActivity.activity.name;

    if (isDuplicate) {
      if (pendingActivity.activity.workouts.isNotEmpty) {
        context.read<ActivityPresets>().replaceWorkoutFB(
            context
                .read<ActivityPresets>()
                .getActivity(pendingActivity.activity.name, true),
            pendingActivity.activity.workouts.first);
      }
      context.read<ActivityPresets>().removePendingActivityFB(pendingActivity);
      if (pendingActivity.uid.isNotEmpty) {
        await NotificationsProvider.sendNotification(
          uid: pendingActivity.uid,
          type: jsonNotificationStatusApproved,
          message: "Your suggestion to update '$name' has been approved.",
          relatedType: jsonNotificationRelatedTypeActivity,
        );
      }
    } else {
      bool confirmed = false;
      await alertDialogOKCancel(context, "New workout $name?",
          "Do you want to create the activity ${pendingActivity.activity.name}?",
          () {
        confirmed = true;
      });

      if (!mounted) return;

      if (confirmed) {
        Activity newActivity =
            Activity(pendingActivity.activity.name, setPublic: true);
        if (pendingActivity.activity.workouts.isNotEmpty) {
          newActivity.addWorkout(pendingActivity.activity.workouts.first);
        }
        context.read<ActivityPresets>().addActivityFB(newActivity);
        context
            .read<ActivityPresets>()
            .removePendingActivityFB(pendingActivity);
        if (pendingActivity.uid.isNotEmpty) {
          await NotificationsProvider.sendNotification(
            uid: pendingActivity.uid,
            type: jsonNotificationStatusApproved,
            message: "Your new workout '$name' is now public.",
            relatedType: jsonNotificationRelatedTypeActivity,
          );
        }
      } else {
        pendingActivity.activity.public = false;
        pendingActivity.activity.pending = true;
      }
    }
  }

  removePendingActivity(PendingActivity pendingActivity) async {
    final reason =
        await rejectWithReasonDialog(context, pendingActivity.activity.name);
    if (reason == null || !mounted) return;
    context.read<ActivityPresets>().removePendingActivityFB(pendingActivity);
    if (pendingActivity.uid.isNotEmpty) {
      final name = pendingActivity.activity.workouts.isNotEmpty
          ? pendingActivity.activity.workouts.first.name
          : pendingActivity.activity.name;
      await NotificationsProvider.sendNotification(
        uid: pendingActivity.uid,
        type: jsonNotificationStatusRejected,
        message: "Your workout '$name' was not approved.",
        relatedType: jsonNotificationRelatedTypeActivity,
        reason: reason,
      );
    }
  }

  changeBoardGradingSystem(
      Activity activity, Board board, String gradingSystem) {
    board.gradingSystem = gradingSystem;
    context.read<ActivityPresets>().changeBoard(activity, board);
  }

  setActivities(ActivityPresets activities) {
    publicActivitiesForDiff = activities.publicActivities;
    if (activeFilter == DataType.pending.name) {
      pendingActivities = activities.pendingActivities;
    } else if (activeFilter == DataType.public.name) {
      session.activities = activities.publicActivities;
    } else {
      session.activities = activities.userActivities;
    }
  }

  @override
  Widget build(BuildContext context) => _ActivityScreenView(this);

  @override
  void initState() {
    super.initState();
    searchController.addListener(updateState);
    context.read<ActivityPresets>().listenToPendingActivities();
  }

  @override
  void dispose() {
    searchController.removeListener(updateState);
    searchController.dispose();
    dialogs.dispose();
    super.dispose();
  }
}

class _ActivityScreenView extends StatelessWidget {
  final _ActivityScreenController state;

  const _ActivityScreenView(this.state);

  Widget fieldButton(
      Activity activity, Workout workout, Exercise exercise, Field field) {
    return FilledButton(
        onPressed: () => state.changeField(activity, workout, exercise, field),
        onLongPress: () =>
            state.removeField(activity, workout, exercise, field),
        style: FilledButton.styleFrom(
          minimumSize: const Size(32, 32),
          padding: const EdgeInsets.all(8),
        ),
        child: Text(field.value) // value
        );
  }

  Widget exerciseButton(Activity activity, Workout workout, Exercise exercise) {
    return FilledButton(
      onPressed: () => state.changeExerciseName(activity, workout, exercise),
      onLongPress: () => state.removeExercise(activity, workout, exercise),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.all(8),
        minimumSize: const Size(32, 32),
      ),
      child: Text(exercise.name),
    );
  }

  Widget workoutButton(Workout workout, Activity activity) {
    return FilledButton(
      onPressed: () => state.changeWorkoutName(activity, workout),
      onLongPress: () => state.removeWorkout(activity, workout),
      child: Text(workout.name),
    );
  }

  List<Widget> buildFieldList(
      Activity activity, Workout workout, Exercise exercise) {
    var fieldList = <Widget>[];

    for (var field in exercise.fields) {
      fieldList.add(
        Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Text(field.name),
            fieldButton(activity, workout, exercise, field),
          ],
        ),
      );
    }

    fieldList.add(
      Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilledButton(
            onPressed: () => state.addField(activity, workout, exercise),
            style: FilledButton.styleFrom(
              minimumSize: const Size(32, 32),
              padding: const EdgeInsets.all(8),
            ),
            child: const Text("+"),
          ),
        ],
      ),
    );

    return fieldList;
  }

  List<Widget> buildExerciseList(Activity activity, Workout workout) {
    var exerciseList = <Widget>[];
    var exerciseColumn = <Widget>[];
    var fieldColumn = <Widget>[];

    for (var exercise in workout.exercises) {
      exerciseColumn.add(
        SizedBox(
          height: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [exerciseButton(activity, workout, exercise)],
          ),
        ),
      );
      fieldColumn.add(
        SizedBox(
          height: 68,
          child: Row(children: buildFieldList(activity, workout, exercise)),
        ),
      );
    }

    exerciseList.add(SizedBox(
      height: exerciseColumn.length * 68,
      child: ListView(
        physics: const ClampingScrollPhysics(),
        shrinkWrap: true,
        scrollDirection: Axis.horizontal,
        children: [
          Row(
            children: [
              Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: exerciseColumn),
              Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: fieldColumn),
            ],
          )
        ],
      ),
    ));

    exerciseList.add(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FilledButton(
          onPressed: () => state.addExercise(activity, workout),
          onLongPress: () {},
          child: const Text("add exercise"),
        ),
      ]),
    );

    return exerciseList;
  }

  List<Widget> buildSentGradingSystemList(Activity activity, Board board) {
    var sentGradingSystemList = <Widget>[];
    List<String> gradingSystemList = boulderingGradingSystems;
    String selectedGradingSystem = board.gradingSystem;

    for (var gradingSystem in gradingSystemList) {
      sentGradingSystemList.add(
        Container(
          padding: const EdgeInsets.all(3),
          child: FilterChip(
            label: Text(gradingSystem),
            selected: gradingSystem == selectedGradingSystem,
            onSelected: (bool selected) {
              state.changeBoardGradingSystem(activity, board, gradingSystem);
            },
            // padding: const EdgeInsets.all(0),
            // materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    }
    return sentGradingSystemList;
  }

  List<Widget> buildTrainingBoards(Activity activity) {
    var trainingBoardWidgets = <Widget>[];

    for (var board in activity.boards) {
      trainingBoardWidgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Training board"),
            FilledButton(
              onPressed: () => state.changeBoardName(activity, board),
              onLongPress: () => state.removeBoard(activity, board),
              child: Text(board.name),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 30),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: buildSentGradingSystemList(activity, board)),
                ),
              ],
            ),
          ],
        ),
      );
    }

    trainingBoardWidgets.add(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("Training board"),
        FilledButton(
          onPressed: () => state.addBoard(activity),
          onLongPress: () {},
          child: const Text("add board"),
        ),
      ]),
    );

    return trainingBoardWidgets;
  }

  List<Widget> buildWorkoutList(Activity activity) {
    var workoutWidgets = <Widget>[];
    activity.sortWorkouts();
    for (var workout in activity.workouts) {
      workoutWidgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Workout"),
            workoutButton(workout, activity),
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: buildExerciseList(activity, workout)),
            ),
          ],
        ),
      );
    }

    workoutWidgets.add(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("Workout"),
        FilledButton(
          onPressed: () => state.addWorkout(activity),
          onLongPress: () {},
          child: const Text("add workout"),
        ),
      ]),
    );

    return workoutWidgets;
  }

  List<Widget> buildActivityList(List<Activity> activities) {
    final search = state.searchController.text.toLowerCase();
    final filtered = search.isEmpty
        ? activities
        : activities
            .where((a) => a.name.toLowerCase().contains(search))
            .toList();

    var activityWidgets = <Widget>[];

    for (var activity in filtered) {
      activityWidgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Activity"),
            FilledButton(
              onPressed: () => state.changeActivityName(activity),
              onLongPress: () => state.removeActivity(activity),
              child: Text(activity.name),
            ),
            activity.name == jsonActivityTypeTrainingBoard
                ? Padding(
                    padding: const EdgeInsets.only(left: 30.0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: buildTrainingBoards(activity)),
                  )
                : Container(),
            Padding(
              padding: const EdgeInsets.only(left: 30.0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: buildWorkoutList(activity)),
            ),
          ],
        ),
      );
    }

    activityWidgets.add(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("Activity"),
        FilledButton(
          onPressed: () => state.addActivity(),
          onLongPress: () {},
          child: const Text("add activity"),
        ),
      ]),
    );

    return activityWidgets;
  }

  Widget activitiesListDisplay(List<Activity> activities) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(left: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  shrinkWrap: true,
                  scrollDirection: Axis.vertical,
                  children: buildActivityList(activities),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _pendingActivityDiff(PendingActivity pendingActivity) {
    if (pendingActivity.activity.workouts.isEmpty) {
      return const SizedBox.shrink();
    }
    final pendingWorkout = pendingActivity.activity.workouts.first;

    final publicMatches = state.publicActivitiesForDiff
        .where((a) => a.name == pendingActivity.activity.name);
    if (publicMatches.isEmpty) {
      return Text(
        "New activity · ${pendingWorkout.name}",
        style: TextStyle(color: Colors.green[700], fontSize: 12),
      );
    }
    final publicActivity = publicMatches.first;

    final workoutMatches =
        publicActivity.workouts.where((w) => w.name == pendingWorkout.name);
    if (workoutMatches.isEmpty) {
      return Text(
        "New workout for existing activity",
        style: TextStyle(color: Colors.blue[700], fontSize: 12),
      );
    }
    final publicWorkout = workoutMatches.first;

    final pendingNames = pendingWorkout.exercises.map((e) => e.name).toSet();
    final publicNames = publicWorkout.exercises.map((e) => e.name).toSet();
    final added = pendingNames.difference(publicNames).toList();
    final removed = publicNames.difference(pendingNames).toList();

    if (added.isEmpty && removed.isEmpty) {
      return const Text(
        "No exercise changes",
        style: TextStyle(color: Colors.grey, fontSize: 12),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in added)
          Text("+ $e",
              style: TextStyle(color: Colors.green[700], fontSize: 12)),
        for (final e in removed)
          Text("- $e", style: TextStyle(color: Colors.red[700], fontSize: 12)),
      ],
    );
  }

  List<Widget> buildPendingActivityList(
      List<PendingActivity> pendingActivities) {
    final search = state.searchController.text.toLowerCase();
    final filtered = search.isEmpty
        ? pendingActivities
        : pendingActivities
            .where((p) => p.activity.name.toLowerCase().contains(search))
            .toList();

    var activityWidgets = <Widget>[];

    for (var pendingActivity in filtered) {
      final hasWorkout = pendingActivity.activity.workouts.isNotEmpty;
      activityWidgets.add(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  hasWorkout
                      ? "${pendingActivity.activity.name} · ${pendingActivity.activity.workouts.first.name}"
                      : pendingActivity.activity.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () =>
                        state.approvePendingActivity(pendingActivity),
                    icon: const Icon(Icons.done_rounded),
                  ),
                  IconButton(
                    onPressed: () =>
                        state.removePendingActivity(pendingActivity),
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: _pendingActivityDiff(pendingActivity),
          ),
        ],
      ));
    }

    return activityWidgets;
  }

  Widget flaggedActivitiesDisplay(List<FlaggedActivity> flagged) {
    if (flagged.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 24),
        child: Text("No flagged activities.",
            style: TextStyle(color: Colors.grey)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: flagged.map((fa) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      fa.activity.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    "${fa.flagCount} flag${fa.flagCount == 1 ? '' : 's'}",
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ],
              ),
              ...fa.flags.map((f) {
                final note = (f[jsonNotes] as String?) ?? "";
                final ts = f[jsonTimestamp];
                final timeStr =
                    ts is DateTime ? relativeTime(ts) : "";
                return Padding(
                  padding: const EdgeInsets.only(left: 8, top: 2),
                  child: Text(
                    note.isNotEmpty
                        ? '"$note" — $timeStr'
                        : '(no note) — $timeStr',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                );
              }),
              const Divider(height: 12),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget pendingActivitiesDisplay(List<PendingActivity> pendingActivities) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(left: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  shrinkWrap: true,
                  scrollDirection: Axis.vertical,
                  children: buildPendingActivityList(pendingActivities),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _filterAndSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: state.searchController,
            decoration: const InputDecoration(
              hintText: 'Search...',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    Consumer<ActivityPresets>(
                      builder: (context, act, _) => FilterChip(
                        label: Text('User (${act.userActivityCount})'),
                        selected: state.activeFilter == DataType.user.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.user.name),
                        padding: const EdgeInsets.all(0),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    Consumer<ActivityPresets>(
                      builder: (context, act, _) => FilterChip(
                        label: Text('Public (${act.publicActivityCount})'),
                        selected: state.activeFilter == DataType.public.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.public.name),
                        padding: const EdgeInsets.all(0),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    Consumer<ActivityPresets>(
                      builder: (context, act, _) => FilterChip(
                        label:
                            Text('Pending (${act.pendingActivities.length})'),
                        selected: state.activeFilter == DataType.pending.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.pending.name),
                        padding: const EdgeInsets.all(0),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    Consumer<ActivityPresets>(
                      builder: (context, act, _) => FilterChip(
                        label: Text('Flagged (${act.flaggedActivityCount})'),
                        selected: state.activeFilter == "flagged",
                        onSelected: (_) => state.changeFilter("flagged"),
                        padding: const EdgeInsets.all(0),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
              ),
              if (state.activeFilter == DataType.pending.name)
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Reload pending',
                  onPressed: () => state.context
                      .read<ActivityPresets>()
                      .listenToPendingActivities(),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text("Activities"),
      ),
      body: Consumer<ActivityPresets>(builder: (context, activities, child) {
        state.setActivities(activities);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _filterAndSearch(),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(
                      top: 15, bottom: 80.0, left: 15, right: 15),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (state.activeFilter == DataType.pending.name)
                        pendingActivitiesDisplay(state.pendingActivities)
                      else if (state.activeFilter == "flagged")
                        flaggedActivitiesDisplay(activities.flaggedActivities)
                      else
                        activitiesListDisplay(state.session.activities),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pop(context);
        },
        label: const Text("back"),
        icon: const Icon(Icons.arrow_back),
      ),
    );
  }
}
