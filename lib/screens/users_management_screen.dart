import 'package:flutter/material.dart';
import '../services/api_service.dart';

class UsersManagementScreen extends StatefulWidget {
  const UsersManagementScreen({super.key});

  @override
  State<UsersManagementScreen> createState() => _UsersManagementScreenState();
}

class _UsersManagementScreenState extends State<UsersManagementScreen> {
  JsonList _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _loading = true);
    final list = await ApiService.fetchUsers();
    if (!mounted) return;
    setState(() {
      _users = list ?? [];
      _loading = false;
    });
  }

  Future<void> _openUserDialog([JsonMap? existing]) async {
    final userCtrl = TextEditingController(text: existing?['username'] ?? '');
    final nameCtrl = TextEditingController(
        text: (existing?['nom'] ?? existing?['full_name'] ?? '').toString());
    final passCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');
    String role = (existing?['role'] ?? 'technicien').toString();
    final rawAct = existing?['actif'] ?? existing?['active'] ?? 1;
    int active = int.tryParse(rawAct.toString()) ?? 1;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existing == null ? 'Nouvel Utilisateur' : 'Modifier Utilisateur'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: userCtrl,
                  decoration: const InputDecoration(labelText: "Nom d'utilisateur *"),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nom complet *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: existing == null
                        ? 'Mot de passe *'
                        : 'Nouveau mot de passe (optionnel)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Téléphone'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: role == 'admin' ? 'admin' : 'technicien',
                  decoration: const InputDecoration(labelText: 'Rôle'),
                  items: const [
                    DropdownMenuItem(value: 'technicien', child: Text('Technicien')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) => setDlgState(() => role = v ?? 'technicien'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Compte actif'),
                  value: active == 1,
                  onChanged: (v) => setDlgState(() => active = v ? 1 : 0),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final res = await ApiService.saveUser(
                  id: existing != null
                      ? int.tryParse(existing['id'].toString())
                      : null,
                  username: userCtrl.text,
                  fullName: nameCtrl.text,
                  password: passCtrl.text,
                  role: role,
                  phone: phoneCtrl.text,
                  active: active,
                );
                if (!ctx.mounted) return;
                if (res['success'] == true) {
                  Navigator.pop(ctx, true);
                } else {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(res['message']?.toString() ?? 'Erreur'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    userCtrl.dispose();
    nameCtrl.dispose();
    passCtrl.dispose();
    phoneCtrl.dispose();

    if (saved == true) {
      await _loadUsers();
    }
  }

  Future<void> _deleteUser(JsonMap u) async {
    final id = int.tryParse(u['id'].toString()) ?? 0;
    if (id <= 0) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer utilisateur'),
        content: Text('Voulez-vous supprimer "${u['username']}" ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final res = await ApiService.deleteUser(id);
      if (!mounted) return;
      if (res['success'] == true) {
        await _loadUsers();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Erreur'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des Utilisateurs'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadUsers),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openUserDialog(),
        backgroundColor: const Color(0xFF6A1B9A),
        foregroundColor: Colors.white,
        child: const Icon(Icons.person_add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
          ? const Center(child: Text('Aucun utilisateur'))
          : ListView.separated(
        itemCount: _users.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (ctx, i) {
          final u = _users[i];
          final isAdm = u['role'] == 'admin';
          final rawAct = u['actif'] ?? u['active'] ?? 1;
          final isAct = (int.tryParse(rawAct.toString()) ?? 1) == 1;
          final displayName =
          (u['nom'] ?? u['full_name'] ?? u['username'] ?? '')
              .toString();
          return ListTile(
            leading: CircleAvatar(
              backgroundColor:
              isAdm ? const Color(0xFF1565C0) : const Color(0xFF2E7D32),
              child: Icon(
                isAdm ? Icons.admin_panel_settings : Icons.engineering,
                color: Colors.white,
              ),
            ),
            title: Text(
              '$displayName (${u['username']})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Rôle: ${u['role']} • ${isAct ? "Actif" : "Désactivé"}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.orange),
                  onPressed: () => _openUserDialog(u),
                ),
                if ((int.tryParse(u['id'].toString()) ?? 0) !=
                    ApiService.userId)
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteUser(u),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}