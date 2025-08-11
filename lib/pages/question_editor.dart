import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class QuestionEditor extends StatelessWidget {
  final String activityId;
  final String activityTitle;
  const QuestionEditor({super.key, required this.activityId, required this.activityTitle});

  @override
  Widget build(BuildContext context) {
    final col = FirebaseFirestore.instance
        .collection('activities')
        .doc(activityId)
        .collection('questions')
        .orderBy('createdAt', descending: true);

    return Scaffold(
      appBar: AppBar(title: Text('Preguntas · $activityTitle')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openQuestionDialog(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: col.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No hay preguntas aún'));

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              final stem = (data['enunciado'] ?? '').toString();
              final opciones = (data['opciones'] as List?)?.cast<String>() ?? const [];
              final correcta = (data['correcta'] ?? 0) as int;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text(stem),
                  subtitle: Text(List.generate(opciones.length, (idx) {
                    final pref = idx == correcta ? '✔ ' : '• ';
                    return '$pref${opciones[idx]}';
                  }).join('\n')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Editar',
                        icon: const Icon(Icons.edit),
                        onPressed: () => _openQuestionDialog(context, qId: doc.id, existing: data),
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
    );
  }

  Future<void> _openQuestionDialog(BuildContext context, {String? qId, Map<String, dynamic>? existing}) async {
    final stemCtrl = TextEditingController(text: (existing?['enunciado'] ?? '').toString());
    String tipo = (existing?['tipo'] ?? 'opcion_multiple') as String; // 'opcion_multiple' | 'verdadero_falso'
    List<String> opts = ((existing?['opciones'] as List?)?.cast<String>() ??
            (tipo == 'verdadero_falso' ? <String>['Verdadero', 'Falso'] : <String>['', '', '', '']))
        .toList();
    int correcta = (existing?['correcta'] as int?) ?? 0;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          void ensureOptionsByType() {
            if (tipo == 'verdadero_falso') {
              opts = ['Verdadero', 'Falso'];
              if (correcta < 0 || correcta > 1) correcta = 0;
            } else {
              if (opts.length != 4) {
                final current = List<String>.from(opts);
                opts = List<String>.filled(4, '');
                for (var i = 0; i < current.length && i < 4; i++) {
                  opts[i] = current[i];
                }
              }
            }
          }

          ensureOptionsByType();

          return AlertDialog(
            title: Text(qId == null ? 'Nueva pregunta' : 'Editar pregunta'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // tipo
                    DropdownButtonFormField<String>(
                      value: tipo,
                      items: const [
                        DropdownMenuItem(value: 'opcion_multiple', child: Text('Opción múltiple')),
                        DropdownMenuItem(value: 'verdadero_falso', child: Text('Verdadero / Falso')),
                      ],
                      onChanged: (v) => setStateDialog(() => tipo = v ?? 'opcion_multiple'),
                      decoration: const InputDecoration(labelText: 'Tipo'),
                    ),
                    const SizedBox(height: 12),

                    TextField(controller: stemCtrl, decoration: const InputDecoration(labelText: 'Enunciado')),
                    const SizedBox(height: 12),

                    for (int i = 0; i < opts.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                onChanged: (v) => opts[i] = v,
                                controller: TextEditingController(text: opts[i])
                                  ..selection = TextSelection.fromPosition(
                                    TextPosition(offset: opts[i].length),
                                  ),
                                decoration: InputDecoration(labelText: 'Opción ${i + 1}'),
                                enabled: tipo != 'verdadero_falso', // fijo para V/F
                              ),
                            ),
                            const SizedBox(width: 8),
                            Radio<int>(
                              value: i,
                              groupValue: correcta,
                              onChanged: (v) => setStateDialog(() => correcta = v ?? 0),
                            ),
                            const Text('Correcta'),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: () async {
                  if (stemCtrl.text.trim().isEmpty || opts.any((o) => o.trim().isEmpty)) return;

                  final data = {
                    'tipo': tipo,
                    'enunciado': stemCtrl.text.trim(),
                    'opciones': opts.map((e) => e.trim()).toList(),
                    'correcta': correcta,
                    'createdAt': FieldValue.serverTimestamp(),
                  };

                  final ref = FirebaseFirestore.instance
                      .collection('activities')
                      .doc(activityId)
                      .collection('questions');

                  if (qId == null) {
                    await ref.add(data);
                  } else {
                    await ref.doc(qId).update(data);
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
