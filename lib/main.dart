import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/projects_provider.dart';
import 'screens/projects_list_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_service.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => ProjectsProvider(),
      child: const FiberApp(),
    ),
  );
}

class FiberApp extends StatelessWidget {
  const FiberApp({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ProjectsProvider>();

    return MaterialApp(
      title: 'Fiber Installation',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          primary: const Color(0xFF1565C0),
          secondary: const Color(0xFF00897B),
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1565C0),
          foregroundColor: Colors.white,
          elevation: 2,
          centerTitle: false,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2E7D32),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      home: !prov.isInitialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (ApiService.isLoggedIn
              ? const ProjectsListScreen()
              : const LoginScreen()),
    );
  }
}
