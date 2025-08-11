import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'question_editor.dart';

class ActivitiesPage extends StatefulWidget {
  const ActivitiesPage({super.key});

  @override
  State<ActivitiesPage> createState() => _ActivitiesPageState();
}

class _ActivitiesPageState extends State<ActivitiesPage> {
  String? _selectedGroupId;

  @override
  Widget build(BuildContext context) {
    final gruposRef = FirebaseFirestore.instance.collection('grupos').orderBy('createdAt');

    return Scaffold(
      appBar: AppBar(title: const Text('Actividades')),
      floatingActionButton: _selectedGroupId == null
          ? null
          : FloatingActionButton(
              onPressed: _openCreateOrEditDialog,
              child: const Icon(Icons.add),
            ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          // Selector de grupo
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StreamBuilder<QuerySnapshot>(
              stream: gruposRef.snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final items = snapshot.data!.docs.map((g) {
                  final d = g.data() as Map<String, dynamic>;
                  final label = (d['grado'] ?? d['nombre'] ?? g.id).toString();
                  return DropdownMenuItem<String>(
                    value: g.id,
                    child: Text(label),
                  );
                }).toList();
                return DropdownButtonFormField<String>(
                  value: _selectedGroupId,
                  items: items,
                  onChanged: (v) => setState(() => _selectedGroupId = v),
                  decoration: const InputDecoration(
                    labelText: 'Selecciona un grupo',
                    border: OutlineInputBorder(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _selectedGroupId == null
                ? const Center(child: Text('Elige un grupo para ver/crear actividades'))
                : StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('activities')
                        .where('grupoId', isEqualTo: _selectedGroupId)
                        //.orderBy('createdAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}'));
                      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                      final docs = snapshot.data!.docs;
                      if (docs.isEmpty) return const Center(child: Text('No hay actividades todavía'));

                      return ListView.builder(
                        itemCount: docs.length,
                        itemBuilder: (context, i) {
                          final doc = docs[i];
                          final data = doc.data() as Map<String, dynamic>;
                          final titulo = (data['titulo'] ?? '').toString();
                          final asignatura = (data['asignatura'] ?? '').toString();
                          final dueAt = (data['dueAt'] as Timestamp?)?.toDate();
                          final publicada = (data['publicada'] ?? false) as bool;
                          final puntos = (data['puntosPorPregunta'] ?? 10) as int;
                          final limite = (data['limiteSegs'] ?? 0) as int;

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: ListTile(
                              leading: Icon(publicada ? Icons.check_circle : Icons.radio_button_unchecked,
                                  color: publicada ? Colors.green : null),
                              title: Text(titulo),
                              subtitle: Text([
                                'Asignatura: $asignatura',
                                if (dueAt != null) 'Entrega: ${_fmtDate(dueAt)}',
                                'Puntos/pregunta: $puntos',
                                if (limite > 0) 'Límite: $limite s'
                              ].join(' • ')),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => QuestionEditor(activityId: doc.id, activityTitle: titulo),
                                  ),
                                );
                              },
                              trailing: Wrap(
                                spacing: 8,
                                children: [
                                  IconButton(
                                    tooltip: 'Duplicar',
                                    icon: const Icon(Icons.copy),
                                    onPressed: () => _duplicateActivity(doc.id, data),
                                  ),
                                  IconButton(
                                    tooltip: 'Editar',
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => _openCreateOrEditDialog(activityId: doc.id, existing: data),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar',
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => doc.reference.delete(),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _duplicateActivity(String activityId, Map<String, dynamic> data) async {
    // duplica el documento y sus preguntas
    final col = FirebaseFirestore.instance.collection('activities');
    final newDoc = await col.add({
      ...data,
      'titulo': '${data['titulo']} (copia)',
      'publicada': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final qs = await col.doc(activityId).collection('questions').get();
    for (final q in qs.docs) {
      await newDoc.collection('questions').add(q.data());
    }
  }

  Future<void> _openCreateOrEditDialog({String? activityId, Map<String, dynamic>? existing}) async {
    final tituloCtrl = TextEditingController(text: (existing?['titulo'] ?? '').toString());
    final asignaturas = const ['Matemáticas', 'Lenguaje', 'Ciencias', 'Historia', 'Educación Física', 'Inglés'];
    String? asignatura = (existing?['asignatura'] as String?);
    DateTime? dueAt = (existing?['dueAt'] as Timestamp?)?.toDate();
    bool publicada = (existing?['publicada'] ?? false) as bool;
    int puntos = (existing?['puntosPorPregunta'] ?? 10) as int;
    int limite = (existing?['limiteSegs'] ?? 0) as int;

    // traer nombre del grupo seleccionado para guardarlo denormalizado
    String grupoNombre = '';
    if (_selectedGroupId != null) {
      final g = await FirebaseFirestore.instance.collection('grupos').doc(_selectedGroupId).get();
      grupoNombre = (g.data()?['grado'] ?? '').toString();
    }

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: Text(activityId == null ? 'Nueva actividad' : 'Editar actividad'),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: tituloCtrl, decoration: const InputDecoration(labelText: 'Título')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: asignatura,
                    items: asignaturas
                        .map<DropdownMenuItem<String>>((s) => DropdownMenuItem<String>(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setStateDialog(() => asignatura = v),
                    decoration: const InputDecoration(labelText: 'Asignatura'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.event),
                          label: Text(dueAt == null ? 'Elegir fecha entrega' : 'Entrega: ${_fmtDate(dueAt!)}'),
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dueAt ?? now,
                              firstDate: DateTime(now.year - 1),
                              lastDate: DateTime(now.year + 3),
                            );
                            if (picked != null) setStateDialog(() => dueAt = picked);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: puntos.toString(),
                          decoration: const InputDecoration(labelText: 'Puntos por pregunta'),
                          keyboardType: TextInputType.number,
                          onChanged: (v) => puntos = int.tryParse(v) ?? 10,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: limite.toString(),
                          decoration: const InputDecoration(labelText: 'Límite por pregunta (segundos, 0 = sin)'),
                          keyboardType: TextInputType.number,
                          onChanged: (v) => limite = int.tryParse(v) ?? 0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    value: publicada,
                    onChanged: (v) => setStateDialog(() => publicada = v),
                    title: const Text('Publicar (visible para alumnos)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: () async {
                  if (tituloCtrl.text.trim().isEmpty || asignatura == null || _selectedGroupId == null) return;

                  final data = {
                    'titulo': tituloCtrl.text.trim(),
                    'asignatura': asignatura,
                    'grupoId': _selectedGroupId,
                    'grupoNombre': grupoNombre,
                    'teacherId': FirebaseAuth.instance.currentUser?.uid,
                    'dueAt': dueAt == null ? null : Timestamp.fromDate(dueAt!),
                    'publicada': publicada,
                    'puntosPorPregunta': puntos,
                    'limiteSegs': limite,
                    'createdAt': FieldValue.serverTimestamp(),
                  };

                  final col = FirebaseFirestore.instance.collection('activities');
                  if (activityId == null) {
                    await col.add(data);
                  } else {
                    await col.doc(activityId).update(data);
                  }

                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
  }
}
