import 'package:flutter/material.dart';

Widget searchField(TextEditingController searchController, Function setFocus,
    Function additionalState, BuildContext context) {
  return SearchBar(
    controller: searchController,
    hintText: 'Search or add ...',
    leading: const Icon(Icons.search_rounded),
    trailing: [
      IconButton(
          icon: const Icon(Icons.clear_rounded),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onPressed: () {
            FocusScope.of(context).unfocus();
            additionalState(() {
              setFocus(false);
              searchController.clear();
            });
          })
    ],
    shape: WidgetStateProperty.all(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    backgroundColor: WidgetStateProperty.all(
      Theme.of(context).colorScheme.surfaceContainerHighest,
    ),
    elevation: WidgetStateProperty.all(0),
    shadowColor: WidgetStateProperty.all(Colors.transparent),
    surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
    constraints: const BoxConstraints(
      minHeight: 40,
      maxHeight: 40,
    ),
    padding: WidgetStateProperty.all(
      const EdgeInsets.only(left: 12, right: 4),
    ),
    onChanged: (value) {
      additionalState(() {
        setFocus(true);
      });
    },
    onTap: () {
      additionalState(() {
        setFocus(true);
      });
    },
    onSubmitted: (value) {
      additionalState(() {
        setFocus(false);
      });
    },
  );
}
