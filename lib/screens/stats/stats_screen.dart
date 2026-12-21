import 'package:flutter/material.dart';
import 'package:nextcolor/screens/stats/stats_bouldering_colors_screen.dart';
import 'package:nextcolor/screens/stats/stats_climbing_inside_screen.dart';
import 'package:nextcolor/screens/stats/stats_climbing_outside_screen.dart';
import 'package:nextcolor/screens/stats/stats_general_screen.dart';

class StatScreen extends StatefulWidget {
  const StatScreen({super.key});

  @override
  State<StatScreen> createState() => _StatScreenState();
}

class _StatScreenState extends State<StatScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 0,
          bottom: const TabBar(
            tabs: [
              //Tab(icon: Icon(Icons.info_rounded)),
              Tab(icon: Icon(Icons.bar_chart_rounded)),
              Tab(icon: Icon(Icons.bubble_chart_rounded)),
              Tab(icon: Icon(Icons.house_rounded)),
              Tab(icon: Icon(Icons.sunny)),
              // Tab(icon: Icon(Icons.show_chart_rounded)),
            ],
          ),
          // title: const Text('Numbers111!!'),
        ),
        body: const TabBarView(
          children: [
            //StatsInfoScreen(),
            StatsGeneralScreen(),
            StatsBoulderingColorsScreen(),
            StatsClimbingInsideScreen(),
            StatsClimbingOutsideScreen(),
            // StatsSingleScreen(),
          ],
        ),
      ),
    );
  }
}
