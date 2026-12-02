import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyController = TextEditingController();
  bool _initialized = false;
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _keyController.text = StudyStoreProvider.of(context).geminiApiKey ?? '';
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      setState(() => _error = 'Gemini API key maydonini to‘ldiring.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await StudyStoreProvider.of(context).setGeminiApiKey(key);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Gemini key saqlandi.', maxLines: 1)),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Gemini key’ni saqlab bo‘lmadi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _saving = true);
    try {
      await StudyStoreProvider.of(context).setGeminiApiKey(null);
      _keyController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: AppText('Gemini key o‘chirildi.', maxLines: 1)),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Gemini key’ni o‘chirib bo‘lmadi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyKeyPage() async {
    await Clipboard.setData(
      const ClipboardData(text: 'https://aistudio.google.com/apikey'),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                AppText('Google AI Studio linki nusxalandi.', maxLines: 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final hasKey = store.geminiApiKey?.isNotEmpty ?? false;
    return AppScaffold(
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          const AppText('Gemini API key',
              maxLines: 1,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const AppText(
            'Kalitni Google AI Studio’dan oling. AI chat va yodlash gaplari shu kalitdan foydalanadi.',
            maxLines: 4,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _keyController,
            enabled: !_saving,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: InputDecoration(
              labelText: 'Paste Gemini API key',
              hintText: 'AIza…',
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show key' : 'Hide key',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded),
              ),
            ),
          ),
          if (_error != null || store.keyStorageError != null) ...<Widget>[
            const SizedBox(height: 10),
            AppText(
              _error ?? 'Xavfsiz key storage’ni ochib bo‘lmadi.',
              maxLines: 3,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ],
          const SizedBox(height: 12),
          AppButton(
            label: _saving ? 'Saving…' : 'Save key',
            icon: Icons.lock_rounded,
            onPressed: _saving ? null : _save,
          ),
          if (hasKey) ...<Widget>[
            const SizedBox(height: 8),
            AppButton(
              label: 'Remove saved key',
              icon: Icons.delete_outline_rounded,
              outlined: true,
              onPressed: _saving ? null : _remove,
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _copyKeyPage,
            icon: const Icon(Icons.content_copy_rounded),
            label: const AppText('Copy Google AI Studio link', maxLines: 1),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
          const SizedBox(height: 20),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppText('How the key is used',
                      maxLines: 1,
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 8),
                  AppText(
                    'Key Android secure storage’da saqlanadi va AI so‘rovlari Gemini’ga yuboriladi. Har bir foydalanuvchi o‘z kalitini kiritadi; kalit APK ichiga yozilmagan.',
                    maxLines: 5,
                    style: TextStyle(color: AppColors.muted),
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
