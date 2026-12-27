import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';

class GonderiOlusturScreen extends StatefulWidget {
  const GonderiOlusturScreen({super.key});

  @override
  State<GonderiOlusturScreen> createState() => _GonderiOlusturScreenState();
}

class _GonderiOlusturScreenState extends State<GonderiOlusturScreen> {
  final _icerikController = TextEditingController();
  String _gorunurluk = 'Herkes';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _icerikController.dispose();
    super.dispose();
  }

  void _medyaSecimiYok() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Medya seçimi henüz bu önizlemeye bağlı değil.')),
    );
  }

  Future<void> _gonder() async {
    final content = _icerikController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gönderi oluşturmak için bir şeyler yazın.')),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await KariyerApi.createPost(
        content: content,
        visibility: switch (_gorunurluk) {
          'Takipçiler' => 'followers',
          'Yalnızca ben' => 'private',
          _ => 'public',
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Gönderiniz yayınlandı.')));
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
        leading: IconButton(
          tooltip: 'Kapat',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
        title:  Text(
          'Gönderi Oluşturma',
          style: TextStyle(
            color: AppColors.yaziAna,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _gonder,
              icon: const Icon(Icons.send_outlined, size: 16),
              label: Text(_isSubmitting ? 'Gönderiliyor...' : 'Gönder'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.kartYuzey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.yaziPasif),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                       CircleAvatar(
                        radius: 16,
                        backgroundColor: Color(0xFFE0EAFE),
                        child: Icon(
                          Icons.person_outline,
                          size: 19,
                          color: AppColors.anaRenk,
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        initialValue: _gorunurluk,
                        onSelected: (value) => setState(() => _gorunurluk = value),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'Herkes', child: Text('Herkes')),
                          PopupMenuItem(
                            value: 'Takipçiler',
                            child: Text('Takipçiler'),
                          ),
                          PopupMenuItem(
                            value: 'Yalnızca ben',
                            child: Text('Yalnızca ben'),
                          ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.arkaPlan,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              Text(
                                _gorunurluk == 'Herkes'
                                    ? 'Kimler Görebilir?'
                                    : _gorunurluk,
                                style:  TextStyle(
                                  color: AppColors.yaziIkincil,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 6),
                               Icon(
                                Icons.keyboard_arrow_down,
                                size: 16,
                                color: AppColors.yaziIkincil,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Expanded(
                    child: TextField(
                      controller: _icerikController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      decoration:  InputDecoration(
                        hintText: 'Gönderi oluşturmak için bir şeyler yazınız...',
                        hintStyle: TextStyle(
                          color: AppColors.yaziIkincil,
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration:  BoxDecoration(
              color: AppColors.kartYuzey,
              border: Border(top: BorderSide(color: AppColors.yaziPasif)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  _MediaAction(
                    icon: Icons.image_outlined,
                    label: 'Fotoğraf',
                    onPressed: _medyaSecimiYok,
                  ),
                  _MediaAction(
                    icon: Icons.camera_alt_outlined,
                    label: 'Kamera',
                    onPressed: _medyaSecimiYok,
                  ),
                  _MediaAction(
                    icon: Icons.bar_chart_outlined,
                    label: 'Anket',
                    onPressed: _medyaSecimiYok,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Bağlantı ekle',
                    onPressed: _medyaSecimiYok,
                    icon:  Icon(Icons.link, color: AppColors.anaRenk),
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

class _MediaAction extends StatelessWidget {
  const _MediaAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon, color: AppColors.anaRenk),
    );
  }
}
