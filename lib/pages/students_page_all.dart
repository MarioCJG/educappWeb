import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../firebase_options.dart';

class StudentsPageAll extends StatefulWidget {
  const StudentsPageAll({super.key});

  @override
  State<StudentsPageAll> createState() => _StudentsPageAllState();
}

class _StudentsPageAllState extends State<StudentsPageAll> {
  FirebaseApp? _secondaryApp; // para crear cuentas sin cerrar tu sesión
  late FirebaseAuth _secondaryAuth;

  Future<void> _ensureSecondary() async {
    if (_secondaryApp != null) return;
    _secondaryApp = await Firebase.initializeApp(
      name: 'secondary',
      options: DefaultFirebaseOptions.currentPlatform,
    );
    _secondaryAuth = FirebaseAuth.instanceFor(app: _secondaryApp!);
  }

  // Dialogo para crear alumno
  void _createStudentDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController(); // puedes autogenerar si prefieres
    String? selectedGrade;
    String? selectedGroupId;
    String? selectedGroupName;

    final List<String> grades = const [
      '4° Básico',
      '5° Básico',
      '6° Básico',
      '7° Básico',
      '8° Básico',
    ];

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Nuevo Alumno'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    const SizedBox(height: 10),
                    // Grado 4º-8º
                    DropdownButtonFormField<String>(
                      value: selectedGrade,
                      items: grades
                          .map((g) => DropdownMenuItem<String>(
                              value: g, child: Text(g)))
                          .toList(),
                      onChanged: (v) => setStateDialog(() => selectedGrade = v),
                      decoration: const InputDecoration(
                        labelText: 'Grado (4°–8°)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Grupo
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('grupos')
                          .orderBy('createdAt', descending: false)
                          .snapshots(),
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const LinearProgressIndicator();
                        }
                        final items = snap.data!.docs.map((d) {
                          final data = d.data() as Map<String, dynamic>;
                          final label = (data['grado'] ?? d.id).toString();
                          return DropdownMenuItem<String>(
                            value: d.id,
                            child: Text(label),
                            onTap: () => selectedGroupName = label,
                          );
                        }).toList();
                        return DropdownButtonFormField<String>(
                          value: selectedGroupId,
                          items: items,
                          onChanged: (v) =>
                              setStateDialog(() => selectedGroupId = v),
                          decoration: const InputDecoration(
                            labelText: 'Grupo',
                            border: OutlineInputBorder(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: emailCtrl,
                      decoration: const InputDecoration(labelText: 'Correo'),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Contraseña temporal'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'El alumno deberá cambiarla en su primer inicio.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty ||
                      emailCtrl.text.trim().isEmpty ||
                      passCtrl.text.trim().isEmpty ||
                      selectedGrade == null ||
                      selectedGroupId == null) {
                    return;
                  }

                  try {
                    // 1) crear cuenta en app secundaria (no cierra tu sesión)
                    await _ensureSecondary();
                    final cred =
                        await _secondaryAuth.createUserWithEmailAndPassword(
                      email: emailCtrl.text.trim(),
                      password: passCtrl.text.trim(),
                    );
                    final uid = cred.user!.uid;

                    // 2) crear documento en Firestore
                    await FirebaseFirestore.instance
                        .collection('alumnos')
                        .doc(uid) // usamos el mismo uid
                        .set({
                      'uid': uid,
                      'nombre': nameCtrl.text.trim(),
                      'email': emailCtrl.text.trim(),
                      'grado': selectedGrade,
                      'grupoId': selectedGroupId,
                      'grupoNombre': selectedGroupName,
                      'firstLogin': true, // <- banderilla
                      'createdAt': FieldValue.serverTimestamp(),
                    });

                    // 3) cerrar sesión del app secundario para no dejar sesiones abiertas
                    await _secondaryAuth.signOut();

                    if (mounted) Navigator.pop(context);
                  } on FirebaseAuthException catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text(e.message ?? 'Error al crear usuario')),
                    );
                  }
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Traemos grupos para separar la vista por grupo
    final groupsStream = FirebaseFirestore.instance
        .collection('grupos')
        .orderBy('createdAt')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text("Todos los Alumnos")),
      floatingActionButton: FloatingActionButton(
        onPressed: _createStudentDialog,
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: groupsStream,
        builder: (context, groupSnap) {
          if (groupSnap.hasError) {
            return Center(child: Text('Error: ${groupSnap.error}'));
          }
          if (!groupSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final groups = groupSnap.data!.docs;
          if (groups.isEmpty) {
            return const Center(child: Text('Crea un grupo para comenzar'));
          }

          return ListView(
            children: groups.map((g) {
              final gData = g.data() as Map<String, dynamic>;
              final groupName = (gData['grado'] ?? g.id).toString();

              // ...
              final studentsQuery = FirebaseFirestore.instance
                  .collection('alumnos')
                  .where('grupoId', isEqualTo: g.id); // <-- SIN orderBy
// ...

              return StreamBuilder<QuerySnapshot>(
                stream: studentsQuery.snapshots(),
                builder: (context, stuSnap) {
                  if (stuSnap.hasError) {
                    return ListTile(title: Text('Error: ${stuSnap.error}'));
                  }
                  if (!stuSnap.hasData) return const SizedBox.shrink();

                  final students = stuSnap.data!.docs.toList();

                  // ordenar en memoria por createdAt desc (nulls al final)
                  students.sort((a, b) {
                    final ta = (a['createdAt'] as Timestamp?);
                    final tb = (b['createdAt'] as Timestamp?);
                    if (ta == null && tb == null) return 0;
                    if (ta == null) return 1;
                    if (tb == null) return -1;
                    return tb.compareTo(ta);
                  });

                  return ExpansionTile(
                    title: Text(groupName),
                    subtitle: Text('${students.length} alumnos'),
                    children: students.isEmpty
                        ? [
                            const ListTile(
                                title: Text('Sin alumnos en este grupo'))
                          ]
                        : students.map((s) {
                            final d = s.data() as Map<String, dynamic>;
                            final first = d['firstLogin'] == true ? 'Sí' : 'No';
                            return ListTile(
                              title: Text(d['nombre'] ?? ''),
                              subtitle: Text('Email: ${d['email'] ?? ''} • '
                                  'Grado: ${d['grado'] ?? ''} • '
                                  'Primer inicio: $first'),
                            );
                          }).toList(),
                  );
                },
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
