import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';

const _blue = Color(0xFF607CBC);
const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _line = Color(0xFFE2E8F0);
const _surface = Colors.white;

typedef _Json = Map<String, dynamic>;

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.careerBuilder,
    required this.codeBuilder,
  });

  final WidgetBuilder careerBuilder;
  final Widget Function(String roleName) codeBuilder;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  final _feedKey = GlobalKey<_FeedPageState>();
  final _profileKey = GlobalKey<_ProfilePageState>();
  bool _dark = false;
  bool _highContrast = false;
  String _colorBlindMode = 'none';

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _compose() async {
    final published = await Navigator.of(context).push<_Json>(
      MaterialPageRoute<_Json>(builder: (_) => const CreatePostPage()),
    );
    if (published == null || !mounted) return;
    setState(() => _tab = 0);
    _feedKey.currentState?.reload();
    _profileKey.currentState?.addPost(published);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Gönderin paylaşıldı.')));
  }

  @override
  Widget build(BuildContext context) {
    final accessibilitySeed = switch (_colorBlindMode) {
      'protanopia' || 'deuteranopia' => const Color(0xFF0072B2),
      'tritanopia' => const Color(0xFFD55E00),
      _ => _blue,
    };
    final brightness = _dark ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accessibilitySeed,
      brightness: brightness,
    );
    final accessibleColorScheme = _highContrast
        ? colorScheme.copyWith(
            primary: _dark ? Colors.white : Colors.black,
            onPrimary: _dark ? Colors.black : Colors.white,
            surface: _dark ? Colors.black : Colors.white,
            onSurface: _dark ? Colors.white : Colors.black,
            outline: _dark ? Colors.white : Colors.black,
          )
        : colorScheme;
    final theme = _dark
        ? ThemeData.dark(useMaterial3: true).copyWith(
            scaffoldBackgroundColor: _highContrast
                ? Colors.black
                : const Color(0xFF121212),
            colorScheme: accessibleColorScheme,
          )
        : ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: _highContrast
                ? Colors.white
                : const Color(0xFFF8FAFC),
            colorScheme: accessibleColorScheme,
          );
    final pages = <Widget>[
      FeedPage(key: _feedKey, onCompose: _compose),
      ExplorePage(onOpenCareer: () => setState(() => _tab = 2)),
      Builder(builder: widget.careerBuilder),
      ProjectsPage(),
      const MessagesPage(),
      ProfilePage(
        key: _profileKey,
        active: _tab == 5,
        onSettings: () => _push(
          SettingsPage(
            dark: _dark,
            highContrast: _highContrast,
            colorBlindMode: _colorBlindMode,
            onThemeChanged: (value) {
              setState(() => _dark = value);
            },
            onHighContrastChanged: (value) {
              setState(() => _highContrast = value);
            },
            onColorBlindModeChanged: (value) {
              setState(() => _colorBlindMode = value);
            },
          ),
        ),
      ),
    ];
    return Theme(
      data: theme,
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(index: _tab, children: pages),
        ),
          floatingActionButton: _tab == 0
            ? FloatingActionButton(
                onPressed: _compose,
                child: const Icon(Icons.add),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (value) {
            setState(() => _tab = value);
            if (value == 5) _profileKey.currentState?.reloadPosts();
          },
          height: 68,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Ana sayfa',
            ),
            NavigationDestination(icon: Icon(Icons.search), label: 'Keşfet'),
            NavigationDestination(
              icon: Icon(Icons.work_outline),
              label: 'Kariyer',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_open_outlined),
              label: 'Projeler',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Mesajlar',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.title,
    this.onSearch,
    this.onMessages,
    this.onNotifications,
    this.onSettings,
    this.trailing,
  });

  final String title;
  final VoidCallback? onSearch;
  final VoidCallback? onMessages;
  final VoidCallback? onNotifications;
  final VoidCallback? onSettings;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 5, 12, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        if (onSearch != null)
          IconButton(
            onPressed: onSearch,
            tooltip: 'Ara',
            icon: const Icon(Icons.search, color: _ink),
          ),
        if (onMessages != null)
          IconButton(
            onPressed: onMessages,
            tooltip: 'Mesajlar',
            icon: const Icon(Icons.chat_bubble_outline, color: _ink),
          ),
        if (onNotifications != null)
          IconButton(
            onPressed: onNotifications,
            tooltip: 'Bildirimler',
            icon: const Icon(Icons.notifications_none, color: _ink),
          ),
        if (onSettings != null)
          IconButton(
            onPressed: onSettings,
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined, color: _ink),
          ),
        ?trailing,
      ],
    ),
  );
}

class FeedPage extends StatefulWidget {
  const FeedPage({super.key, required this.onCompose});
  final VoidCallback onCompose;

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  late Future<List<_Json>> _future;
  final Set<String> _liked = {};
  final Map<String, int> _likeCounts = {};

  @override
  void initState() {
    super.initState();
    _future = KariyerApi.records('/api/posts');
  }

  void reload() => setState(() { _future = KariyerApi.records('/api/posts'); });

  Future<void> _refresh() async {
    final request = KariyerApi.records('/api/posts');
    setState(() { _future = request; });
    try {
      await request;
    } catch (_) {
      // The error state below gives the user a retry button.
    }
  }

  Future<void> _toggleLike(_Json post, int index) async {
    final postId = _string(post['_id'], '');
    if (postId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu gönderi sunucuya kaydedilmemiş.')),
      );
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Beğenmek için hesabına giriş yap.')),
      );
      return;
    }
    try {
      final token = await user.getIdToken();
      if (token == null) {
        throw const KariyerApiException('Oturum yenilenemedi.');
      }
      final result = await KariyerApi.togglePostLike(
        idToken: token,
        postId: postId,
      );
      if (!mounted) return;
      setState(() {
        if (result['liked'] == true) {
          _liked.add(_postId(post, index));
        } else {
          _liked.remove(_postId(post, index));
        }
        _likeCounts[postId] = (result['likesCount'] as num?)?.toInt() ?? 0;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Beğeni kaydedilemedi. Tekrar dene.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _PageHeader(
        title: 'BuildLab',
        onSearch: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ExplorePage()),
        ),
        onNotifications: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
        ),
      ),
      _SearchBox(
        hint: 'Proje ve geliştirici ara...',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ExplorePage()),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<_Json>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data ?? const <_Json>[];
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                children: [
                  if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 72, 18, 24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            size: 38,
                            color: _muted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Gönderiler yüklenemedi. İnternet bağlantını kontrol edip yeniden dene.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _muted),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: reload,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Yeniden dene'),
                          ),
                        ],
                      ),
                    )
                  else if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 72, 18, 24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.forum_outlined,
                            size: 38,
                            color: _muted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Henüz gönderi yok. İlk gönderiyi paylaşabilirsin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _muted),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: widget.onCompose,
                            icon: const Icon(Icons.add),
                            label: const Text('Gönderi oluştur'),
                          ),
                        ],
                      ),
                    ),
                  for (var i = 0; i < items.length; i++)
                    _PostCard(
                      post: items[i],
                      liked: _liked.contains(_postId(items[i], i)),
                      likeCount: _likeCounts[_string(items[i]['_id'], '')],
                      onLike: () => _toggleLike(items[i], i),
                      onOpen: () {
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => PostDetailPage(
                              post: items[i],
                              initialLiked: _liked.contains(
                                _postId(items[i], i),
                              ),
                              initialLikeCount:
                                  _likeCounts[_string(items[i]['_id'], '')],
                            ),
                          ),
                        ).whenComplete(() {
                          if (mounted) reload();
                        });
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.hint, required this.onTap});
  final String hint;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 1, 16, 8),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _line),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 20, color: _muted),
            const SizedBox(width: 10),
            Text(hint, style: const TextStyle(color: _muted, fontSize: 14)),
          ],
        ),
      ),
    ),
  );
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.liked,
    this.likeCount,
    required this.onLike,
    required this.onOpen,
  });
  final _Json post;
  final bool liked;
  final int? likeCount;
  final VoidCallback onLike;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final author = _asMap(post['author']);
    final name = _string(author['fullName'], 'Kullanıcı');
    final text = _string(post['content']);
    final imageUrl = _string(post['imageUrl'], '');
    final tags = (post['tags'] as List?)?.map((e) => '#$e').join(' ') ?? '';
    final likes = likeCount ?? (post['likes'] as List?)?.length ?? 0;
    final comments = (post['comments'] as List?)?.length ?? 0;
    return Card(
      color: _surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _string(author['_id']).isEmpty
                        ? null
                        : () => Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PublicProfilePage(
                                userId: _string(author['_id']),
                              ),
                            ),
                          ),
                    child: CircleAvatar(
                      radius: 21,
                      backgroundColor: const Color(0xFFE5ECF8),
                      child: Text(
                        name.isNotEmpty ? name[0] : 'A',
                        style: const TextStyle(color: _blue),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: _string(author['_id']).isEmpty
                          ? null
                          : () => Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => PublicProfilePage(
                                  userId: _string(author['_id']),
                                ),
                              ),
                            ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                          Text(
                            _string(author['role']),
                            style: const TextStyle(fontSize: 12, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _showOptions(context),
                    icon: const Icon(Icons.more_horiz, color: _muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                text,
                style: const TextStyle(color: _ink, fontSize: 14, height: 1.4),
              ),
              if (imageUrl.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    imageUrl,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 80,
                      child: Center(child: Text('Fotoğraf yüklenemedi.')),
                    ),
                  ),
                ),
              ],
              _PostAttachments(attachments: post['attachments']),
              const SizedBox(height: 8),
              Text(
                tags.isEmpty ? '#BuildLab' : tags,
                style: const TextStyle(color: _blue, fontSize: 13),
              ),
              const Divider(height: 20),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: onLike,
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      color: liked ? Colors.pink : _muted,
                      size: 19,
                    ),
                    label: Text(
                      '$likes',
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(
                      Icons.mode_comment_outlined,
                      color: _muted,
                      size: 18,
                    ),
                    label: Text(
                      '$comments',
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => _showShare(context),
                    icon: const Icon(
                      Icons.ios_share_outlined,
                      color: _muted,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostAttachments extends StatelessWidget {
  const _PostAttachments({required this.attachments});

  final dynamic attachments;

  @override
  Widget build(BuildContext context) {
    final files = (attachments as List?)?.whereType<Map>().toList() ?? const [];
    if (files.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          for (final file in files)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.description_outlined, color: _blue),
                title: Text(
                  file['name']?.toString() ?? 'Belge',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () async {
                  try {
                    await const MethodChannel('buildlab/files')
                        .invokeMethod<bool>('openUrl', {
                          'url': file['url']?.toString() ?? '',
                        });
                  } on PlatformException catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(error.message ?? 'Belge açılamadı.'),
                      ),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

void _showOptions(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  builder: (_) => SafeArea(
    child: Wrap(
      children: [
        ListTile(
          leading: const Icon(Icons.bookmark_border),
          title: const Text('Kaydet'),
          onTap: () => Navigator.pop(context),
        ),
        ListTile(
          leading: const Icon(Icons.flag_outlined),
          title: const Text('Bildir'),
          onTap: () => Navigator.pop(context),
        ),
      ],
    ),
  ),
);
void _showShare(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(
      const SnackBar(content: Text('Paylaşım bağlantısı kopyalandı.')),
    );

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key, this.onOpenCareer});
  final VoidCallback? onOpenCareer;
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _search = TextEditingController();
  String _topic = '';
  late Future<List<_Json>> _future;
  static const topics = [
    'Tümü',
    'Yazılım',
    'Yapay Zeka',
    'Siber Güvenlik',
    'Oyun Dev',
    'Mobil',
    'Veri Bilimi',
  ];
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<_Json>> _load() => KariyerApi.records(
    '/api/feed/explore?topic=${Uri.encodeQueryComponent(_topic)}&search=${Uri.encodeQueryComponent(_search.text)}',
  );
  void _filter(String value) {
    setState(() {
      _topic = value == 'Tümü' ? '' : value;
      _future = _load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Column(
    children: [
      _PageHeader(title: 'Keşfet'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: TextField(
          controller: _search,
          onSubmitted: (_) => setState(() { _future = _load(); }),
          decoration: InputDecoration(
            hintText: 'Teknoloji, alan veya kullanıcı ara...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              onPressed: () => setState(() { _future = _load(); }),
              icon: const Icon(Icons.arrow_forward),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _line),
            ),
          ),
        ),
      ),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final topic in topics)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(topic),
                  selected:
                      (_topic.isEmpty && topic == 'Tümü') || _topic == topic,
                  onSelected: (_) => _filter(topic),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'İlgi alanları',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: _ink,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: widget.onOpenCareer,
              icon: const Icon(Icons.work_outline, size: 17),
              label: const Text('Kariyerler'),
            ),
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder<List<_Json>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data ?? const <_Json>[];
            if (items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (snapshot.hasError)
                    Text(
                      'İçerikler sunucudan yüklenemedi. ${snapshot.error}',
                      style: const TextStyle(color: _muted),
                    ),
                  for (final t in topics.skip(1))
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.tag, color: _blue),
                        title: Text(t),
                        subtitle: const Text('Konuyu akışta ara'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _filter(t),
                      ),
                    ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 20),
              children: [
                for (var i = 0; i < items.length; i++)
                  _ExploreItem(item: items[i]),
              ],
            );
          },
        ),
      ),
    ],
    ),
  );
}

class _ExploreItem extends StatelessWidget {
  const _ExploreItem({required this.item});
  final _Json item;
  @override
  Widget build(BuildContext context) {
    final data = _asMap(item['item']).isEmpty ? item : _asMap(item['item']);
    final isPost = item['type'] == 'post' || data.containsKey('content');
    final author = _asMap(data['author']);
    final title = _string(data['title'] ?? data['content'], 'BuildLab içeriği');
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _line),
      ),
      child: ListTile(
        leading: Icon(
          isPost ? Icons.article_outlined : Icons.folder_open,
          color: _blue,
        ),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          isPost
              ? _string(_asMap(data['author'])['fullName'], 'Gönderi')
              : _string(data['description'], 'Proje'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: isPost && _string(author['_id']).isNotEmpty
            ? IconButton(
                tooltip: 'Profili görüntüle',
                icon: const Icon(Icons.account_circle_outlined, color: _blue),
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PublicProfilePage(userId: _string(author['_id'])),
                  ),
                ),
              )
            : null,
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _DetailSheet(
            title: title,
            description: _string(data['description'] ?? data['content'], ''),
            tags: data['tags'] ?? data['techStack'],
          ),
        ),
      ),
    );
  }
}

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({super.key, required this.userId});
  final String userId;
  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  late Future<_Json> _profile;
  bool _busy = false;
  final Set<String> _likedPosts = {};
  final Map<String, int> _likeCounts = {};
  @override
  void initState() {
    super.initState();
    _profile = _load();
  }

  Future<_Json> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const KariyerApiException('Profili görmek için giriş yap.');
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    final profile = await KariyerApi.userProfile(idToken: token, userId: widget.userId);
    if (profile['isSelf'] == true) return profile;
    // Match the username assigned by the server when the Firebase account is created.
    final emailPart = (user.email ?? '').split('@').first.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final prefix = emailPart.length > 18 ? emailPart.substring(0, 18) : emailPart;
    final uid = user.uid;
    final suffix = uid.length > 6 ? uid.substring(uid.length - 6) : uid;
    if (prefix.isNotEmpty && _string(profile['username']).toLowerCase() == '${prefix}_$suffix'.toLowerCase()) {
      return {...profile, 'isSelf': true};
    }
    try {
      final me = await KariyerApi.mySocial(idToken: token);
      if (_string(me['_id']) == widget.userId) {
        return {...profile, 'isSelf': true};
      }
    } on KariyerApiException {
      // Older servers may not have the social endpoint yet.
    }
    return profile;
  }

  Future<void> _follow(_Json profile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || profile['isSelf'] == true || _busy) return;
    final desired = profile['followed'] != true;
    setState(() => _busy = true);
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final result = await KariyerApi.toggleFollow(
        idToken: token,
        userId: widget.userId,
        followed: desired,
      );
      if (result['followed'] is! bool) {
        throw const KariyerApiException('Takip durumu sunucudan alınamadı.');
      }
      if (mounted) {
        setState(() {
          _profile = Future.value({
            ...profile,
            'followed': result['followed'],
            if (result['followersCount'] is num) 'followersCount': result['followersCount'],
          });
        });
        // Refresh the actual follower list as well as the count returned by the server.
        try {
          final refreshed = await KariyerApi.userProfile(idToken: token, userId: widget.userId);
          if (mounted) setState(() { _profile = Future.value(refreshed); });
        } on KariyerApiException {
          // Keep the confirmed count if refreshing the list fails.
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Takip hatası (${error.runtimeType})');
      debugPrintStack(stackTrace: stackTrace);
      // A request can finish on the server even if its response was lost.
      // Check the saved state before reporting failure.
      try {
        final token = await user.getIdToken();
        if (token != null) {
          final current = await KariyerApi.userProfile(idToken: token, userId: widget.userId);
          if (current['followed'] == desired) {
            if (mounted) setState(() { _profile = Future.value(current); });
            return;
          }
          if (mounted) setState(() { _profile = Future.value(current); });
        }
      } catch (_) {
        // Keep the original error when the saved state cannot be checked.
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : error is FirebaseException
                      ? 'Oturum doğrulanamadı (${error.code}). Çıkış yapıp yeniden giriş yap.'
                      : 'Takip işlemi tamamlanamadı (${error.runtimeType}).',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _message(_Json profile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final conversation = await KariyerApi.createConversation(
        idToken: token,
        userId: widget.userId,
      );
      final other = _asMap(conversation['otherUser']);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversationId: _string(conversation['_id']),
            name: _string(other['fullName'], 'Kullanıcı'),
          ),
        ),
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'Sohbet açılamadı.',
            ),
          ),
        );
    }
  }

  Future<void> _togglePostLike(_Json post) async {
    final postId = _string(post['_id']);
    final user = FirebaseAuth.instance.currentUser;
    if (postId.isEmpty || user == null) return;
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final result = await KariyerApi.togglePostLike(
        idToken: token,
        postId: postId,
      );
      if (!mounted) return;
      setState(() {
        if (result['liked'] == true) {
          _likedPosts.add(postId);
        } else {
          _likedPosts.remove(postId);
        }
        _likeCounts[postId] = (result['likesCount'] as num?)?.toInt() ?? 0;
      });
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'Beğeni kaydedilemedi.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: FutureBuilder<_Json>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() { _profile = _load(); }),
              icon: const Icon(Icons.refresh),
              label: const Text('Profil yüklenemedi. Yeniden dene.'),
            ),
          );
        final profile = snapshot.data ?? const <String, dynamic>{};
        final name = _string(profile['fullName'], 'Kullanıcı');
        final posts =
            (profile['posts'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .toList() ??
            const <_Json>[];
        final followed = profile['followed'] == true;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 46,
                backgroundImage: _string(profile['avatarUrl']).isEmpty
                    ? null
                    : NetworkImage(_string(profile['avatarUrl'])),
                child: _string(profile['avatarUrl']).isEmpty
                    ? Text(
                        name.characters.first.toUpperCase(),
                        style: const TextStyle(fontSize: 30),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            Text(
              '@${_string(profile['username'])}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted),
            ),
            Text(
              _string(profile['role']),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted),
            ),
            const SizedBox(height: 16),
            if (profile['isSelf'] != true) Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : () => _follow(profile),
                    child: Text(followed ? 'Takip ediliyor' : 'Takip et'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _message(profile),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Mesaj'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _SocialStat(label: 'Takipçi', people: profile['followers'] as List? ?? const [], count: (profile['followersCount'] as num?)?.toInt()),
                _SocialStat(label: 'Takip edilen', people: profile['following'] as List? ?? const []),
                _ProfileStat(label: 'Gönderi', value: '${posts.length}'),
              ],
            ),
            const SizedBox(height: 16),
            if (_string(profile['bio']).isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_string(profile['bio'])),
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'Paylaşımlar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            if (posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Henüz gönderi paylaşmamış.',
                    style: TextStyle(color: _muted),
                  ),
                ),
              ),
            for (final post in posts)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _PostCard(
                  post: post,
                  liked:
                      _likedPosts.contains(_string(post['_id'])) ||
                      (post['isLiked'] == true &&
                          !_likeCounts.containsKey(_string(post['_id']))),
                  likeCount: _likeCounts[_string(post['_id'])],
                  onLike: () => _togglePostLike(post),
                  onOpen: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PostDetailPage(
                        post: post,
                        initialLiked: post['isLiked'] == true,
                        initialLikeCount:
                            _likeCounts[_string(post['_id'])] ??
                            (post['likes'] as List?)?.length,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      Text(label, style: const TextStyle(color: _muted)),
    ],
  );
}

class _SocialStat extends StatelessWidget {
  const _SocialStat({required this.label, required this.people, this.count});
  final String label;
  final List people;
  final int? count;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
            Expanded(
              child: people.isEmpty
                  ? const Center(child: Text('Henüz kimse yok.'))
                  : ListView(
                      children: [
                        for (final entry in people)
                          if (entry is Map)
                            ListTile(
                              leading: CircleAvatar(child: Text(_string(entry['fullName'], '?').characters.first)),
                              title: Text(_string(entry['fullName'], 'Kullanıcı')),
                              subtitle: Text('@${_string(entry['username'])}'),
                              onTap: () {
                                final id = _string(entry['_id']);
                                if (id.isEmpty) return;
                                final navigator = Navigator.of(sheetContext);
                                navigator.pop();
                                navigator.push(MaterialPageRoute<void>(builder: (_) => PublicProfilePage(userId: id)));
                              },
                            ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
    child: _ProfileStat(label: label, value: '${count ?? people.length}'),
  );
}

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});
  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late Future<List<_Json>> _future;
  bool _savingProject = false;
  @override
  void initState() {
    super.initState();
    _future = KariyerApi.records('/api/projects');
  }

  Future<void> _newProject({String initialRepoUrl = ''}) async {
    final result = await showDialog<_Json>(
      context: context,
      builder: (_) => _ProjectForm(initialRepoUrl: initialRepoUrl),
    );
    if (!mounted || result == null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proje eklemek için önce giriş yap.')),
      );
      return;
    }
    setState(() => _savingProject = true);
    try {
      final token = await user.getIdToken();
      if (token == null) {
        throw const KariyerApiException('Oturum yenilenemedi.');
      }
      await KariyerApi.createProject(
        idToken: token,
        title: result['title'] as String,
        description: result['description'] as String,
        techStack: (result['techStack'] as List).cast<String>(),
        repoUrl: result['repoUrl'] as String,
        liveUrl: result['liveUrl'] as String,
      );
      if (!mounted) return;
      setState(() { _future = KariyerApi.records('/api/projects'); });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proje sunucuya kaydedildi.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Proje kaydedilemedi. Tekrar dene.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _savingProject = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(height: MediaQuery.sizeOf(context).height * .16),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
        child: OutlinedButton.icon(
          onPressed: _savingProject ? null : () => _newProject(),
          icon: const Icon(Icons.add),
          label: const Text('Yeni proje ekle...'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(30),
            foregroundColor: const Color(0xFF909090),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<_Json>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data ?? const <_Json>[];
            final projects = data.isEmpty ? _sampleProjects : data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 32, 14, 24),
              children: [
                if (snapshot.hasError)
                  Card(
                    color: const Color(0xFFFFF7ED),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sunucudaki projeler yüklenemedi. Örnek projeler gösteriliyor.',
                            style: TextStyle(color: _ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            snapshot.error.toString(),
                            style: const TextStyle(color: _muted, fontSize: 12),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => setState(
                                () => _future = KariyerApi.records(
                                  '/api/projects',
                                ),
                              ),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Yeniden dene'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (data.isEmpty)
                  const Text(
                    'Örnek projeler gösteriliyor.',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                for (final p in projects) _ProjectCard(project: p),
                const SizedBox(height: 4),
                Card(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: _line),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () async {
                      final repoUrl = await Navigator.push<String>(
                        context,
                        MaterialPageRoute<String>(
                          builder: (_) => const GithubConnectPage(),
                        ),
                      );
                      if (!mounted || repoUrl == null) return;
                      await _newProject(initialRepoUrl: repoUrl);
                    },
                    child: const SizedBox(
                      height: 80,
                      child: Row(
                        children: [
                          SizedBox(width: 12),
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: Color(0xFF414141),
                            child: Icon(
                              Icons.code,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                          SizedBox(width: 12),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GitHub projesi bağla',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'bağlantı adımı',
                                style: TextStyle(color: _muted, fontSize: 12),
                              ),
                            ],
                          ),
                          Spacer(),
                          Icon(Icons.chevron_right, color: _muted),
                          SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});
  final _Json project;
  @override
  Widget build(BuildContext context) {
    final owner = _asMap(project['owner']);
    final stack =
        (project['techStack'] as List?)
            ?.map((item) => item.toString())
            .toList() ??
        const ['Flutter', 'Firebase'];
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _DetailSheet(
            title: _string(project['title'], 'Proje'),
            description: _string(project['description']),
            tags: stack,
            repoUrl: _string(project['repoUrl']),
            liveUrl: _string(project['liveUrl']),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFFE5ECF8),
                    child: Icon(Icons.folder_open, color: _blue),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _string(
                            project['title'],
                            'StudyBuddy · Öğrenci çalışma uygulaması',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        Text(
                          _string(owner['fullName'], 'Nazlı Yılmaz'),
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.more_horiz, color: _muted),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _string(
                  project['description'],
                  'Flutter ve Firebase ile geliştirilen ortak çalışma uygulaması.',
                ),
                style: const TextStyle(color: _muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final skill in stack.take(4))
                    Chip(
                      label: Text(skill),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const Divider(),
              Row(
                children: [
                  IconButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Beğeni bu oturum için güncellendi.'),
                      ),
                    ),
                    icon: const Icon(Icons.favorite_border),
                  ),
                  const Text('12', style: TextStyle(color: _muted)),
                  const SizedBox(width: 12),
                  IconButton(
                    onPressed: () => _showComments(context, const []),
                    icon: const Icon(Icons.mode_comment_outlined),
                  ),
                  const Text('3', style: TextStyle(color: _muted)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const GithubConnectPage(),
                      ),
                    ),
                    child: const Text('GitHub'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectForm extends StatefulWidget {
  const _ProjectForm({this.initialRepoUrl = ''});
  final String initialRepoUrl;
  @override
  State<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<_ProjectForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _tech = TextEditingController();
  late final _repo = TextEditingController(text: widget.initialRepoUrl);
  final _live = TextEditingController();
  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _tech.dispose();
    _repo.dispose();
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Yeni proje'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Proje adı'),
          ),
          TextField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Açıklama'),
          ),
          TextField(
            controller: _tech,
            decoration: const InputDecoration(
              labelText: 'Teknolojiler (virgülle ayır)',
            ),
          ),
          TextField(
            controller: _repo,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'GitHub depo bağlantısı',
              hintText: 'https://github.com/...',
            ),
          ),
          TextField(
            controller: _live,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Canlı proje bağlantısı (isteğe bağlı)',
              hintText: 'https://...',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: () {
          if (_title.text.trim().isEmpty || _description.text.trim().isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Proje adı ve açıklaması boş bırakılamaz.'),
              ),
            );
            return;
          }
          for (final link in [_repo.text, _live.text]) {
            final value = link.trim();
            if (value.isEmpty) continue;
            final uri = Uri.tryParse(value);
            if (uri == null ||
                !uri.hasScheme ||
                !['http', 'https'].contains(uri.scheme)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Bağlantıları https:// ile başlayan tam adres olarak yaz.',
                  ),
                ),
              );
              return;
            }
          }
          Navigator.pop(context, {
            'title': _title.text.trim(),
            'description': _description.text.trim(),
            'techStack': _tech.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(),
            'repoUrl': _repo.text.trim(),
            'liveUrl': _live.text.trim(),
            '_local': true,
          });
        },
        child: const Text('Ekle'),
      ),
    ],
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.onSettings, this.active = false});
  final VoidCallback? onSettings;
  final bool active;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  User? _user;
  Future<_Json>? _social;
  String _bio = '';
  late Future<List<_Json>> _myPosts;
  final List<_Json> _recentLocalPosts = [];
  StreamSubscription<User?>? _authSubscription;
  Timer? _socialRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateSocialTimer();
    if (Firebase.apps.isNotEmpty) {
      _user = FirebaseAuth.instance.currentUser;
      _social = _loadSocial();
      _myPosts = _loadMyPosts();
      _authSubscription = FirebaseAuth.instance.userChanges().listen((user) {
        if (mounted)
          setState(() {
            _user = user;
            _social = _loadSocial();
            _myPosts = _loadMyPosts();
          });
      });
    } else {
      _myPosts = Future.value(const <_Json>[]);
    }
  }

  void _updateSocialTimer() {
    _socialRefreshTimer?.cancel();
    if (!widget.active) return;
    _socialRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        setState(() { _social = _loadSocial(); });
      }
    });
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _updateSocialTimer();
  }

  Future<_Json> _loadSocial() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return const {};
    return KariyerApi.mySocial(idToken: token);
  }

  Future<List<_Json>> _loadMyPosts() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const [];
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    try {
      final posts = await KariyerApi.myPosts(idToken: token);
      if (posts.isNotEmpty || _recentLocalPosts.isNotEmpty) {
        return _mergePosts(posts);
      }
    } on KariyerApiException catch (error) {
      if (!error.message.contains('(404)')) {
        if (_recentLocalPosts.isNotEmpty) return _mergePosts(const []);
        rethrow;
      }
    }

    // Older Render deployments may not yet have the dedicated profile route.
    // The public feed still contains the author's stable username and name.
    final emailPart = (user.email ?? '').split('@').first.toLowerCase();
    final normalizedEmail = emailPart.replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final displayName = (user.displayName ?? '').trim().toLowerCase();
    try {
      final feedPosts = await KariyerApi.records(
        '/api/posts',
        timeout: const Duration(seconds: 60),
      );
      final mine = feedPosts
          .where((post) {
            final author = _asMap(post['author']);
            final username = _string(author['username']).toLowerCase();
            final authorName = _string(author['fullName']).trim().toLowerCase();
            final sameUsername =
                normalizedEmail.isNotEmpty &&
                (username == normalizedEmail ||
                    username.startsWith('${normalizedEmail}_'));
            final sameName =
                displayName.isNotEmpty && authorName == displayName;
            return sameUsername || sameName;
          })
          .toList(growable: false);
      return _mergePosts(mine);
    } catch (_) {
      return _mergePosts(const []);
    }
  }

  List<_Json> _mergePosts(List<_Json> serverPosts) {
    final merged = <String, _Json>{};
    for (final post in [..._recentLocalPosts, ...serverPosts]) {
      final id = _string(post['_id']);
      if (id.isNotEmpty) merged.putIfAbsent(id, () => post);
    }
    return merged.values.toList(growable: false);
  }

  void addPost(_Json post) {
    final id = _string(post['_id']);
    if (id.isNotEmpty) {
      _recentLocalPosts.removeWhere((item) => _string(item['_id']) == id);
    }
    _recentLocalPosts.insert(0, post);
    if (mounted) setState(() { _myPosts = Future.value(_mergePosts(const [])); });
  }

  void reloadPosts() => setState(() {
    _myPosts = _loadMyPosts();
    if (Firebase.apps.isNotEmpty) _social = _loadSocial();
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && Firebase.apps.isNotEmpty) {
      setState(() { _social = _loadSocial(); });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socialRefreshTimer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final name = user?.displayName ?? user?.email?.split('@').first ?? 'Hesap';
    final accountLine = user?.email ?? 'Google veya GitHub hesabın';
    final avatarUrl = user?.photoURL;
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        _PageHeader(title: 'Profil', onSettings: widget.onSettings),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 46,
                backgroundColor: Color(0xFFE5ECF8),
                backgroundImage: avatarUrl == null
                    ? null
                    : NetworkImage(avatarUrl),
                child: avatarUrl == null
                    ? Text(
                        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: _blue,
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(accountLine, style: TextStyle(color: _muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: OutlinedButton(
            onPressed: () async {
              final value = await showDialog<String>(
                context: context,
                builder: (_) => _EditProfileDialog(initial: _bio),
              );
              if (!mounted || value == null) return;
              setState(() => _bio = value);
            },
            child: const Text('Profili düzenle'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 5, 22, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Hakkımda',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _bio.isEmpty ? 'Henüz bir açıklama eklenmemiş.' : _bio,
                style: const TextStyle(color: _muted, height: 1.45),
              ),
              const SizedBox(height: 12),
              const Text(
                'Henüz beceri eklenmemiş.',
                style: TextStyle(color: _muted),
              ),
            ],
          ),
        ),
        FutureBuilder<_Json>(
          future: _social,
          builder: (context, snapshot) {
            if (snapshot.hasError) return TextButton(onPressed: () => setState(() { _social = _loadSocial(); }), child: const Text('Takip bilgilerini yeniden yükle'));
            final social = snapshot.data ?? const <String, dynamic>{};
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _SocialStat(label: 'Takipçi', people: social['followers'] as List? ?? const []),
                _SocialStat(label: 'Takip edilen', people: social['following'] as List? ?? const []),
              ],
            );
          },
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Gönderiler',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() { _myPosts = _loadMyPosts(); }),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Yenile'),
              ),
            ],
          ),
        ),
        FutureBuilder<List<_Json>>(
          future: _myPosts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(22),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() { _myPosts = _loadMyPosts(); }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Gönderiler yüklenemedi. Yeniden dene.'),
                  ),
                ),
              );
            }
            final posts = snapshot.data ?? const <_Json>[];
            if (posts.isEmpty) {
              return const Padding(
                padding: EdgeInsets.fromLTRB(22, 28, 22, 40),
                child: Center(
                  child: Text(
                    'Henüz gönderi paylaşmadın.',
                    style: TextStyle(color: _muted),
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final post in posts)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _PostCard(
                      post: post,
                      liked: post['isLiked'] == true,
                      onLike: () =>
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PostDetailPage(
                                post: post,
                                initialLiked: post['isLiked'] == true,
                                initialLikeCount:
                                    (post['likes'] as List?)?.length,
                              ),
                            ),
                          ).then((_) {
                            if (mounted)
                              setState(() { _myPosts = _loadMyPosts(); });
                          }),
                      onOpen: () =>
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PostDetailPage(
                                post: post,
                                initialLiked: post['isLiked'] == true,
                                initialLikeCount:
                                    (post['likes'] as List?)?.length,
                              ),
                            ),
                          ).then((_) {
                            if (mounted)
                              setState(() { _myPosts = _loadMyPosts(); });
                          }),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.initial});
  final String initial;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Profili düzenle'),
    content: TextField(
      controller: _controller,
      maxLines: 5,
      decoration: const InputDecoration(labelText: 'Hakkımda'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('İptal'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Kaydet'),
      ),
    ],
  );
}

class PostDetailPage extends StatefulWidget {
  const PostDetailPage({
    super.key,
    required this.post,
    this.initialLiked = false,
    this.initialLikeCount,
  });
  final Map<String, dynamic> post;
  final bool initialLiked;
  final int? initialLikeCount;
  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  final _comment = TextEditingController();
  late final List<_Json> _comments;
  late bool _liked;
  late int _likeCount;
  bool _sendingComment = false;

  @override
  void initState() {
    super.initState();
    _liked = widget.initialLiked;
    _likeCount =
        widget.initialLikeCount ?? (widget.post['likes'] as List?)?.length ?? 0;
    final source = widget.post['comments'];
    _comments = source is List
        ? source
              .whereType<Map>()
              .map((comment) => Map<String, dynamic>.from(comment))
              .toList()
        : [];
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _toggleLike() async {
    final postId = _string(widget.post['_id'], '');
    final user = FirebaseAuth.instance.currentUser;
    if (postId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Örnek gönderilerde beğeni kaydedilmez.')),
      );
      return;
    }
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Beğenmek için hesabına giriş yap.')),
      );
      return;
    }
    try {
      final token = await user.getIdToken();
      if (token == null) {
        throw const KariyerApiException('Oturum yenilenemedi.');
      }
      final result = await KariyerApi.togglePostLike(
        idToken: token,
        postId: postId,
      );
      if (!mounted) return;
      setState(() {
        _liked = result['liked'] == true;
        _likeCount = (result['likesCount'] as num?)?.toInt() ?? _likeCount;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Beğeni kaydedilemedi. Tekrar dene.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    final postId = _string(widget.post['_id'], '');
    final user = FirebaseAuth.instance.currentUser;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Göndermeden önce bir yorum yaz.')),
      );
      return;
    }
    if (postId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Örnek gönderilere yorum kaydedilmez.')),
      );
      return;
    }
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yorum yapmak için hesabına giriş yap.')),
      );
      return;
    }
    setState(() => _sendingComment = true);
    try {
      final token = await user.getIdToken();
      if (token == null) {
        throw const KariyerApiException('Oturum yenilenemedi.');
      }
      final saved = await KariyerApi.addPostComment(
        idToken: token,
        postId: postId,
        text: text,
      );
      if (!mounted) return;
      setState(() {
        _comments.add(saved);
        _comment.clear();
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Yorum gönderilemedi. Tekrar dene.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final author = _asMap(widget.post['author']);
    final imageUrl = _string(widget.post['imageUrl'], '');
    return Scaffold(
      appBar: AppBar(title: const Text('Gönderi')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const CircleAvatar(child: Icon(Icons.person)),
                    const SizedBox(width: 10),
                    Text(
                      _string(author['fullName'], 'Nazlı Yılmaz'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _string(widget.post['content'], ''),
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
                if (imageUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox(
                        height: 90,
                        child: Center(child: Text('Fotoğraf yüklenemedi.')),
                      ),
                    ),
                  ),
                ],
                _PostAttachments(attachments: widget.post['attachments']),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final tag
                        in (widget.post['tags'] as List?) ?? const [])
                      Chip(label: Text('#$tag')),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: _toggleLike,
                      icon: Icon(
                        _liked ? Icons.favorite : Icons.favorite_border,
                        color: _liked ? Colors.pink : _muted,
                      ),
                    ),
                    Text('$_likeCount beğeni'),
                    const SizedBox(width: 18),
                    const Icon(Icons.mode_comment_outlined, color: _muted),
                    const SizedBox(width: 6),
                    Text('${_comments.length} yorum'),
                  ],
                ),
                const Divider(),
                for (final c in _comments)
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person, size: 17),
                    ),
                    title: Text(
                      _string(_asMap(c['user'])['fullName'], 'Kullanıcı'),
                    ),
                    subtitle: Text(_string(c['text'], '')),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      decoration: const InputDecoration(
                        hintText: 'Yorum yaz...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _sendingComment ? null : _sendComment,
                    icon: _sendingComment
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send, color: _blue),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});
  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  static const _fileChannel = MethodChannel('buildlab/files');
  final _controller = TextEditingController();
  XFile? _image;
  Uint8List? _imageBytes;
  final List<Map<String, dynamic>> _attachments = [];
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _image = picked;
        _imageBytes = bytes;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fotoğraf alınamadı. Tekrar dene.')),
      );
    }
  }

  Future<void> _pickDocuments() async {
    try {
      final files = await _fileChannel.invokeMethod<List<dynamic>>(
        'pickDocuments',
      );
      if (files == null || !mounted) return;
      final remaining = 5 - _attachments.length;
      final selected = files.take(remaining).whereType<Map>().map((file) {
        final name = file['name']?.toString() ?? 'belge';
        final mimeType =
            file['mimeType']?.toString() ?? 'application/octet-stream';
        final encoded = file['bytes']?.toString() ?? '';
        return <String, dynamic>{
          'name': name,
          'mimeType': mimeType,
          'bytes': base64Decode(encoded),
        };
      }).toList();
      if (selected.isEmpty) return;
      final tooLarge = selected.any(
        (file) => (file['bytes'] as Uint8List).length > 10 * 1024 * 1024,
      );
      if (tooLarge) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Her belge en fazla 10 MB olabilir.')),
        );
        return;
      }
      setState(() => _attachments.addAll(selected));
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Belge seçilemedi.')),
      );
    }
  }

  Future<void> _submitPost() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gönderi paylaşmak için önce giriş yap.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final token = await user.getIdToken();
      if (token == null) {
        throw const KariyerApiException('Oturum yenilenemedi.');
      }
      final post = await KariyerApi.createPost(
        idToken: token,
        content: _controller.text.trim(),
        imageBytes: _imageBytes,
        imageName: _image?.name,
        imageMimeType: _image == null ? null : _mimeTypeFor(_image!),
        attachments: _attachments,
      );
      if (mounted) Navigator.pop(context, post);
    } on KariyerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gönderi paylaşılamadı. Tekrar dene.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _mimeTypeFor(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return mime;
    final extension = file.name.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final displayName =
        user?.displayName ??
        user?.email?.split('@').first ??
        'BuildLab kullanıcısı';
    final canPost =
        _controller.text.trim().isNotEmpty ||
        _imageBytes != null ||
        _attachments.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gönderi oluştur'),
        actions: [
          TextButton(
            onPressed: _busy || !canPost ? null : _submitPost,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Gönder'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundImage: user?.photoURL == null
                      ? null
                      : NetworkImage(user!.photoURL!),
                  child: user?.photoURL == null
                      ? Text(displayName.substring(0, 1).toUpperCase())
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Chip(label: Text('Herkese açık')),
              ],
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: (_) => setState(() {}),
                maxLines: null,
                autofocus: true,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                autocorrect: true,
                enableSuggestions: true,
                decoration: const InputDecoration(
                  hintText: 'Gönderi oluşturmak için bir şeyler yazınız..',
                  border: InputBorder.none,
                ),
              ),
            ),
            if (_imageBytes != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        _imageBytes!,
                        width: double.infinity,
                        height: 150,
                        fit: BoxFit.cover,
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => setState(() {
                        _image = null;
                        _imageBytes = null;
                      }),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            if (_attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (var index = 0; index < _attachments.length; index++)
                      InputChip(
                        avatar: const Icon(
                          Icons.insert_drive_file_outlined,
                          size: 18,
                        ),
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            _attachments[index]['name'].toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        onDeleted: _busy
                            ? null
                            : () =>
                                  setState(() => _attachments.removeAt(index)),
                      ),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                IconButton(
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  tooltip: 'Galeriden fotoğraf seç',
                  icon: const Icon(Icons.photo_outlined),
                ),
                IconButton(
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  tooltip: 'Kamerayla fotoğraf çek',
                  icon: const Icon(Icons.camera_alt_outlined),
                ),
                IconButton(
                  onPressed: _busy || _attachments.length >= 5
                      ? null
                      : _pickDocuments,
                  tooltip: 'Belge ekle',
                  icon: const Icon(Icons.attach_file),
                ),
                const Expanded(
                  child: Text(
                    'Fotoğraf veya belge ekle',
                    style: TextStyle(color: _muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _search = TextEditingController();
  late Future<List<_Json>> _conversations;

  @override
  void initState() {
    super.initState();
    _conversations = _loadConversations();
  }

  Future<List<_Json>> _loadConversations() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const KariyerApiException('Mesajlar için hesabına giriş yap.');
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    return KariyerApi.conversations(idToken: token);
  }

  Future<void> _startConversation() async {
    final recipient = await showDialog<_Json>(
      context: context,
      builder: (_) => const _NewConversationDialog(),
    );
    if (recipient == null || !mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final conversation = await KariyerApi.createConversation(
        idToken: token,
        userId: _string(recipient['_id']),
      );
      if (!mounted) return;
      final other = _asMap(conversation['otherUser']);
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversationId: _string(conversation['_id']),
            name: _string(other['fullName'], 'Kullanıcı'),
          ),
        ),
      );
      if (mounted) setState(() { _conversations = _loadConversations(); });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Sohbet açılamadı.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Mesajlar',
          trailing: IconButton(
            tooltip: 'Yeni mesaj',
            onPressed: _startConversation,
            icon: const Icon(Icons.edit_square, color: _ink),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: SizedBox(
            height: 42,
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Mesajlarda ara...',
                prefixIcon: const Icon(Icons.search, size: 21),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Aramayı temizle',
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _blue),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<_Json>>(
            future: _conversations,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() { _conversations = _loadConversations(); }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Mesajlar alınamadı. Yeniden dene.'),
                  ),
                );
              }
              final query = _search.text.trim().toLowerCase();
              final conversations = (snapshot.data ?? const <_Json>[]).where((
                entry,
              ) {
                final person = _asMap(entry['otherUser']);
                return _string(person['fullName'])
                        .toLowerCase()
                        .contains(query) ||
                    _string(entry['lastMessage']).toLowerCase().contains(query);
              }).toList();
              if (conversations.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        query.isEmpty
                            ? 'Henüz sohbetin yok.'
                            : 'Bu aramayla eşleşen sohbet yok.',
                      ),
                      if (query.isEmpty)
                        TextButton.icon(
                          onPressed: _startConversation,
                          icon: const Icon(Icons.add),
                          label: const Text('Birine mesaj gönder'),
                        ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: conversations.length,
                separatorBuilder: (context, index) => const Divider(
                  height: 1,
                  indent: 74,
                  endIndent: 0,
                  color: Color(0xFFB8B8B8),
                ),
                itemBuilder: (context, index) {
                  final conversation = conversations[index];
                  final person = _asMap(conversation['otherUser']);
                  final name = _string(person['fullName'], 'Kullanıcı');
                  return InkWell(
                    onTap: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ChatPage(
                            conversationId: _string(conversation['_id']),
                            name: name,
                          ),
                        ),
                      ).whenComplete(() {
                        if (mounted)
                          setState(() { _conversations = _loadConversations(); });
                      });
                    },
                    child: SizedBox(
                      height: 80,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
                        child: Row(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                const CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Color(0xFF64748B),
                                  foregroundColor: Colors.white,
                                  child: Icon(Icons.person, size: 30),
                                ),
                                Positioned(
                                  right: -1,
                                  bottom: 0,
                                  child: Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .scaffoldBackgroundColor,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _string(
                                      conversation['lastMessage'],
                                      'Henüz mesaj yok',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: _muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _timeAgo(conversation['lastMessageAt']),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _NewConversationDialog extends StatefulWidget {
  const _NewConversationDialog();

  @override
  State<_NewConversationDialog> createState() => _NewConversationDialogState();
}

class _NewConversationDialogState extends State<_NewConversationDialog> {
  final _query = TextEditingController();
  List<_Json> _users = const [];
  bool _loading = false;
  String? _error;

  Future<void> _searchUsers() async {
    final query = _query.text.trim();
    if (query.length < 2) {
      setState(() => _error = 'En az iki harf yazıp ara.');
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _error = 'Önce hesabına giriş yap.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final users = await KariyerApi.searchUsers(idToken: token, query: query);
      if (mounted) setState(() => _users = users);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is KariyerApiException
            ? error.message
            : 'Kullanıcılar aranamadı.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Yeni mesaj'),
    content: SizedBox(
      width: 420,
      height: 360,
      child: Column(
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchUsers(),
            decoration: InputDecoration(
              hintText: 'İsim veya kullanıcı adı ara',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: _loading ? null : _searchUsers,
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!, textAlign: TextAlign.center))
                : _users.isEmpty
                ? const Center(
                    child: Text('Bir kullanıcı bulmak için arama yap.'),
                  )
                : ListView.builder(
                    itemCount: _users.length,
                    itemBuilder: (context, index) {
                      final user = _users[index];
                      final name = _string(user['fullName'], 'Kullanıcı');
                      return ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(name),
                        subtitle: Text('@${_string(user['username'])}'),
                        onTap: () => Navigator.pop(context, user),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Kapat'),
      ),
    ],
  );
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.conversationId, required this.name});
  final String conversationId;
  final String name;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  late Future<List<_Json>> _messages;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages = _loadMessages();
  }

  Future<List<_Json>> _loadMessages() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const KariyerApiException('Mesajlar için hesabına giriş yap.');
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    return KariyerApi.conversationMessages(
      idToken: token,
      conversationId: widget.conversationId,
    );
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _sending = true);
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      await KariyerApi.sendMessage(
        idToken: token,
        conversationId: widget.conversationId,
        text: text,
      );
      if (!mounted) return;
      _controller.clear();
      setState(() { _messages = _loadMessages(); });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Mesaj gönderilemedi.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: Column(
      children: [
        Expanded(
          child: FutureBuilder<List<_Json>>(
            future: _messages,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError)
                return Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() { _messages = _loadMessages(); }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Mesajlar yüklenemedi. Yeniden dene.'),
                  ),
                );
              final messages = snapshot.data ?? const <_Json>[];
              if (messages.isEmpty)
                return const Center(
                  child: Text('Bu sohbette henüz mesaj yok.'),
                );
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final message in messages)
                    Align(
                      alignment: message['isMine'] == true
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .76,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 9),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: message['isMine'] == true
                                ? _blue
                                : const Color(0xFFE8EEF9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _string(message['text']),
                            style: TextStyle(
                              color: message['isMine'] == true
                                  ? Colors.white
                                  : _ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(hintText: 'Mesaj yaz...'),
                ),
              ),
              IconButton(
                onPressed: _sending ? null : _sendMessage,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send, color: _blue),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<_Json>> _notifications = _load();

  Future<List<_Json>> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const KariyerApiException('Bildirimleri görmek için giriş yap.');
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    return KariyerApi.notifications(idToken: token);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bildirimler')),
    body: FutureBuilder<List<_Json>>(
      future: _notifications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() { _notifications = _load(); }),
              icon: const Icon(Icons.refresh),
              label: const Text('Bildirimler alınamadı. Yeniden dene.'),
            ),
          );
        }
        final entries = snapshot.data ?? const <_Json>[];
        if (entries.isEmpty)
          return const Center(child: Text('Henüz bildirimin yok.'));
        return RefreshIndicator(
          onRefresh: () async {
            final next = _load();
            setState(() { _notifications = next; });
            try {
              await next;
            } catch (_) {}
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const Divider(indent: 72),
            itemBuilder: (context, index) {
              final item = entries[index];
              final actor = _asMap(item['actor']);
              final post = _asMap(item['post']);
              final who = _string(actor['fullName'], 'Bir kullanıcı');
              final type = _string(item['type']);
              final text = type == 'like'
                  ? 'gönderini beğendi'
                  : type == 'comment'
                  ? 'gönderine yorum yaptı'
                  : type == 'follow'
                  ? 'seni takip etmeye başladı'
                  : 'sana mesaj gönderdi';
              return ListTile(
                leading: CircleAvatar(
                  child: Icon(
                    type == 'like'
                        ? Icons.favorite
                        : type == 'message'
                        ? Icons.chat_bubble
                        : Icons.mode_comment,
                    color: type == 'like' ? Colors.pink : _blue,
                  ),
                ),
                title: Text('$who $text'),
                subtitle: Text(
                  _string(post['content']).isEmpty
                      ? _timeAgo(item['createdAt'])
                      : '${_string(post['content'])} · ${_timeAgo(item['createdAt'])}',
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.dark,
    required this.highContrast,
    required this.colorBlindMode,
    required this.onThemeChanged,
    required this.onHighContrastChanged,
    required this.onColorBlindModeChanged,
  });
  final bool dark;
  final bool highContrast;
  final String colorBlindMode;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<bool> onHighContrastChanged;
  final ValueChanged<String> onColorBlindModeChanged;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _dark = widget.dark;
  late bool _highContrast = widget.highContrast;
  late String _colorBlindMode = widget.colorBlindMode;

  void _setTheme(bool value) {
    setState(() => _dark = value);
    widget.onThemeChanged(value);
  }

  void _setHighContrast(bool value) {
    setState(() => _highContrast = value);
    widget.onHighContrastChanged(value);
  }

  void _setColorBlindMode(String value) {
    setState(() => _colorBlindMode = value);
    widget.onColorBlindModeChanged(value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ayarlar')),
    body: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const _SectionLabel('HESAP'),
        _SettingsTile(
          icon: Icons.person_outline,
          title: 'Hesap Ayarları',
          subtitle: 'Hesap bilgilerini görüntüle',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const AccountSettingsPage(),
            ),
          ),
        ),
        _SettingsTile(
          icon: Icons.lock_outline,
          title: 'Güvenlik ve Şifre',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const PasswordResetPage()),
          ),
        ),
        const _SectionLabel('ERİŞİLEBİLİRLİK'),
        _SettingsTile(
          icon: Icons.accessibility_new,
          title: 'Erişilebilirlik',
          subtitle: 'Tema, kontrast ve renk seçenekleri',
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => AccessibilitySettingsPage(
                dark: _dark,
                highContrast: _highContrast,
                colorBlindMode: _colorBlindMode,
                onThemeChanged: _setTheme,
                onHighContrastChanged: _setHighContrast,
                onColorBlindModeChanged: _setColorBlindMode,
              ),
            ),
          ),
        ),
        const _SectionLabel('TERCİHLER'),
        _SettingsTile(
          icon: Icons.notifications_outlined,
          title: 'Bildirimler',
          subtitle: 'Beğeni, yorum ve mesaj bildirimleri',
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const NotificationPreferencesPage(),
            ),
          ),
        ),
        _SettingsTile(
          icon: Icons.privacy_tip_outlined,
          title: 'Gizlilik',
          subtitle: 'Profil görünürlüğü ve mesaj izinleri',
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const PrivacySettingsPage(),
            ),
          ),
        ),
        const _SectionLabel('DİĞER'),
        _SettingsTile(
          icon: Icons.help_outline,
          title: 'Yardım ve Destek',
          onTap: () =>
              _showInfo(context, 'Destek bağlantısı henüz tanımlanmamış.'),
        ),
      ],
    ),
  );
}

class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final providers =
        user?.providerData
            .map(
              (item) => switch (item.providerId) {
                'google.com' => 'Google',
                'github.com' => 'GitHub',
                'password' => 'E-posta ve şifre',
                _ => item.providerId,
              },
            )
            .toSet()
            .join(', ') ??
        'Bağlı hesap yok';
    return Scaffold(
      appBar: AppBar(title: const Text('Hesap Ayarları')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const _SectionLabel('HESAP BİLGİLERİ'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline, color: _blue),
                  title: const Text('Ad'),
                  subtitle: Text(user?.displayName ?? 'Ad bilgisi yok'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.email_outlined, color: _blue),
                  title: const Text('E-posta'),
                  subtitle: Text(user?.email ?? 'E-posta bağlı değil'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.link, color: _blue),
                  title: const Text('Bağlı giriş yöntemleri'),
                  subtitle: Text(providers),
                ),
              ],
            ),
          ),
          const _SectionLabel('GÜVENLİK'),
          _SettingsTile(
            icon: Icons.lock_outline,
            title: 'Güvenlik ve Şifre',
            subtitle: 'Şifre kurtarma seçenekleri',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PasswordResetPage(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: user == null
                ? null
                : () async {
                    await FirebaseAuth.instance.signOut();
                    if (context.mounted)
                      Navigator.of(context).popUntil((route) => route.isFirst);
                  },
            icon: const Icon(Icons.logout),
            label: const Text('Hesaptan çıkış yap'),
          ),
        ],
      ),
    );
  }
}

class NotificationPreferencesPage extends StatefulWidget {
  const NotificationPreferencesPage({super.key});
  @override
  State<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState
    extends State<NotificationPreferencesPage> {
  bool _likes = true, _comments = true, _messages = true;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bildirimler')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Hangi etkinlikler için bildirim alacağını seç.',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          value: _likes,
          onChanged: (value) => setState(() => _likes = value),
          secondary: const Icon(Icons.favorite_outline),
          title: const Text('Beğeniler'),
        ),
        SwitchListTile(
          value: _comments,
          onChanged: (value) => setState(() => _comments = value),
          secondary: const Icon(Icons.mode_comment_outlined),
          title: const Text('Yorumlar'),
        ),
        SwitchListTile(
          value: _messages,
          onChanged: (value) => setState(() { _messages = value; }),
          secondary: const Icon(Icons.chat_bubble_outline),
          title: const Text('Mesajlar'),
        ),
      ],
    ),
  );
}

class PrivacySettingsPage extends StatefulWidget {
  const PrivacySettingsPage({super.key});
  @override
  State<PrivacySettingsPage> createState() => _PrivacySettingsPageState();
}

class _PrivacySettingsPageState extends State<PrivacySettingsPage> {
  bool _publicProfile = true, _allowMessages = true;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gizlilik')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Profilini ve sana kimlerin ulaşabileceğini yönet.',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          value: _publicProfile,
          onChanged: (value) => setState(() => _publicProfile = value),
          secondary: const Icon(Icons.public),
          title: const Text('Herkese açık profil'),
          subtitle: const Text('Profilin diğer kullanıcılarca görülebilir.'),
        ),
        SwitchListTile(
          value: _allowMessages,
          onChanged: (value) => setState(() => _allowMessages = value),
          secondary: const Icon(Icons.mark_chat_unread_outlined),
          title: const Text('Mesaj isteği al'),
          subtitle: const Text('Diğer kullanıcılar sohbet başlatabilir.'),
        ),
      ],
    ),
  );
}

class AccessibilitySettingsPage extends StatefulWidget {
  const AccessibilitySettingsPage({
    super.key,
    required this.dark,
    required this.highContrast,
    required this.colorBlindMode,
    required this.onThemeChanged,
    required this.onHighContrastChanged,
    required this.onColorBlindModeChanged,
  });

  final bool dark;
  final bool highContrast;
  final String colorBlindMode;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<bool> onHighContrastChanged;
  final ValueChanged<String> onColorBlindModeChanged;

  @override
  State<AccessibilitySettingsPage> createState() =>
      _AccessibilitySettingsPageState();
}

class _AccessibilitySettingsPageState extends State<AccessibilitySettingsPage> {
  late bool _dark = widget.dark;
  late bool _highContrast = widget.highContrast;
  late String _colorBlindMode = widget.colorBlindMode;

  void _setTheme(bool dark) {
    setState(() => _dark = dark);
    widget.onThemeChanged(dark);
  }

  void _toggleHighContrast() {
    final value = !_highContrast;
    setState(() => _highContrast = value);
    widget.onHighContrastChanged(value);
  }

  void _setColorBlindMode(String mode) {
    final value = _colorBlindMode == mode ? 'none' : mode;
    setState(() => _colorBlindMode = value);
    widget.onColorBlindModeChanged(value);
  }

  Widget _option({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final contrast = _highContrast;
    final outline = contrast
        ? (_dark ? Colors.white : Colors.black)
        : const Color(0xFF909090);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? scheme.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? scheme.primary : outline,
                    width: selected ? 2 : 1,
                  ),
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Container(
                  height: 31,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    border: Border.all(color: outline),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: scheme.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Erişilebilirlik')),
    body: ListView(
      padding: const EdgeInsets.only(top: 21, bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 14),
          child: Text(
            'Görünüm',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        _option(
          label: 'Açık Tema',
          selected: !_dark,
          onTap: () => _setTheme(false),
        ),
        const SizedBox(height: 17),
        _option(
          label: 'Koyu Tema',
          selected: _dark,
          onTap: () => _setTheme(true),
        ),
        const SizedBox(height: 14),
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 4, 24, 14),
          child: Text(
            'Renk ve kontrast',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        _option(
          label: 'Yüksek Kontrast',
          selected: _highContrast,
          onTap: _toggleHighContrast,
        ),
        const SizedBox(height: 17),
        _option(
          label: 'Deuteranopia için optimize edilmiş',
          selected: _colorBlindMode == 'deuteranopia',
          onTap: () => _setColorBlindMode('deuteranopia'),
        ),
        const SizedBox(height: 17),
        _option(
          label: 'Tritanopia için optimize edilmiş',
          selected: _colorBlindMode == 'tritanopia',
          onTap: () => _setColorBlindMode('tritanopia'),
        ),
        const SizedBox(height: 17),
        _option(
          label: 'Protanopia için optimize edilmiş',
          selected: _colorBlindMode == 'protanopia',
          onTap: () => _setColorBlindMode('protanopia'),
        ),
      ],
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(5, 18, 5, 6),
    child: Text(
      text,
      style: const TextStyle(
        color: _muted,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    child: ListTile(
      leading: Icon(icon, color: _blue),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _registrationPassword = false;
  bool _busy = false;
  static Future<void>? _googleSignInInitialization;

  Future<UserCredential> _googleCredential() async {
    final firebaseAuth = FirebaseAuth.instance;
    final currentUser = firebaseAuth.currentUser;
    if (kIsWeb) {
      final provider = GoogleAuthProvider();
      return currentUser == null
          ? firebaseAuth.signInWithPopup(provider)
          : currentUser.linkWithPopup(provider);
    }

    _googleSignInInitialization ??= GoogleSignIn.instance.initialize();
    await _googleSignInInitialization;
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google kimlik doğrulama bilgisi alınamadı.');
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return currentUser == null
        ? firebaseAuth.signInWithCredential(credential)
        : currentUser.linkWithCredential(credential);
  }

  Future<UserCredential> _githubCredential() {
    final provider = GithubAuthProvider();
    final currentUser = FirebaseAuth.instance.currentUser;
    if (kIsWeb) {
      return currentUser == null
          ? FirebaseAuth.instance.signInWithPopup(provider)
          : currentUser.linkWithPopup(provider);
    }
    return currentUser == null
        ? FirebaseAuth.instance.signInWithProvider(provider)
        : currentUser.linkWithProvider(provider);
  }

  Future<UserCredential> _appleCredential() {
    final auth = FirebaseAuth.instance;
    final provider = OAuthProvider('apple.com');
    final user = auth.currentUser;
    if (kIsWeb) {
      return user == null ? auth.signInWithPopup(provider) : user.linkWithPopup(provider);
    }
    return user == null ? auth.signInWithProvider(provider) : user.linkWithProvider(provider);
  }

  Future<UserCredential> _emailCredential() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (_creating) {
      final result = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (result.user?.displayName == null && email.contains('@')) {
        await result.user?.updateDisplayName(email.split('@').first);
      }
      return result;
    }
    return FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> _runProviderSignIn(
    Future<UserCredential> Function() signIn,
  ) async {
    setState(() => _busy = true);
    final isLinking = FirebaseAuth.instance.currentUser != null;
    try {
      final result = await signIn();
      if (!mounted) return;
      final accountName = result.user?.displayName ?? result.user?.email;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isLinking
                ? 'Hesap başarıyla bağlandı.'
                : accountName == null
                ? 'Giriş başarılı.'
                : '$accountName ile giriş yapıldı.',
          ),
        ),
      );
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'account-exists-with-different-credential' =>
          'Bu e-posta başka bir giriş yöntemiyle kullanılıyor.',
        'operation-not-allowed' =>
          'Bu giriş yöntemi Firebase’de henüz etkin değil.',
        'provider-already-linked' => 'Bu hesap zaten bağlı.',
        'weak-password' => 'Şifre en az 6 karakter olmalı.',
        'invalid-credential' => 'E-posta veya şifre doğru değil.',
        'email-already-in-use' =>
          'Bu e-posta ile zaten hesap var; giriş yapmayı dene.',
        'network-request-failed' =>
          'İnternet bağlantını kontrol edip tekrar dene.',
        _ =>
          error.message ??
              'Giriş tamamlanamadı. Ayarları kontrol edip tekrar dene.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Giriş tamamlanamadı. Firebase ayarlarını kontrol edip tekrar dene.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  static const _authBackground = Color(0xFFEBEFF3);
  static const _authPrimary = Color(0xFF1E3A8A);
  static const _authBorder = Color(0xFFCBD5E1);

  void _continueRegistration() {
    final email = _email.text.trim();
    if (!email.contains('@') || !email.split('@').last.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçerli bir e-posta adresi yaz.')),
      );
      return;
    }
    setState(() { _registrationPassword = true; });
  }

  void _switchMode() {
    setState(() {
      _creating = !_creating;
      _registrationPassword = false;
    });
  }

  Widget _authField({required bool password}) => TextField(
    controller: password ? _password : _email,
    obscureText: password,
    keyboardType: password ? TextInputType.visiblePassword : TextInputType.emailAddress,
    textInputAction: password ? TextInputAction.done : TextInputAction.next,
    decoration: InputDecoration(
      hintText: password ? '**********' : 'email@domain.com',
      hintStyle: const TextStyle(color: _muted, fontSize: 14),
      prefixIcon: _creating && !_registrationPassword ? null
          : Icon(password ? Icons.lock_outline : Icons.mail_outline, size: 20, color: _muted),
      filled: true,
      fillColor: const Color(0xFFFAFBFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _authBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _authBorder)),
    ),
  );

  Widget _authButton({required String label, required VoidCallback? onPressed, bool arrow = false}) =>
    FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: _authPrimary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: _busy ? null : onPressed,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          if (arrow) Align(alignment: Alignment.centerRight, child: SvgPicture.asset('assets/auth/arrow.svg', width: 18, height: 18)),
        ],
      ),
    );

  Widget _providerButton(String label, String asset, VoidCallback action) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: _ink,
      side: const BorderSide(color: _authBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: _busy ? null : action,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SvgPicture.asset(asset, width: 20, height: 20),
        const SizedBox(width: 10),
        Flexible(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
      ],
    ),
  );

  Widget _authCard(Widget child) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFFFAFBFC),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: _authBorder),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final emailStep = _creating && !_registrationPassword;
    return Scaffold(
      backgroundColor: _authBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, emailStep ? 58 : 44, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (emailStep) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          border: Border.all(color: _authBorder),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          SvgPicture.asset('assets/auth/lock.svg', width: 14, height: 14),
                          const SizedBox(width: 6),
                          const Text('Güvenlik', style: TextStyle(color: _authPrimary, fontSize: 12, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Hesap oluştur', style: TextStyle(color: _ink, fontSize: 32, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    const Text('Uygulamaya kaydolmak için e-posta adresinizi girin', style: TextStyle(color: _muted, fontSize: 14, height: 1.55)),
                    const SizedBox(height: 24),
                    _authCard(Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _authField(password: false),
                        const SizedBox(height: 12),
                        _authButton(label: 'Devam et', onPressed: _continueRegistration),
                        const SizedBox(height: 16),
                        const Row(children: [
                          Expanded(child: Divider(color: _authBorder)),
                          Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('ya da', style: TextStyle(color: _muted))),
                          Expanded(child: Divider(color: _authBorder)),
                        ]),
                        const SizedBox(height: 16),
                        _providerButton('Google ile devam et', 'assets/auth/google.svg', () => _runProviderSignIn(_googleCredential)),
                        const SizedBox(height: 12),
                        _providerButton('Apple ile devam et', 'assets/auth/apple.svg', () => _runProviderSignIn(_appleCredential)),
                      ],
                    )),
                    const SizedBox(height: 24),
                    const Text('Devam et butonuna tıklayarak Hizmet Şartlarımızı ve Gizlilik Politikamızı kabul etmiş olursunuz.',
                      style: TextStyle(color: _muted, fontSize: 13, height: 1.5)),
                    TextButton(onPressed: _switchMode, child: const Text('Hesabın var mı? Giriş yap')),
                  ] else ...[
                    Center(
                      child: SizedBox(
                        width: 236, height: 88,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.circle, size: 6, color: _authPrimary),
                          const SizedBox(width: 4),
                          const SizedBox(width: 32, child: Divider(color: _authBorder)),
                          const SizedBox(width: 14),
                          Container(
                            width: 60, height: 60,
                            decoration: BoxDecoration(
                              color: const Color(0xFF64748B),
                              borderRadius: BorderRadius.circular(17),
                              boxShadow: const [BoxShadow(color: Color(0x290F172A), blurRadius: 6, offset: Offset(0, 5))],
                            ),
                            child: Center(child: SvgPicture.asset('assets/auth/terminal.svg', width: 28, height: 28)),
                          ),
                          const SizedBox(width: 14),
                          const SizedBox(width: 32, child: Divider(color: _authBorder)),
                          const SizedBox(width: 4),
                          const Icon(Icons.circle, size: 6, color: _authPrimary),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(_creating ? 'Şifre oluşturun' : 'Hesabınıza giriş yapın',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _ink, fontSize: 27, fontWeight: FontWeight.w700, letterSpacing: -0.85)),
                    const SizedBox(height: 6),
                    Text(_creating ? 'Hesabınızı tamamlamak için şifrenizi girin' : 'Devam etmek için şifrenizi girin',
                      textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 14)),
                    const SizedBox(height: 30),
                    _authCard(Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _authField(password: false),
                        const SizedBox(height: 12),
                        _authField(password: true),
                        if (!_creating)
                          Align(alignment: Alignment.centerRight, child: TextButton(
                            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PasswordResetPage())),
                            child: const Text('Şifremi unuttum', style: TextStyle(color: _authPrimary, fontWeight: FontWeight.w600)),
                          )),
                        const Divider(color: _authBorder),
                        const SizedBox(height: 12),
                        _authButton(label: _creating ? 'Hesap oluştur' : 'Giriş yap',
                          onPressed: () => _runProviderSignIn(_emailCredential), arrow: true),
                      ],
                    )),
                    const SizedBox(height: 36),
                    Center(child: OutlinedButton(
                      onPressed: _switchMode,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _authBorder),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      ),
                      child: Text(_creating ? 'Giriş yap' : 'Hesabınız yok mu? Kayıt olun',
                        style: const TextStyle(color: _authPrimary, fontWeight: FontWeight.w600)),
                    )),
                    if (!_creating) ...[
                      const SizedBox(height: 12),
                      Wrap(alignment: WrapAlignment.center, children: [
                        TextButton(onPressed: _busy ? null : () => _runProviderSignIn(_googleCredential), child: const Text('Google ile devam et')),
                        TextButton(onPressed: _busy ? null : () => _runProviderSignIn(_githubCredential), child: const Text('GitHub ile devam et')),
                      ]),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key});
  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  String? _verificationId;
  ConfirmationResult? _webConfirmation;
  bool _codeSent = false;
  bool _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phone = _phone.text.trim();
    if (phone.isEmpty || !phone.startsWith('+')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Telefon numaranı ülke koduyla yaz. Örnek: +905xxxxxxxxx',
          ),
        ),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final auth = FirebaseAuth.instance;
      if (kIsWeb) {
        _webConfirmation = await auth.signInWithPhoneNumber(phone);
        _codeSent = true;
      } else {
        await auth.verifyPhoneNumber(
          phoneNumber: phone,
          verificationCompleted: (credential) {
            _showPhoneRecoveryError(
              'Otomatik doğrulama desteklenmedi. SMS kodunu girerek devam et.',
            );
          },
          verificationFailed: (error) {
            _showPhoneRecoveryError(
              error.code == 'invalid-phone-number'
                  ? 'Telefon numarası geçersiz. Ülke koduyla tekrar yaz.'
                  : 'SMS gönderilemedi. Firebase telefon doğrulamasını kontrol et.',
            );
          },
          codeSent: (verificationId, _) {
            if (!mounted) return;
            setState(() {
              _verificationId = verificationId;
              _codeSent = true;
            });
          },
          codeAutoRetrievalTimeout: (verificationId) {
            if (mounted) setState(() => _verificationId = verificationId);
          },
        );
      }
      if (mounted && _codeSent) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('SMS kodu gönderildi.')));
      }
    } on FirebaseAuthException catch (error) {
      _showPhoneRecoveryError(
        error.code == 'too-many-requests'
            ? 'Çok fazla kod istendi. Biraz bekleyip tekrar dene.'
            : 'SMS gönderilemedi. Telefon numaranı ve Firebase ayarlarını kontrol et.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showPhoneRecoveryError(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _verifyCodeAndUpdatePassword() async {
    if (_code.text.trim().isEmpty || _newPassword.text.length < 6) {
      _showPhoneRecoveryError(
        'SMS kodunu yaz ve en az 6 karakterli yeni bir şifre belirle.',
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final credential = kIsWeb
          ? await _webConfirmation!.confirm(_code.text.trim())
          : await FirebaseAuth.instance.signInWithCredential(
              PhoneAuthProvider.credential(
                verificationId: _verificationId!,
                smsCode: _code.text.trim(),
              ),
            );
      final user = credential.user;
      final hasPasswordAccount =
          user?.providerData.any((p) => p.providerId == 'password') ?? false;
      if (user == null || !hasPasswordAccount) {
        await FirebaseAuth.instance.signOut();
        throw FirebaseAuthException(code: 'phone-not-linked');
      }
      await user.updatePassword(_newPassword.text);
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Şifren değiştirildi. Yeni şifrenle giriş yapabilirsin.',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (error) {
      _showPhoneRecoveryError(
        error.code == 'phone-not-linked'
            ? 'Bu telefon mevcut e-posta/şifre hesabına bağlı değil. Hesap ayarlarından önce telefonunu doğrulamalısın.'
            : error.code == 'invalid-verification-code'
            ? 'SMS kodu yanlış veya süresi dolmuş.'
            : 'Şifre değiştirilemedi. Kodu ve hesap bağlantısını kontrol et.',
      );
      if (FirebaseAuth.instance.currentUser != null)
        await FirebaseAuth.instance.signOut();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEBEFF3),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 98, 24, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFC),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0F8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SvgPicture.asset('assets/auth/reset-lock.svg', width: 18, height: 18),
                      const SizedBox(width: 8),
                      const Icon(Icons.circle, size: 6, color: Color(0xFF1E3A8A)),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Şifrenizi mi unuttunuz?', style: TextStyle(
                  color: _ink, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.8,
                )),
                const SizedBox(height: 6),
                Text(
                  _codeSent ? 'SMS kodunu ve yeni şifreni gir.' : 'Hesabına bağlı telefon numaranı gir.',
                  style: const TextStyle(color: _muted, fontSize: 14),
                ),
                const SizedBox(height: 24),
                if (!_codeSent)
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: '+90 5xx xxx xx xx',
                      prefixIcon: const Icon(Icons.phone_outlined, color: _muted, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                if (_codeSent) ...[
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'SMS kodu',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPassword,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'Yeni şifre',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _sending ? null : (_codeSent ? _verifyCodeAndUpdatePassword : _sendCode),
                  child: Stack(alignment: Alignment.center, children: [
                    Text(_sending ? 'Bekle...' : _codeSent ? 'Şifreyi değiştir' : 'SMS kodu gönder'),
                    Align(alignment: Alignment.centerRight, child: SvgPicture.asset('assets/auth/forward.svg', width: 16, height: 16)),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              shape: const StadiumBorder(),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SvgPicture.asset('assets/auth/back.svg', width: 16, height: 16),
              const SizedBox(width: 8),
              const Text('Giriş ekranına dön', style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.w600)),
            ]),
          )),
        ],
      ),
    ),
  );
}

class GithubConnectPage extends StatefulWidget {
  const GithubConnectPage({super.key});
  @override
  State<GithubConnectPage> createState() => _GithubConnectPageState();
}

class _GithubConnectPageState extends State<GithubConnectPage> {
  final _url = TextEditingController();
  final _project = TextEditingController();
  bool _githubMode = true;
  bool _connecting = false;

  Future<void> _connect() async {
    final enteredUrl = _url.text.trim().isNotEmpty
        ? _url.text.trim()
        : _project.text.trim();
    final uri = Uri.tryParse(enteredUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.toLowerCase() != 'github.com' ||
        uri.pathSegments.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Geçerli bir GitHub depo bağlantısı yaz: github.com/kullanıcı/proje',
          ),
        ),
      );
      return;
    }

    setState(() => _connecting = true);
    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser;
      final provider = GithubAuthProvider();
      final alreadyLinked =
          user?.providerData.any((item) => item.providerId == 'github.com') ??
          false;
      if (!_githubMode) {
        if (!mounted) return;
        Navigator.pop(context, uri.toString());
        return;
      }
      if (alreadyLinked) {
        if (!mounted) return;
        Navigator.pop(context, uri.toString());
        return;
      }
      if (kIsWeb) {
        if (user == null) {
          await auth.signInWithPopup(provider);
        } else {
          await user.linkWithPopup(provider);
        }
      } else if (user == null) {
        await auth.signInWithProvider(provider);
      } else {
        await user.linkWithProvider(provider);
      }
      if (!mounted) return;
      Navigator.pop(context, uri.toString());
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'operation-not-allowed' =>
          'GitHub girişi Firebase ayarlarında etkin değil.',
        'provider-already-linked' => 'GitHub hesabın zaten bağlı.',
        'account-exists-with-different-credential' => 'Bu GitHub hesabının e-postası başka bir giriş yönteminde kullanılıyor.',
        _ => error.message ?? 'GitHub bağlantısı kurulamadı.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('GitHub bağlantısı kurulamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _project.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FAFC),
    appBar: AppBar(
      backgroundColor: const Color(0xFFF8FAFC),
      title: const Text(
        'GitHub Projeni Bağla',
        style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(24, 42, 24, 24),
      children: [
        Container(
          height: 294,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF909090)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TextField(
                  controller: _project,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    hintText: 'Proje içeriğine başlayınız',
                    border: InputBorder.none,
                  ),
                ),
              ),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('GitHub'),
                    selected: _githubMode,
                    onSelected: (_) => setState(() => _githubMode = true),
                  ),
                  const SizedBox(width: 10),
                  ChoiceChip(
                    label: const Text('Proje'),
                    selected: !_githubMode,
                    onSelected: (_) => setState(() => _githubMode = false),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 34,
                child: TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'https://github.com/kullanıcı/proje',
                    contentPadding: EdgeInsets.symmetric(horizontal: 10),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: _connecting ? null : _connect,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.black,
              side: const BorderSide(color: Color(0xFF909090)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            child: _connecting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _githubMode ? 'GitHub ile devam et' : 'Projeyi ekle',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    ),
  );
}

class _DetailSheet extends StatelessWidget {
  const _DetailSheet({
    required this.title,
    required this.description,
    this.tags,
    this.repoUrl = '',
    this.liveUrl = '',
  });
  final String title;
  final String description;
  final dynamic tags;
  final String repoUrl;
  final String liveUrl;

  Future<void> _openLink(BuildContext context, String url) async {
    try {
      await const MethodChannel('buildlab/files')
          .invokeMethod<bool>('openUrl', {'url': url});
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Bağlantı açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description.isEmpty ? 'Açıklama henüz eklenmemiş.' : description,
              style: const TextStyle(color: _muted, height: 1.45),
            ),
            if (tags is List && (tags as List).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Wrap(
                  spacing: 7,
                  children: [
                    for (final tag in tags as List)
                      Chip(label: Text(tag.toString())),
                  ],
                ),
              ),
            if (repoUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: OutlinedButton.icon(
                  onPressed: () => _openLink(context, repoUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('GitHub deposu'),
                ),
              ),
            if (liveUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  onPressed: () => _openLink(context, liveUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Canlı projeyi aç'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showComments(BuildContext context, List<dynamic> comments) =>
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Yorumlar')),
            if (comments.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Henüz yorum yok.'),
              ),
          ],
        ),
      ),
    );
void _showInfo(BuildContext context, String message) => showDialog<void>(
  context: context,
  builder: (_) => AlertDialog(
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Tamam'),
      ),
    ],
  ),
);
_Json _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};
String _string(dynamic value, [String fallback = '']) =>
    value == null || value.toString().trim().isEmpty
    ? fallback
    : value.toString();
String _timeAgo(dynamic value) {
  final date = DateTime.tryParse(_string(value))?.toLocal();
  if (date == null) return '';
  final elapsed = DateTime.now().difference(date);
  if (elapsed.inSeconds < 60) return 'Şimdi';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} dk önce';
  if (elapsed.inHours < 24) return '${elapsed.inHours} sa önce';
  return '${elapsed.inDays} gün önce';
}

String _postId(_Json post, int index) =>
    _string(post['_id'] ?? post['id'], 'post-$index');

const _sampleProjects = <_Json>[
  {
    'title': 'StudyBuddy · Öğrenci çalışma uygulaması',
    'description':
        'Flutter ve Firebase ile geliştirilen ortak çalışma uygulaması.',
    'techStack': ['Flutter', 'Firebase'],
    'repoUrl': 'https://github.com/',
  },
  {
    'title': 'Mini API · REST API örnek projesi',
    'description': 'Java ve Spring Boot ile basit görev yönetim servisi.',
    'techStack': ['Java', 'Spring Boot'],
    'repoUrl': 'https://github.com/',
  },
];
