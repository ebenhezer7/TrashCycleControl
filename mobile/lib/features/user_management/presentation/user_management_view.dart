import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/scada_colors.dart';
import '../../../core/network/api_service.dart';

class UserManagementView extends StatefulWidget {
  const UserManagementView({super.key});
  @override
  State<UserManagementView> createState() => _UserManagementViewState();
}

class _UserManagementViewState extends State<UserManagementView> {
  final _api = ApiService();
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  static const bg = ScadaColors.scadaBg,
      appBar = ScadaColors.scadaAppBarBg,
      card = ScadaColors.scadaCardBg;
  static const normal = ScadaColors.scadaNormal,
      text = ScadaColors.scadaTextPrimary,
      secondary = ScadaColors.scadaTextSecondary;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final role = (prefs.getString('user_role') ?? '').toLowerCase();
    if (role != 'admin' && role != 'superadmin') {
      if (mounted) Navigator.pop(context);
      return;
    }
    final users = await _api.fetchUsers();
    if (mounted)
      setState(() {
        _users = users;
        _loading = false;
      });
  }

  Future<void> _addUser() async {
    final name = TextEditingController(),
        email = TextEditingController(),
        password = TextEditingController();
    String role = 'teknisi';
    final key = GlobalKey<FormState>();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tambah User'),
          content: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nama'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                  ),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => v == null || !v.contains('@')
                        ? 'Email tidak valid'
                        : null,
                  ),
                  TextFormField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                    validator: (v) =>
                        v == null || v.length < 6 ? 'Minimal 6 karakter' : null,
                  ),
                  DropdownButtonFormField<String>(
                    value: role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items:
                        const ['teknisi', 'supervisor', 'admin', 'superadmin']
                            .map(
                              (r) => DropdownMenuItem(value: r, child: Text(r)),
                            )
                            .toList(),
                    onChanged: (v) => setDialogState(() => role = v!),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('BATAL'),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate())
                  Navigator.pop(context, {
                    'name': name.text.trim(),
                    'email': email.text.trim(),
                    'password': password.text,
                    'role': role,
                  });
              },
              child: const Text('SIMPAN'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final response = await _api.createUser(
      result['name']!,
      result['email']!,
      result['password']!,
      result['role']!,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response['message'] ?? ''),
        backgroundColor: response['success'] == true ? normal : Colors.red,
      ),
    );
    if (response['success'] == true) _loadUsers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text(
          'MANAJEMEN USER',
          style: TextStyle(color: text, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: appBar,
        actions: [
          IconButton(
            onPressed: _loadUsers,
            icon: const Icon(Icons.refresh, color: normal),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addUser,
        backgroundColor: normal,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.person_add),
        label: const Text('TAMBAH USER'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: normal))
          : RefreshIndicator(
              onRefresh: _loadUsers,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _users.length,
                itemBuilder: (context, i) {
                  final user = _users[i];
                  return Card(
                    color: card,
                    child: ListTile(
                      leading: const Icon(Icons.person, color: normal),
                      title: Text(
                        user['name']?.toString() ?? '-',
                        style: const TextStyle(
                          color: text,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${user['email'] ?? '-'}\nRole: ${(user['role'] ?? 'teknisi').toString().toUpperCase()}',
                        style: const TextStyle(color: secondary),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
