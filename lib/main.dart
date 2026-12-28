import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';
import 'auth_gate.dart';
import 'bildirim_servisi.dart';
import 'kullanici_profili_screen.dart';

void main() {
  runApp(const KariyerApp());
}

Color get pageColor => AppColors.arkaPlan;
Color get inkColor => AppColors.yaziAna;
Color get mutedColor => AppColors.yaziIkincil;
Color get primaryColor => AppColors.anaRenk;
const Color editorColor = Color(0xFF061A49);

String _normalizeRoleSearch(String value) => value
    .toLowerCase()
    .replaceAll('\u0307', '')
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ş', 's')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

String kariyerYorumDeposuAnahtari(String roleName) =>
    'career_comments_${Uri.encodeComponent(roleName.toLowerCase())}';

int kariyerEkYorumSayisi(List<Map<String, dynamic>> comments) {
  var count = 0;
  for (final comment in comments) {
    if (comment['isSample'] != true) count++;
    final replies = comment['replies'];
    if (replies is List) {
      count += kariyerEkYorumSayisi(
        replies.whereType<Map>().map((reply) => Map<String, dynamic>.from(reply)).toList(),
      );
    }
  }
  return count;
}

Future<int> kariyerRolYorumSayisi(Meslek meslek) async {
  final preferences = await SharedPreferences.getInstance();
  final encoded = preferences.getString(
    kariyerYorumDeposuAnahtari(meslek.ad),
  );
  if (encoded == null) return meslek.yorum;
  try {
    final decoded = jsonDecode(encoded);
    if (decoded is! List) return meslek.yorum;
    final comments = decoded
        .whereType<Map>()
        .map((comment) => Map<String, dynamic>.from(comment))
        .toList();
    return meslek.yorum + kariyerEkYorumSayisi(comments);
  } on FormatException {
    return meslek.yorum;
  }
}

class KariyerApp extends StatelessWidget {
  const KariyerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppPalette>(
      valueListenable: AppColors.selectedPalette,
      builder: (context, palette, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'EnginNet • Kariyer',
        theme: AppTheme.themeFor(palette),
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        builder: (context, child) => Container(
          color: AppColors.arkaPlan,
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: child,
          ),
        ),
        navigatorKey: bildirimNavigatorKey,
        home: const AuthGate(),
      ),
    );
  }
}

class Meslek {
  const Meslek({
    required this.ad,
    required this.aciklama,
    required this.detay,
    required this.gunlukIs,
    required this.yorum,
    required this.kategori,
    required this.ikon,
    required this.teknolojiler,
    required this.labBaslik,
    required this.labSenaryo,
    required this.labGorev,
    required this.labBaslangic,
    required this.labKontrol,
  });

  final String ad;
  final String aciklama;
  final String detay;
  final String gunlukIs;
  final int yorum;
  final String kategori;
  final IconData ikon;
  final List<String> teknolojiler;
  final String labBaslik;
  final String labSenaryo;
  final String labGorev;
  final String labBaslangic;
  final List<String> labKontrol;
}

const List<Meslek> meslekler = [
  Meslek(
    ad: 'Frontend Developer',
    aciklama: 'Web ve kullanıcı arayüzü geliştiricisi',
    detay: 'Web sitelerinin ve uygulamaların kullanıcıların gördüğü arayüzlerini geliştirir. Tasarımları erişilebilir, hızlı ve farklı ekran boyutlarında çalışan ürünlere dönüştürür.',
    gunlukIs: 'Arayüz bileşenleri geliştirme, API verilerini ekranda gösterme, performans ve erişilebilirlik sorunlarını giderme.',
    yorum: 64,
    kategori: 'Yazılım',
    ikon: Icons.code_rounded,
    teknolojiler: ['HTML', 'CSS', 'JavaScript', 'React'],
    labBaslik: 'Klavye ile kullanılabilen buton',
    labSenaryo: 'Bir formdaki gönder butonuna klavyeyle gelindiğinde odak göstergesi görünmüyor. Yerel örnek üzerinde erişilebilir odağı tamamla.',
    labGorev: 'Başlangıç örneğine :focus-visible kuralı ekle ve outline ile belirgin bir odak stili tanımla.',
    labBaslangic: '<button class="gonder" aria-label="Formu gönder">Gönder</button>\n\n.gonder {\n  min-height: 44px;\n  background: #33428f;\n  color: white;\n}\n\n/* Klavye odağı stilini ekle */',
    labKontrol: [':focus-visible', 'outline'],
  ),
  Meslek(
    ad: 'UI/UX Designer',
    detay: 'Kullanıcı ihtiyaçlarını araştırıp ürün akışlarını ve arayüzleri tasarlar. Kullanılabilirlik testleriyle tasarım kararlarını doğrular ve farklı ihtiyaçlara sahip kişilerin ürünü rahatça kullanmasını gözetir.',
    gunlukIs: 'Kullanıcı görüşmeleri, akış ve prototip hazırlama, kullanılabilirlik testi ve tasarım sistemi oluşturma.',
    teknolojiler: [
      'Figma',
      'Prototipleme',
      'Kullanılabilirlik',
      'Erişilebilirlik',
    ],
    labBaslik: 'Erişilebilir form hata durumu',
    labSenaryo: 'Bir formdaki hata yalnızca kırmızı kenarlıkla belirtiliyor. Kullanıcı hatayı renk dışında bir ipucuyla fark edemiyor.',
    labGorev: 'Çözüm önerine renk dışı bir hata işareti, klavye odağı ve okunabilir kontrast için yapılacakları yaz.',
    labBaslangic: 'Çözüm önerilerim:\n1. \n2. \n3. ',
    labKontrol: ['ikon', 'odak', 'kontrast'],
    aciklama: 'Arayüz ve kullanıcı deneyim tasarımı',
    yorum: 42,
    kategori: 'Tasarım',
    ikon: Icons.design_services_outlined,
  ),
  Meslek(
    ad: 'AI Engineer',
    detay: 'Veriden öğrenen sistemler tasarlar, modelleri eğitir ve sonuçlarını değerlendirir. Model başarısını kullanım amacına ve hata türlerine göre yorumlar.',
    gunlukIs: 'Veri hazırlama, model deneyi, metrikleri değerlendirme ve sonuçları ürün ekipleriyle paylaşma.',
    teknolojiler: [
      'Python',
      'Veri analizi',
      'Makine öğrenmesi',
      'Model değerlendirme',
    ],
    labBaslik: 'Sınıflandırma modelini değerlendir',
    labSenaryo: 'Bir model 20 pozitif tahminden 18’ini doğru buldu; ayrıca 6 pozitif örneği kaçırdı. Doğru pozitif (TP)=18, yanlış pozitif (FP)=2, yanlış negatif (FN)=6.',
    labGorev: 'Precision ve recall değerlerini hesapla. Sonucunu yüzde olarak yaz ve iki metriğin neyi anlattığını kısaca belirt.',
    labBaslangic: 'Precision: \nRecall: \nKısa yorum: ',
    labKontrol: ['precision', 'recall', '90%', '75%'],
    aciklama: 'Yapay zeka ve makine öğrenimi modelleri',
    yorum: 30,
    kategori: 'Veri & Yapay Zeka',
    ikon: Icons.memory_rounded,
  ),
  Meslek(
    ad: 'Mobile Developer',
    detay: 'Telefon ve tabletlerde çalışan uygulamalar geliştirir. Farklı ekranları, cihaz yeteneklerini, performansı ve bağlantı kesintileri gibi mobil kullanım koşullarını ele alır.',
    gunlukIs: 'Ekran ve uygulama akışları geliştirme, servislerle entegrasyon, cihazlarda test ve hata giderme.',
    teknolojiler: ['Flutter', 'Dart', 'Android', 'iOS'],
    labBaslik: 'Bağlantı kesilince uygulama davranışı',
    labSenaryo: 'Kullanıcı bir liste ekranındayken bağlantı kesiliyor. Ekranın boş kalmaması ve kullanıcının kontrolü elinde tutması gerekiyor.',
    labGorev: 'Çevrimdışı durumu, önbellekteki içeriği ve kullanıcının yeniden deneme seçeneğini içeren bir akış taslağı yaz.',
    labBaslangic:
        'Durum mesajı: \nGösterilecek kayıtlar: \nYeniden deneme davranışı: ',
    labKontrol: ['çevrimdışı', 'önbellek', 'tekrar dene'],
    aciklama: 'iOS ve Android uygulama geliştiricisi',
    yorum: 29,
    kategori: 'Yazılım',
    ikon: Icons.phone_android_rounded,
  ),
  Meslek(
    ad: 'Cybersecurity Analyst',
    detay: 'Kuruluşun sistem ve kayıtlarını izleyerek güvenlik olaylarını belirler, etkisini değerlendirir ve savunma ekipleriyle müdahale sürecini yürütür. Çalışmalar yetkili sistemler ve savunma amaçlı analizle sınırlıdır.',
    gunlukIs: 'Uyarı ve log inceleme, olayları önceliklendirme, hesapları koruma ve bulguları raporlama.',
    teknolojiler: [
      'Log analizi',
      'Olay müdahalesi',
      'SIEM',
      'Güvenlik raporlama',
    ],
    labBaslik: 'Güvenli log triyajı',
    labSenaryo: 'Yalıtılmış örnek loglarda demo-17 hesabında kısa sürede art arda başarısız girişler ve ardından başarılı giriş görülüyor:\n\n08:12 demo-17 sonuç=başarısız kaynak=10.10.0.8\n08:13 demo-17 sonuç=başarısız kaynak=10.10.0.8\n08:14 demo-17 sonuç=başarısız kaynak=10.10.0.8\n08:15 demo-17 sonuç=başarılı kaynak=10.10.0.8\n\nBu simülasyon gerçek sisteme bağlanmaz.',
    labGorev: 'Olayı savunma açısından sınıflandır. Hesabı korumak için güvenli ilk adımları ve hangi kayıtları doğrulayacağını yaz; canlı sistemde işlem yapma.',
    labBaslangic: 'Analiz ve savunma adımları:\n',
    labKontrol: ['başarısız', 'kaynak', 'oturumu sonlandır', 'log'],
    aciklama: 'Sistem ve ağ güvenliği',
    yorum: 20,
    kategori: 'Yazılım',
    ikon: Icons.security_rounded,
  ),
  Meslek(
    ad: 'Java Geliştirici',
    aciklama: 'Java ile güvenilir uygulamalar geliştiren yazılımcı',
    detay: 'Java Geliştirici; kurumsal uygulamalar, servisler ve araçlar geliştirir. Kodun okunabilirliğine, test edilebilirliğine ve JVM üzerinde tutarlı çalışmasına önem verir.',
    gunlukIs: 'Java bileşenleri geliştirme, hata ayıklama, test yazma ve ekipteki API/ürün ihtiyaçlarını uygulamaya dönüştürme.',
    yorum: 0,
    kategori: 'Yazılım',
    ikon: Icons.coffee_outlined,
    teknolojiler: ['Java', 'JVM', 'JUnit', 'Maven'],
    labBaslik: 'Java ile alan hesabı',
    labSenaryo: 'Bir ölçüm uygulaması iki tam sayıdan dikdörtgen alanını hesaplayacak. Mevcut metot gövdesi eksik.',
    labGorev: 'alan metodunu en ve boy değerlerinin çarpımını döndürecek şekilde tamamla; main içinde örnek sonucu yazdır.',
    labBaslangic: 'public class Main {\n  static int alan(int en, int boy) {\n    // TODO: alanı döndür\n  }\n\n  public static void main(String[] args) {\n    System.out.println(alan(4, 3));\n  }\n}',
    labKontrol: ['return en * boy', 'system.out.println', 'alan(4, 3)'],
  ),
  Meslek(
    ad: 'Backend Geliştirici',
    aciklama: 'Sunucu tarafı servis ve API geliştirme uzmanı',
    detay: 'Backend Geliştirici; istemcilerle veri depoları arasındaki servisleri tasarlar. API güvenliği, veri doğrulama, hata yönetimi ve servislerin sürdürülebilir çalışmasını gözetir.',
    gunlukIs: 'API uç noktaları geliştirme, istekleri doğrulama, veri tabanı işlemlerini düzenleme, test ve hata kayıtlarını inceleme.',
    yorum: 0,
    kategori: 'Yazılım',
    ikon: Icons.dns_outlined,
    teknolojiler: ['Java', 'Spring Boot', 'REST API', 'SQL'],
    labBaslik: 'Güvenli API isteği doğrulama',
    labSenaryo: 'Bir kayıt uç noktası boş bir e-posta alıyor ve bunu veri tabanına yazmaya çalışıyor. İstemciye anlaşılır hata dönmeli, geçersiz kayıt saklanmamalı.',
    labGorev: 'Gerekli alanları kontrol et, geçersiz istek için 400 yanıtı öner ve veri tabanı yazımından önce doğrulamayı açıkla.',
    labBaslangic: 'Doğrulama koşulu:\nHatalı istek yanıtı:\nVeri tabanına yazma koşulu:\n',
    labKontrol: ['boş', '400', 'doğrula', 'geçerli'],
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
  Map<String, int> _yorumSayilari = {};

  @override
  void initState() {
    super.initState();
    _yorumSayilariniYukle();
  }

  Future<void> _yorumSayilariniYukle() async {
    final counts = <String, int>{};
    for (final meslek in meslekler) {
      counts[meslek.ad] = await kariyerRolYorumSayisi(meslek);
    }
    if (mounted) setState(() => _yorumSayilari = counts);
  }

  List<Meslek> get _gorunenMeslekler => meslekler.where((meslek) {
    final kategoriUygun = _kategori == 'Tümü' || meslek.kategori == _kategori;
    final aramaUygun =
        _normalizeRoleSearch(meslek.ad).contains(
          _normalizeRoleSearch(_arama),
        ) ||
        _normalizeRoleSearch(meslek.aciklama).contains(
          _normalizeRoleSearch(_arama),
        );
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
                  onSubmitted: (value) => setState(() => _arama = value),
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
            Padding(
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
                          yorumSayisi:
                              _yorumSayilari[meslek.ad] ?? meslek.yorum,
                          onTap: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    MeslekDetaySayfasi(meslek: meslek),
                              ),
                            );
                            await _yorumSayilariniYukle();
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
              icon: Icon(Icons.arrow_back, size: 28, color: inkColor),
            )
          else
            const SizedBox(width: 16),
          Text(
            title,
            style: TextStyle(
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
  const _MeslekSatiri({
    required this.meslek,
    required this.yorumSayisi,
    required this.onTap,
  });

  final Meslek meslek;
  final int yorumSayisi;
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
                      style: TextStyle(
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
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '$yorumSayisi yorum',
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
  final List<Map<String, dynamic>> _comments = [];
  final _commentController = TextEditingController();
  final _commentFocusNode = FocusNode();
  String _currentUserName = 'Sen';
  String _currentUsername = 'sen';
  String? _currentUserId;
  String? _replyTargetId;
  bool _isSavingComment = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  String get _commentsKey => kariyerYorumDeposuAnahtari(widget.meslek.ad);

  List<Map<String, dynamic>> _defaultComments() => [
    {
      'id': 'sample-ahmet',
      'name': 'Ahmet Yılmaz',
      'username': 'ahmetyilmaz',
      'userId': null,
      'title': '3 yıllık deneyim',
      'text':
          'Bu alanda düzenli pratik yapmak ve öğrendiklerini küçük projelerde denemek gelişimi hızlandırıyor.',
      'time': '2 gün önce',
      'isSample': true,
      'isLiked': false,
      'likesCount': 0,
      'replies': <Map<String, dynamic>>[],
    },
    {
      'id': 'sample-elif',
      'name': 'Elif Kaya',
      'username': 'elifkaya',
      'userId': null,
      'title': 'Yeni mezun',
      'text':
          'Temelleri sağlam öğrenmek ve geri bildirim alarak çalışmaları geliştirmek çok faydalı.',
      'time': '5 gün önce',
      'isSample': true,
      'isLiked': false,
      'likesCount': 0,
      'replies': <Map<String, dynamic>>[],
    },
  ];

  Map<String, dynamic> _normalizeStoredComment(Map comment) {
    final normalized = Map<String, dynamic>.from(comment);
    final replies = normalized['replies'];
    normalized['replies'] = replies is List
        ? replies
            .whereType<Map>()
            .map(_normalizeStoredComment)
            .toList()
        : <Map<String, dynamic>>[];
    return normalized;
  }

  Map<String, dynamic>? _findComment(
    String id,
    List<Map<String, dynamic>> comments,
  ) {
    for (final comment in comments) {
      if (comment['id']?.toString() == id) return comment;
      final replies = comment['replies'] as List? ?? const [];
      for (final reply in replies.whereType<Map<String, dynamic>>()) {
        final found = _findComment(id, [reply]);
        if (found != null) return found;
      }
    }
    return null;
  }

  Future<void> _loadComments() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_commentsKey);
    List<Map<String, dynamic>> loaded = _defaultComments();
    if (encoded != null) {
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is List) {
          loaded = decoded
              .whereType<Map>()
              .map(_normalizeStoredComment)
              .toList();
        }
      } on FormatException {
        await preferences.remove(_commentsKey);
      }
    }
    if (mounted) setState(() {
      _comments
        ..clear()
        ..addAll(loaded);
    });
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await KariyerApi.currentUser();
      if (!mounted) return;
      setState(() {
        _currentUserId = user['_id']?.toString();
        _currentUserName =
            user['fullName']?.toString() ??
            user['username']?.toString() ??
            'Sen';
        _currentUsername = user['username']?.toString() ?? 'sen';
      });
    } on KariyerApiException catch (error) {
      debugPrint('[Kariyer] Kullanıcı adı alınamadı: ${error.message}');
    }
  }

  Future<bool> _persistComments() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _commentsKey,
      jsonEncode(_comments),
    );
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yorum değişikliği kaydedilemedi.')),
      );
    }
    return saved;
  }

  bool _removeRoleComment(String id, List<Map<String, dynamic>> comments) {
    final index = comments.indexWhere(
      (comment) => comment['id']?.toString() == id,
    );
    if (index >= 0) {
      comments.removeAt(index);
      return true;
    }
    for (final comment in comments) {
      final replies = (comment['replies'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (_removeRoleComment(id, replies)) {
        comment['replies'] = replies;
        return true;
      }
    }
    return false;
  }

  Future<void> _moderateRoleComment(
    Map<String, dynamic> comment,
    String action,
  ) async {
    if (action == 'delete') {
      if (comment['isSample'] == true ||
          comment['userId']?.toString() != _currentUserId) {
        return;
      }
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
      if (confirmed != true || !mounted) return;
      final before = jsonEncode(_comments);
      final id = comment['id']?.toString();
      if (id == null) return;
      setState(() => _removeRoleComment(id, _comments));
      if (!await _persistComments()) {
        try {
          final previous = (jsonDecode(before) as List)
              .whereType<Map>()
              .map(_normalizeStoredComment)
              .toList();
          if (mounted) {
            setState(() {
              _comments
                ..clear()
                ..addAll(previous);
            });
          }
        } on FormatException {
          debugPrint('[Kariyer] Silinen yorum geri yüklenemedi.');
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yorum silindi.')),
        );
      }
      return;
    }

    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Yorumu şikâyet et'),
        children: [
          for (final reason in const [
            'Spam',
            'Hakaret/Uygunsuz içerik',
            'Yanıltıcı bilgi',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, reason),
              child: Text(reason),
            ),
        ],
      ),
    );
    if (reason != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şikayetiniz alındı.')),
      );
    }
  }

  Future<void> _toggleCommentLike(String commentId) async {
    final target = _findComment(commentId, _comments);
    final comment = target;
    if (comment == null) return;
    setState(() {
      final liked = comment['isLiked'] == true;
      comment['isLiked'] = !liked;
      comment['likesCount'] =
          ((comment['likesCount'] as num?)?.toInt() ?? 0) + (liked ? -1 : 1);
    });
    await _persistComments();
  }

  void _startReply(Map<String, dynamic> comment) {
    setState(() => _replyTargetId = comment['id']?.toString());
    _commentController.text = '@${comment['username'] ?? 'kullanici'} ';
    _commentController.selection = TextSelection.collapsed(
      offset: _commentController.text.length,
    );
    _commentFocusNode.requestFocus();
  }

  Future<void> _submitComment(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    setState(() => _isSavingComment = true);
    final replyTarget = _replyTargetId;
    if (replyTarget != null) {
      final parent = _findComment(replyTarget, _comments);
      if (parent == null) {
        setState(() {
          _replyTargetId = null;
          _isSavingComment = false;
        });
        return;
      }
      final mention = '@${parent['username'] ?? ''}';
      final replyText = trimmed.startsWith(mention)
          ? trimmed.substring(mention.length).trim()
          : trimmed;
      if (replyText.isNotEmpty) {
        final replies = parent['replies'] as List<dynamic>;
        replies.add({
          'id': 'reply-${DateTime.now().microsecondsSinceEpoch}',
          'name': _currentUserName,
          'username': _currentUsername,
          'userId': _currentUserId,
          'title': 'BuildLab kullanıcısı',
          'text': replyText,
          'time': 'Şimdi',
          'isLiked': false,
          'likesCount': 0,
          'replies': <Map<String, dynamic>>[],
        });
        parent['replies'] = replies;
      }
    } else {
      _comments.insert(0, {
        'id': 'comment-${DateTime.now().microsecondsSinceEpoch}',
        'name': _currentUserName,
        'username': _currentUsername,
        'userId': _currentUserId,
        'title': 'BuildLab kullanıcısı',
        'text': trimmed,
        'time': 'Şimdi',
        'isSample': false,
        'isLiked': false,
        'likesCount': 0,
        'replies': <Map<String, dynamic>>[],
      });
    }
    setState(() {
      _replyTargetId = null;
      _isSavingComment = false;
      _commentController.clear();
    });
    await _persistComments();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(replyTarget == null ? 'Yorumun eklendi.' : 'Yanıtın eklendi.'),
        ),
      );
    }
  }

  Future<void> _openCommentProfile(Map<String, dynamic> comment) async {
    final name = comment['name']?.toString() ?? 'BuildLab kullanıcısı';
    final username = comment['username']?.toString() ?? '';
    final initials = name.isEmpty ? '?' : name[0].toUpperCase();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => KullaniciProfiliScreen(
          adSoyad: name,
          kullaniciAdi: username.startsWith('@') ? username : '@$username',
          unvan: comment['title']?.toString() ?? '',
          kisaltma: initials,
          userId: comment['userId']?.toString(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meslek = widget.meslek;
    final userCommentCount = kariyerEkYorumSayisi(_comments);
    final replyTarget = _replyTargetId == null
        ? null
        : _findComment(_replyTargetId!, _comments);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _BaslikCubugu(title: '', showBack: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(26, 0, 20, 20),
                children: [
                  Text(
                    meslek.ad,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Rol Hakkında',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    meslek.detay,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.42,
                      color: mutedColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Günlükte ne yapar?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    meslek.gunlukIs,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: mutedColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Popüler Teknolojiler & Araçlar',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tech in meslek.teknolojiler)
                        ActionChip(
                          label: Text(tech),
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              _showTechnologyInfo(context, meslek, tech),
                        ),
                    ],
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
                          'LAB · ${meslek.labBaslik}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: inkColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          meslek.labGorev,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    MeslekLabScreen(roleName: meslek.ad),
                              ),
                            ),
                            icon: const Icon(Icons.science_outlined, size: 19),
                            label: const Text('Laboratuvara Katıl'),
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 18, bottom: 7),
                    child: Divider(color: Color(0xFF9B9B9B)),
                  ),
                  Text(
                    'Rol Hakkındaki Yorumlar  (${meslek.yorum + userCommentCount})',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 17),
                  for (final comment in _comments) ...[
                    _KariyerYorumKarti(
                      comment: comment,
                      onProfile: _openCommentProfile,
                      onLike: _toggleCommentLike,
                      onReply: _startReply,
                      currentUserId: _currentUserId,
                      onModerate: _moderateRoleComment,
                    ),
                    const Divider(
                      height: 28,
                      indent: 52,
                      color: Color(0xFF9B9B9B),
                    ),
                  ],
                ],
              ),
            ),
            _YorumKutusu(
              controller: _commentController,
              focusNode: _commentFocusNode,
              replyingToName: replyTarget?['username']?.toString(),
              isSubmitting: _isSavingComment,
              onCancelReply: () => setState(() => _replyTargetId = null),
              onSubmit: _submitComment,
            ),
          ],
        ),
      ),
    );
  }
}

void _showTechnologyInfo(BuildContext context, Meslek role, String technology) {
  final descriptions = <String, String>{
    'html': 'Web içeriğinin yapısını tanımlar; arayüz geliştiricileri sayfa başlıkları, formlar ve anlamlı içerik bölgeleri oluşturur.',
    'css': 'Web arayüzünün görünümünü ve yerleşimini düzenler; farklı ekranlara uyumlu tasarım sağlar.',
    'javascript': 'Tarayıcıda çalışan etkileşimli davranışları ve API bağlantılarını geliştirir.',
    'react': 'Tekrar kullanılabilir arayüz bileşenleri oluşturmak için kullanılan JavaScript kütüphanesidir.',
    'figma': 'Arayüz tasarlama, prototipleme ve tasarım ekibiyle birlikte çalışma aracıdır.',
    'prototipleme': 'Bir ürün akışını geliştirmeden önce etkileşimli örnekle sınamaya yarar.',
    'kullanılabilirlik': 'Kullanıcıların ürünü ne kadar kolay ve anlaşılır kullandığını değerlendirir.',
    'erişilebilirlik': 'Ürünün farklı yetenek ve yardımcı teknoloji kullanan kişilerce de kullanılmasını sağlar.',
    'python': 'Genel amaçlı programlama dilidir; veri işleme ve model geliştirmede sık kullanılır.',
    'veri analizi': 'Veriyi düzenleyip inceleyerek anlamlı eğilim ve sonuçlar çıkarmaya yarar.',
    'makine öğrenmesi': 'Örnek verilerden örüntü öğrenen modellerin geliştirilmesi yaklaşımıdır.',
    'model değerlendirme': 'Modelin doğruluğunu ve hata türlerini ölçerek uygunluğunu anlamaya yarar.',
    'flutter': 'Dart ile birden fazla platform için arayüz geliştirme çatısıdır.',
    'dart': 'Flutter uygulamalarında kullanılan programlama dilidir.',
    'android': 'Android cihazlarda çalışan mobil uygulamaların geliştirme ve dağıtım platformudur.',
    'ios': 'Apple mobil cihazları için uygulama geliştirme ve dağıtım platformudur.',
    'log analizi': 'Sistem kayıtlarını inceleyerek olağandışı olayları ve hataları belirleme çalışmasıdır.',
    'olay müdahalesi': 'Güvenlik olayını doğrulama, etkisini sınırlama ve iyileştirme sürecidir.',
    'siem': 'Güvenlik kayıtlarını merkezî olarak toplayıp ilişkilendirerek uyarı üretmeye yarar.',
    'güvenlik raporlama': 'Güvenlik bulgularını kanıt, etki ve önerilen savunma adımlarıyla aktarmaktır.',
    'java': 'JVM üzerinde çalışan, tür güvenliği ve geniş ekosistemiyle sunucu ve kurumsal yazılımda kullanılan programlama dilidir.',
    'jvm': 'Java bytecode’unu çalıştıran sanal makinedir; uygulamanın farklı işletim sistemlerinde çalışmasına yardımcı olur.',
    'junit': 'Java kodu için otomatik birim testleri yazıp çalıştırmaya yarar.',
    'maven': 'Java projelerinde bağımlılıkları ve derleme adımlarını yöneten araçtır.',
    'spring boot': 'Java tabanlı servis ve web API’lerini yapılandırılmış biçimde geliştirme çatısıdır.',
    'rest api': 'İstemcilerin HTTP istekleriyle servis verisine erişmesini sağlayan API yaklaşımıdır.',
    'sql': 'İlişkisel veri tabanlarında veriyi sorgulamak ve değiştirmek için kullanılan dildir.',
  };
  final explanation = descriptions[technology.toLowerCase()] ??
      '$technology, ${role.ad} rolünde ilgili iş akışlarını geliştirmek, yönetmek veya doğrulamak için kullanılan bir araç ya da yaklaşımdır.';
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.kartYuzey,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              technology,
              style: TextStyle(
                color: inkColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              explanation,
              style: TextStyle(color: mutedColor, height: 1.45),
            ),
            const SizedBox(height: 8),
            Text(
              '${role.ad} rolünde: ${role.gunlukIs}',
              style: TextStyle(color: mutedColor, height: 1.4),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Kapat'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KariyerYorumKarti extends StatelessWidget {
  const _KariyerYorumKarti({
    required this.comment,
    required this.onProfile,
    required this.onLike,
    required this.onReply,
    required this.currentUserId,
    required this.onModerate,
    this.isReply = false,
  });

  final Map<String, dynamic> comment;
  final ValueChanged<Map<String, dynamic>> onProfile;
  final ValueChanged<String> onLike;
  final ValueChanged<Map<String, dynamic>> onReply;
  final String? currentUserId;
  final void Function(Map<String, dynamic>, String) onModerate;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final name = comment['name']?.toString() ?? 'BuildLab kullanıcısı';
    final username = comment['username']?.toString() ?? '';
    final id = comment['id']?.toString() ?? '';
    final replies = (comment['replies'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final liked = comment['isLiked'] == true;
    final isOwnComment =
        comment['isSample'] != true &&
        currentUserId != null &&
        comment['userId']?.toString() == currentUserId;
    return Padding(
      padding: EdgeInsets.only(left: isReply ? 26 : 0, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => onProfile(comment),
                child: CircleAvatar(
                  radius: isReply ? 17 : 22,
                  backgroundColor: const Color(0xFF64748B),
                  child: Text(
                    name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              InkWell(
                                onTap: () => onProfile(comment),
                                child: Text(
                                  username.isEmpty ? name : '@$username',
                                  style: TextStyle(
                                    color: inkColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                comment['title']?.toString() ?? '',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          iconSize: 18,
                          onSelected: (action) =>
                              onModerate(comment, action),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: isOwnComment ? 'delete' : 'report',
                              child: Text(
                                isOwnComment ? 'Yorumu Sil' : 'Şikâyet Et',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      comment['text']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      comment['time']?.toString() ?? 'Şimdi',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF909090),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: id.isEmpty ? null : () => onLike(id),
                          child: Text(
                            'Beğen ${comment['likesCount'] ?? 0}',
                            style: TextStyle(
                              color: liked ? primaryColor : mutedColor,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: id.isEmpty ? null : () => onReply(comment),
                          child: Text(
                            'Yanıtla',
                            style: TextStyle(color: mutedColor),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (final reply in replies)
            _KariyerYorumKarti(
              comment: reply,
              onProfile: onProfile,
              onLike: onLike,
              onReply: onReply,
              currentUserId: currentUserId,
              onModerate: onModerate,
              isReply: true,
            ),
        ],
      ),
    );
  }
}

class _YorumKutusu extends StatelessWidget {
  const _YorumKutusu({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onCancelReply,
    required this.isSubmitting,
    this.replyingToName,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Future<void> Function(String) onSubmit;
  final VoidCallback onCancelReply;
  final bool isSubmitting;
  final String? replyingToName;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (replyingToName != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '@$replyingToName kullanıcısına yanıt',
                      style: TextStyle(color: mutedColor, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    onPressed: onCancelReply,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.send,
              onSubmitted: isSubmitting ? null : (text) => onSubmit(text),
              decoration: InputDecoration(
                hintText: replyingToName == null
                    ? 'Deneyimini veya sorunu paylaş...'
                    : 'Yanıtını yaz...',
                hintStyle: TextStyle(fontSize: 12, color: mutedColor),
                suffixIcon: IconButton(
                  onPressed: isSubmitting
                      ? null
                      : () => onSubmit(controller.text),
                  icon: Icon(Icons.send_outlined, color: primaryColor),
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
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
    final birthYear =
        RegExp(r'dogumYili\s*=\s*(\d+)').firstMatch(code) ??
        RegExp(r'dogum_yili\s*=\s*(\d+)').firstMatch(code);
    final hasOutput =
        code.contains('print') ||
        code.contains('Print') ||
        code.contains('cout') ||
        code.contains('console.log');
    final expectedPattern =
        code.contains('2026') &&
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
                    icon: Icon(Icons.arrow_back, size: 27, color: inkColor),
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
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          size: 17,
                          color: primaryColor,
                        ),
                        style: TextStyle(
                          fontSize: 15,
                          color: primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                        items: [
                          for (final language in _baslangicKodlari.keys)
                            DropdownMenuItem(
                              value: language,
                              child: Text(language),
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
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: FilledButton(
                  onPressed: _calistir,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD8DBED),
                    foregroundColor: primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'ÇALIŞTIR',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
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
                          style: TextStyle(fontSize: 13, color: mutedColor),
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
                                  ? 'Kod başarıyla çalıştı · Beklenen sonuç: $_output'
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

class MeslekLabScreen extends StatefulWidget {
  const MeslekLabScreen({super.key, required this.roleName});

  final String roleName;

  @override
  State<MeslekLabScreen> createState() => _MeslekLabScreenState();
}

class _MeslekLabScreenState extends State<MeslekLabScreen> {
  late final Meslek _meslek;
  late final TextEditingController _answerController;
  String _sonuc = 'Görevi tamamlayınca yanıtını kontrol edebilirsin.';
  bool _kontrolEdildi = false;
  bool _basarili = false;

  @override
  void initState() {
    super.initState();
    _meslek = meslekler.firstWhere((meslek) => meslek.ad == widget.roleName);
    _answerController = TextEditingController(text: _meslek.labBaslangic);
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  void _yanitiKontrolEt() {
    final yanit = _answerController.text.toLowerCase();
    final eksikKriterler = _meslek.labKontrol
        .where((kriter) => !yanit.contains(kriter.toLowerCase()))
        .toList();

    setState(() {
      _kontrolEdildi = true;
      _basarili = eksikKriterler.isEmpty;
      _sonuc = _basarili
          ? 'Başarılı! Görev ölçütlerini karşıladın.'
          : 'Eksik ölçütler: ${eksikKriterler.join(', ')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Uzmanlık Laboratuvarı',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _meslek.ad,
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _meslek.labBaslik,
            style: TextStyle(
              color: AppColors.anaRenk,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          _labKart(
            ikonu: Icons.info_outline,
            baslik: 'Senaryo',
            icerik: _meslek.labSenaryo,
          ),
          const SizedBox(height: 10),
          _labKart(
            ikonu: Icons.task_alt,
            baslik: 'Görev',
            icerik: _meslek.labGorev,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Çalışma Alanı',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.shield_outlined, size: 17),
              const SizedBox(width: 4),
              Text(
                'Yalıtılmış simülasyon',
                style: TextStyle(color: AppColors.yaziIkincil, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('lab-answer'),
            controller: _answerController,
            minLines: 8,
            maxLines: 14,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: TextStyle(
              color: AppColors.yaziAna,
              fontFamily: 'monospace',
              fontSize: 13,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.kartYuzey,
              hintText: 'Analizini veya çözümünü buraya yaz...',
              hintStyle: TextStyle(color: AppColors.yaziIkincil),
              contentPadding: const EdgeInsets.all(14),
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
          const SizedBox(height: 8),
          Text(
            'Bu eğitim simülasyonu girilen kodu çalıştırmaz ve gerçek sistemlere bağlanmaz.',
            style: TextStyle(
              color: AppColors.yaziIkincil,
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('lab-check'),
              onPressed: _yanitiKontrolEt,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Çalışmayı Kontrol Et'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.anaRenk,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_kontrolEdildi)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _basarili ? AppColors.kartYuzey : AppColors.hataArkaPlan,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _basarili
                      ? AppColors.yaziPasif
                      : AppColors.hataKenarlik,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _basarili ? Icons.check_circle : Icons.info_outline,
                    color: _basarili ? AppColors.anaRenk : AppColors.hataAna,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _sonuc,
                      style: TextStyle(color: AppColors.yaziAna, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _labKart({
    required IconData ikonu,
    required String baslik,
    required String icerik,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.kartYuzey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.yaziPasif),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikonu, color: AppColors.anaRenk, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  baslik,
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  icerik,
                  style: TextStyle(
                    color: AppColors.yaziIkincil,
                    fontSize: 13,
                    height: 1.4,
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
