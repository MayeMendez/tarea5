import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MyApp());
}

// =================== MODELO ===================
class Task {
  String id;
  String title;
  String description;

  Task({
    required this.id,
    required this.title,
    required this.description,
  });

  factory Task.fromDocument(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Task(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
    };
  }
}

// =================== SERVICIO FIRESTORE (CRUD) ===================
class FirestoreService {
  final CollectionReference<Map<String, dynamic>> _tasksRef =
      FirebaseFirestore.instance.collection('tasks');

  // CREATE
  Future<void> createTask(String title, String description) async {
    await _tasksRef.add({
      'title': title,
      'description': description,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // READ (stream en tiempo real)
  Stream<List<Task>> getTasks() {
    return _tasksRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Task.fromDocument(doc))
          .toList();
    });
  }

  // UPDATE
  Future<void> updateTask(
      String id, String title, String description) async {
    await _tasksRef.doc(id).update({
      'title': title,
      'description': description,
    });
  }

  // DELETE
  Future<void> deleteTask(String id) async {
    await _tasksRef.doc(id).delete();
  }
}

// =================== APP ===================
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRUD Materias',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const TaskPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// =================== PANTALLA PRINCIPAL ===================
class TaskPage extends StatefulWidget {
  const TaskPage({super.key});

  @override
  State<TaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends State<TaskPage> {
  final FirestoreService _service = FirestoreService();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController =
      TextEditingController();

  String? _selectedTaskId; // null = crear, no null = editar

  void _clearForm() {
    _titleController.clear();
    _descriptionController.clear();
    _selectedTaskId = null;
    setState(() {});
  }

  Future<void> _saveTask() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El título no puede estar vacío')),
      );
      return;
    }

    if (_selectedTaskId == null) {
      // CREATE
      await _service.createTask(title, description);
    } else {
      // UPDATE
      await _service.updateTask(
          _selectedTaskId!, title, description);
    }

    _clearForm();
  }

  void _editTask(Task task) {
    _titleController.text = task.title;
    _descriptionController.text = task.description;
    _selectedTaskId = task.id;
    setState(() {});
  }

  Future<void> _deleteTask(String id) async {
    await _service.deleteTask(id); // DELETE
    if (_selectedTaskId == id) {
      _clearForm();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CRUD'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // ========== LISTA (READ) ==========
          Expanded(
            child: StreamBuilder<List<Task>>(
              stream: _service.getTasks(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Error al cargar datos'),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final tasks = snapshot.data!;

                if (tasks.isEmpty) {
                  return const Center(
                    child: Text('No hay tareas. Agrega una nueva.'),
                  );
                }

                return ListView.builder(
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final task = tasks[index];

                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: ListTile(
                        title: Text(task.title),
                        subtitle: Text(task.description),
                        onTap: () => _editTask(task),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _editTask(task),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () => _deleteTask(task.id),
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

          // ========== FORMULARIO (CREATE / UPDATE) ==========
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.grey[200],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _selectedTaskId == null
                      ? 'Nueva tarea'
                      : 'Editar tarea seleccionada',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saveTask,
                        child: Text(
                          _selectedTaskId == null
                              ? 'Guardar'
                              : 'Actualizar',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _clearForm,
                      child: const Text('Limpiar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
