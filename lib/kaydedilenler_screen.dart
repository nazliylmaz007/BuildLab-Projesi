import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';

class KaydedilenlerScreen extends StatefulWidget {
  const KaydedilenlerScreen({super.key});

  @override
  State<KaydedilenlerScreen> createState() => _KaydedilenlerScreenState();
}

class _KaydedilenlerScreenState extends State<KaydedilenlerScreen> {
  List<Map<String, dynamic>> _projects = [];
  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;
  String? _loadWarning;

  @override
  void initState() {
    super.initState();
    _loadSavedContent();
  }

  Future<Map<String, Map<String, dynamic>>> _readCachedRecords(
    SharedPreferences preferences,
    List<String> ids,
    String keyPrefix,
  ) async {
    final records = <String, Map<String, dynamic>>{};
    for (final id in ids) {
      final encoded = preferences.getString('$keyPrefix$id');
      if (encoded == null) continue;
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is Map) {
          records[id] = Map<String, dynamic>.from(decoded);
        }
      } on FormatException {
        await preferences.remove('$keyPrefix$id');
      }
    }
    return records;
  }

  Future<void> _loadSavedContent() async {
    setState(() {
      _isLoading = true;
      _loadWarning = null;
    });
    final preferences = await SharedPreferences.getInstance();
    final projectIds = preferences.getStringList('saved_project_ids') ?? [];
    final postIds = preferences.getStringList('saved_post_ids') ?? [];
    if (projectIds.isEmpty && postIds.isEmpty) {
      if (!mounted) return;
      setState(() {
        _projects = [];
        _posts = [];
        _isLoading = false;
      });
      return;
    }
    final cachedProjects = await _readCachedRecords(
      preferences,
      projectIds,
      'saved_project_item_',
    );
    final cachedPosts = await _readCachedRecords(
      preferences,
      postIds,
      'saved_post_item_',
    );

    var projects = <Map<String, dynamic>>[];
    var posts = <Map<String, dynamic>>[];
    String? warning;
    try {
      projects = await KariyerApi.projects();
    } on KariyerApiException catch (error) {
      warning = error.message;
    }
    try {
      posts = await KariyerApi.posts();
    } on KariyerApiException catch (error) {
      warning ??= error.message;
    }
    final projectsById = {
      for (final project in projects) project['_id']?.toString() ?? '': project,
    };
    final postsById = {
      for (final post in posts) post['_id']?.toString() ?? '': post,
    };
    final savedProjects = projectIds
        .map(
          (id) =>
              projectsById[id] ??
              cachedProjects[id] ??
              <String, dynamic>{
                '_id': id,
                'title': 'Kaydedilen proje',
                'description': 'Bu içeriğe şu anda erişilemiyor.',
              },
        )
        .toList();
    final savedPosts = postIds
        .map(
          (id) =>
              postsById[id] ??
              cachedPosts[id] ??
              <String, dynamic>{
                '_id': id,
                'title': 'Kaydedilen gönderi',
                'content': 'Bu içeriğe şu anda erişilemiyor.',
              },
        )
        .toList();
    if (!mounted) return;
    setState(() {
      _projects = savedProjects;
      _posts = savedPosts;
      _loadWarning = warning;
      _isLoading = false;
    });
  }

  Future<void> _removeSaved({required bool isPost, required String id}) async {
    final preferences = await SharedPreferences.getInstance();
    final idsKey = isPost ? 'saved_post_ids' : 'saved_project_ids';
    final cachePrefix = isPost ? 'saved_post_item_' : 'saved_project_item_';
    final ids = preferences.getStringList(idsKey) ?? [];
    final saved = await preferences.setStringList(
      idsKey,
      ids.where((savedId) => savedId != id).toList(),
    );
    if (!saved) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kaydedilenlerden çıkarılamadı.')),
        );
      }
      return;
    }
    await preferences.remove('$cachePrefix$id');
    if (!mounted) return;
    setState(() {
      if (isPost) {
        _posts.removeWhere((post) => post['_id']?.toString() == id);
      } else {
        _projects.removeWhere((project) => project['_id']?.toString() == id);
      }
    });
  }

  Widget _savedItem({
    required Map<String, dynamic> record,
    required bool isPost,
  }) {
    final id = record['_id']?.toString() ?? '';
    final storedTitle = record['title']?.toString().trim() ?? '';
    final title = storedTitle.isNotEmpty
        ? storedTitle
        : (isPost ? 'Gönderi' : 'Proje');
    final description = isPost
        ? record['content']?.toString() ?? ''
        : record['description']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.kartYuzey,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.yaziPasif),
      ),
      child: ListTile(
        leading: Icon(
          isPost ? Icons.article_outlined : Icons.folder_outlined,
          color: AppColors.anaRenk,
        ),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${isPost ? 'Gönderi' : 'Proje'}${description.isEmpty ? '' : ' • $description'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.yaziIkincil),
        ),
        onTap: () => Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                _KaydedilenIcerikDetayScreen(record: record, isPost: isPost),
          ),
        ),
        trailing: IconButton(
          tooltip: 'Kaydedilenlerden çıkar',
          onPressed: id.isEmpty
              ? null
              : () => _removeSaved(isPost: isPost, id: id),
          icon: Icon(Icons.bookmark, color: AppColors.anaRenk),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSavedContent = _projects.isNotEmpty || _posts.isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text(
          'Kaydedilenler',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _isLoading ? null : _loadSavedContent,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : !hasSavedContent
          ? Center(
              child: Text(
                'Henüz kaydedilen içerik yok.',
                style: TextStyle(color: AppColors.yaziIkincil),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_loadWarning != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Sunucu kaydı alınamadı; kayıtlı kopyalar gösteriliyor. $_loadWarning',
                      style: TextStyle(color: AppColors.yaziIkincil),
                    ),
                  ),
                if (_projects.isNotEmpty) ...[
                  Text(
                    'Projeler',
                    style: TextStyle(
                      color: AppColors.yaziAna,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._projects.map(
                    (project) => _savedItem(record: project, isPost: false),
                  ),
                ],
                if (_posts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Gönderiler',
                    style: TextStyle(
                      color: AppColors.yaziAna,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._posts.map(
                    (post) => _savedItem(record: post, isPost: true),
                  ),
                ],
              ],
            ),
    );
  }
}

class _KaydedilenIcerikDetayScreen extends StatefulWidget {
  const _KaydedilenIcerikDetayScreen({
    required this.record,
    required this.isPost,
  });

  final Map<String, dynamic> record;
  final bool isPost;

  @override
  State<_KaydedilenIcerikDetayScreen> createState() =>
      _KaydedilenIcerikDetayScreenState();
}

class _KaydedilenIcerikDetayScreenState
    extends State<_KaydedilenIcerikDetayScreen> {
  late Map<String, dynamic> _record = widget.record;
  String? _warning;

  @override
  void initState() {
    super.initState();
    _loadLatestContent();
  }

  Future<void> _loadLatestContent() async {
    final id = _record['_id']?.toString() ?? '';
    if (id.isEmpty || id.startsWith('sample-')) return;
    try {
      final latest = widget.isPost
          ? await KariyerApi.post(id)
          : await KariyerApi.project(id);
      if (mounted) setState(() => _record = latest);
    } on KariyerApiException catch (error) {
      if (mounted) setState(() => _warning = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _record['title']?.toString().trim() ?? '';
    final author = widget.isPost ? _record['author'] : _record['owner'];
    final authorMap = author is Map<String, dynamic> ? author : {};
    final authorName =
        authorMap['fullName']?.toString() ??
        authorMap['username']?.toString() ??
        '';
    final text = widget.isPost
        ? _record['content']?.toString() ?? ''
        : _record['description']?.toString() ?? '';
    final tags =
        (widget.isPost ? _record['tags'] : _record['techStack']) as List? ??
        const [];
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text(widget.isPost ? 'Gönderi' : 'Proje'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (_warning != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Güncel içerik yüklenemedi; kayıtlı kopya gösteriliyor. $_warning',
                style: TextStyle(color: AppColors.yaziIkincil),
              ),
            ),
          if (authorName.isNotEmpty) ...[
            Text(
              authorName,
              style: TextStyle(
                color: AppColors.yaziIkincil,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: TextStyle(
                color: AppColors.yaziAna,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            text.isEmpty ? 'İçerik bulunamadı.' : text,
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 15,
              height: 1.45,
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: tags
                  .map(
                    (tag) => Chip(
                      label: Text('#$tag'),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
