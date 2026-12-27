import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'ana_sayfa_screen.dart';
import 'kesfet_projeler_screen.dart';
import 'kullanici_profili_screen.dart';
import 'mesajlar_screen.dart';
import 'yorumlar_ve_begenmeler_screen.dart';

final GlobalKey<NavigatorState> bildirimNavigatorKey =
    GlobalKey<NavigatorState>();

class BildirimServisi {
  BildirimServisi._();

  static final BildirimServisi instance = BildirimServisi._();
  static const _enabledKey = 'notifications_enabled';
  static const _soundKey = 'notifications_sound_enabled';
  static const _seenIdsKey = 'notifications_seen_ids';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Timer? _timer;
  bool _initialized = false;
  bool _polling = false;
  bool _hasSeededIds = false;
  Set<String> _seenIds = {};

  static const defaultCategories = <String, bool>{
    'messages': true,
    'likes': true,
    'comments': true,
    'follows': true,
  };

  Future<bool> enabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? true;

  Future<bool> soundEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_soundKey) ?? true;

  Future<bool> categoryEnabled(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('notification_category_$key') ??
        defaultCategories[key] ??
        true;
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
    if (value) {
      await initialize();
      await _requestPermission();
      _startPolling();
    } else {
      _timer?.cancel();
      await _plugin.cancelAll();
    }
  }

  Future<void> setSoundEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundKey, value);
  }

  Future<void> setCategoryEnabled(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notification_category_$key', value);
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            openNotification(decoded);
          }
        } on FormatException {
          return;
        }
      },
    );
    _initialized = true;
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final payload = launchDetails?.notificationResponse?.payload;
    if (launchDetails?.didNotificationLaunchApp == true &&
        payload != null &&
        payload.isNotEmpty) {
      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map<String, dynamic>) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            openNotification(decoded);
          });
        }
      } on FormatException {
        return;
      }
    }
  }

  Future<void> start() async {
    if (!await enabled()) return;
    try {
      await initialize();
      await _requestPermission();
      _startPolling();
    } on PlatformException catch (error) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          library: 'BuildLab bildirimleri',
        ),
      );
    }
  }

  void _startPolling() {
    _timer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => _pollNotifications(),
    );
    unawaited(_pollNotifications());
  }

  Future<void> _requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    try {
      await android?.requestNotificationsPermission();
    } on PlatformException catch (error) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          library: 'BuildLab bildirimleri',
        ),
      );
    }
  }

  Future<void> _pollNotifications() async {
    if (_polling || !await enabled() || !await KariyerApi.hasSession()) return;
    _polling = true;
    try {
      final notifications = await KariyerApi.notifications();
      final prefs = await SharedPreferences.getInstance();
      if (!_hasSeededIds) {
        _seenIds = prefs.getStringList(_seenIdsKey)?.toSet() ?? {};
        if (_seenIds.isEmpty) {
          _seenIds.addAll(
            notifications.map((item) => item['_id']?.toString() ?? '')
                .where((id) => id.isNotEmpty),
          );
          await prefs.setStringList(_seenIdsKey, _seenIds.toList());
          _hasSeededIds = true;
          return;
        }
        _hasSeededIds = true;
      }
      for (final item in notifications.reversed) {
        final id = item['_id']?.toString() ?? '';
        if (id.isEmpty || !_seenIds.add(id)) continue;
        final type = item['type']?.toString() ?? '';
        final category = _categoryFor(type);
        if (category != null && await categoryEnabled(category)) {
          await _showNotification(item, id);
        }
      }
      await prefs.setStringList(
        _seenIdsKey,
        _seenIds.take(300).toList(growable: false),
      );
    } on KariyerApiException {
      // Offline or expired sessions are retried on the next poll.
    } finally {
      _polling = false;
    }
  }

  String? _categoryFor(String type) => switch (type) {
        'message' => 'messages',
        'like' || 'post_like' || 'project_like' => 'likes',
        'comment' || 'post_comment' || 'project_comment' => 'comments',
        'follow' => 'follows',
        _ => null,
      };

  Future<void> _showNotification(
    Map<String, dynamic> item,
    String notificationId,
  ) async {
    final sender = item['sender'];
    final senderMap = sender is Map<String, dynamic> ? sender : {};
    final title = senderMap['fullName']?.toString() ?? 'BuildLab';
    final message = item['message']?.toString() ?? 'Yeni bildiriminiz var.';
    final silent = !await soundEnabled();
    try {
      await _plugin.show(
        notificationId.hashCode & 0x7fffffff,
        title,
        message,
        NotificationDetails(
          android:           AndroidNotificationDetails(
            silent ? 'buildlab_activity_silent' : 'buildlab_activity_sound',
            'BuildLab bildirimleri',
            channelDescription: 'Mesaj, beğeni, yorum ve takip bildirimleri',
            importance: Importance.high,
            priority: Priority.high,
            playSound: !silent,
          ),
        ),
        payload: jsonEncode(item),
      );
    } on PlatformException catch (error) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          library: 'BuildLab bildirimleri',
        ),
      );
    }
  }

  void openNotification(
    Map<String, dynamic> item, {
    BuildContext? context,
  }) {
    final navigator = context != null
        ? Navigator.of(context)
        : bildirimNavigatorKey.currentState;
    if (navigator == null) return;

    final type = item['type']?.toString() ?? '';
    final relatedId =
        item['relatedId']?.toString() ??
        item['postId']?.toString() ??
        item['projectId']?.toString() ??
        '';
    final targetType = item['targetType']?.toString();
    final sender = item['sender'];
    final user = sender is Map<String, dynamic> ? sender : {};
    final senderId = user['_id']?.toString() ?? '';
    Widget target;

    if (type == 'follow' && senderId.isNotEmpty) {
      final name = user['fullName']?.toString() ?? 'Kullanıcı';
      final username = user['username']?.toString() ?? '';
      target = KullaniciProfiliScreen(
        adSoyad: name,
        kullaniciAdi: '@$username',
        unvan: user['title']?.toString() ?? '',
        kisaltma: name.isEmpty ? '?' : name[0].toUpperCase(),
        userId: senderId,
      );
    } else if (type == 'message' && senderId.isNotEmpty) {
      final name = user['fullName']?.toString() ?? 'Kullanıcı';
      target = SohbetScreen(
        userId: senderId,
        adSoyad: name,
        kullaniciAdi: '@${user['username'] ?? ''}',
        unvan: user['title']?.toString() ?? '',
      );
    } else if ((type == 'post_like' ||
            type == 'post_comment' ||
            ((type == 'like' || type == 'comment') &&
                targetType != 'project')) &&
        relatedId.isNotEmpty) {
      target = YorumlarScreen(postId: relatedId);
    } else if ((type == 'project_like' ||
            type == 'project_comment' ||
            ((type == 'like' || type == 'comment') &&
                targetType == 'project')) &&
        relatedId.isNotEmpty) {
      target = type == 'project_comment' || type == 'comment'
          ? YorumlarScreen(projectId: relatedId)
          : ProjeDetayScreen(projectId: relatedId);
    } else {
      target = const AnaSayfaScreen();
    }

    navigator.push<void>(MaterialPageRoute<void>(builder: (_) => target));
  }
}
