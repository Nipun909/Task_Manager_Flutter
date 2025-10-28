import 'dart:ui';
import 'package:flutter/material.dart';
import 'db/database_helper.dart';
import 'models/task.dart';
import 'notifications_helper.dart';
import 'splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashScreen(), // 👈 Show splash first
    ),
  );
}

class TaskManagerApp extends StatefulWidget {
  const TaskManagerApp({super.key});

  @override
  State<TaskManagerApp> createState() => _TaskManagerAppState();
}

class _TaskManagerAppState extends State<TaskManagerApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFE3F2FD),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFF0D1117),
        useMaterial3: true,
      ),
      home: TaskScreen(
        onThemeToggle: _toggleTheme,
        isDark: _themeMode == ThemeMode.dark,
      ),
    );
  }
}

class TaskScreen extends StatefulWidget {
  final VoidCallback onThemeToggle;
  final bool isDark;

  const TaskScreen({
    super.key,
    required this.onThemeToggle,
    required this.isDark,
  });

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen>
    with SingleTickerProviderStateMixin {
  final dbHelper = DatabaseHelper.instance;
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  List<Task> _tasks = [];
  List<Task> _filteredTasks = [];

  late AnimationController _fabController;

  // Gradient animation control
  final List<List<Color>> _lightGradients = [
    [const Color(0xFF90CAF9), const Color(0xFFE3F2FD)],
    [const Color(0xFF81D4FA), const Color(0xFFB3E5FC)],
    [const Color(0xFF64B5F6), const Color(0xFFBBDEFB)],
    [const Color(0xFF42A5F5), const Color(0xFF90CAF9)],
  ];

  final List<List<Color>> _darkGradients = [
    [const Color(0xFF0D1117), const Color(0xFF1F2937)],
    [const Color(0xFF101720), const Color(0xFF2A3545)],
    [const Color(0xFF121826), const Color(0xFF1E2A3A)],
    [const Color(0xFF0E1621), const Color(0xFF273444)],
  ];

  int _currentGradientIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadTasks();

    _fabController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
      lowerBound: 0.9,
      upperBound: 1.1,
    )..repeat(reverse: true);

    // Gradually cycle through gradient colors
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) return false;
      setState(() {
        _currentGradientIndex =
            (_currentGradientIndex + 1) % _lightGradients.length;
      });
      return true;
    });
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    final data = await dbHelper.getTasks();
    if (!mounted) return;
    setState(() {
      _tasks = data.map((e) => Task.fromMap(e)).toList();
      _filteredTasks = _tasks;
    });
  }

  void _searchTasks(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredTasks = _tasks;
      } else {
        _filteredTasks = _tasks
            .where((task) =>
                task.title.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  Future<void> _addTask(String title) async {
    await dbHelper.insertTask({'title': title, 'isCompleted': 0});
    _controller.clear();
    await _loadTasks();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("✅ Task added successfully!"),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _updateTask(Task task) async {
    await dbHelper.updateTask({
      'id': task.id,
      'title': task.title,
      'isCompleted': task.isCompleted ? 1 : 0,
    });
    await _loadTasks();
  }

  Future<void> _deleteTask(int id) async {
    await dbHelper.deleteTask(id);
    await _loadTasks();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("🗑️ Task deleted!"),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _showAddTaskDialog() {
    final TextEditingController addController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add New Task'),
        content: TextField(
          controller: addController,
          decoration: const InputDecoration(
            hintText: 'Enter task name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = addController.text.trim();
              if (title.isEmpty) return;
              await _addTask(title);
              if (!mounted || !dialogContext.mounted) return;
              Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(Task task) {
    final editController = TextEditingController(text: task.title);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Task'),
        content: TextField(
          controller: editController,
          decoration: const InputDecoration(
            hintText: 'Update task title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final updatedTask = Task(
                id: task.id,
                title: editController.text,
                isCompleted: task.isCompleted,
              );
              _updateTask(updatedTask);
              if (!mounted || !dialogContext.mounted) return;
              Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final gradientList = isDark ? _darkGradients : _lightGradients;
    final nextGradient =
        gradientList[(_currentGradientIndex + 1) % gradientList.length];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(75),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF2196F3), Color(0xFF64B5F6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: AppBar(
                title: const Text(
                  'Task Manager',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                actions: [
                  IconButton(
                    icon: Icon(
                      isDark ? Icons.light_mode : Icons.dark_mode,
                      color: Colors.white,
                    ),
                    tooltip: "Switch Theme",
                    onPressed: widget.onThemeToggle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: AnimatedContainer(
        duration: const Duration(seconds: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              gradientList[_currentGradientIndex].first,
              nextGradient.last,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 100),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: TextField(
                controller: _searchController,
                onChanged: _searchTasks,
                decoration: InputDecoration(
                  hintText: 'Search tasks...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: isDark ? Colors.white10 : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(25),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: _filteredTasks.isEmpty
                    ? const Center(
                        key: ValueKey('empty'),
                        child: Text(
                          'No tasks yet! Add or search your tasks.',
                          style: TextStyle(fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        key: const ValueKey('list'),
                        padding: const EdgeInsets.all(12),
                        itemCount: _filteredTasks.length,
                        itemBuilder: (context, index) {
                          final task = _filteredTasks[index];
                          return AnimatedOpacity(
                            duration:
                                Duration(milliseconds: 200 + (index * 50)),
                            opacity: 1,
                            child: Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 3,
                              margin:
                                  const EdgeInsets.symmetric(vertical: 6),
                              color: task.isCompleted
                                  ? Colors.blue[100]
                                  : (isDark
                                      ? Colors.grey[850]
                                      : Colors.white),
                              child: ListTile(
                                leading: Checkbox(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  activeColor: Colors.blueAccent,
                                  value: task.isCompleted,
                                  onChanged: (value) {
                                    final updatedTask = Task(
                                      id: task.id,
                                      title: task.title,
                                      isCompleted: value ?? false,
                                    );
                                    _updateTask(updatedTask);
                                  },
                                ),
                                title: Text(
                                  task.title,
                                  style: TextStyle(
                                    fontSize: 16,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black87,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit),
                                      color: Colors.blueAccent,
                                      onPressed: () =>
                                          _showEditDialog(task),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete),
                                      color: Colors.redAccent,
                                      onPressed: () =>
                                          _deleteTask(task.id!),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: ScaleTransition(
        scale: _fabController,
        child: FloatingActionButton.extended(
          backgroundColor: Colors.blueAccent,
          foregroundColor: Colors.white,
          onPressed: _showAddTaskDialog,
          icon: const Icon(Icons.add),
          label: const Text(
            "Add Task",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
