import 'package:flutter/material.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:provider/provider.dart';

class YearSelector extends StatefulWidget {
  const YearSelector({
    super.key,
  });

  @override
  State<YearSelector> createState() => _YearSelectorState();
}

class _YearSelectorState extends State<YearSelector> {
  List<int> years = [];
  List<Widget> yearButtons = [];
  int year = DateTime.now().year;

  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    // start at the newest years on the right
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    year = context.read<AppData>().statsYear;

    years = [DateTime.now().year];

    // year == 0 is the "All" sentinel — don't add it to the real years list
    if (year != 0 && !years.contains(year)) {
      years.add(year);
    }

    context.read<Sessions>().sessions.forEach((session) {
      if (!years.contains(session.date.year)) {
        if (years.first < session.date.year) {
          years.insert(0, session.date.year);
        } else {
          years.add(session.date.year);
        }
      }
    });

    years.sort();

    yearButtons = [];

    for (var y in years) {
      yearButtons.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
        child: FilterChip(
            selected: y == year,
            onSelected: (bool selected) {
              setState(() {
                context.read<AppData>().setStatsYear(y);
              });
            },
            label: Text(y.toString())),
      ));
    }

    // "All years" chip (sentinel value 0)
    yearButtons.add(Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
      child: FilterChip(
          selected: year == 0,
          onSelected: (bool selected) {
            setState(() {
              context.read<AppData>().setStatsYear(0);
            });
          },
          label: const Text("All")),
    ));

    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, right: 8, left: 8, bottom: 8),
          child: Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            thickness: 6,
            radius: const Radius.circular(10),
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: yearButtons,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
