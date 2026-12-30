part of 'app_shell.dart';

void _viewProfilePhoto(BuildContext context, String url, String name) {
  if (url.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profil fotoğrafı eklenmemiş.')),
    );
    return;
  }
  Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(name)),
      body: Center(child: InteractiveViewer(
        minScale: 1, maxScale: 4,
        child: Image.network(url, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Text('Fotoğraf açılamadı.', style: TextStyle(color: Colors.white))),
      )),
    ),
  ));
}

class _ProfileOverview extends StatelessWidget {
  const _ProfileOverview({
    required this.profile,
    required this.posts,
    required this.isOwn,
    required this.onPost,
    required this.onLike,
    required this.onPeople,
    this.onEdit,
    this.onFollow,
    this.onMessage,
    this.busy = false,
  });
  final _Json profile;
  final List<_Json> posts;
  final bool isOwn, busy;
  final VoidCallback? onEdit, onFollow, onMessage;
  final ValueChanged<_Json> onPost, onLike;
  final ValueChanged<bool> onPeople;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = _string(profile['fullName'], 'Kullanıcı');
    final username = _string(profile['username']);
    final followers = profile['followers'] as List? ?? const [];
    final following = profile['following'] as List? ?? const [];
    final skills = profile['skills'] as List? ?? const [];
    final projects = (profile['projects'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final bio = _string(profile['bio']);
    final github = _string(profile['githubUrl']);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _viewProfilePhoto(context, _string(profile['avatarUrl']), name),
                    child: LabAvatar(
                      name: name,
                      url: _string(profile['avatarUrl']),
                      radius: 33,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          _string(profile['role']),
                          style: const TextStyle(color: labMuted, fontSize: 13),
                        ),
                        if (username.isNotEmpty)
                          Text(
                            '@$username',
                            style: const TextStyle(
                              color: labMuted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isOwn)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onEdit,
                    child: const Text('Profili Düzenle'),
                  ),
                )
              else if (profile['isSelf'] != true)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy ? null : onFollow,
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: Text(
                          profile['followed'] == true
                              ? 'Takip ediliyor'
                              : 'Takip et',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onMessage,
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Mesaj'),
                      ),
                    ),
                  ],
                ),
              if (!isOwn) ...[
                const Divider(height: 22),
                _ProfileCounts(
                  followers:
                      (profile['followersCount'] as num?)?.toInt() ??
                      followers.length,
                  following: following.length,
                  onPeople: onPeople,
                  projects: projects.length,
                ),
              ],
            ],
          ),
        ),
        if (isOwn) ...[
          const SizedBox(height: 12),
          LabPanel(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _ProfileCounts(
              followers:
                  (profile['followersCount'] as num?)?.toInt() ??
                  followers.length,
              following: following.length,
              onPeople: onPeople,
              projects: projects.length,
            ),
          ),
        ],
        if (bio.isNotEmpty || skills.isNotEmpty) ...[
          const SizedBox(height: 12),
          LabPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hakkımda',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    bio,
                    style: const TextStyle(color: labMuted, height: 1.45),
                  ),
                ],
                if (skills.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final skill in skills)
                        Chip(
                          label: Text(skill.toString()),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        if (github.isNotEmpty) ...[
          const SizedBox(height: 12),
          LabPanel(
            child: Row(
              children: [
                Icon(Icons.link, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'GitHub',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        github,
                        style: TextStyle(color: colors.primary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (projects.isNotEmpty) ...[
          const SizedBox(height: 12),
          LabPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Son Projeler',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                for (final project in projects.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_string(project['title'])),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openProject(context, project),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Paylaşımlar',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        if (posts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Text(
              'Henüz paylaşım yok.',
              style: TextStyle(color: labMuted),
            ),
          ),
        for (final post in posts)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: _PostCard(
              post: isOwn ? {...post, 'isOwner': true} : post,
              liked: post['isLiked'] == true,
              onLike: () => onLike(post),
              onOpen: () => onPost(post),
            ),
          ),
      ],
    );
  }
}

class _ProfileCounts extends StatelessWidget {
  const _ProfileCounts({
    required this.followers,
    required this.following,
    required this.onPeople,
    this.projects,
  });
  final int followers, following;
  final int? projects;
  final ValueChanged<bool> onPeople;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          onTap: () => onPeople(true),
          child: _ProfileStat(label: 'Takipçi', value: '$followers'),
        ),
      ),
      const SizedBox(height: 32, child: VerticalDivider()),
      Expanded(
        child: InkWell(
          onTap: () => onPeople(false),
          child: _ProfileStat(label: 'Takip', value: '$following'),
        ),
      ),
      if (projects != null) ...[
        const SizedBox(height: 32, child: VerticalDivider()),
        Expanded(
          child: _ProfileStat(label: 'Proje', value: '$projects'),
        ),
      ],
    ],
  );
}

class _PeoplePage extends StatefulWidget {
  const _PeoplePage({required this.profile, required this.followers});
  final _Json profile;
  final bool followers;
  @override
  State<_PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<_PeoplePage> {
  late bool _followers = widget.followers;
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.profile['followers'] as List? ?? const [];
    final g = widget.profile['following'] as List? ?? const [];
    final people = (_followers ? f : g)
        .whereType<Map<String, dynamic>>()
        .where(
          (p) => ('${_string(p['fullName'])} ${_string(p['username'])}')
              .toLowerCase()
              .contains(_search.text.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(_followers ? 'Takipçiler' : 'Takip Ettiklerim'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text('${f.length} Takipçi')),
              ButtonSegment(value: false, label: Text('${g.length} Takip')),
            ],
            selected: {_followers},
            onSelectionChanged: (v) => setState(() {
              _followers = v.first;
              _search.clear();
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: _followers
                  ? 'Takipçilerde ara...'
                  : 'Takip edilenlerde ara...',
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 14),
          LabPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                if (people.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Kullanıcı bulunamadı.'),
                  ),
                for (final person in people)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: LabAvatar(
                      name: _string(person['fullName']),
                      url: _string(person['avatarUrl']),
                    ),
                    title: Text(
                      _string(person['fullName'], 'Kullanıcı'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _string(person['role']),
                      style: const TextStyle(color: labMuted),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openPerson(context, person),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void _openPerson(BuildContext context, _Json person) {
  final id = _string(person['_id']);
  if (id.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => PublicProfilePage(userId: id)),
  );
}

void _openPeople(BuildContext context, _Json profile, bool followers) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _PeoplePage(profile: profile, followers: followers),
    ),
  );
}

class _EditProfilePage extends StatefulWidget {
  const _EditProfilePage({required this.profile});
  final _Json profile;
  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  late final _name = TextEditingController(
    text: _string(widget.profile['fullName']),
  );
  late final _username = TextEditingController(
    text: _string(widget.profile['username']),
  );
  late final _bio = TextEditingController(text: _string(widget.profile['bio']));
  late final _github = TextEditingController(
    text: _string(widget.profile['githubUrl']),
  );
  late final _skills = TextEditingController(
    text: (widget.profile['skills'] as List? ?? const []).join(', '),
  );
  bool _saving = false;
  Uint8List? _avatarBytes;
  bool _removeAvatar = false;

  Future<void> _chooseAvatar(ImageSource source) async {
    try {
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 90,
      );
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute<Uint8List>(
          builder: (_) => _AvatarCropPage(bytes: bytes),
        ),
      );
      if (cropped != null && mounted)
        setState(() {
          _avatarBytes = cropped;
          _removeAvatar = false;
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fotoğraf açılamadı. Tekrar dene.')),
        );
    }
  }

  Future<void> _avatarOptions() async {
    final url = _removeAvatar ? '' : _string(widget.profile['avatarUrl']);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Profil fotoğrafı',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (_avatarBytes != null || url.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.visibility_outlined),
                title: const Text('Fotoğrafı görüntüle'),
                onTap: () => Navigator.pop(sheet, 'view'),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeriden seç'),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Fotoğraf çek'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            if (_avatarBytes != null || url.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Fotoğrafı kaldır',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'gallery' || action == 'camera') {
      await _chooseAvatar(
        action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
    } else if (action == 'remove') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Fotoğraf kaldırılsın mı?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Kaldır'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted)
        setState(() {
          _avatarBytes = null;
          _removeAvatar = true;
        });
    } else if (action == 'view') {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Profil fotoğrafı')),
            body: Center(
              child: InteractiveViewer(
                child: _avatarBytes != null
                    ? Image.memory(_avatarBytes!)
                    : Image.network(
                        url,
                        errorBuilder: (_, _, _) =>
                            const Text('Fotoğraf yüklenemedi.'),
                      ),
              ),
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _username, _bio, _github, _skills]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final result = await KariyerApi.updateProfile(
        idToken: token,
        avatarBytes: _avatarBytes,
        removeAvatar: _removeAvatar,
        profile: {
          'fullName': _name.text,
          'username': _username.text,
          'bio': _bio.text,
          'githubUrl': _github.text,
          'skills': _skills.text
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList(),
        },
      );
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'Profil kaydedilemedi.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profili Düzenle')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        LabPanel(
          child: Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: _saving ? null : _avatarOptions,
                child: _avatarBytes != null
                    ? CircleAvatar(
                        radius: 30,
                        backgroundImage: MemoryImage(_avatarBytes!),
                      )
                    : LabAvatar(
                        name: _name.text,
                        url: _removeAvatar
                            ? ''
                            : _string(widget.profile['avatarUrl']),
                        radius: 30,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Profil fotoğrafı',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _avatarOptions,
                      child: const Text('Fotoğrafı değiştir'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Profil bilgileri',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
              ),
              const SizedBox(height: 12),
              for (final entry in [
                ('Ad', _name),
                ('Kullanıcı Adı', _username),
                ('Hakkımda', _bio),
                ('GitHub Link', _github),
                ('Yetenekler', _skills),
              ]) ...[
                Text(
                  entry.$1,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 5),
                TextField(
                  controller: entry.$2,
                  maxLines: entry.$2 == _bio ? 4 : 1,
                  decoration: InputDecoration(
                    hintText: entry.$1 == 'Yetenekler'
                        ? 'Flutter, Java, ...'
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Kaydediliyor...' : 'Değişiklikleri Kaydet'),
        ),
      ),
    ),
  );
}

class _AvatarCropPage extends StatefulWidget {
  const _AvatarCropPage({required this.bytes});
  final Uint8List bytes;
  @override
  State<_AvatarCropPage> createState() => _AvatarCropPageState();
}

class _AvatarCropPageState extends State<_AvatarCropPage> {
  double _zoom = 1, _startZoom = 1;
  Offset _offset = Offset.zero,
      _startOffset = Offset.zero,
      _startFocal = Offset.zero;
  int _turns = 0;
  bool _busy = false;

  Offset _limit(Offset value) {
    final limit = (_zoom - 1) / 2;
    return Offset(value.dx.clamp(-limit, limit), value.dy.clamp(-limit, limit));
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final photo = _ComposerPhoto(bytes: widget.bytes)
        ..ratio = '1:1'
        ..turns = _turns
        ..zoom = _zoom;
      final bytes = await photo.render(maxSize: 512, offset: _offset);
      if (mounted) Navigator.pop(context, bytes);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fotoğraf düzenlenemedi. Başka bir fotoğraf seç.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Fotoğrafı ayarla'),
      actions: [
        TextButton(
          onPressed: _busy ? null : _finish,
          child: const Text('Bitti'),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Fotoğrafı sürükle veya yakınlaştır. Profilinde daire şeklinde görünecek.',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.maxWidth < constraints.maxHeight
                      ? constraints.maxWidth
                      : constraints.maxHeight;
                  return SizedBox.square(
                    dimension: size,
                    child: GestureDetector(
                      onScaleStart: (details) {
                        _startZoom = _zoom;
                        _startOffset = _offset;
                        _startFocal = details.localFocalPoint;
                      },
                      onScaleUpdate: (details) => setState(() {
                        _zoom = (_startZoom * details.scale).clamp(1.0, 3.0);
                        _offset = _limit(
                          _startOffset +
                              (details.localFocalPoint - _startFocal) / size,
                        );
                      }),
                      child: ClipOval(
                        child: Transform.translate(
                          offset: _offset * size,
                          child: Transform.scale(
                            scale: _zoom,
                            child: RotatedBox(
                              quarterTurns: _turns,
                              child: Image.memory(
                                widget.bytes,
                                fit: BoxFit.cover,
                                width: size,
                                height: size,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                const Icon(Icons.zoom_out),
                Expanded(
                  child: Slider(
                    min: 1,
                    max: 3,
                    value: _zoom,
                    onChanged: (value) => setState(() {
                      _zoom = value;
                      _offset = _limit(_offset);
                    }),
                  ),
                ),
                const Icon(Icons.zoom_in),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() {
              _turns = (_turns + 1) % 4;
              _offset = Offset.zero;
            }),
            icon: const Icon(Icons.rotate_right),
            label: const Text('Döndür'),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.items});
  final String title;
  final List<(IconData, String, VoidCallback)> items;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(title),
        LabPanel(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                InkWell(
                  onTap: items[i].$3,
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        LabIconBox(icon: items[i].$1, size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            items[i].$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: labMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < items.length - 1) const Divider(height: 1, indent: 44),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _ThemeOptions extends StatelessWidget {
  const _ThemeOptions({
    required this.dark,
    required this.contrast,
    required this.mode,
    required this.select,
  });
  final bool dark, contrast;
  final String mode;
  final ValueChanged<int> select;
  static const labels = [
    'Açık Tema',
    'Koyu Tema',
    'Yüksek Kontrast',
    'Deuteranopia için optimize edilmiş',
    'Tritanopia için optimize edilmiş',
    'Protanopia için optimize edilmiş',
  ];
  static const icons = [
    Icons.light_mode_outlined,
    Icons.dark_mode_outlined,
    Icons.contrast,
    Icons.visibility_outlined,
    Icons.visibility_outlined,
    Icons.visibility_outlined,
  ];
  @override
  Widget build(BuildContext context) {
    final selected = contrast
        ? 2
        : mode == 'deuteranopia'
        ? 3
        : mode == 'tritanopia'
        ? 4
        : mode == 'protanopia'
        ? 5
        : dark
        ? 1
        : 0;
    return LabPanel(
      padding: const EdgeInsets.all(7),
      child: Column(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            InkWell(
              onTap: () => select(i),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                decoration: BoxDecoration(
                  color: selected == i
                      ? Theme.of(context).colorScheme.primary
                            .withValues(alpha: .08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      selected == i
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: selected == i ? labBlue : labMuted,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    LabIconBox(icon: icons[i], size: 32),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        labels[i],
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      width: 47,
                      height: 30,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: i == 1
                            ? const Color(0xFF121C2D)
                            : const Color(0xFFE9EEF5),
                        border: Border.all(color: labBorder),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 3,
                            width: 23,
                            color: i == 1 ? Colors.white : labBlue,
                          ),
                          const SizedBox(height: 3),
                          Container(
                            height: 3,
                            width: 32,
                            color: i == 3
                                ? Colors.orange
                                : i == 4
                                ? Colors.pink
                                : labMuted,
                          ),
                          const SizedBox(height: 3),
                          Container(height: 3, width: 17, color: labBlue),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < labels.length - 1)
              const Divider(height: 1, indent: 10, endIndent: 10),
          ],
        ],
      ),
    );
  }
}

class _DeleteAccountPage extends StatefulWidget {
  const _DeleteAccountPage();
  @override
  State<_DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<_DeleteAccountPage> {
  final _password = TextEditingController();
  bool _busy = false, _visible = false;
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hesabı kalıcı olarak sil?'),
        content: const Text(
          'Bu işlem geri alınamaz. Paylaşımların ve hesap verilerin silinir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
    });
    try {
      final providers = user.providerData.map((p) => p.providerId).toSet();
      if (providers.contains('password') && user.email != null) {
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email!,
            password: _password.text,
          ),
        );
      } else if (providers.contains('google.com') && !kIsWeb) {
        await GoogleSignIn.instance.initialize();
        final account = await GoogleSignIn.instance.authenticate();
        final token = account.authentication.idToken;
        if (token == null)
          throw const KariyerApiException('Google oturumu doğrulanamadı.');
        await user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(idToken: token),
        );
      } else {
        await user.reauthenticateWithProvider(
          providers.contains('github.com')
              ? GithubAuthProvider()
              : GoogleAuthProvider(),
        );
      }
      final token = await user.getIdToken(true);
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      await KariyerApi.deleteAccount(idToken: token);
      await user.delete();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException ? error.message : 'Hesap silinemedi. Kimlik doğrulamanı kontrol edip yeniden dene.',
            ),
          ),
        );
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final password =
        FirebaseAuth.instance.currentUser?.providerData.any(
          (p) => p.providerId == 'password',
        ) ==
        true;
    return Scaffold(
      appBar: AppBar(title: const Text('Hesabı Sil')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Hesabınızı silin',
            style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hesabınızı kalıcı olarak silmek için aşağıdaki adımları tamamlayın.',
            style: TextStyle(color: labMuted),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFFBE8E8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFBABA)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_outlined, color: Colors.red),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bu işlem geri alınamaz. Profiliniz, gönderileriniz ve projeleriniz silinecek.',
                    style: TextStyle(color: Color(0xFFB91C1C)),
                  ),
                ),
              ],
            ),
          ),
          if (password) ...[
            const SizedBox(height: 22),
            TextField(
              controller: _password,
              obscureText: !_visible,
              decoration: InputDecoration(
                labelText: 'Şifreniz',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () => setState(() {
                    _visible = !_visible;
                  }),
                  icon: Icon(
                    _visible ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _delete,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD92323),
                  ),
                  child: Text(
                    _busy ? 'Siliniyor...' : 'Hesabımı Kalıcı Olarak Sil',
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Vazgeç'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
