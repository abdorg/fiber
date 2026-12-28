import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/project.dart';
import '../services/api_service.dart';

class GenerateRapportScreen extends StatefulWidget {
  final Project project;
  const GenerateRapportScreen({super.key, required this.project});

  @override
  State<GenerateRapportScreen> createState() => _GenerateRapportScreenState();
}


String _resolveInterventionDate(Project p) {
  if (p.dateIntervention.trim().isNotEmpty) return p.dateIntervention.trim();
  final m = RegExp(r'\[DATE:([^\]]+)\]').firstMatch(p.commentaire);
  if (m != null) return m.group(1)!.trim();
  if (p.rendezVous != null && p.rendezVous!.trim().isNotEmpty) {
    return p.rendezVous!.trim().split(' ').first;
  }
  final now = DateTime.now();
  return '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
}

String _resolveInterventionTime(Project p) {
  if (p.heureIntervention.trim().isNotEmpty) return p.heureIntervention.trim();
  final m = RegExp(r'\[HEURE:([^\]]+)\]').firstMatch(p.commentaire);
  if (m != null) return m.group(1)!.trim();
  if (p.rendezVous != null && p.rendezVous!.contains(' ')) {
    return p.rendezVous!.trim().split(' ').last;
  }
  return '08:00';
}

String _resolveProjectType(Project p) {
  if (p.typeProjet.trim().isNotEmpty) return p.typeProjet.trim();
  final m = RegExp(r'\[TYPE:([^\]]+)\]').firstMatch(p.commentaire);
  if (m != null) return m.group(1)!.trim();
  return '';
}

String _cleanCommentaire(String raw) {
  return raw
      .replaceAll(RegExp(r'\[(?:TYPE|DATE|HEURE):[^\]]+\]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class _GenerateRapportScreenState extends State<GenerateRapportScreen> {
  bool _loading = false;
  String? _error;
  String? _savedPath;
  final _parentCtrl = TextEditingController();

  @override
  void dispose() { _parentCtrl.dispose(); super.dispose(); }

  Future<void> _generate() async {
    if (!ApiService.isConfigured) {
      setState(() => _error = 'يجب ضبط السيرفر في الإعدادات أولاً');
      return;
    }
    setState(() { _loading = true; _error = null; _savedPath = null; });
    try {
      final p = widget.project;

      // تحضير كل الصور كـ base64
      final Map<String, String> photosBase64 = {};
      for (final photo in p.photos) {
        final v = photo.imagePath;
        if (v == null || v.isEmpty) continue;
        if (v.startsWith('data:image')) {
          photosBase64[photo.label] = v;
        } else {
          final file = File(v);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            photosBase64[photo.label] =
                'data:image/jpeg;base64,${base64Encode(bytes)}';
          } else if (!v.contains('/') && v.length > 120) {
            photosBase64[photo.label] = 'data:image/jpeg;base64,$v';
          }
        }
      }

      // إضافة PV و Fiche من signatureBase64 إن وجدت
      if (p.signatureBase64 != null && p.signatureBase64!.isNotEmpty) {
        photosBase64['PV de réception'] = p.signatureBase64!;
      }

      final body = jsonEncode({
        'id':                  p.id,
        'reference':           p.reference.replaceAll('Ref-', ''),
        'nd':                  p.nd,
        'city':                p.city,
        'zone':                p.zone,
        'nCommande':           p.nCommande,
        'parent':              _parentCtrl.text.trim(),
        'clientName':          p.clientName,
        'offre':               p.offre.isEmpty ? 'Offre Internet FTTH B2C' : p.offre,
        'typeProjet':          _resolveProjectType(p),
        'dateIntervention':    _resolveInterventionDate(p),
        'heureIntervention':   _resolveInterventionTime(p),
        'commentaire':         _cleanCommentaire(p.commentaire),
        'qualiteService':      p.qualiteService,
        'ponctualite':         p.ponctualite,
        'adresseInstallation': p.adresseInstallation,
        'photos':              photosBase64,
      });

      final res = await http.post(
        Uri.parse('${ApiService.serverUrl}/generate_rapport.php'),
        headers: ApiService.authHeaders(jsonContent: true),
        body: body,
      ).timeout(const Duration(seconds: 120));

      final ct = res.headers['content-type'] ?? '';
      if (res.statusCode == 200 && ct.contains('wordprocessingml')) {
        final dir = Platform.isAndroid
            ? Directory('/storage/emulated/0/Download')
            : await getApplicationDocumentsDirectory();
        if (!await dir.exists()) await dir.create(recursive: true);
        final ref = p.reference.replaceAll('Ref-', '');
        final file = File('${dir.path}/Rapport-$ref.docx');
        await file.writeAsBytes(res.bodyBytes);
        setState(() => _savedPath = file.path);
      } else {
        String msg = 'فشل التوليد (${res.statusCode})';
        try { msg = jsonDecode(res.body)['message'] ?? msg; } catch (_) {}
        setState(() => _error = msg);
      }
    } catch (e) {
      setState(() => _error = 'خطأ: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final photoCount = p.photos.where((ph) => ph.imagePath != null).length;
    final hasPV = p.signatureBase64 != null && p.signatureBase64!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text("Rapport d'Intervention")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // معلومات
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('📋 Données du Client',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15,
                        color: Color(0xFF6A1B9A))),
                const Divider(),
                _row('Numéro', p.reference.replaceAll('Ref-', '')),
                _row('ND', p.nd),
                _row('Ville', p.city),
                _row('Zone', p.zone),
                _row('N° Commande', p.nCommande),
                _row('Nom Client', p.clientName),
                _row('Offre', p.offre.isEmpty ? 'Offre Internet FTTH B2C' : p.offre),
                _row('Adresse', p.adresseInstallation),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _parentCtrl,
                  decoration: InputDecoration(
                    labelText: 'N° Parent WO (اختياري)',
                    hintText: 'WO1238932',
                    filled: true, fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),

          // الصور
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('📷 الصور',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15,
                          color: Color(0xFF6A1B9A))),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: photoCount > 0 ? Colors.green : Colors.orange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('$photoCount / ${p.photos.length}',
                        style: const TextStyle(color: Colors.white, fontSize: 12,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
                const Divider(),
                // PV status
                Row(children: [
                  Icon(hasPV ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: hasPV ? Colors.green : Colors.grey, size: 18),
                  const SizedBox(width: 6),
                  Text('PV de réception / Signature',
                      style: TextStyle(color: hasPV ? Colors.green : Colors.grey,
                          fontSize: 13)),
                ]),
                const SizedBox(height: 8),
                if (photoCount == 0)
                  const Text('لا توجد صور — أضف الصور من شاشة Photos',
                      style: TextStyle(color: Colors.orange, fontSize: 13))
                else
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: p.photos
                        .where((ph) => ph.imagePath != null)
                        .map((ph) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.file(File(ph.imagePath!),
                              width: 55, height: 55, fit: BoxFit.cover),
                        ),
                        SizedBox(
                          width: 60,
                          child: Text(ph.label,
                              style: const TextStyle(fontSize: 8),
                              maxLines: 2, textAlign: TextAlign.center),
                        ),
                      ],
                    )).toList(),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: _loading ? null : _generate,
            icon: _loading
                ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.description, color: Colors.white),
            label: Text(
              _loading ? 'جارٍ التوليد...' : "توليد Rapport (.docx) + Inwi",
              style: const TextStyle(color: Colors.white, fontSize: 15,
                  fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6A1B9A),
              minimumSize: const Size(double.infinity, 54),
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200)),
              child: Text(_error!, style: TextStyle(color: Colors.red[700])),
            ),
          ],

          if (_savedPath != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.green[50],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade300)),
              child: Column(children: [
                const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 44),
                const SizedBox(height: 8),
                const Text('✅ Rapport généré avec succès!',
                    style: TextStyle(fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32), fontSize: 15)),
                Text(_savedPath!, style: const TextStyle(fontSize: 11, color: Colors.grey),
                    textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => OpenFilex.open(_savedPath!),
                      icon: const Icon(Icons.open_in_new, color: Colors.white),
                      label: const Text('فتح', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => Share.shareXFiles([XFile(_savedPath!)],
                          subject: 'Rapport ${widget.project.reference}'),
                      icon: const Icon(Icons.share, color: Colors.white),
                      label: const Text('مشاركة', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6A1B9A)),
                    ),
                  ),
                ]),
              ]),
            ),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        SizedBox(width: 110, child: Text(label,
            style: const TextStyle(fontSize: 12, color: Colors.grey))),
        Expanded(child: Text(value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}
