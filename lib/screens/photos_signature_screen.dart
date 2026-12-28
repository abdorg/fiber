import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../models/projects_provider.dart';

class PhotosSignatureScreen extends StatefulWidget {
  final String projectId;
  const PhotosSignatureScreen({super.key, required this.projectId});

  @override
  State<PhotosSignatureScreen> createState() => _PhotosSignatureScreenState();
}

class _PhotosSignatureScreenState extends State<PhotosSignatureScreen> {
  int? _qualite;
  String _ponctualite = 'OUI';
  final List<Offset?> _points = [];
  bool _hasSignature = false;

  Project? _findProject(ProjectsProvider provider) {
    final idx = provider.projects.indexWhere((p) => p.id == widget.projectId);
    return idx == -1 ? null : provider.projects[idx];
  }

  @override
  void initState() {
    super.initState();
    final project = _findProject(context.read<ProjectsProvider>());
    if (project != null) {
      _qualite = project.qualiteService;
      _ponctualite = project.ponctualite;
    }
  }

  Future<String?> _exportSignature() async {
    if (_points.isEmpty) return null;
    
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..color = const Color(0xFF3F51B5)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // رسم الخلفية البيضاء
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 400, 200),
      Paint()..color = Colors.white,
    );

    // رسم الخطوط
    for (int i = 0; i < _points.length - 1; i++) {
      if (_points[i] != null && _points[i + 1] != null) {
        canvas.drawLine(_points[i]!, _points[i + 1]!, paint);
      }
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(400, 200);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;
    
    final bytes = byteData.buffer.asUint8List();
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  Future<void> _save() async {
    final provider = context.read<ProjectsProvider>();
    final project = _findProject(provider);
    if (project == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Projet introuvable'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    String? signatureBase64;
    if (_hasSignature && _points.isNotEmpty) {
      signatureBase64 = await _exportSignature();
    }

    project.qualiteService = _qualite;
    project.ponctualite = _ponctualite;
    if (signatureBase64 != null) project.signatureBase64 = signatureBase64;

    final synced = await provider.updateProject(project);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            synced
                ? '✅ Signature enregistrée et synchronisée'
                : '⚠️ Signature sauvegardée localement (hors ligne)',
          ),
          backgroundColor: synced ? const Color(0xFF2E7D32) : Colors.orange,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PhotosSignature'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('SAVE',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Qualité + Ponctualité
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Qualité',
                          style: TextStyle(fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int?>(
                            value: _qualite,
                            isExpanded: true,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            hint: const Text('--'),
                            items: [
                              const DropdownMenuItem<int?>(value: null, child: Text('--')),
                              ...List.generate(10, (i) => DropdownMenuItem(
                                value: 10 - i,
                                child: Text('${10 - i}'),
                              )),
                            ],
                            onChanged: (v) => setState(() => _qualite = v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Ponctualité',
                          style: TextStyle(fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _ponctualite,
                            isExpanded: true,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            items: ['OUI', 'NON']
                                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                                .toList(),
                            onChanged: (v) => setState(() => _ponctualite = v!),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Signature header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                const Text('Signature Client',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() {
                    _points.clear();
                    _hasSignature = false;
                  }),
                  icon: const Icon(Icons.refresh, size: 18, color: Colors.red),
                  label: const Text('Effacer',
                      style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          ),

          // Signature canvas
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey[300]!, width: 1.5),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 4)],
              ),
              child: GestureDetector(
                onPanStart: (d) {
                  setState(() {
                    _points.add(d.localPosition);
                    _hasSignature = true;
                  });
                },
                onPanUpdate: (d) {
                  setState(() => _points.add(d.localPosition));
                },
                onPanEnd: (d) {
                  setState(() => _points.add(null));
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CustomPaint(
                    painter: _SignaturePainter(_points),
                    child: Container(),
                  ),
                ),
              ),
            ),
          ),

          if (!_hasSignature)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('وقّع هنا بإصبعك',
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
            ),

          // Save button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                backgroundColor: const Color(0xFF2E7D32),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Enregistrer la Signature',
                  style: TextStyle(fontSize: 16, color: Colors.white,
                      fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;
  _SignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF3F51B5)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      } else if (points[i] != null && points[i + 1] == null) {
        canvas.drawCircle(points[i]!, 1.5, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
      }
    }
  }

  @override
  bool shouldRepaint(_SignaturePainter old) => old.points != points;
}
