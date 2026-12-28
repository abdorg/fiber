import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/project.dart';
import '../models/projects_provider.dart';
import '../services/share_service.dart';
import 'photos_raccordement_screen.dart';
import 'photos_signature_screen.dart';
import 'edit_project_screen.dart';
import 'generate_fiche_screen.dart';
import 'documents_screen.dart';

class ProjectInfosScreen extends StatefulWidget {
  final String projectId;
  const ProjectInfosScreen({super.key, required this.projectId});

  @override
  State<ProjectInfosScreen> createState() => _ProjectInfosScreenState();
}

class _ProjectInfosScreenState extends State<ProjectInfosScreen> {
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reloadFromServer();
    });
  }

  Future<void> _reloadFromServer() async {
    if (!mounted) return;
    setState(() => _refreshing = true);
    await context.read<ProjectsProvider>().fetchProjectById(widget.projectId);
    if (mounted) {
      setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectsProvider>();
    final project = provider.projects.firstWhere(
          (p) => p.id == widget.projectId,
      orElse: () => Project(
        id: widget.projectId,
        clientName: '',
        city: '',
        reference: '',
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Infos'),
        actions: [
          if (_refreshing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else if (project.synced)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.cloud_done, color: Colors.greenAccent, size: 20),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
            onPressed: _refreshing ? null : _reloadFromServer,
          ),
          TextButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProjectScreen(projectId: widget.projectId),
                ),
              );
              await _reloadFromServer();
            },
            child: const Text(
              'EDIT',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reloadFromServer,
        child: ListView(
          children: [
            _InfoSection(
              children: [
                _InfoRow(
                  label: 'Date & Heure d\'intervention',
                  value: [
                    project.dateIntervention,
                    project.heureIntervention,
                  ].where((s) => s.trim().isNotEmpty).join(' • ').isNotEmpty
                      ? [project.dateIntervention, project.heureIntervention].where((s) => s.trim().isNotEmpty).join(' • ')
                      : (project.rendezVous ?? ''),
                ),
              ],
            ),
            if (project.typeProjet.isNotEmpty)
              _InfoSection(
                children: [_InfoRow(label: 'Type de projet', value: project.typeProjet)],
              ),
            _InfoSection(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _InfoRow(
                        label: 'Etat de la demande',
                        value: project.status.label,
                      ),
                    ),
                    _StatusActionButton(project: project),
                  ],
                ),
              ],
            ),
            _InfoSection(
              children: [
                _InfoRow(
                  label: 'Etat de provision',
                  value: project.etatProvision.isEmpty ? '-1' : project.etatProvision,
                ),
              ],
            ),
            _InfoSection(
              children: [
                _InfoRow(
                  label: 'Référence',
                  value: project.reference.replaceFirst('Ref-', ''),
                ),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Client', value: project.clientName)],
            ),
            const SizedBox(height: 8),
            _InfoSection(
              children: [
                _InfoRow(
                  label: "Adresse d'installation",
                  value: project.adresseInstallation,
                ),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Zone', value: project.zone)],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Ville', value: project.city)],
            ),
            _InfoSection(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _InfoRow(
                        label: 'Contact client',
                        value: project.contactClient,
                      ),
                    ),
                    if (project.contactClient.isNotEmpty)
                      TextButton(
                        onPressed: () => _callPhone(project.contactClient),
                        child: const Text(
                          'Appuyez pour appeler!',
                          style: TextStyle(color: Color(0xFF1565C0)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'N° Commande', value: project.nCommande)],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'ND', value: project.nd)],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Offre', value: project.offre)],
            ),
            const SizedBox(height: 8),
            _InfoSection(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _InfoRow(label: 'Zone de NAP', value: project.zoneNap),
                    ),
                    Expanded(
                      child: _InfoRow(label: 'N°splitter', value: project.nSplitter),
                    ),
                  ],
                ),
              ],
            ),
            _InfoSection(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _InfoRow(
                        label: 'Numero Slimbox',
                        value: project.numeroSlimbox,
                      ),
                    ),
                    Expanded(
                      child: _InfoRow(label: 'Position', value: project.position),
                    ),
                  ],
                ),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Speed upload', value: project.speedUpload)],
            ),
            _InfoSection(
              children: [
                _InfoRow(label: 'Speed download', value: project.speedDownload),
              ],
            ),
            _InfoSection(
              highlighted: true,
              children: [_InfoRow(label: 'MAC', value: project.mac)],
            ),
            _InfoSection(
              children: [
                _InfoRow(label: 'ID Equipement', value: project.idEquipement),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'SN', value: project.sn)],
            ),
            _InfoSection(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Photos',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${project.photos.where((p) => p.imagePath != null).length}/${project.photos.length}',
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PhotosRaccordementScreen(projectId: widget.projectId),
                    ),
                  ),
                ),
              ],
            ),
            _InfoSection(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Signature Client',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (project.signatureBase64 != null)
                        const Icon(Icons.check_circle, color: Colors.green, size: 18),
                      if (project.qualiteService != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            '⭐ ${project.qualiteService}/10',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PhotosSignatureScreen(projectId: widget.projectId),
                    ),
                  ),
                ),
              ],
            ),
            _InfoSection(
              children: [_InfoRow(label: 'Commentaire', value: project.commentaire)],
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DocumentsScreen(project: project),
                  ),
                ),
                icon: const Icon(Icons.description, color: Colors.white),
                label: const Text(
                  '📄 Documents Officiels (PV / Fiche / Rapport)',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6A1B9A),
                  minimumSize: const Size(double.infinity, 52),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ElevatedButton.icon(
                onPressed: () => ShareService.share(project),
                icon: const Icon(Icons.share, color: Colors.white),
                label: const Text(
                  'Notifier / Partager',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  void _callPhone(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }
}

class _StatusActionButton extends StatelessWidget {
  final Project project;
  const _StatusActionButton({required this.project});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ProjectsProvider>();
    final isActive = project.status == ProjectStatus.finInstallation;
    return GestureDetector(
      onTap: () {
        project.status =
        isActive ? ProjectStatus.enAttente : ProjectStatus.finInstallation;
        provider.updateProject(project);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF607D8B) : const Color(0xFF1565C0),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          isActive ? 'NOACTIVER' : 'ACTIVER',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  final List<Widget> children;
  final bool highlighted;
  const _InfoSection({required this.children, this.highlighted = false});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: highlighted ? Colors.grey[300] : Colors.grey[100],
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.grey[300]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      if (value.isNotEmpty)
        Text(
          value,
          style: TextStyle(color: Colors.grey[700], fontSize: 14),
        ),
    ],
  );
}
