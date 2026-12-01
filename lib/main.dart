import 'package:flutter/material.dart';

void main() {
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
      title: 'EnginNet • Kariyer',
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
      home: const KariyerKesfetSayfasi(),
    );
  }
}

class Meslek {
  const Meslek({
    required this.ad,
    required this.aciklama,
    required this.yorum,
    required this.kategori,
    required this.ikon,
  });

  final String ad;
  final String aciklama;
  final int yorum;
  final String kategori;
  final IconData ikon;
}

const List<Meslek> meslekler = [
  Meslek(
    ad: 'Frontend Developer',
    aciklama: 'Web ve kullanıcı arayüzü geliştiricisi',
    yorum: 64,
    kategori: 'Yazılım',
    ikon: Icons.code_rounded,
  ),
  Meslek(
    ad: 'UI/UX Designer',
    aciklama: 'Arayüz ve kullanıcı deneyim tasarımı',
    yorum: 42,
    kategori: 'Tasarım',
    ikon: Icons.design_services_outlined,
  ),
  Meslek(
    ad: 'AI engineer',
    aciklama: 'Yapay zeka ve makine öğrenimi modelleri',
    yorum: 30,
    kategori: 'Veri & Yapay Zeka',
    ikon: Icons.memory_rounded,
  ),
  Meslek(
    ad: 'Mobile Developer',
    aciklama: 'iOS ve Android uygulama geliştiricisi',
    yorum: 29,
    kategori: 'Yazılım',
    ikon: Icons.phone_android_rounded,
  ),
  Meslek(
    ad: 'Cybersecurity Analyst',
    aciklama: 'Sistem ve ağ güvenliği',
    yorum: 20,
    kategori: 'Yazılım',
    ikon: Icons.security_rounded,
  ),
];

class KariyerKesfetSayfasi extends StatefulWidget {
  const KariyerKesfetSayfasi({super.key});

  @override
  State<KariyerKesfetSayfasi> createState() => _KariyerKesfetSayfasiState();
}

class _KariyerKesfetSayfasiState extends State<KariyerKesfetSayfasi> {
  String _kategori = 'Tümü';
  String _arama = '';

  List<Meslek> get _gorunenMeslekler => meslekler.where((meslek) {
        final kategoriUygun = _kategori == 'Tümü' || meslek.kategori == _kategori;
        final aramaUygun = meslek.ad.toLowerCase().contains(_arama.toLowerCase()) ||
            meslek.aciklama.toLowerCase().contains(_arama.toLowerCase());
        return kategoriUygun && aramaUygun;
      }).toList();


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
                    hintStyle: const TextStyle(color: Color(0xFF909090), fontSize: 14),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF909090), size: 21),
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
                                  color: _kategori == category ? primaryColor : const Color(0xFF909090),
                                  fontSize: 14,
                                  fontWeight: _kategori == category ? FontWeight.w600 : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Container(
                                height: 3,
                                width: category == 'Tümü' ? 40 : null,
                                constraints: category == 'Tümü' ? null : const BoxConstraints(minWidth: 0),
                                decoration: BoxDecoration(
                                  color: _kategori == category ? primaryColor : Colors.transparent,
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
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: inkColor),
                ),
              ),
            ),
            Expanded(
              child: _gorunenMeslekler.isEmpty
                  ? const Center(child: Text('Bu aramada meslek bulunamadı.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 0, 58),
                      itemCount: _gorunenMeslekler.length,
                      separatorBuilder: (context, index) => const Padding(
                        padding: EdgeInsets.only(left: 49),
                        child: Divider(height: 1, color: Color(0xFF9B9B9B)),
                      ),
                      itemBuilder: (context, index) {
                        final meslek = _gorunenMeslekler[index];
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
                    ),
            ),
          ],
        ),
      ),
    );
  }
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
          Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: inkColor)),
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
                    Text(meslek.ad, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: inkColor)),
                    const SizedBox(height: 5),
                    Text(meslek.aciklama, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: mutedColor)),
                    const SizedBox(height: 7),
                    Text('${meslek.yorum} yorum', style: const TextStyle(fontSize: 11, color: Color(0xFF909090))),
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

class MeslekDetaySayfasi extends StatelessWidget {
  const MeslekDetaySayfasi({super.key, required this.meslek});

  final Meslek meslek;

  @override
  Widget build(BuildContext context) {
    final isFrontend = meslek.ad == 'Frontend Developer';
    final technologies = isFrontend
        ? const ['HTML/CSS', 'JavaScript', 'TypeScript', 'React']
        : const ['Temel bilgiler', 'Araçlar', 'Proje geliştirme'];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _BaslikCubugu(title: '', showBack: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(26, 0, 20, 20),
                children: [
                  Text(meslek.ad, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: inkColor)),
                  const SizedBox(height: 9),
                  const Text('Rol Hakkında', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: inkColor)),
                  const SizedBox(height: 7),
                  Text(
                    isFrontend
                        ? 'Kullanıcıların doğrudan etkileşime girdiği web ve mobil arayüzleri modern teknolojilerle geliştiren, tasarım ile yazılım arasındaki köprüyü kuran uzmanlık alanıdır.'
                        : '${meslek.aciklama}. Bu alanda çalışanlar gerçek ihtiyaçlara yönelik çözümler tasarlar ve geliştirir.',
                    style: const TextStyle(fontSize: 16, height: 1.42, color: mutedColor),
                  ),
                  const SizedBox(height: 22),
                  const Text('Popüler Teknolojiler & Araçlar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: inkColor)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 20,
                    runSpacing: 9,
                    children: [for (final tech in technologies) Text(tech, style: const TextStyle(fontSize: 13, color: Color(0xFF909090)))],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => KodEtkinligiSayfasi(roleName: meslek.ad)),
                      ),
                      icon: const Icon(Icons.code, size: 19),
                      label: const Text('Kod etkinliğine başla'),
                      style: FilledButton.styleFrom(backgroundColor: primaryColor),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 18, bottom: 7),
                    child: Divider(color: Color(0xFF9B9B9B)),
                  ),
                  Text('Çalışma Yorumları  (${meslek.yorum})',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: inkColor)),
                  const SizedBox(height: 17),
                  const _YorumSatiri(
                    ad: 'Ahmet Yılmaz',
                    unvan: '3. Yıl  (Frontend Dev)',
                    yorum: 'Kariyere bu alanda başlamak isteyenlere kesinlikle tavsiye ederim. Başlangıçta HTML, CSS ve JavaScript mantığını çok sağlam oturtmak gerekiyor.',
                    zaman: '2 gün önce · Yanıtla',
                  ),
                  const Divider(height: 28, indent: 52, color: Color(0xFF9B9B9B)),
                  const _YorumSatiri(
                    ad: 'Elif Kaya',
                    unvan: 'Stajyer  (React öğreniyor)',
                    yorum: 'Görsel bir şeyler üretmeyi sevenler için çok eğlenceli bir alan. Sürekli güncel kalmak ve pratik projeler geliştirmek önemli.',
                    zaman: '5 gün önce · Yanıtla',
                  ),
                ],
              ),
            ),
            const _YorumKutusu(),
          ],
        ),
      ),
    );
  }
}

class _YorumSatiri extends StatelessWidget {
  const _YorumSatiri({required this.ad, required this.unvan, required this.yorum, required this.zaman});

  final String ad;
  final String unvan;
  final String yorum;
  final String zaman;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CircleAvatar(radius: 22, backgroundColor: Color(0xFF64748B), child: Icon(Icons.person, color: Colors.white)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(ad, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
              const SizedBox(width: 10),
              Flexible(child: Text(unvan, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: mutedColor))),
            ]),
            const SizedBox(height: 4),
            Text(yorum, style: const TextStyle(fontSize: 13, height: 1.25, color: mutedColor)),
            const SizedBox(height: 6),
            Text(zaman, style: const TextStyle(fontSize: 12, color: Color(0xFF909090))),
          ]),
        ),
      ],
    );
  }
}

class _YorumKutusu extends StatefulWidget {
  const _YorumKutusu();

  @override
  State<_YorumKutusu> createState() => _YorumKutusuState();
}

class _YorumKutusuState extends State<_YorumKutusu> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: 'Deneyimini veya sorunu paylaş...',
            hintStyle: const TextStyle(fontSize: 12, color: mutedColor),
            suffixIcon: IconButton(
              onPressed: () {
                if (_controller.text.trim().isEmpty) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yorumun eklendi.')));
                _controller.clear();
              },
              icon: const Icon(Icons.send_outlined, color: primaryColor),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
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
  static const Map<String, String> _baslangicKodlari = {
    'Java': 'public class Main {\n  public static void main(String[] args) {\n    int dogumYili = 2010;\n    int yas = 2026 - dogumYili;\n    System.out.println(yas);\n  }\n}',
    'JavaScript': 'const dogumYili = 2010;\nconst yas = 2026 - dogumYili;\nconsole.log(yas);',
    'Python': 'dogum_yili = 2010\nyas = 2026 - dogum_yili\nprint(yas)',
    'C++': '#include <iostream>\nint main() {\n  int dogumYili = 2010;\n  int yas = 2026 - dogumYili;\n  std::cout << yas;\n}',
    'Dart': 'void main() {\n  final dogumYili = 2010;\n  final yas = 2026 - dogumYili;\n  print(yas);\n}',
  };

  late final TextEditingController _codeController;
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();
  String _language = 'Java';
  String _output = 'Çalıştır düğmesine basınca sonuç burada görünecek.';
  bool _hasRun = false;
  bool _success = false;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: _baslangicKodlari[_language]);
  }

  @override
  void dispose() {
    _codeController.dispose();
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  void _diliDegistir(String? language) {
    if (language == null) return;
    setState(() {
      _language = language;
      _codeController.text = _baslangicKodlari[language]!;
      _hasRun = false;
      _output = 'Çalıştır düğmesine basınca sonuç burada görünecek.';
    });
  }

  void _calistir() {
    final code = _codeController.text;
    final birthYear = RegExp(r'dogumYili\s*=\s*(\d+)').firstMatch(code) ??
        RegExp(r'dogum_yili\s*=\s*(\d+)').firstMatch(code);
    final hasOutput = code.contains('print') ||
        code.contains('Print') ||
        code.contains('cout') ||
        code.contains('console.log');
    final expectedPattern = code.contains('2026') &&
        (code.contains('yas') || code.contains('yaş')) &&
        hasOutput;

    setState(() {
      _hasRun = true;
      if (code.trim().isEmpty) {
        _success = false;
        _output = 'Kod alanı boş. Önce kodunu yaz.';
      } else if (birthYear != null && expectedPattern) {
        final year = int.tryParse(birthYear.group(1) ?? '2010') ?? 2010;
        _success = true;
        _output = '${2026 - year}';
      } else {
        _success = false;
        _output = 'Bu önizleme yaş hesaplama etkinliği içindir. Kodunu başlangıç örneğine göre düzenle.';
      }
    });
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
                    icon: const Icon(Icons.arrow_back, size: 27, color: inkColor),
                  ),
                ),
              ),
              Row(
                children: [
                  const Text('Kodunuz', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.black)),
                  const Spacer(),
                  Container(
                    height: 27,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(color: const Color(0xFFD8DBED), borderRadius: BorderRadius.circular(10)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _language,
                        icon: const Icon(Icons.keyboard_arrow_down, size: 17, color: primaryColor),
                        style: const TextStyle(fontSize: 15, color: primaryColor, fontWeight: FontWeight.w500),
                        items: [
                          for (final language in _baslangicKodlari.keys)
                            DropdownMenuItem(value: language, child: Text(language)),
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
                  decoration: BoxDecoration(color: editorColor, borderRadius: BorderRadius.circular(12)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        height: 40,
                        decoration: const BoxDecoration(color: Color(0xFF0B4177)),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        child: const Row(children: [
                          _WindowDot(color: Color(0xFFFF7777)),
                          SizedBox(width: 8),
                          _WindowDot(color: Color(0xFFFFD45D)),
                          SizedBox(width: 8),
                          _WindowDot(color: Color(0xFF7ED27B)),
                        ]),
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
                              notificationPredicate: (notification) => notification.metrics.axis == Axis.horizontal,
                              child: SingleChildScrollView(
                                controller: _horizontalController,
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: 620,
                                  height: 345,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      ValueListenableBuilder<TextEditingValue>(
                                        valueListenable: _codeController,
                                        builder: (context, value, child) {
                                          final lineCount = '\n'.allMatches(value.text).length + 1;
                                          return Container(
                                            width: 35,
                                            padding: const EdgeInsets.only(left: 11, top: 18),
                                            color: editorColor,
                                            child: Text(
                                              List.generate(lineCount + 4, (index) => '${index + 1}').join('\n'),
                                              style: const TextStyle(
                                                fontFamily: 'monospace', fontSize: 14, height: 2.1,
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
                                          textAlignVertical: TextAlignVertical.top,
                                          cursorColor: Colors.white,
                                          style: const TextStyle(
                                            fontFamily: 'monospace', fontSize: 14, height: 2.1,
                                            color: Colors.white,
                                          ),
                                          decoration: const InputDecoration(
                                            border: InputBorder.none,
                                            contentPadding: EdgeInsets.fromLTRB(0, 18, 15, 28),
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
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: FilledButton(
                  onPressed: _calistir,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD8DBED),
                    foregroundColor: primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('ÇALIŞTIR', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 24, bottom: 11),
                child: Text('Sonuç', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.black)),
              ),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 100, maxHeight: 130),
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                decoration: BoxDecoration(color: const Color(0xFFD8DBED), borderRadius: BorderRadius.circular(10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Çıktı', style: TextStyle(fontSize: 14, color: Color(0xFF909090))),
                    const SizedBox(height: 7),
                    Expanded(child: SingleChildScrollView(child: Text(_output, style: const TextStyle(fontSize: 13, color: mutedColor)))),
                    if (_hasRun)
                      Row(children: [
                        Icon(_success ? Icons.circle : Icons.info, size: 11, color: _success ? Colors.green : Colors.deepOrange),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            _success ? 'Kod başarıyla çalıştı · Beklenen sonuç: $_output' : 'Etkinlik sonucu',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: _success ? Colors.green : Colors.deepOrange),
                          ),
                        ),
                      ]),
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
