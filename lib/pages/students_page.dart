import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class StudentsPage extends StatelessWidget {
  final String courseId;
  final String courseName;
  const StudentsPage({super.key, required this.courseId, required this.courseName});

  void _createOrEditStudent(BuildContext context, {String? studentId, Map<String, dynamic>? data}) {
    final nameController = TextEditingController(text: data?['name'] ?? '');
    final emailController = TextEditingController(text: data?['email'] ?? '');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(studentId == null ? "Nuevo Alumno" : "Editar Alumno"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: "Nombre")),
            TextField(controller: emailController, decoration: const InputDecoration(labelText: "Email")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty && emailController.text.isNotEmpty) {
                final studentData = {
                  'name': nameController.text.trim(),
                  'email': emailController.text.trim(),
                  'courseId': courseId,
                  'createdAt': FieldValue.serverTimestamp(),
                };

                if (studentId == null) {
                  await FirebaseFirestore.instance.collection('alumnos').add(studentData);
                } else {
                  await FirebaseFirestore.instance.collection('alumnos').doc(studentId).update(studentData);
                }
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Guardar"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentsRef = FirebaseFirestore.instance
        .collection('alumnos')
        .where('courseId', isEqualTo: courseId);

    return Scaffold(
      appBar: AppBar(title: Text("Alumnos - $courseName")),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _createOrEditStudent(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: studentsRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final students = snapshot.data!.docs;
          if (students.isEmpty) {
            return const Center(child: Text("No hay alumnos en este curso"));
          }
          return ListView.builder(
            itemCount: students.length,
            itemBuilder: (context, index) {
              final student = students[index];
              final data = student.data() as Map<String, dynamic>;
              return ListTile(
                title: Text(data['name'] ?? ''),
                subtitle: Text(data['email'] ?? ''),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => _createOrEditStudent(context, studentId: student.id, data: data),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => student.reference.delete(),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
