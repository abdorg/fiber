import 'package:share_plus/share_plus.dart';
import '../models/project.dart';

class ShareService {
  static String generateText(Project p) {
    return '''State: ${p.status.label}
Date d'installation: ${[p.dateIntervention, p.heureIntervention].where((s) => s.trim().isNotEmpty).join(' • ').isEmpty ? DateTime.now().toIso8601String() : [p.dateIntervention, p.heureIntervention].where((s) => s.trim().isNotEmpty).join(' • ')}
Etat de provision: ${p.etatProvision.isEmpty ? '-1' : p.etatProvision}
${p.reference}
${p.clientName}
Commande : ${p.nCommande}
ND : ${p.nd}
SN : ${p.sn}
NAP : ${p.zoneNap}
Offre : ${p.offre}
N° Splitter : ${p.nSplitter}
Position de brin : ${p.position}
Plaque : ${p.zone} (${p.zoneNap})''';
  }

  static Future<void> share(Project project) async {
    final text = generateText(project);
    await Share.share(text, subject: '${project.reference} - ${project.clientName}');
  }
}
