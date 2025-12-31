import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart'; // Tambahkan package intl di pubspec.yaml untuk format tanggal

// --- 1. MODEL DATA ---
class Habit {
  final String id;
  final String habitName;
  final bool isCompleted;
  final DateTime createdAt; // Variabel baru untuk tanggal

  Habit({
    required this.id, 
    required this.habitName, 
    required this.isCompleted, 
    required this.createdAt
  });

  factory Habit.fromJson(Map<String, dynamic> json) {
    return Habit(
      id: json['id'].toString(),
      habitName: json['habit_name'] ?? '',
      isCompleted: json['is_completed'] ?? false,
      // Konversi string dari database ke DateTime
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }
}

// --- 2. MAIN ENTRY ---
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://euwezywnjwgghdoythnv.supabase.co',
    anonKey: 'sb_publishable_r2oYVENnW9tzvxfTujnpMg_-WE_gM3R',
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return Supabase.instance.client.auth.currentSession == null 
        ? const AuthScreen() 
        : const HabitScreen();
  }
}

// --- 3. SCREEN LOGIN ---
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;

  Future<void> _auth(bool login) async {
    setState(() => _loading = true);
    try {
      if (login) {
        await Supabase.instance.client.auth.signInWithPassword(email: _email.text, password: _pass.text);
      } else {
        await Supabase.instance.client.auth.signUp(email: _email.text, password: _pass.text);
      }
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthGate()));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text("Habit Master", style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          TextField(controller: _email, decoration: const InputDecoration(labelText: "Email")),
          TextField(controller: _pass, decoration: const InputDecoration(labelText: "Password"), obscureText: true),
          const SizedBox(height: 20),
          if (_loading) const CircularProgressIndicator() else Row(children: [
            Expanded(child: ElevatedButton(onPressed: () => _auth(true), child: const Text("Login"))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton(onPressed: () => _auth(false), child: const Text("Daftar"))),
          ])
        ]),
      ),
    );
  }
}

// --- 4. SCREEN UTAMA ---
class HabitScreen extends StatefulWidget {
  const HabitScreen({super.key});
  @override
  State<HabitScreen> createState() => _HabitScreenState();
}

class _HabitScreenState extends State<HabitScreen> {
  final supabase = Supabase.instance.client;
  List<Habit> _habits = [];
  bool _isLoading = true;
  final _txt = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      // Kita urutkan berdasarkan created_at terbaru (descending)
      final data = await supabase.from('habits').select().order('created_at', ascending: false);
      setState(() {
        _habits = (data as List).map((e) => Habit.fromJson(e)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _addHabit() async {
    if (_txt.text.isEmpty) return;
    await supabase.from('habits').insert({
      'habit_name': _txt.text,
      'user_id': supabase.auth.currentUser!.id,
      'created_at': DateTime.now().toIso8601String(), // Simpan tanggal saat ini
    });
    _txt.clear();
    if (mounted) Navigator.pop(context);
    _fetchData();
  }

  Future<void> _editHabit(String id) async {
    if (_txt.text.isEmpty) return;
    await supabase.from('habits').update({
      'habit_name': _txt.text,
    }).eq('id', id);
    _txt.clear();
    if (mounted) Navigator.pop(context);
    _fetchData();
  }

  Future<void> _deleteHabit(String id) async {
    final index = _habits.indexWhere((h) => h.id == id);
    final backup = _habits[index];
    setState(() => _habits.removeAt(index));

    try {
      await supabase.from('habits').delete().eq('id', id);
    } catch (e) {
      setState(() => _habits.insert(index, backup));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Gagal: $e")));
    }
  }

  Future<void> _toggle(String id, bool status) async {
    await supabase.from('habits').update({'is_completed': !status}).eq('id', id);
    _fetchData();
  }

  void _showForm(Habit? habit) {
    if (habit != null) {
      _txt.text = habit.habitName;
    } else {
      _txt.clear();
    }

    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(habit == null ? "Habit Baru" : "Edit Habit"),
        content: TextField(controller: _txt, autofocus: true, decoration: const InputDecoration(hintText: "Nama Kebiasaan")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
          ElevatedButton(
            onPressed: () => habit == null ? _addHabit() : _editHabit(habit.id),
            child: const Text("Simpan"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Habits"),
        actions: [IconButton(onPressed: () => supabase.auth.signOut().then((v) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthGate()))), icon: const Icon(Icons.logout))],
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator()) 
          : _habits.isEmpty 
              ? const Center(child: Text("Kosong. Klik +"))
              : ListView.builder(
                  itemCount: _habits.length,
                  itemBuilder: (context, index) {
                    final h = _habits[index];
                    
                    // Format Tanggal: Contoh "31 Des 2025"
                    String formattedDate = DateFormat('dd MMM yyyy').format(h.createdAt);

                    return Card(
                      key: Key(h.id),
                      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                      child: ListTile(
                        leading: Checkbox(value: h.isCompleted, onChanged: (_) => _toggle(h.id, h.isCompleted)),
                        title: Text(h.habitName, style: TextStyle(decoration: h.isCompleted ? TextDecoration.lineThrough : null, fontWeight: FontWeight.bold)),
                        // Tampilkan tanggal di Subtitle
                        subtitle: Text("Dibuat: $formattedDate", style: const TextStyle(fontSize: 12)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(icon: const Icon(Icons.edit, color: Colors.blue, size: 20), onPressed: () => _showForm(h)),
                            IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 20), onPressed: () => _deleteHabit(h.id)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showForm(null),
        child: const Icon(Icons.add),
      ),
    );
  }
}