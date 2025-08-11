import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class StudentForm extends StatefulWidget {
  final String courseId;
  final String? studentId;
  final Map<String, dynamic>? existingData;
  const StudentForm({super.key, required this.courseId, this.studentId, this.existingData});

  @override
  State<StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends State<StudentForm> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existingData != null) {
      _nameController.text = widget.existingData!['name'] ?? '';
      _emailController.text = widget.existingData!['email'] ?? '';
    }
  }

  Future<void> _save() async {
    final data = {
      'name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'role': 'student',
      'courses': [widget.courseId],
    };
    if (widget.studentId == null) {
      await FirebaseFirestore.instance.collection('users').add(data);
    } else {
      await FirebaseFirestore.instance.collection('users').doc(widget.studentId).update(data);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.studentId == null ? "Nuevo Alumno" : "Editar Alumno"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _nameController, decoration: const InputDecoration(labelText: "Nombre")),
          TextField(controller: _emailController, decoration: const InputDecoration(labelText: "Email")),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
        ElevatedButton(onPressed: _save, child: const Text("Guardar")),
      ],
    );
  }
}
