import 'package:flutter/material.dart';
import 'courses_page.dart';
import 'students_page_all.dart';
import 'teachers_page.dart';
import 'groups_page.dart';
import 'activities_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Responsive: más columnas en pantallas grandes
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width >= 1200 ? 4 : width >= 800 ? 3 : 2;

    return Scaffold(
      appBar: AppBar(title: const Text("Panel de Administración")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: GridView.count(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          // >1 = celdas más anchas que altas (más bajitas)
          childAspectRatio: 1.9, // prueba 1.6–2.2 según te guste
          children: [
            _buildMenuButton(context, Icons.school, "Cursos", const CoursesPage()),
            _buildMenuButton(context, Icons.people, "Alumnos", const StudentsPageAll()),
            _buildMenuButton(context, Icons.person, "Docentes", const TeachersPage()),
            _buildMenuButton(context, Icons.group, "Grupos", const GroupsPage()),
            _buildMenuButton(context, Icons.assignment, "Actividades", const ActivitiesPage()),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuButton(BuildContext context, IconData icon, String label, Widget page) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.all(10),
      ),
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 50),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 22)),
        ],
      ),
    );
  }
}
