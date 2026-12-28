import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../models/projects_provider.dart';
import '../services/api_service.dart';

class PhotosRaccordementScreen extends StatefulWidget {
  final String projectId;
  const PhotosRaccordementScreen({super.key, required this.projectId});

  @override
  State<PhotosRaccordementScreen> createState() =>
      _PhotosRaccordementScreenState();
}

class _PhotosRaccordementScreenState
    extends State<PhotosRaccordementScreen> {
  // تتبع حالة رفع كل صورة
  final Map<String, bool> _uploading = {};
  bool _savingAll = false;
  bool _downloading = false;

  Project? _findProject(ProjectsProvider provider) {
    final idx = provider.projects.indexWhere((p) => p.id == widget.projectId);
    return idx == -1 ? null : provider.projects[idx];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<ProjectsProvider>();
      final project = _findProject(provider);
      if (project != null) {
        _downloadPhotosFromServer(project, provider);
      }
    });
  }

  Future<void> _downloadPhotosFromServer(
      Project project, ProjectsProvider prov) async {
    if (!ApiService.isConfigured || _downloading) return;
    if (mounted) setState(() => _downloading = true);

    try {
      final res = await http
          .get(
        Uri.parse('${ApiService.serverUrl}/get_photos.php?id=${project.id}'),
        headers: ApiService.authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 25));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded['success'] == true && decoded['data'] is List) {
          final List serverPhotos = decoded['data'];
          bool changed = false;

          final baseDir = await getApplicationDocumentsDirectory();
          final dir = Directory('${baseDir.path}/fiber_photos/${project.id}');
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }

          for (final sp in serverPhotos) {
            final label = sp['label']?.toString();
            final b64Full = sp['image_base64']?.toString();
            if (label == null || b64Full == null || b64Full.isEmpty) continue;

            final idx = project.photos.indexWhere((p) => p.label == label);
            if (idx == -1) continue;

            final existingPath = project.photos[idx].imagePath;
            if (existingPath != null && await File(existingPath).exists()) {
              continue;
            }

            final cleanB64 =
            b64Full.contains(',') ? b64Full.split(',').last : b64Full;
            final bytes = base64Decode(cleanB64);
            final safeName =
            label.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
            final file = File('${dir.path}/$safeName.jpg');
            await file.writeAsBytes(bytes);

            project.photos[idx].imagePath = file.path;
            changed = true;
          }

          if (changed) {
            await prov.saveLocalOnly(project);
            if (mounted) setState(() {});
          }
        }
      }
    } catch (_) {
      // تجاهل أخطاء الشبكة عند التنزيل التلقائي والإبقاء على المحلي
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectsProvider>();
    final project = _findProject(provider);
    if (project == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PhotosRaccordement')),
        body: const Center(child: Text('Projet introuvable')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('PhotosRaccordement'),
        actions: [
          if (_downloading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.cloud_download),
              tooltip: 'Télécharger les photos',
              onPressed: () => _downloadPhotosFromServer(project, provider),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${project.photos.where((p) => p.imagePath != null).length}/${project.photos.length}',
                style:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: project.photos.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (ctx, i) {
          final photo = project.photos[i];
          final isUploading = _uploading[photo.label] == true;
          return _PhotoRow(
            photo: photo,
            isUploading: isUploading,
            onCamera: () =>
                _pick(context, project, i, ImageSource.camera, provider),
            onGallery: () =>
                _pick(context, project, i, ImageSource.gallery, provider),
            onView: photo.imagePath != null
                ? () => _view(context, photo.imagePath!)
                : null,
            onDelete: photo.imagePath != null
                ? () => _delete(context, project, i, provider)
                : null,
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _savingAll
                  ? null
                  : () => _saveAllPhotos(context, project, provider),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6A1B9A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _savingAll
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
                  : const Icon(Icons.save),
              label: Text(
                _savingAll
                    ? 'Enregistrement des photos...'
                    : 'Enregistrer et envoyer les photos',
                style:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _uploadSinglePhoto(
      String projectId, String label, String path) async {
    if (!ApiService.isConfigured) return false;
    final file = File(path);
    if (!await file.exists()) return false;

    final bytes = await file.readAsBytes();
    final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    final res = await http
        .post(
      Uri.parse('${ApiService.serverUrl}/upload_photo.php'),
      headers: ApiService.authHeaders(jsonContent: true),
      body: jsonEncode({
        'projectId': projectId,
        'label': label,
        'image': b64,
      }),
    )
        .timeout(const Duration(seconds: 60));

    if (res.statusCode != 200 && res.statusCode != 201) return false;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded.containsKey('success')) {
        return decoded['success'] == true;
      }
    } catch (_) {}
    return true;
  }

  Future<void> _saveAllPhotos(
      BuildContext ctx, Project project, ProjectsProvider prov) async {
    setState(() => _savingAll = true);

    await prov.saveLocalOnly(project);

    int uploaded = 0;
    int failed = 0;

    if (ApiService.isConfigured) {
      for (final photo in project.photos) {
        if (photo.imagePath != null && photo.imagePath!.isNotEmpty) {
          if (mounted) setState(() => _uploading[photo.label] = true);
          try {
            final ok = await _uploadSinglePhoto(
                project.id, photo.label, photo.imagePath!);
            if (ok) {
              uploaded++;
            } else {
              failed++;
            }
          } catch (_) {
            failed++;
          } finally {
            if (mounted) {
              setState(() => _uploading[photo.label] = false);
            }
          }
        }
      }
    }

    if (!mounted) return;
    setState(() => _savingAll = false);

    final msg = !ApiService.isConfigured
        ? '✅ Photos sauvegardées localement'
        : failed == 0
        ? '✅ $uploaded photo(s) enregistrée(s) sur le serveur'
        : '⚠️ $uploaded envoyée(s), $failed échouée(s) (sauvegardées localement)';

    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: failed == 0 ? const Color(0xFF2E7D32) : Colors.orange,
    ));
  }

  Future<void> _pick(BuildContext ctx, Project project, int idx,
      ImageSource src, ProjectsProvider prov) async {
    final picker = ImagePicker();
    final picked =
    await picker.pickImage(source: src, imageQuality: 75, maxWidth: 1024);
    if (picked == null) return;

    final label = project.photos[idx].label;

    setState(() => _uploading[label] = true);

    // حفظ المسار المحلي فقط بدون إعادة رفع كامل المشروع
    project.photos[idx].imagePath = picked.path;
    await prov.saveLocalOnly(project);

    // رفع للسيرفر إذا كان متصلاً
    if (ApiService.isConfigured) {
      try {
        final ok = await _uploadSinglePhoto(project.id, label, picked.path);
        if (!ok && mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
            content: Text('⚠️ Échec envoi serveur (sauvegardée localement)'),
            backgroundColor: Colors.orange,
          ));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Text('⚠️ Sauvegardé localement seulement: $e'),
            backgroundColor: Colors.orange,
          ));
        }
      }
    }

    if (mounted) {
      setState(() => _uploading[label] = false);
    }
  }

  Future<void> _delete(BuildContext ctx, Project project, int idx,
      ProjectsProvider prov) async {
    final label = project.photos[idx].label;
    project.photos[idx].imagePath = null;
    await prov.saveLocalOnly(project);

    // حذف من السيرفر
    if (ApiService.isConfigured) {
      try {
        final res = await http
            .post(
          Uri.parse('${ApiService.serverUrl}/delete_photo.php'),
          headers: ApiService.authHeaders(jsonContent: true),
          body: jsonEncode({'projectId': project.id, 'label': label}),
        )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode != 200 && mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
            content: Text('⚠️ Suppression locale uniquement (erreur serveur)'),
            backgroundColor: Colors.orange,
          ));
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
            content: Text('⚠️ Suppression locale uniquement (hors ligne)'),
            backgroundColor: Colors.orange,
          ));
        }
      }
    }
    if (mounted) setState(() {});
  }

  void _view(BuildContext ctx, String path) {
    Navigator.push(
        ctx, MaterialPageRoute(builder: (_) => _PhotoViewer(path: path)));
  }
}

class _PhotoRow extends StatelessWidget {
  final PhotoItem photo;
  final bool isUploading;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onView;
  final VoidCallback? onDelete;

  const _PhotoRow({
    required this.photo,
    required this.isUploading,
    required this.onCamera,
    required this.onGallery,
    this.onView,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Expanded(
          child: Text(photo.label,
              style:
              const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        ),
        // Gallery
        _Btn(
            onTap: onGallery,
            child: const Icon(Icons.photo_library_outlined,
                size: 26, color: Colors.grey)),
        const SizedBox(width: 6),
        // Camera
        _Btn(
            onTap: onCamera,
            child: const Icon(Icons.camera_alt_outlined,
                size: 26, color: Colors.grey)),
        const SizedBox(width: 6),
        // Preview / Upload indicator
        _Btn(
          onTap: onView,
          child: isUploading
              ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2))
              : photo.imagePath != null
              ? Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.file(File(photo.imagePath!),
                  width: 44, height: 44, fit: BoxFit.cover),
            ),
            if (onDelete != null)
              Positioned(
                right: -2,
                top: -2,
                child: GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(
                        color: Colors.red, shape: BoxShape.circle),
                    child: const Icon(Icons.close,
                        size: 10, color: Colors.white),
                  ),
                ),
              ),
          ])
              : Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(6)),
          ),
        ),
      ]),
    );
  }
}

class _Btn extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  const _Btn({this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[300]!)),
        child: Center(child: child),
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  final String path;
  const _PhotoViewer({required this.path});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar:
      AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(
        child: InteractiveViewer(child: Image.file(File(path))),
      ),
    );
  }
}
