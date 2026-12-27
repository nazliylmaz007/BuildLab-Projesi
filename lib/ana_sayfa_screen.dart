import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'alt_menu.dart';
import 'bildirim_servisi.dart';
import 'kesfet_projeler_screen.dart';
import 'mesajlar_screen.dart';
import 'profil_screen.dart';
import 'gonderi_olustur_screen.dart';
import 'araclar_screen.dart';
import 'kullanici_profili_screen.dart';
import 'yorumlar_ve_begenmeler_screen.dart';

class AnaSayfaScreen extends StatefulWidget {
  const AnaSayfaScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<AnaSayfaScreen> createState() => _AnaSayfaScreenState();
}

class _AnaSayfaScreenState extends State<AnaSayfaScreen> {
  late int _seciliSekme;
  int _feedReloadKey = 0;

  @override
  void initState() {
    super.initState();
    unawaited(BildirimServisi.instance.start());
    _seciliSekme = widget.initialIndex;
    activeAppTab.value = _seciliSekme;
    activeAppTab.addListener(_activeTabChanged);
  }

  @override
  void dispose() {
    activeAppTab.removeListener(_activeTabChanged);
    super.dispose();
  }

  void _activeTabChanged() {
    if (mounted && _seciliSekme != activeAppTab.value) {
      setState(() => _seciliSekme = activeAppTab.value);
    }
  }

  Widget _sekmeIcerigi() {
    switch (_seciliSekme) {
      case 0:
        return _AnaSayfaAkis(key: ValueKey(_feedReloadKey));
      case 1:
        return const KesfetScreen();
      case 2:
        return const ProjelerScreen();
      case 3:
        return const KariyerKesfetScreen();
      case 4:
        return const MesajlarScreen();
      case 5:
        return const ProfilScreen();
      default:
        return const _AnaSayfaAkis();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: _seciliSekme == 0
          ? AppBar(
              backgroundColor: AppColors.arkaPlan,
              elevation: 0,
              title: Text(
                'Ana Sayfa',
                style: TextStyle(
                  color: AppColors.yaziAna,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.add_box_outlined, color: AppColors.yaziAna),
                  onPressed: () async {
                    final created = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GonderiOlusturScreen(),
                      ),
                    );
                    if (created == true && mounted) {
                      setState(() => _feedReloadKey++);
                    }
                  },
                ),
                IconButton(
                  icon: Icon(
                    Icons.notifications_none,
                    color: AppColors.yaziAna,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BildirimlerScreen(),
                      ),
                    );
                  },
                ),
              ],
            )
          : null,
      body: _sekmeIcerigi(),
      bottomNavigationBar: OrtakAltMenu(
        seciliIndex: _seciliSekme,
        onTap: (index) => activeAppTab.value = index,
      ),
    );
  }
}

class _AnaSayfaAkis extends StatefulWidget {
  const _AnaSayfaAkis({super.key});

  @override
  State<_AnaSayfaAkis> createState() => _AnaSayfaAkisState();
}

class _AnaSayfaAkisState extends State<_AnaSayfaAkis> {
  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPosts();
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
            TextButton(
              onPressed: _loadPosts,
              child: const Text('Yeniden dene'),
            ),
          ],
        ),
      );
    }
    if (_posts.isEmpty)
      return const Center(child: Text('Akışınızda henüz gönderi yok.'));
    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _posts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _GonderiKarti(post: _posts[index]),
      ),
    );
  }
}

class _GonderiKarti extends StatefulWidget {
  const _GonderiKarti({required this.post});

  final Map<String, dynamic> post;

  @override
  State<_GonderiKarti> createState() => _GonderiKartiState();
}

class _GonderiKartiState extends State<_GonderiKarti> {
  late bool _isLiked;
  late int _likesCount;
  late int _commentsCount;
  bool _isUpdatingLike = false;

  @override
  void initState() {
    super.initState();
    _isLiked = widget.post['isLiked'] == true;
    _likesCount = (widget.post['likes'] as List?)?.length ?? 0;
    _commentsCount = (widget.post['comments'] as List?)?.length ?? 0;
  }

  @override
  void didUpdateWidget(covariant _GonderiKarti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post['_id'] != widget.post['_id']) {
      _isLiked = widget.post['isLiked'] == true;
      _likesCount = (widget.post['likes'] as List?)?.length ?? 0;
      _commentsCount = (widget.post['comments'] as List?)?.length ?? 0;
    }
  }

  Future<void> _openComments(String postId) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => YorumlarScreen(postId: postId)),
    );
    try {
      final post = await KariyerApi.post(postId);
      if (mounted) {
        setState(
          () => _commentsCount = (post['comments'] as List?)?.length ?? 0,
        );
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _toggleLike() async {
    if (_isUpdatingLike) return;
    final oldLiked = _isLiked;
    final oldCount = _likesCount;
    setState(() {
      _isLiked = !oldLiked;
      _likesCount += oldLiked ? -1 : 1;
      _isUpdatingLike = true;
    });
    try {
      final result = await KariyerApi.setPostLiked(
        widget.post['_id'].toString(),
        liked: _isLiked,
      );
      if (mounted) {
        setState(() {
          _isLiked = result['isLiked'] == true;
          _likesCount = result['likesCount'] as int? ?? _likesCount;
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _isLiked = oldLiked;
          _likesCount = oldCount;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isUpdatingLike = false);
    }
  }

  String _timeLabel() {
    final createdAt = DateTime.tryParse(
      widget.post['createdAt']?.toString() ?? '',
    );
    if (createdAt == null) return '';
    final elapsed = DateTime.now().difference(createdAt.toLocal());
    if (elapsed.inDays > 0) return '${elapsed.inDays}g';
    if (elapsed.inHours > 0) return '${elapsed.inHours}sa';
    if (elapsed.inMinutes > 0) return '${elapsed.inMinutes}dk';
    return 'şimdi';
  }

  @override
  Widget build(BuildContext context) {
    final author = widget.post['author'];
    final user = author is Map<String, dynamic> ? author : {};
    final name = user['fullName']?.toString() ?? 'Kullanıcı';
    final username = user['username']?.toString() ?? '';
    final userId = user['_id']?.toString();
    final title = user['title']?.toString() ?? '';
    final postId = widget.post['_id']?.toString() ?? '';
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
                radius: 18,
                backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                child: Text(
                  name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    color: AppColors.anaRenk,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: userId == null
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => KullaniciProfiliScreen(
                              adSoyad: name,
                              kullaniciAdi: '@$username',
                              unvan: title,
                              kisaltma: name.isEmpty
                                  ? '?'
                                  : name.substring(0, 1).toUpperCase(),
                              userId: userId,
                            ),
                          ),
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        [if (title.isNotEmpty) title, _timeLabel()].join(' • '),
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.post['content']?.toString() ?? '',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              InkWell(
                onTap: _isUpdatingLike ? null : _toggleLike,
                child: Row(
                  children: [
                    Icon(
                      _isLiked ? Icons.favorite : Icons.favorite_border,
                      size: 18,
                      color: _isLiked
                          ? AppColors.hataAna
                          : AppColors.yaziIkincil,
                    ),
                    const SizedBox(width: 4),
                    Text('$_likesCount'),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: () => _openComments(postId),
                child: Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 18,
                      color: AppColors.yaziIkincil,
                    ),
                    const SizedBox(width: 4),
                    Text('$_commentsCount'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
