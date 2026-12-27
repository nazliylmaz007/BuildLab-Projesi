import 'dart:convert';

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'bildirim_servisi.dart';
import 'medya_secici.dart';

/// Bildirimler Ekranı
class BildirimlerScreen extends StatefulWidget {
  const BildirimlerScreen({super.key});

  @override
  State<BildirimlerScreen> createState() => _BildirimlerScreenState();
}

class _BildirimlerScreenState extends State<BildirimlerScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final notifications = await KariyerApi.notifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _markAllRead() async {
    try {
      await KariyerApi.markNotificationsRead();
      if (!mounted) return;
      setState(() {
        for (final notification in _notifications) {
          notification['isRead'] = true;
        }
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  String _relativeTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final elapsed = DateTime.now().difference(date.toLocal());
    if (elapsed.inMinutes < 1) return 'şimdi';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes} dk';
    if (elapsed.inDays < 1) return '${elapsed.inHours} sa';
    return '${elapsed.inDays} gün';
  }

  Widget _notificationTile(BuildContext context, Map<String, dynamic> item) {
    final sender = item['sender'];
    final senderMap = sender is Map<String, dynamic> ? sender : {};
    final name = senderMap['fullName']?.toString() ?? 'BuildLab';
    final read = item['isRead'] == true;
    return InkWell(
      onTap: () =>
          BildirimServisi.instance.openNotification(item, context: context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: read
              ? AppColors.kartYuzey
              : AppColors.anaRenk.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.yaziPasif),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.anaRenk.withOpacity(0.12),
              child: Text(
                name.isEmpty ? '?' : name.substring(0, 1),
                style: TextStyle(
                  color: AppColors.anaRenk,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$name ${item['message'] ?? ''}',
                    style: TextStyle(color: AppColors.yaziAna, fontSize: 13.5),
                  ),
                  Text(
                    _relativeTime(item['createdAt']),
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Bildirimler',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isLoading || _notifications.isEmpty
                ? null
                : _markAllRead,
            child: Text(
              'Tümünü okundu işaretle',
              style: TextStyle(color: AppColors.anaRenk, fontSize: 12),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                  TextButton(
                    onPressed: _loadNotifications,
                    child: const Text('Yeniden dene'),
                  ),
                ],
              ),
            )
          : _notifications.isEmpty
          ? const Center(child: Text('Henüz bildiriminiz yok.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) =>
                  _notificationTile(context, _notifications[index]),
            ),
    );
  }
}

/// Kod Yazma Alanı (Java Editör + Konsol)
class KodYazmaAlaniScreen extends StatefulWidget {
  const KodYazmaAlaniScreen({super.key});

  @override
  State<KodYazmaAlaniScreen> createState() => _KodYazmaAlaniScreenState();
}

class _KodYazmaAlaniScreenState extends State<KodYazmaAlaniScreen> {
  final _kodController = TextEditingController(
    text: '''public class Main {
  public static void main(String[] args) {
    int dogumYili = 2010;
    int yas = 2026 - dogumYili;
    System.out.println(yas);
  }
}''',
  );
  String _cikti = '16\nKod başarıyla çalıştı. Beklenen sonuç: 16';

  @override
  void dispose() {
    _kodController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Kod Yazma Alanı',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _cikti = '16\nBaşarılı • 42ms';
                });
              },
              icon: const Icon(Icons.play_arrow, size: 18),
              label: const Text('Çalıştır'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.anaRenk,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Main.java',
              style: TextStyle(
                color: AppColors.anaRenk,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                controller: _kodController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: AppColors.yaziAna,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.kartYuzey,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.yaziPasif),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.yaziPasif),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Çıktı / Konsol',
              style: TextStyle(
                color: AppColors.yaziAna,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.kartYuzey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.yaziPasif),
              ),
              child: Text(
                _cikti,
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: AppColors.yaziIkincil,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// GitHub Projeni Bağla Ekranı
class GitHubBaglaScreen extends StatefulWidget {
  const GitHubBaglaScreen({super.key});

  @override
  State<GitHubBaglaScreen> createState() => _GitHubBaglaScreenState();
}

class _GitHubBaglaScreenState extends State<GitHubBaglaScreen> {
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();
  final _aciklamaController = TextEditingController();
  final _techStackController = TextEditingController();
  String _mode = 'GitHub';
  bool _isSaving = false;
  final List<SelectedMedia> _attachments = [];

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _aciklamaController.dispose();
    _techStackController.dispose();
    super.dispose();
  }

  Future<void> _saveProject() async {
    final title = _titleController.text.trim();
    final description = _aciklamaController.text.trim();
    final repoUrl = _urlController.text.trim();
    if (title.isEmpty || description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Proje başlığı ve açıklaması gereklidir.'),
        ),
      );
      return;
    }
    if (_mode == 'GitHub' && repoUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('GitHub depo bağlantısını girin.')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      await KariyerApi.createProject(
        title: title,
        description: description,
        repoUrl: repoUrl,
        techStack: _techStackController.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toList(),
        attachments: _attachments
            .map(
              (file) => {
                'name': file.name,
                'mimeType': file.mimeType,
                'dataBase64': base64Encode(file.bytes),
              },
            )
            .toList(),
      );
      if (mounted) Navigator.pop(context, true);
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _selectMedia(MediaChoice choice) async {
    if (_attachments.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('En fazla 5 dosya ekleyebilirsiniz.')),
      );
      return;
    }
    final selected = await pickMedia(context, choice);
    if (selected != null && mounted) {
      setState(() => _attachments.add(selected));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'GitHub Projeni Bağla',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              hintText: 'Proje başlığı',
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _aciklamaController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Proje içeriğine başlayınız...',
              hintStyle: TextStyle(color: AppColors.yaziIkincil),
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.yaziPasif),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.yaziPasif),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _techStackController,
            decoration: InputDecoration(
              hintText: 'Teknolojiler (virgülle ayırın)',
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _selectMedia(MediaChoice.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeriden Fotoğraf Seç'),
              ),
              TextButton.icon(
                onPressed: () => _selectMedia(MediaChoice.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Kameradan Çek'),
              ),
              TextButton.icon(
                onPressed: () => _selectMedia(MediaChoice.files),
                icon: const Icon(Icons.attach_file),
                label: const Text('Dosyalardan Seç'),
              ),
            ],
          ),
          if (_attachments.isNotEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (var index = 0; index < _attachments.length; index++)
                  InputChip(
                    label: Text(_attachments[index].name),
                    onDeleted: () =>
                        setState(() => _attachments.removeAt(index)),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'GitHub', label: Text('GitHub')),
              ButtonSegment(value: 'Proje', label: Text('Proje')),
            ],
            selected: {_mode},
            onSelectionChanged: (value) => setState(() => _mode = value.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: 'https://github.com/kullanici/depo',
              prefixIcon: Icon(Icons.link, color: AppColors.yaziIkincil),
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.yaziPasif),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.yaziPasif),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isSaving ? null : _saveProject,
            icon: const Icon(Icons.code, color: Colors.white),
            label: Text(_isSaving ? 'Kaydediliyor...' : 'Projeyi yayınla'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.anaRenk,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
