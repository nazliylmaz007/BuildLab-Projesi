import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';
import 'main.dart' show MeslekDetaySayfasi, kariyerRolYorumSayisi, meslekler;
import 'araclar_screen.dart';
import 'kullanici_profili_screen.dart';
import 'moderasyon_screen.dart';
import 'yorumlar_ve_begenmeler_screen.dart';

final List<Map<String, dynamic>> _samplePosts = [
  {
    '_id': 'sample-buildlab-1',
    'title': 'Flutter ile ilk arayüzünü oluştur',
    'content': 'Küçük adımlarla bir ekran tasarla, bileşenlerini ayır ve emülatörde dene.',
    'tags': ['Flutter', 'Mobil', 'Başlangıç'],
    'likes': <dynamic>[],
    'comments': <dynamic>[],
    'author': {'fullName': 'BuildLab Topluluğu', 'username': 'buildlab'},
  },
  {
    '_id': 'sample-buildlab-2',
    'title': 'Backend API tasarlarken',
    'content': 'İstek verilerini doğrula, anlaşılır HTTP durum kodları dön ve hata kayıtlarını izle.',
    'tags': ['Backend', 'API', 'Güvenlik'],
    'likes': <dynamic>[],
    'comments': <dynamic>[],
    'author': {'fullName': 'BuildLab Topluluğu', 'username': 'buildlab'},
  },
];

final List<Map<String, dynamic>> _sampleProjects = [
  {
    '_id': 'sample-project-1',
    'title': 'Flutter Görev Takipçisi',
    'description': 'Flutter ile hazırlanmış örnek görev takip uygulaması.',
    'techStack': ['Flutter', 'Dart'],
    'likes': <dynamic>[],
    'comments': <dynamic>[],
    'owner': {'fullName': 'BuildLab Topluluğu', 'username': 'buildlab'},
  },
];

/// Keşfet Ekranı
class KesfetScreen extends StatefulWidget {
  const KesfetScreen({super.key});

  @override
  State<KesfetScreen> createState() => _KesfetScreenState();
}

class _KesfetScreenState extends State<KesfetScreen> {
  final _searchController = TextEditingController();
  final _categories = ['Tümü', 'Projeler', 'İpuçları', 'Açık Kaynak'];
  List<Map<String, dynamic>> _posts = [];
  List<Map<String, dynamic>> _users = [];
  Set<String> _savedPostIds = {};
  String _selectedCategory = 'Tümü';
  String? _activeHashtag;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSavedPostIds();
    _loadPosts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPostIds() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedPostIds =
          preferences.getStringList('saved_post_ids')?.toSet() ?? {};
    });
  }

  Future<void> _togglePostSaved(Map<String, dynamic> post) async {
    final id = post['_id']?.toString();
    if (id == null || id.isEmpty) return;
    final preferences = await SharedPreferences.getInstance();
    final storedIds = preferences.getStringList('saved_post_ids') ?? [];
    final wasSaved = storedIds.contains(id);
    final updated = Set<String>.from(storedIds);
    if (wasSaved) {
      updated.remove(id);
    } else {
      updated.add(id);
      final cached = await preferences.setString(
        'saved_post_item_$id',
        jsonEncode(post),
      );
      if (!cached) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gönderi kaydedilemedi.')),
          );
        }
        return;
      }
    }
    final saved = await preferences.setStringList(
      'saved_post_ids',
      updated.toList(),
    );
    if (!saved) {
      if (!wasSaved) await preferences.remove('saved_post_item_$id');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gönderi kaydı güncellenemedi.')),
        );
      }
      return;
    }
    if (wasSaved) await preferences.remove('saved_post_item_$id');
    if (!mounted) return;
    setState(() => _savedPostIds = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasSaved ? 'Kayıtlılardan çıkarıldı.' : 'Gönderi kaydedildi.',
        ),
      ),
    );
  }

  Future<void> _loadPosts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final posts = await KariyerApi.posts();
      try {
        final users = await KariyerApi.users();
        _users = users;
        if (users.isEmpty) {
          debugPrint(
            '[Keşfet] /api/users boş kayıt döndürdü; profil araması için API sonucu bulunmuyor.',
          );
        }
      } on KariyerApiException catch (error) {
        _users = [];
        debugPrint('[Keşfet] Kullanıcılar yüklenemedi: ${error.message}');
      }
      if (posts.isEmpty) {
        debugPrint(
          '[Keşfet] /api/posts boş kayıt döndürdü; örnek gönderiler gösteriliyor.',
        );
      }
      final visiblePosts = posts.isEmpty
          ? List<Map<String, dynamic>>.from(_samplePosts)
          : posts;
      await _hydrateSamplePostState(visiblePosts);
      if (mounted) {
        setState(() {
          _posts = visiblePosts;
          _isLoading = false;
        });
      }
    } on KariyerApiException catch (error) {
      debugPrint('[Keşfet] Gönderiler yüklenemedi: ${error.message}');
      try {
        _users = await KariyerApi.users();
      } on KariyerApiException catch (userError) {
        _users = [];
        debugPrint('[Keşfet] Kullanıcılar yüklenemedi: ${userError.message}');
      }
      if (mounted) {
        final samplePosts = List<Map<String, dynamic>>.from(_samplePosts);
        await _hydrateSamplePostState(samplePosts);
        if (!mounted) return;
        setState(() {
          _posts = samplePosts;
          _error = null;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _hydrateSamplePostState(List<Map<String, dynamic>> posts) async {
    final preferences = await SharedPreferences.getInstance();
    for (final post in posts) {
      final id = post['_id']?.toString() ?? '';
      if (!id.startsWith('sample-')) continue;
      final liked = preferences.getBool('feed_post_liked_$id') ?? false;
      final encodedComments = preferences.getString('feed_post_comments_$id');
      List<dynamic> comments = [];
      if (encodedComments != null) {
        try {
          final decoded = jsonDecode(encodedComments);
          if (decoded is List) comments = decoded;
        } on FormatException {
          await preferences.remove('feed_post_comments_$id');
        }
      }
      post['isLiked'] = liked;
      post['likesCount'] = liked ? 1 : 0;
      post['comments'] = comments;
      post['commentsCount'] = comments.length;
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final postId = post['_id']?.toString();
    if (postId == null) return;
    final oldLiked = post['isLiked'] == true;
    if (postId.startsWith('sample-')) {
      final preferences = await SharedPreferences.getInstance();
      final nextLiked = !oldLiked;
      final saved = await preferences.setBool(
        'feed_post_liked_$postId',
        nextLiked,
      );
      if (!saved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Beğeni kaydedilemedi.')),
          );
        }
        return;
      }
      if (mounted) {
        setState(() {
          post['isLiked'] = nextLiked;
          post['likesCount'] = nextLiked ? 1 : 0;
        });
      }
      return;
    }
    try {
      final result = await KariyerApi.setPostLiked(postId, liked: !oldLiked);
      if (mounted) {
        setState(() {
          post['isLiked'] = result['isLiked'] == true;
          post['likesCount'] = result['likesCount'];
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _blockAuthor(String? userId) async {
    if (userId == null || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kullanıcı sunucuda bulunamadı.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kullanıcıyı engelle?'),
        content: const Text('Bu kişinin profil ve içerikleri gizlenecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await KariyerApi.blockUser(userId, blocked: true);
      if (!mounted) return;
      await _loadPosts();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kullanıcı engellendi.')));
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _openComments(Map<String, dynamic> post) async {
    final id = post['_id']?.toString();
    if (id == null) return;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SocialCommentsSheet(record: post, isPost: true),
    );
    if (!mounted) return;
    await _loadPosts();
  }

  List<String> _postHashtags(Map<String, dynamic> post) {
    final tags = (post['tags'] as List? ?? const [])
        .map((tag) => tag.toString().replaceFirst(RegExp(r'^#'), '').trim())
        .where((tag) => tag.isNotEmpty)
        .toList();
    final content = post['content']?.toString() ?? '';
    final inlineHashtags = RegExp(r'#([A-Za-z0-9_ğüşöçıİĞÜŞÖÇ]+)')
        .allMatches(content)
        .map((match) => match.group(1) ?? '');
    final unique = <String, String>{};
    for (final tag in [...tags, ...inlineHashtags]) {
      unique.putIfAbsent(_normalizeSearch(tag), () => tag);
    }
    return unique.values.toList();
  }

  void _applyHashtag(String tag) {
    final cleanTag = tag.replaceFirst(RegExp(r'^#'), '');
    setState(() {
      _activeHashtag = _normalizeSearch(cleanTag);
      _selectedCategory = 'Tümü';
      _searchController.text = '#$cleanTag';
    });
  }

  void _clearHashtagFilter() {
    setState(() {
      _activeHashtag = null;
      _searchController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = _normalizeSearch(_searchController.text.trim());
    final query = normalizedQuery.startsWith('#')
        ? normalizedQuery.substring(1)
        : normalizedQuery;
    final visibleUsers = query.isEmpty
        ? <Map<String, dynamic>>[]
        : _users.where((user) {
            final searchable = [
              user['fullName']?.toString() ?? '',
              user['username']?.toString() ?? '',
              user['title']?.toString() ?? '',
              ...(user['skills'] as List? ?? const []).map(
                (skill) => skill.toString(),
              ),
            ];
            return searchable.any(
              (value) => _normalizeSearch(value).contains(query),
            );
          }).toList();
    final visiblePosts = _posts.where((post) {
      final author = post['author'];
      final user = author is Map<String, dynamic> ? author : {};
      final tags = post['tags'] as List? ?? const [];
      final hashtags = _postHashtags(post);
      final searchableValues = [
        post['title']?.toString() ?? '',
        post['content']?.toString() ?? '',
        user['fullName']?.toString() ?? '',
        user['username']?.toString() ?? '',
        ...hashtags,
      ];
      final matchesSearch =
          query.isEmpty ||
          searchableValues.any(
            (value) => _normalizeSearch(value).contains(query),
          );
      final matchesCategory =
          _selectedCategory == 'Tümü' ||
          tags.any(
            (tag) =>
                _normalizeSearch(tag.toString())
                    .contains(_normalizeSearch(_selectedCategory)),
          );
      final matchesHashtag =
          _activeHashtag == null ||
          hashtags.any((tag) => _normalizeSearch(tag) == _activeHashtag);
      return matchesSearch && matchesCategory && matchesHashtag;
    }).toList();
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        title: Text(
          'Keşfet',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() => _activeHashtag = null),
            onSubmitted: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Gönderi, geliştirici veya konu ara...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Aramayı temizle',
                      onPressed: _clearHashtagFilter,
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (_activeHashtag != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: InputChip(
                  label: Text(
                    '#${_searchController.text.replaceFirst('#', '')}',
                  ),
                  onDeleted: _clearHashtagFilter,
                  deleteIcon: const Icon(Icons.close, size: 16),
                ),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final selected = category == _selectedCategory;
                return ChoiceChip(
                  label: Text(category),
                  selected: selected,
                  selectedColor: AppColors.anaRenk,
                  backgroundColor: AppColors.kartYuzey,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.yaziAna,
                    fontSize: 12.5,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.anaRenk : AppColors.yaziPasif,
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedCategory = category),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          if (visibleUsers.isNotEmpty) ...[
            Text(
              'Geliştiriciler',
              style: TextStyle(
                color: AppColors.yaziAna,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...visibleUsers.map((user) {
              final name =
                  user['fullName']?.toString() ?? 'BuildLab kullanıcısı';
              final username = user['username']?.toString() ?? '';
              final initials = name.isEmpty ? '?' : name[0].toUpperCase();
              return Card(
                color: AppColors.kartYuzey,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                    child: Text(initials),
                  ),
                  title: Text(name),
                  subtitle: Text(
                    '@$username${user['title'] == null ? '' : ' · ${user['title']}'}',
                  ),
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => KullaniciProfiliScreen(
                        adSoyad: name,
                        kullaniciAdi: '@$username',
                        unvan: user['title']?.toString() ?? '',
                        kisaltma: initials,
                        userId: user['_id']?.toString(),
                      ),
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
          ],
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Column(
              children: [
                Text(_error!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: _loadPosts,
                  child: const Text('Yeniden dene'),
                ),
              ],
            )
          else if (visiblePosts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Bu filtrede gönderi bulunamadı.'),
            )
          else
            ...visiblePosts.map((post) {
              final author = post['author'];
              final user = author is Map<String, dynamic> ? author : {};
              final name = user['fullName']?.toString() ?? 'Kullanıcı';
              final hashtags = _postHashtags(post);
              final likesCount =
                  post['likesCount'] as int? ??
                  (post['likes'] as List? ?? const []).length;
              final commentsCount =
                  (post['commentsCount'] as int?) ??
                  (post['comments'] as List? ?? const []).length;
              return Card(
                color: AppColors.kartYuzey,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: TextStyle(
                                color: AppColors.yaziAna,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (action) {
                              final postId = post['_id']?.toString();
                              final userId = user['_id']?.toString();
                              if (action == 'report' &&
                                  postId != null &&
                                  postId.isNotEmpty) {
                                Navigator.push<void>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SikayetEtScreen(
                                      targetType: 'post',
                                      targetId: postId,
                                    ),
                                  ),
                                );
                              } else if (action == 'block') {
                                _blockAuthor(userId);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'report',
                                child: Text('Şikâyet Et'),
                              ),
                              PopupMenuItem(
                                value: 'block',
                                child: Text('Kullanıcıyı Engelle'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        post['content']?.toString() ?? '',
                        style: TextStyle(color: AppColors.yaziAna),
                      ),
                      if (hashtags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: hashtags
                              .map(
                                (tag) => ActionChip(
                                  label: Text('#$tag'),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: AppColors.anaRenk
                                      .withOpacity(0.1),
                                  side: BorderSide.none,
                                  labelStyle: TextStyle(
                                    color: AppColors.anaRenk,
                                    fontSize: 12,
                                  ),
                                  onPressed: () => _applyHashtag(tag),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => _toggleLike(post),
                            icon: Icon(
                              post['isLiked'] == true
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: post['isLiked'] == true
                                  ? AppColors.anaRenk
                                  : AppColors.yaziIkincil,
                            ),
                            label: Text('$likesCount'),
                          ),
                          TextButton.icon(
                            onPressed: () => _openComments(post),
                            icon: const Icon(Icons.comment_outlined),
                            label: Text('$commentsCount'),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip:
                                _savedPostIds.contains(post['_id']?.toString())
                                ? 'Kaydedilenlerden çıkar'
                                : 'Gönderiyi kaydet',
                            onPressed: () => _togglePostSaved(post),
                            icon: Icon(
                              _savedPostIds.contains(post['_id']?.toString())
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              color:
                                  _savedPostIds.contains(
                                    post['_id']?.toString(),
                                  )
                                  ? AppColors.anaRenk
                                  : AppColors.yaziIkincil,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

/// Projeler Ekranı
class ProjelerScreen extends StatefulWidget {
  const ProjelerScreen({super.key});

  @override
  State<ProjelerScreen> createState() => _ProjelerScreenState();
}

class _ProjelerScreenState extends State<ProjelerScreen> {
  static const _savedProjectIdsKey = 'saved_project_ids';
  final _projectSearchController = TextEditingController();
  List<Map<String, dynamic>> _projects = [];
  Set<String> _savedProjectIds = {};
  final Set<String> _pendingLikeIds = {};
  String? _currentUserId;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSavedProjects();
    _loadProjects();
  }

  @override
  void dispose() {
    _projectSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadProjects({String? search}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      try {
        final currentUser = await KariyerApi.currentUser();
        _currentUserId = currentUser['_id']?.toString();
      } on KariyerApiException catch (error) {
        _currentUserId = null;
        debugPrint('[Projeler] Beğeni sahibi belirlenemedi: ${error.message}');
      }
      final projects = await KariyerApi.projects(search: search);
      if (projects.isEmpty) {
        debugPrint(
          '[Projeler] /api/projects boş kayıt döndürdü; örnek proje gösteriliyor.',
        );
      }
      if (!mounted) return;
      final visibleProjects = projects.isEmpty
          ? List<Map<String, dynamic>>.from(_sampleProjects)
          : projects;
      await _hydrateProjectState(visibleProjects);
      if (!mounted) return;
      setState(() {
        _projects = visibleProjects;
        _isLoading = false;
      });
    } on KariyerApiException catch (error) {
      debugPrint('[Projeler] Projeler yüklenemedi: ${error.message}');
      if (mounted) {
        final projects = List<Map<String, dynamic>>.from(_sampleProjects);
        await _hydrateProjectState(projects);
        if (!mounted) return;
        setState(() {
          _projects = projects;
          _error = null;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadSavedProjects() async {
    final preferences = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _savedProjectIds =
            preferences.getStringList(_savedProjectIdsKey)?.toSet() ?? {};
      });
    }
  }

  Future<void> _hydrateProjectState(List<Map<String, dynamic>> projects) async {
    final preferences = await SharedPreferences.getInstance();
    for (final project in projects) {
      final projectId = project['_id']?.toString();
      if (projectId == null) continue;
      if (projectId.startsWith('sample-')) {
        final liked = preferences.getBool('project_liked_$projectId') ?? false;
        final encodedComments = preferences.getString(
          'project_comments_$projectId',
        );
        List<dynamic> comments = [];
        if (encodedComments != null) {
          try {
            final decoded = jsonDecode(encodedComments);
            if (decoded is List) comments = decoded;
          } on FormatException {
            await preferences.remove('project_comments_$projectId');
          }
        }
        project['isLiked'] = liked;
        project['likesCount'] = liked ? 1 : 0;
        project['comments'] = comments;
        project['commentsCount'] = comments.length;
      } else {
        final likes = project['likes'] as List? ?? const [];
        final comments = project['comments'] as List? ?? const [];
        project['isLiked'] =
            _currentUserId != null &&
            likes.any((like) => like.toString() == _currentUserId);
        project['likesCount'] = likes.length;
        project['commentsCount'] = comments.length;
      }
    }
  }

  Future<void> _toggleProjectLike(Map<String, dynamic> project) async {
    final projectId = project['_id']?.toString();
    if (projectId == null || _pendingLikeIds.contains(projectId)) return;
    final liked = project['isLiked'] == true;
    if (projectId.startsWith('sample-')) {
      final preferences = await SharedPreferences.getInstance();
      final nextLiked = !liked;
      final saved = await preferences.setBool(
        'project_liked_$projectId',
        nextLiked,
      );
      if (!saved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Beğeni kaydedilemedi.')),
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        project['isLiked'] = nextLiked;
        project['likesCount'] = nextLiked ? 1 : 0;
      });
      return;
    }
    setState(() => _pendingLikeIds.add(projectId));
    try {
      final result = await KariyerApi.setProjectLiked(projectId, liked: !liked);
      if (mounted) {
        setState(() {
          project['isLiked'] = result['isLiked'] == true;
          project['likesCount'] =
              (result['likesCount'] as num?)?.toInt() ??
              project['likesCount'] ??
              0;
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _pendingLikeIds.remove(projectId));
    }
  }

  Future<void> _toggleProjectSaved(String projectId) async {
    if (projectId.isEmpty) return;
    final preferences = await SharedPreferences.getInstance();
    final storedIds = preferences.getStringList(_savedProjectIdsKey) ?? [];
    final wasSaved = storedIds.contains(projectId);
    final updated = Set<String>.from(storedIds);
    if (wasSaved) {
      updated.remove(projectId);
    } else {
      final project = _projects.firstWhere(
        (item) => item['_id']?.toString() == projectId,
        orElse: () => <String, dynamic>{},
      );
      final cached = await preferences.setString(
        'saved_project_item_$projectId',
        jsonEncode(project),
      );
      if (!cached) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Proje kaydedilemedi.')));
        }
        return;
      }
      updated.add(projectId);
    }
    final saved = await preferences.setStringList(
      _savedProjectIdsKey,
      updated.toList(),
    );
    if (!saved) {
      if (!wasSaved) {
        await preferences.remove('saved_project_item_$projectId');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Proje kaydı güncellenemedi.')),
        );
      }
      return;
    }
    if (wasSaved) await preferences.remove('saved_project_item_$projectId');
    if (!mounted) return;
    setState(() => _savedProjectIds = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasSaved ? 'Kayıtlılardan çıkarıldı' : 'Proje kaydedildi',
        ),
      ),
    );
  }

  Future<void> _openProjectComments(Map<String, dynamic> project) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SocialCommentsSheet(record: project, isPost: false),
    );
    if (!mounted) return;
    await _loadProjects();
  }

  void _openProjectOwner(Map<String, dynamic> owner) {
    final name =
        owner['fullName']?.toString() ??
        owner['username']?.toString() ??
        'Kullanıcı';
    final username = owner['username']?.toString() ?? '';
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => KullaniciProfiliScreen(
          adSoyad: name,
          kullaniciAdi: username.startsWith('@') ? username : '@$username',
          unvan: owner['title']?.toString() ?? '',
          kisaltma: name.isEmpty ? '?' : name[0].toUpperCase(),
          userId: owner['_id']?.toString(),
        ),
      ),
    );
  }

  void _showProjectTag(String tag) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.kartYuzey,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tag,
                style: TextStyle(
                  color: AppColors.yaziAna,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _technologyDescription(tag),
                style: TextStyle(color: AppColors.yaziIkincil, height: 1.4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _projectSearchController.text = tag;
                    setState(() {});
                  },
                  icon: const Icon(Icons.filter_list),
                  label: const Text('Bu etiketteki projeleri göster'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _technologyDescription(String tag) {
    const descriptions = {
      'Flutter': 'Flutter, tek bir kod tabanıyla mobil, web ve masaüstü arayüzleri geliştirmeye yarayan bir UI araç takımıdır.',
      'Dart': 'Dart, Flutter uygulamalarında kullanılan; istemci ve sunucu yazılımları geliştirmeye uygun bir programlama dilidir.',
      'Java': 'Java, JVM üzerinde çalışan ve özellikle kurumsal uygulama ve servislerde kullanılan bir programlama dilidir.',
      'Node.js': 'Node.js, JavaScript kodunu sunucu tarafında çalıştırarak API ve ağ uygulamaları geliştirmeyi sağlar.',
      'MongoDB': 'MongoDB, belge tabanlı bir veritabanıdır; JSON benzeri kayıtları esnek biçimde saklar.',
      'React': 'React, bileşenler kullanarak web kullanıcı arayüzleri oluşturmayı sağlayan bir JavaScript kütüphanesidir.',
      'SQL': 'SQL, ilişkisel veritabanlarındaki verileri sorgulamak ve düzenlemek için kullanılan dildir.',
    };
    return descriptions[tag] ??
        '$tag bu projede kullanılan bir teknoloji veya araçtır. Proje kartlarındaki bu etiketi seçerek aynı teknolojiyle ilgili çalışmaları filtreleyebilirsin.';
  }

  Future<void> _openProjectForm() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const GitHubBaglaScreen()),
    );
    if (created == true) {
      _loadProjects();
    }
  }

  Future<void> _blockOwner(String? userId) async {
    if (userId == null || userId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kullanıcıyı engelle?'),
        content: const Text('Bu kişinin profil ve içerikleri gizlenecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await KariyerApi.blockUser(userId, blocked: true);
      if (mounted) await _loadProjects();
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _normalizeSearch(_projectSearchController.text.trim());
    final visibleProjects = _projects.where((project) {
      final owner = project['owner'];
      final ownerMap = owner is Map<String, dynamic> ? owner : {};
      final skills = project['techStack'] as List? ?? const [];
      final searchableValues = [
        project['title']?.toString() ?? '',
        ownerMap['fullName']?.toString() ?? '',
        ownerMap['username']?.toString() ?? '',
        ownerMap['title']?.toString() ?? '',
        ...skills.map((skill) => skill.toString()),
      ];
      return query.isEmpty ||
          searchableValues.any(
            (value) => _normalizeSearch(value).contains(query),
          );
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        title: Text(
          'Projeler',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _openProjectForm,
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'Yeni proje ekle',
                style: TextStyle(fontSize: 12),
              ),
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
                    onPressed: _loadProjects,
                    child: const Text('Yeniden dene'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                TextField(
                  controller: _projectSearchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Proje ara...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: AppColors.kartYuzey,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (visibleProjects.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Sonuç bulunamadı'),
                  ),
                ...visibleProjects.map((project) {
                  final owner = project['owner'];
                  final Map<String, dynamic> ownerMap =
                      owner is Map<String, dynamic>
                      ? owner
                      : <String, dynamic>{};
                  final name = ownerMap['fullName']?.toString() ?? 'Kullanıcı';
                  final projectId = project['_id']?.toString() ?? '';
                  final skills = project['techStack'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _projeKarti(
                      ad: name,
                      kullaniciAdi: ownerMap['username']?.toString() ?? '',
                      avatarUrl: ownerMap['avatarUrl']?.toString(),
                      rol: ownerMap['title']?.toString() ?? '',
                      baslik: project['title']?.toString() ?? '',
                      aciklama: project['description']?.toString() ?? '',
                      etiketler: skills is List
                          ? skills.map((skill) => skill.toString()).toList()
                          : const [],
                      begeni:
                          (project['likesCount'] as num?)?.toInt() ??
                          (project['likes'] as List?)?.length ??
                          0,
                      yorum:
                          (project['commentsCount'] as num?)?.toInt() ??
                          (project['comments'] as List?)?.length ??
                          0,
                      begenildi: project['isLiked'] == true,
                      kaydedildi: _savedProjectIds.contains(projectId),
                      begeniBeklemede: _pendingLikeIds.contains(projectId),
                      actions: PopupMenuButton<String>(
                        onSelected: (action) {
                          final projectId = project['_id']?.toString();
                          final ownerId = ownerMap['_id']?.toString();
                          if (action == 'report' &&
                              projectId != null &&
                              projectId.isNotEmpty) {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SikayetEtScreen(
                                  targetType: 'project',
                                  targetId: projectId,
                                ),
                              ),
                            );
                          } else if (action == 'block') {
                            _blockOwner(ownerId);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'report',
                            child: Text('Şikâyet Et'),
                          ),
                          PopupMenuItem(
                            value: 'block',
                            child: Text('Kullanıcıyı Engelle'),
                          ),
                        ],
                      ),
                      onProfileTap: () => _openProjectOwner(ownerMap),
                      onLikeTap: () => _toggleProjectLike(project),
                      onCommentsTap: () => _openProjectComments(project),
                      onSaveTap: () => _toggleProjectSaved(projectId),
                      onTagTap: _showProjectTag,
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      leading: Icon(Icons.link, color: AppColors.anaRenk),
                      title: Text(
                        'GitHub projesi bağla',
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Bağlantı adımı',
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: AppColors.yaziIkincil,
                      ),
                      onTap: _openProjectForm,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

String _normalizeSearch(String value) => value
    .toLowerCase()
    .replaceAll('\u0307', '')
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ş', 's')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

class ProjeDetayScreen extends StatefulWidget {
  const ProjeDetayScreen({super.key, required this.projectId});

  final String projectId;

  @override
  State<ProjeDetayScreen> createState() => _ProjeDetayScreenState();
}

class _ProjeDetayScreenState extends State<ProjeDetayScreen> {
  Map<String, dynamic>? _project;
  bool _isLoading = true;
  bool _isLiking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProject();
  }

  Future<void> _loadProject() async {
    try {
      final project = await KariyerApi.project(widget.projectId);
      if (!mounted) return;
      setState(() {
        _project = project;
        _isLoading = false;
        _error = null;
      });
    } on KariyerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleLike() async {
    final project = _project;
    if (project == null || _isLiking) return;
    setState(() => _isLiking = true);
    try {
      final result = await KariyerApi.setProjectLiked(
        widget.projectId,
        liked: project['isLiked'] != true,
      );
      if (!mounted) return;
      setState(() {
        project['isLiked'] = result['isLiked'] == true;
        project['likesCount'] = result['likesCount'];
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLiking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final project = _project;
    final owner = project?['owner'];
    final ownerMap = owner is Map<String, dynamic> ? owner : {};
    final comments = project?['comments'] as List? ?? const [];
    final likes = project?['likes'] as List? ?? const [];
    final likesCount = project?['likesCount'] as int? ?? likes.length;

    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text('Proje', style: TextStyle(color: AppColors.yaziAna)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || project == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error ?? 'Proje bulunamadı.'),
                  TextButton(
                    onPressed: _loadProject,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  project['title']?.toString() ?? 'Proje',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${ownerMap['fullName'] ?? 'Kullanıcı'} • ${ownerMap['title'] ?? ''}',
                  style: TextStyle(color: AppColors.yaziIkincil),
                ),
                const SizedBox(height: 16),
                Text(
                  project['description']?.toString() ?? '',
                  style: TextStyle(color: AppColors.yaziAna, height: 1.4),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _isLiking ? null : _toggleLike,
                      icon: Icon(
                        project['isLiked'] == true
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: AppColors.anaRenk,
                      ),
                      label: Text('$likesCount'),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              YorumlarScreen(projectId: widget.projectId),
                        ),
                      ),
                      icon: const Icon(Icons.comment_outlined),
                      label: Text('${comments.length}'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// Kariyer Keşfet Ekranı
class KariyerKesfetScreen extends StatefulWidget {
  const KariyerKesfetScreen({super.key});

  @override
  State<KariyerKesfetScreen> createState() => _KariyerKesfetScreenState();
}

class _KariyerKesfetScreenState extends State<KariyerKesfetScreen> {
  final _searchController = TextEditingController();
  Map<String, int> _commentCounts = {};

  @override
  void initState() {
    super.initState();
    _loadRoleCommentCounts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRoleCommentCounts() async {
    final counts = <String, int>{};
    for (final role in meslekler) {
      counts[role.ad] = await kariyerRolYorumSayisi(role);
    }
    if (mounted) setState(() => _commentCounts = counts);
  }

  @override
  Widget build(BuildContext context) {
    final search = _normalizeSearch(_searchController.text.trim());
    final matches = meslekler.where(
      (role) =>
          search.isEmpty ||
          _normalizeSearch(role.ad).contains(search) ||
          _normalizeSearch(role.aciklama).contains(search),
    );
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        title: Text(
          'Kariyer Keşfet',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Rol ve meslek ara...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Popüler Meslekler',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          ...matches.map((meslek) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.kartYuzey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.yaziPasif),
              ),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                    child: Icon(
                      Icons.work_outline,
                      color: AppColors.anaRenk,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    meslek.ad,
                    style: TextStyle(
                      color: AppColors.yaziAna,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    '${meslek.aciklama} • ${_commentCounts[meslek.ad] ?? meslek.yorum} yorum',
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.yaziIkincil,
                  ),
                  onTap: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => MeslekDetaySayfasi(meslek: meslek),
                      ),
                    );
                    await _loadRoleCommentCounts();
                  },
                ),
              ),
            );
          }),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Aramanızla eşleşen rol bulunamadı.'),
            ),
        ],
      ),
    );
  }
}

Widget _projeKarti({
  required String ad,
  required String kullaniciAdi,
  String? avatarUrl,
  required String rol,
  required String baslik,
  required String aciklama,
  required List<String> etiketler,
  required int begeni,
  required int yorum,
  required bool begenildi,
  required bool kaydedildi,
  required bool begeniBeklemede,
  required Widget actions,
  required VoidCallback onProfileTap,
  required VoidCallback onLikeTap,
  required VoidCallback onCommentsTap,
  required VoidCallback onSaveTap,
  required ValueChanged<String> onTagTap,
}) {
  final avatar = avatarUrl == null || avatarUrl.isEmpty
      ? null
      : NetworkImage(KariyerApi.mediaUrl(avatarUrl));
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.kartYuzey,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.yaziPasif),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            InkWell(
              onTap: onProfileTap,
              borderRadius: BorderRadius.circular(20),
              child: CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                backgroundImage: avatar,
                child: avatar == null
                    ? Text(
                        ad.isEmpty ? '?' : ad[0].toUpperCase(),
                        style: TextStyle(
                          color: AppColors.anaRenk,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: onProfileTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ad,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.yaziAna,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (kullaniciAdi.isNotEmpty)
                      Text(
                        '@$kullaniciAdi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 11,
                        ),
                      ),
                    if (rol.isNotEmpty)
                      Text(
                        rol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions,
          ],
        ),
        const SizedBox(height: 10),
        Text(
          baslik,
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          aciklama,
          style: TextStyle(
            color: AppColors.yaziIkincil,
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: etiketler
              .map(
                (e) => ActionChip(
                  label: Text(
                    e,
                    style: TextStyle(
                      color: AppColors.anaRenk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  backgroundColor: AppColors.anaRenk.withOpacity(0.1),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onTagTap(e),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            TextButton.icon(
              onPressed: begeniBeklemede ? null : onLikeTap,
              icon: Icon(
                begenildi ? Icons.favorite : Icons.favorite_border,
                size: 18,
                color: begenildi ? AppColors.anaRenk : AppColors.yaziIkincil,
              ),
              label: Text('$begeni'),
            ),
            TextButton.icon(
              onPressed: onCommentsTap,
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: Text('$yorum'),
            ),
            const Spacer(),
            IconButton(
              tooltip: kaydedildi ? 'Kayıtlılardan çıkar' : 'Projeyi kaydet',
              onPressed: onSaveTap,
              icon: Icon(
                kaydedildi ? Icons.bookmark : Icons.bookmark_border,
                color: kaydedildi ? AppColors.anaRenk : AppColors.yaziIkincil,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _SocialCommentsSheet extends StatefulWidget {
  const _SocialCommentsSheet({required this.record, required this.isPost});

  final Map<String, dynamic> record;
  final bool isPost;

  @override
  State<_SocialCommentsSheet> createState() => _SocialCommentsSheetState();
}

class _SocialCommentsSheetState extends State<_SocialCommentsSheet> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _comments = [];
  String? _currentUserId;
  String _currentUsername = 'sen';
  String _currentName = 'Sen';
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _hasChanged = false;
  String? _error;

  String get _recordId => widget.record['_id']?.toString() ?? '';
  String get _storageKey =>
      '${widget.isPost ? 'feed_post_comments' : 'project_comments'}_$_recordId';
  bool get _isSample => _recordId.startsWith('sample-');

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _loadComments();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await KariyerApi.currentUser();
      if (mounted) {
        setState(() {
          _currentUserId = user['_id']?.toString();
          _currentUsername = user['username']?.toString() ?? 'sen';
          _currentName = user['fullName']?.toString() ?? 'Sen';
        });
      }
    } on KariyerApiException catch (error) {
      debugPrint('[Yorumlar] Oturum sahibi alınamadı: ${error.message}');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    try {
      List<Map<String, dynamic>> comments;
      if (_isSample) {
        final preferences = await SharedPreferences.getInstance();
        final encoded = preferences.getString(_storageKey);
        final decoded = encoded == null ? null : jsonDecode(encoded);
        comments = decoded is List
            ? decoded
                  .whereType<Map>()
                  .map((comment) => Map<String, dynamic>.from(comment))
                  .toList()
            : <Map<String, dynamic>>[];
      } else {
        final record = widget.isPost
            ? await KariyerApi.post(_recordId)
            : await KariyerApi.project(_recordId);
        final rawComments = record['comments'] as List? ?? const [];
        comments = rawComments
            .whereType<Map>()
            .map((comment) => Map<String, dynamic>.from(comment))
            .toList();
      }
      if (mounted) {
        setState(() {
          _comments = comments;
          _isLoading = false;
          _error = null;
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isLoading = false;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Yorumlar okunamadı: ${error.message}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _submitComment() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      if (_isSample) {
        final preferences = await SharedPreferences.getInstance();
        final comment = {
          '_id': 'local-comment-${DateTime.now().microsecondsSinceEpoch}',
          'user': {
            'fullName': _currentName,
            'username': _currentUsername,
            '_id': _currentUserId,
          },
          'text': text,
          'createdAt': DateTime.now().toIso8601String(),
        };
        final comments = [comment, ..._comments];
        final saved = await preferences.setString(
          _storageKey,
          jsonEncode(comments),
        );
        if (!saved) throw StateError('Yorum yerel olarak kaydedilemedi.');
        if (mounted) setState(() => _comments = comments);
      } else {
        if (widget.isPost) {
          await KariyerApi.addPostComment(_recordId, text: text);
        } else {
          await KariyerApi.addProjectComment(_recordId, text: text);
        }
        await _loadComments();
      }
      if (!mounted) return;
      _controller.clear();
      _hasChanged = true;
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Map<String, dynamic> _commentUser(Map<String, dynamic> comment) {
    final user = comment['user'] ?? comment['author'];
    return user is Map<String, dynamic> ? user : <String, dynamic>{};
  }

  bool _isOwnComment(Map<String, dynamic> comment) {
    final user = _commentUser(comment);
    final userId = user['_id']?.toString();
    return (_currentUserId != null && userId == _currentUserId) ||
        (_isSample &&
            (user['username']?.toString() == _currentUsername ||
                user['username']?.toString() == 'sen'));
  }

  Future<void> _deleteComment(Map<String, dynamic> comment) async {
    if (!_isOwnComment(comment)) return;
    final commentId = comment['_id']?.toString();
    if (commentId == null || commentId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yorumu sil?'),
        content: const Text('Bu yorum kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yorumu Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (_isSample) {
        final preferences = await SharedPreferences.getInstance();
        final remaining = _comments
            .where((item) => item['_id']?.toString() != commentId)
            .toList();
        final saved = await preferences.setString(
          _storageKey,
          jsonEncode(remaining),
        );
        if (!saved) throw StateError('Yorum silinemedi.');
        if (!mounted) return;
        setState(() => _comments = remaining);
      } else if (widget.isPost) {
        await KariyerApi.deletePostComment(_recordId, commentId);
        if (!mounted) return;
        setState(
          () => _comments.removeWhere(
            (item) => item['_id']?.toString() == commentId,
          ),
        );
      } else {
        await KariyerApi.deleteProjectComment(_recordId, commentId);
        if (!mounted) return;
        setState(
          () => _comments.removeWhere(
            (item) => item['_id']?.toString() == commentId,
          ),
        );
      }
      _hasChanged = true;
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _reportComment(Map<String, dynamic> comment) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Şikâyet nedeni'),
        children: [
          for (final option in const [
            'Spam',
            'Hakaret/Uygunsuz içerik',
            'Yanıltıcı bilgi',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, option),
              child: Text(option),
            ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    final commentId = comment['_id']?.toString();
    try {
      if (!_isSample && commentId != null && commentId.isNotEmpty) {
        await KariyerApi.report(
          targetType: 'comment',
          targetId: commentId,
          reason: reason,
          details: comment['text']?.toString() ?? '',
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Şikayetiniz alındı.')));
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.82,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.kartYuzey,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Yorumlar (${_comments.length})',
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context, _hasChanged),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? Center(
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.yaziIkincil),
                        ),
                      )
                    : _comments.isEmpty
                    ? Center(
                        child: Text(
                          'Henüz yorum yok. İlk yorumu sen yaz.',
                          style: TextStyle(color: AppColors.yaziIkincil),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _comments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final comment = _comments[index];
                          final user = _commentUser(comment);
                          final name =
                              user['fullName']?.toString() ??
                              user['username']?.toString() ??
                              'Kullanıcı';
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: AppColors.anaRenk.withOpacity(
                                  0.12,
                                ),
                                child: Text(
                                  name.isEmpty ? '?' : name[0].toUpperCase(),
                                  style: TextStyle(color: AppColors.anaRenk),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        color: AppColors.yaziAna,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      comment['text']?.toString() ?? '',
                                      style: TextStyle(
                                        color: AppColors.yaziIkincil,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                iconSize: 18,
                                onSelected: (action) {
                                  if (action == 'delete') {
                                    _deleteComment(comment);
                                  } else {
                                    _reportComment(comment);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (_isSample || _currentUserId != null)
                                    PopupMenuItem(
                                      value: _isOwnComment(comment)
                                          ? 'delete'
                                          : 'report',
                                      child: Text(
                                        _isOwnComment(comment)
                                            ? 'Yorumu Sil'
                                            : 'Şikâyet Et',
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  10,
                  8,
                  MediaQuery.viewInsetsOf(context).bottom + 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _submitComment(),
                        decoration: InputDecoration(
                          hintText: 'Yorumunu yaz...',
                          filled: true,
                          fillColor: AppColors.arkaPlan,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting ? null : _submitComment,
                      icon: Icon(Icons.send, color: AppColors.anaRenk),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
