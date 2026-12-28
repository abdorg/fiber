import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/project.dart';
import '../services/api_service.dart';

class DocumentsScreen extends StatefulWidget {
  final Project project;
  const DocumentsScreen({super.key, required this.project});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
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

class _DocumentsScreenState extends State<DocumentsScreen> {
  final Map<String, dynamic> _state = {'pv':null,'fiche':null,'rapport':null};

  late final TextEditingController _heureDebutCtrl;
  late final TextEditingController _heureFinCtrl;
  final _typeModemCtrl  = TextEditingController(text: 'FIBER HOME');
  final _rapportCtrl    = TextEditingController(text: 'Racc D3 : OK Test des services : OK');
  final _parentCtrl     = TextEditingController();
  bool _internetOK=true, _voipOK=true, _wifiOK=true;

  @override
  void initState() {
    super.initState();
    final rawTime = _resolveInterventionTime(widget.project);
    final parts = rawTime.split(':');
    final startHour = int.tryParse(parts.first.replaceAll(RegExp(r'[^0-9]'), '')) ?? 8;
    final startMin = parts.length > 1 ? (int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) : 0;
    final endHour = (startHour + 1) % 24;
    _heureDebutCtrl = TextEditingController(
      text: '${startHour.toString().padLeft(2, '0')}H${startMin.toString().padLeft(2, '0')}',
    );
    _heureFinCtrl = TextEditingController(
      text: '${endHour.toString().padLeft(2, '0')}H${startMin.toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _heureDebutCtrl.dispose(); _heureFinCtrl.dispose();
    _typeModemCtrl.dispose(); _rapportCtrl.dispose(); _parentCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate(String type) async {
    if (!ApiService.isConfigured) {
      _snack('⚠️ يجب ضبط السيرفر في الإعدادات أولاً', Colors.orange);
      return;
    }
    setState(() => _state[type] = true);
    try {
      final p = widget.project;

      // جمع الصور
      final Map<String, String> photos = {};
      for (final ph in p.photos) {
        final pathOrB64 = ph.imagePath;
        if (pathOrB64 == null || pathOrB64.isEmpty) continue;
        if (pathOrB64.startsWith('data:image')) {
          photos[ph.label] = pathOrB64;
        } else {
          final f = File(pathOrB64);
          if (await f.exists()) {
            photos[ph.label] = 'data:image/jpeg;base64,${base64Encode(await f.readAsBytes())}';
          } else if (!pathOrB64.contains('/') && pathOrB64.length > 120) {
            photos[ph.label] = 'data:image/jpeg;base64,$pathOrB64';
          }
        }
      }

      // التوقيع محفوظ في signatureBase64 — يُستخدم في PV و Fiche و Rapport
      final sig = p.signatureBase64;

      final body = jsonEncode({
        'type':                type,
        'id':                  p.id,
        'reference':           p.reference.replaceAll('Ref-',''),
        'nd':                  p.nd,
        'city':                p.city,
        'zone':                p.zone,
        'nCommande':           p.nCommande,
        'parent':              _parentCtrl.text.trim(),
        'clientName':          p.clientName,
        'contactClient':       p.contactClient,
        'adresseInstallation': p.adresseInstallation,
        'offre':               p.offre.isEmpty ? 'Offre Internet FTTH B2C' : p.offre,
        'mac':                 p.mac,
        'sn':                  p.sn,
        'speedUpload':         p.speedUpload,
        'speedDownload':       p.speedDownload,
        'technicien':          p.technicien.isNotEmpty ? p.technicien : ApiService.technicien,
        'typeProjet':          _resolveProjectType(p),
        'dateIntervention':    _resolveInterventionDate(p),
        'heureIntervention':   _resolveInterventionTime(p),
        'commentaire':         _cleanCommentaire(p.commentaire),
        'qualiteService':      p.qualiteService,
        'ponctualite':         p.ponctualite,
        'heureDebut':          _heureDebutCtrl.text,
        'heureFin':            _heureFinCtrl.text,
        'typeModem':           _typeModemCtrl.text,
        'rapportTechnique':    _rapportCtrl.text,
        'internetOK':          _internetOK,
        'voipOK':              _voipOK,
        'wifiOK':              _wifiOK,
        'signatureBase64':     sig,  // يُستخدم في PV و Fiche
        'photos':              photos,
      });

      final res = await http.post(
        Uri.parse('${ApiService.serverUrl}/generate_doc.php'),
        headers: ApiService.authHeaders(jsonContent: true),
        body: body,
      ).timeout(const Duration(seconds: 120));

      final ct = res.headers['content-type'] ?? '';
      if (res.statusCode == 200 && ct.contains('wordprocessingml')) {
        final dir = Platform.isAndroid
            ? Directory('/storage/emulated/0/Download')
            : await _fallbackDir();
        if (!await dir.exists()) await dir.create(recursive: true);
        final names = {'pv':'PV','fiche':'Fiche','rapport':'Rapport'};
        final ref = p.reference.replaceAll('Ref-','');
        final file = File('${dir.path}/${names[type]}-$ref.docx');
        await file.writeAsBytes(res.bodyBytes);
        setState(() => _state[type] = file.path);
      } else {
        String msg = 'خطأ ${res.statusCode}';
        try { msg = jsonDecode(res.body)['message'] ?? msg; } catch (_) {}
        setState(() => _state[type] = 'err:$msg');
      }
    } catch (e) {
      setState(() => _state[type] = 'err:$e');
    }
  }

  // iOS (and any non-Android platform): the app sandbox Documents folder.
  // (/tmp is not writable inside the iOS sandbox.)
  Future<Directory> _fallbackDir() async {
    return getApplicationDocumentsDirectory();
  }

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(msg), backgroundColor:color));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final photoCount = p.photos.where((ph) => ph.imagePath != null).length;
    final hasSig = p.signatureBase64 != null && p.signatureBase64!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Documents Officiels')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Info projet ──
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal:10,vertical:4),
                    decoration: BoxDecoration(color:const Color(0xFF6A1B9A),
                        borderRadius:BorderRadius.circular(20)),
                    child: const Text('inwi', style:TextStyle(color:Colors.white,
                        fontWeight:FontWeight.bold, fontSize:14)),
                  ),
                  const SizedBox(width:10),
                  Expanded(child: Text(p.reference,
                      style:const TextStyle(fontWeight:FontWeight.bold, fontSize:14))),
                ]),
                const SizedBox(height:8),
                Text(p.clientName, style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600)),
                Text(p.city, style:TextStyle(color:Colors.grey[600])),
                const SizedBox(height:8),
                // Status des éléments
                _statusRow(Icons.photo_camera, '$photoCount/${p.photos.length} صورة', photoCount > 0),
                _statusRow(Icons.draw, hasSig ? 'توقيع العميل موجود ✓' : 'لا يوجد توقيع — أضفه من Signature',hasSig),
              ]),
            ),
          ),
          const SizedBox(height:12),

          // ── حقول التدخل ──
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('⏰ تفاصيل التدخل',
                    style: TextStyle(fontWeight:FontWeight.bold, fontSize:14, color:Color(0xFF6A1B9A))),
                const SizedBox(height:10),
                Row(children:[
                  Expanded(child:_field(_heureDebutCtrl,'Heure début')),
                  const SizedBox(width:10),
                  Expanded(child:_field(_heureFinCtrl,'Heure fin')),
                ]),
                const SizedBox(height:8),
                _field(_typeModemCtrl,'Type Modem'),
                const SizedBox(height:8),
                _field(_parentCtrl,'N° Parent WO (اختياري)'),
                const SizedBox(height:8),
                _field(_rapportCtrl,'Rapport Technique',lines:2),
                const SizedBox(height:8),
                const Text('Résultats Test Services:',
                    style:TextStyle(fontWeight:FontWeight.w600,fontSize:12)),
                Row(children:[
                  _chk('Internet',_internetOK,(v)=>setState(()=>_internetOK=v!)),
                  _chk('VoIP',_voipOK,(v)=>setState(()=>_voipOK=v!)),
                  _chk('Wifi',_wifiOK,(v)=>setState(()=>_wifiOK=v!)),
                ]),
              ]),
            ),
          ),
          const SizedBox(height:16),

          // ══ 3 أزرار ══
          _docCard(type:'pv', icon:Icons.receipt_long,
            title:'PV de Réception',
            subtitle:'وثيقة الاستلام الرسمية مع توقيع العميل',
            color:const Color(0xFF6A1B9A),
            note: hasSig ? null : '⚠️ أضف توقيع العميل من شاشة Signature'),

          const SizedBox(height:10),
          _docCard(type:'fiche', icon:Icons.engineering,
            title:"Fiche d'Intervention",
            subtitle:'فيش التدخل التقني - تنسيق landscape',
            color:const Color(0xFF1565C0),
            note: null),

          const SizedBox(height:10),
          _docCard(type:'rapport', icon:Icons.photo_library,
            title:"Rapport d'Intervention",
            subtitle:'التقرير الكامل + كل الصور + PV + Fiche',
            color:const Color(0xFF2E7D32),
            note: photoCount == 0 ? '⚠️ لا توجد صور — أضفها من شاشة Photos' : null),

          const SizedBox(height:30),
        ],
      ),
    );
  }

  Widget _statusRow(IconData icon, String text, bool ok) => Padding(
    padding: const EdgeInsets.only(bottom:4),
    child: Row(children:[
      Icon(ok ? Icons.check_circle : Icons.warning_amber,
          size:16, color: ok ? Colors.green : Colors.orange),
      const SizedBox(width:6),
      Text(text, style:TextStyle(fontSize:12,
          color: ok ? Colors.green[700] : Colors.orange[700])),
    ]),
  );

  Widget _docCard({required String type, required IconData icon,
    required String title, required String subtitle,
    required Color color, String? note}) {
    final state = _state[type];
    final isLoading = state == true;
    final isDone    = state is String && !state.startsWith('err:');
    final isError   = state is String && state.startsWith('err:');
    final errMsg    = isError ? (state as String).substring(4) : '';
    final path      = isDone ? state as String : '';

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children:[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color:color.withOpacity(0.1),
                  borderRadius:BorderRadius.circular(10)),
              child: Icon(icon, color:color, size:26),
            ),
            const SizedBox(width:12),
            Expanded(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(title, style:TextStyle(fontWeight:FontWeight.bold,fontSize:15,color:color)),
              Text(subtitle, style:TextStyle(fontSize:11,color:Colors.grey[600])),
            ])),
          ]),

          if (note != null) ...[
            const SizedBox(height:8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color:Colors.orange[50],
                  borderRadius:BorderRadius.circular(6),
                  border:Border.all(color:Colors.orange.shade200)),
              child: Text(note, style:TextStyle(fontSize:12,color:Colors.orange[800])),
            ),
          ],
          const SizedBox(height:12),

          if (!isDone)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : () => _generate(type),
                icon: isLoading
                    ? const SizedBox(width:18,height:18,
                        child:CircularProgressIndicator(color:Colors.white,strokeWidth:2))
                    : const Icon(Icons.download, color:Colors.white),
                label: Text(isLoading ? 'جارٍ التوليد...' : 'توليد وتحميل',
                    style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                    backgroundColor:color, padding:const EdgeInsets.symmetric(vertical:12)),
              ),
            ),

          if (isError) ...[
            Container(padding:const EdgeInsets.all(10),
              decoration:BoxDecoration(color:Colors.red[50],borderRadius:BorderRadius.circular(8),
                  border:Border.all(color:Colors.red.shade200)),
              child:Text(errMsg,style:TextStyle(color:Colors.red[700],fontSize:12))),
            const SizedBox(height:8),
            SizedBox(width:double.infinity,
              child:OutlinedButton(onPressed:()=>_generate(type),
                  child:const Text('إعادة المحاولة'))),
          ],

          if (isDone) ...[
            Container(padding:const EdgeInsets.all(10),
              decoration:BoxDecoration(color:Colors.green[50],borderRadius:BorderRadius.circular(8),
                  border:Border.all(color:Colors.green.shade300)),
              child:Row(children:[
                const Icon(Icons.check_circle,color:Colors.green,size:20),
                const SizedBox(width:8),
                Expanded(child:Text(path.split('/').last,
                    style:const TextStyle(fontSize:12,color:Colors.grey))),
              ])),
            const SizedBox(height:8),
            Row(children:[
              Expanded(child:ElevatedButton.icon(
                onPressed:()=>OpenFilex.open(path),
                icon:const Icon(Icons.open_in_new,color:Colors.white,size:16),
                label:const Text('فتح',style:TextStyle(color:Colors.white)),
                style:ElevatedButton.styleFrom(backgroundColor:color),
              )),
              const SizedBox(width:8),
              Expanded(child:OutlinedButton.icon(
                onPressed:()=>Share.shareXFiles([XFile(path)],
                    subject:'$title - ${widget.project.reference}'),
                icon:Icon(Icons.share,color:color,size:16),
                label:Text('مشاركة',style:TextStyle(color:color)),
                style:OutlinedButton.styleFrom(side:BorderSide(color:color)),
              )),
              const SizedBox(width:8),
              OutlinedButton(
                onPressed:()=>setState(()=>_state[type]=null),
                style:OutlinedButton.styleFrom(padding:EdgeInsets.zero,minimumSize:const Size(40,36)),
                child:const Icon(Icons.refresh,size:18)),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {int lines=1}) =>
      TextFormField(controller:c, maxLines:lines,
        decoration:InputDecoration(labelText:label,filled:true,fillColor:Colors.grey[100],
          border:OutlineInputBorder(borderRadius:BorderRadius.circular(8)),
          contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:10)));

  Widget _chk(String label, bool val, Function(bool?) onChange) => Expanded(
    child:CheckboxListTile(title:Text(label,style:const TextStyle(fontSize:11)),
      value:val, onChanged:onChange, contentPadding:EdgeInsets.zero, dense:true));
}
