import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/project.dart';
import '../services/api_service.dart';

class GenerateFicheScreen extends StatefulWidget {
  final Project project;
  const GenerateFicheScreen({super.key, required this.project});

  @override
  State<GenerateFicheScreen> createState() => _GenerateFicheScreenState();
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

class _GenerateFicheScreenState extends State<GenerateFicheScreen> {
  bool _loading = false;
  String? _error;
  String? _savedPath;

  final _heureDebutCtrl = TextEditingController(text: '08 H 00');
  final _heureFinCtrl   = TextEditingController(text: '09 H 00');
  final _typeModemCtrl  = TextEditingController(text: 'FIBER HOME');
  final _rapportCtrl    = TextEditingController(
      text: 'Racc D3 : OK Test des services : OK');
  bool _internetOK = true;
  bool _voipOK     = true;
  bool _wifiOK     = true;

  @override
  void dispose() {
    _heureDebutCtrl.dispose();
    _heureFinCtrl.dispose();
    _typeModemCtrl.dispose();
    _rapportCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    setState(() { _loading = true; _error = null; _savedPath = null; });
    try {
      final bytes = await _buildPdf();
      final dir = Platform.isAndroid
          ? Directory('/storage/emulated/0/Download')
          : await getApplicationDocumentsDirectory();
      if (!await dir.exists()) await dir.create(recursive: true);
      final ref = widget.project.reference.replaceAll('Ref-', '');
      final file = File('${dir.path}/Fiche-$ref.pdf');
      await file.writeAsBytes(bytes);
      setState(() => _savedPath = file.path);
    } catch (e) {
      setState(() => _error = 'خطأ: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<Uint8List> _buildPdf() async {
    final p   = widget.project;
    final pdf = pw.Document();
    final date = _resolveInterventionDate(p);
    final time = _resolveInterventionTime(p);
    final ref  = p.reference.replaceAll('Ref-', '');
    final tech = p.technicien.isNotEmpty ? p.technicien : ApiService.technicien;

    // ألوان
    const blue  = PdfColor.fromInt(0xFF1565C0);
    const grey  = PdfColor.fromInt(0xFFD9D9D9);
    const black = PdfColors.black;
    const white = PdfColors.white;

    // دالة خلية مساعدة
    pw.Widget hCell(String t, {bool bold=false, int flex=1, PdfColor bg=grey,
        pw.Alignment align=pw.Alignment.centerLeft}) =>
      pw.Expanded(
        flex: flex,
        child: pw.Container(
          color: bg,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: pw.Text(t,
            textAlign: align == pw.Alignment.center
                ? pw.TextAlign.center : pw.TextAlign.left,
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            )),
        ),
      );

    pw.Widget vCell(String t, {bool bold=false, int flex=1,
        PdfColor bg=white, bool center=false}) =>
      pw.Expanded(
        flex: flex,
        child: pw.Container(
          color: bg,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: pw.Text(t,
            textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            )),
        ),
      );

    pw.Widget row(List<pw.Widget> cells, {double h=16}) =>
      pw.Container(
        height: h,
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.3)),
        child: pw.Row(children: cells),
      );

    pw.Widget divider(List<pw.Widget> cells) =>
      pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.3),
          color: grey,
        ),
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Row(children: cells),
      );

    final okStr  = (bool v) => v ? '☑ OK  ☐ NOK' : '☐ OK  ☑ NOK';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(14),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // ═══ ROW 1: Header ═══
            pw.Container(
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
              child: pw.Row(children: [
                pw.Expanded(flex:3, child: pw.Container(
                  color: grey,
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text('MAROC TELECOM',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                )),
                pw.Expanded(flex:7, child: pw.Container(
                  color: white,
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text('$ref   FICHE D\'INTERVENTION',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                )),
                pw.Expanded(flex:4, child: pw.Container(
                  color: white,
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text('Opérations Techniques DSL',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                )),
              ]),
            ),

            // ═══ ROW 2: Numéro + Technicien ═══
            row([
              vCell('', flex:3),
              vCell('Numéro Intervention : $ref', bold:true, flex:5),
              vCell('Technicien : $tech', bold:true, flex:6),
            ]),

            // ═══ ROW 3: Date / Heure ═══
            row([
              vCell("Date d'intervention :", flex:3),
              vCell(date, bold:true, flex:3),
              vCell('Heure début :', flex:2),
              vCell(_heureDebutCtrl.text, bold:true, flex:2),
              vCell('Heure fin :', flex:2),
              vCell(_heureFinCtrl.text, bold:true, flex:2),
            ]),

            // ═══ Section: Informations ═══
            pw.SizedBox(height: 2),
            pw.Container(
              color: grey,
              child: pw.Row(children: [
                pw.Expanded(flex:8, child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
                  child: pw.Text("Informations Contact/lieu d'intervention",
                    style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold,
                        decoration:pw.TextDecoration.underline)),
                )),
                pw.Expanded(flex:3, child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
                  child: pw.Text('Services',
                    style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold,
                        decoration:pw.TextDecoration.underline)),
                )),
                pw.Expanded(flex:3, child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
                  child: pw.Text('Nature Intervention',
                    style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold,
                        decoration:pw.TextDecoration.underline)),
                )),
              ]),
            ),

            row([
              vCell('', flex:2),
              vCell('Titulaire de la ligne', flex:3),
              vCell('Contact sur site', flex:3),
              vCell(p.offre.isEmpty ? 'Offre Internet FTTH B2C' : p.offre, flex:3),
              vCell('☑ Installation  ☐ Incident', flex:3),
            ]),
            row([
              vCell('Nom Prénom', flex:2),
              vCell(p.clientName, bold:true, flex:3),
              vCell(p.clientName, bold:true, flex:3),
              vCell('', flex:6),
            ]),
            row([
              vCell('Tél :', flex:2),
              vCell(p.contactClient, bold:true, flex:3),
              vCell(p.contactClient, bold:true, flex:3),
              vCell('', flex:6),
            ]),
            row([
              vCell('Adresse :', flex:2),
              vCell(p.adresseInstallation, bold:true, flex:7),
              vCell('', flex:5),
            ]),

            // ═══ Données Matériels ═══
            pw.SizedBox(height: 2),
            pw.Container(
              color: grey,
              padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
              child: pw.Text('Données Matériels installés',
                style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold)),
            ),
            row([
              vCell('Matériels installés', bold:true, flex:7,
                  bg:const PdfColor.fromInt(0xFFEEEEEE)),
              vCell('Matériels retournés', bold:true, flex:7,
                  bg:const PdfColor.fromInt(0xFFEEEEEE)),
            ]),
            row([
              vCell('Type Modem : ${_typeModemCtrl.text}', bold:true, flex:7),
              vCell('Type Modem :', flex:7),
            ]),
            row([
              vCell('Adresse MAC : ${p.mac}', flex:7),
              vCell('Adresse MAC :', flex:7),
            ]),
            row([
              vCell('SN : ${p.sn}', bold:true, flex:7),
              vCell('SN :', flex:7),
            ]),

            // ═══ Rapport ═══
            pw.SizedBox(height: 2),
            pw.Container(
              color: grey,
              padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
              child: pw.Text("Rapport d'intervention",
                style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold)),
            ),
            pw.Container(
              color: grey,
              padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:2),
              child: pw.Text('Résultats Test des Services',
                style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold)),
            ),
            row([
              vCell('Internet : ${okStr(_internetOK)}', bold:true, flex:5),
              vCell('VoIP : ${okStr(_voipOK)}', bold:true, flex:5),
              vCell('Wifi : ${okStr(_wifiOK)}', bold:true, flex:4),
            ], h:14),
            row([
              vCell(
                'Rapport Technique :\n${_rapportCtrl.text}'
                '\nDébit : ${p.speedUpload} Mb/s // ${p.speedDownload} Mb/s'
                '\n\nRemarques Client :',
                flex:14),
            ], h:50),
            row([
              vCell('Satisfaction Client : ☐ Très Satisfait  ☐ Satisfait  ☐ Peu Satisfait  ☐ Pas Satisfait', flex:14),
            ]),

            // ═══ Signatures ═══
            pw.SizedBox(height: 2),
            pw.Expanded(
              child: pw.Container(
                decoration: pw.BoxDecoration(border: pw.Border.all(width:0.3)),
                child: pw.Row(children: [
                  pw.Expanded(child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Text('Signature Client :\n\n\nNom & prénom :\n\nDate :',
                      style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold)),
                  )),
                  pw.Container(width:0.3, color:black),
                  pw.Expanded(child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Text('Signature Technicien :',
                      style: pw.TextStyle(fontSize:7, fontWeight:pw.FontWeight.bold)),
                  )),
                ]),
              ),
            ),

            // ═══ Footer ═══
            pw.SizedBox(height: 2),
            pw.Container(
              decoration: pw.BoxDecoration(border: pw.Border.all(width:0.3)),
              padding: const pw.EdgeInsets.symmetric(horizontal:4,vertical:3),
              child: pw.Text(
                "notre équipe technique reste à votre entière disposition"
                " pour toute demande d'assistance ou information complémentaire au : 05 29 000 220",
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize:6.5),
              ),
            ),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return Scaffold(
      appBar: AppBar(title: const Text("Fiche d'Intervention")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card('📋 معلومات المشروع', [
            _row('العميل', p.clientName),
            _row('المرجع', p.reference),
            _row('الهاتف', p.contactClient),
            _row('العنوان', p.adresseInstallation),
            _row('Offre', p.offre),
            _row('MAC', p.mac),
            _row('SN', p.sn),
            _row('Speed Up', p.speedUpload),
            _row('Speed Down', p.speedDownload),
            _row('Technicien', p.technicien.isNotEmpty ? p.technicien : ApiService.technicien),
          ]),
          const SizedBox(height: 14),

          _card('⏰ تفاصيل التدخل', [
            Row(children: [
              Expanded(child: _field(_heureDebutCtrl, 'Heure début')),
              const SizedBox(width: 10),
              Expanded(child: _field(_heureFinCtrl, 'Heure fin')),
            ]),
            const SizedBox(height: 10),
            _field(_typeModemCtrl, 'Type Modem'),
            const SizedBox(height: 10),
            _field(_rapportCtrl, 'Rapport Technique', maxLines: 2),
            const SizedBox(height: 10),
            const Text('Résultats Test Services:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            Row(children: [
              _check('Internet', _internetOK, (v) => setState(() => _internetOK = v!)),
              _check('VoIP', _voipOK, (v) => setState(() => _voipOK = v!)),
              _check('Wifi', _wifiOK, (v) => setState(() => _wifiOK = v!)),
            ]),
          ]),
          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: _loading ? null : _generate,
            icon: _loading
                ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf, color: Colors.white),
            label: Text(
              _loading ? 'جارٍ التوليد...' : "توليد Fiche d'Intervention (PDF)",
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              minimumSize: const Size(double.infinity, 54),
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50], borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(_error!, style: TextStyle(color: Colors.red[700])),
            ),
          ],

          if (_savedPath != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green[50], borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: Column(children: [
                const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 44),
                const SizedBox(height: 8),
                const Text('✅ تم توليد الفيش بنجاح!',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2E7D32), fontSize: 15)),
                const SizedBox(height: 4),
                Text(_savedPath!,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                    textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => OpenFilex.open(_savedPath!),
                      icon: const Icon(Icons.open_in_new, color: Colors.white),
                      label: const Text('فتح', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => Share.shareXFiles([XFile(_savedPath!)],
                          subject: 'Fiche ${widget.project.reference}'),
                      icon: const Icon(Icons.share, color: Colors.white),
                      label: const Text('مشاركة', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1565C0)),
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

  Widget _card(String title, List<Widget> children) => Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1565C0))),
        const Divider(),
        ...children,
      ]),
    ),
  );

  Widget _row(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        SizedBox(width: 100, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
      ]),
    );
  }

  Widget _field(TextEditingController ctrl, String label, {int maxLines = 1}) =>
      TextFormField(
        controller: ctrl,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          filled: true, fillColor: Colors.grey[100],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      );

  Widget _check(String label, bool value, Function(bool?) onChange) => Expanded(
    child: CheckboxListTile(
      title: Text(label, style: const TextStyle(fontSize: 12)),
      value: value, onChanged: onChange,
      contentPadding: EdgeInsets.zero, dense: true,
    ),
  );
}
