import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'main.dart' show MeslekDetaySayfasi, meslekler;
import 'araclar_screen.dart';
import 'moderasyon_screen.dart';
import 'yorumlar_ve_begenmeler_screen.dart';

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
  String _selectedCategory = 'Tümü';
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPosts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final posts = await KariyerApi.posts();
      if (mounted) {
        setState(() {
          _posts = posts;
          _isLoading = false;
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final oldLiked = post['isLiked'] == true;
    try {
      final result = await KariyerApi.setPostLiked(
        post['_id'].toString(),
        liked: !oldLiked,
      );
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
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => YorumlarScreen(postId: id)),
    );
    try {
      final updated = await KariyerApi.post(id);
      if (mounted) {
        setState(() {
          post['comments'] = updated['comments'];
        });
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
    final query = _searchController.text.trim().toLowerCase();
    final visiblePosts = _posts.where((post) {
      final content = post['content']?.toString().toLowerCase() ?? '';
      final tags = (post['tags'] as List? ?? const []).map(
        (tag) => tag.toString().toLowerCase(),
      );
      final matchesSearch =
          query.isEmpty ||
          content.contains(query) ||
          tags.any((tag) => tag.contains(query));
      final matchesCategory =
          _selectedCategory == 'Tümü' ||
          tags.any((tag) => tag.contains(_selectedCategory.toLowerCase()));
      return matchesSearch && matchesCategory;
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
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Gönderi, geliştirici veya konu ara...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: AppColors.kartYuzey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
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
              final tags = post['tags'] as List? ?? const [];
              final likesCount =
                  post['likesCount'] as int? ??
                  (post['likes'] as List? ?? const []).length;
              final commentsCount =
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
                      if (tags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          tags.map((tag) => '#$tag').join(' '),
                          style: TextStyle(color: AppColors.anaRenk),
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
                            ),
                            label: Text('$likesCount'),
                          ),
                          TextButton.icon(
                            onPressed: () => _openComments(post),
                            icon: const Icon(Icons.comment_outlined),
                            label: Text('$commentsCount'),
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
  final _projectSearchController = TextEditingController();
  List<Map<String, dynamic>> _projects = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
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
      final projects = await KariyerApi.projects(search: search);
      if (!mounted) return;
      setState(() {
        _projects = projects;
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
                  final ownerMap = owner is Map<String, dynamic> ? owner : {};
                  final name = ownerMap['fullName']?.toString() ?? 'Kullanıcı';
                  final skills = project['techStack'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _projeKarti(
                      ad: name,
                      rol: ownerMap['title']?.toString() ?? '',
                      baslik: project['title']?.toString() ?? '',
                      aciklama: project['description']?.toString() ?? '',
                      etiketler: skills is List
                          ? skills.map((skill) => skill.toString()).toList()
                          : const [],
                      begeni: (project['likes'] as List?)?.length ?? 0,
                      yorum: (project['comments'] as List?)?.length ?? 0,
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final search = _searchController.text.trim().toLowerCase();
    final matches = meslekler.where(
      (role) =>
          search.isEmpty ||
          role.ad.toLowerCase().contains(search) ||
          role.aciklama.toLowerCase().contains(search),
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
                    '${meslek.aciklama} • ${meslek.yorum} yorum',
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.yaziIkincil,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MeslekDetaySayfasi(meslek: meslek),
                    ),
                  ),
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
  required String rol,
  required String baslik,
  required String aciklama,
  required List<String> etiketler,
  required int begeni,
  required int yorum,
  required Widget actions,
}) {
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
            CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.anaRenk.withOpacity(0.12),
              child: Text(
                ad.substring(0, 1),
                style: TextStyle(
                  color: AppColors.anaRenk,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ad,
                    style: TextStyle(
                      color: AppColors.yaziAna,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  actions,
                  Text(
                    rol,
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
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
                (e) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.anaRenk.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    e,
                    style: TextStyle(
                      color: AppColors.anaRenk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(Icons.favorite_border, size: 18, color: AppColors.yaziIkincil),
            const SizedBox(width: 4),
            Text(
              '$begeni',
              style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
            ),
            const SizedBox(width: 16),
            Icon(
              Icons.chat_bubble_outline,
              size: 18,
              color: AppColors.yaziIkincil,
            ),
            const SizedBox(width: 4),
            Text(
              '$yorum',
              style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
            ),
            const Spacer(),
            Icon(Icons.bookmark_border, size: 18, color: AppColors.yaziIkincil),
          ],
        ),
      ],
    ),
  );
}
