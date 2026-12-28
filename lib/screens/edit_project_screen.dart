import 'package:flutter/material.dart';
import 'add_project_screen.dart';

class EditProjectScreen extends StatelessWidget {
  final String projectId;
  const EditProjectScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context) {
    return AddProjectScreen(editProjectId: projectId);
  }
}
