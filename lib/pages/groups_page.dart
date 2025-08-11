import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  // Catálogo de asignaturas (ajústalo si quieres)
  final List<String> _subjects = const [
    'Matemáticas',
    'Lenguaje',
    'Ciencias',
    'Historia',
    'Educación Física',
    'Inglés',
  ];

  @override
  Widget build(BuildContext context) {
    final groupsRef =
        FirebaseFirestore.instance.collection('grupos').orderBy('createdAt');

    return Scaffold(
      appBar: AppBar(title: const Text('Grupos')),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddGroupDialog,
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: groupsRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No hay grupos'));
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              final grado = (data['grado'] ?? '').toString();
              final docenteNombre = (data['docenteNombre'] ?? '')
                  .toString(); // <- usamos el nombre
              final asignaturas =
                  (data['asignaturas'] as List?)?.cast<String>() ?? const [];

              return ListTile(
                title: Text(grado),
                subtitle: Text(
                  'Docente: ${docenteNombre.isEmpty ? '—' : docenteNombre}\n'
                  'Asignaturas: ${asignaturas.join(', ')}',
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Trae docentes: id, nombre, asignaturas
  Future<List<Map<String, dynamic>>> _getTeachers() async {
    final snap = await FirebaseFirestore.instance
        .collection('docentes')
        .orderBy('createdAt', descending: true)
        .get();
    return snap.docs
        .map((d) => {
              'id': d.id,
              'nombre': (d.data()['nombre'] ?? '') as String,
              'asignaturas':
                  ((d.data()['asignaturas'] as List?)?.cast<String>()) ??
                      <String>[],
            })
        .toList();
  }

  void _showAddGroupDialog() {
    showDialog(
      context: context,
      builder: (context) {
        // Estado LOCAL del diálogo (siempre limpio al abrir)
        final _formKey = GlobalKey<FormState>();
        String? selectedGrade;
        String? selectedTeacherId;
        String? selectedTeacherName;
        final Set<String> selectedSubjects = {};

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> _onTeacherChange(
                String? value, List<Map<String, dynamic>> teachers) async {
              setStateDialog(() => selectedTeacherId = value);
              if (value == null) return;

              // buscar nombre en la lista ya cargada
              final t = teachers.firstWhere((e) => e['id'] == value);
              selectedTeacherName = t['nombre'] as String;

              // marcar asignaturas del docente
              final asigs = (t['asignaturas'] as List<String>);
              setStateDialog(() {
                selectedSubjects
                  ..clear()
                  ..addAll(asigs.where((s) => _subjects.contains(s)));
              });
            }

            Future<void> _saveGroup() async {
              if (!_formKey.currentState!.validate()) return;
              if (selectedTeacherId == null) return;

              // 1) crear grupo con docenteNombre
              final groupData = {
                'grado': selectedGrade, // ej: "1° Básico"
                'docenteId': selectedTeacherId,
                'docenteNombre':
                    selectedTeacherName ?? '', // <- guardamos nombre
                'asignaturas': selectedSubjects.toList(),
                'createdAt': FieldValue.serverTimestamp(),
              };
              final ref =
                  await FirebaseFirestore.instance.collection('grupos').add(
                        groupData,
                      );

              // 2) actualizar docente con grupoId y grupoNombre
              await FirebaseFirestore.instance
                  .collection('docentes')
                  .doc(selectedTeacherId)
                  .update({
                'grupoId': ref.id,
                'grupoNombre': selectedGrade, // guardamos el texto del grado
              });

              if (context.mounted) Navigator.pop(context);
            }

            return AlertDialog(
              title: const Text('Nuevo Grupo'),
              content: SizedBox(
                width: 420,
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _getTeachers(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final teachers = snapshot.data!;

                    return Form(
                      key: _formKey,
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            DropdownButtonFormField<String>(
                              decoration:
                                  const InputDecoration(labelText: 'Grado'),
                              value: selectedGrade,
                              items: List.generate(
                                8,
                                (index) => DropdownMenuItem(
                                  value: '${index + 1}° Básico',
                                  child: Text('${index + 1}° Básico'),
                                ),
                              ),
                              onChanged: (v) =>
                                  setStateDialog(() => selectedGrade = v),
                              validator: (v) =>
                                  v == null ? 'Selecciona un grado' : null,
                            ),
                            const SizedBox(height: 10),

                            // Docente: al cambiar, setea nombre y asignaturas
                            DropdownButtonFormField<String>(
                              decoration:
                                  const InputDecoration(labelText: 'Docente'),
                              value: selectedTeacherId,
                              items: teachers
                                  .map<DropdownMenuItem<String>>(
                                    (t) => DropdownMenuItem<String>(
                                      value: t['id'] as String,
                                      child: Text(t['nombre'] as String),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => _onTeacherChange(v, teachers),
                              validator: (v) =>
                                  v == null ? 'Selecciona un docente' : null,
                            ),
                            const SizedBox(height: 10),

                            const Text('Asignaturas',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            Column(
                              children: _subjects.map((subject) {
                                final selected =
                                    selectedSubjects.contains(subject);
                                return CheckboxListTile(
                                  title: Text(subject),
                                  value: selected,
                                  onChanged: (checked) {
                                    setStateDialog(() {
                                      if (checked == true) {
                                        selectedSubjects.add(subject);
                                      } else {
                                        selectedSubjects.remove(subject);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar')),
                ElevatedButton(
                    onPressed: _saveGroup, child: const Text('Guardar')),
              ],
            );
          },
        );
      },
    );
  }
}
