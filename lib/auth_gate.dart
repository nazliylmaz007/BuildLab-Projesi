import 'package:flutter/material.dart';

import 'api.dart';
import 'ana_sayfa_screen.dart';
import 'app_theme.dart';
import 'giris_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _isChecking = true;
  bool _hasSession = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isChecking = true;
      _error = null;
    });
    try {
      if (!await KariyerApi.hasSession()) {
        if (mounted) {
          setState(() {
            _hasSession = false;
            _isChecking = false;
          });
        }
        return;
      }
      final user = await KariyerApi.currentUser();
      if (!mounted) return;
      AppColors.selectedPalette.value = _paletteForUser(user);
      setState(() {
        _hasSession = true;
        _isChecking = false;
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isChecking = false;
        });
      }
    }
  }

  AppPalette _paletteForUser(Map<String, dynamic> user) {
    if (user['highContrast'] == true) return AppPalette.highContrast;
    switch (user['colorBlindMode']) {
      case 'protanopia':
        return AppPalette.protanopia;
      case 'deuteranopia':
        return AppPalette.deuteranopia;
      case 'tritanopia':
        return AppPalette.tritanopia;
    }
    return user['theme'] == 'dark' ? AppPalette.dark : AppPalette.light;
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _restoreSession,
                  child: const Text('Yeniden dene'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _error = null;
                    _hasSession = false;
                  }),
                  child: const Text('Giriş ekranına git'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return _hasSession ? const AnaSayfaScreen() : const GirisScreen();
  }
}
