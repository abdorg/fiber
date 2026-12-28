import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:http/http.dart' as http;
import 'project.dart';
import '../services/api_service.dart';

class ProjectsProvider extends ChangeNotifier {
  List<Project> _projects = [];
  final _uuid = const Uuid();

  bool isInitialized = false;
  bool isLoading = false;
  bool isSyncing = false;
  bool isOnline = false;
  String? lastError;

  List<Project> get projects => _projects;
  List<Project> get sortedProjects {
    final s = List<Project>.from(_projects);
    s.sort((a, b) =>
        (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
    return s;
  }

  ProjectsProvider() {
    _init();
  }

  Future<void> _init() async {
    await ApiService.loadConfig();
    isInitialized = true;
    notifyListeners();
    if (ApiService.isLoggedIn) {
      final ok = await _fetchFromServer();
      if (!ok) {
        await _loadLocalCache();
      }
    }
  }

  Future<void> onLoggedIn() async {
    _projects = [];
    notifyListeners();
    final ok = await _fetchFromServer();
    if (!ok) {
      await _loadLocalCache();
    }
  }

  Future<void> logoutUser() async {
    await ApiService.logout();
    _projects = [];
    isOnline = false;
    lastError = null;
    notifyListeners();
  }

  // ══════════════════════════════════════
  // جلب كل المشاريع من السيرفر
  // ══════════════════════════════════════
  Future<bool> _fetchFromServer() async {
    if (!ApiService.isConfigured || !ApiService.isLoggedIn) return false;
    try {
      isLoading = true;
      notifyListeners();

      final res = await http
          .get(
            Uri.parse('${ApiService.serverUrl}/projects.php'),
            headers: ApiService.authHeaders(jsonContent: false),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['success'] == true) {
          final List data = decoded['data'] ?? [];
          _projects = data
              .map((j) => _fromServerJson(Map<String, dynamic>.from(j)))
              .toList();
          isOnline = true;
          lastError = null;
          await _saveLocalCache();
          isLoading = false;
          notifyListeners();
          return true;
        }
      } else if (res.statusCode == 401) {
        await logoutUser();
        isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      lastError = e.toString();
    }
    isLoading = false;
    isOnline = false;
    notifyListeners();
    return false;
  }

  // ══════════════════════════════════════
  // جلب تفاصيل مشروع واحد من السيرفر
  // ══════════════════════════════════════
  Future<void> fetchProjectById(String id) async {
    if (!ApiService.isConfigured || !ApiService.isLoggedIn || id.isEmpty) return;
    try {
      final res = await http
          .get(
            Uri.parse('${ApiService.serverUrl}/projects.php?id=$id'),
            headers: ApiService.authHeaders(jsonContent: false),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map &&
            decoded['success'] == true &&
            decoded['data'] != null) {
          final updated =
              _fromServerJson(Map<String, dynamic>.from(decoded['data']));
          final idx = _projects.indexWhere((p) => p.id == id);
          if (idx != -1) {
            for (final oldPh in _projects[idx].photos) {
              if (oldPh.imagePath != null && oldPh.imagePath!.isNotEmpty) {
                final matchIdx =
                    updated.photos.indexWhere((np) => np.label == oldPh.label);
                if (matchIdx != -1 &&
                    (updated.photos[matchIdx].imagePath == null ||
                        updated.photos[matchIdx].imagePath!.isEmpty)) {
                  updated.photos[matchIdx].imagePath = oldPh.imagePath;
                }
              }
            }
            _projects[idx] = updated;
          } else {
            _projects.add(updated);
          }
          isOnline = true;
          lastError = null;
          await _saveLocalCache();
          notifyListeners();
        }
      }
    } catch (e) {
      lastError = e.toString();
    }
  }

  String get _cacheKey =>
      'projects_cache_${ApiService.username.isNotEmpty ? ApiService.username : "default"}';

  Future<void> _loadLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_cacheKey);
    if (data != null) {
      try {
        final List decoded = jsonDecode(data);
        _projects = decoded
            .map((e) => Project.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        _projects = [];
      }
    } else {
      _projects = [];
    }
    isLoading = false;
    notifyListeners();
  }

  Future<void> _saveLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(_projects.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> refresh() async {
    final ok = await _fetchFromServer();
    if (!ok) await _loadLocalCache();
  }

  Future<bool> addProject(Project project) async {
    project.id = _uuid.v4();
    project.createdAt = DateTime.now();
    if (project.technicien.isEmpty) {
      project.technicien = ApiService.technicien;
    }
    project.synced = false;

    _projects.add(project);
    await _saveLocalCache();
    notifyListeners();

    final ok = await _syncOne(project);
    if (ok) {
      project.synced = true;
      await _saveLocalCache();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> updateProject(Project project) async {
    project.synced = false;
    if (project.technicien.isEmpty) {
      project.technicien = ApiService.technicien;
    }
    final i = _projects.indexWhere((p) => p.id == project.id);
    if (i != -1) {
      _projects[i] = project;
    } else {
      _projects.add(project);
    }
    await _saveLocalCache();
    notifyListeners();

    final ok = await _syncOne(project);
    if (ok) {
      project.synced = true;
      await _saveLocalCache();
      notifyListeners();
    }
    return ok;
  }

  Future<void> deleteProject(String id) async {
    _projects.removeWhere((p) => p.id == id);
    await _saveLocalCache();
    notifyListeners();

    if (ApiService.isConfigured) {
      try {
        await http
            .delete(
              Uri.parse('${ApiService.serverUrl}/projects.php?id=$id'),
              headers: ApiService.authHeaders(jsonContent: false),
            )
            .timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
  }

  Future<void> saveLocalOnly(Project project) async {
    final i = _projects.indexWhere((p) => p.id == project.id);
    if (i != -1) {
      _projects[i] = project;
    } else {
      _projects.add(project);
    }
    await _saveLocalCache();
    notifyListeners();
  }

  Future<bool> _syncOne(Project project) async {
    if (!ApiService.isConfigured) return false;
    try {
      final body = project.toJson();
      body['technicien'] = project.technicien.isNotEmpty
          ? project.technicien
          : ApiService.technicien;
      final res = await http
          .post(
            Uri.parse('${ApiService.serverUrl}/projects.php'),
            headers: ApiService.authHeaders(jsonContent: true),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200 && res.statusCode != 201) return false;
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded.containsKey('success')) {
          return decoded['success'] == true;
        }
      } catch (_) {}
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<int> syncAllPending() async {
    isSyncing = true;
    notifyListeners();
    int count = 0;
    for (final p in _projects.where((p) => !p.synced)) {
      final ok = await _syncOne(p);
      if (ok) {
        p.synced = true;
        count++;
      }
    }
    await _saveLocalCache();
    isSyncing = false;
    notifyListeners();
    return count;
  }

  Project _fromServerJson(Map<String, dynamic> j) {
    return Project(
      id: (j['id'] ?? '').toString(),
      clientName: (j['client_name'] ?? '').toString(),
      city: (j['city'] ?? '').toString(),
      reference: (j['reference'] ?? '').toString(),
      status: ProjectStatusExtension.fromString((j['status'] ?? '').toString()),
      etatProvision: (j['etat_provision'] ?? '').toString(),
      adresseInstallation: (j['adresse_installation'] ?? '').toString(),
      zone: (j['zone'] ?? '').toString(),
      contactClient: (j['contact_client'] ?? '').toString(),
      nCommande: (j['n_commande'] ?? '').toString(),
      nd: (j['nd'] ?? '').toString(),
      zoneNap: (j['zone_nap'] ?? '').toString(),
      nSplitter: (j['n_splitter'] ?? '').toString(),
      numeroSlimbox: (j['numero_slimbox'] ?? '').toString(),
      position: (j['position'] ?? '').toString(),
      speedUpload: (j['speed_upload'] ?? '').toString(),
      speedDownload: (j['speed_download'] ?? '').toString(),
      mac: (j['mac'] ?? '').toString(),
      idEquipement: (j['id_equipement'] ?? '').toString(),
      sn: (j['sn'] ?? '').toString(),
      commentaire: j['commentaire'] ?? '',
      offre: j['offre'] ?? '',
      typeProjet: j['type_projet'] ?? j['typeProjet'] ?? '',
      dateIntervention: j['date_intervention'] ?? j['dateIntervention'] ?? '',
      heureIntervention: j['heure_intervention'] ?? j['heureIntervention'] ?? '',
      qualiteService: j['qualite_service'] != null
          ? int.tryParse(j['qualite_service'].toString())
          : null,
      ponctualite: j['ponctualite'] ?? 'OUI',
      signatureBase64: j['signature_base64'],
      technicien: j['technicien'] ?? '',
      synced: true,
      createdAt: j['created_at'] != null
          ? DateTime.tryParse(j['created_at'].toString())
          : null,
    );
  }
}
