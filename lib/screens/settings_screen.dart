import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/projects_provider.dart';
import 'users_management_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _urlCtrl  = TextEditingController();
  final _keyCtrl  = TextEditingController();
  final _techCtrl = TextEditingController();
  bool _testing = false;
  String? _msg;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ApiService.loadConfig();
    if (!mounted) return;
    setState(() {
      _urlCtrl.text  = ApiService.serverUrl;
      _keyCtrl.text  = ApiService.apiKey;
      _techCtrl.text = ApiService.technicien;
    });
  }

  String _clean(String u) => ApiService.cleanUrl(u);

  Future<void> _save() async {
    final url = _clean(_urlCtrl.text);
    _urlCtrl.text = url;
    await ApiService.saveConfig(url, _keyCtrl.text.trim(), _techCtrl.text.trim());
    if (mounted) {
      await context.read<ProjectsProvider>().refresh();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Configuration enregistrée'),
        backgroundColor: Color(0xFF2E7D32),
      ));
    }
  }

  Future<void> _test() async {
    final url = _clean(_urlCtrl.text);
    final key = _keyCtrl.text.trim();
    _urlCtrl.text = url;
    if (url.isEmpty) {
      setState(() { _ok = false; _msg = 'أدخل URL السيرفر'; });
      return;
    }
    setState(() { _testing = true; _msg = null; });
    await ApiService.saveConfig(url, key, _techCtrl.text.trim());
    try {
      final res = await http.get(
        Uri.parse('$url/projects.php'),
        headers: ApiService.authHeaders(jsonContent: false),
      ).timeout(const Duration(seconds: 10));

      setState(() {
        _testing = false;
        if (res.statusCode == 200) {
          final j = jsonDecode(res.body);
          final count = (j['data'] as List?)?.length ?? 0;
          _ok  = true;
          _msg = '✅ Connexion réussie! $count projets trouvés.';
          context.read<ProjectsProvider>().refresh();
        } else if (res.statusCode == 401) {
          _ok  = false;
          _msg = '⚠️ Clé API ou session invalide (401)';
        } else if (res.statusCode == 404) {
          _ok  = false;
          _msg = '❌ Fichier introuvable (404)';
        } else {
          _ok  = false;
          _msg = '❌ HTTP ${res.statusCode}';
        }
      });
    } on Exception catch (e) {
      String m = e.toString();
      String friendly = '❌ ';
      if (m.contains('Failed host lookup') || m.contains('No address')) {
        friendly += 'Domaine introuvable — vérifiez l\'URL';
      } else if (m.contains('TimeoutException')) {
        friendly += 'Délai dépassé — serveur lent?';
      } else if (m.contains('HandshakeException') || m.contains('CERTIFICATE')) {
        friendly += 'Erreur SSL — essayez http:// au lieu de https://';
      } else {
        friendly += m.substring(0, m.length.clamp(0, 100));
      }
      setState(() { _testing = false; _ok = false; _msg = friendly; });
    }
  }

  Future<void> _syncAll() async {
    final prov = context.read<ProjectsProvider>();
    final count = await prov.syncAllPending();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('☁️ $count projets synchronisés'),
        backgroundColor: const Color(0xFF2E7D32),
      ));
    }
  }

  Future<void> _logout() async {
    await context.read<ProjectsProvider>().logoutUser();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ProjectsProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres & Compte')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Compte Utilisateur ──
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: ApiService.isAdmin
                            ? const Color(0xFF1565C0)
                            : const Color(0xFF2E7D32),
                        child: Icon(
                          ApiService.isAdmin
                              ? Icons.admin_panel_settings
                              : Icons.engineering,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ApiService.fullName.isNotEmpty
                                  ? ApiService.fullName
                                  : ApiService.username,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Utilisateur: ${ApiService.username} • Rôle: ${ApiService.role}',
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (ApiService.isAdmin) ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const UsersManagementScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.group),
                            label: const Text('Utilisateurs'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1565C0),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _logout,
                          icon: const Icon(Icons.logout, color: Colors.red),
                          label: const Text(
                            'Déconnexion',
                            style: TextStyle(color: Colors.red),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // ── Statut connexion ──
          Card(
            color: prov.isOnline ? Colors.green[50] : Colors.red[50],
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(prov.isOnline ? Icons.cloud_done : Icons.cloud_off,
                    color: prov.isOnline ? Colors.green : Colors.red),
                const SizedBox(width: 10),
                Expanded(child: Text(
                  prov.isOnline
                      ? '✅ Connecté — ${prov.projects.length} projets'
                      : '❌ Hors ligne — ${prov.projects.length} projets en cache local',
                  style: TextStyle(
                    color: prov.isOnline ? Colors.green[800] : Colors.red[800],
                    fontWeight: FontWeight.w600,
                  ),
                )),
                TextButton(
                  onPressed: () => prov.refresh(),
                  child: const Text('Actualiser'),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),

          // ── Config ──
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('🌐 Configuration Serveur',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16,
                        color: Color(0xFF6A1B9A))),
                const SizedBox(height: 14),
                _field(_urlCtrl, 'URL du Serveur',
                    'https://www.appsbranded.com/fiberapp/api', Icons.link),
                const SizedBox(height: 10),
                _field(_keyCtrl, 'Clé API', '1111', Icons.vpn_key),
                const SizedBox(height: 10),
                _field(_techCtrl, 'Nom du Technicien', 'Votre nom', Icons.person,
                    readOnly: !ApiService.isAdmin),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: ElevatedButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: const Text('Enregistrer'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6A1B9A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12)),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_tethering),
                    label: Text(_testing ? 'Test...' : 'Tester'),
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12)),
                  )),
                ]),
                if (_msg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _ok ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _ok
                          ? Colors.green.shade300 : Colors.red.shade300),
                    ),
                    child: Text(_msg!,
                        style: TextStyle(
                            color: _ok ? Colors.green[800] : Colors.red[800],
                            fontSize: 13)),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 14),

          // ── Sync ──
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('🔄 Synchronisation',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16,
                        color: Color(0xFF6A1B9A))),
                const SizedBox(height: 6),
                Text(
                  prov.projects.where((p) => !p.synced).isNotEmpty
                      ? '⚠️ ${prov.projects.where((p) => !p.synced).length} projets non synchronisés'
                      : '✅ Tous les projets sont synchronisés',
                  style: TextStyle(
                    color: prov.projects.any((p) => !p.synced)
                        ? Colors.orange : Colors.green,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: ElevatedButton.icon(
                    onPressed: () => prov.refresh(),
                    icon: const Icon(Icons.download),
                    label: const Text('Charger depuis serveur'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: ElevatedButton.icon(
                    onPressed: _syncAll,
                    icon: const Icon(Icons.cloud_upload),
                    label: const Text('Envoyer au serveur'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6A1B9A),
                        foregroundColor: Colors.white),
                  )),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint, IconData icon,
          {bool readOnly = false}) =>
      TextFormField(
        controller: c,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label, hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
          prefixIcon: Icon(icon, size: 20, color: Colors.grey),
          filled: true, fillColor: Colors.grey[100],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      );
}
