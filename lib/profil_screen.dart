import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';
import 'ayarlar_screen.dart';
import 'kaydedilenler_screen.dart';
import 'kullanici_profili_screen.dart';
import 'medya_secici.dart';
import 'moderasyon_screen.dart';

String _avatarPreferenceKey(String userId) => 'profile_avatar_bytes_$userId';
String _avatarMimePreferenceKey(String userId) => 'profile_avatar_mime_$userId';
String _avatarNamePreferenceKey(String userId) => 'profile_avatar_name_$userId';

Future<void> _removeStoredAvatar(SharedPreferences preferences, String userId) async {
  await preferences.remove(_avatarPreferenceKey(userId));
  await preferences.remove(_avatarMimePreferenceKey(userId));
  await preferences.remove(_avatarNamePreferenceKey(userId));
}

class ProfilVerisi {
  static String ad = '';
  static String kullaniciAdi = '';
  static String unvan = '';
  static String hakkimda = '';
  static String github = '';
}

/// Kendi Profil Ekranı
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  Map<String, dynamic> _user = {};
  Map<String, List<Map<String, dynamic>>> _social = {
    'followers': [],
    'following': [],
  };
  List<Map<String, dynamic>> _projects = [];
  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;
  String? _error;
  Uint8List? _avatarBytes;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final user = await KariyerApi.currentUser();
      final social = await KariyerApi.mySocial();
      final projects = await KariyerApi.projects();
      final posts = await KariyerApi.posts();
      final userId = user['_id']?.toString();
      Uint8List? localAvatar;
      if (userId != null && userId.isNotEmpty) {
        final preferences = await SharedPreferences.getInstance();
        final encoded = preferences.getString(_avatarPreferenceKey(userId));
        if (encoded != null) {
          try {
            localAvatar = base64Decode(encoded);
          } on FormatException {
            await _removeStoredAvatar(preferences, userId);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _user = user;
        _avatarBytes = localAvatar;
        _social = social;
        _projects = projects.where((project) {
          final owner = project['owner'];
          return owner is Map<String, dynamic> &&
              owner['_id']?.toString() == userId;
        }).toList();
        _posts = posts.where((post) {
          final author = post['author'];
          return author is Map<String, dynamic> &&
              author['_id']?.toString() == userId;
        }).toList();
        _isLoading = false;
      });
      ProfilVerisi.ad = user['fullName']?.toString() ?? '';
      ProfilVerisi.kullaniciAdi = '@${user['username'] ?? ''}';
      ProfilVerisi.unvan = user['title']?.toString() ?? '';
      ProfilVerisi.hakkimda = user['bio']?.toString() ?? '';
      ProfilVerisi.github = user['githubUrl']?.toString() ?? '';
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _selectAvatar() async {
    final choice = await showMediaPickerSheet(context, includeFiles: false);
    if (choice == null || !mounted) return;
    final image = await pickMedia(context, choice);
    if (image == null || !mounted) return;
    if (!kIsWeb && image.path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seçilen fotoğraf açılamadı.')),
      );
      return;
    }
    setState(() => _avatarBytes = image.bytes);
    try {
      final userId = _user['_id']?.toString();
      if (userId != null && userId.isNotEmpty) {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(
          _avatarPreferenceKey(userId),
          base64Encode(image.bytes),
        );
        await preferences.setString(_avatarMimePreferenceKey(userId), image.mimeType);
        await preferences.setString(_avatarNamePreferenceKey(userId), image.name);
      }
      final user = await KariyerApi.uploadAvatar(
        path: kIsWeb ? null : image.path,
        bytes: image.bytes,
        fileName: image.name,
        mimeType: image.mimeType,
      );
      final id = userId;
      if (id != null && id.isNotEmpty) {
        final preferences = await SharedPreferences.getInstance();
        await _removeStoredAvatar(preferences, id);
      }
      if (mounted) {
        setState(() => _user = {..._user, ...user});
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
              SnackBar(content: Text('${error.message} Fotoğraf bu cihazda saklandı.')),
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _user['fullName']?.toString() ?? '';
    final username = '@${_user['username'] ?? ''}';
    final title = _user['title']?.toString() ?? '';
    final bio = _user['bio']?.toString() ?? '';
    final github = _user['githubUrl']?.toString() ?? '';
    final skills = _user['skills'] is List
        ? (_user['skills'] as List).map((skill) => skill.toString()).toList()
        : <String>[];
    final initials = name.isEmpty ? '?' : name[0].toUpperCase();
    final avatarUrl = _user['avatarUrl']?.toString() ?? '';
    ImageProvider<Object>? avatarImage;
    if (_avatarBytes != null) {
      avatarImage = MemoryImage(_avatarBytes!);
    } else if (avatarUrl.isNotEmpty) {
      avatarImage = NetworkImage(KariyerApi.mediaUrl(avatarUrl));
    }
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        title: Text(
          username,
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.settings_outlined, color: AppColors.yaziAna),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AyarlarScreen()),
              );
            },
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
                    onPressed: _loadProfile,
                    child: const Text('Yeniden dene'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Üst Profil Kartı
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _selectAvatar,
                        child: CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                          foregroundImage: avatarImage,
                          onForegroundImageError: avatarImage == null
                              ? null
                              : (_, _) {},
                          child: Text(
                            initials,
                            style: TextStyle(
                              color: AppColors.anaRenk,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        name,
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _istatistik(
                            context,
                            '${_social['followers']?.length ?? 0}',
                            'Takipçi',
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TakipListesiScreen(
                                  kullaniciAdi: username,
                                  baslangicSekme: 0,
                                  isCurrentUser: true,
                                ),
                              ),
                            ),
                          ),
                          _istatistik(
                            context,
                            '${_social['following']?.length ?? 0}',
                            'Takip',
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TakipListesiScreen(
                                  kullaniciAdi: username,
                                  baslangicSekme: 1,
                                  isCurrentUser: true,
                                ),
                              ),
                            ),
                          ),
                          _istatistik(
                            context,
                            '${_projects.length}',
                            'Proje',
                            () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ProfilDuzenleScreen(),
                              ),
                            );
                            if (mounted) _loadProfile();
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: AppColors.yaziPasif),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Profili Düzenle',
                            style: TextStyle(
                              color: AppColors.yaziAna,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.bookmarks_outlined,
                      color: AppColors.anaRenk,
                    ),
                    title: Text(
                      'Kaydedilenler',
                      style: TextStyle(
                        color: AppColors.yaziAna,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Kaydettiğin proje ve gönderiler',
                      style: TextStyle(color: AppColors.yaziIkincil),
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      color: AppColors.yaziIkincil,
                    ),
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const KaydedilenlerScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Hakkımda
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hakkımda',
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bio.isEmpty ? 'Henüz bir biyografi eklenmemiş.' : bio,
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: skills
                            .map(
                              (y) => Chip(
                                label: Text(
                                  y,
                                  style: TextStyle(
                                    color: AppColors.anaRenk,
                                    fontSize: 12,
                                  ),
                                ),
                                backgroundColor: AppColors.anaRenk.withOpacity(
                                  0.1,
                                ),
                                side: BorderSide.none,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GitHub',
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.link, size: 16, color: AppColors.anaRenk),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              github.isEmpty
                                  ? 'GitHub profili eklenmemiş.'
                                  : github,
                              style: TextStyle(
                                color: AppColors.anaRenk,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Son Projeler',
                        style: TextStyle(
                          color: AppColors.yaziAna,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_projects.isEmpty)
                        Text(
                          'Henüz proje paylaşılmamış.',
                          style: TextStyle(color: AppColors.yaziIkincil),
                        )
                      else
                        ..._projects.take(2).map((project) {
                          final stack =
                              project['techStack'] as List? ?? const [];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ProjeSatiri(
                              baslik: project['title']?.toString() ?? '',
                              aciklama: stack
                                  .map((item) => item.toString())
                                  .join(' • '),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Paylaşımlar',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_posts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Henüz gönderi paylaşılmamış.',
                      style: TextStyle(color: AppColors.yaziIkincil),
                    ),
                  )
                else
                  ..._posts.map(
                    (post) => Card(
                      color: AppColors.kartYuzey,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          post['content']?.toString() ?? '',
                          style: TextStyle(color: AppColors.yaziAna),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _istatistik(
    BuildContext context,
    String sayi,
    String etiket,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            sayi,
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            etiket,
            style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ProjeSatiri extends StatelessWidget {
  const _ProjeSatiri({required this.baslik, required this.aciklama});

  final String baslik;
  final String aciklama;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          baslik,
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(aciklama, style: TextStyle(color: AppColors.yaziIkincil)),
      ],
    );
  }
}

/// Profili Düzenle Ekranı
class ProfilDuzenleScreen extends StatefulWidget {
  const ProfilDuzenleScreen({super.key});

  @override
  State<ProfilDuzenleScreen> createState() => _ProfilDuzenleScreenState();
}

class _ProfilDuzenleScreenState extends State<ProfilDuzenleScreen> {
  final _adController = TextEditingController(text: ProfilVerisi.ad);
  final _unvanController = TextEditingController(text: ProfilVerisi.unvan);
  final _hakkimdaController = TextEditingController(
    text: ProfilVerisi.hakkimda,
  );
  final _githubController = TextEditingController(text: ProfilVerisi.github);
  final _skillsController = TextEditingController();
  bool _isLoading = false;
  bool _isSaving = false;
  String? _avatarUrl;
  Uint8List? _avatarBytes;
  String? _avatarPath;
  String? _avatarName;
  String? _avatarMimeType;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final user = await KariyerApi.currentUser();
      if (!mounted) return;
      _userId = user['_id']?.toString();
      final encoded = _userId == null
          ? null
          : (await SharedPreferences.getInstance()).getString(
              _avatarPreferenceKey(_userId!),
            );
      final preferences = await SharedPreferences.getInstance();
      Uint8List? localAvatar;
      if (encoded != null) {
        try {
          localAvatar = base64Decode(encoded);
        } on FormatException {
          await _removeStoredAvatar(preferences, _userId!);
        }
      }
      _avatarMimeType = _userId == null
          ? null
          : preferences.getString(_avatarMimePreferenceKey(_userId!));
      _avatarName = _userId == null
          ? null
          : preferences.getString(_avatarNamePreferenceKey(_userId!));
      _adController.text = user['fullName']?.toString() ?? '';
      _avatarUrl = user['avatarUrl']?.toString();
      _avatarBytes = localAvatar;
      _unvanController.text = user['title']?.toString() ?? '';
      _hakkimdaController.text = user['bio']?.toString() ?? '';
      _githubController.text = user['githubUrl']?.toString() ?? '';
      final skills = user['skills'];
      if (skills is List) {
        _skillsController.text = skills
            .map((skill) => skill.toString())
            .join(', ');
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectAvatar() async {
    final choice = await showMediaPickerSheet(context, includeFiles: false);
    if (choice == null || !mounted) return;
    final image = await pickMedia(context, choice);
    if (image == null || !mounted) return;
    if (!kIsWeb && image.path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seçilen fotoğraf açılamadı.')),
      );
      return;
    }
    setState(() {
      _avatarBytes = image.bytes;
      _avatarPath = image.path;
      _avatarName = image.name;
      _avatarMimeType = image.mimeType;
    });
  }

  Future<void> _saveProfile() async {
    final fullName = _adController.text.trim();
    final title = _unvanController.text.trim();
    if (fullName.isEmpty || title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ad ve ünvan alanları boş bırakılamaz.')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      await KariyerApi.updateProfile({
        'fullName': fullName,
        'title': title,
        'bio': _hakkimdaController.text.trim(),
        'githubUrl': _githubController.text.trim(),
        'skills': _skillsController.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toList(),
      });
      var avatarSavedLocally = false;
      if (_avatarBytes != null) {
        try {
          final user = await KariyerApi.uploadAvatar(
            path: kIsWeb ? null : _avatarPath,
            bytes: _avatarBytes,
            fileName: _avatarName ?? 'profile-avatar.jpg',
            mimeType: _avatarMimeType ?? 'image/jpeg',
          );
          _avatarUrl = user['avatarUrl']?.toString();
          final userId = _userId;
          if (userId != null && userId.isNotEmpty) {
            final preferences = await SharedPreferences.getInstance();
            await _removeStoredAvatar(preferences, userId);
          }
        } on KariyerApiException catch (error) {
          avatarSavedLocally = true;
          final userId = _userId;
          if (userId != null && userId.isNotEmpty) {
            final preferences = await SharedPreferences.getInstance();
            await preferences.setString(
              _avatarPreferenceKey(userId),
              base64Encode(_avatarBytes!),
            );
            await preferences.setString(
              _avatarMimePreferenceKey(userId),
              _avatarMimeType ?? 'image/jpeg',
            );
            await preferences.setString(
              _avatarNamePreferenceKey(userId),
              _avatarName ?? 'profile-avatar.jpg',
            );
          }
          debugPrint('[Profil] Avatar API yüklemesi başarısız: ${error.message}');
        }
      }
      ProfilVerisi.ad = fullName;
      ProfilVerisi.unvan = title;
      ProfilVerisi.hakkimda = _hakkimdaController.text.trim();
      ProfilVerisi.github = _githubController.text.trim();
      if (mounted) {
        Navigator.pop(context, true);
        if (avatarSavedLocally) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profil fotoğrafı bu cihazda saklandı.'),
            ),
          );
        }
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _adController.dispose();
    _unvanController.dispose();
    _hakkimdaController.dispose();
    _githubController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider<Object>? avatarImage;
    if (_avatarBytes != null) {
      avatarImage = MemoryImage(_avatarBytes!);
    } else if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
      avatarImage = NetworkImage(KariyerApi.mediaUrl(_avatarUrl!));
    }
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Profili Düzenle',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                InkWell(
                  onTap: _isSaving ? null : _selectAvatar,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.kartYuzey,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.yaziPasif),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: const Color(0xFFE0EAFE),
                          foregroundImage: avatarImage,
                          onForegroundImageError: avatarImage == null
                              ? null
                              : (_, _) {},
                          child: Icon(Icons.person, color: AppColors.anaRenk),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Profil fotoğrafı',
                                style: TextStyle(
                                  color: AppColors.yaziAna,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Profil fotoğrafı seçin',
                                style: TextStyle(
                                  color: AppColors.anaRenk,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.camera_alt_outlined,
                          color: AppColors.yaziIkincil,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _alan('Ad Soyad', _adController),
                const SizedBox(height: 12),
                _alan('Ünvan', _unvanController),
                const SizedBox(height: 12),
                _alan('Hakkımda', _hakkimdaController, maxLines: 3),
                const SizedBox(height: 12),
                _alan('GitHub Link', _githubController),
                const SizedBox(height: 12),
                _alan('Yetenekler (virgülle ayırın)', _skillsController),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isLoading || _isSaving ? null : _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.anaRenk,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : const Text('Değişiklikleri Kaydet'),
                ),
              ],
            ),
    );
  }

  Widget _alan(
    String etiket,
    TextEditingController controller, {
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiket,
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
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
      ],
    );
  }
}

/// Takipçiler ve Takip Ettiklerim Ekranı
class TakipListesiScreen extends StatefulWidget {
  final int baslangicSekme;
  final String kullaniciAdi;
  final String takipciSayisi;
  final String takipSayisi;
  final String? userId;
  final bool isCurrentUser;
  final bool useDemoData;

  const TakipListesiScreen({
    super.key,
    this.baslangicSekme = 0,
    this.kullaniciAdi = '@ahmetdemir32',
    this.takipciSayisi = '172',
    this.takipSayisi = '97',
    this.userId,
    this.isCurrentUser = true,
    this.useDemoData = false,
  });

  @override
  State<TakipListesiScreen> createState() => _TakipListesiScreenState();
}

class _TakipListesiScreenState extends State<TakipListesiScreen> {
  final _aramaController = TextEditingController();
  final Set<String> _followingIds = {};
  final Set<String> _pendingFollowIds = {};
  bool _isLoading = false;
  String? _loadError;
  final List<Map<String, Object>> _takipciler = [
    {
      'ad': 'Selin Kaya',
      'kullanici': '@selinkaya_02',
      'rol': 'Arka Uç Geliştiricisi',
    },
    {
      'ad': 'Nurdane Gündoğan',
      'kullanici': '@nurdane_g',
      'rol': 'Ön Yüz Geliştiricisi',
    },
    {
      'ad': 'Nazlı Yılmaz',
      'kullanici': '@nazliylmaz',
      'rol': 'Arka Uç Geliştiricisi',
    },
    {
      'ad': 'Suna Bingöl',
      'kullanici': '@sunabingol',
      'rol': 'Sızma Testi Uzmanı',
    },
    {
      'ad': 'Dilara Eroğlu',
      'kullanici': '@dilara.dev',
      'rol': 'Yazılım Mühendisi',
    },
  ];
  final List<Map<String, Object>> _takipEdilenler = [
    {
      'ad': 'Selin Kaya',
      'kullanici': '@selinkaya_02',
      'rol': 'Arka Uç Geliştiricisi',
    },
    {
      'ad': 'Nurdane Gündoğan',
      'kullanici': '@nurdane_g',
      'rol': 'Ön Yüz Geliştiricisi',
    },
    {
      'ad': 'Nazlı Yılmaz',
      'kullanici': '@nazliylmaz',
      'rol': 'Arka Uç Geliştiricisi',
    },
    {
      'ad': 'Suna Bingöl',
      'kullanici': '@sunabingol',
      'rol': 'Sızma Testi Uzmanı',
    },
  ];

  @override
  void initState() {
    super.initState();
    if (!widget.useDemoData) _loadPeople();
  }

  @override
  void dispose() {
    _aramaController.dispose();
    super.dispose();
  }

  Future<void> _loadPeople() async {
    if (!widget.isCurrentUser && widget.userId == null) {
      setState(() {
        _isLoading = false;
        _loadError = 'Bu profilin takip listesi için kullanıcı bilgisi yok.';
        _takipciler.clear();
        _takipEdilenler.clear();
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final profileSocial = widget.isCurrentUser
          ? await KariyerApi.mySocial()
          : await KariyerApi.user(widget.userId!);
      final mySocial = widget.isCurrentUser
          ? profileSocial
          : await KariyerApi.mySocial();
      final followers = _toPeople(profileSocial['followers']);
      final following = _toPeople(profileSocial['following']);
      final myFollowing = mySocial['following'];

      if (!mounted) return;
      setState(() {
        _takipciler
          ..clear()
          ..addAll(followers);
        _takipEdilenler
          ..clear()
          ..addAll(following);
        _followingIds
          ..clear()
          ..addAll(
            myFollowing
                .map((person) => person['_id']?.toString())
                .whereType<String>(),
          );
        _isLoading = false;
      });
    } on KariyerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _takipciler.clear();
        _takipEdilenler.clear();
        _loadError = error.message;
        _isLoading = false;
      });
    }
  }

  List<Map<String, Object>> _toPeople(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((person) {
          final name = person['fullName']?.toString() ?? 'BuildLab kullanıcısı';
          final username = person['username']?.toString() ?? '';
          return <String, Object>{
            'id': person['_id']?.toString() ?? '',
            'ad': name,
            'kullanici': username.startsWith('@') ? username : '@$username',
            'rol': person['role']?.toString() ?? 'Geliştirici',
          };
        })
        .toList(growable: false);
  }

  List<Map<String, Object>> _gorunenKisiler(List<Map<String, Object>> kisiler) {
    final arama = _aramaController.text.toLowerCase();
    return kisiler.where((kisi) {
      return (kisi['ad']! as String).toLowerCase().contains(arama) ||
          (kisi['kullanici']! as String).toLowerCase().contains(arama);
    }).toList();
  }

  bool _takipEdiliyor(Map<String, Object> kisi) {
    if (widget.useDemoData) {
      return _takipEdilenler.any(
        (person) => person['kullanici'] == kisi['kullanici'],
      );
    }
    return _followingIds.contains(kisi['id']?.toString());
  }

  Future<void> _takipDurumunuDegistir(
    Map<String, Object> kisi, {
    required bool takipci,
  }) async {
    final kullanici = kisi['kullanici']! as String;
    if (widget.useDemoData) {
      setState(() {
        if (_takipEdiliyor(kisi)) {
          _takipEdilenler.removeWhere((item) => item['kullanici'] == kullanici);
        } else if (takipci) {
          _takipEdilenler.add(kisi);
        }
      });
      return;
    }

    final id = kisi['id']?.toString() ?? '';
    if (id.isEmpty || _pendingFollowIds.contains(id)) return;
    final followed = !_followingIds.contains(id);
    setState(() => _pendingFollowIds.add(id));
    try {
      await KariyerApi.follow(id, followed: followed);
      if (!mounted) return;
      setState(() {
        if (followed) {
          _followingIds.add(id);
          if (!_takipEdilenler.any((person) => person['id'] == id)) {
            _takipEdilenler.add(kisi);
          }
        } else {
          _followingIds.remove(id);
          _takipEdilenler.removeWhere((person) => person['id'] == id);
        }
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _pendingFollowIds.remove(id));
    }
  }

  Future<void> _engelle(Map<String, Object> kisi) async {
    final ad = kisi['ad']! as String;
    final kullanici = kisi['kullanici']! as String;
    final onay = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$kullanici adlı kullanıcıyı engellemek istiyor musunuz?'),
        content: const Text(
          'Engellediğiniz kişilerin profil ve projelerini göremezsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.hataAna),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );
    if (onay != true) return;
    if (widget.useDemoData) {
      if (!blockedUsers.any((item) => item['kullanici'] == kullanici)) {
        blockedUsers.add({'ad': ad, 'kullanici': kullanici});
      }
    } else {
      final id = kisi['id']?.toString();
      if (id == null || id.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu kullanıcı sunucuda bulunamadı.')),
        );
        return;
      }
      try {
        await KariyerApi.blockUser(id, blocked: true);
      } on KariyerApiException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
        return;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$kullanici engellendi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.baslangicSekme,
      child: Scaffold(
        backgroundColor: AppColors.arkaPlan,
        appBar: AppBar(
          backgroundColor: AppColors.arkaPlan,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.yaziAna),
          title: Text(
            widget.kullaniciAdi,
            style: TextStyle(color: AppColors.yaziAna),
          ),
          bottom: TabBar(
            labelColor: AppColors.anaRenk,
            unselectedLabelColor: AppColors.yaziIkincil,
            indicatorColor: AppColors.anaRenk,
            tabs: [
              Tab(
                text:
                    '${widget.useDemoData ? widget.takipciSayisi : _takipciler.length} Takipçi',
              ),
              Tab(
                text:
                    '${widget.useDemoData ? widget.takipSayisi : _takipEdilenler.length} Takip',
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _aramaController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'İsim veya kullanıcı adı ara...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: AppColors.kartYuzey,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.yaziPasif),
                  ),
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _kisiListesi(_gorunenKisiler(_takipciler), takipci: true),
                  _kisiListesi(
                    _gorunenKisiler(_takipEdilenler),
                    takipci: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kisiListesi(
    List<Map<String, Object>> kisiler, {
    required bool takipci,
  }) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.yaziIkincil),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _loadPeople,
                child: const Text('Yeniden dene'),
              ),
            ],
          ),
        ),
      );
    }
    if (kisiler.isEmpty) {
      return Center(
        child: Text(
          takipci
              ? 'Aramana uygun takipçi bulunamadı.'
              : 'Aramana uygun takip edilen kişi bulunamadı.',
          style: TextStyle(color: AppColors.yaziIkincil),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: kisiler.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final kisi = kisiler[index];
        final ad = kisi['ad']! as String;
        final kullanici = kisi['kullanici']! as String;
        final takipEdiliyor = _takipEdiliyor(kisi);
        final kisaltma = ad
            .split(' ')
            .take(2)
            .map((parca) => parca[0])
            .join()
            .toUpperCase();
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => KullaniciProfiliScreen(
                adSoyad: ad,
                kullaniciAdi: kullanici,
                unvan: kisi['rol']! as String,
                kisaltma: kisaltma,
                userId: kisi['id']?.toString(),
              ),
            ),
          ),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.kartYuzey,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.yaziPasif),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                  child: Text(
                    kisaltma.substring(0, 1),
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
                        ),
                      ),
                      Text(
                        kisi['rol']! as String,
                        style: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: _pendingFollowIds.contains(kisi['id']?.toString())
                      ? null
                      : () => _takipDurumunuDegistir(kisi, takipci: takipci),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.anaRenk),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(
                    takipci
                        ? (takipEdiliyor ? 'Takip Ediliyor' : 'Takip Et')
                        : 'Takibi Bırak',
                    style: TextStyle(color: AppColors.anaRenk, fontSize: 11),
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (action) {
                    if (action == 'report') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SikayetEtScreen(
                            targetId: kisi['id']?.toString(),
                          ),
                        ),
                      );
                    } else {
                      _engelle(kisi);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'report', child: Text('Şikâyet Et')),
                    PopupMenuItem(
                      value: 'block',
                      child: Text('Kullanıcıyı Engelle'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
