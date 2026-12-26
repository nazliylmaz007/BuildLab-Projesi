import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';
import 'api.dart';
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

const Color pageColor = Color(0xFFF8FAFC);
const Color inkColor = Color(0xFF0F172A);
const Color mutedColor = Color(0xFF64748B);
const Color primaryColor = Color(0xFF607CBC);
const Color editorColor = Color(0xFF061A49);

class KariyerApp extends StatelessWidget {
  const KariyerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BuildLab',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: pageColor,
        colorScheme: ColorScheme.fromSeed(seedColor: primaryColor),
      ),
      builder: (context, child) => Container(
        color: const Color(0xFFE9EDF4),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: child,
        ),
      ),
      home: const AuthGate(),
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _BaslikCubugu(title: 'Kariyer keşfet', showBack: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 17, 25, 0),
              child: SizedBox(
                height: 38,
                child: TextField(
                  onChanged: (value) => setState(() => _arama = value),
                  decoration: InputDecoration(
                    hintText: 'Rol ve meslek ara...',
                    hintStyle: const TextStyle(
                      color: Color(0xFF909090),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF909090),
                      size: 21,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 57,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(15, 8, 10, 0),
                child: Row(
                  children: [
                    for (final category in const [
                      'Tümü',
                      'Yazılım',
                      'Tasarım',
                      'Veri & Yapay Zeka',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 21),
                        child: InkWell(
                          onTap: () => setState(() => _kategori = category),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                category,
                                style: TextStyle(
                                  color: _kategori == category
                                      ? primaryColor
                                      : const Color(0xFF909090),
                                  fontSize: 14,
                                  fontWeight: _kategori == category
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Container(
                                height: 3,
                                width: category == 'Tümü' ? 40 : null,
                                constraints: category == 'Tümü'
                                    ? null
                                    : const BoxConstraints(minWidth: 0),
                                decoration: BoxDecoration(
                                  color: _kategori == category
                                      ? primaryColor
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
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
            const Padding(
              padding: EdgeInsets.fromLTRB(15, 10, 15, 7),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Popüler Meslekler',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: inkColor,
                  ),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Meslek>>(
                future: _kariyerler,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _YuklemeHatasi(
                      mesaj: snapshot.error.toString(),
                      yenidenDene: () =>
                          setState(() { _kariyerler = _kariyerleriYukle(); }),
                    );
                  }
                  final kariyerler = _filtrele(snapshot.data ?? const []);
                  if (kariyerler.isEmpty) {
                    return const Center(
                      child: Text('Bu aramada meslek bulunamadı.'),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 58),
                    itemCount: kariyerler.length,
                    separatorBuilder: (context, index) => const Padding(
                      padding: EdgeInsets.only(left: 49),
                      child: Divider(height: 1, color: Color(0xFF9B9B9B)),
                    ),
                    itemBuilder: (context, index) {
                      final meslek = kariyerler[index];
                      return _MeslekSatiri(
                        meslek: meslek,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => MeslekDetaySayfasi(meslek: meslek),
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

class _BaslikCubugu extends StatelessWidget {
  const _BaslikCubugu({required this.title, this.showBack = false});

  final String title;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Row(
        children: [
          if (showBack)
            IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back, size: 28, color: inkColor),
            )
          else
            const SizedBox(width: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: inkColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MeslekSatiri extends StatelessWidget {
  const _MeslekSatiri({required this.meslek, required this.onTap});

  final Meslek meslek;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 101,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Icon(meslek.ikon, size: 39, color: inkColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meslek.ad,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: inkColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      meslek.aciklama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      [
                        meslek.sirket,
                        meslek.konum,
                      ].where((value) => value.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF909090),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _BaslikCubugu(title: '', showBack: true),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _detay,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _YuklemeHatasi(
                      mesaj: snapshot.error.toString(),
                      yenidenDene: () => setState(
                        () => _detay = KariyerApi.career(widget.meslek.slug),
                      ),
                    );
                  }

                  final payload = snapshot.data ?? const <String, dynamic>{};
                  final rawCareer = payload['career'];
                  final career = rawCareer is Map<String, dynamic>
                      ? Meslek.fromJson(rawCareer)
                      : widget.meslek;
                  final rawEvents = payload['events'];
                  final events = rawEvents is List
                      ? rawEvents.whereType<Map<String, dynamic>>().toList()
                      : const <Map<String, dynamic>>[];

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(26, 0, 20, 24),
                    children: [
                      Text(
                        career.ad,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: inkColor,
                        ),
                      ),
                      if (career.sirket.isNotEmpty ||
                          career.konum.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          [
                            career.sirket,
                            career.konum,
                          ].where((value) => value.isNotEmpty).join(' · '),
                          style: const TextStyle(
                            fontSize: 13,
                            color: mutedColor,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      const Text(
                        'Rol hakkında',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: inkColor,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        career.aciklama,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.42,
                          color: mutedColor,
                        ),
                      ),
                      if (career.beceriler.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        const Text(
                          'Beceriler',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: inkColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final skill in career.beceriler)
                              Chip(label: Text(skill)),
                          ],
                        ),
                      ],
                      if (career.yolHaritasi.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'Öğrenme yol haritası',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: inkColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < career.yolHaritasi.length; i++)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: CircleAvatar(
                              radius: 15,
                              child: Text('${i + 1}'),
                            ),
                            title: Text(career.yolHaritasi[i]),
                          ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  KodEtkinligiSayfasi(roleName: career.ad),
                            ),
                          ),
                          icon: const Icon(Icons.code, size: 19),
                          label: const Text('Kod etkinliğine başla'),
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryColor,
                          ),
                        ),
                      ),
                      if (events.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        const Text(
                          'Etkinlikler',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: inkColor,
                          ),
                        ),
                        for (final event in events)
                          Card(
                            child: ListTile(
                              title: Text(
                                (event['title'] ?? 'Etkinlik').toString(),
                              ),
                              subtitle: Text(
                                (event['description'] ?? '').toString(),
                              ),
                              leading: const Icon(Icons.event_outlined),
                            ),
                          ),
                      ],
                      const SizedBox(height: 20),
                      const Text(
                        'Yorumlar ve yorum gönderme bu ekranda henüz sunucuya bağlı değil.',
                        style: TextStyle(fontSize: 13, color: mutedColor),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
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
        _output =
            'Bu Python kodu input() ile bir cevap bekliyor. Girdi kutusuna örneğin Nazlı yazıp yeniden ÇALIŞTIR.';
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 66,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(
                      Icons.arrow_back,
                      size: 27,
                      color: inkColor,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  const Text(
                    'Kodunuz',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    height: 27,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DBED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _language,
                        icon: const Icon(
                          Icons.keyboard_arrow_down,
                          size: 17,
                          color: primaryColor,
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          color: primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                        items: [
                          for (final language in _languages)
                            DropdownMenuItem(
                              value: language['id']?.toString(),
                              child: Text(language['name']?.toString() ?? ''),
                            ),
                        ],
                        onChanged: _diliDegistir,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                flex: 6,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: editorColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFF0B4177),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        child: const Row(
                          children: [
                            _WindowDot(color: Color(0xFFFF7777)),
                            SizedBox(width: 8),
                            _WindowDot(color: Color(0xFFFFD45D)),
                            SizedBox(width: 8),
                            _WindowDot(color: Color(0xFF7ED27B)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Scrollbar(
                          controller: _verticalController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _verticalController,
                            child: Scrollbar(
                              controller: _horizontalController,
                              thumbVisibility: true,
                              notificationPredicate: (notification) =>
                                  notification.metrics.axis == Axis.horizontal,
                              child: SingleChildScrollView(
                                controller: _horizontalController,
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: 620,
                                  height: 345,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      ValueListenableBuilder<TextEditingValue>(
                                        valueListenable: _codeController,
                                        builder: (context, value, child) {
                                          final lineCount =
                                              '\n'
                                                  .allMatches(value.text)
                                                  .length +
                                              1;
                                          return Container(
                                            width: 35,
                                            padding: const EdgeInsets.only(
                                              left: 11,
                                              top: 18,
                                            ),
                                            color: editorColor,
                                            child: Text(
                                              List.generate(
                                                lineCount + 4,
                                                (index) => '${index + 1}',
                                              ).join('\n'),
                                              style: const TextStyle(
                                                fontFamily: 'monospace',
                                                fontSize: 14,
                                                height: 2.1,
                                                color: Color(0xFF7888A5),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      Expanded(
                                        child: TextField(
                                          controller: _codeController,
                                          maxLines: null,
                                          expands: true,
                                          keyboardType: TextInputType.multiline,
                                          textAlignVertical:
                                              TextAlignVertical.top,
                                          cursorColor: Colors.white,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 14,
                                            height: 2.1,
                                            color: Colors.white,
                                          ),
                                          decoration: const InputDecoration(
                                            border: InputBorder.none,
                                            hintText: 'Kodunu buraya yaz…',
                                            hintStyle: TextStyle(
                                              color: Color(0xFF7888A5),
                                            ),
                                            contentPadding: EdgeInsets.fromLTRB(
                                              0,
                                              18,
                                              15,
                                              28,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _stdinController,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.input, size: 18),
                  hintText: 'input() yanıtı (ör. Nazlı)',
                  helperText: 'Birden fazla yanıtta her satıra bir tane yaz.',
                  filled: true,
                  fillColor: const Color(0xFFD8DBED),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: FilledButton(
                  onPressed: _isRunning ? null : _calistir,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD8DBED),
                    foregroundColor: primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isRunning
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'ÇALIŞTIR',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 24, bottom: 11),
                child: Text(
                  'Sonuç',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(
                  minHeight: 100,
                  maxHeight: 130,
                ),
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFD8DBED),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Çıktı',
                      style: TextStyle(fontSize: 14, color: Color(0xFF909090)),
                    ),
                    const SizedBox(height: 7),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          _output,
                          style: const TextStyle(
                            fontSize: 13,
                            color: mutedColor,
                          ),
                        ),
                      ),
                    ),
                    if (_hasRun)
                      Row(
                        children: [
                          Icon(
                            _success ? Icons.circle : Icons.info,
                            size: 11,
                            color: _success ? Colors.green : Colors.deepOrange,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              _success
                                  ? 'Kod başarıyla çalıştı'
                                  : 'Etkinlik sonucu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _success
                                    ? Colors.green
                                    : Colors.deepOrange,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowDot extends StatelessWidget {
  const _WindowDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
