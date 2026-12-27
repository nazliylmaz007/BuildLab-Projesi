import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'app_theme.dart';
import 'ana_sayfa_screen.dart';

class GirisScreen extends StatefulWidget {
  const GirisScreen({super.key});

  @override
  State<GirisScreen> createState() => _GirisScreenState();
}

class _GirisScreenState extends State<GirisScreen> {
  final _emailController = TextEditingController();
  final _sifreController = TextEditingController();
  final _googleSignIn = GoogleSignIn.instance;
  bool _sifreGizli = true;
  bool _isSubmitting = false;
  bool _googleSignInInitialized = false;

  @override
  void dispose() {
    _emailController.dispose();
    _sifreController.dispose();
    super.dispose();
  }

  Future<void> _girisYap() async {
    final email = _emailController.text.trim();
    final password = _sifreController.text;
    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('E-posta ve şifre alanlarını doldurun.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await KariyerApi.login(email: email, password: password);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AnaSayfaScreen()),
        (_) => false,
      );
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

  void _openHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AnaSayfaScreen()),
      (_) => false,
    );
  }

  Future<void> _googleIleBaglan() async {
    const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    if (serverClientId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Google OAuth yapılandırılmamış. GOOGLE_SERVER_CLIENT_ID ayarlayın.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      if (!_googleSignInInitialized) {
        await _googleSignIn.initialize(serverClientId: serverClientId);
        _googleSignInInitialized = true;
      }
      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const KariyerApiException(
          'Google kimlik doğrulama belirteci alınamadı.',
        );
      }
      await KariyerApi.loginWithGoogle(idToken: idToken);
      if (mounted) _openHome();
    } on GoogleSignInException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.description ?? 'Google ile giriş tamamlanamadı.',
            ),
          ),
        );
      }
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

  Future<String?> _githubUsernameDialog() async {
    final controller = TextEditingController();
    final username = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.kartYuzey,
        title: Text(
          'GitHub ile bağlan',
          style: TextStyle(color: AppColors.yaziAna),
        ),
        content: TextField(
          controller: controller,
          autocorrect: false,
          textCapitalization: TextCapitalization.none,
          decoration: InputDecoration(
            hintText: 'GitHub kullanıcı adı',
            prefixIcon: Icon(
              Icons.alternate_email,
              color: AppColors.yaziIkincil,
            ),
          ),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Devam et'),
          ),
        ],
      ),
    );
    controller.dispose();
    return username;
  }

  Future<bool> _githubAuthorizationDialog({
    required String userCode,
    required String verificationUri,
  }) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: AppColors.kartYuzey,
            title: Text(
              'GitHub hesabınızı doğrulayın',
              style: TextStyle(color: AppColors.yaziAna),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GitHub yetkilendirme sayfasını açın ve bu kodu girin:',
                  style: TextStyle(color: AppColors.yaziIkincil),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  userCode,
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: userCode));
                    if (mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(content: Text('Kod kopyalandı.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Kodu kopyala'),
                ),
                SelectableText(
                  verificationUri,
                  style: TextStyle(color: AppColors.anaRenk),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(verificationUri);
                    if (uri == null ||
                        !await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        )) {
                      if (mounted) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(
                            content: Text('GitHub sayfası açılamadı.'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('GitHub sayfasını aç'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Yetkilendirdim'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _githubIleBaglan() async {
    if (_isSubmitting) return;
    final username = await _githubUsernameDialog();
    if (username == null || username.isEmpty || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      final device = await KariyerApi.startGithubLogin();
      final deviceCode = device['deviceCode']?.toString() ?? '';
      final userCode = device['userCode']?.toString() ?? '';
      final verificationUri = device['verificationUri']?.toString() ?? '';
      final expiresIn = (device['expiresIn'] as num?)?.toInt() ?? 900;
      final expiresAt = DateTime.now().add(Duration(seconds: expiresIn));
      if (deviceCode.isEmpty || userCode.isEmpty || verificationUri.isEmpty) {
        throw const KariyerApiException(
          'GitHub doğrulaması başlatılamadı.',
        );
      }

      final authorized = await _githubAuthorizationDialog(
        userCode: userCode,
        verificationUri: verificationUri,
      );
      if (!authorized || !mounted) return;

      var intervalSeconds = (device['interval'] as num?)?.toInt() ?? 5;
      while (mounted && DateTime.now().isBefore(expiresAt)) {
        await Future<void>.delayed(Duration(seconds: intervalSeconds));
        if (!mounted) return;
        final result = await KariyerApi.pollGithubLogin(
          username: username,
          deviceCode: deviceCode,
        );
        if (result['pending'] == true) {
          if (result['slowDown'] == true) intervalSeconds += 5;
          continue;
        }
        _openHome();
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('GitHub doğrulama kodunun süresi doldu.')),
        );
      }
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Başlık
                 Text(
                  'Hesabınıza giriş yapın',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppColors.yaziAna,
                  ),
                ),
                const SizedBox(height: 8),
                 Text(
                  'Devam etmek için giriş yapın',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.yaziIkincil),
                ),
                const SizedBox(height: 32),

                // Ana Kart Yüzeyi
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.kartYuzey,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.yaziPasif),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // E-posta Alanı
                       Text(
                        'E-posta',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.yaziAna,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          hintText: 'email@domain.com',
                          hintStyle:  TextStyle(
                            color: AppColors.yaziIkincil,
                          ),
                          prefixIcon:  Icon(
                            Icons.mail_outline,
                            color: AppColors.yaziIkincil,
                          ),
                          filled: true,
                          fillColor: AppColors.arkaPlan,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.yaziPasif,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.yaziPasif,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.anaRenk,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Şifre Alanı
                       Text(
                        'Şifre',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.yaziAna,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _sifreController,
                        obscureText: _sifreGizli,
                        decoration: InputDecoration(
                          hintText: '••••••••••',
                          hintStyle:  TextStyle(
                            color: AppColors.yaziIkincil,
                          ),
                          prefixIcon:  Icon(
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
                            onPressed: () {
                              setState(() {
                                _sifreGizli = !_sifreGizli;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: AppColors.arkaPlan,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.yaziPasif,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.yaziPasif,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:  BorderSide(
                              color: AppColors.anaRenk,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Şifremi Unuttum
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SifreUnuttumScreen(),
                            ),
                          ),
                          child:  Text(
                            'Şifremi unuttum',
                            style: TextStyle(
                              color: AppColors.anaRenk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Giriş Yap Butonu
                      ElevatedButton(
                        onPressed: _isSubmitting ? null : _girisYap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.anaRenk,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Giriş yap',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Google ile Giriş (Orijinal Google renkleri sabit)
                OutlinedButton(
                  onPressed: _isSubmitting ? null : _googleIleBaglan,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.kartYuzey,
                    side:  BorderSide(color: AppColors.yaziPasif),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child:  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Sabit Google G ikonu temsili (SVG eklenince değiştirilebilir)
                      Text(
                        'G',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4285F4), // Sabit Google Mavisi
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Google ile bağlan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.yaziAna,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _isSubmitting ? null : _githubIleBaglan,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.kartYuzey,
                    foregroundColor: AppColors.yaziAna,
                    side: BorderSide(color: AppColors.yaziPasif),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.code),
                  label: const Text(
                    'GitHub ile bağlan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 20),

                // Kayıt Ol Bağlantısı
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                     Text(
                      'Hesabınız yok mu? ',
                      style: TextStyle(color: AppColors.yaziIkincil),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const KayitOlScreen(),
                          ),
                        );
                      },
                      child:  Text(
                        'Kayıt olun',
                        style: TextStyle(
                          color: AppColors.anaRenk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class KayitOlScreen extends StatefulWidget {
  const KayitOlScreen({super.key});

  @override
  State<KayitOlScreen> createState() => _KayitOlScreenState();
}

class _KayitOlScreenState extends State<KayitOlScreen> {
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _kayitOl() async {
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (fullName.isEmpty ||
        username.length < 3 ||
        !email.contains('@') ||
        password.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ad, kullanıcı adı, e-posta ve en az 8 karakterli şifre girin.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await KariyerApi.register(
        fullName: fullName,
        username: username,
        email: email,
        password: password,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AnaSayfaScreen()),
        (_) => false,
      );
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
        title: const Text('Hesap oluştur'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Hesap oluştur',
            style: TextStyle(
              color: AppColors.yaziAna,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'BuildLab hesabınızı oluşturun.',
            style: TextStyle(color: AppColors.yaziIkincil),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            decoration: _authInput('Ad soyad', Icons.person_outline),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _usernameController,
            autocorrect: false,
            decoration: _authInput('Kullanıcı adı', Icons.alternate_email),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: _authInput('email@domain.com', Icons.mail_outline),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: _authInput('Şifre (en az 8 karakter)', Icons.lock_outline),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _isSubmitting ? null : _kayitOl,
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Hesap oluştur'),
          ),
        ],
      ),
    );
  }
}

class SifreUnuttumScreen extends StatefulWidget {
  const SifreUnuttumScreen({super.key});

  @override
  State<SifreUnuttumScreen> createState() => _SifreUnuttumScreenState();
}

class _SifreUnuttumScreenState extends State<SifreUnuttumScreen> {
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: const Text('Şifre sıfırlama'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: _authCardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                 Icon(Icons.lock_outline, color: AppColors.anaRenk),
                const SizedBox(height: 14),
                 Text(
                  'Şifrenizi mi unuttunuz?',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                 Text(
                  'Hesabınıza bağlı e-posta adresinizi girin.',
                  style: TextStyle(color: AppColors.yaziIkincil),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _authInput(
                    'email@domain.com',
                    Icons.mail_outline,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    if (!_emailController.text.contains('@')) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Geçerli bir e-posta girin.'),
                        ),
                      );
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'E-posta ile şifre sıfırlama servisi sunucuya bağlanmadı. Lütfen destek ekibine başvurun.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Sıfırlama bağlantısı gönder'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SifreSifirlamaScreen extends StatefulWidget {
  const SifreSifirlamaScreen({super.key});

  @override
  State<SifreSifirlamaScreen> createState() => _SifreSifirlamaScreenState();
}

class _SifreSifirlamaScreenState extends State<SifreSifirlamaScreen> {
  final _currentPasswordController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    final currentPassword = _currentPasswordController.text;
    final newPassword = _passwordController.text;
    if (currentPassword.isEmpty ||
        newPassword.length < 8 ||
        newPassword != _confirmController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mevcut şifreyi girin; yeni şifreler en az 8 karakter olmalı ve eşleşmeli.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await KariyerApi.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifreniz güncellendi.')),
      );
    } on KariyerApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: const Text('Güvenlik ve Şifre'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: _authCardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                 Text(
                  'Yeni şifre belirleyin',
                  style: TextStyle(
                    color: AppColors.yaziAna,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _currentPasswordController,
                  obscureText: true,
                  decoration: _authInput(
                    'Mevcut şifre',
                    Icons.lock_outline,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: _authInput('Yeni Şifre', Icons.lock_outline),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _confirmController,
                  obscureText: true,
                  decoration: _authInput(
                    'Yeni Şifreyi Onaylayın',
                    Icons.lock_outline,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _isSaving ? null : _changePassword,
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : const Text('Şifreyi güncelle'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

 BoxDecoration _authCardDecoration = BoxDecoration(
  color: AppColors.kartYuzey,
  borderRadius: BorderRadius.all(Radius.circular(16)),
  border: Border.fromBorderSide(BorderSide(color: AppColors.yaziPasif)),
);

InputDecoration _authInput(String hint, IconData? icon) {
  return InputDecoration(
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, color: AppColors.yaziIkincil),
    filled: true,
    fillColor: AppColors.kartYuzey,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide:  BorderSide(color: AppColors.yaziPasif),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide:  BorderSide(color: AppColors.yaziPasif),
    ),
  );
}
