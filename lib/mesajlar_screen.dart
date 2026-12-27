import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'kullanici_profili_screen.dart';

class MesajlarScreen extends StatefulWidget {
  const MesajlarScreen({super.key});

  @override
  State<MesajlarScreen> createState() => _MesajlarScreenState();
}

class _MesajlarScreenState extends State<MesajlarScreen> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _threads = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadThreads();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadThreads() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final currentUser = await KariyerApi.currentUser();
      final messages = await KariyerApi.messages();
      final currentId = currentUser['_id']?.toString() ?? '';
      final threadsByUser = <String, Map<String, dynamic>>{};
      for (final message in messages) {
        final sender = _asMap(message['sender']);
        final receiver = _asMap(message['receiver']);
        final senderId = sender['_id']?.toString() ?? '';
        final receiverId = receiver['_id']?.toString() ?? '';
        final other = senderId == currentId ? receiver : sender;
        final otherId = other['_id']?.toString() ?? '';
        if (otherId.isEmpty || otherId == currentId) continue;

        final thread = threadsByUser.putIfAbsent(otherId, () {
          return {
            'user': other,
            'lastMessage': message,
            'unreadCount': 0,
          };
        });
        if (receiverId == currentId && message['isRead'] != true) {
          thread['unreadCount'] = (thread['unreadCount'] as int) + 1;
        }
      }

      if (!mounted) return;
      setState(() {
        _threads = threadsByUser.values.toList();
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

  Map<String, dynamic> _asMap(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  String _timeLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final elapsed = DateTime.now().difference(date.toLocal());
    if (elapsed.inDays > 0) return '${elapsed.inDays} gün';
    if (elapsed.inHours > 0) return '${elapsed.inHours} sa';
    if (elapsed.inMinutes > 0) return '${elapsed.inMinutes} dk';
    return 'şimdi';
  }

  @override
  Widget build(BuildContext context) {
    final query = _normalizeSearch(_searchController.text.trim());
    final visibleThreads = _threads.where((thread) {
      final user = _asMap(thread['user']);
      final name = _normalizeSearch(user['fullName']?.toString() ?? '');
      final username = _normalizeSearch(user['username']?.toString() ?? '');
      final message = _normalizeSearch(
        _asMap(thread['lastMessage'])['content']?.toString() ?? '',
      );
      return name.contains(query) ||
          username.contains(query) ||
          message.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        backgroundColor: AppColors.arkaPlan,
        title: Text(
          'Mesajlar',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: AppColors.yaziAna),
              decoration: InputDecoration(
                hintText: 'Mesajlarda ara...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.kartYuzey,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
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
                          onPressed: _loadThreads,
                          child: const Text('Yeniden dene'),
                        ),
                      ],
                    ),
                  )
                : visibleThreads.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty
                          ? 'Henüz mesajınız yok.'
                          : 'Kullanıcı bulunamadı',
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadThreads,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: visibleThreads.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final thread = visibleThreads[index];
                        final user = _asMap(thread['user']);
                        final lastMessage = _asMap(thread['lastMessage']);
                        final name = user['fullName']?.toString() ?? 'Kullanıcı';
                        final username = user['username']?.toString() ?? '';
                        final unreadCount = thread['unreadCount'] as int;
                        return ListTile(
                          tileColor: AppColors.kartYuzey,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: AppColors.yaziPasif),
                          ),
                          leading: CircleAvatar(
                            child: Text(
                              name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                            ),
                          ),
                          title: Text(name),
                          subtitle: Text(
                            lastMessage['content']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_timeLabel(lastMessage['createdAt'])),
                              if (unreadCount > 0)
                                CircleAvatar(
                                  radius: 9,
                                  child: Text(
                                    '$unreadCount',
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                            ],
                          ),
                          onTap: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SohbetScreen(
                                  userId: user['_id'].toString(),
                                  adSoyad: name,
                                  kullaniciAdi: '@$username',
                                  unvan: user['title']?.toString() ?? '',
                                ),
                              ),
                            );
                            _loadThreads();
                          },
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _normalizeSearch(String value) => value
    .toLowerCase()
    .replaceAll('\u0307', '')
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ş', 's')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

class SohbetScreen extends StatefulWidget {
  const SohbetScreen({
    super.key,
    required this.userId,
    required this.adSoyad,
    required this.kullaniciAdi,
    required this.unvan,
  });

  final String userId;
  final String adSoyad;
  final String kullaniciAdi;
  final String unvan;

  @override
  State<SohbetScreen> createState() => _SohbetScreenState();
}

class _SohbetScreenState extends State<SohbetScreen> {
  final _messageController = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  String _currentUserId = '';
  bool _isLoading = true;
  bool _isSending = false;
  bool _isRefreshing = false;
  Timer? _refreshTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversation();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _loadConversation(showLoading: false),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadConversation({bool showLoading = true}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final currentUser = await KariyerApi.currentUser();
      final messages = await KariyerApi.conversation(widget.userId);
      if (!mounted) return;
      setState(() {
        _currentUserId = currentUser['_id']?.toString() ?? '';
        final pending = _messages
            .where((message) => message['_clientStatus'] == 'error')
            .toList();
        _messages = [...messages, ...pending];
        _isLoading = false;
        _error = null;
      });
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          if (showLoading || _messages.isEmpty) _error = error.message;
          _isLoading = false;
        });
      }
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _isSending) return;
    final temporaryId = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final temporaryMessage = <String, dynamic>{
      '_id': temporaryId,
      'sender': {'_id': _currentUserId},
      'receiver': {'_id': widget.userId},
      'content': content,
      'createdAt': DateTime.now().toIso8601String(),
      '_clientStatus': 'sending',
    };
    setState(() => _isSending = true);
    setState(() {
      _messages.add(temporaryMessage);
      _messageController.clear();
    });
    try {
      final message = await KariyerApi.sendMessage(
        widget.userId,
        content: content,
      );
      if (!mounted) return;
      setState(() {
        final index = _messages.indexWhere(
          (item) => item['_id'] == temporaryId,
        );
        if (index >= 0) {
          _messages[index] = {...message, '_clientStatus': 'delivered'};
        }
      });
      await _loadConversation(showLoading: false);
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() {
          final index = _messages.indexWhere(
            (item) => item['_id'] == temporaryId,
          );
          if (index >= 0) {
            _messages[index]['_clientStatus'] = 'error';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${error.message} Gönderimi tekrar deneyin.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _retryMessage(Map<String, dynamic> message) async {
    if (message['_clientStatus'] != 'error' || _isSending) return;
    final id = message['_id']?.toString();
    final content = message['content']?.toString() ?? '';
    if (id == null || content.isEmpty) return;
    setState(() {
      message['_clientStatus'] = 'sending';
      _isSending = true;
    });
    try {
      final sent = await KariyerApi.sendMessage(widget.userId, content: content);
      if (!mounted) return;
      setState(() {
        final index = _messages.indexWhere((item) => item['_id'] == id);
        if (index >= 0) {
          _messages[index] = {...sent, '_clientStatus': 'delivered'};
        }
      });
      await _loadConversation(showLoading: false);
    } on KariyerApiException catch (error) {
      if (mounted) {
        setState(() => message['_clientStatus'] = 'error');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.arkaPlan,
      appBar: AppBar(
        title: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => KullaniciProfiliScreen(
                adSoyad: widget.adSoyad,
                kullaniciAdi: widget.kullaniciAdi,
                unvan: widget.unvan,
                kisaltma: widget.adSoyad.isEmpty
                    ? '?'
                    : widget.adSoyad.substring(0, 1).toUpperCase(),
                userId: widget.userId,
              ),
            ),
          ),
          child: Text(widget.adSoyad),
        ),
      ),
      body: Column(
        children: [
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
                          onPressed: _loadConversation,
                          child: const Text('Yeniden dene'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _loadConversation(showLoading: false),
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final sender = message['sender'];
                        final senderId = sender is Map<String, dynamic>
                            ? sender['_id']?.toString()
                            : null;
                        final mine = senderId == _currentUserId;
                        final status = message['_clientStatus']?.toString() ??
                            (mine ? 'delivered' : null);
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.72,
                            ),
                            decoration: BoxDecoration(
                              color: mine
                                  ? AppColors.anaRenk
                                  : AppColors.kartYuzey,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  message['content']?.toString() ?? '',
                                  style: TextStyle(
                                    color: mine
                                        ? Colors.white
                                        : AppColors.yaziAna,
                                  ),
                                ),
                                if (mine && status != null) ...[
                                  const SizedBox(height: 4),
                                  if (status == 'error')
                                    GestureDetector(
                                      onTap: () => _retryMessage(message),
                                      child: const Text(
                                        'Hata • Tekrar dene',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      status == 'sending'
                                          ? 'Gönderiliyor...'
                                          : 'İletildi',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(hintText: 'Mesaj yaz...'),
                    ),
                  ),
                  IconButton(
                    onPressed: _isSending ? null : _sendMessage,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
