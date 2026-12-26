part of 'app_shell.dart';

void _openPostComments(BuildContext context, String id) {
  if (id.isEmpty) return;
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => _PostCommentsPage(postId: id)),
  );
}

void _openPostLikers(BuildContext context, String id) {
  if (id.isEmpty) return;
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => _PostLikersPage(postId: id)),
  );
}

class _PostImages extends StatefulWidget {
  const _PostImages({required this.post});
  final _Json post;
  @override
  State<_PostImages> createState() => _PostImagesState();
}

class _PostImagesState extends State<_PostImages> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final urls = (widget.post['imageUrls'] as List? ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    if (urls.isEmpty && _string(widget.post['imageUrl']).isNotEmpty)
      urls.add(_string(widget.post['imageUrl']));
    if (urls.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          SizedBox(
            height: 220,
            width: double.infinity,
            child: PageView.builder(
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => Image.network(
                urls[i],
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Center(child: Text('Fotoğraf yüklenemedi.')),
              ),
            ),
          ),
          if (urls.length > 1)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${_index + 1} / ${urls.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ComposerPhoto {
  _ComposerPhoto({this.bytes, this.url = ''});
  Uint8List? bytes;
  final String url;
  int turns = 0;
  double zoom = 1,
      brightness = 0,
      contrast = 0,
      saturation = 0,
      sharpness = 0,
      warmth = 0,
      shadows = 0,
      strength = 65;
  String ratio = 'Orijinal', filter = 'Orijinal';
  bool dirty = false;

  double? get aspect => switch (ratio) {
    '1:1' => 1,
    '4:5' => .8,
    '16:9' => 16 / 9,
    _ => null,
  };

  List<double> get matrix {
    final s =
        1 +
        (saturation +
                (filter == 'Doğal'
                    ? 12 * strength / 100
                    : filter == 'Orijinal'
                    ? 0
                    : 8 * strength / 100)) /
            100;
    final c = 1 + contrast / 100;
    final r = .2126 * (1 - s), g = .7152 * (1 - s), b = .0722 * (1 - s);
    final f = strength / 100;
    final warm =
        (warmth +
            (filter == 'Sıcak'
                ? 18 * f
                : filter == 'Soğuk'
                ? -18 * f
                : 0)) *
        .55;
    final light = brightness * 1.1 + shadows * .35 + 128 * (1 - c);
    return [
      (r + s) * c,
      g * c,
      b * c,
      0,
      light + warm,
      r * c,
      (g + s) * c,
      b * c,
      0,
      light,
      r * c,
      g * c,
      (b + s) * c,
      0,
      light - warm,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  Future<Uint8List> render({
    int maxSize = 1280,
    Offset offset = Offset.zero,
  }) async {
    var source = bytes;
    if (source == null && url.isNotEmpty) {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200)
        throw const KariyerApiException('Fotoğraf yüklenemedi.');
      source = response.bodyBytes;
      bytes = source;
    }
    if (source == null) throw const KariyerApiException('Fotoğraf bulunamadı.');
    final codec = await ui.instantiateImageCodec(source);
    final original = (await codec.getNextFrame()).image;
    codec.dispose();
    final rotated = turns.isOdd;
    final sw = (rotated ? original.height : original.width).toDouble();
    final sh = (rotated ? original.width : original.height).toDouble();
    final ar = aspect ?? sw / sh;
    final width = (ar >= 1 ? maxSize : maxSize * ar).round().clamp(1, maxSize);
    final height = (ar >= 1 ? maxSize / ar : maxSize).round().clamp(1, maxSize);
    final scale = (width / sw > height / sh ? width / sw : height / sh) * zoom;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final maxX = ((sw * scale - width) / 2).clamp(0.0, double.infinity);
    final maxY = ((sh * scale - height) / 2).clamp(0.0, double.infinity);
    canvas.translate(
      width / 2 + (offset.dx * width).clamp(-maxX, maxX),
      height / 2 + (offset.dy * height).clamp(-maxY, maxY),
    );
    canvas.rotate(turns * 1.5707963267948966);
    canvas.scale(scale);
    canvas.drawImageRect(
      original,
      Rect.fromLTWH(
        0,
        0,
        original.width.toDouble(),
        original.height.toDouble(),
      ),
      Rect.fromCenter(
        center: Offset.zero,
        width: original.width.toDouble(),
        height: original.height.toDouble(),
      ),
      Paint()
        ..colorFilter = ColorFilter.matrix(matrix)
        ..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    var output = await picture.toImage(width, height);
    picture.dispose();
    original.dispose();
    if (sharpness.abs() > .1) {
      final data = await output.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data != null) {
        final src = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final dst = Uint8List.fromList(src);
        final amount = sharpness / 100;
        for (var y = 1; y < height - 1; y++) {
          for (var x = 1; x < width - 1; x++) {
            final i = (y * width + x) * 4;
            for (var c = 0; c < 3; c++) {
              final n =
                  (src[i + c - 4] +
                      src[i + c + 4] +
                      src[i + c - width * 4] +
                      src[i + c + width * 4]) /
                  4;
              dst[i + c] = (src[i + c] + amount * (src[i + c] - n))
                  .round()
                  .clamp(0, 255);
            }
          }
        }
        final completer = Completer<ui.Image>();
        ui.decodeImageFromPixels(
          dst,
          width,
          height,
          ui.PixelFormat.rgba8888,
          completer.complete,
        );
        output.dispose();
        output = await completer.future;
      }
    }
    final png = await output.toByteData(format: ui.ImageByteFormat.png);
    output.dispose();
    if (png == null) throw const KariyerApiException('Fotoğraf düzenlenemedi.');
    return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  }
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key, this.existing});
  final _Json? existing;
  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _description = TextEditingController();
  final _tagInput = TextEditingController();
  final List<_ComposerPhoto> _photos = [];
  final List<String> _tags = [];
  final List<_Json> _people = [];
  final List<_Json> _attachments = [];
  int _step = 0, _tab = 0, _selected = 0;
  String _tool = 'Kırp',
      _adjust = 'Parlaklık',
      _location = '',
      _visibility = 'public';
  bool _comments = true, _busy = false, _comparing = false;
  String? _postId;
  _Json? _saved;
  bool get _editing =>
      widget.existing != null && widget.existing!['status'] != 'draft';

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) _restore(widget.existing!);
  }

  void _restore(_Json post) {
    _postId = _string(post['_id']);
    _description.text = _string(post['content']);
    _tags
      ..clear()
      ..addAll((post['tags'] as List? ?? []).map((e) => e.toString()));
    _location = _string(post['location']);
    _people
      ..clear()
      ..addAll(
        (post['taggedUsers'] as List? ?? []).map(
          (id) => id is Map<String, dynamic>
              ? id
              : <String, dynamic>{'_id': id.toString()},
        ),
      );
    _visibility = _string(post['visibility'], 'public');
    _comments = post['commentsEnabled'] != false;
    _photos.clear();
    final urls = (post['imageUrls'] as List? ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    if (urls.isEmpty && _string(post['imageUrl']).isNotEmpty)
      urls.add(_string(post['imageUrl']));
    _photos.addAll(urls.map((url) => _ComposerPhoto(url: url)));
    _selected = 0;
    _step = _editing ? 2 : 0;
  }

  @override
  void dispose() {
    _description.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  void _message(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is KariyerApiException
              ? error.message
              : 'İşlem tamamlanamadı. Tekrar dene.',
        ),
      ),
    );
  }

  Future<void> _pick({bool camera = false}) async {
    if (_photos.length >= 5) return;
    try {
      final picker = ImagePicker();
      final files = camera || _photos.length == 4
          ? <XFile>[
              if (await picker.pickImage(
                    source: camera ? ImageSource.camera : ImageSource.gallery,
                  )
                  case final XFile f)
                f,
            ]
          : await picker.pickMultiImage(limit: 5 - _photos.length);
      final selected = <_ComposerPhoto>[];
      for (final file in files.take(5 - _photos.length)) {
        selected.add(_ComposerPhoto(bytes: await file.readAsBytes()));
      }
      if (!mounted || selected.isEmpty) return;
      setState(() {
        _photos.addAll(selected);
        _selected = _photos.length - selected.length;
      });
    } catch (error) {
      _message(error);
    }
  }

  Future<void> _documents() async {
    try {
      final files = await const MethodChannel('buildlab/files')
          .invokeMethod<List<dynamic>>('pickDocuments');
      if (files == null || !mounted) return;
      final additions = files
          .whereType<Map>()
          .take(5 - _attachments.length)
          .map(
            (file) => <String, dynamic>{
              'name': file['name']?.toString() ?? 'belge',
              'mimeType':
                  file['mimeType']?.toString() ?? 'application/octet-stream',
              'bytes': base64Decode(file['bytes']?.toString() ?? ''),
            },
          )
          .where((f) => (f['bytes'] as Uint8List).length <= 10 * 1024 * 1024)
          .toList();
      setState(() => _attachments.addAll(additions));
    } catch (error) {
      _message(error);
    }
  }

  Future<void> _drafts() async {
    try {
      final token = await _sessionToken();
      final drafts = await KariyerApi.records(
        '/api/users/me/drafts',
        idToken: token,
      );
      if (!mounted) return;
      final chosen = await showModalBottomSheet<_Json>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Taslaklar')),
              if (drafts.isEmpty)
                const ListTile(title: Text('Henüz taslak yok.')),
              for (final draft in drafts)
                ListTile(
                  title: Text(_string(draft['content'], 'Fotoğraflı taslak')),
                  onTap: () => Navigator.pop(context, draft),
                ),
            ],
          ),
        ),
      );
      if (chosen != null && mounted)
        setState(() {
          _restore(chosen);
          _step = 0;
        });
    } catch (error) {
      _message(error);
    }
  }

  Future<void> _save({bool draft = false}) async {
    if (_busy) return;
    if (!draft &&
        _description.text.trim().isEmpty &&
        _photos.isEmpty &&
        _attachments.isEmpty) {
      _message(
        const KariyerApiException('Bir açıklama, fotoğraf veya belge ekle.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final token = await _sessionToken();
      final uploads = <Uint8List>[], retained = <String>[], order = <dynamic>[];
      for (final photo in _photos) {
        if (photo.url.isNotEmpty && !photo.dirty) {
          retained.add(photo.url);
          order.add(photo.url);
        } else {
          order.add(uploads.length);
          uploads.add(await photo.render());
        }
      }
      final result = await KariyerApi.saveComposerPost(
        idToken: token,
        postId: _postId,
        images: uploads,
        attachments: _attachments,
        fields: {
          'content': _description.text.trim(),
          'tags': jsonEncode(_tags),
          'taggedUsers': jsonEncode(_people.map((p) => p['_id']).toList()),
          'location': _location,
          'visibility': _visibility,
          'commentsEnabled': _comments.toString(),
          'status': draft ? 'draft' : 'published',
          'existingImages': jsonEncode(retained),
          'imageOrder': jsonEncode(order),
        },
      );
      if (!mounted) return;
      if (draft) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        _saved = result;
        _step = 3;
      });
    } catch (error) {
      _message(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _textOption(
    String title,
    String initial,
    ValueChanged<String> save,
  ) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) setState(() => save(result));
  }

  Future<void> _tagPerson() async {
    final controller = TextEditingController();
    List<_Json> results = [];
    var generation = 0;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Kişi etiketle'),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(hintText: 'Kullanıcı ara'),
                  onChanged: (value) async {
                    final current = ++generation;
                    if (value.trim().isEmpty) {
                      update(() => results = []);
                      return;
                    }
                    try {
                      final found = await KariyerApi.searchUsers(
                        idToken: await _sessionToken(),
                        query: value.trim(),
                      );
                      if (context.mounted && current == generation)
                        update(() => results = found);
                    } catch (_) {
                      if (context.mounted && current == generation)
                        update(() => results = []);
                    }
                  },
                ),
                for (final person in results.take(5))
                  ListTile(
                    title: Text(_string(person['fullName'])),
                    onTap: () {
                      if (!_people.any((p) => p['_id'] == person['_id']))
                        setState(() => _people.add(person));
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
  }

  void _back() {
    if (_step == 3) {
      Navigator.pop(context, _saved);
      return;
    }
    if ((_step == 1 || _step == 0) && _editing) {
      setState(() => _step = 2);
      return;
    }
    if (_step > 0) {
      setState(() => _step--);
      return;
    }
    Navigator.pop(context);
  }

  Widget _photo(_ComposerPhoto photo, {BoxFit fit = BoxFit.cover}) {
    final image = photo.bytes != null
        ? Image.memory(photo.bytes!, fit: fit)
        : Image.network(
            photo.url,
            fit: fit,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          );
    return RotatedBox(
      quarterTurns: _comparing ? 0 : photo.turns,
      child: _comparing
          ? image
          : ColorFiltered(
              colorFilter: ColorFilter.matrix(photo.matrix),
              child: image,
            ),
    );
  }

  Widget _preview() {
    if (_photos.isEmpty)
      return const Center(child: Icon(Icons.photo_library_outlined, size: 52));
    final p = _photos[_selected.clamp(0, _photos.length - 1)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: AspectRatio(
        aspectRatio: p.aspect ?? 1.3,
        child: ClipRect(
          child: Transform.scale(
            scale: _comparing ? 1 : p.zoom,
            child: SizedBox.expand(child: _photo(p)),
          ),
        ),
      ),
    );
  }

  Widget _progress() => Row(
    children: [
      Expanded(
        child: Text(
          '${_step + 1} / 3 · ${['FOTOĞRAF SEÇİMİ', 'FOTOĞRAFLARI DÜZENLE', 'GÖNDERİYİ PAYLAŞ'][_step.clamp(0, 2)]}',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: labBlue,
          ),
        ),
      ),
      for (var i = 0; i < 3; i++)
        Container(
          width: i == _step ? 18 : 6,
          height: 5,
          margin: const EdgeInsets.only(left: 3),
          decoration: BoxDecoration(
            color: i == _step ? labBlue : labBorder,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
    ],
  );

  Widget _thumbs({bool reorder = false}) => SizedBox(
    height: 76,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (var i = 0; i < _photos.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: () => setState(() => _selected = i),
              child: Container(
                width: 72,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: i == _selected ? labBlue : labBorder,
                    width: i == _selected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _photo(_photos[i]),
                    Positioned(
                      top: 2,
                      left: 3,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: labBlue,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    if (reorder)
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (i > 0)
                              InkWell(
                                onTap: () => setState(() {
                                  final p = _photos.removeAt(i);
                                  _photos.insert(i - 1, p);
                                  _selected = i - 1;
                                }),
                                child: const Icon(
                                  Icons.arrow_left,
                                  color: Colors.white,
                                ),
                              ),
                            InkWell(
                              onTap: () => setState(() {
                                _photos.removeAt(i);
                                _selected = 0;
                              }),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (_photos.length < 5)
          IconButton(
            onPressed: _pick,
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
      ],
    ),
  );

  Widget _section(String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
  );

  Widget _selectView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _progress(),
      const SizedBox(height: 14),
      if (_photos.isNotEmpty)
        _preview()
      else
        LabPanel(
          child: Column(
            children: [
              const Icon(Icons.photo_library_outlined, size: 48),
              const SizedBox(height: 12),
              const Text('Galerinden en fazla 5 fotoğraf seç.'),
              FilledButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.photo),
                label: const Text('Fotoğraf seç'),
              ),
            ],
          ),
        ),
      _section('Son kullanılanlar'),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Çoklu seçim'),
          ),
          IconButton(
            onPressed: _photos.length < 5 ? () => _pick(camera: true) : null,
            icon: const Icon(Icons.camera_alt_outlined),
          ),
        ],
      ),
      if (_photos.isNotEmpty) _thumbs(reorder: true),
      _section('${_photos.length} fotoğraf seçildi'),
      OutlinedButton.icon(
        onPressed: _documents,
        icon: const Icon(Icons.attach_file),
        label: Text('Belge ekle (${_attachments.length}/5)'),
      ),
      for (var i = 0; i < _attachments.length; i++)
        InputChip(
          label: Text(_string(_attachments[i]['name'])),
          onDeleted: () => setState(() => _attachments.removeAt(i)),
        ),
      TextButton(onPressed: _drafts, child: const Text('Taslaklarım')),
    ],
  );

  void _adjustValue(double value) {
    if (_photos.isEmpty) return;
    final p = _photos[_selected];
    p.dirty = true;
    switch (_adjust) {
      case 'Parlaklık':
        p.brightness = value;
      case 'Kontrast':
        p.contrast = value;
      case 'Doygunluk':
        p.saturation = value;
      case 'Keskinlik':
        p.sharpness = value;
      case 'Sıcaklık':
        p.warmth = value;
      case 'Gölge':
        p.shadows = value;
    }
  }

  double _value(_ComposerPhoto p) => switch (_adjust) {
    'Parlaklık' => p.brightness,
    'Kontrast' => p.contrast,
    'Doygunluk' => p.saturation,
    'Keskinlik' => p.sharpness,
    'Sıcaklık' => p.warmth,
    _ => p.shadows,
  };

  Widget _editPhotoView() {
    if (_photos.isEmpty)
      return Column(
        children: [
          _progress(),
          const SizedBox(height: 20),
          const Text('Düzenlemek için fotoğraf seç.'),
          TextButton(onPressed: _pick, child: const Text('Fotoğraf seç')),
        ],
      );
    final p = _photos[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _progress(),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('Araçlar')),
            ButtonSegment(value: 1, label: Text('Filtreler')),
            ButtonSegment(value: 2, label: Text('Ayarlar')),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        const SizedBox(height: 12),
        _preview(),
        const SizedBox(height: 8),
        if (_tab == 0) ...[
          Wrap(
            spacing: 6,
            children: [
              for (final tool in [
                'Kırp',
                'Döndür',
                'Yakınlaştır',
                'Boyutlandır',
              ])
                ChoiceChip(
                  label: Text(tool),
                  selected: _tool == tool,
                  onSelected: (_) => setState(() {
                    _tool = tool;
                    if (tool == 'Döndür') {
                      p.turns = (p.turns + 1) % 4;
                      p.dirty = true;
                    }
                  }),
                ),
            ],
          ),
          if (_tool == 'Kırp' || _tool == 'Boyutlandır') ...[
            _section('Kırpma oranı'),
            Wrap(
              spacing: 6,
              children: [
                for (final ratio in ['Orijinal', '1:1', '4:5', '16:9'])
                  ChoiceChip(
                    label: Text(ratio),
                    selected: p.ratio == ratio,
                    onSelected: (_) => setState(() {
                      p.ratio = ratio;
                      p.dirty = true;
                    }),
                  ),
              ],
            ),
          ],
          if (_tool == 'Yakınlaştır')
            Slider(
              value: p.zoom,
              min: 1,
              max: 3,
              onChanged: (v) => setState(() {
                p.zoom = v;
                p.dirty = true;
              }),
            ),
          _section('Fotoğraf sırası'),
          _thumbs(reorder: true),
        ] else if (_tab == 1) ...[
          _section('Filtre seç'),
          Wrap(
            spacing: 6,
            children: [
              for (final filter in ['Orijinal', 'Doğal', 'Sıcak', 'Soğuk'])
                ChoiceChip(
                  label: Text(filter),
                  selected: p.filter == filter,
                  onSelected: (_) => setState(() {
                    p.filter = filter;
                    p.dirty = true;
                  }),
                ),
            ],
          ),
          _section('Filtre yoğunluğu · ${p.strength.round()}%'),
          Slider(
            value: p.strength,
            max: 100,
            onChanged: (v) => setState(() {
              p.strength = v;
              p.dirty = true;
            }),
          ),
        ] else ...[
          Wrap(
            spacing: 6,
            children: [
              for (final option in [
                'Parlaklık',
                'Kontrast',
                'Doygunluk',
                'Keskinlik',
                'Sıcaklık',
                'Gölge',
              ])
                ChoiceChip(
                  label: Text(option),
                  selected: option == _adjust,
                  onSelected: (_) => setState(() => _adjust = option),
                ),
            ],
          ),
          _section('$_adjust · ${_value(p).round()}'),
          Slider(
            value: _value(p),
            min: -100,
            max: 100,
            onChanged: (v) => setState(() => _adjustValue(v)),
          ),
          TextButton(
            onPressed: () => setState(() => _adjustValue(0)),
            child: const Text('Sıfırla'),
          ),
        ],
        if (_tab != 0) ...[
          GestureDetector(
            onLongPressStart: (_) => setState(() => _comparing = true),
            onLongPressEnd: (_) => setState(() => _comparing = false),
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Orijinalle karşılaştırmak için basılı tut'),
            ),
          ),
          _thumbs(reorder: true),
        ],
      ],
    );
  }

  Widget _option(
    IconData icon,
    String title,
    String value,
    VoidCallback action,
  ) => ListTile(
    leading: Icon(icon, color: labBlue),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 115),
          child: Text(value, overflow: TextOverflow.ellipsis),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
    onTap: action,
  );

  Widget _shareView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _progress(),
      if (_editing) ...[
        _section('Yayındaki gönderi'),
        if (_photos.isNotEmpty) _thumbs(reorder: true),
        TextButton.icon(
          onPressed: () => setState(() {
            _step = 1;
            _tab = 0;
          }),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Fotoğrafları düzenle'),
        ),
        TextButton.icon(
          onPressed: () => setState(() => _step = 0),
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Fotoğraf ekle'),
        ),
      ] else if (_photos.isNotEmpty) ...[
        _section('Önizleme · ${_photos.length} fotoğraf'),
        _thumbs(),
      ],
      _section('Açıklama'),
      TextField(
        controller: _description,
        minLines: 3,
        maxLines: 6,
        maxLength: 2200,
        decoration: const InputDecoration(hintText: 'Gönderi açıklaması'),
      ),
      _section(_editing ? 'Gönderi bilgileri' : 'Paylaşım seçenekleri'),
      LabPanel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _option(
              Icons.location_on_outlined,
              'Konum ekle',
              _location.isEmpty ? 'Ekle' : _location,
              () => _textOption('Konum ekle', _location, (v) => _location = v),
            ),
            _option(
              Icons.person_add_alt,
              'Kişi etiketle',
              _people.isEmpty ? 'Ekle' : '${_people.length} kişi',
              _tagPerson,
            ),
            _option(
              Icons.tag,
              'Hashtag',
              'Ekle',
              () => _textOption('Hashtag ekle', '', (v) {
                final tag = v.replaceAll('#', '').trim();
                if (tag.isNotEmpty && !_tags.contains(tag) && _tags.length < 8)
                  _tags.add(tag);
              }),
            ),
            Wrap(
              spacing: 5,
              children: [
                for (final tag in _tags)
                  InputChip(
                    label: Text('#$tag'),
                    onDeleted: () => setState(() => _tags.remove(tag)),
                  ),
              ],
            ),
            if (!_editing) ...[
              _option(
                Icons.public,
                'Görünürlük',
                switch (_visibility) {
                  'followers' => 'Takipçiler',
                  'private' => 'Yalnızca ben',
                  _ => 'Herkese açık',
                },
                () async {
                  final value = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: const Text('Görünürlük'),
                      children: [
                        for (final entry in {
                          'public': 'Herkese açık',
                          'followers': 'Takipçiler',
                          'private': 'Yalnızca ben',
                        }.entries)
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, entry.key),
                            child: Text(entry.value),
                          ),
                      ],
                    ),
                  );
                  if (value != null && mounted)
                    setState(() => _visibility = value);
                },
              ),
              SwitchListTile(
                title: const Text('Yorumlar açık'),
                value: _comments,
                onChanged: (v) => setState(() => _comments = v),
              ),
            ],
          ],
        ),
      ),
      if (_editing)
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          onPressed: _delete,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Gönderiyi sil'),
        ),
    ],
  );

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gönderi silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || _postId == null) return;
    try {
      await KariyerApi.postRequest(
        'DELETE',
        '/api/posts/$_postId',
        idToken: await _sessionToken(),
      );
      if (mounted)
        Navigator.pop(context, <String, dynamic>{'_deleted': _postId});
    } catch (error) {
      _message(error);
    }
  }

  Widget _success() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 18),
      const Center(child: CircleAvatar(radius: 28, child: Icon(Icons.check))),
      const SizedBox(height: 12),
      Center(
        child: Text(
          _editing ? 'Gönderi güncellendi' : 'Gönderi paylaşıldı',
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
      ),
      const Center(child: Text('Değişikliklerin kaydedildi.')),
      _section(_editing ? 'Güncellenen gönderi' : 'Paylaşılan gönderi'),
      LabPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _string(_asMap(_saved?['author'])['fullName'], 'Profilim'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(_description.text),
            if (_tags.isNotEmpty) Text(_tags.map((t) => '#$t').join(' ')),
            if (_photos.isNotEmpty) ...[const SizedBox(height: 10), _preview()],
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final title = _step == 3
        ? ''
        : _step == 0
        ? 'Yeni Gönderi'
        : _step == 1
        ? ['Fotoğraf Düzenleme', 'Filtreler', 'Fotoğraf Ayarları'][_tab]
        : _editing
        ? 'Gönderiyi Düzenle'
        : 'Gönderi Paylaşma';
    return PopScope<_Json>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_busy) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: _back,
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(title),
          centerTitle: true,
          actions: [
            if (_step == 0 && !_editing)
              TextButton(
                onPressed: () => setState(() {
                  _step = 1;
                  _tab = 0;
                }),
                child: const Text('İleri'),
              ),
          ],
        ),
        body: _step == 3
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: _success(),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: _step == 0
                    ? _selectView()
                    : _step == 1
                    ? _editPhotoView()
                    : _shareView(),
              ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () {
                            if (_step == 3) {
                              Navigator.pop(context, _saved);
                            } else if (_step == 2) {
                              _save();
                            } else {
                              setState(() {
                                _step++;
                                if (_step == 1) _tab = 0;
                              });
                            }
                          },
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _step == 3
                                ? 'Ana sayfaya dön'
                                : _step == 2
                                ? (_editing
                                      ? 'Değişiklikleri kaydet'
                                      : 'Paylaş')
                                : 'İleri',
                          ),
                  ),
                ),
                if (_step < 3 && !_editing)
                  TextButton(
                    onPressed: _busy ? null : () => _save(draft: true),
                    child: const Text('Taslak kaydet'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PostCommentsPage extends StatefulWidget {
  const _PostCommentsPage({required this.postId});
  final String postId;
  @override
  State<_PostCommentsPage> createState() => _PostCommentsPageState();
}

class _PostCommentsPageState extends State<_PostCommentsPage> {
  final _input = TextEditingController();
  final Set<String> _expanded = {};
  List<_Json> _comments = [];
  _Json? _reply;
  bool _loading = true, _busy = false, _enabled = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await KariyerApi.postRequest(
        'GET',
        '/api/posts/${widget.postId}/detail',
        idToken: await _sessionToken(),
      );
      if (!mounted) return;
      setState(() {
        _comments = (data['comments'] as List? ?? [])
            .whereType<_Json>()
            .toList();
        _enabled = data['commentsEnabled'] != false;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = error.toString();
        });
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await KariyerApi.postRequest(
        'POST',
        '/api/posts/${widget.postId}/comments',
        idToken: await _sessionToken(),
        body: {'text': text, if (_reply != null) 'parentId': _reply!['_id']},
      );
      if (!mounted) return;
      setState(() {
        if (_reply != null) _expanded.add(_string(_reply!['_id']));
        _reply = null;
        _input.clear();
      });
      await _load();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _like(_Json comment) async {
    try {
      final result = await KariyerApi.postRequest(
        'POST',
        '/api/posts/${widget.postId}/comments/${comment['_id']}/like',
        idToken: await _sessionToken(),
        body: const {},
      );
      if (!mounted) return;
      setState(() {
        final likes = List<dynamic>.filled(
          (result['likesCount'] as num).toInt(),
          null,
        );
        comment['likes'] = likes;
        comment['isLiked'] = result['liked'];
      });
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Widget _row(_Json comment, {bool child = false}) {
    final user = _asMap(comment['user']);
    final id = _string(comment['_id']);
    final replies = _comments
        .where((c) => _string(c['parentId']) == id && id.isNotEmpty)
        .toList();
    final likes = comment['likes'] as List? ?? const [];
    final name = _string(
      user['username'],
      _string(user['fullName'], 'Kullanıcı'),
    );
    return Padding(
      padding: EdgeInsets.only(left: child ? 42 : 0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => _openPerson(context, user),
                  child: LabAvatar(
                    name: name,
                    url: _string(user['avatarUrl']),
                    radius: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => _openPerson(context, user),
                        child: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(_string(comment['text'])),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        children: [
                          Text(
                            '${likes.length} beğeni',
                            style: const TextStyle(
                              fontSize: 12,
                              color: labMuted,
                            ),
                          ),
                          if (_enabled && !child)
                            TextButton(
                              onPressed: () => setState(() => _reply = comment),
                              child: const Text('Yanıtla'),
                            ),
                        ],
                      ),
                      if (replies.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() {
                            if (!_expanded.add(id)) _expanded.remove(id);
                          }),
                          child: Text(
                            _expanded.contains(id)
                                ? 'Yanıtları gizle'
                                : '${replies.length} yanıtı gör',
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _like(comment),
                  icon: Icon(
                    comment['isLiked'] == true
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: comment['isLiked'] == true ? labBlue : labMuted,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          if (_expanded.contains(id))
            for (final reply in replies) _row(reply, child: true),
          if (!child) const Divider(height: 1),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yorumlar')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: TextButton(
              onPressed: () {
                setState(() => _loading = true);
                _load();
              },
              child: const Text('Yeniden dene'),
            ),
          )
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('${_comments.length} yorum'),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (_comments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Henüz yorum yok.'),
                      ),
                    for (final c in _comments.where(
                      (c) => _string(c['parentId']).isEmpty,
                    ))
                      _row(c),
                  ],
                ),
              ),
            ],
          ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_reply != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_string(_asMap(_reply!['user'])['username'], 'Kullanıcı')} kullanıcısına yanıt veriyorsun',
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _reply = null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            if (_enabled)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        hintText: 'Yorum yaz...',
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.send_outlined, color: labBlue),
                  ),
                ],
              )
            else
              const Text('Yorumlar kapalı.'),
          ],
        ),
      ),
    ),
  );
}

class _PostLikersPage extends StatefulWidget {
  const _PostLikersPage({required this.postId});
  final String postId;
  @override
  State<_PostLikersPage> createState() => _PostLikersPageState();
}

class _PostLikersPageState extends State<_PostLikersPage> {
  final _search = TextEditingController();
  List<_Json> _users = [];
  final Set<String> _busy = {};
  bool _loading = true, _failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final users = await KariyerApi.records(
        '/api/posts/${widget.postId}/likers',
        idToken: await _sessionToken(),
      );
      if (mounted)
        setState(() {
          _users = users;
          _loading = false;
          _failed = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<void> _follow(_Json user) async {
    final id = _string(user['_id']);
    if (!_busy.add(id)) return;
    setState(() {});
    try {
      final result = await KariyerApi.toggleFollow(
        idToken: await _sessionToken(),
        userId: id,
        followed: user['followed'] != true,
      );
      if (mounted)
        setState(() => user['followed'] = result['followed'] == true);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      _busy.remove(id);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.toLowerCase();
    final users = _users.where(
      (u) => '${_string(u['fullName'])} ${_string(u['username'])}'
          .toLowerCase()
          .contains(query),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Beğenenler')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('${_users.length} beğeni'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Kullanıcı ara...',
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _failed
                ? Center(
                    child: TextButton(
                      onPressed: () {
                        setState(() => _loading = true);
                        _load();
                      },
                      child: const Text('Yeniden dene'),
                    ),
                  )
                : ListView(
                    children: [
                      for (final u in users)
                        ListTile(
                          leading: LabAvatar(
                            name: _string(u['fullName']),
                            url: _string(u['avatarUrl']),
                          ),
                          title: Text(
                            _string(u['fullName'], 'Kullanıcı'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '@${_string(u['username'])}\n${_string(u['role'])}',
                          ),
                          onTap: () => _openPerson(context, u),
                          trailing: u['isSelf'] == true
                              ? null
                              : u['followed'] == true
                              ? OutlinedButton(
                                  onPressed: _busy.contains(_string(u['_id']))
                                      ? null
                                      : () => _follow(u),
                                  child: const Text('Takip ediliyor'),
                                )
                              : FilledButton(
                                  onPressed: _busy.contains(_string(u['_id']))
                                      ? null
                                      : () => _follow(u),
                                  child: const Text('Takip et'),
                                ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
