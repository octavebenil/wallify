import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wallify/ads/ad_banner.dart';
import 'package:wallify/ads/ads_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:wallify/ads/consent_service.dart';
import 'package:wallpaper_manager_flutter/wallpaper_manager_flutter.dart';

class EditorArgs {
  final Uint8List? imageBytes;
  const EditorArgs({this.imageBytes});
}

class EditorScreen extends StatefulWidget {
  final EditorArgs args;
  const EditorScreen({super.key, this.args = const EditorArgs()});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final ScreenshotController _screenshotController = ScreenshotController();
  final TextEditingController _textCtrl = TextEditingController();
  double _fontSize = 48;
  Color _textColor = Colors.white;
  bool _showControls = true;
  bool _canRequestAds = false;
  bool _privacyOptionsRequired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final canAds = await ConsentInformation.instance.canRequestAds();
      final required = await ConsentService.instance.isPrivacyOptionsRequired();
      if (!mounted) return;
      setState(() {
        _canRequestAds = canAds;
        _privacyOptionsRequired = required;
      });
    });
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      final bytes = await _screenshotController.capture(pixelRatio: 1.5);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/wallify_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      await InterstitialService.instance.showThen(() async {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: 'Créé avec Wallify',
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur partage: $e')));
    }
  }

  Future<void> _setWallpaper() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: const Text('Écran d\'accueil'),
                onTap: () => Navigator.of(ctx).pop(0),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Écran de verrouillage'),
                onTap: () => Navigator.of(ctx).pop(1),
              ),
              ListTile(
                leading: const Icon(Icons.smartphone),
                title: const Text('Les deux'),
                onTap: () => Navigator.of(ctx).pop(2),
              ),
            ],
          ),
        );
      },
    );
    if (choice == null) return;
    try {
      final bytes = await _screenshotController.capture(pixelRatio: 1.8);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/wallify_wall_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      final wm = WallpaperManagerFlutter();
      final target = choice == 0
          ? WallpaperManagerFlutter.homeScreen
          : choice == 1
              ? WallpaperManagerFlutter.lockScreen
              : WallpaperManagerFlutter.bothScreens;
      final ok = await wm.setWallpaper(file, target);
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fond d\'écran appliqué')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d\'appliquer le fond d\'écran')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur fond d\'écran: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallify - Éditeur'),
        actions: [
          if (_privacyOptionsRequired)
            IconButton(
              tooltip: 'Options de confidentialité',
              icon: const Icon(Icons.privacy_tip_outlined),
              onPressed: () => ConsentService.instance.showPrivacyOptions(),
            ),
          IconButton(
            icon: const Icon(Icons.wallpaper_outlined),
            onPressed: _setWallpaper,
            tooltip: 'Définir comme fond d\'écran',
          ),
          IconButton(
            icon: const Icon(Icons.ios_share),
            onPressed: _share,
            tooltip: 'Partager',
          ),
        ],
      ),
      bottomNavigationBar: _canRequestAds ? const AdBanner() : null,
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 9 / 19.5,
                child: Screenshot(
                  controller: _screenshotController,
                  child: Container(
                    color: Colors.black,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (widget.args.imageBytes != null)
                          Image.memory(widget.args.imageBytes!, fit: BoxFit.cover)
                        else
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF4F46E5), Color(0xFFEC4899)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        IgnorePointer(
                          ignoring: !_showControls,
                          child: Align(
                            alignment: Alignment.center,
                            child: Text(
                              _textCtrl.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _textColor,
                                fontSize: _fontSize,
                                fontWeight: FontWeight.bold,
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
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black12)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _textCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Texte à superposer',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Taille'),
                    Expanded(
                      child: Slider(
                        value: _fontSize,
                        min: 16,
                        max: 96,
                        onChanged: (v) => setState(() => _fontSize = v),
                      ),
                    ),
                    Switch(
                      value: _showControls,
                      onChanged: (v) => setState(() => _showControls = v),
                    ),
                    const Text('Afficher'),
                  ],
                ),
                Row(
                  children: [
                    const Text('Couleur'),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => _pickColor(context),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: _textColor, shape: BoxShape.circle, border: Border.all(color: Colors.black12)),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: _share,
                      icon: const Icon(Icons.download),
                      label: const Text('Exporter / Partager'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickColor(BuildContext context) async {
    Color current = _textColor;
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Choisir la couleur'),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: current,
              onColorChanged: (c) => current = c,
              enableAlpha: false,
              pickerAreaHeightPercent: 0.6,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
            ElevatedButton(onPressed: () { setState(() => _textColor = current); Navigator.pop(context); }, child: const Text('Valider')),
          ],
        );
      },
    );
  }
}
