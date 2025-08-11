import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TeachersPage extends StatelessWidget {
  const TeachersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final teachersRef = FirebaseFirestore.instance.collection('docentes');

    return Scaffold(
      appBar: AppBar(title: const Text("Docentes")),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreateTeacherDialog(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: teachersRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final teachers = snapshot.data!.docs;
          if (teachers.isEmpty)
            return const Center(child: Text("No hay docentes registrados"));

          return ListView.builder(
            itemCount: teachers.length,
            itemBuilder: (context, index) {
              final data = teachers[index].data() as Map<String, dynamic>;
              final asignaturas =
                  (data['asignaturas'] as List?)?.cast<String>() ??
                      const <String>[];
              final grupoTxt = (data['grupoId'] == null ||
                      (data['grupoId'] as String?)?.isEmpty == true)
                  ? 'Sin grupo'
                  : (data['grupoNombre'] ??
                      data['grupoId']); // por si luego guardas el nombre
              return ListTile(
                title: Text(data['nombre'] ?? ''),
                subtitle: Text(
                  "Asignaturas: ${asignaturas.join(', ')}\n"
                  "Correo: ${data['correo'] ?? ''}\n"
                  "Número: ${data['numero'] ?? ''}\n"
                  "Grupo: $grupoTxt",
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Crear docente SIN elegir grupo. Asignaturas multi-select desde lista.
  void _openCreateTeacherDialog(BuildContext context) {
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();

    // catálogo de asignaturas
    final catalogo = const [
      'Matemáticas',
      'Lenguaje',
      'Ciencias',
      'Historia',
      'Educación Física',
      'Inglés',
    ];

    // multi-selección
    String? subjectToAdd;
    final seleccionadas = <String>[];

    void addSubject(void Function(void Function()) setState) {
      if (subjectToAdd != null && !seleccionadas.contains(subjectToAdd)) {
        setState(() => seleccionadas.add(subjectToAdd!));
      }
    }

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text("Nuevo Docente"),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: "Nombre"),
                    ),
                    const SizedBox(height: 10),

                    // Desplegable para seleccionar una asignatura y botón "Agregar"
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: subjectToAdd,
                            items: catalogo
                                .map<DropdownMenuItem<String>>(
                                  (s) => DropdownMenuItem<String>(
                                      value: s, child: Text(s)),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => subjectToAdd = v),
                            decoration: const InputDecoration(
                              labelText: 'Asignatura',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                            onPressed: () => addSubject(setState),
                            child: const Text('Agregar')),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Chips de asignaturas seleccionadas (multi-select)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: seleccionadas
                            .map(
                              (s) => InputChip(
                                label: Text(s),
                                onDeleted: () =>
                                    setState(() => seleccionadas.remove(s)),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    TextField(
                      controller: emailController,
                      decoration: const InputDecoration(labelText: "Correo"),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 10),

                    TextField(
                      controller: phoneController,
                      decoration: const InputDecoration(labelText: "Número"),
                      keyboardType: TextInputType.phone,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancelar")),
              ElevatedButton(
                onPressed: () async {
                  if (nameController.text.trim().isEmpty ||
                      emailController.text.trim().isEmpty ||
                      phoneController.text.trim().isEmpty ||
                      seleccionadas.isEmpty) {
                    return;
                  }

                  await FirebaseFirestore.instance.collection('docentes').add({
                    'nombre': nameController.text.trim(),
                    'asignaturas': seleccionadas, // array!
                    'correo': emailController.text.trim(),
                    'numero': phoneController.text.trim(),
                    'grupoId': null, // sin grupo
                    'grupoNombre': 'Sin grupo', // opcional, para mostrar
                    'createdAt': FieldValue.serverTimestamp(),
                  });

                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text("Guardar"),
              ),
            ],
          );
        },
      ),
    );
  }
}
