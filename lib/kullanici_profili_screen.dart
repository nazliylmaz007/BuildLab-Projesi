import 'package:flutter/material.dart';

import 'api.dart';
import 'alt_menu.dart';
import 'app_theme.dart';
import 'mesajlar_screen.dart';
import 'moderasyon_screen.dart';
import 'profil_screen.dart';

class KullaniciProfiliScreen extends StatefulWidget {
  const KullaniciProfiliScreen({
    super.key,
    required this.adSoyad,
    required this.kullaniciAdi,
    required this.unvan,
    required this.kisaltma,
    this.userId,
  });

  final String adSoyad;
  final String kullaniciAdi;
  final String unvan;
  final String kisaltma;
  final String? userId;

  @override
  State<KullaniciProfiliScreen> createState() => _KullaniciProfiliScreenState();
}

class _KullaniciProfiliScreenState extends State<KullaniciProfiliScreen> {
  bool _takipEdiliyor = true;
  bool _isUpdatingFollow = false;

  @override
  void initState() {
    super.initState();
    if (widget.userId != null) _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await KariyerApi.user(widget.userId!);
      if (mounted) {
        setState(() => _takipEdiliyor = profile['followed'] == true);
      }
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _toggleFollow() async {
    final userId = widget.userId;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu profil için sunucu kaydı bulunamadı.'),
        ),
      );
      return;
    }
    setState(() => _isUpdatingFollow = true);
    try {
      final result = await KariyerApi.follow(userId, followed: !_takipEdiliyor);
      if (mounted) setState(() => _takipEdiliyor = result['followed'] == true);
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isUpdatingFollow = false);
    }
  }

  Future<void> _engelle() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${widget.kullaniciAdi} kullanıcısını engelle?'),
        content: const Text(
          'Engellediğiniz kullanıcı profilinizi ve projelerinizi göremez.',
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
    final userId = widget.userId;
    if (userId == null) {
      if (!blockedUsers.any(
        (user) => user['kullanici'] == widget.kullaniciAdi,
      )) {
        blockedUsers.add({
          'ad': widget.adSoyad,
          'kullanici': widget.kullaniciAdi,
        });
      }
    } else {
      try {
        await KariyerApi.blockUser(userId, blocked: true);
      } on KariyerApiException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
        return;
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        title: Text(
          'Profil',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (action) {
              if (action == 'report') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SikayetEtScreen(targetId: widget.userId),
                  ),
                );
              } else if (action == 'block') {
                _engelle();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: Text('Şikâyet Et')),
              PopupMenuItem(value: 'block', child: Text('Kullanıcıyı Engelle')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: const Color(0xFFE4EAFE),
                  child: Text(
                    widget.kisaltma,
                    style: TextStyle(
                      color: AppColors.anaRenk,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.adSoyad,
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  widget.kullaniciAdi,
                  style: TextStyle(color: AppColors.anaRenk, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.unvan,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.yaziIkincil, fontSize: 13),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isUpdatingFollow ? null : _toggleFollow,
                        child: Text(
                          _isUpdatingFollow
                              ? 'Kaydediliyor...'
                              : _takipEdiliyor
                              ? 'Takip Ediliyor'
                              : 'Takip Et',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: widget.userId == null
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SohbetScreen(
                                    userId: widget.userId!,
                                    adSoyad: widget.adSoyad,
                                    kullaniciAdi: widget.kullaniciAdi,
                                    unvan: widget.unvan,
                                  ),
                                ),
                              ),
                        child: const Text('Mesaj'),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _ProfileStat(
                      value: '284',
                      label: 'Takipçi',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TakipListesiScreen(
                            kullaniciAdi: widget.kullaniciAdi,
                            takipciSayisi: '284',
                            takipSayisi: '171',
                            userId: widget.userId,
                            isCurrentUser: false,
                            useDemoData: widget.userId == null,
                          ),
                        ),
                      ),
                    ),
                    _ProfileStat(
                      value: '171',
                      label: 'Takip',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TakipListesiScreen(
                            baslangicSekme: 1,
                            kullaniciAdi: widget.kullaniciAdi,
                            takipciSayisi: '284',
                            takipSayisi: '171',
                            userId: widget.userId,
                            isCurrentUser: false,
                            useDemoData: widget.userId == null,
                          ),
                        ),
                      ),
                    ),
                    const _ProfileStat(value: '6', label: 'Proje'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hakkında',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Mobil uygulamalarda çevrimdışı deneyimler ve erişilebilir arayüzler üzerine çalışıyorum.',
                  style: TextStyle(
                    color: AppColors.yaziIkincil,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Paylaşımlar',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Çevrimdışı deneyimler',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Mobil uygulamalarda bağlantı kesildiğinde kullanıcıyı akışta tutmak için uyguladığım üç yöntemi paylaşıyorum.',
                  style: TextStyle(
                    color: AppColors.yaziIkincil,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 10),
                Chip(label: Text('Mobil geliştirme')),
              ],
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

BoxDecoration _cardDecoration = BoxDecoration(
  color: AppColors.kartYuzey,
  borderRadius: BorderRadius.all(Radius.circular(14)),
  border: Border.fromBorderSide(BorderSide(color: AppColors.yaziPasif)),
);

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label, this.onTap});

  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: AppColors.yaziAna,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: AppColors.yaziIkincil, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
