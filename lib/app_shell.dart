import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderBox;
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'design_system.dart';

part 'profile_views.dart';
part 'content_views.dart';
part 'post_workflows.dart';

const _blue = labBlue;
const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _line = Color(0xFFE2E8F0);
const _surface = Colors.white;

typedef _Json = Map<String, dynamic>;

class _HashtagLinks extends StatelessWidget {
  const _HashtagLinks({required this.tags});
  final List tags;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final raw in tags)
        if (raw.toString().replaceAll('#', '').trim().isNotEmpty)
          InkWell(
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: SafeArea(child: ExplorePage(
                showBack: true, initialTag: raw.toString().replaceAll('#', '').trim(),
              ))),
            )),
            child: Text('#${raw.toString().replaceAll('#', '').trim()}',
              style: const TextStyle(color: labBlue, fontSize: 14)),
          ),
    ],
  );
}

String? _devicePushToken;
String? _webPushKey;
bool get _supportsDevicePush => kIsWeb || defaultTargetPlatform == TargetPlatform.android;

Future<String?> _loadWebPushKey() async {
  if (_webPushKey != null) return _webPushKey;
  final response = await http.get(Uri.base.resolve('/push-config.json'));
  if (response.statusCode != 200) return null;
  final config = jsonDecode(response.body) as Map<String, dynamic>;
  _webPushKey = config['vapidKey'] as String?;
  return _webPushKey;
}

Future<String?> _getPushToken() => FirebaseMessaging.instance.getToken(
  vapidKey: kIsWeb ? _webPushKey : null,
);

Future<void> _signOutWithPush() async {
  final token = _devicePushToken;
  final user = FirebaseAuth.instance.currentUser;
  if (_supportsDevicePush && token != null && user != null) {
    try {
      final idToken = await user.getIdToken();
      if (idToken != null) await KariyerApi.removePushToken(idToken: idToken, token: token);
    } catch (_) { /* Sign-out must still work offline. */ }
  }
  _devicePushToken = null;
  await FirebaseAuth.instance.signOut();
}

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
  bool _dark = labThemeController.dark;
  bool _highContrast = labThemeController.contrast;
  String _colorBlindMode = labThemeController.mode;
  StreamSubscription<String>? _pushTokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundPush, _openedPush;
  Timer? _pushRetry;

  @override
  void initState() {
    super.initState();
    if (_supportsDevicePush) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kIsWeb) {
        _resumeBrowserPush();
      } else {
        _startPush();
      }
    });
  }

  Future<void> _resumeBrowserPush() async {
    try {
      final key = await _loadWebPushKey();
      if (!mounted || key == null || key.isEmpty) return;
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (mounted && settings.authorizationStatus == AuthorizationStatus.authorized) {
        await _startPush();
      }
    } catch (_) {}
  }

  Future<void> _registerPush(String token) async {
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null || !mounted) return;
      await KariyerApi.registerPushToken(idToken: idToken, token: token);
      _devicePushToken = token;
      _pushRetry?.cancel();
    } catch (_) {
      _schedulePushRetry();
    }
  }

  void _schedulePushRetry() {
    if (!mounted) return;
    _pushRetry?.cancel();
    _pushRetry = Timer(const Duration(seconds: 30), () async {
      if (!mounted || FirebaseAuth.instance.currentUser == null) return;
      try {
        final token = await _getPushToken();
        if (token != null) await _registerPush(token);
        else _schedulePushRetry();
      } catch (_) { _schedulePushRetry(); }
    });
  }

  Future<void> _startPush() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (!mounted || permission.authorizationStatus == AuthorizationStatus.denied) return;
      _pushTokenSubscription = messaging.onTokenRefresh.listen((token) async {
        try { await _registerPush(token); } catch (_) {}
      });
      _foregroundPush = FirebaseMessaging.onMessage.listen((message) {
        if (!mounted || message.data['type'] != 'message') return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${message.data['senderName'] ?? 'Karina'} sana mesaj gönderdi.'),
          action: SnackBarAction(label: 'Mesajlar', onPressed: () { if (mounted) _selectTab(4); }),
        ));
      });
      _openedPush = FirebaseMessaging.onMessageOpenedApp.listen(_openPush);
      final token = await _getPushToken();
      if (token != null) await _registerPush(token);
      final initial = await messaging.getInitialMessage();
      if (initial != null) _openPush(initial);
    } catch (_) {
      // In-app unread indicators remain available if device push is unavailable.
      _schedulePushRetry();
    }
  }

  void _openPush(RemoteMessage message) {
    if (!mounted || message.data['type'] != 'message') return;
    _selectTab(4);
    final id = message.data['conversationId'];
    if (id != null && id.isNotEmpty) {
      Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => ChatPage(conversationId: id, name: message.data['senderName'] ?? 'Karina'),
      ));
    }
  }

  @override
  void dispose() {
    _pushRetry?.cancel();
    _pushTokenSubscription?.cancel();
    _foregroundPush?.cancel();
    _openedPush?.cancel();
    super.dispose();
  }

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

  void _selectTab(int value) {
    setState(() => _tab = value);
    if (value == 5) _profileKey.currentState?.reloadPosts();
  }

  @override
  Widget build(BuildContext context) {
    final accessibilitySeed = switch (_colorBlindMode) {
      'protanopia' || 'deuteranopia' => const Color(0xFF0072B2),
      'tritanopia' => const Color(0xFFD55E00),
      _ => _blue,
    };
    final theme = labTheme(
      brightness: _dark ? Brightness.dark : Brightness.light,
      seed: accessibilitySeed,
      highContrast: _highContrast,
    );
    final pages = <Widget>[
      FeedPage(key: _feedKey, onCompose: _compose),
      ExplorePage(onOpenCareer: () => setState(() => _tab = 3)),
      const ProjectsPage(),
      Builder(builder: widget.careerBuilder),
      MessagesPage(active: _tab == 4),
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
              labThemeController.update(dark: value);
            },
            onHighContrastChanged: (value) {
              setState(() => _highContrast = value);
              labThemeController.update(contrast: value);
            },
            onColorBlindModeChanged: (value) {
              setState(() => _colorBlindMode = value);
              labThemeController.update(mode: value);
            },
          ),
        ),
      ),
    ];
    return Theme(
      data: theme,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = kIsWeb && constraints.maxWidth >= 900;
          final showDetails = desktop && constraints.maxWidth >= 1200;
          final content = IndexedStack(index: _tab, children: pages);
          return Scaffold(
            body: SafeArea(
              child: desktop
                  ? Row(
                      children: [
                        _WebNavigation(selected: _tab, onSelected: _selectTab),
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 780),
                              child: content,
                            ),
                          ),
                        ),
                        if (showDetails)
                          _WebCommunityPanel(
                            onCompose: _compose,
                            onExplore: () => _selectTab(1),
                            onCareer: () => _selectTab(3),
                          ),
                      ],
                    )
                  : content,
            ),
            bottomNavigationBar: desktop
                ? null
                : _LabNavigation(selected: _tab, onSelected: _selectTab),
          );
        },
      ),
    );
  }
}

class _WebNavigation extends StatelessWidget {
  const _WebNavigation({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 224,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.outline)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 28),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/auth/karina_logo.png', width: 32, height: 32),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Karina',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < _LabNavigation.labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: ListTile(
                  selected: selected == i,
                  selectedTileColor: colors.primary.withValues(alpha: .12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: i == 4
                      ? _MessageNavIcon(active: selected == i, color: selected == i ? colors.primary : colors.onSurface)
                      : Icon(_LabNavigation.icons[i], color: selected == i ? colors.primary : colors.onSurface),
                  title: Text(
                    _LabNavigation.labels[i],
                    style: TextStyle(
                      fontWeight: selected == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected == i ? colors.primary : colors.onSurface,
                    ),
                  ),
                  onTap: () => onSelected(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WebCommunityPanel extends StatelessWidget {
  const _WebCommunityPanel({
    required this.onCompose,
    required this.onExplore,
    required this.onCareer,
  });
  final VoidCallback onCompose;
  final VoidCallback onExplore;
  final VoidCallback onCareer;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 270,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 24, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: onCompose,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Gönderi oluştur'),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Karina topluluğu',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Projeleri keşfet, geliştiricilerle bağlantı kur.',
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: onExplore,
                      icon: const Icon(Icons.explore_outlined),
                      label: const Text('Keşfet'),
                    ),
                    TextButton.icon(
                      onPressed: onCareer,
                      icon: const Icon(Icons.work_outline),
                      label: const Text('Kariyer alanları'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabNavigation extends StatelessWidget {
  const _LabNavigation({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;
  static const labels = [
    'Ana Sayfa',
    'Keşfet',
    'Projeler',
    'Kariyer',
    'Mesajlar',
    'Profil',
  ];
  static const icons = [
    Icons.home_outlined,
    Icons.explore_outlined,
    Icons.folder_open_outlined,
    Icons.work_outline,
    Icons.chat_bubble_outline,
    Icons.person_outline,
  ];
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelected(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 42,
                          height: 24,
                          decoration: BoxDecoration(
                            color: selected == i
                                ? colors.primary.withValues(alpha: .12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: i == 4
                              ? _MessageNavIcon(active: selected == i, color: selected == i ? colors.primary : labMuted)
                              : Icon(icons[i], size: 18, color: selected == i ? colors.primary : labMuted),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: selected == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected == i
                                ? colors.primary
                                : colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageNavIcon extends StatefulWidget {
  const _MessageNavIcon({required this.active, required this.color});
  final bool active;
  final Color color;
  @override
  State<_MessageNavIcon> createState() => _MessageNavIconState();
}

class _MessageNavIconState extends State<_MessageNavIcon> with WidgetsBindingObserver {
  Timer? _timer;
  int _count = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh());
    _refresh();
  }

  Future<void> _refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (_loading || user == null || !mounted) return;
    _loading = true;
    try {
      final token = await user.getIdToken();
      if (token == null) return;
      final conversations = await KariyerApi.conversations(idToken: token);
      final count = conversations.fold<int>(0, (sum, item) => sum + ((item['unreadCount'] as num?)?.toInt() ?? 0));
      if (mounted && count != _count) setState(() => _count = count);
    } catch (_) {
      // Keep the last count until the connection returns.
    } finally {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant _MessageNavIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _start();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: _count > 0,
    label: Text(_count > 99 ? '99+' : '+$_count', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700)),
    offset: const Offset(10, -6),
    child: Icon(Icons.chat_bubble_outline, size: 18, color: widget.color,
      semanticLabel: _count > 0 ? 'Mesajlar, $_count okunmamış mesaj' : 'Mesajlar'),
  );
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
  Widget build(BuildContext context) => LabHeader(
    title: title,
    actions: [
      if (onSearch != null)
        LabIconBox(icon: Icons.search, onTap: onSearch, tooltip: 'Ara'),
      if (onMessages != null)
        LabIconBox(
          icon: Icons.chat_bubble_outline,
          onTap: onMessages,
          tooltip: 'Mesajlar',
        ),
      if (onNotifications != null)
        _UnreadNotificationIcon(onTap: onNotifications!),
      if (onSettings != null)
        LabIconBox(
          icon: Icons.settings_outlined,
          onTap: onSettings,
          tooltip: 'Ayarlar',
        ),
      if (trailing != null) trailing!,
    ],
  );
}

class _UnreadNotificationIcon extends StatefulWidget {
  const _UnreadNotificationIcon({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_UnreadNotificationIcon> createState() => _UnreadNotificationIconState();
}

class _UnreadNotificationIconState extends State<_UnreadNotificationIcon>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _unread = false, _loading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }
  void _start() {
    _timer?.cancel();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _refresh());
  }
  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return;
      final items = await KariyerApi.notifications(idToken: token);
      final unread = items.any((n) => n['readAt'] == null);
      if (mounted && unread != _unread) setState(() => _unread = unread);
    } catch (_) {
      // Keep the last known state while offline.
    } finally {
      _loading = false;
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _start();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) _timer?.cancel();
  }
  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: _unread,
    child: LabIconBox(icon: Icons.notifications_none, onTap: () {
      widget.onTap();
      _refresh();
    }, tooltip: 'Bildirimler'),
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

  bool _isLiked(_Json post, int index) =>
      _likeCounts.containsKey(_string(post['_id']))
      ? _liked.contains(_postId(post, index))
      : post['isLiked'] == true;

  @override
  void initState() {
    super.initState();
    _future = _visibleRecords('/api/posts');
  }

  void reload() => setState(() {
    _future = _visibleRecords('/api/posts');
  });

  Future<void> _refresh() async {
    final request = _visibleRecords('/api/posts');
    setState(() {
      _future = request;
    });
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
        title: 'Ana Sayfa',
        trailing: LabIconBox(
          icon: Icons.add,
          onTap: widget.onCompose,
          tooltip: 'Gönderi oluştur',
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
          MaterialPageRoute<void>(
            builder: (_) => const ExplorePage(showBack: true),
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
                      liked: _isLiked(items[i], i),
                      likeCount: _likeCounts[_string(items[i]['_id'], '')],
                      onLike: () => _toggleLike(items[i], i),
                      onOpen: () {
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => PostDetailPage(
                              post: items[i],
                              initialLiked: _isLiked(items[i], i),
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
    final tags = post['tags'] as List? ?? const [];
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
                    child: LabAvatar(
                      name: name,
                      url: _string(author['avatarUrl']),
                      radius: 21,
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
                    onPressed: () => _showPostActions(context, post),
                    icon: const Icon(Icons.more_horiz, color: _muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                text,
                style: const TextStyle(color: _ink, fontSize: 14, height: 1.4),
              ),
              if (imageUrl.isNotEmpty ||
                  (post['imageUrls'] as List? ?? []).isNotEmpty) ...[
                const SizedBox(height: 10),
                _PostImages(post: post),
              ],
              _PostAttachments(attachments: post['attachments']),
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                _HashtagLinks(tags: tags),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  IconButton(
                    onPressed: onLike,
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      color: liked ? Colors.pink : _muted,
                      size: 19,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _openPostLikers(context, _string(post['_id'])),
                    child: Text(likes.toString()),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _openPostComments(context, _string(post['_id'])),
                    icon: const Icon(
                      Icons.mode_comment_outlined,
                      color: _muted,
                      size: 18,
                    ),
                    label: Text(
                      comments.toString(),
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Metni kopyala',
                    onPressed: () => _copyPost(context, post),
                    icon: const Icon(
                      Icons.copy_outlined,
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
                    await const MethodChannel('karina/files')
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

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key, this.onOpenCareer, this.showBack = false, this.initialTag});
  final String? initialTag;
  final bool showBack;
  final VoidCallback? onOpenCareer;
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _search = TextEditingController();
  Timer? _searchTimer;
  String? _tag;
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
    _tag = widget.initialTag;
    if (_tag != null) _search.text = '#${_tag!}';
    _future = _load();
  }

  Future<List<_Json>> _load() async {
    final query = _search.text.trim();
    final content = _visibleRecords(_tag == null
        ? '/api/feed/explore?search=${Uri.encodeQueryComponent(query)}'
        : '/api/feed/explore?tag=${Uri.encodeQueryComponent(_tag!)}');
    Future<List<_Json>> people() async {
      if (query.isEmpty || _tag != null) return [];
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return [];
      final users = await KariyerApi.searchUsers(idToken: token, query: query);
      return users.map((user) => <String, dynamic>{'type': 'user', 'item': user}).toList();
    }
    final results = await Future.wait([content, people()]);
    return [...results[1], ...results[0]];
  }
  void _filter(String value) {
    setState(() {
      _topic = value == 'Tümü' ? '' : value;
      _future = _load();
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Column(
      children: [
        LabHeader(
          title: 'Keşfet',
          onBack: widget.showBack ? () => Navigator.maybePop(context) : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) {
              _tag = null;
              _searchTimer?.cancel();
              _searchTimer = Timer(const Duration(milliseconds: 350), () {
                if (mounted) setState(() => _future = _load());
              });
            },
            onSubmitted: (_) => setState(() {
              _future = _load();
            }),
            decoration: InputDecoration(
              hintText: 'Proje, geliştirici veya konu ara...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: () => setState(() {
                  _future = _load();
                }),
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final topic in const [
                'Tümü',
                'Kişiler',
                'Projeler',
                'İpuçları',
                'Açık Kaynak',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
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
        Expanded(
          child: FutureBuilder<List<_Json>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError)
                return Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _future = _load();
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('İçerikler yüklenemedi. Yeniden dene.'),
                  ),
                );
              final items = (snapshot.data ?? const <_Json>[]).where((entry) {
                final data = _asMap(entry['item']);
                final post = entry['type'] == 'post';
                final person = entry['type'] == 'user';
                if (_topic == 'Kişiler') return person;
                if (person) return _topic.isEmpty;
                if (_topic == 'Projeler') return !post;
                if (_topic == 'İpuçları') return post;
                if (_topic == 'Açık Kaynak')
                  return (data['tags'] as List? ?? const []).any(
                        (v) => v.toString().toLowerCase().contains('açık'),
                      ) ||
                      (!post && _string(data['repoUrl']).isNotEmpty);
                return true;
              }).toList();
              if (items.isEmpty)
                return const Center(
                  child: Text('Bu aramada içerik bulunamadı.'),
                );
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 7, 16, 20),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (_, i) => _ExploreItem(item: items[i]),
              );
            },
          ),
        ),
      ],
    ),
  );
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
    final profile = await KariyerApi.userProfile(
      idToken: token,
      userId: widget.userId,
    );
    if (profile['isSelf'] == true) return profile;
    // Match the username assigned by the server when the Firebase account is created.
    final emailPart = (user.email ?? '')
        .split('@')
        .first
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final prefix = emailPart.length > 18
        ? emailPart.substring(0, 18)
        : emailPart;
    final uid = user.uid;
    final suffix = uid.length > 6 ? uid.substring(uid.length - 6) : uid;
    if (prefix.isNotEmpty &&
        _string(profile['username']).toLowerCase() ==
            '${prefix}_$suffix'.toLowerCase()) {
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
            if (result['followersCount'] is num)
              'followersCount': result['followersCount'],
          });
        });
        // Refresh the actual follower list as well as the count returned by the server.
        try {
          final refreshed = await KariyerApi.userProfile(
            idToken: token,
            userId: widget.userId,
          );
          if (mounted)
            setState(() {
              _profile = Future.value(refreshed);
            });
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
          final current = await KariyerApi.userProfile(
            idToken: token,
            userId: widget.userId,
          );
          if (current['followed'] == desired) {
            if (mounted)
              setState(() {
                _profile = Future.value(current);
              });
            return;
          }
          if (mounted)
            setState(() {
              _profile = Future.value(current);
            });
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
            userId: _string(other['_id']),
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

  void _openPost(_Json post) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PostDetailPage(
              post: post,
              initialLiked:
                  _likedPosts.contains(_string(post['_id'])) ||
                  post['isLiked'] == true,
              initialLikeCount: _likeCounts[_string(post['_id'])],
            ),
          ),
        )
        .whenComplete(() {
          if (mounted)
            setState(() {
              _profile = _load();
            });
        });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profil'),
      actions: [
        PopupMenuButton<String>(
          onSelected: (action) async {
            final profile = await _profile;
            if (!context.mounted || profile['isSelf'] == true) return;
            if (action == 'report') {
              await _showReport(context, userId: widget.userId);
            } else if (await _confirmBlock(
                  context,
                  widget.userId,
                  _string(profile['username']),
                  true,
                ) &&
                context.mounted) {
              Navigator.of(context).pop();
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'report', child: Text('Şikâyet et')),
            PopupMenuItem(value: 'block', child: Text('Kullanıcıyı engelle')),
          ],
        ),
      ],
    ),
    body: FutureBuilder<_Json>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() {
                _profile = _load();
              }),
              icon: const Icon(Icons.refresh),
              label: const Text('Profil yüklenemedi. Yeniden dene.'),
            ),
          );
        final profile = snapshot.data ?? const <String, dynamic>{};
        final posts = (profile['posts'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map((p) {
              final id = _string(p['_id']);
              return <String, dynamic>{
                ...p,
                if (_likeCounts.containsKey(id))
                  'isLiked': _likedPosts.contains(id),
              };
            })
            .toList();
        return _ProfileOverview(
          profile: profile,
          posts: posts,
          isOwn: profile['isSelf'] == true,
          busy: _busy,
          onFollow: () => _follow(profile),
          onMessage: () => _message(profile),
          onEdit: () async {
            await Navigator.of(context).push<_Json>(
              MaterialPageRoute<_Json>(
                builder: (_) => _EditProfilePage(profile: profile),
              ),
            );
            if (mounted)
              setState(() {
                _profile = _load();
              });
          },
          onPeople: (f) => _openPeople(context, profile, f),
          onPost: _openPost,
          onLike: _togglePostLike,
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

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});
  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late Future<List<_Json>> _future;
  bool _savingProject = false;
  String _projectSearch = "";
  @override
  void initState() {
    super.initState();
    _future = _visibleRecords('/api/projects');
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
      setState(() {
        _future = _visibleRecords('/api/projects');
      });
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
      _PageHeader(
        title: 'Projeler',
        trailing: FilledButton.icon(
          onPressed: _savingProject ? null : () => _newProject(),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Yeni proje ekle'),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: TextField(
          onChanged: (value) => setState(() {
            _projectSearch = value;
          }),
          decoration: const InputDecoration(
            hintText: 'Proje ara...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<_Json>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done &&
                !snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final projects = (snapshot.data ?? const <_Json>[])
                .where(
                  (p) =>
                      _string(p['title'])
                          .toLowerCase()
                          .contains(_projectSearch.toLowerCase()),
                )
                .toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 3, 16, 20),
              children: [
                if (snapshot.hasError)
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _future = _visibleRecords('/api/projects');
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Projeler yüklenemedi. Yeniden dene.'),
                  ),
                if (!snapshot.hasError && projects.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('Henüz proje yok.'),
                  ),
                for (final project in projects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ProjectCard(project: project, onDeleted: () {
                      if (mounted) setState(() => _future = _visibleRecords('/api/projects'));
                    }),
                  ),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final url = await Navigator.of(context).push<String>(
                      MaterialPageRoute<String>(
                        builder: (_) => const GithubConnectPage(),
                      ),
                    );
                    if (mounted && url != null)
                      await _newProject(initialRepoUrl: url);
                  },
                  child: LabPanel(
                    child: Row(
                      children: [
                        const LabIconBox(icon: Icons.code),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GitHub projesi bağla',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: labBlue,
                                ),
                              ),
                              Text(
                                'Bağlantı adımı',
                                style: TextStyle(color: labMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: labBlue),
                      ],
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
      if (mounted &&
          Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        setState(() {
          _social = _loadSocial();
        });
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
    final social = await KariyerApi.mySocial(idToken: token);
    final id = _string(social['_id']);
    if (id.isEmpty) return social;
    final profile = await KariyerApi.userProfile(idToken: token, userId: id);
    return {...social, ...profile};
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
      final feedPosts = await _visibleRecords(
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
    if (mounted)
      setState(() {
        _myPosts = Future.value(_mergePosts(const []));
      });
  }

  void reloadPosts() => setState(() {
    _recentLocalPosts.clear();
    _myPosts = _loadMyPosts();
    if (Firebase.apps.isNotEmpty) _social = _loadSocial();
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        Firebase.apps.isNotEmpty) {
      setState(() {
        _social = _loadSocial();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socialRefreshTimer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _edit(_Json profile) async {
    await Navigator.of(context).push<_Json>(
      MaterialPageRoute<_Json>(
        builder: (_) => _EditProfilePage(profile: profile),
      ),
    );
    if (mounted) reloadPosts();
  }

  void _openPost(_Json post) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PostDetailPage(
              post: post,
              initialLiked: post['isLiked'] == true,
              initialLikeCount: (post['likes'] as List?)?.length,
            ),
          ),
        )
        .whenComplete(() {
          if (mounted) reloadPosts();
        });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _PageHeader(title: 'Profil', onSettings: widget.onSettings),
      Expanded(
        child: FutureBuilder<_Json>(
          future: _social,
          builder: (context, socialSnapshot) {
            final social = socialSnapshot.data ?? const <String, dynamic>{};
            return FutureBuilder<List<_Json>>(
              future: _myPosts,
              builder: (context, snapshot) {
                final user = _user;
                final profile = <String, dynamic>{
                  'fullName':
                      user?.displayName ??
                      user?.email?.split('@').first ??
                      'Hesap',
                  'avatarUrl': user?.photoURL ?? '',
                  ...social,
                };
                if (snapshot.connectionState != ConnectionState.done &&
                    !snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError)
                  return Center(
                    child: TextButton.icon(
                      onPressed: reloadPosts,
                      icon: const Icon(Icons.refresh),
                      label: const Text(
                        'Gönderiler yüklenemedi. Yeniden dene.',
                      ),
                    ),
                  );
                return _ProfileOverview(
                  profile: profile,
                  posts: snapshot.data ?? const [],
                  isOwn: true,
                  onEdit: () => _edit(profile),
                  onPeople: (f) => _openPeople(context, profile, f),
                  onPost: _openPost,
                  onLike: _openPost,
                );
              },
            );
          },
        ),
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
    final name = _string(author['fullName'], 'Kullanıcı');
    final authorId = _string(author['_id']);
    final imageUrl = _string(widget.post['imageUrl']);
    return Scaffold(
      appBar: AppBar(title: const Text('Gönderi ayrıntısı')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                LabPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: authorId.isEmpty
                            ? null
                            : () => Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      PublicProfilePage(userId: authorId),
                                ),
                              ),
                        child: Row(
                          children: [
                            LabAvatar(
                              name: name,
                              url: _string(author['avatarUrl']),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _string(author['role']),
                                    style: const TextStyle(
                                      color: labMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (authorId.isNotEmpty)
                              const Icon(Icons.chevron_right, color: labMuted),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _string(widget.post['content']),
                        style: const TextStyle(fontSize: 16, height: 1.5),
                      ),
                      if (imageUrl.isNotEmpty ||
                          (widget.post['imageUrls'] as List? ?? [])
                              .isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _PostImages(post: widget.post),
                      ],
                      _PostAttachments(attachments: widget.post['attachments']),
                      Wrap(
                        spacing: 8,
                        children: [
                          _HashtagLinks(tags: (widget.post['tags'] as List?) ?? const []),
                        ],
                      ),
                      const Divider(),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _toggleLike,
                            icon: Icon(
                              _liked ? Icons.favorite : Icons.favorite_border,
                              color: _liked ? Colors.pink : labMuted,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openPostLikers(
                              context,
                              _string(widget.post['_id']),
                            ),
                            child: Text(_likeCount.toString() + ' beğeni'),
                          ),
                          const SizedBox(width: 16),
                          const Icon(
                            Icons.mode_comment_outlined,
                            color: labMuted,
                            size: 19,
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: () => _openPostComments(
                              context,
                              _string(widget.post['_id']),
                            ),
                            child: Text(_comments.length.toString() + ' yorum'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextButton(
                  onPressed: () =>
                      _openPostComments(context, _string(widget.post['_id'])),
                  child: const Text('Yorumları ve yanıtları aç'),
                ),
                const SizedBox(height: 8),
                if (_comments.isEmpty)
                  const LabPanel(child: Text('Henüz yorum yok.')),
                for (final c in _comments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: LabPanel(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: LabAvatar(
                          name: _string(
                            _asMap(c['user'])['fullName'],
                            'Kullanıcı',
                          ),
                          radius: 18,
                        ),
                        title: Text(
                          _string(_asMap(c['user'])['fullName'], 'Kullanıcı'),
                        ),
                        subtitle: Text(_string(c['text'])),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      decoration: const InputDecoration(
                        hintText: 'Yorum yaz...',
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
                        : const Icon(Icons.send, color: labBlue),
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

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key, this.active = true});
  final bool active;
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> with WidgetsBindingObserver {
  final _search = TextEditingController();
  late Future<List<_Json>> _conversations;
  Timer? _timer;
  bool _refreshing = false;
  final Set<String> _deleting = {};

  @override
  void initState() {
    super.initState();
    _conversations = _loadConversations();
    WidgetsBinding.instance.addObserver(this);
    if (kIsWeb && widget.active) BrowserContextMenu.disableContextMenu();
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _timer?.cancel();
    if (widget.active) {
      _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh());
    }
  }
  Future<void> _refresh() async {
    if (_refreshing || !mounted || !widget.active) return;
    _refreshing = true;
    try {
      final items = await _loadConversations();
      if (mounted && widget.active) setState(() => _conversations = Future.value(items));
    } catch (_) {
      // A transient network failure should not erase the conversation list.
    } finally { _refreshing = false; }
  }
  @override
  void didUpdateWidget(covariant MessagesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (kIsWeb) {
        if (widget.active) {
          BrowserContextMenu.disableContextMenu();
        } else {
          BrowserContextMenu.enableContextMenu();
        }
      }
      _scheduleRefresh();
      if (widget.active) _refresh();
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { _scheduleRefresh(); _refresh(); }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) _timer?.cancel();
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
            userId: _string(other['_id']),
          ),
        ),
      );
      if (mounted)
        setState(() {
          _conversations = _loadConversations();
        });
    } catch (error) {
      if (!mounted) return;
      final message = error is KariyerApiException
          ? error.message
          : 'Sohbet açılamadı.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _deleteConversation(String id, String name) async {
    if (_deleting.contains(id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sohbeti sil'),
        content: Text('$name ile sohbetin ve eski mesajların senin listenden kaldırılacak. Karşı tarafın mesajları kalacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sohbeti sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _deleting.add(id);
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
      await KariyerApi.deleteConversation(idToken: token, conversationId: id);
      if (!mounted) return;
      setState(() => _conversations = _loadConversations());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sohbet listenden silindi.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is KariyerApiException ? error.message : 'Sohbet silinemedi.'),
      ));
    } finally { _deleting.remove(id); }
  }

  Future<void> _showConversationMenu(Offset position, String id, String name) async {
    final overlay = Navigator.of(context).overlay?.context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final point = overlay.globalToLocal(position);
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(point & Size.zero, Offset.zero & overlay.size),
      items: const [PopupMenuItem(value: 'delete', child: Text('Sohbeti sil'))],
    );
    if (mounted && selected == 'delete') await _deleteConversation(id, name);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (kIsWeb && widget.active) BrowserContextMenu.enableContextMenu();
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _PageHeader(
        title: 'Mesajlar',
        trailing: LabIconBox(
          icon: Icons.edit_outlined,
          onTap: _startConversation,
          tooltip: 'Yeni mesaj',
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Mesajlarda ara...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<_Json>>(
          future: _conversations,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError)
              return Center(
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _conversations = _loadConversations();
                  }),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Mesajlar yüklenemedi. Yeniden dene.'),
                ),
              );
            final query = _search.text.toLowerCase().trim();
            final entries = (snapshot.data ?? const <_Json>[]).where((c) {
              final p = _asMap(c['otherUser']);
              return (_string(p['fullName']) + ' ' + _string(c['lastMessage']))
                  .toLowerCase()
                  .contains(query);
            }).toList();
            if (entries.isEmpty)
              return Center(
                child: TextButton.icon(
                  onPressed: _startConversation,
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni sohbet başlat'),
                ),
              );
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final c = entries[i], p = _asMap(entries[i]['otherUser']);
                final name = _string(p['fullName'], 'Kullanıcı');
                final unread = (c['unreadCount'] as num?)?.toInt() ?? 0;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onLongPress: () => _deleteConversation(_string(c['_id']), name),
                  onSecondaryTapUp: (details) => _showConversationMenu(details.globalPosition, _string(c['_id']), name),
                  onTap: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => ChatPage(
                          conversationId: _string(c['_id']),
                          name: name,
                          userId: _string(_asMap(c['otherUser'])['_id']),
                        ),
                      ),
                    );
                    if (mounted)
                      setState(() {
                        _conversations = _loadConversations();
                      });
                  },
                  child: LabPanel(
                    child: Row(
                      children: [
                        LabAvatar(
                          name: name,
                          url: _string(p['avatarUrl']),
                          radius: 23,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: TextStyle(
                                  fontWeight: unread > 0 ? FontWeight.w800 : FontWeight.w700,
                                  color: unread > 0 ? Theme.of(context).colorScheme.onSurface : null,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _string(c['lastMessage'], 'Sohbeti aç'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: unread > 0 ? Theme.of(context).colorScheme.onSurface : labMuted,
                                  fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.normal,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unread > 0) ...[
                          const Icon(Icons.circle, size: 9, color: labBlue),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          _timeAgo(c['lastMessageAt']),
                          style: const TextStyle(color: labMuted, fontSize: 11),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Sohbet seçenekleri',
                          icon: Icon(Icons.more_horiz, size: 26, color: Theme.of(context).colorScheme.onSurface),
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          padding: const EdgeInsets.all(8),
                          onSelected: (_) => _deleteConversation(_string(c['_id']), name),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'delete', child: Text('Sohbeti sil')),
                          ],
                        ),
                      ],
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
  Timer? _debounce;
  int _searchVersion = 0;

  void _queueSearch(String value) {
    _debounce?.cancel();
    final version = ++_searchVersion;
    final query = value.trim();
    setState(() {
      _users = const [];
      _error = null;
      _loading = query.isNotEmpty;
    });
    if (query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 350), () => _searchUsers(query, version));
  }

  Future<void> _searchUsers(String query, int version) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted && version == _searchVersion) setState(() {
        _error = 'Önce hesabına giriş yap.';
        _loading = false;
      });
      return;
    }
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final users = await KariyerApi.searchUsers(idToken: token, query: query);
      if (!mounted || version != _searchVersion) return;
      final needle = query.toLowerCase();
      bool startsWithQuery(_Json person) =>
          _string(person['username']).toLowerCase().startsWith(needle) ||
          _string(person['fullName']).toLowerCase().split(RegExp(r'\s+')).any((part) => part.startsWith(needle));
      users.sort((a, b) => (startsWithQuery(b) ? 1 : 0).compareTo(startsWithQuery(a) ? 1 : 0));
      setState(() => _users = users.take(20).toList());
    } catch (error) {
      if (!mounted || version != _searchVersion) return;
      setState(
        () => _error = error is KariyerApiException
            ? error.message
            : 'Kullanıcılar aranamadı.',
      );
    } finally {
      if (mounted && version == _searchVersion) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchVersion++;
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
            onChanged: _queueSearch,
            onSubmitted: _queueSearch,
            decoration: InputDecoration(
              hintText: 'İsim veya kullanıcı adı ara',
              prefixIcon: const Icon(Icons.search),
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
                    child: Text('İsim veya kullanıcı adı yaz. Sonuçlar otomatik görünecek.'),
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
  const ChatPage({super.key, required this.conversationId, required this.name, this.userId});
  final String conversationId;
  final String name;
  final String? userId;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatMedia extends StatefulWidget {
  const _ChatMedia({required this.conversationId, required this.messageId, required this.kind});
  final String conversationId, messageId, kind;
  @override
  State<_ChatMedia> createState() => _ChatMediaState();
}

class _ChatMediaState extends State<_ChatMedia> {
  late final Future<Uint8List> _bytes = _load();
  final _player = AudioPlayer();
  StreamSubscription<PlayerState>? _state;
  bool _playing = false;
  Future<Uint8List> _load() async => KariyerApi.chatMedia(
    idToken: await _sessionToken(), conversationId: widget.conversationId, messageId: widget.messageId,
  );
  @override
  void initState() {
    super.initState();
    _state = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    });
  }
  @override
  void dispose() {
    _state?.cancel();
    _player.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Dosya açılamadı.');
      if (!snapshot.hasData) return const SizedBox(width: 32, height: 32, child: CircularProgressIndicator());
      final bytes = snapshot.data!;
      if (widget.kind == 'image') {
        return InkWell(
          onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
            builder: (_) => Scaffold(backgroundColor: Colors.black,
              appBar: AppBar(title: const Text('Fotoğraf')),
              body: Center(child: InteractiveViewer(child: Image.memory(bytes)))),
          )),
          child: ClipRRect(borderRadius: BorderRadius.circular(9),
            child: Image.memory(bytes, width: 220, fit: BoxFit.contain)),
        );
      }
      return TextButton.icon(
        icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
        label: const Text('Sesli mesaj'),
        onPressed: () async {
          try {
            if (_playing) { await _player.pause(); }
            else { await _player.play(BytesSource(bytes, mimeType: 'audio/wav')); }
          } catch (_) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ses oynatılamadı.')));
          }
        },
      );
    },
  );
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final _controller = TextEditingController();
  late Future<List<_Json>> _messages;
  Timer? _timer;
  bool _sending = false, _refreshing = false;
  String _signature = '';
  String? _otherUserId;
  final _recorder = AudioRecorder();
  bool _recording = false;
  bool _mediaBusy = false;
  StreamSubscription<Uint8List>? _audioSubscription;
  BytesBuilder? _audioBytes;
  Timer? _recordLimit;

  Future<void> _openChatProfile() async {
    var id = _otherUserId ?? '';
    if (id.isEmpty) {
      try {
        final conversations = await KariyerApi.conversations(idToken: await _sessionToken());
        for (final c in conversations) {
          if (_string(c['_id']) == widget.conversationId) {
            id = _string(_asMap(c['otherUser'])['_id']);
            break;
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil açılamadı. Yeniden dene.')));
      return;
    }
    _otherUserId = id;
    _openPerson(context, {'_id': id});
  }

  Future<void> _sendMedia(Uint8List bytes, String name, String mime) async {
    if (_mediaBusy) return;
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dosya en fazla 10 MB olabilir.')));
      return;
    }
    setState(() => _mediaBusy = true);
    try {
      await KariyerApi.sendChatMedia(idToken: await _sessionToken(),
        conversationId: widget.conversationId, bytes: bytes, filename: name, mimeType: mime);
      if (mounted) setState(() => _messages = _loadMessages());
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is KariyerApiException ? error.message : 'Dosya gönderilemedi.'),
      ));
    } finally {
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  Future<void> _pickChatPhoto() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, imageQuality: 85);
      if (file == null || !mounted) return;
      final ext = file.name.toLowerCase().split('.').last;
      final mime = file.mimeType ?? (ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg');
      final bytes = await file.readAsBytes();
      if (mounted) await _sendMedia(bytes, file.name, mime);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fotoğraf seçilemedi.')));
    }
  }

  Future<void> _startRecording() async {
    if (_recording || _mediaBusy) return;
    setState(() => _mediaBusy = true);
    try {
      if (!await _recorder.hasPermission()) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mikrofon izni gerekiyor.')));
        return;
      }
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1,
      ));
      _audioBytes = BytesBuilder(copy: false);
      _audioSubscription = stream.listen((chunk) => _audioBytes?.add(chunk));
      if (!mounted) { await _recorder.stop(); return; }
      setState(() => _recording = true);
      _recordLimit = Timer(const Duration(seconds: 60), () { _finishRecording(send: true); });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ses kaydı başlatılamadı.')));
    } finally {
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  Future<void> _finishRecording({required bool send}) async {
    if (!_recording) return;
    _recordLimit?.cancel();
    setState(() { _recording = false; _mediaBusy = true; });
    try {
      await _recorder.stop();
      await _audioSubscription?.cancel();
      final pcm = _audioBytes?.takeBytes() ?? Uint8List(0);
      if (send && pcm.isNotEmpty && mounted) {
        final wav = Uint8List(44 + pcm.length);
        final header = ByteData.sublistView(wav);
        void label(int offset, String s) { wav.setRange(offset, offset + s.length, ascii.encode(s)); }
        label(0, 'RIFF'); header.setUint32(4, 36 + pcm.length, Endian.little);
        label(8, 'WAVE'); label(12, 'fmt '); header.setUint32(16, 16, Endian.little);
        header.setUint16(20, 1, Endian.little); header.setUint16(22, 1, Endian.little);
        header.setUint32(24, 16000, Endian.little); header.setUint32(28, 32000, Endian.little);
        header.setUint16(32, 2, Endian.little); header.setUint16(34, 16, Endian.little);
        label(36, 'data'); header.setUint32(40, pcm.length, Endian.little);
        wav.setRange(44, wav.length, pcm);
        setState(() => _mediaBusy = false);
        await _sendMedia(wav, 'ses.wav', 'audio/wav');
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ses kaydı gönderilemedi.')));
    } finally {
      _audioBytes = null;
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _otherUserId = widget.userId;
    _messages = _loadMessages();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshMessages());
  }
  Future<void> _refreshMessages() async {
    if (_refreshing || _sending || !mounted) return;
    _refreshing = true;
    try {
      final previous = _signature;
      final items = await _loadMessages();
      if (mounted && previous != _signature) setState(() => _messages = Future.value(items));
    } catch (_) {
      // Preserve the open chat while the network is unavailable.
    } finally { _refreshing = false; }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { _startPolling(); _refreshMessages(); }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) _timer?.cancel();
  }

  Future<List<_Json>> _loadMessages() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const KariyerApiException('Mesajlar için hesabına giriş yap.');
    final token = await user.getIdToken();
    if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
    final messages = await KariyerApi.conversationMessages(
      idToken: token,
      conversationId: widget.conversationId,
    );
    for (final m in messages) {
      if (m['isMine'] != true) {
        final id = _string(_asMap(m['sender'])['_id']);
        if (id.isNotEmpty) _otherUserId = id;
      }
    }
    _signature = messages.map((m) => '${_string(m['_id'])}:${_string(m['deletedAt'])}').join(',');
    if (messages.any((m) => m['isMine'] != true && m['readAt'] == null)) {
      try {
        await KariyerApi.readConversation(idToken: token, conversationId: widget.conversationId);
      } catch (_) { /* Older servers may not support read receipts yet. */ }
    }
    return messages;
  }

  Future<void> _deleteMessage(_Json message, bool forEveryone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Mesaj silinsin mi?'),
        content: Text(forEveryone
            ? 'Mesaj sohbetin iki tarafı için silinecek.'
            : 'Mesaj yalnızca senin sohbetinden kaldırılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _sending = true);
    try {
      final token = await user.getIdToken();
      if (token == null) throw const KariyerApiException('Oturum yenilenemedi.');
      await KariyerApi.deleteMessage(
        idToken: token,
        conversationId: widget.conversationId,
        messageId: _string(message['_id']),
        forEveryone: forEveryone,
      );
      if (!mounted) return;
      setState(() => _messages = _loadMessages());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mesaj silindi.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is KariyerApiException ? error.message : 'Mesaj silinemedi.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _messageMenu(_Json message) => PopupMenuButton<bool>(
    tooltip: 'Mesaj seçenekleri',
    icon: const Icon(Icons.more_horiz, size: 18, color: labMuted),
    padding: EdgeInsets.zero,
    onSelected: (everyone) => _deleteMessage(message, everyone),
    itemBuilder: (_) => [
      const PopupMenuItem(value: false, child: Text('Benden sil')),
      if (message['isMine'] == true && message['deletedAt'] == null)
        const PopupMenuItem(value: true, child: Text('Herkesten sil')),
    ],
  );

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
      setState(() {
        _messages = _loadMessages();
      });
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
    _recordLimit?.cancel();
    _audioSubscription?.cancel();
    _recorder.dispose();
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: TextButton(
      onPressed: _openChatProfile,
      child: Text(widget.name, overflow: TextOverflow.ellipsis),
    )),
    body: Column(
      children: [
        Expanded(
          child: FutureBuilder<List<_Json>>(
            future: _messages,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done &&
                  !snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError)
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _messages = _loadMessages();
                    }),
                    child: const Text('Yeniden dene'),
                  ),
                );
              final messages = snapshot.data ?? const <_Json>[];
              if (messages.isEmpty)
                return const Center(
                  child: Text('Bu sohbette henüz mesaj yok.'),
                );
              return ListView(
                reverse: true,
                padding: const EdgeInsets.all(16),
                children: [
                  for (final message in messages.reversed)
                    Align(
                      alignment: message['isMine'] == true
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .75,
                        ),
                        child: Column(
                          crossAxisAlignment: message['isMine'] == true
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: message['isMine'] == true
                                    ? labBlue
                                    : const Color(0xFFD9DDE3),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: message['deletedAt'] == null && _asMap(message['media']).isNotEmpty
                                ? _ChatMedia(conversationId: widget.conversationId, messageId: _string(message['_id']),
                                    kind: _string(_asMap(message['media'])['kind']))
                                : Text(
                                message['deletedAt'] != null ? 'Bu mesaj silindi.' : _string(message['text']),
                                style: TextStyle(
                                  color: message['isMine'] == true
                                      ? Colors.white
                                      : labInk,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(3, 4, 3, 15),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_timeAgo(message['createdAt']), style: const TextStyle(fontSize: 11, color: labMuted)),
                                  _messageMenu(message),
                                ],
                              ),
                            ),
                          ],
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
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (_recording) ...[
                  IconButton(tooltip: 'Kaydı iptal et', onPressed: () => _finishRecording(send: false), icon: const Icon(Icons.close)),
                  const Expanded(child: Text('Ses kaydediliyor…')),
                  IconButton(tooltip: 'Kaydı gönder', onPressed: () => _finishRecording(send: true), icon: const Icon(Icons.stop_circle, color: Colors.red)),
                ] else ...[
                IconButton(tooltip: 'Fotoğraf gönder', onPressed: _mediaBusy ? null : _pickChatPhoto, icon: const Icon(Icons.image_outlined)),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(hintText: 'Mesaj yaz...'),
                  ),
                ),
                const SizedBox(width: 8),
                LabIconBox(
                  icon: Icons.send_outlined,
                  onTap: _sending ? null : _sendMessage,
                  tooltip: 'Gönder',
                ),
                IconButton(tooltip: 'Ses kaydı başlat', onPressed: _mediaBusy ? null : _startRecording, icon: const Icon(Icons.mic_none)),
                ],
              ],
            ),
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

  String _filter = 'Tümü';
  Future<void> _read() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdToken();
      if (token == null) return;
      await KariyerApi.readNotifications(idToken: token);
      if (mounted)
        setState(() {
          _notifications = _load();
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildirimler güncellenemedi.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bildirimler'),
      actions: [
        TextButton(
          onPressed: _read,
          child: const Text('Tümünü okundu işaretle'),
        ),
      ],
    ),
    body: Column(
      children: [
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final f in const ['Tümü', 'Etkileşimler', 'Takip', 'Sistem'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: _filter == f,
                    onSelected: (_) => setState(() {
                      _filter = f;
                    }),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<_Json>>(
            future: _notifications,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError)
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _notifications = _load();
                    }),
                    child: const Text('Yeniden dene'),
                  ),
                );
              final entries = (snapshot.data ?? const <_Json>[]).where((n) {
                final type = n['type'];
                return _filter == 'Tümü' ||
                    (_filter == 'Takip' && type == 'follow') ||
                    (_filter == 'Etkileşimler' &&
                        ['like', 'comment', 'message'].contains(type)) ||
                    (_filter == 'Sistem' &&
                        ![
                          'like',
                          'comment',
                          'message',
                          'follow',
                        ].contains(type));
              }).toList();
              if (entries.isEmpty)
                return const Center(child: Text('Henüz bildirim yok.'));
              return RefreshIndicator(
                onRefresh: () async {
                  final f = _load();
                  setState(() {
                    _notifications = f;
                  });
                  try {
                    await f;
                  } catch (_) {}
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    LabPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        children: [
                          for (var i = 0; i < entries.length; i++) ...[
                            Builder(
                              builder: (context) {
                                final n = entries[i],
                                    actor = _asMap(n['actor']),
                                    post = _asMap(n['post']);
                                final type = _string(n['type']);
                                final description = switch (type) {
                                  'like' => 'gönderini beğendi',
                                  'comment' => 'gönderine yorum yaptı',
                                  'follow' => 'seni takip etmeye başladı',
                                  'message' => 'sana mesaj gönderdi',
                                  _ => 'yeni bildirim',
                                };
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: LabAvatar(
                                    name: _string(actor['fullName']),
                                    url: _string(actor['avatarUrl']),
                                    radius: 18,
                                  ),
                                  title: Text(
                                    _string(actor['fullName'], 'Karina'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Text(
                                    description,
                                    style: const TextStyle(
                                      color: labMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  trailing: Text(
                                    _timeAgo(n['createdAt']),
                                    style: const TextStyle(
                                      color: labMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                  onTap: () {
                                    if (_string(post['_id']).isNotEmpty) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              PostDetailPage(post: post),
                                        ),
                                      );
                                    } else {
                                      _openPerson(context, actor);
                                    }
                                  },
                                );
                              },
                            ),
                            if (i < entries.length - 1)
                              const Divider(height: 1),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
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
  final bool dark, highContrast;
  final String colorBlindMode;
  final ValueChanged<bool> onThemeChanged, onHighContrastChanged;
  final ValueChanged<String> onColorBlindModeChanged;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _dark = widget.dark, _contrast = widget.highContrast;
  late String _mode = widget.colorBlindMode;
  void _theme(bool value) {
    setState(() {
      _dark = value;
    });
    widget.onThemeChanged(value);
  }

  void _high(bool value) {
    setState(() {
      _contrast = value;
    });
    widget.onHighContrastChanged(value);
  }

  void _color(String value) {
    setState(() {
      _mode = value;
    });
    widget.onColorBlindModeChanged(value);
  }

  void _go(Widget page) =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (_) => page));
  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Çıkış yap'),
        content: const Text('Hesabından çıkmak istiyor musun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _signOutWithPush();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Ayarlar',
        style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
      children: [
        _SettingsGroup(
          title: 'HESAP',
          items: [
            (
              Icons.account_circle_outlined,
              'Hesap Ayarları',
              () => _go(const AccountSettingsPage()),
            ),
            (
              Icons.lock_outline,
              'Güvenlik ve Şifre',
              () => _go(const PasswordResetPage()),
            ),
          ],
        ),
        _SettingsGroup(
          title: 'GÖRÜNÜM VE ERİŞİLEBİLİRLİK',
          items: [
            (
              Icons.accessibility_new,
              'Görünüm ve Erişilebilirlik',
              () => _go(
                AccessibilitySettingsPage(
                  dark: _dark,
                  highContrast: _contrast,
                  colorBlindMode: _mode,
                  onThemeChanged: _theme,
                  onHighContrastChanged: _high,
                  onColorBlindModeChanged: _color,
                ),
              ),
            ),
          ],
        ),
        _SettingsGroup(
          title: 'TERCİHLER',
          items: [
            (
              Icons.notifications_none,
              'Bildirimler',
              () => _go(const NotificationPreferencesPage()),
            ),
            (
              Icons.privacy_tip_outlined,
              'Gizlilik',
              () => _go(const PrivacySettingsPage()),
            ),
          ],
        ),
        _SettingsGroup(
          title: 'DİĞER',
          items: [
            (
              Icons.help_outline,
              'Yardım ve Destek',
              () =>
                  _showInfo(context, 'Destek bağlantısı henüz tanımlanmamış.'),
            ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: _logout,
          style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
          icon: const Icon(Icons.logout),
          label: const Text('Çıkış Yap'),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => _go(const _DeleteAccountPage()),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFD92323),
          ),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Hesabı Sil'),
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
                    await _signOutWithPush();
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
  String? _browserKey;
  bool _enablingBrowser = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _loadWebPushKey().then((key) {
        if (mounted) setState(() => _browserKey = key);
      }).catchError((_) {});
    }
  }

  Future<void> _enableBrowserPush() async {
    if (_enablingBrowser || _browserKey == null || _browserKey!.isEmpty) return;
    setState(() => _enablingBrowser = true);
    try {
      final permission = await FirebaseMessaging.instance.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) {
        throw StateError('Tarayıcı bildirim izni verilmedi.');
      }
      final token = await _getPushToken();
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null || idToken == null) throw StateError('Bildirim bağlantısı kurulamadı.');
      await KariyerApi.registerPushToken(idToken: idToken, token: token);
      _devicePushToken = token;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarayıcı bildirimleri etkinleştirildi.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarayıcı bildirimi etkinleştirilemedi. İzinleri kontrol et.')),
      );
    } finally {
      if (mounted) setState(() => _enablingBrowser = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bildirimler')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (kIsWeb)
          OutlinedButton.icon(
            onPressed: _browserKey == null || _browserKey!.isEmpty || _enablingBrowser
                ? null : _enableBrowserPush,
            icon: const Icon(Icons.notifications_active_outlined),
            label: Text(_browserKey == null || _browserKey!.isEmpty
                ? 'Tarayıcı bildirimi henüz yapılandırılmadı' : 'Tarayıcı bildirimlerini aç'),
          ),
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
          onChanged: (value) => setState(() {
            _messages = value;
          }),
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
        _SettingsTile(
          icon: Icons.block,
          title: 'Engellenen Kullanıcılar',
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const _BlockedUsersPage()),
          ),
        ),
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
  late bool _dark = widget.dark, _contrast = widget.highContrast;
  late String _mode = widget.colorBlindMode;
  void _select(int index) {
    final dark = index == 1;
    final contrast = index == 2;
    final mode = switch (index) {
      3 => 'deuteranopia',
      4 => 'tritanopia',
      5 => 'protanopia',
      _ => 'none',
    };
    setState(() {
      _dark = dark;
      _contrast = contrast;
      _mode = mode;
    });
    widget.onThemeChanged(dark);
    widget.onHighContrastChanged(contrast);
    widget.onColorBlindModeChanged(mode);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tema Ayarları')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _ThemeOptions(
          dark: _dark,
          contrast: _contrast,
          mode: _mode,
          select: _select,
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
      return user == null
          ? auth.signInWithPopup(provider)
          : user.linkWithPopup(provider);
    }
    return user == null
        ? auth.signInWithProvider(provider)
        : user.linkWithProvider(provider);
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
    setState(() {
      _registrationPassword = true;
    });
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
    keyboardType: password
        ? TextInputType.visiblePassword
        : TextInputType.emailAddress,
    textInputAction: password ? TextInputAction.done : TextInputAction.next,
    decoration: InputDecoration(
      hintText: password ? '**********' : 'email@domain.com',
      hintStyle: const TextStyle(color: _muted, fontSize: 14),
      prefixIcon: _creating && !_registrationPassword
          ? null
          : Icon(
              password ? Icons.lock_outline : Icons.mail_outline,
              size: 20,
              color: _muted,
            ),
      filled: true,
      fillColor: const Color(0xFFFAFBFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _authBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _authBorder),
      ),
    ),
  );

  Widget _authButton({
    required String label,
    required VoidCallback? onPressed,
    bool arrow = false,
  }) => FilledButton(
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
        Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        if (arrow)
          Align(
            alignment: Alignment.centerRight,
            child: SvgPicture.asset(
              'assets/auth/arrow.svg',
              width: 18,
              height: 18,
            ),
          ),
      ],
    ),
  );

  Widget _providerButton(
    String label,
    String asset,
    VoidCallback action,
  ) => OutlinedButton(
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
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: _authBorder),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvgPicture.asset(
                              'assets/auth/lock.svg',
                              width: 14,
                              height: 14,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Güvenlik',
                              style: TextStyle(
                                color: _authPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Hesap oluştur',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Uygulamaya kaydolmak için e-posta adresinizi girin',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _authCard(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _authField(password: false),
                          const SizedBox(height: 12),
                          _authButton(
                            label: 'Devam et',
                            onPressed: _continueRegistration,
                          ),
                          const SizedBox(height: 16),
                          const Row(
                            children: [
                              Expanded(child: Divider(color: _authBorder)),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'ya da',
                                  style: TextStyle(color: _muted),
                                ),
                              ),
                              Expanded(child: Divider(color: _authBorder)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _providerButton(
                            'Google ile devam et',
                            'assets/auth/google.svg',
                            () => _runProviderSignIn(_googleCredential),
                          ),
                          const SizedBox(height: 12),
                          _providerButton(
                            'Apple ile devam et',
                            'assets/auth/apple.svg',
                            () => _runProviderSignIn(_appleCredential),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Devam et butonuna tıklayarak Hizmet Şartlarımızı ve Gizlilik Politikamızı kabul etmiş olursunuz.',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    TextButton(
                      onPressed: _switchMode,
                      child: const Text('Hesabın var mı? Giriş yap'),
                    ),
                  ] else ...[
                    Center(
                      child: SizedBox(
                        width: 236,
                        height: 88,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.circle,
                              size: 6,
                              color: _authPrimary,
                            ),
                            const SizedBox(width: 4),
                            const SizedBox(
                              width: 32,
                              child: Divider(color: _authBorder),
                            ),
                            const SizedBox(width: 14),
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: const Color(0xFF64748B),
                                borderRadius: BorderRadius.circular(17),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x290F172A),
                                    blurRadius: 6,
                                    offset: Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: SvgPicture.asset(
                                  'assets/auth/terminal.svg',
                                  width: 28,
                                  height: 28,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            const SizedBox(
                              width: 32,
                              child: Divider(color: _authBorder),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.circle,
                              size: 6,
                              color: _authPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _creating ? 'Şifre oluşturun' : 'Hesabınıza giriş yapın',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.85,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _creating
                          ? 'Hesabınızı tamamlamak için şifrenizi girin'
                          : 'Devam etmek için şifrenizi girin',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _muted, fontSize: 14),
                    ),
                    const SizedBox(height: 30),
                    _authCard(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _authField(password: false),
                          const SizedBox(height: 12),
                          _authField(password: true),
                          if (!_creating)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => const PasswordResetPage(),
                                  ),
                                ),
                                child: const Text(
                                  'Şifremi unuttum',
                                  style: TextStyle(
                                    color: _authPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          const Divider(color: _authBorder),
                          const SizedBox(height: 12),
                          _authButton(
                            label: _creating ? 'Hesap oluştur' : 'Giriş yap',
                            onPressed: () =>
                                _runProviderSignIn(_emailCredential),
                            arrow: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),
                    Center(
                      child: OutlinedButton(
                        onPressed: _switchMode,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _authBorder),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                        ),
                        child: Text(
                          _creating
                              ? 'Giriş yap'
                              : 'Hesabınız yok mu? Kayıt olun',
                          style: const TextStyle(
                            color: _authPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (!_creating) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _runProviderSignIn(_googleCredential),
                            child: const Text('Google ile devam et'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _runProviderSignIn(_githubCredential),
                            child: const Text('GitHub ile devam et'),
                          ),
                        ],
                      ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0F8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset(
                          'assets/auth/reset-lock.svg',
                          width: 18,
                          height: 18,
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.circle,
                          size: 6,
                          color: Color(0xFF1E3A8A),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Şifrenizi mi unuttunuz?',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _codeSent
                      ? 'SMS kodunu ve yeni şifreni gir.'
                      : 'Hesabına bağlı telefon numaranı gir.',
                  style: const TextStyle(color: _muted, fontSize: 14),
                ),
                const SizedBox(height: 24),
                if (!_codeSent)
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: '+90 5xx xxx xx xx',
                      prefixIcon: const Icon(
                        Icons.phone_outlined,
                        color: _muted,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                if (_codeSent) ...[
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'SMS kodu',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPassword,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'Yeni şifre',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _sending
                      ? null
                      : (_codeSent ? _verifyCodeAndUpdatePassword : _sendCode),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        _sending
                            ? 'Bekle...'
                            : _codeSent
                            ? 'Şifreyi değiştir'
                            : 'SMS kodu gönder',
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: SvgPicture.asset(
                          'assets/auth/forward.svg',
                          width: 16,
                          height: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/auth/back.svg',
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Giriş ekranına dön',
                    style: TextStyle(
                      color: Color(0xFF1E3A8A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
    appBar: AppBar(title: const Text('GitHub Projeni Bağla')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _project,
                minLines: 6,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText: 'Proje içeriğine başlayınız',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: true, label: Text('GitHub')),
                  ButtonSegment(value: false, label: Text('Proje')),
                ],
                selected: {_githubMode},
                onSelectionChanged: (value) =>
                    setState(() => _githubMode = value.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'https://github.com/',
                  prefixIcon: Icon(Icons.link),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _connecting ? null : _connect,
                icon: _connecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.code, size: 18),
                label: Text(
                  _githubMode ? 'GitHub ile devam et' : 'Projeyi ekle',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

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
