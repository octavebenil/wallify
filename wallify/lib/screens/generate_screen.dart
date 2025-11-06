import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wallify/ads/ad_banner.dart';
import 'package:wallify/ads/consent_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:wallify/ads/ads_service.dart';

import '../services/ai_service.dart';
import 'editor_screen.dart';

class GenerateScreen extends ConsumerStatefulWidget {
  const GenerateScreen({super.key});

  @override
  ConsumerState<GenerateScreen> createState() => _GenerateScreenState();
}

String _detectMime(Uint8List bytes, String? name) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 && // R
      bytes[1] == 0x49 && // I
      bytes[2] == 0x46 && // F
      bytes[3] == 0x46 && // F
      bytes[8] == 0x57 && // W
      bytes[9] == 0x45 && // E
      bytes[10] == 0x42 && // B
      bytes[11] == 0x50) { // P
    return 'image/webp';
  }
  if (name != null && name.toLowerCase().endsWith('.jpg')) return 'image/jpeg';
  if (name != null && name.toLowerCase().endsWith('.jpeg')) return 'image/jpeg';
  if (name != null && name.toLowerCase().endsWith('.png')) return 'image/png';
  if (name != null && name.toLowerCase().endsWith('.webp')) return 'image/webp';
  return 'image/png';
}

class _GenerateScreenState extends ConsumerState<GenerateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _promptCtrl = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _seedImage;
  String? _seedMime;
  bool _isLoading = false;
  bool _consentReady = false;
  bool _privacyOptionsRequired = false;
  bool _canRequestAds = false;
  final List<String> _styles = const [
    'Minimaliste',
    'Abstrait',
    'Nature',
    'Néon',
    'Anime',
    'Vaporwave',
    'Low Poly',
    'Papier Peint 3D',
  ];
  final Set<String> _selectedStyles = {};
  final List<String> _suggestions = const [
    'Gradient pastel doux',
    'Montagnes au coucher du soleil',
    'Motif géométrique coloré',
    'Futuriste néon bleu/rose',
    'Forêt brumeuse minimaliste',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ConsentService.instance.requestAndShowIfRequired(context);
      final required = await ConsentService.instance.isPrivacyOptionsRequired();
      final canAds = await ConsentInformation.instance.canRequestAds();
      if (!mounted) return;
      setState(() {
        _consentReady = true;
        _privacyOptionsRequired = required;
        _canRequestAds = canAds;
      });
      if (canAds) {
        InterstitialService.instance.load();
      }
    });
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final img = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (img != null) {
      final bytes = await img.readAsBytes();
      setState(() {
        _seedImage = bytes;
        _seedMime = _detectMime(bytes, img.name);
      });
    }
  }

  Future<void> _generate() async {
    if (_promptCtrl.text.trim().isEmpty && (_seedImage == null || _seedImage!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Entrez un texte, choisissez une image, ou les deux.')));
      return;
    }
    setState(() => _isLoading = true);
    try {
      String finalPrompt = _promptCtrl.text.trim();
      if (_selectedStyles.isNotEmpty) {
        final stylesStr = _selectedStyles.join(', ');
        finalPrompt = finalPrompt.isEmpty ? 'Styles: $stylesStr' : '$finalPrompt | Styles: $stylesStr';
      }
      final generator = ref.read(aiGeneratorProvider);
      final bytes = await generator.generate(GenerationRequest(
        prompt: finalPrompt.isEmpty ? null : finalPrompt,
        seedImageBytes: _seedImage,
        seedImageMimeType: _seedMime,
      ));
      if (!mounted) return;
      context.goNamed('editor', extra: EditorArgs(imageBytes: bytes));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallify - Générer'),
        actions: [
          if (_privacyOptionsRequired)
            IconButton(
              tooltip: 'Options de confidentialité',
              icon: const Icon(Icons.privacy_tip_outlined),
              onPressed: () => ConsentService.instance.showPrivacyOptions(),
            ),
        ],
      ),
      bottomNavigationBar: _canRequestAds ? const AdBanner() : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _promptCtrl,
                  decoration: InputDecoration(
                    hintText: 'Ex: Paysage minimaliste en dégradé pastel, doux et apaisant',
                    prefixIcon: const Icon(Icons.edit_note_outlined),
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  minLines: 2,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (_, i) {
                      final s = _styles[i];
                      final selected = _selectedStyles.contains(s);
                      return FilterChip(
                        selected: selected,
                        label: Text(s),
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              _selectedStyles.add(s);
                            } else {
                              _selectedStyles.remove(s);
                            }
                          });
                        },
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemCount: _styles.length,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (_, i) {
                      final s = _suggestions[i];
                      return ActionChip(
                        label: Text(s),
                        onPressed: () {
                          setState(() {
                            _promptCtrl.text = s;
                          });
                        },
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemCount: _suggestions.length,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            width: double.infinity,
                            height: 200,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainer,
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            alignment: Alignment.center,
                            child: _seedImage == null
                                ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      Icon(Icons.add_photo_alternate_outlined, size: 48),
                                      SizedBox(height: 8),
                                      Text('Choisir une image (optionnel)')
                                    ],
                                  )
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.memory(_seedImage!, fit: BoxFit.cover, width: double.infinity, height: 200),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isLoading ? null : _pickImage,
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Image de départ'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isLoading
                                    ? null
                                    : () {
                                        setState(() {
                                          _seedImage = null;
                                          _seedMime = null;
                                        });
                                      },
                                icon: const Icon(Icons.clear_all),
                                label: const Text('Effacer'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _isLoading ? null : _generate,
                  icon: _isLoading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_isLoading ? 'Génération...' : 'Générer'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
