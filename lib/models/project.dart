enum ProjectStatus {
  enAttente,
  finInstallation,
  injoignable,
  blocageInstallation,
  besoinNapFat,
  enCours,
  planifier,
}

extension ProjectStatusExtension on ProjectStatus {
  String get label {
    switch (this) {
      case ProjectStatus.enAttente:        return 'En attente';
      case ProjectStatus.finInstallation:  return "Fin d'instalation";
      case ProjectStatus.injoignable:      return 'Injoignable';
      case ProjectStatus.blocageInstallation: return "Blocage d'installation";
      case ProjectStatus.besoinNapFat:     return 'Besoin de NAP/FAT';
      case ProjectStatus.enCours:          return 'En cours';
      case ProjectStatus.planifier:        return 'Planifier';
    }
  }

  static ProjectStatus fromString(String s) {
    final normalized = s.trim();
    final lower = normalized.toLowerCase();
    if (lower.contains('planif')) return ProjectStatus.planifier;
    switch (normalized) {
      case "Fin d'instalation":          return ProjectStatus.finInstallation;
      case 'Injoignable':                return ProjectStatus.injoignable;
      case "Blocage d'installation":     return ProjectStatus.blocageInstallation;
      case 'Besoin de NAP/FAT':          return ProjectStatus.besoinNapFat;
      case 'En cours':                   return ProjectStatus.enCours;
      case 'Planifier':                  return ProjectStatus.planifier;
      default:                           return ProjectStatus.enAttente;
    }
  }
}

class PhotoItem {
  final String label;
  String? imagePath;
  PhotoItem({required this.label, this.imagePath});

  Map<String, dynamic> toJson() => {'label': label, 'imagePath': imagePath};
  factory PhotoItem.fromJson(Map<String, dynamic> j) =>
      PhotoItem(label: j['label'], imagePath: j['imagePath']);
}

class Project {
  String id;
  String clientName;
  String city;
  String reference;
  ProjectStatus status;
  String? rendezVous;
  String etatProvision;
  String adresseInstallation;
  String zone;
  String contactClient;
  String nCommande;
  String nd;
  String zoneNap;
  String nSplitter;
  String numeroSlimbox;
  String position;
  String speedUpload;
  String speedDownload;
  String mac;
  String idEquipement;
  String sn;
  String commentaire;
  String offre;
  String typeProjet;
  String dateIntervention;
  String heureIntervention;
  int? qualiteService;
  String ponctualite;
  String? signatureBase64;
  String technicien;
  List<PhotoItem> photos;
  DateTime? createdAt;
  bool synced;

  Project({
    required this.id,
    required this.clientName,
    required this.city,
    required this.reference,
    this.status = ProjectStatus.enAttente,
    this.rendezVous,
    this.etatProvision = '',
    this.adresseInstallation = '',
    this.zone = '',
    this.contactClient = '',
    this.nCommande = '',
    this.nd = '',
    this.zoneNap = '',
    this.nSplitter = '',
    this.numeroSlimbox = '',
    this.position = '',
    this.speedUpload = '',
    this.speedDownload = '',
    this.mac = '',
    this.idEquipement = '',
    this.sn = 'Maroc Telecom',
    this.commentaire = '',
    this.offre = '',
    this.typeProjet = '',
    this.dateIntervention = '',
    this.heureIntervention = '',
    this.qualiteService,
    this.ponctualite = 'OUI',
    this.signatureBase64,
    this.technicien = '',
    List<PhotoItem>? photos,
    this.createdAt,
    this.synced = false,
  }) : photos = photos ?? [
    PhotoItem(label: 'Passage Câble 1'),
    PhotoItem(label: 'Passage Câble 2'),
    PhotoItem(label: 'Prise (Avant)'),
    PhotoItem(label: 'Prise (Après)'),
    PhotoItem(label: 'Test du Signal Via Power Metre'),
    PhotoItem(label: 'Routeur Allumé'),
    PhotoItem(label: 'Fiche Intervent.'),
    PhotoItem(label: 'PV de réception'),
    PhotoItem(label: 'Dos du Routeur & CIN'),
    PhotoItem(label: 'SN du Routeur Via Le WOT du Client'),
    PhotoItem(label: 'Test du signal via interface (Avant Provision)'),
    PhotoItem(label: 'Test du signal via interface (Après Provision)'),
    PhotoItem(label: 'NAP/FAT/BB Ouvert'),
    PhotoItem(label: 'NAP/FAT/BB Fermé'),
    PhotoItem(label: 'SLIM BOX Ouvert'),
    PhotoItem(label: 'SLIM BOX Fermé'),
    PhotoItem(label: 'Cassette Recto'),
    PhotoItem(label: 'Cassette Verso'),
    PhotoItem(label: 'Speed Test'),
  ];

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientName': clientName,
    'city': city,
    'reference': reference,
    'status': status.label,
    'rendezVous': rendezVous,
    'etatProvision': etatProvision,
    'adresseInstallation': adresseInstallation,
    'zone': zone,
    'contactClient': contactClient,
    'nCommande': nCommande,
    'nd': nd,
    'zoneNap': zoneNap,
    'nSplitter': nSplitter,
    'numeroSlimbox': numeroSlimbox,
    'position': position,
    'speedUpload': speedUpload,
    'speedDownload': speedDownload,
    'mac': mac,
    'idEquipement': idEquipement,
    'sn': sn,
    'commentaire': commentaire,
    'offre': offre,
    'typeProjet': typeProjet,
    'dateIntervention': dateIntervention,
    'heureIntervention': heureIntervention,
    'qualiteService': qualiteService,
    'ponctualite': ponctualite,
    'signatureBase64': signatureBase64,
    'technicien': technicien,
    'photos': photos.map((p) => p.toJson()).toList(),
    'createdAt': createdAt?.toIso8601String(),
    'synced': synced,
  };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
    id: (j['id'] ?? '').toString(),
    clientName: (j['clientName'] ?? '').toString(),
    city: (j['city'] ?? '').toString(),
    reference: (j['reference'] ?? '').toString(),
    status: ProjectStatusExtension.fromString((j['status'] ?? '').toString()),
    rendezVous: j['rendezVous']?.toString(),
    etatProvision: (j['etatProvision'] ?? '').toString(),
    adresseInstallation: (j['adresseInstallation'] ?? '').toString(),
    zone: (j['zone'] ?? '').toString(),
    contactClient: (j['contactClient'] ?? '').toString(),
    nCommande: (j['nCommande'] ?? '').toString(),
    nd: (j['nd'] ?? '').toString(),
    zoneNap: (j['zoneNap'] ?? '').toString(),
    nSplitter: (j['nSplitter'] ?? '').toString(),
    numeroSlimbox: (j['numeroSlimbox'] ?? '').toString(),
    position: (j['position'] ?? '').toString(),
    speedUpload: (j['speedUpload'] ?? '').toString(),
    speedDownload: (j['speedDownload'] ?? '').toString(),
    mac: (j['mac'] ?? '').toString(),
    idEquipement: (j['idEquipement'] ?? '').toString(),
    sn: (j['sn'] ?? '').toString(),
    commentaire: (j['commentaire'] ?? '').toString(),
    offre: (j['offre'] ?? '').toString(),
    typeProjet: (j['typeProjet'] ?? j['type_projet'] ?? '').toString(),
    dateIntervention: (j['dateIntervention'] ?? j['date_intervention'] ?? '').toString(),
    heureIntervention: (j['heureIntervention'] ?? j['heure_intervention'] ?? '').toString(),
    qualiteService: j['qualiteService'] != null
        ? int.tryParse(j['qualiteService'].toString())
        : null,
    ponctualite: (j['ponctualite'] ?? 'OUI').toString(),
    signatureBase64: j['signatureBase64']?.toString(),
    technicien: (j['technicien'] ?? '').toString(),
    photos: (j['photos'] as List?)
            ?.whereType<Map>()
            .map((p) => PhotoItem.fromJson(Map<String, dynamic>.from(p)))
            .toList(),
    createdAt: j['createdAt'] != null
        ? DateTime.tryParse(j['createdAt'].toString())
        : null,
    synced: j['synced'] == true,
  );
}
