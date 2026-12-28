import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../models/projects_provider.dart';
import '../services/api_service.dart';

class ImportFromTextScreen extends StatefulWidget {
  const ImportFromTextScreen({super.key});

  @override
  State<ImportFromTextScreen> createState() => _ImportFromTextScreenState();
}

class _ImportFromTextScreenState extends State<ImportFromTextScreen> {
  static const Color _purple = Color(0xFF6A1B9A);

  final _rawTextCtrl = TextEditingController();
  final _clientCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _zoneCtrl = TextEditingController();
  final _commandeCtrl = TextEditingController();
  final _ndCtrl = TextEditingController();
  final _offreCtrl = TextEditingController();
  final _etatProvCtrl = TextEditingController();
  final _techCtrl = TextEditingController(
    text: ApiService.isAdmin ? '' : ApiService.technicien,
  );
  final _zoneNapCtrl = TextEditingController();
  final _splitterCtrl = TextEditingController();
  final _slimboxCtrl = TextEditingController();
  final _positionCtrl = TextEditingController();
  final _upCtrl = TextEditingController();
  final _downCtrl = TextEditingController();
  final _macCtrl = TextEditingController();
  final _equipIdCtrl = TextEditingController();
  final _snCtrl = TextEditingController(text: 'Maroc Telecom');
  final _commentCtrl = TextEditingController();

  ProjectStatus _status = ProjectStatus.enAttente;
  bool _parsed = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _rawTextCtrl,
      _clientCtrl,
      _cityCtrl,
      _refCtrl,
      _contactCtrl,
      _addressCtrl,
      _zoneCtrl,
      _commandeCtrl,
      _ndCtrl,
      _offreCtrl,
      _etatProvCtrl,
      _techCtrl,
      _zoneNapCtrl,
      _splitterCtrl,
      _slimboxCtrl,
      _positionCtrl,
      _upCtrl,
      _downCtrl,
      _macCtrl,
      _equipIdCtrl,
      _snCtrl,
      _commentCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _matchAfterKey(String text, List<String> keys) {
    for (final line in text.split('\n')) {
      final clean = line.trim();
      if (clean.isEmpty) continue;
      for (final key in keys) {
        final pattern = RegExp(
          '^${RegExp.escape(key)}\\s*:?\\s*(.*)\$',
          caseSensitive: false,
        );
        final m = pattern.firstMatch(clean);
        if (m != null) {
          return (m.group(1) ?? '').trim();
        }
      }
    }
    return '';
  }

  void _analyzeText() {
    final raw = _rawTextCtrl.text;
    if (raw.trim().isEmpty) return;

    final stateVal = _matchAfterKey(raw, ['State', 'Etat', 'Etat de la demande', 'Statut']);
    if (stateVal.isNotEmpty) {
      _status = ProjectStatusExtension.fromString(stateVal);
    }

    _etatProvCtrl.text = _matchAfterKey(raw, [
      'Etat de provision',
      'Etat provision',
      'Provision',
    ]);

    final refMatch = RegExp(r'\b(Ref-WOT\w+|WOT\w+)\b', caseSensitive: false)
        .firstMatch(raw);
    final refKeyVal = _matchAfterKey(raw, ['Reference', 'Référence', 'Ref']);
    _refCtrl.text = refKeyVal.isNotEmpty
        ? refKeyVal
        : (refMatch?.group(0) ?? _refCtrl.text);

    _commandeCtrl.text = _matchAfterKey(raw, [
      'Commande',
      'N° Commande',
      'N Commande',
      'Order',
    ]);
    _ndCtrl.text = _matchAfterKey(raw, ['ND']);
    _snCtrl.text = _matchAfterKey(raw, ['SN', 'Serial', 'N° Série']).isNotEmpty
        ? _matchAfterKey(raw, ['SN', 'Serial', 'N° Série'])
        : 'Maroc Telecom';
    _zoneNapCtrl.text = _matchAfterKey(raw, [
      'NAP',
      'Zone de NAP',
      'Zone NAP',
    ]);
    _offreCtrl.text = _matchAfterKey(raw, ['Offre', 'Offer']);
    _splitterCtrl.text = _matchAfterKey(raw, [
      'N° Splitter',
      'N Splitter',
      'Splitter',
    ]);
    _positionCtrl.text = _matchAfterKey(raw, [
      'Position de brin',
      'Position',
      'Brin',
    ]);
    _zoneCtrl.text = _matchAfterKey(raw, [
      'Plaque',
      'Zone',
    ]);
    _slimboxCtrl.text = _matchAfterKey(raw, [
      'Slimbox',
      'Numero Slimbox',
      'N° Slimbox',
    ]);
    _macCtrl.text = _matchAfterKey(raw, ['MAC', 'Adresse MAC']);
    _equipIdCtrl.text = _matchAfterKey(raw, ['ID Equipement', 'Equipement ID']);
    _contactCtrl.text = _matchAfterKey(raw, [
      'Contact',
      'Contact client',
      'Tel',
      'Téléphone',
    ]);
    _addressCtrl.text = _matchAfterKey(raw, [
      'Adresse',
      "Adresse d'installation",
    ]);
    _upCtrl.text = _matchAfterKey(raw, ['Speed upload', 'Upload']);
    _downCtrl.text = _matchAfterKey(raw, ['Speed download', 'Download']);
    _commentCtrl.text = _matchAfterKey(raw, [
      'Commentaire',
      'Remarque',
      'Observation',
    ]);

    // استخراج اسم العميل إذا ورد سطر مستقل بدون نقطتين لا يبدأ بكلمات مفتاحية
    final knownPrefixes = RegExp(
      r'^(state|etat|ref|wot|commande|nd|sn|nap|offre|splitter|position|plaque|zone|slimbox|mac|equipement|contact|adresse|speed|commentaire)\b',
      caseSensitive: false,
    );
    for (final line in raw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || t.contains(':') || knownPrefixes.hasMatch(t)) continue;
      _clientCtrl.text = t;
      break;
    }

    setState(() => _parsed = true);
  }

  Future<void> _saveImported() async {
    if (_clientCtrl.text.trim().isEmpty ||
        _cityCtrl.text.trim().isEmpty ||
        _refCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال اسم العميل والمدينة والمرجع')),
      );
      return;
    }

    setState(() => _saving = true);
    final project = Project(
      id: '',
      clientName: _clientCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      reference: _refCtrl.text.trim(),
      contactClient: _contactCtrl.text.trim(),
      adresseInstallation: _addressCtrl.text.trim(),
      zone: _zoneCtrl.text.trim(),
      nCommande: _commandeCtrl.text.trim(),
      nd: _ndCtrl.text.trim(),
      offre: _offreCtrl.text.trim(),
      etatProvision: _etatProvCtrl.text.trim(),
      status: _status,
      technicien: _techCtrl.text.trim().isNotEmpty
          ? _techCtrl.text.trim()
          : ApiService.technicien,
      zoneNap: _zoneNapCtrl.text.trim(),
      nSplitter: _splitterCtrl.text.trim(),
      numeroSlimbox: _slimboxCtrl.text.trim(),
      position: _positionCtrl.text.trim(),
      speedUpload: _upCtrl.text.trim(),
      speedDownload: _downCtrl.text.trim(),
      mac: _macCtrl.text.trim(),
      idEquipement: _equipIdCtrl.text.trim(),
      sn: _snCtrl.text.trim().isNotEmpty ? _snCtrl.text.trim() : 'Maroc Telecom',
      commentaire: _commentCtrl.text.trim(),
    );

    final ok = await context.read<ProjectsProvider>().addProject(project);
    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'تمت إضافة المشروع ومزامنته' : 'تمت الإضافة محلياً',
        ),
      ),
    );
    Navigator.pop(context);
  }

  Widget _box(TextEditingController ctrl, String label, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('استيراد من النص'),
        backgroundColor: _purple,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _box(_rawTextCtrl, 'الصق النص هنا...', maxLines: 7),
          _box(_cityCtrl, '* المدينة'),
          ElevatedButton.icon(
            onPressed: _analyzeText,
            icon: const Icon(Icons.search),
            label: const Text('تحليل النص'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 14),
          if (_parsed) ...[
            _box(_clientCtrl, 'Nom du client *'),
            _box(_refCtrl, 'Référence (WOT...) *'),
            _box(_contactCtrl, 'Contact client'),
            _box(_addressCtrl, "Adresse d'installation"),
            _box(_zoneCtrl, 'Zone'),
            _box(_commandeCtrl, 'N° Commande'),
            _box(_ndCtrl, 'ND'),
            _box(_offreCtrl, 'Offre'),
            _box(_etatProvCtrl, 'Etat de provision'),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<ProjectStatus>(
                value: _status,
                decoration: InputDecoration(
                  labelText: 'Etat de la demande',
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: ProjectStatus.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _status = v);
                },
              ),
            ),
            _box(_techCtrl, 'Technicien'),
            Row(
              children: [
                Expanded(child: _box(_zoneNapCtrl, 'Zone de NAP')),
                const SizedBox(width: 8),
                Expanded(child: _box(_splitterCtrl, 'N° splitter')),
              ],
            ),
            Row(
              children: [
                Expanded(child: _box(_slimboxCtrl, 'Numero Slimbox')),
                const SizedBox(width: 8),
                Expanded(child: _box(_positionCtrl, 'Position')),
              ],
            ),
            Row(
              children: [
                Expanded(child: _box(_upCtrl, 'Speed upload')),
                const SizedBox(width: 8),
                Expanded(child: _box(_downCtrl, 'Speed download')),
              ],
            ),
            _box(_macCtrl, 'MAC'),
            _box(_equipIdCtrl, 'ID Equipement'),
            _box(_snCtrl, 'SN'),
            _box(_commentCtrl, 'Commentaire', maxLines: 3),
            ElevatedButton.icon(
              onPressed: _saving ? null : _saveImported,
              icon: const Icon(Icons.check),
              label: Text(_saving ? 'جاري الحفظ...' : 'حفظ المشروع'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}