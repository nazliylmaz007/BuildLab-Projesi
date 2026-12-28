import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';
import 'bildirim_servisi.dart';
import 'giris_screen.dart';
import 'medya_secici.dart';
import 'moderasyon_screen.dart';
import 'profil_screen.dart';

class AyarlarScreen extends StatefulWidget {
  const AyarlarScreen({super.key});

  @override
  State<AyarlarScreen> createState() => _AyarlarScreenState();
}

class _AyarlarScreenState extends State<AyarlarScreen> {
  Map<String, dynamic> _user = {};

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await KariyerApi.currentUser();
      if (mounted) setState(() => _user = user);
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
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
    try {
      final user = await KariyerApi.uploadAvatar(
        path: kIsWeb ? null : image.path,
        bytes: image.bytes,
        fileName: image.name,
        mimeType: image.mimeType,
      );
      if (mounted) setState(() => _user = {..._user, ...user});
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _openLegalDocument(String title, String text) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.kartYuzey,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.yaziAna,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: AppColors.yaziIkincil,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Ayarlar',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            onTap: _selectAvatar,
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
                    radius: 24,
                    backgroundColor: AppColors.anaRenk.withOpacity(0.12),
                    foregroundImage: (_user['avatarUrl'] is String &&
                            (_user['avatarUrl'] as String).isNotEmpty)
                        ? NetworkImage(
                            KariyerApi.mediaUrl(_user['avatarUrl'] as String),
                          )
                        : null,
                    onForegroundImageError:
                        (_user['avatarUrl'] is String &&
                            (_user['avatarUrl'] as String).isNotEmpty)
                        ? (_, _) {}
                        : null,
                    child: Text(
                      (_user['fullName']?.toString().isNotEmpty ?? false)
                          ? _user['fullName'].toString()[0].toUpperCase()
                          : '?',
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
                        Text(
                          _user['fullName']?.toString() ?? 'Profil fotoğrafı',
                          style: TextStyle(
                            color: AppColors.yaziAna,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Profil fotoğrafını değiştirmek için dokunun',
                          style: TextStyle(
                            color: AppColors.yaziIkincil,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.camera_alt_outlined, color: AppColors.yaziIkincil),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _heading('HESAP'),
          _card([
            _row(Icons.person_outline, 'Hesap Ayarları', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfilDuzenleScreen()),
              );
            }),
            _divider(),
            _row(Icons.lock_outline, 'Güvenlik ve Şifre', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SifreSifirlamaScreen()),
              );
            }),
          ]),
          const SizedBox(height: 16),
          _heading('GÖRÜNÜM VE ERİŞİLEBİLİRLİK'),
          _card([
            _row(Icons.palette_outlined, 'Görünüm ve Erişilebilirlik', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TemaAyarlariScreen()),
              );
            }),
          ]),
          const SizedBox(height: 16),
          _heading('TERCİHLER'),
          _card([
            _row(Icons.notifications_none, 'Bildirimler', () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BildirimTercihleriScreen(),
                ),
              );
            }),
            _divider(),
            _row(Icons.shield_outlined, 'Gizlilik', () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const EngellenenKullanicilarScreen(),
                ),
              );
            }),
          ]),
          const SizedBox(height: 16),
          _heading('DİĞER'),
          _card([
            _row(Icons.help_outline, 'Yardım ve Destek', () {
              showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('BuildLab Yardım'),
                  content: const Text(
                    'BuildLab kariyer alanlarını keşfetmenize ve uzmanlık lablarında pratik yapmanıza yardımcı olur.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Kapat'),
                    ),
                  ],
                ),
              );
            }),
          ]),
          const SizedBox(height: 16),
          _heading('YASAL'),
          _card([
            _row(Icons.privacy_tip_outlined, 'Gizlilik Politikası', () {
              _openLegalDocument(
                'Gizlilik Politikası',
                'Bu bölüm uygulamanın topladığı ve kullandığı veriler, kullanım amaçları, saklama süreleri, paylaşım koşulları ve kullanıcı başvuru yöntemleri hakkında bilgi vermelidir. '
                    'Resmî yayın öncesinde BuildLab veri sorumlusu ve iletişim bilgileriyle güncel, eksiksiz politika metni eklenmelidir.',
              );
            }),
            _divider(),
            _row(Icons.description_outlined, 'Kullanım Koşulları ve Topluluk Kuralları', () {
              _openLegalDocument(
                'Kullanım Koşulları ve Topluluk Kuralları',
                'BuildLab üzerinde paylaşılan içerikler yasalara uygun olmalı; taciz, nefret söylemi, spam, yanıltıcı içerik ve izinsiz paylaşımlar içermemelidir. '
                    'Kullanıcılar uygunsuz içerikleri şikâyet edebilir ve hesapları engelleyebilir. '
                    'Yayın öncesinde hizmet kapsamı, kullanıcı sorumlulukları, yaptırımlar ve itiraz süreçlerini içeren nihai koşullar eklenmelidir.',
              );
            }),
            _divider(),
            _row(Icons.gavel_outlined, 'KVKK Aydınlatma Metni', () {
              _openLegalDocument(
                'KVKK Aydınlatma Metni',
                'Bu metin; veri sorumlusunun kimliği, kişisel verilerin işlenme amaçları ve hukuki sebepleri, aktarım yapılan taraflar, toplama yöntemi, saklama süresi ve ilgili kişi haklarını açıklamalıdır. '
                    'Veri sorumlusu ve başvuru iletişim bilgileri belirlenerek yayın öncesinde tamamlanmalıdır.',
              );
            }),
          ]),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () async {
              await KariyerApi.logout();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const GirisScreen()),
                (_) => false,
              );
            },
            icon: Icon(Icons.logout, color: AppColors.yaziAna, size: 18),
            label: Text(
              'Çıkış Yap',
              style: TextStyle(
                color: AppColors.yaziAna,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.kartYuzey,
              side: BorderSide(color: AppColors.yaziPasif),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HesabiSilScreen()),
            ),
            icon: const Icon(
              Icons.delete_outline,
              color: Colors.white,
              size: 18,
            ),
            label: const Text(
              'Hesabımı Kalıcı Olarak Sil',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.hataAna,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BildirimTercihleriScreen extends StatefulWidget {
  const BildirimTercihleriScreen({super.key});

  @override
  State<BildirimTercihleriScreen> createState() =>
      _BildirimTercihleriScreenState();
}

class _BildirimTercihleriScreenState extends State<BildirimTercihleriScreen> {
  static const _labels = {
    'messages': 'Mesajlar',
    'likes': 'Beğeniler',
    'comments': 'Yorumlar',
    'follows': 'Yeni Takipçiler',
    'labInvites': 'Lab davetleri',
  };

  final Map<String, bool> _categories = {
    ...BildirimServisi.defaultCategories,
    'labInvites': true,
  };
  bool _enabled = true;
  bool _sound = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool('notifications_enabled') ?? true;
    _sound = prefs.getBool('notifications_sound_enabled') ?? true;
    final locallyConfigured = <String>{};
    for (final key in _labels.keys) {
      if (prefs.containsKey('notification_category_$key')) {
        locallyConfigured.add(key);
      }
      _categories[key] =
          prefs.getBool('notification_category_$key') ?? _categories[key]!;
    }

    if (await KariyerApi.hasSession()) {
      try {
        final settings = await KariyerApi.settings();
        final stored = settings['notificationPreferences'];
        if (stored is Map<String, dynamic>) {
          for (final key in _labels.keys) {
            final value = stored[key];
            if (value is bool && !locallyConfigured.contains(key)) {
              _categories[key] = value;
              await prefs.setBool('notification_category_$key', value);
            }
          }
        }
      } on KariyerApiException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _setEnabled(bool value) async {
    setState(() {
      _enabled = value;
      _isSaving = true;
    });
    try {
      await BildirimServisi.instance.setEnabled(value);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _enabled = !value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bildirim ayarı kaydedilemedi: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _setSound(bool value) async {
    setState(() => _sound = value);
    await BildirimServisi.instance.setSoundEnabled(value);
  }

  Future<void> _setCategory(String key, bool value) async {
    setState(() {
      _categories[key] = value;
      _isSaving = true;
    });
    await BildirimServisi.instance.setCategoryEnabled(key, value);
    try {
      if (await KariyerApi.hasSession()) {
        await KariyerApi.updatePreferences({
          'notificationPreferences': {key: value},
        });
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
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text('Bildirimler', style: TextStyle(color: AppColors.yaziAna)),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(
              'Bildirimleri Aç/Kapat',
              style: TextStyle(color: AppColors.yaziAna),
            ),
            value: _enabled,
            onChanged: _isSaving ? null : _setEnabled,
          ),
          SwitchListTile(
            title: Text(
              'Bildirim Sesini Aç/Kapat (Sessiz Mod)',
              style: TextStyle(color: AppColors.yaziAna),
            ),
            value: _sound,
            onChanged: _enabled ? _setSound : null,
          ),
          Divider(color: AppColors.yaziPasif),
          for (final entry in _labels.entries)
            SwitchListTile(
              title: Text(
                entry.value,
                style: TextStyle(color: AppColors.yaziAna),
              ),
              value: _categories[entry.key]!,
              onChanged: !_enabled || _isSaving
                  ? null
                  : (value) => _setCategory(entry.key, value),
            ),
        ],
      ),
    );
  }
}

class TemaAyarlariScreen extends StatefulWidget {
  const TemaAyarlariScreen({super.key});

  @override
  State<TemaAyarlariScreen> createState() => _TemaAyarlariScreenState();
}

class _TemaAyarlariScreenState extends State<TemaAyarlariScreen> {
  static const _options = [
    {'ad': 'Açık Tema', 'ikon': Icons.wb_sunny_outlined},
    {'ad': 'Koyu Tema', 'ikon': Icons.dark_mode_outlined},
    {'ad': 'Yüksek Kontrast', 'ikon': Icons.contrast},
    {
      'ad': 'Deuteranopia için optimize edilmiş',
      'ikon': Icons.visibility_outlined,
    },
    {
      'ad': 'Tritanopia için optimize edilmiş',
      'ikon': Icons.visibility_outlined,
    },
    {
      'ad': 'Protanopia için optimize edilmiş',
      'ikon': Icons.visibility_outlined,
    },
  ];

  @override
  void initState() {
    super.initState();
    _restoreAppearance();
  }

  Future<void> _restoreAppearance() async {
    try {
      if (!await KariyerApi.hasSession()) return;
      final settings = await KariyerApi.settings();
      if (mounted) AppColors.selectedPalette.value = _paletteFrom(settings);
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  AppPalette _paletteFrom(Map<String, dynamic> settings) {
    if (settings['highContrast'] == true) return AppPalette.highContrast;
    switch (settings['colorBlindMode']) {
      case 'deuteranopia':
        return AppPalette.deuteranopia;
      case 'tritanopia':
        return AppPalette.tritanopia;
      case 'protanopia':
        return AppPalette.protanopia;
    }
    return settings['theme'] == 'dark' ? AppPalette.dark : AppPalette.light;
  }

  Future<void> _selectPalette(AppPalette palette) async {
    AppColors.selectedPalette.value = palette;
    final appearance = switch (palette) {
      AppPalette.dark => {
        'theme': 'dark',
        'colorBlindMode': 'none',
        'highContrast': false,
      },
      AppPalette.highContrast => {
        'theme': 'light',
        'colorBlindMode': 'none',
        'highContrast': true,
      },
      AppPalette.deuteranopia => {
        'theme': 'light',
        'colorBlindMode': 'deuteranopia',
        'highContrast': false,
      },
      AppPalette.tritanopia => {
        'theme': 'light',
        'colorBlindMode': 'tritanopia',
        'highContrast': false,
      },
      AppPalette.protanopia => {
        'theme': 'light',
        'colorBlindMode': 'protanopia',
        'highContrast': false,
      },
      AppPalette.light => {
        'theme': 'light',
        'colorBlindMode': 'none',
        'highContrast': false,
      },
    };
    try {
      if (await KariyerApi.hasSession()) {
        await KariyerApi.updateAppearance(appearance);
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text(
          'Tema Ayarları',
          style: TextStyle(color: AppColors.yaziAna),
        ),
      ),
      body: ValueListenableBuilder<AppPalette>(
        valueListenable: AppColors.selectedPalette,
        builder: (context, selected, _) => ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _options.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = _options[index];
            final palette = _paletteForIndex(index);
            final selectedPalette = selected == palette;
            final heading = index == 0
                ? 'GENEL TEMALAR'
                : index == 3
                ? 'RENK KÖRLÜĞÜ PALETLERİ'
                : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (heading != null) ...[
                  _heading(heading),
                  const SizedBox(height: 2),
                ],
                InkWell(
                  onTap: () => _selectPalette(palette),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.kartYuzey,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selectedPalette
                            ? AppColors.anaRenk
                            : AppColors.yaziPasif,
                        width: selectedPalette ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selectedPalette
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: selectedPalette
                              ? AppColors.anaRenk
                              : AppColors.yaziIkincil,
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          item['ikon'] as IconData,
                          color: AppColors.yaziAna,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item['ad'] as String,
                            style: TextStyle(
                              color: AppColors.yaziAna,
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        _preview(index),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  AppPalette _paletteForIndex(int index) => switch (index) {
    1 => AppPalette.dark,
    2 => AppPalette.highContrast,
    3 => AppPalette.deuteranopia,
    4 => AppPalette.tritanopia,
    5 => AppPalette.protanopia,
    _ => AppPalette.light,
  };

  Widget _preview(int index) {
    final (background, accent, error) = switch (index) {
      1 => (
        const Color(0xFF121212),
        const Color(0xFF1E3A8A),
        const Color(0xFFF87171),
      ),
      2 => (Colors.black, Colors.white, const Color(0xFFB91C1C)),
      3 => (
        const Color(0xFFF8FAFC),
        const Color(0xFF0072B2),
        const Color(0xFFD55E00),
      ),
      4 => (
        const Color(0xFFF8FAFC),
        const Color(0xFF008080),
        const Color(0xFFE11D48),
      ),
      5 => (
        const Color(0xFFF8FAFC),
        const Color(0xFF0072B2),
        const Color(0xFFD97706),
      ),
      _ => (
        const Color(0xFFF1F5F9),
        const Color(0xFF1E3A8A),
        const Color(0xFFDC2626),
      ),
    };
    return Container(
      width: 52,
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.yaziPasif),
      ),
      child: Row(
        children: [
          Expanded(child: Container(height: 5, color: accent)),
          const SizedBox(width: 3),
          Expanded(child: Container(height: 5, color: error)),
        ],
      ),
    );
  }
}

Widget _heading(String text) => Padding(
  padding: const EdgeInsets.only(left: 4, bottom: 8),
  child: Text(
    text,
    style: TextStyle(
      color: AppColors.yaziIkincil,
      fontSize: 11,
      fontWeight: FontWeight.bold,
      letterSpacing: 0.6,
    ),
  ),
);

Widget _card(List<Widget> children) => Container(
  decoration: BoxDecoration(
    color: AppColors.kartYuzey,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppColors.yaziPasif),
  ),
  child: Material(
    color: AppColors.kartYuzey,
    borderRadius: BorderRadius.circular(14),
    child: Column(children: children),
  ),
);

Widget _row(IconData icon, String title, VoidCallback onTap) => ListTile(
  leading: Icon(icon, color: AppColors.yaziAna, size: 22),
  title: Text(title, style: TextStyle(color: AppColors.yaziAna, fontSize: 14)),
  trailing: Icon(Icons.chevron_right, color: AppColors.yaziIkincil),
  onTap: onTap,
);

Widget _divider() => Divider(height: 1, color: AppColors.yaziPasif, indent: 52);
