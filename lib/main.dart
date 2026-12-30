import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';
import 'api.dart';
import 'design_system.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  runApp(const KariyerApp());
}

const Color pageColor = labBackground;
const Color inkColor = Color(0xFF0F172A);
const Color mutedColor = Color(0xFF64748B);
const Color primaryColor = labBlue;
const Color editorColor = Color(0xFF061A49);

class KariyerApp extends StatelessWidget {
  const KariyerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: labThemeController,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Karina',
        theme: labThemeController.theme,
        builder: (context, child) => kIsWeb
            ? child ?? const SizedBox.shrink()
            : Container(
                color: const Color(0xFFE9EDF4),
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: child,
                ),
              ),
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) return _applicationHome();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data == null ? const AuthPage() : _applicationHome();
      },
    );
  }

  Widget _applicationHome() => AppShell(
    careerBuilder: (_) => const KariyerKesfetSayfasi(),
    codeBuilder: (roleName) => KodEtkinligiSayfasi(roleName: roleName),
  );
}

class Meslek {
  const Meslek({
    required this.id,
    required this.slug,
    required this.ad,
    required this.aciklama,
    required this.sirket,
    required this.konum,
    required this.kategori,
    required this.ikon,
    required this.beceriler,
    required this.yolHaritasi,
  });

  final String id;
  final String slug;
  final String ad;
  final String aciklama;
  final String sirket;
  final String konum;
  final String kategori;
  final IconData ikon;
  final List<String> beceriler;
  final List<String> yolHaritasi;

  factory Meslek.fromJson(Map<String, dynamic> json) {
    final title = (json['title'] ?? 'Kariyer').toString();
    final iconKey = (json['icon'] ?? '').toString().toLowerCase();
    final titleLower = title.toLowerCase();
    final kategori =
        iconKey.contains('design') || titleLower.contains('tasarım')
        ? 'Tasarım'
        : iconKey.contains('brain') ||
              titleLower.contains('ai') ||
              titleLower.contains('veri')
        ? 'Veri & Yapay Zeka'
        : 'Yazılım';
    final icon = iconKey.contains('design')
        ? Icons.design_services_outlined
        : iconKey.contains('mobile') || titleLower.contains('mobile')
        ? Icons.phone_android_rounded
        : iconKey.contains('brain') || titleLower.contains('ai')
        ? Icons.memory_rounded
        : iconKey.contains('security')
        ? Icons.security_rounded
        : Icons.code_rounded;

    List<String> stringList(dynamic value) => value is List
        ? value.whereType<String>().toList(growable: false)
        : const <String>[];

    return Meslek(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      slug: (json['slug'] ?? json['_id'] ?? '').toString(),
      ad: title,
      aciklama: (json['description'] ?? '').toString(),
      sirket: (json['company'] ?? '').toString(),
      konum: (json['location'] ?? '').toString(),
      kategori: kategori,
      ikon: icon,
      beceriler: stringList(json['skills']).isNotEmpty
          ? stringList(json['skills'])
          : stringList(json['requiredSkills']),
      yolHaritasi: stringList(json['roadmap']),
    );
  }
}

class KariyerKesfetSayfasi extends StatefulWidget {
  const KariyerKesfetSayfasi({super.key});

  @override
  State<KariyerKesfetSayfasi> createState() => _KariyerKesfetSayfasiState();
}

class _KariyerKesfetSayfasiState extends State<KariyerKesfetSayfasi> {
  String _kategori = 'Tümü';
  String _arama = '';
  late Future<List<Meslek>> _kariyerler;

  @override
  void initState() {
    super.initState();
    _kariyerler = _kariyerleriYukle();
  }

  Future<List<Meslek>> _kariyerleriYukle() async {
    final rows = await KariyerApi.careers();
    return rows.map(Meslek.fromJson).toList(growable: false);
  }

  List<Meslek> _filtrele(List<Meslek> kariyerler) => kariyerler
      .where((meslek) {
        final kategoriUygun =
            _kategori == 'Tümü' || meslek.kategori == _kategori;
        final arama = _arama.toLowerCase();
        final aramaUygun =
            meslek.ad.toLowerCase().contains(arama) ||
            meslek.aciklama.toLowerCase().contains(arama) ||
            meslek.beceriler.any(
              (beceri) => beceri.toLowerCase().contains(arama),
            );
        return kategoriUygun && aramaUygun;
      })
      .toList(growable: false);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          LabHeader(
            title: 'Kariyer Keşfet',
            onBack: Navigator.canPop(context)
                ? () => Navigator.pop(context)
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (value) => setState(() {
                _arama = value;
              }),
              decoration: const InputDecoration(
                hintText: 'Rol ve meslek ara...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final category in const [
                  'Tümü',
                  'Yazılım',
                  'Tasarım',
                  'Veri & Yapay Zeka',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _kategori == category,
                      onSelected: (_) => setState(() {
                        _kategori = category;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 13, 16, 9),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Popüler Meslekler',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Meslek>>(
              future: _kariyerler,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError)
                  return _YuklemeHatasi(
                    mesaj: snapshot.error.toString(),
                    yenidenDene: () => setState(() {
                      _kariyerler = _kariyerleriYukle();
                    }),
                  );
                final careers = _filtrele(snapshot.data ?? const []);
                if (careers.isEmpty)
                  return const Center(
                    child: Text('Bu aramada meslek bulunamadı.'),
                  );
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                  itemCount: careers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 9),
                  itemBuilder: (context, i) {
                    final career = careers[i];
                    return _MeslekSatiri(
                      meslek: career,
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => MeslekDetaySayfasi(meslek: career),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _YuklemeHatasi extends StatelessWidget {
  const _YuklemeHatasi({required this.mesaj, required this.yenidenDene});

  final String mesaj;
  final VoidCallback yenidenDene;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 36, color: mutedColor),
          const SizedBox(height: 12),
          Text(
            mesaj,
            textAlign: TextAlign.center,
            style: const TextStyle(color: mutedColor),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: yenidenDene,
            icon: const Icon(Icons.refresh),
            label: const Text('Yeniden dene'),
          ),
        ],
      ),
    ),
  );
}

class _MeslekSatiri extends StatelessWidget {
  const _MeslekSatiri({required this.meslek, required this.onTap});

  final Meslek meslek;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: LabPanel(
      child: Row(
        children: [
          LabIconBox(icon: meslek.ikon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meslek.ad,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meslek.aciklama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: labMuted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: labMuted),
        ],
      ),
    ),
  );
}

class MeslekDetaySayfasi extends StatefulWidget {
  const MeslekDetaySayfasi({super.key, required this.meslek});

  final Meslek meslek;

  @override
  State<MeslekDetaySayfasi> createState() => _MeslekDetaySayfasiState();
}

class _MeslekDetaySayfasiState extends State<MeslekDetaySayfasi> {
  late Future<Map<String, dynamic>> _detay;

  @override
  void initState() {
    super.initState();
    _detay = KariyerApi.career(widget.meslek.slug);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meslek Tanıtımı')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _detay,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return _YuklemeHatasi(
            mesaj: snapshot.error.toString(),
            yenidenDene: () => setState(() {
              _detay = KariyerApi.career(widget.meslek.slug);
            }),
          );
        final data = snapshot.data ?? const <String, dynamic>{};
        final career = data['career'] is Map<String, dynamic>
            ? Meslek.fromJson(data['career'])
            : widget.meslek;
        final events = (data['events'] as List? ?? const [])
            .whereType<Map<String, dynamic>>();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LabPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      LabIconBox(icon: career.ikon),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              career.kategori,
                              style: const TextStyle(
                                color: labMuted,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              career.ad,
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    career.aciklama,
                    style: const TextStyle(color: labMuted, height: 1.4),
                  ),
                  if (career.beceriler.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      children: [
                        for (final skill in career.beceriler)
                          Chip(
                            label: Text(skill),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (career.beceriler.isNotEmpty)
              LabPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Temel Yetkinlikler',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        for (final skill in career.beceriler)
                          Chip(label: Text(skill)),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            if (career.yolHaritasi.isNotEmpty)
              LabPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Öğrenme Yol Haritası',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (var i = 0; i < career.yolHaritasi.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(child: Text((i + 1).toString())),
                        title: Text(career.yolHaritasi[i]),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => KodEtkinligiSayfasi(roleName: career.ad),
                ),
              ),
              icon: const Icon(Icons.code),
              label: const Text('Kod Yazma Alanı'),
            ),
            for (final event in events)
              Card(
                child: ListTile(
                  title: Text((event['title'] ?? 'Etkinlik').toString()),
                  subtitle: Text((event['description'] ?? '').toString()),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class KodEtkinligiSayfasi extends StatefulWidget {
  const KodEtkinligiSayfasi({super.key, required this.roleName});

  final String roleName;

  @override
  State<KodEtkinligiSayfasi> createState() => _KodEtkinligiSayfasiState();
}

class _KodEtkinligiSayfasiState extends State<KodEtkinligiSayfasi> {
  static const List<Map<String, String>> _fallbackLanguages = [
    {'id': 'java-openjdk', 'name': 'Java'},
    {'id': 'javascript-node', 'name': 'JavaScript'},
    {'id': 'css', 'name': 'CSS'},
    {'id': 'python3', 'name': 'Python'},
  ];

  late final TextEditingController _codeController;
  final TextEditingController _stdinController = TextEditingController();
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();
  List<Map<String, dynamic>> _languages = _fallbackLanguages;
  String _language = 'python3';
  String _output = 'Çalıştır düğmesine basınca sonuç burada görünecek.';
  bool _hasRun = false;
  bool _success = false;
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
    _loadLanguages();
  }

  Future<void> _loadLanguages() async {
    try {
      final languages = await KariyerApi.codeLanguages();
      if (!mounted || languages.isEmpty) return;
      setState(() {
        _languages = languages;
        if (!languages.any((language) => language['id'] == _language)) {
          _language = languages.first['id'].toString();
        }
      });
    } on KariyerApiException {
      // Keep the common-language choices visible if the language service is offline.
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _stdinController.dispose();
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  void _diliDegistir(String? languageId) {
    if (languageId == null) return;
    setState(() {
      _language = languageId;
      _hasRun = false;
      _output = 'Çalıştır düğmesine basınca sonuç burada görünecek.';
    });
  }

  Future<void> _calistir() async {
    final code = _codeController.text;
    if (code.trim().isEmpty) {
      setState(() {
        _hasRun = true;
        _success = false;
        _output = 'Kod alanı boş. Önce kodunu yaz.';
      });
      return;
    }
    if (_language == 'python3' &&
        RegExp(r'\binput\s*\(').hasMatch(code) &&
        _stdinController.text.trim().isEmpty) {
      setState(() {
        _hasRun = true;
        _success = false;
        _output = 'Bu Python kodu input() ile bir cevap bekliyor. Girdi kutusuna örneğin Nazlı yazıp yeniden ÇALIŞTIR.';
      });
      return;
    }

    setState(() {
      _isRunning = true;
      _hasRun = true;
      _success = false;
      _output = 'Kod sunucuya gönderiliyor…';
    });

    try {
      final result = await KariyerApi.runCode(
        language: _language,
        code: code,
        stdin: _stdinController.text,
      );
      if (!mounted) return;
      setState(() {
        _success = result['success'] == true;
        _output =
            (result['success'] == true
                    ? result['output']
                    : result['error'] ??
                          result['output'] ??
                          result['message'] ??
                          'Kod çalıştırılamadı.')
                .toString();
      });
    } on KariyerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _success = false;
        _output = error.message;
      });
    } finally {
      if (mounted) setState(() => _isRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kod Yazma Alanı')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _language,
                isExpanded: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.code)),
                items: [
                  for (final language in _languages)
                    DropdownMenuItem(
                      value: language['id'].toString(),
                      child: Text(language['name'].toString()),
                    ),
                ],
                onChanged: _diliDegistir,
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _isRunning ? null : _calistir,
              icon: const Icon(Icons.play_arrow),
              label: Text(_isRunning ? 'Çalışıyor' : 'Çalıştır'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 340,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            children: [
              Container(
                height: 42,
                color: const Color(0xFF29374A),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.code,
                      color: Colors.lightBlueAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      'Kodunuz',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Kodu kopyala',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _codeController.text),
                        );
                        if (context.mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Kod kopyalandı.')),
                          );
                      },
                      icon: const Icon(
                        Icons.copy,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _codeController,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  cursorColor: Colors.white,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.6,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Kodunu buraya yaz...',
                    hintStyle: TextStyle(color: Colors.blueGrey),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _stdinController,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Program girdisi (isteğe bağlı)',
          ),
        ),
        const SizedBox(height: 10),
        LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Çıktı / Konsol',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
              ),
              const SizedBox(height: 8),
              Text(
                _output,
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: _hasRun && !_success ? Colors.red : labMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
