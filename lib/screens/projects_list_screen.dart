import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/projects_provider.dart';
import '../models/project.dart';
import '../services/api_service.dart';
import 'project_infos_screen.dart';
import 'add_project_screen.dart';
import 'import_from_text_screen.dart';
import 'settings_screen.dart';

class ProjectsListScreen extends StatefulWidget {
  const ProjectsListScreen({super.key});

  @override
  State<ProjectsListScreen> createState() => _ProjectsListScreenState();
}

class _ProjectsListScreenState extends State<ProjectsListScreen>
    with SingleTickerProviderStateMixin {
  static const Color _purple = Color(0xFF6A1B9A);

  late TabController _tabController;
  String _search = '';
  String _sortMode = 'date_desc'; // 'date_desc', 'client_asc', 'city_asc'
  bool _onlySaved = false;
  final Set<String> _savedIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ProjectsProvider>().refresh();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int _statusTabIndex(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.finInstallation:
        return 2; // Terminer
      case ProjectStatus.planifier:
        return 3; // Planifier
      case ProjectStatus.enCours:
      case ProjectStatus.besoinNapFat:
        return 0; // Actif
      case ProjectStatus.enAttente:
      case ProjectStatus.injoignable:
      case ProjectStatus.blocageInstallation:
        return 1; // En attente
    }
  }

  Color _badgeColor(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.finInstallation:
        return const Color(0xFF43A047);
      case ProjectStatus.enCours:
        return const Color(0xFF1E88E5);
      case ProjectStatus.planifier:
        return const Color(0xFF8E24AA);
      case ProjectStatus.besoinNapFat:
        return const Color(0xFFFB8C00);
      case ProjectStatus.blocageInstallation:
        return const Color(0xFFE53935);
      case ProjectStatus.injoignable:
        return const Color(0xFF90A4AE);
      case ProjectStatus.enAttente:
        return const Color(0xFF78909C);
    }
  }

  String _badgeText(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.finInstallation:
        return 'Accepté';
      case ProjectStatus.enCours:
        return 'En cours de résolution';
      default:
        return status.label;
    }
  }

  Future<void> _callClient(String phone) async {
    final clean = phone.trim();
    if (clean.isEmpty) {
      _showMsg('لا يوجد رقم هاتف مسجل للعميل');
      return;
    }
    final uri = Uri(scheme: 'tel', path: clean);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showMsg('تعذر فتح تطبيق الاتصال للرقم $clean');
    }
  }

  Future<void> _openLocation(Project p) async {
    final parts = [
      p.adresseInstallation.trim(),
      p.zone.trim(),
      p.city.trim(),
    ].where((e) => e.isNotEmpty).toList();

    if (parts.isEmpty) {
      _showMsg('لا يوجد عنوان أو مدينة محددة');
      return;
    }

    final uri = Uri.https(
      'www.google.com',
      '/maps/search/',
      {'api': '1', 'query': parts.join(', ')},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _showMsg('تعذر فتح الخرائط');
    }
  }

  Future<void> _showAssignDialog(Project project) async {
    if (!ApiService.isAdmin) return;
    final prov = context.read<ProjectsProvider>();
    final usersRaw = await ApiService.fetchUsers() ?? [];
    final usernames = usersRaw
        .map((u) => (u['username'] ?? '').toString().trim())
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();

    String currentTech = project.technicien.trim();
    final ctrl = TextEditingController(text: currentTech);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('تحويل المشروع لمستخدم آخر'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'العميل: ${project.clientName}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 10),
              if (usernames.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  value: usernames.contains(currentTech) ? currentTech : null,
                  decoration: const InputDecoration(
                    labelText: 'اختر المستخدم / الفني',
                    border: OutlineInputBorder(),
                  ),
                  items: usersRaw.map((u) {
                    final uname = (u['username'] ?? '').toString().trim();
                    final nom = (u['nom'] ?? u['full_name'] ?? '').toString().trim();
                    final role = (u['role'] ?? '').toString().trim();
                    return DropdownMenuItem<String>(
                      value: uname,
                      child: Text('$uname${nom.isNotEmpty ? " ($nom)" : ""} • $role'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      currentTech = val;
                      ctrl.text = val;
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المستخدم / الفني',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final target = ctrl.text.trim();
                Navigator.pop(ctx);
                if (target.isEmpty) return;

                final updated = Project(
                  id: project.id,
                  clientName: project.clientName,
                  city: project.city,
                  reference: project.reference,
                  status: project.status,
                  etatProvision: project.etatProvision,
                  adresseInstallation: project.adresseInstallation,
                  zone: project.zone,
                  contactClient: project.contactClient,
                  nCommande: project.nCommande,
                  nd: project.nd,
                  zoneNap: project.zoneNap,
                  nSplitter: project.nSplitter,
                  numeroSlimbox: project.numeroSlimbox,
                  position: project.position,
                  speedUpload: project.speedUpload,
                  speedDownload: project.speedDownload,
                  mac: project.mac,
                  idEquipement: project.idEquipement,
                  sn: project.sn,
                  commentaire: project.commentaire,
                  offre: project.offre,
                  qualiteService: project.qualiteService,
                  ponctualite: project.ponctualite,
                  signatureBase64: project.signatureBase64,
                  technicien: target,
                  synced: false,
                  createdAt: project.createdAt,
                  photos: project.photos,
                );

                final ok = await prov.updateProject(updated);
                if (mounted) {
                  _showMsg(
                    ok
                        ? 'تم تحويل المشروع إلى "$target"'
                        : 'تم الحفظ محلياً، تعذر التحويل الفوري على السيرفر',
                  );
                }
              },
              child: const Text('تأكيد التحويل'),
            ),
          ],
        );
      },
    );
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  String _fmtDateTime(DateTime? d) {
    if (d == null) return '';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mi = d.minute.toString().padLeft(2, '0');
    final ss = d.second.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year} $hh:$mi:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ProjectsProvider>();
    final all = prov.sortedProjects;
    final q = _search.trim().toLowerCase();

    final filtered = all.where((p) {
      if (_onlySaved && !_savedIds.contains(p.id)) return false;
      if (_statusTabIndex(p.status) != _tabController.index) return false;
      if (q.isEmpty) return true;
      return p.clientName.toLowerCase().contains(q) ||
          p.reference.toLowerCase().contains(q) ||
          p.city.toLowerCase().contains(q) ||
          p.zone.toLowerCase().contains(q) ||
          p.nCommande.toLowerCase().contains(q) ||
          p.technicien.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      if (_sortMode == 'client_asc') {
        return a.clientName.toLowerCase().compareTo(b.clientName.toLowerCase());
      }
      if (_sortMode == 'city_asc') {
        return a.city.toLowerCase().compareTo(b.city.toLowerCase());
      }
      return (b.createdAt ?? DateTime(2000))
          .compareTo(a.createdAt ?? DateTime(2000));
    });

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Raccordement FTTH',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: prov.isOnline
                    ? Colors.green.withOpacity(0.15)
                    : Colors.red.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    prov.isOnline ? Icons.cloud_done : Icons.cloud_off,
                    size: 13,
                    color: prov.isOnline ? Colors.green[700] : Colors.red[700],
                  ),
                  const SizedBox(width: 3),
                  Text(
                    prov.isOnline ? 'En ligne' : 'Hors ligne',
                    style: TextStyle(
                      fontSize: 10,
                      color: prov.isOnline ? Colors.green[800] : Colors.red[800],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (prov.isSyncing)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(color: _purple, strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.sync, color: _purple),
              tooltip: 'Synchroniser',
              onPressed: () async {
                await prov.refresh();
                if (mounted) {
                  _showMsg(
                    prov.isOnline
                        ? '✅ ${prov.projects.length} projets chargés'
                        : '⚠️ Hors ligne — données locales',
                  );
                }
              },
            ),
          IconButton(
            icon: Icon(
              _sortMode == 'date_desc' ? Icons.tune : Icons.filter_list,
              color: Colors.black87,
            ),
            tooltip: 'Tri',
            onPressed: () {
              setState(() {
                if (_sortMode == 'date_desc') {
                  _sortMode = 'client_asc';
                } else if (_sortMode == 'client_asc') {
                  _sortMode = 'city_asc';
                } else {
                  _sortMode = 'date_desc';
                }
              });
            },
          ),
          IconButton(
            icon: Icon(
              _onlySaved ? Icons.bookmark : Icons.bookmark_border,
              color: Colors.black87,
            ),
            tooltip: 'Enregistré',
            onPressed: () => setState(() => _onlySaved = !_onlySaved),
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.black87),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              if (mounted) prov.refresh();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: _purple,
          unselectedLabelColor: Colors.grey[700],
          indicatorColor: _purple,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Actif'),
            Tab(text: 'En attente'),
            Tab(text: 'Terminer'),
            Tab(text: 'Planifier'),
          ],
        ),
      ),
      body: Column(
        children: [
          // شريط الفرز (Sorting on | Clear)
          Container(
            color: const Color(0xFFECEFF1),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Text(
                  _sortMode == 'date_desc'
                      ? 'Sorting on: Récents'
                      : _sortMode == 'client_asc'
                      ? 'Sorting on: Client (A-Z)'
                      : 'Sorting on: Ville (A-Z)',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    setState(() {
                      _search = '';
                      _onlySaved = false;
                      _sortMode = 'date_desc';
                    });
                  },
                  child: const Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 12,
                      color: _purple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (!prov.isOnline && prov.lastError != null)
            Container(
              width: double.infinity,
              color: Colors.orange[100],
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Mode hors ligne — données locales.',
                      style: TextStyle(fontSize: 11, color: Colors.orange),
                    ),
                  ),
                  TextButton(
                    onPressed: () => prov.refresh(),
                    child: const Text('Réessayer', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Rechercher...',
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Colors.grey[100],
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => setState(() => _search = ''),
                )
                    : null,
              ),
            ),
          ),

          Expanded(
            child: prov.isLoading && all.isEmpty
                ? const Center(child: CircularProgressIndicator(color: _purple))
                : filtered.isEmpty
                ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox, size: 48, color: Colors.grey[300]),
                  const SizedBox(height: 8),
                  Text(
                    _search.isNotEmpty ? 'Aucun résultat' : 'Aucun projet',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
                : RefreshIndicator(
              onRefresh: () => prov.refresh(),
              color: _purple,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 90),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 20),
                itemBuilder: (ctx, i) {
                  final p = filtered[i];
                  final isSaved = _savedIds.contains(p.id);
                  final refText = p.reference.isNotEmpty
                      ? p.reference
                      : p.nCommande;
                  final locText = [p.zone, p.city]
                      .where((s) => s.trim().isNotEmpty)
                      .join(' - ');
                  final offerText =
                  p.offre.trim().isNotEmpty ? p.offre.trim() : 'CPE/ONU';

                  return InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ProjectInfosScreen(projectId: p.id),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              if (refText.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB0BEC5),
                                    borderRadius:
                                    BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    refText,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _badgeColor(p.status),
                                  borderRadius:
                                  BorderRadius.circular(4),
                                ),
                                child: Text(
                                  _badgeText(p.status),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                p.clientName.toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                              ),
                              if (p.createdAt != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  _fmtDateTime(p.createdAt),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                              if (locText.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  locText.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                offerText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black87,
                                ),
                              ),
                              if (p.technicien.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Tech: ${p.technicien}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _squareActionButton(
                                  icon: Icons.phone,
                                  onTap: () =>
                                      _callClient(p.contactClient),
                                ),
                                const SizedBox(width: 8),
                                _squareActionButton(
                                  icon: Icons.location_on,
                                  onTap: () => _openLocation(p),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    isSaved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    size: 20,
                                    color: _purple,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      if (isSaved) {
                                        _savedIds.remove(p.id);
                                      } else {
                                        _savedIds.add(p.id);
                                      }
                                    });
                                  },
                                ),
                                if (!p.synced)
                                  const Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 16,
                                    color: Colors.orange,
                                  )
                                else
                                  const Icon(
                                    Icons.cloud_done,
                                    size: 16,
                                    color: Colors.green,
                                  ),
                                if (ApiService.isAdmin)
                                  IconButton(
                                    visualDensity:
                                    VisualDensity.compact,
                                    tooltip: 'تحويل لمستخدم آخر',
                                    icon: const Icon(
                                      Icons.swap_horiz,
                                      size: 20,
                                      color: _purple,
                                    ),
                                    onPressed: () =>
                                        _showAssignDialog(p),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'import',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ImportFromTextScreen()),
            ),
            backgroundColor: const Color(0xFF00897B),
            foregroundColor: Colors.white,
            tooltip: 'Importer depuis texte',
            child: const Icon(Icons.text_snippet),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'add',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddProjectScreen()),
            ),
            backgroundColor: _purple,
            foregroundColor: Colors.white,
            child: const Icon(Icons.add),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        selectedItemColor: _purple,
        unselectedItemColor: Colors.grey[700],
        currentIndex: _onlySaved ? 3 : 0,
        onTap: (idx) {
          if (idx == 0 || idx == 1) {
            setState(() => _onlySaved = false);
            _tabController.animateTo(0);
          } else if (idx == 2) {
            setState(() => _onlySaved = false);
            _tabController.animateTo(1);
          } else if (idx == 3) {
            setState(() => _onlySaved = !_onlySaved);
          } else if (idx == 4) {
            _showMsg(
              '${ApiService.username} (${ApiService.role})',
            );
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.work_outline),
            label: 'Mes tâches',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'FTTH',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.warning_amber_rounded),
            label: 'VULA',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bookmark_border),
            label: 'Enregistré',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget _squareActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Icon(icon, color: _purple, size: 20),
      ),
    );
  }
}