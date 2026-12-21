import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_ircra.dart';

class GradeConversionScreen extends StatelessWidget {
  const GradeConversionScreen({super.key});

  static const List<String> _systems = [
    "IRCRA",
    "Fontainebleau",
    "Hueco",
    "French",
    "UIAA",
    "YDS",
    "Ewbank",
    "British Tech",
    "Brazilian",
    "Saxon",
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Grade Conversion")),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _buildTable(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    const int minIrcra = 1;
    const int maxIrcra = 33;

    final headerStyle = TextStyle(
      fontWeight: FontWeight.bold,
      color: Theme.of(context).colorScheme.primary,
      fontSize: 13,
    );
    const cellStyle = TextStyle(fontSize: 12);
    const gapStyle = TextStyle(fontSize: 12, color: Colors.grey);

    final columns = _systems
        .map(
          (s) => DataColumn(
            label: Tooltip(
              message: s,
              child: SizedBox(
                width: 72,
                child: Text(
                  s,
                  style: headerStyle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        )
        .toList();

    final rows = List.generate(maxIrcra - minIrcra + 1, (index) {
      final ircra = minIrcra + index;

      final cells = _systems.map((system) {
        if (system == "IRCRA") {
          return DataCell(Text(ircra.toString(), style: cellStyle));
        }
        final directs = allDirectGradesForIrcra(ircra, system);
        if (directs.isNotEmpty) {
          return DataCell(Text(directs.join(" / "), style: cellStyle));
        }
        final nearest = convertFromIRCRA(ircra, system);
        if (nearest != null) {
          return DataCell(Text(nearest, style: gapStyle));
        }
        return const DataCell(Text("-"));
      }).toList();

      final isOdd = index.isOdd;
      return DataRow(
        color: isOdd
            ? WidgetStateProperty.all(
                Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withAlpha(80),
              )
            : null,
        cells: cells,
      );
    });

    return DataTable(
      columnSpacing: 16,
      headingRowHeight: 40,
      dataRowMinHeight: 32,
      dataRowMaxHeight: 32,
      columns: columns,
      rows: rows,
    );
  }
}
