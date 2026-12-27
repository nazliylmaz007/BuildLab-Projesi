import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'giris_screen.dart';

final List<Map<String, String>> blockedUsers = [
  {'ad': 'Deniz Aydın', 'kullanici': '@denizaydin'},
  {'ad': 'Elif Arslan', 'kullanici': '@elifarslan'},
  {'ad': 'Mert Kaya', 'kullanici': '@mertkaya'},
  {'ad': 'Derya Aksoy', 'kullanici': '@derya_codes'},
];

/// 1. Hesabı Sil Ekranı
class HesabiSilScreen extends StatefulWidget {
  const HesabiSilScreen({super.key});

  @override
  State<HesabiSilScreen> createState() => _HesabiSilScreenState();
}

class _HesabiSilScreenState extends State<HesabiSilScreen> {
  final _sifreController = TextEditingController();
  bool _sifreGizli = true;
  bool _isDeleting = false;
  String? _seciliNeden;

  final List<String> _nedenler = [
    'Başka bir hesap kullanıyorum',
    'Gizlilik endişeleri',
    'Uygulamayı artık kullanmıyorum',
    'Diğer',
  ];

  @override
  void dispose() {
    _sifreController.dispose();
    super.dispose();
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
          'Hesabı Sil',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Hesabınızı silin',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Hesabınızı kalıcı olarak silmek için aşağıdaki adımları tamamlayın.',
            style: TextStyle(color: AppColors.yaziIkincil, fontSize: 13),
          ),
          const SizedBox(height: 16),

          // Uyarı Kutusu
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.hataArkaPlan,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.hataKenarlik),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.hataAna),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bu işlem geri alınamaz',
                        style: TextStyle(
                          color: AppColors.hataKoyu,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Hesabınız ve profil bilgileriniz kalıcı olarak silinecek.',
                        style: TextStyle(
                          color: AppColors.hataKoyu,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'Şifre (OAuth ile giriş yaptıysanız boş bırakın)',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _sifreController,
            obscureText: _sifreGizli,
            decoration: InputDecoration(
              hintText: 'Şifre (isteğe bağlı)',
              hintStyle: TextStyle(color: AppColors.yaziIkincil),
              prefixIcon: Icon(
                Icons.lock_outline,
                color: AppColors.yaziIkincil,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _sifreGizli
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.yaziIkincil,
                ),
                onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
              ),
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
          const SizedBox(height: 16),

          // Ayrılma Nedeni
          Text(
            'Ayrılma nedeniniz (isteğe bağlı)',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _seciliNeden,
            hint: Text(
              'Bir neden seçin',
              style: TextStyle(color: AppColors.yaziIkincil),
            ),
            items: _nedenler
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (v) => setState(() => _seciliNeden = v),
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
          const SizedBox(height: 28),

          // Kalıcı Olarak Sil
          ElevatedButton.icon(
            onPressed: _isDeleting
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Hesabınız silinsin mi?'),
                        content: const Text(
                          'Hesabınız ve profil verileriniz kalıcı olarak silinecek. Bu işlem geri alınamaz.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Vazgeç'),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            icon: const Icon(Icons.delete_forever),
                            label: const Text('Hesabı sil'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !mounted) return;
                    setState(() => _isDeleting = true);
                    try {
                      await KariyerApi.deleteAccount(
                        password: _sifreController.text,
                      );
                      if (!mounted) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const GirisScreen()),
                        (_) => false,
                      );
                    } on KariyerApiException catch (error) {
                      if (mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(error.message)));
                      }
                    } finally {
                      if (mounted) setState(() => _isDeleting = false);
                    }
                  },
            icon: const Icon(Icons.delete_forever, color: Colors.white),
            label: _isDeleting
                ? const Text('Hesap siliniyor...')
                : const Text('Hesabımı Kalıcı Olarak Sil'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.hataAna,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Vazgeç',
              style: TextStyle(color: AppColors.yaziIkincil),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Şikâyet Et Ekranı
class SikayetEtScreen extends StatefulWidget {
  const SikayetEtScreen({
    super.key,
    this.targetId,
    this.targetType = 'user',
    this.contextDetails = '',
  });

  final String? targetId;
  final String targetType;
  final String contextDetails;

  @override
  State<SikayetEtScreen> createState() => _SikayetEtScreenState();
}

class _SikayetEtScreenState extends State<SikayetEtScreen> {
  String _seciliNeden = 'Spam veya yanıltıcı içerik';
  final _detayController = TextEditingController();
  bool _isSubmitting = false;

  final List<String> _nedenler = [
    'Spam veya yanıltıcı içerik',
    'Taciz veya nefret söylemi',
    'Telif / izinsiz kod paylaşımı',
    'Sahte profil',
    'Diğer',
  ];

  @override
  void dispose() {
    _detayController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    final targetId = widget.targetId;
    if (targetId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu içerik sunucuda bulunmadığı için şikâyet edilemiyor.'),
        ),
      );
      return;
    }
    final details = [
      if (widget.contextDetails.isNotEmpty) widget.contextDetails,
      if (_detayController.text.trim().isNotEmpty)
        _detayController.text.trim(),
    ].join('\n');
    setState(() => _isSubmitting = true);
    try {
      await KariyerApi.report(
        targetType: widget.targetType,
        targetId: targetId,
        reason: _seciliNeden,
        details: details.length > 1000 ? details.substring(0, 1000) : details,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Şikâyetiniz iletildi.')));
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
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
          'Şikâyet Et',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Şikâyet nedeninizi seçin.',
            style: TextStyle(color: AppColors.yaziIkincil, fontSize: 13.5),
          ),
          const SizedBox(height: 12),
          ..._nedenler.map((neden) {
            final secili = _seciliNeden == neden;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.kartYuzey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: secili ? AppColors.anaRenk : AppColors.yaziPasif,
                ),
              ),
              child: RadioListTile<String>(
                value: neden,
                groupValue: _seciliNeden,
                activeColor: AppColors.anaRenk,
                title: Text(
                  neden,
                  style: TextStyle(color: AppColors.yaziAna, fontSize: 14),
                ),
                onChanged: (v) => setState(() => _seciliNeden = v!),
              ),
            );
          }),
          const SizedBox(height: 16),
          Text(
            'Ek detay (isteğe bağlı)',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _detayController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Ek detay ekleyin...',
              hintStyle: TextStyle(color: AppColors.yaziIkincil),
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
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submitReport,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.hataAna,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(_isSubmitting ? 'Gönderiliyor...' : 'Şikâyeti Gönder'),
          ),
        ],
      ),
    );
  }
}

/// 3. Engellenen Kullanıcılar Ekranı
class EngellenenKullanicilarScreen extends StatefulWidget {
  const EngellenenKullanicilarScreen({super.key});

  @override
  State<EngellenenKullanicilarScreen> createState() =>
      _EngellenenKullanicilarScreenState();
}

class _EngellenenKullanicilarScreenState
    extends State<EngellenenKullanicilarScreen> {
  List<Map<String, dynamic>> _blockedUsers = [];
  bool _isPrivateAccount = false;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPrivacy();
  }

  Future<void> _loadPrivacy() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final blocked = await KariyerApi.blockedUsers();
      final settings = await KariyerApi.settings();
      if (!mounted) return;
      setState(() {
        _blockedUsers = blocked;
        _isPrivateAccount = settings['isPrivateAccount'] == true;
        _isLoading = false;
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _setPrivateAccount(bool value) async {
    final previous = _isPrivateAccount;
    setState(() => _isPrivateAccount = value);
    try {
      await KariyerApi.updatePreferences({'isPrivateAccount': value});
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() => _isPrivateAccount = previous);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _unblock(Map<String, dynamic> user) async {
    final id = user['_id']?.toString();
    if (id == null) return;
    try {
      await KariyerApi.blockUser(id, blocked: false);
      if (mounted) {
        setState(
          () => _blockedUsers.removeWhere(
            (item) => item['_id']?.toString() == id,
          ),
        );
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
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.yaziAna),
        title: Text(
          'Gizlilik',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Engellenen Kullanıcılar',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Engellediğiniz hesapları buradan yönetebilirsiniz.',
                  style: TextStyle(color: AppColors.yaziIkincil, fontSize: 13),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('Hesabı gizli yap'),
            subtitle: const Text(
              'Yalnızca takipçiler profil ayrıntılarını görebilir.',
            ),
            value: _isPrivateAccount,
            onChanged: _isLoading || _error != null ? null : _setPrivateAccount,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'ENGEL LİSTESİ',
                  style: TextStyle(
                    color: AppColors.yaziIkincil,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_blockedUsers.length} kullanıcı',
                  style: TextStyle(color: AppColors.yaziIkincil, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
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
                          onPressed: _loadPrivacy,
                          child: const Text('Yeniden dene'),
                        ),
                      ],
                    ),
                  )
                : _blockedUsers.isEmpty
                ? Center(
                    child: Text(
                      'Engellenen kullanıcı yok.',
                      style: TextStyle(color: AppColors.yaziIkincil),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _blockedUsers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _blockedUsers[index];
                      final name = item['fullName']?.toString() ?? 'Kullanıcı';
                      final username = item['username']?.toString() ?? '';
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.kartYuzey,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.yaziPasif),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.anaRenk.withOpacity(
                                0.12,
                              ),
                              child: Text(
                                name.substring(0, 1),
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
                                    name,
                                    style: TextStyle(
                                      color: AppColors.yaziAna,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    username.startsWith('@')
                                        ? username
                                        : '@$username',
                                    style: TextStyle(
                                      color: AppColors.yaziIkincil,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => _unblock(item),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: AppColors.yaziPasif),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                'Engeli Kaldır',
                                style: TextStyle(
                                  color: AppColors.yaziAna,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
