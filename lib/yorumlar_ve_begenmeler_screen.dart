import 'package:flutter/material.dart';

import 'api.dart';
import 'alt_menu.dart';
import 'app_theme.dart';
import 'kullanici_profili_screen.dart';

/// 7. Yorumlar ve Yorum Yanıtlama Ekranı
class YorumlarScreen extends StatefulWidget {
  const YorumlarScreen({super.key, this.postId, this.projectId})
    : assert(postId == null || projectId == null);

  final String? postId;
  final String? projectId;

  @override
  State<YorumlarScreen> createState() => _YorumlarScreenState();
}

class _YorumlarScreenState extends State<YorumlarScreen> {
  final _yorumController = TextEditingController();
  final List<Map<String, dynamic>> _yorumlar = [];
  Map<String, dynamic>? _post;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isLiking = false;
  String? _currentUserId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  Future<void> _loadComments() async {
    final postId = widget.postId;
    final projectId = widget.projectId;
    if (postId == null && projectId == null) {
      setState(() {
        _error = 'Gönderi kimliği bulunamadı.';
        _isLoading = false;
      });
      return;
    }
    try {
      final currentUser = await KariyerApi.currentUser();
      _currentUserId = currentUser['_id']?.toString();
    } on KariyerApiException catch (error) {
      debugPrint('[Yorumlar] Oturum sahibi alınamadı: ${error.message}');
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final post = postId != null
          ? await KariyerApi.post(postId)
          : await KariyerApi.project(projectId!);
      final comments = post['comments'];
      final loaded = <Map<String, dynamic>>[];
      if (comments is List) {
        for (final comment in comments) {
          if (comment is! Map<String, dynamic>) continue;
          final author = comment['user'];
          final user = author is Map<String, dynamic> ? author : {};
          final username = user['username']?.toString() ?? 'Kullanıcı';
          final fullName = user['fullName']?.toString() ?? username;
          loaded.add({
            'commentId': comment['_id']?.toString(),
            'userId': user['_id']?.toString(),
            'kullanici': username,
            'adSoyad': fullName,
            'kisaltma': fullName.isEmpty ? '?' : fullName[0].toUpperCase(),
            'yorum': comment['text']?.toString() ?? '',
            'zaman': _relativeTime(comment['createdAt']),
          });
        }
      }
      if (mounted) {
        setState(() {
          _post = post;
          _yorumlar
            ..clear()
            ..addAll(loaded);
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

  String _relativeTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final elapsed = DateTime.now().difference(date.toLocal());
    if (elapsed.inHours > 0) return '${elapsed.inHours} sa';
    if (elapsed.inMinutes > 0) return '${elapsed.inMinutes} dk';
    return 'şimdi';
  }

  Future<void> _submitComment() async {
    final text = _yorumController.text.trim();
    final postId = widget.postId;
    final projectId = widget.projectId;
    if (text.isEmpty ||
        (postId == null && projectId == null) ||
        _isSubmitting) {
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      if (postId != null) {
        await KariyerApi.addPostComment(postId, text: text);
      } else {
        await KariyerApi.addProjectComment(projectId!, text: text);
      }
      _yorumController.clear();
      await _loadComments();
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _moderateComment(
    Map<String, dynamic> item,
    String action,
  ) async {
    final userId = item['userId']?.toString();
    final commentId = item['commentId']?.toString();
    if (action == 'delete') {
      if (userId == null || userId != _currentUserId) return;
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
      if (confirmed != true || commentId == null || !mounted) return;
      try {
        final postId = widget.postId;
        if (postId != null) {
          await KariyerApi.deletePostComment(postId, commentId);
        } else {
          await KariyerApi.deleteProjectComment(widget.projectId!, commentId);
        }
        if (!mounted) return;
        setState(() {
          _yorumlar.removeWhere((comment) => comment['commentId'] == commentId);
          final post = _post;
          if (post != null) post['comments'] = _yorumlar;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Yorum silindi.')));
      } on KariyerApiException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
      return;
    }
    if (action == 'report') {
      if (commentId == null || commentId.isEmpty) return;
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
      if (reason == null) return;
      try {
        await KariyerApi.report(
          targetType: 'comment',
          targetId: commentId,
          reason: reason,
          details: 'Yorum: ${item['yorum']}',
        );
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Şikayetiniz alındı.')));
        }
      } on KariyerApiException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
      return;
    }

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
      setState(
        () => _yorumlar.removeWhere(
          (comment) => comment['userId']?.toString() == userId,
        ),
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kullanıcı engellendi.')));
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _toggleLike() async {
    final post = _post;
    final postId = widget.postId;
    if (post == null || postId == null || _isLiking) return;
    setState(() => _isLiking = true);
    try {
      final result = await KariyerApi.setPostLiked(
        postId,
        liked: post['isLiked'] != true,
      );
      if (mounted) {
        setState(() {
          post['isLiked'] = result['isLiked'] == true;
          post['likesCount'] = result['likesCount'];
          if (result['likes'] is List) post['likes'] = result['likes'];
        });
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLiking = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadLikers() async {
    final likes = _post?['likes'] as List? ?? const [];
    final likers = <Map<String, dynamic>>[];
    for (final like in likes) {
      Map<String, dynamic>? user;
      String? userId;
      if (like is Map<String, dynamic>) {
        final nestedUser = like['user'];
        if (nestedUser is Map<String, dynamic>) {
          user = nestedUser;
          userId = nestedUser['_id']?.toString();
        } else {
          user = like;
          userId = (nestedUser ?? like['userId'] ?? like['_id'])?.toString();
        }
      } else if (like is String) {
        userId = like;
      }

      if (user != null &&
          (user['fullName'] != null || user['username'] != null)) {
        likers.add(user);
      } else if (userId != null && userId.isNotEmpty) {
        likers.add(await KariyerApi.user(userId));
      }
    }
    return likers;
  }

  Future<void> _showLikers() async {
    final likers = _loadLikers();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.kartYuzey,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.yaziPasif,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Beğenenler',
                style: TextStyle(
                  color: AppColors.yaziAna,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: likers,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    final error = snapshot.error;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        error is KariyerApiException
                            ? error.message
                            : 'Beğenenler yüklenemedi.',
                        style: TextStyle(color: AppColors.yaziIkincil),
                      ),
                    );
                  }
                  final users = snapshot.data ?? const [];
                  if (users.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Henüz beğenen yok.',
                        style: TextStyle(color: AppColors.yaziIkincil),
                      ),
                    );
                  }
                  return Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: users.length,
                      separatorBuilder: (_, __) =>
                          Divider(color: AppColors.yaziPasif, height: 1),
                      itemBuilder: (context, index) {
                        final user = users[index];
                        final name =
                            user['fullName']?.toString() ??
                            user['username']?.toString() ??
                            'Kullanıcı';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.anaRenk.withValues(
                              alpha: 0.12,
                            ),
                            child: Text(
                              name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: TextStyle(
                                color: AppColors.anaRenk,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            name,
                            style: TextStyle(color: AppColors.yaziAna),
                          ),
                          subtitle: user['username'] == null
                              ? null
                              : Text(
                                  '@${user['username']}',
                                  style: TextStyle(
                                    color: AppColors.yaziIkincil,
                                  ),
                                ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _yorumController.dispose();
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yorumlar',
              style: TextStyle(
                color: AppColors.yaziAna,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              '${_yorumlar.length} yorum',
              style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
            ),
          ],
        ),
        actions: [
          GestureDetector(
            onTap: _isLiking ? null : _toggleLike,
            onLongPress: _showLikers,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(
                    _post?['isLiked'] == true
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: _post?['isLiked'] == true
                        ? AppColors.anaRenk
                        : AppColors.yaziIkincil,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${_post?['likesCount'] ?? (_post?['likes'] as List? ?? const []).length}',
                    style: TextStyle(color: AppColors.yaziAna),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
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
                          onPressed: _loadComments,
                          child: const Text('Yeniden dene'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: _yorumlar.length,
                    itemBuilder: (context, index) {
                      final item = _yorumlar[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.kartYuzey,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.yaziPasif),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _YorumSatiri(
                              kisaltma: item['kisaltma'] as String,
                              kullanici: item['kullanici'] as String,
                              yorum: item['yorum'] as String,
                              zaman: item['zaman'] as String,
                              trailingAction: PopupMenuButton<String>(
                                onSelected: (action) =>
                                    _moderateComment(item, action),
                                itemBuilder: (_) {
                                  final isOwn =
                                      _currentUserId != null &&
                                      item['userId']?.toString() ==
                                          _currentUserId;
                                  return [
                                    PopupMenuItem(
                                      value: isOwn ? 'delete' : 'report',
                                      child: Text(
                                        isOwn ? 'Yorumu Sil' : 'Şikâyet Et',
                                      ),
                                    ),
                                    if (!isOwn)
                                      const PopupMenuItem(
                                        value: 'block',
                                        child: Text('Kullanıcıyı Engelle'),
                                      ),
                                  ];
                                },
                              ),
                              onProfileTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => KullaniciProfiliScreen(
                                    adSoyad: item['adSoyad'] as String,
                                    kullaniciAdi: '@${item['kullanici']}',
                                    unvan: 'Yazılım Geliştirici',
                                    kisaltma: item['kisaltma'] as String,
                                    userId: item['userId'] as String?,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          // Yanıtlanıyor Çubuğu
          // Yorum Yazma Alanı
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.kartYuzey,
              border: Border(top: BorderSide(color: AppColors.yaziPasif)),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _yorumController,
                      decoration: InputDecoration(
                        hintText: 'Yorum yaz...',
                        hintStyle: TextStyle(color: AppColors.yaziIkincil),
                        filled: true,
                        fillColor: AppColors.arkaPlan,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: AppColors.yaziPasif),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: AppColors.yaziPasif),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.anaRenk,
                    child: IconButton(
                      icon: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 18,
                      ),
                      onPressed: _isSubmitting ? null : _submitComment,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: OrtakAltMenu(
        seciliIndex: 0,
        onTap: (index) => anaSekmeyeDon(context, index),
      ),
    );
  }
}

class _YorumSatiri extends StatelessWidget {
  final String kisaltma;
  final String kullanici;
  final String yorum;
  final String zaman;
  final VoidCallback onProfileTap;
  final Widget? trailingAction;

  const _YorumSatiri({
    required this.kisaltma,
    required this.kullanici,
    required this.yorum,
    required this.zaman,
    required this.onProfileTap,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onProfileTap,
          child: CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.anaRenk.withValues(alpha: 0.12),
            child: Text(
              kisaltma,
              style: TextStyle(
                color: AppColors.anaRenk,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onProfileTap,
                child: Text(
                  kullanici,
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                yorum,
                style: TextStyle(
                  color: AppColors.yaziAna,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text(
                    zaman,
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      fontSize: 11,
                    ),
                  ),
                  if (trailingAction != null) trailingAction!,
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 8. Beğenenler Ekranı
class BegenenlerScreen extends StatefulWidget {
  const BegenenlerScreen({super.key});

  @override
  State<BegenenlerScreen> createState() => _BegenenlerScreenState();
}

class _BegenenlerScreenState extends State<BegenenlerScreen> {
  final _kisiler = [
    {
      'ad': 'Selin Kaya',
      'kullanici': '@selinkaya_02',
      'rol': 'Backend Developer',
      'takip': false,
    },
    {
      'ad': 'Hatice Eroğlu',
      'kullanici': '@haticeeroglu',
      'rol': 'Yazılım Mühendisi',
      'takip': true,
    },
    {
      'ad': 'Nurdane Gündoğan',
      'kullanici': '@nurdane_g',
      'rol': 'Frontend Developer',
      'takip': false,
    },
    {
      'ad': 'Nazlı Yılmaz',
      'kullanici': '@nazliylmaz',
      'rol': 'Backend Developer',
      'takip': true,
    },
    {
      'ad': 'Suna Bingöl',
      'kullanici': '@sunabingol',
      'rol': 'Penetrasyon Testi Uzmanı',
      'takip': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Beğenenler',
              style: TextStyle(
                color: AppColors.yaziAna,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              '12 beğeni',
              style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: 'Kullanıcı ara...',
                hintStyle: TextStyle(color: AppColors.yaziIkincil),
                prefixIcon: Icon(Icons.search, color: AppColors.yaziIkincil),
                filled: true,
                fillColor: AppColors.kartYuzey,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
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
            Expanded(
              child: ListView.separated(
                itemCount: _kisiler.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final k = _kisiler[index];
                  final takipEdiliyor = k['takip'] as bool;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.kartYuzey,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.yaziPasif),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.anaRenk.withValues(
                            alpha: 0.12,
                          ),
                          child: Text(
                            k['ad'].toString().substring(0, 1),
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
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => KullaniciProfiliScreen(
                                      adSoyad: k['ad'] as String,
                                      kullaniciAdi: k['kullanici'] as String,
                                      unvan: k['rol'] as String,
                                      kisaltma: (k['ad'] as String)
                                          .split(' ')
                                          .map((part) => part[0])
                                          .take(2)
                                          .join(),
                                    ),
                                  ),
                                ),
                                child: Text(
                                  k['ad'] as String,
                                  style: TextStyle(
                                    color: AppColors.yaziAna,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                '${k['kullanici']} • ${k['rol']}',
                                style: TextStyle(
                                  color: AppColors.yaziIkincil,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        takipEdiliyor
                            ? OutlinedButton(
                                onPressed: () => setState(
                                  () => _kisiler[index]['takip'] = false,
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: AppColors.yaziPasif),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(
                                  'Takip Ediliyor',
                                  style: TextStyle(
                                    color: AppColors.yaziAna,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            : ElevatedButton(
                                onPressed: () => setState(
                                  () => _kisiler[index]['takip'] = true,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.anaRenk,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text(
                                  'Takip Et',
                                  style: TextStyle(fontSize: 12),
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
      ),
      bottomNavigationBar: OrtakAltMenu(
        seciliIndex: 0,
        onTap: (index) => anaSekmeyeDon(context, index),
      ),
    );
  }
}
