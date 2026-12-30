part of 'app_shell.dart';

Future<void> _copyPost(BuildContext context, _Json post) async {
  await Clipboard.setData(ClipboardData(text: _string(post['content'])));
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Metin kopyalandı.')));
  }
}

Future<List<_Json>> _visibleRecords(
  String path, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final user = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
  final token = await user?.getIdToken();
  return KariyerApi.records(path, idToken: token, timeout: timeout);
}

Future<void> _openLabUrl(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty)
    return;
  try {
    await const MethodChannel('karina/files')
        .invokeMethod<bool>('openUrl', {'url': uri.toString()});
  } catch (_) {
    if (context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bağlantı açılamadı.')));
  }
}

Future<String> _sessionToken() async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null)
    throw const KariyerApiException('Önce hesabına giriş yap.');
  return token;
}

Future<void> _showPostActions(BuildContext context, _Json post) async {
  final author = _asMap(post['author']);
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.copy),
            title: const Text('Metni kopyala'),
            onTap: () => Navigator.pop(sheet, 'copy'),
          ),
          if (post['isOwner'] == true)
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Gönderiyi düzenle'),
              onTap: () => Navigator.pop(sheet, 'edit'),
            ),
          if (post['isOwner'] == true && _string(post['_id']).isNotEmpty)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Gönderiyi sil', style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(sheet, 'delete'),
            ),
          if (post['isOwner'] != true)
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Şikâyet et'),
              onTap: () => Navigator.pop(sheet, 'report'),
            ),
          if (post['isOwner'] != true && _string(author['_id']).isNotEmpty)
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Kullanıcıyı engelle'),
              onTap: () => Navigator.pop(sheet, 'block'),
            ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (action == 'delete') {
    await _deleteOwnPost(context, _string(post['_id']));
  } else if (action == 'edit') {
    final result = await Navigator.of(context).push<_Json>(
      MaterialPageRoute<_Json>(
        builder: (_) =>
            CreatePostPage(existing: {...post, 'status': 'published'}),
      ),
    );
    if (!context.mounted || result == null) return;
    final shell = context.findAncestorStateOfType<_AppShellState>();
    shell?._feedKey.currentState?.reload();
    shell?._profileKey.currentState?.reloadPosts();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['_deleted'] != null
              ? 'Gönderi silindi.'
              : 'Gönderi güncellendi.',
        ),
      ),
    );
  } else if (action == 'copy') {
    await Clipboard.setData(ClipboardData(text: _string(post['content'])));
    if (context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Metin kopyalandı.')));
  } else if (action == 'report') {
    await _showReport(context, postId: _string(post['_id']));
  } else if (action == 'block') {
    await _confirmBlock(
      context,
      _string(author['_id']),
      _string(author['username']),
      true,
    );
  }
}

Future<bool> _deleteOwnPost(BuildContext context, String id) async {
  if (id.isEmpty) return false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Gönderi silinsin mi?'),
      content: const Text('Bu işlem geri alınamaz.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('İptal')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sil')),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    await KariyerApi.postRequest('DELETE', '/api/posts/${Uri.encodeComponent(id)}',
        idToken: await _sessionToken());
    if (!context.mounted) return true;
    final shell = context.findAncestorStateOfType<_AppShellState>();
    shell?._feedKey.currentState?.reload();
    shell?._profileKey.currentState?.reloadPosts();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gönderi silindi.')));
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        error is KariyerApiException ? error.message : 'Gönderi silinemedi.')));
    }
    return false;
  }
}

Future<bool> _confirmBlock(
  BuildContext context,
  String userId,
  String name,
  bool block,
) async {
  if (userId.isEmpty) return false;
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(block ? Icons.block : Icons.lock_open, color: Colors.red),
      title: Text(
        block
            ? '@$name adlı kullanıcıyı engellemek istiyor musunuz?'
            : 'Engeli kaldır?',
      ),
      content: Text(
        block
            ? 'Birbirinizin profillerini göremez ve mesajlaşamazsınız.'
            : 'Bu kullanıcı yeniden profilinizi görebilir.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: block ? Colors.red : null,
          ),
          child: Text(block ? 'Engelle' : 'Engeli kaldır'),
        ),
      ],
    ),
  );
  if (confirm != true || !context.mounted) return false;
  try {
    await KariyerApi.setBlocked(
      idToken: await _sessionToken(),
      userId: userId,
      blocked: block,
    );
    return true;
  } catch (error) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is KariyerApiException
                ? error.message
                : 'İşlem tamamlanamadı.',
          ),
        ),
      );
    return false;
  }
}

Future<void> _showReport(
  BuildContext context, {
  String? userId,
  String? postId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _ReportForm(userId: userId, postId: postId),
);

class _ReportForm extends StatefulWidget {
  const _ReportForm({this.userId, this.postId});
  final String? userId, postId;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  static const reasons = [
    'Spam veya yanıltıcı içerik',
    'Taciz veya nefret söylemi',
    'Telif / izinsiz kod paylaşımı',
    'Sahte profil',
    'Diğer',
  ];
  String _reason = reasons.first;
  final _detail = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
    });
    try {
      await KariyerApi.report(
        idToken: await _sessionToken(),
        userId: widget.userId,
        postId: widget.postId,
        reason: _reason,
        detail: _detail.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'Şikâyet gönderilemedi.',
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
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Şikâyet Et',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Şikâyet nedeninizi seçin.',
            style: TextStyle(color: labMuted),
          ),
          const SizedBox(height: 14),
          for (final reason in reasons)
            RadioListTile<String>(
              value: reason,
              groupValue: _reason,
              contentPadding: EdgeInsets.zero,
              title: Text(reason, style: const TextStyle(fontSize: 14)),
              onChanged: (v) => setState(() {
                _reason = v!;
              }),
            ),
          TextField(
            controller: _detail,
            maxLines: 3,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Ek detay (isteğe bağlı)',
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Şikâyeti Gönder'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _BlockedUsersPage extends StatefulWidget {
  const _BlockedUsersPage();
  @override
  State<_BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<_BlockedUsersPage> {
  late Future<List<_Json>> _people = _load();
  Future<List<_Json>> _load() async =>
      KariyerApi.blockedUsers(idToken: await _sessionToken());
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gizlilik')),
    body: FutureBuilder<List<_Json>>(
      future: _people,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return Center(
            child: TextButton(
              onPressed: () => setState(() {
                _people = _load();
              }),
              child: const Text('Yeniden dene'),
            ),
          );
        final people = snapshot.data ?? const <_Json>[];
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Engellenen Kullanıcılar',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Engellediğiniz hesapları buradan yönetebilirsiniz.',
              style: TextStyle(color: labMuted),
            ),
            const SizedBox(height: 18),
            if (people.isEmpty)
              const Text(
                'Engellenen kullanıcı yok.',
                style: TextStyle(color: labMuted),
              ),
            for (final p in people)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LabPanel(
                  child: Row(
                    children: [
                      LabAvatar(
                        name: _string(p['fullName']),
                        url: _string(p['avatarUrl']),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _string(p['fullName']),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          if (await _confirmBlock(
                                context,
                                _string(p['_id']),
                                _string(p['username']),
                                false,
                              ) &&
                              mounted) {
                            setState(() {
                              _people = _load();
                            });
                          }
                        },
                        child: const Text('Engeli kaldır'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

const _technologyDescriptions = <String, String>{
  'flutter': 'Flutter, Dart ile mobil, web ve masaüstü uygulamaları geliştirmek için kullanılan bir arayüz araç takımıdır.',
  'mongodb': 'MongoDB, verileri JSON benzeri belgeler halinde saklayan bir NoSQL veritabanıdır.',
  'node.js': 'Node.js, JavaScript kodunu sunucuda çalıştırmayı sağlayan bir çalışma ortamıdır.',
  'nodejs': 'Node.js, JavaScript kodunu sunucuda çalıştırmayı sağlayan bir çalışma ortamıdır.',
  'java': 'Java, JVM üzerinde çalışan, nesne yönelimli bir programlama dilidir.',
  'python': 'Python, web geliştirme, veri bilimi ve otomasyonda kullanılan bir programlama dilidir.',
  'javascript': 'JavaScript, web sayfalarına etkileşim eklemek ve sunucu uygulamaları geliştirmek için kullanılan bir dildir.',
  'typescript': 'TypeScript, JavaScript üzerine tür denetimi ekleyen bir programlama dilidir.',
  'react': 'React, bileşenlerle kullanıcı arayüzleri geliştirmek için kullanılan bir JavaScript kütüphanesidir.',
  'dart': 'Dart, Flutter uygulamalarında da kullanılan bir programlama dilidir.',
  'makine öğrenimi': 'Makine öğrenimi, sistemlerin verilerden örüntüler öğrenerek tahmin ve sınıflandırma yapmasını sağlar.',
  'machine learning': 'Makine öğrenimi, sistemlerin verilerden örüntüler öğrenerek tahmin ve sınıflandırma yapmasını sağlar.',
};

void _openTechnology(BuildContext context, String name) {
  Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => _TechnologyPage(name: name),
  ));
}

class _TechnologyPage extends StatefulWidget {
  const _TechnologyPage({required this.name});
  final String name;
  @override
  State<_TechnologyPage> createState() => _TechnologyPageState();
}

class _TechnologyPageState extends State<_TechnologyPage> {
  late final Future<List<_Json>> _projects = _visibleRecords(
    '/api/projects?tech=${Uri.encodeQueryComponent(widget.name)}',
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text(_technologyDescriptions[widget.name.toLowerCase().trim()] ??
        'Bu teknolojiyle etiketlenen projeleri aşağıda görebilirsin.',
        style: const TextStyle(color: labMuted, height: 1.4)),
      const Divider(height: 32),
      const Text('İlgili projeler', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      FutureBuilder<List<_Json>>(future: _projects, builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Projeler yüklenemedi.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const Text('Bu teknolojiyle ilgili proje bulunamadı.');
        return Column(children: [
          for (final project in snapshot.data!)
            ListTile(title: Text(_string(project['title'], 'Proje')),
              subtitle: Text(_string(project['description']), maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => _openProject(context, project)),
        ]);
      }),
    ]),
  );
}

class _ProjectDetailPage extends StatefulWidget {
  const _ProjectDetailPage({required this.project});
  final _Json project;
  @override
  State<_ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<_ProjectDetailPage> {
  late _Json _project = widget.project;
  final _comment = TextEditingController();
  bool _busy = false;
  bool? _liked;
  int? _likes;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final id = _string(_project['_id']);
    if (id.isEmpty) return;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final p = await KariyerApi.projectDetail(id, idToken: token);
      if (mounted)
        setState(() {
          _project = p;
        });
    } catch (_) {
      /* The original card remains available. */
    }
  }

  Future<void> _deleteProject() async {
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Projeyi sil?'),
      content: const Text('Proje kalıcı olarak silinecek.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sil')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await KariyerApi.deleteProject(idToken: await _sessionToken(), id: _string(_project['_id']));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is KariyerApiException ? error.message : 'Proje silinemedi.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _action({String? comment}) async {
    final id = _string(_project['_id']);
    final user = FirebaseAuth.instance.currentUser;
    if (_busy || id.isEmpty || user == null) return;
    setState(() {
      _busy = true;
    });
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final result = await KariyerApi.projectAction(
        idToken: token,
        id: id,
        comment: comment,
      );
      if (!mounted) return;
      setState(() {
        if (comment == null) {
          _liked = result['liked'] == true;
          _likes = (result['likesCount'] as num?)?.toInt();
        } else {
          _project = {
            ..._project,
            'comments': [...?_project['comments'] as List?, result],
          };
          _comment.clear();
        }
      });
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'İşlem tamamlanamadı.',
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
    final owner = _asMap(_project['owner']);
    final tags = _project['techStack'] as List? ?? const [];
    final repo = _string(_project['repoUrl']);
    final comments = _project['comments'] as List? ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Proje Detayı'), actions: [
        if (_project['isOwner'] == true)
          IconButton(tooltip: 'Projeyi sil', onPressed: _busy ? null : _deleteProject, icon: const Icon(Icons.delete_outline)),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_string(_project['coverImageUrl']).isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                _string(_project['coverImageUrl']),
                height: 190,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 18),
          ],
          Text(
            _string(_project['title'], 'Proje'),
            style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _openPerson(context, owner),
            child: Row(
              children: [
                LabAvatar(
                  name: _string(owner['fullName']),
                  url: _string(owner['avatarUrl']),
                  radius: 15,
                ),
                const SizedBox(width: 8),
                Text(
                  '@${_string(owner['username'], 'kullanıcı')}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          const Text(
            'Proje hakkında',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            _string(_project['description']),
            style: const TextStyle(color: labMuted, height: 1.5),
          ),
          const SizedBox(height: 22),
          const Text(
            'Teknolojiler',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              for (final tag in tags) ActionChip(label: Text(tag.toString()),
                onPressed: () => _openTechnology(context, tag.toString())),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              TextButton.icon(
                onPressed: _busy ? null : () => _action(),
                icon: Icon(
                  _liked == true ? Icons.favorite : Icons.favorite_border,
                ),
                label: Text(
                  '${_likes ?? (_project['likes'] as List? ?? const []).length}',
                ),
              ),
              const Icon(Icons.mode_comment_outlined, size: 18),
              const SizedBox(width: 5),
              Text('${comments.length}'),
            ],
          ),
          const Text(
            'Yorumlar',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          for (final raw in comments)
            if (raw is Map<String, dynamic>)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: LabPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _string(_asMap(raw['user'])['fullName'], 'Kullanıcı'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _string(raw['text']),
                        style: const TextStyle(color: labMuted),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      decoration: const InputDecoration(
                        hintText: 'Yorum yaz...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LabIconBox(
                    icon: Icons.send_outlined,
                    onTap: () {
                      final text = _comment.text.trim();
                      if (text.isNotEmpty) _action(comment: text);
                    },
                    tooltip: 'Yorumu gönder',
                  ),
                ],
              ),
              if (repo.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openLabUrl(context, repo),
                    icon: const Icon(Icons.code),
                    label: const Text("GitHub Reposunu Görüntüle"),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> _openProject(BuildContext context, _Json project) async {
  return await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => _ProjectDetailPage(project: project),
    ),
  ) ?? false;
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, this.onDeleted});
  final _Json project;
  final VoidCallback? onDeleted;
  @override
  Widget build(BuildContext context) {
    final owner = _asMap(project['owner']);
    final name = _string(owner['fullName'], 'Kullanıcı');
    final tags = project['techStack'] as List? ?? const [];
    final repo = _string(project['repoUrl']);
    return InkWell(
      onTap: () async { if (await _openProject(context, project)) onDeleted?.call(); },
      borderRadius: BorderRadius.circular(14),
      child: LabPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                LabAvatar(
                  name: name,
                  url: _string(owner['avatarUrl']),
                  radius: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              _string(project['title'], 'Proje'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (_string(project['description']).isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                _string(project['description']),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: labMuted, fontSize: 13),
              ),
            ],
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: [
                  for (final tag in tags)
                    ActionChip(
                      label: Text(tag.toString()),
                      onPressed: () => _openTechnology(context, tag.toString()),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            if (repo.isNotEmpty)
              TextButton.icon(
                onPressed: () => _openLabUrl(context, repo),
                icon: const Icon(Icons.link, size: 16),
                label: const Text('GitHub bağlantısı'),
              ),
            const Divider(height: 13),
            Row(
              children: [
                const Icon(Icons.favorite_border, size: 17, color: labMuted),
                const SizedBox(width: 5),
                Text(
                  '${(project['likes'] as List? ?? const []).length}',
                  style: const TextStyle(color: labMuted),
                ),
                const SizedBox(width: 17),
                const Icon(
                  Icons.mode_comment_outlined,
                  size: 17,
                  color: labMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  '${(project['comments'] as List? ?? const []).length}',
                  style: const TextStyle(color: labMuted),
                ),
                const Spacer(),
                const Icon(Icons.chevron_right, size: 19, color: labMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExploreItem extends StatefulWidget {
  const _ExploreItem({required this.item});
  final _Json item;
  @override
  State<_ExploreItem> createState() => _ExploreItemState();
}

class _ExploreItemState extends State<_ExploreItem> {
  bool? _followed;
  bool _busy = false;
  Future<void> _follow(_Json owner) async {
    final user = FirebaseAuth.instance.currentUser;
    final id = _string(owner['_id']);
    if (user == null || id.isEmpty || _busy) return;
    setState(() {
      _busy = true;
    });
    try {
      final token = await user.getIdToken();
      if (token == null)
        throw const KariyerApiException('Oturum yenilenemedi.');
      final profile = await KariyerApi.userProfile(idToken: token, userId: id);
      if (profile['isSelf'] == true) {
        if (mounted) _openPerson(context, owner);
        return;
      }
      final current = profile['followed'] == true;
      if (_followed == null && current) {
        if (mounted)
          setState(() {
            _followed = true;
          });
        return;
      }
      final result = await KariyerApi.toggleFollow(
        idToken: token,
        userId: id,
        followed: !current,
      );
      if (mounted)
        setState(() {
          _followed = result['followed'] == true;
        });
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is KariyerApiException
                  ? error.message
                  : 'Takip işlemi tamamlanamadı.',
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
    final data = _asMap(widget.item['item']).isEmpty
        ? widget.item
        : _asMap(widget.item['item']);
    if (widget.item['type'] == 'user') {
      final name = _string(data['fullName'], 'Kullanıcı');
      return LabPanel(child: ListTile(
        leading: LabAvatar(name: name, url: _string(data['avatarUrl']), radius: 22),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('@${_string(data['username'])}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openPerson(context, data),
      ));
    }
    final isPost = widget.item['type'] == 'post' || data.containsKey('content');
    final owner = _asMap(data[isPost ? 'author' : 'owner']);
    final name = _string(owner['fullName'], 'Kullanıcı');
    final tags = data[isPost ? 'tags' : 'techStack'] as List? ?? const [];
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        if (isPost) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PostDetailPage(
                post: data,
                initialLiked: data['isLiked'] == true,
                initialLikeCount: (data['likes'] as List?)?.length,
              ),
            ),
          );
        } else {
          _openProject(context, data);
        }
      },
      child: LabPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: () => _openPerson(context, owner),
                  child: LabAvatar(
                    name: name,
                    url: _string(owner['avatarUrl']),
                    radius: 19,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: InkWell(
                    onTap: () => _openPerson(context, owner),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          _string(owner['role']),
                          style: const TextStyle(fontSize: 12, color: labMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _follow(owner),
                  child: Text(
                    _followed == true ? 'Takip ediliyor' : 'Takip et',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!isPost)
              Text(
                _string(data['title'], 'Proje'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            Text(
              _string(data[isPost ? 'content' : 'description']),
              style: const TextStyle(
                color: labMuted,
                height: 1.35,
                fontSize: 13,
              ),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 7),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: [
                  for (final tag in tags)
                    ActionChip(
                      label: Text(tag.toString()),
                      onPressed: () {
                        if (isPost) {
                          Navigator.of(context).push<void>(MaterialPageRoute<void>(
                            builder: (_) => Scaffold(body: SafeArea(child: ExplorePage(showBack: true,
                              initialTag: tag.toString().replaceAll('#', '')))),
                          ));
                        } else {
                          _openTechnology(context, tag.toString());
                        }
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const Divider(height: 15),
            Row(
              children: [
                const Icon(Icons.favorite_border, color: labMuted, size: 16),
                const SizedBox(width: 5),
                Text(
                  '${(data['likes'] as List? ?? const []).length}',
                  style: const TextStyle(color: labMuted),
                ),
                const SizedBox(width: 15),
                const Icon(
                  Icons.mode_comment_outlined,
                  color: labMuted,
                  size: 16,
                ),
                const SizedBox(width: 5),
                Text(
                  '${(data['comments'] as List? ?? const []).length}',
                  style: const TextStyle(color: labMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
