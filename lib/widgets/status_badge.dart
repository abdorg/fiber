import 'package:flutter/material.dart';
import '../models/project.dart';

class StatusBadge extends StatelessWidget {
  final ProjectStatus status;

  const StatusBadge({super.key, required this.status});

  Color get _backgroundColor {
    switch (status) {
      case ProjectStatus.finInstallation:
        return const Color(0xFF4CAF50);
      case ProjectStatus.injoignable:
        return const Color(0xFF90A4AE);
      case ProjectStatus.blocageInstallation:
        return const Color(0xFFF44336);
      case ProjectStatus.besoinNapFat:
        return const Color(0xFFFF9800);
      case ProjectStatus.planifier:
        return const Color(0xFF8E24AA);
      case ProjectStatus.enCours:
        return const Color(0xFF2196F3);
      case ProjectStatus.enAttente:
        return Colors.transparent;
    }
  }

  Color get _textColor {
    if (status == ProjectStatus.enAttente) return Colors.transparent;
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    if (status == ProjectStatus.enAttente) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: _textColor,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
