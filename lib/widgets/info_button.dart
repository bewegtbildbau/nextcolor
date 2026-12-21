import 'package:flutter/material.dart';
import 'package:nextcolor/utils/dialogs.dart';

class InfoButton extends StatelessWidget {
  final String title;
  final Widget content;

  const InfoButton({super.key, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => infoDialog(context, title, content),
      borderRadius: BorderRadius.circular(12),
      child: const Icon(Icons.info_outline_rounded, size: 18),
    );
  }
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const InfoRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
