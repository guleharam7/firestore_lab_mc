import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'firestore_rest.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: StudentsPage(),
    );
  }
}

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  final students = FirebaseFirestore.instance.collection('students');
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final semesterCtrl = TextEditingController();
  final departmentCtrl = TextEditingController();
  final searchCtrl = TextEditingController();

  String? editingId;

  @override
  void dispose() {
    nameCtrl.dispose();
    emailCtrl.dispose();
    semesterCtrl.dispose();
    departmentCtrl.dispose();
    searchCtrl.dispose();
    super.dispose();
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------- CREATE ----------
  Future<void> addStudent() async {
    if (nameCtrl.text.trim().isEmpty) {
      showMessage('Name is required');
      return;
    }
    try {
      await students.add({
        'name': nameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
        'semester': int.tryParse(semesterCtrl.text),
        'department': departmentCtrl.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      clearForm();
    } catch (e) {
      showMessage('Error: $e');
    }
  }

  // ---------- UPDATE ----------
  Future<void> updateStudent() async {
    try {
      await students.doc(editingId).update({
        'name': nameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
        'semester': int.tryParse(semesterCtrl.text),
        'department': departmentCtrl.text.trim(),
      });
      clearForm();
    } catch (e) {
      showMessage('Error: $e');
    }
  }

  // ---------- DELETE ----------
  Future<void> deleteStudent(String id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Student'),
        content: const Text('Are you sure you want to delete this student?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        await students.doc(id).delete();
      } catch (e) {
        showMessage('Error: $e');
      }
    }
  }

  // ---------- Helpers ----------
  void startEdit(String id, Map<String, dynamic> s) {
    setState(() => editingId = id);
    nameCtrl.text = s['name'] ?? '';
    emailCtrl.text = s['email'] ?? '';
    semesterCtrl.text = s['semester']?.toString() ?? '';
  }

  void clearForm() {
    setState(() => editingId = null);
    nameCtrl.clear();
    emailCtrl.clear();
    semesterCtrl.clear();
    departmentCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: StreamBuilder(
          stream: students.snapshots(),
          builder: (context, snapshot) {
            return Text('Students (${snapshot.data?.docs.length ?? 0})');
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_download),
            onPressed: () async {
              try {
                final list = await getStudentsRest();
                debugPrint(list.toString());
                showMessage('REST returned ${list.length} students');
              } catch (e) {
                showMessage('REST error: $e');
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.book),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CoursesPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: semesterCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Semester',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: departmentCtrl,
              decoration: const InputDecoration(
              labelText: 'Department',
              border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: searchCtrl,
              decoration: const InputDecoration(
              labelText: 'Search by Name',
              border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() {});
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  onPressed: editingId == null ? addStudent : updateStudent,
                  child: Text(editingId == null ? 'Add' : 'Update'),
                ),
                const SizedBox(width: 8),
                if (editingId != null)
                  OutlinedButton(
                    onPressed: clearForm,
                    child: const Text('Cancel'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: students.where('semester', isEqualTo: 5).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }
                  final docs = snapshot.data!.docs.where((doc) {
                    return doc['name'].toString().toLowerCase()
                    .contains(searchCtrl.text.toLowerCase());
                  }).toList();
                  if (docs.isEmpty) {
                    return const Center(child: Text('No students found'));
                  }
                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final s = doc.data();
                      return Card(
                        child: ListTile(
                          title: Text(s['name'] ?? ''),
                          subtitle: Text(
                            '${s['email'] ?? ''} | Sem ${s['semester'] ?? '-'} | ${s['department'] ?? ''}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => startEdit(doc.id, s),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => deleteStudent(doc.id),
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
      ),
    );
  }
}

class CoursesPage extends StatelessWidget {
  const CoursesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final courses = FirebaseFirestore.instance.collection('courses');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Courses'),
      ),
      body: StreamBuilder(
        stream: courses.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final course = docs[index].data();

              return ListTile(
                title: Text(course['title']),
                subtitle: Text(
                  'Credit Hours: ${course['creditHours']}',
                ),
              );
            },
          );
        },
      ),
    );
  }
}