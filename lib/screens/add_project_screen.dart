import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/project.dart';
import '../models/projects_provider.dart';

class ProjectPhotoItem {
  String label;
  String? base64Data;
  String? urlOrPath;
  Uint8List? bytes;

  ProjectPhotoItem({
    required this.label,
    this.base64Data,
    this.urlOrPath,
    this.bytes,
  });

  bool get hasImage =>
      (bytes != null && bytes!.isNotEmpty) ||
          (base64Data != null && base64Data!.isNotEmpty) ||
          (urlOrPath != null && urlOrPath!.isNotEmpty);
}

class AddProjectScreen extends StatefulWidget {
  final Project? initialProject;
  final String? editProjectId;
  final List<String> technicians;

  const AddProjectScreen({
    super.key,
    this.initialProject,
    this.editProjectId,
    this.technicians = const [],
  });

  @override
  State<AddProjectScreen> createState() => _AddProjectScreenState();
}

class _AddProjectScreenState extends State<AddProjectScreen> {
  static const Color _purple = Color(0xFF6A1B9A);
  static const Color _blueBtn = Color(0xFF1E88E5);
  static const Color _greenBtn = Color(0xFF2E7D32);

  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  // Informations Client
  final _clientNameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _adresseCtrl = TextEditingController();
  final _zoneCtrl = TextEditingController();
  final _nCommandeCtrl = TextEditingController();
  final _ndCtrl = TextEditingController();
  final _offreCtrl = TextEditingController();
  final _etatProvisionCtrl = TextEditingController();

  // État, Type & Planification
  String? _typeProjet; // VULA / FMD / null
  late ProjectStatus _status;
  late DateTime _dateIntervention;
  late TimeOfDay _heureIntervention;
  final _technicienCtrl = TextEditingController();

  // Équipement & Commentaire
  final _zoneNapCtrl = TextEditingController();
  final _nSplitterCtrl = TextEditingController();
  final _numeroSlimboxCtrl = TextEditingController();
  final _positionCtrl = TextEditingController();
  final _speedUploadCtrl = TextEditingController();
  final _speedDownloadCtrl = TextEditingController();
  final _macCtrl = TextEditingController();
  final _idEquipementCtrl = TextEditingController();
  final _snCtrl = TextEditingController();
  final _commentaireCtrl = TextEditingController();

  // Photos du Projet
  final _photoTitleCtrl = TextEditingController();
  final List<ProjectPhotoItem> _photos = [];

  // Signature Client & Qualité
  int? _qualite;
  String _ponctualite = 'OUI';
  final List<List<Offset>> _sigStrokes = [];
  List<Offset> _currentStroke = [];
  Uint8List? _existingSignatureBytes;
  bool _signatureCleared = false;

  bool _isSaving = false;

  Project? _resolvedInitialProject;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    Project? p = widget.initialProject;
    if (p == null && widget.editProjectId != null && widget.editProjectId!.isNotEmpty) {
      try {
        p = context.read<ProjectsProvider>().projects.firstWhere(
              (item) => item.id == widget.editProjectId,
            );
      } catch (_) {
        p = null;
      }
    }
    _resolvedInitialProject = p;

    _clientNameCtrl.text = p?.clientName ?? '';
    _cityCtrl.text = p?.city ?? '';
    _referenceCtrl.text = (p?.reference ?? '').replaceFirst(RegExp(r'^Ref-', caseSensitive: false), '');
    _contactCtrl.text = p?.contactClient ?? '';
    _adresseCtrl.text = p?.adresseInstallation ?? '';
    _zoneCtrl.text = p?.zone ?? '';
    _nCommandeCtrl.text = p?.nCommande ?? '';
    _ndCtrl.text = p?.nd ?? '';
    _offreCtrl.text = p?.offre ?? '';
    _etatProvisionCtrl.text = p?.etatProvision ?? '';

    _typeProjet = (p?.typeProjet != null && p!.typeProjet.isNotEmpty) ? p.typeProjet : null;
    _status = p?.status ?? ProjectStatus.enAttente;

    DateTime parsedDate = DateTime(now.year, now.month, now.day);
    if (p?.dateIntervention != null && p!.dateIntervention.trim().isNotEmpty) {
      final parts = p.dateIntervention.trim().split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          parsedDate = DateTime(y, m, d);
        }
      }
    }
    _dateIntervention = parsedDate;

    TimeOfDay parsedTime = TimeOfDay(hour: now.hour, minute: now.minute);
    if (p?.heureIntervention != null && p!.heureIntervention.trim().isNotEmpty) {
      final tParts = p.heureIntervention.trim().split(':');
      if (tParts.length >= 2) {
        final h = int.tryParse(tParts[0]);
        final min = int.tryParse(tParts[1]);
        if (h != null && min != null) {
          parsedTime = TimeOfDay(hour: h.clamp(0, 23), minute: min.clamp(0, 59));
        }
      }
    }
    _heureIntervention = parsedTime;

    _technicienCtrl.text = (p?.technicien != null && p!.technicien.isNotEmpty)
        ? p.technicien
        : (widget.technicians.isNotEmpty
            ? widget.technicians.first
            : 'ABDELLATIF REGRAGUI');

    _zoneNapCtrl.text = p?.zoneNap ?? '';
    _nSplitterCtrl.text = p?.nSplitter ?? '';
    _numeroSlimboxCtrl.text = p?.numeroSlimbox ?? '';
    _positionCtrl.text = p?.position ?? '';
    _speedUploadCtrl.text = p?.speedUpload ?? '';
    _speedDownloadCtrl.text = p?.speedDownload ?? '';
    _macCtrl.text = p?.mac ?? '';
    _idEquipementCtrl.text = p?.idEquipement ?? '';
    _snCtrl.text = p?.sn ?? '';
    _commentaireCtrl.text = p?.commentaire ?? '';
    _qualite = p?.qualiteService;
    _ponctualite = (p?.ponctualite != null && p!.ponctualite.isNotEmpty) ? p.ponctualite : 'OUI';
    if (p?.signatureBase64 != null && p!.signatureBase64!.isNotEmpty) {
      try {
        final rawB64 = p.signatureBase64!.contains(',')
            ? p.signatureBase64!.split(',').last
            : p.signatureBase64!;
        _existingSignatureBytes = base64Decode(rawB64);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _clientNameCtrl.dispose();
    _cityCtrl.dispose();
    _referenceCtrl.dispose();
    _contactCtrl.dispose();
    _adresseCtrl.dispose();
    _zoneCtrl.dispose();
    _nCommandeCtrl.dispose();
    _ndCtrl.dispose();
    _offreCtrl.dispose();
    _etatProvisionCtrl.dispose();
    _technicienCtrl.dispose();
    _zoneNapCtrl.dispose();
    _nSplitterCtrl.dispose();
    _numeroSlimboxCtrl.dispose();
    _positionCtrl.dispose();
    _speedUploadCtrl.dispose();
    _speedDownloadCtrl.dispose();
    _macCtrl.dispose();
    _idEquipementCtrl.dispose();
    _snCtrl.dispose();
    _commentaireCtrl.dispose();
    _photoTitleCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '$mm/$dd/${d.year}';
  }

  String _formatTime(BuildContext context, TimeOfDay t) {
    return t.format(context);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateIntervention,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _dateIntervention = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _heureIntervention,
    );
    if (picked != null) {
      setState(() => _heureIntervention = picked);
    }
  }

  Future<void> _addPhoto() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final title = _photoTitleCtrl.text.trim().isNotEmpty
        ? _photoTitleCtrl.text.trim()
        : (file.name.isNotEmpty ? file.name : 'Photo ${_photos.length + 1}');

    setState(() {
      _photos.add(
        ProjectPhotoItem(
          label: title,
          bytes: bytes,
          base64Data: base64Encode(bytes),
        ),
      );
      _photoTitleCtrl.clear();
    });
  }

  void _removePhoto(int index) {
    setState(() => _photos.removeAt(index));
  }

  void _clearSignature() {
    setState(() {
      _sigStrokes.clear();
      _currentStroke = [];
      _existingSignatureBytes = null;
      _signatureCleared = true;
    });
  }

  Future<String?> _exportSignatureBase64(Size canvasSize) async {
    if (_sigStrokes.isEmpty && (_signatureCleared || _existingSignatureBytes == null)) {
      return null;
    }
    if (_sigStrokes.isEmpty && _existingSignatureBytes != null) {
      return base64Encode(_existingSignatureBytes!);
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height),
      Paint()..color = Colors.white,
    );

    final paint = Paint()
      ..color = const Color(0xFF3F51B5)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in _sigStrokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawPoints(ui.PointMode.points, stroke, paint);
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(
      canvasSize.width.toInt().clamp(1, 2000),
      canvasSize.height.toInt().clamp(1, 2000),
    );
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;
    return base64Encode(byteData.buffer.asUint8List());
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final rawRef = _referenceCtrl.text.trim();
      final formattedRef = rawRef.isEmpty
          ? ''
          : (rawRef.toLowerCase().startsWith('ref-') ? rawRef : 'Ref-$rawRef');

      final metaTags = <String>[
        if (_typeProjet != null && _typeProjet!.isNotEmpty) '[TYPE:$_typeProjet]',
        '[DATE:${_dateIntervention.year.toString().padLeft(4, '0')}-${_dateIntervention.month.toString().padLeft(2, '0')}-${_dateIntervention.day.toString().padLeft(2, '0')}]',
        '[HEURE:${_heureIntervention.hour.toString().padLeft(2, '0')}:${_heureIntervention.minute.toString().padLeft(2, '0')}]',
      ].join(' ');

      final baseComment = _commentaireCtrl.text.trim();
      final combinedComment =
      [baseComment, metaTags].where((s) => s.isNotEmpty).join(' ');

      final exportedSig = await _exportSignatureBase64(const Size(360, 150));
      final baseProj = _resolvedInitialProject;
      final dateIso = '${_dateIntervention.year.toString().padLeft(4, '0')}-${_dateIntervention.month.toString().padLeft(2, '0')}-${_dateIntervention.day.toString().padLeft(2, '0')}';
      final timeStr = '${_heureIntervention.hour.toString().padLeft(2, '0')}:${_heureIntervention.minute.toString().padLeft(2, '0')}';

      final mergedPhotos = List<PhotoItem>.from(baseProj?.photos ?? const []);
      for (final item in _photos) {
        if (item.hasImage) {
          final idx = mergedPhotos.indexWhere((m) => m.label == item.label);
          final photoObj = PhotoItem(
            label: item.label,
            imagePath: item.urlOrPath ?? item.base64Data,
          );
          if (idx >= 0) {
            mergedPhotos[idx] = photoObj;
          } else {
            mergedPhotos.add(photoObj);
          }
        }
      }

      final project = Project(
        id: baseProj?.id ?? '',
        clientName: _clientNameCtrl.text.trim().toUpperCase(),
        city: _cityCtrl.text.trim().toUpperCase(),
        reference: formattedRef,
        status: _status,
        rendezVous: '$dateIso $timeStr',
        etatProvision: _etatProvisionCtrl.text.trim(),
        adresseInstallation: _adresseCtrl.text.trim(),
        zone: _zoneCtrl.text.trim(),
        contactClient: _contactCtrl.text.trim(),
        nCommande: _nCommandeCtrl.text.trim(),
        nd: _ndCtrl.text.trim(),
        zoneNap: _zoneNapCtrl.text.trim(),
        nSplitter: _nSplitterCtrl.text.trim(),
        numeroSlimbox: _numeroSlimboxCtrl.text.trim(),
        position: _positionCtrl.text.trim(),
        speedUpload: _speedUploadCtrl.text.trim(),
        speedDownload: _speedDownloadCtrl.text.trim(),
        mac: _macCtrl.text.trim(),
        idEquipement: _idEquipementCtrl.text.trim(),
        sn: _snCtrl.text.trim(),
        commentaire: combinedComment,
        offre: _offreCtrl.text.trim(),
        typeProjet: _typeProjet ?? '',
        dateIntervention: dateIso,
        heureIntervention: timeStr,
        qualiteService: _qualite,
        ponctualite: _ponctualite,
        signatureBase64: exportedSig ?? (_signatureCleared ? null : baseProj?.signatureBase64),
        technicien: _technicienCtrl.text.trim(),
        photos: mergedPhotos,
        createdAt: baseProj?.createdAt,
      );

      final provider = context.read<ProjectsProvider>();
      if (baseProj != null && baseProj.id.isNotEmpty) {
        await provider.updateProject(project);
      } else {
        await provider.addProject(project);
      }
      if (mounted) Navigator.pop(context, project);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = _resolvedInitialProject != null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3E5F5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
          elevation: 0.5,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black87),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            isEdit ? 'Modifier Projet' : 'Nouveau Projet',
            style: const TextStyle(
              color: _purple,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                  children: [
                    // البطاقة الأولى: معلومات العميل، الحالة/التخطيط، المعدات والتعليق
                    _buildCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _sectionTitle('Informations Client'),
                          _buildTextField(
                            _clientNameCtrl,
                            '* Nom du client',
                            required: true,
                          ),
                          _buildTextField(
                            _cityCtrl,
                            '* Ville',
                            required: true,
                          ),
                          _buildTextField(
                            _referenceCtrl,
                            '* Référence (WOT...)',
                            required: true,
                          ),
                          _buildTextField(_contactCtrl, 'Contact client'),
                          _buildTextField(
                              _adresseCtrl, "Adresse d'installation"),
                          _buildTextField(_zoneCtrl, 'Zone'),
                          _buildTextField(_nCommandeCtrl, 'N° Commande'),
                          _buildTextField(_ndCtrl, 'ND'),
                          _buildTextField(_offreCtrl, 'Offre'),
                          _buildTextField(_etatProvisionCtrl, 'Etat de provision'),
                          const SizedBox(height: 8),
                          _sectionTitle('État, Type & Planification'),
                          _buildFieldLabel('Type de projet (VULA / FMD)'),
                          DropdownButtonFormField<String?>(
                            value: _typeProjet,
                            isExpanded: true,
                            decoration: _dropdownDecoration(
                              borderColor: _purple,
                              borderWidth: 1.5,
                            ),
                            items: const [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text('-- Non spécifié --'),
                              ),
                              DropdownMenuItem<String?>(
                                value: 'VULA',
                                child: Text('VULA'),
                              ),
                              DropdownMenuItem<String?>(
                                value: 'FMD',
                                child: Text('FMD'),
                              ),
                            ],
                            onChanged: (v) => setState(() => _typeProjet = v),
                          ),
                          const SizedBox(height: 12),
                          _buildFieldLabel('Etat de la demande'),
                          DropdownButtonFormField<ProjectStatus>(
                            value: _status,
                            isExpanded: true,
                            decoration: _dropdownDecoration(),
                            items: ProjectStatus.values
                                .map(
                                  (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.label),
                              ),
                            )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _status = v);
                            },
                          ),
                          if (_status == ProjectStatus.planifier) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3E5F5),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFCE93D8)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'Planifier تحديد موعد',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      color: Color(0xFF4A148C),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildFieldLabel('* Date du rendez-vous'),
                                  _buildPickerField(
                                    valueText: _formatDate(_dateIntervention),
                                    suffixIcon: Icons.calendar_today_outlined,
                                    onTap: _pickDate,
                                  ),
                                  const SizedBox(height: 10),
                                  _buildFieldLabel('* Heure du rendez-vous'),
                                  _buildPickerField(
                                    valueText: _formatTime(context, _heureIntervention),
                                    suffixIcon: Icons.access_time,
                                    onTap: _pickTime,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          _buildFieldLabel("Date d'intervention"),
                          _buildPickerField(
                            valueText: _formatDate(_dateIntervention),
                            suffixIcon: Icons.calendar_today_outlined,
                            onTap: _pickDate,
                          ),
                          const SizedBox(height: 12),
                          _buildFieldLabel("Heure d'intervention"),
                          _buildPickerField(
                            valueText: _formatTime(context, _heureIntervention),
                            suffixIcon: Icons.access_time,
                            onTap: _pickTime,
                          ),
                          const SizedBox(height: 12),
                          _buildFieldLabel('Technicien'),
                          _buildTextField(
                            _technicienCtrl,
                            null,
                            alignEnd: true,
                          ),
                          const SizedBox(height: 8),
                          _sectionTitle('Équipement'),
                          _buildTextField(_zoneNapCtrl, 'Zone de NAP'),
                          _buildTextField(_nSplitterCtrl, 'N° splitter'),
                          _buildTextField(_numeroSlimboxCtrl, 'Numero Slimbox'),
                          _buildTextField(_positionCtrl, 'Position'),
                          _buildTextField(_speedUploadCtrl, 'Speed upload'),
                          _buildTextField(_speedDownloadCtrl, 'Speed download'),
                          _buildTextField(_macCtrl, 'MAC'),
                          _buildTextField(_idEquipementCtrl, 'ID Equipement'),
                          _buildTextField(
                            _snCtrl,
                            'SN',
                            hintText: 'Ex: 48575443... / SN ONT',
                            hintAlignEnd: true,
                          ),
                          const SizedBox(height: 8),
                          _sectionTitle('Commentaire'),
                          TextFormField(
                            controller: _commentaireCtrl,
                            maxLines: 3,
                            decoration: _inputDecoration(null).copyWith(
                              suffixIcon: const Padding(
                                padding: EdgeInsets.only(top: 28, right: 6),
                                child: Icon(
                                  Icons.drag_handle,
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // البطاقة الثانية: صور المشروع والتوقيع والجودة
                    _buildCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _sectionTitle('Photos du Projet'),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                onPressed: _addPhoto,
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text(
                                  'Ajouter Photo',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _blueBtn,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _photoTitleCtrl,
                                  decoration: _inputDecoration(
                                    'Titre de la photo (ex: Passage Câble 1...)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (_photos.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'لا توجد صور مرفقة بهذا المشروع',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _photos.length,
                              gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 1.05,
                              ),
                              itemBuilder: (context, index) {
                                final item = _photos[index];
                                return Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey[300]!),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius:
                                          BorderRadius.circular(6),
                                          child: item.bytes != null
                                              ? Image.memory(
                                            item.bytes!,
                                            fit: BoxFit.cover,
                                          )
                                              : const Icon(Icons.image),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.label,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _removePhoto(index),
                                            child: const Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                              color: Colors.red,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          const SizedBox(height: 16),
                          _sectionTitle('Signature Client & Qualité'),
                          _buildFieldLabel('Qualité (/10)'),
                          DropdownButtonFormField<int?>(
                            value: _qualite,
                            isExpanded: true,
                            decoration: _dropdownDecoration(),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text('--'),
                                ),
                              ),
                              ...List.generate(
                                11,
                                    (i) => DropdownMenuItem<int?>(
                                  value: i,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Text('$i'),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() => _qualite = v),
                          ),
                          const SizedBox(height: 12),
                          _buildFieldLabel('Ponctualité'),
                          DropdownButtonFormField<String>(
                            value: _ponctualite,
                            isExpanded: true,
                            decoration: _dropdownDecoration(),
                            items: const [
                              DropdownMenuItem(
                                value: 'OUI',
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text('OUI'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'NON',
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text('NON'),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _ponctualite = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                onPressed: _clearSignature,
                                icon: const Icon(
                                  Icons.refresh,
                                  size: 16,
                                  color: Colors.red,
                                ),
                                label: const Text(
                                  'Effacer',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              _buildFieldLabel('Signature Client'),
                            ],
                          ),
                          Container(
                            height: 160,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: GestureDetector(
                                onPanStart: (details) {
                                  setState(() {
                                    _signatureCleared = false;
                                    _currentStroke = [details.localPosition];
                                    _sigStrokes.add(_currentStroke);
                                  });
                                },
                                onPanUpdate: (details) {
                                  setState(() {
                                    _currentStroke.add(details.localPosition);
                                  });
                                },
                                onPanEnd: (_) {
                                  _currentStroke = [];
                                },
                                child: CustomPaint(
                                  painter: _SignaturePainter(
                                    strokes: _sigStrokes,
                                    backgroundBytes: _signatureCleared
                                        ? null
                                        : _existingSignatureBytes,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // زر الحفظ الأخضر السفلي الثابت
              Container(
                color: const Color(0xFFF3E5F5),
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _greenBtn,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                        : const Text(
                      'Enregistrer',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: child,
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        textAlign: TextAlign.end,
        style: const TextStyle(
          color: _purple,
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        textAlign: TextAlign.end,
        style: const TextStyle(
          color: Color(0xFF455A64),
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController ctrl,
      String? label, {
        bool required = false,
        String? hintText,
        bool hintAlignEnd = false,
        bool alignEnd = false,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
        decoration: _inputDecoration(
          label,
          hintText: hintText,
          hintAlignEnd: hintAlignEnd,
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Champ requis' : null
            : null,
      ),
    );
  }

  Widget _buildPickerField({
    required String valueText,
    required IconData suffixIcon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.grey[50],
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 13,
          ),
          suffixIcon: Icon(suffixIcon, color: Colors.black87, size: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            valueText,
            style: const TextStyle(fontSize: 14, color: Colors.black87),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
      String? label, {
        String? hintText,
        bool hintAlignEnd = false,
      }) {
    return InputDecoration(
      labelText: label,
      alignLabelWithHint: true,
      labelStyle: const TextStyle(color: Color(0xFF546E7A), fontSize: 13),
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      filled: true,
      fillColor: Colors.grey[50],
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    );
  }

  InputDecoration _dropdownDecoration({
    Color? borderColor,
    double borderWidth = 1,
  }) {
    final color = borderColor ?? Colors.grey[300]!;
    return InputDecoration(
      filled: true,
      fillColor: Colors.grey[50],
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: borderWidth),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: borderWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Uint8List? backgroundBytes;

  _SignaturePainter({
    required this.strokes,
    this.backgroundBytes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF3F51B5)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawPoints(ui.PointMode.points, stroke, paint);
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}