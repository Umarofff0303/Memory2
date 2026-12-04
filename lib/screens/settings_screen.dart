import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/gemini_api_service.dart';
import '../services/gemini_key_storage.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.apiService});

  final GeminiApiService? apiService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyController = TextEditingController();
  GeminiRequestController? _testController;
  bool _initialized = false;
  bool _userEdited = false;
  bool _obscure = true;
  bool _saving = false;
  bool _testing = false;
  String? _error;
  String? _statusMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = StudyStoreProvider.of(context);
    if (!_initialized && !_userEdited) {
      final loaded = store.geminiApiKey ?? '';
      if (loaded.isNotEmpty || !store.isLoading) {
        _keyController.text = loaded;
        _initialized = true;
      }
    }
  }

  @override
  void dispose() {
    _testController?.cancel();
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = normalizeApiKey(_keyController.text);
    if (key.isEmpty) {
      setState(() {
        _error = 'Gemini API key maydonini to‘ldiring.';
        _statusMessage = null;
      });
      return;
    }
    _keyController.text = key;
    setState(() {
      _saving = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      await StudyStoreProvider.of(context).setGeminiApiKey(key);
      if (mounted) {
        setState(() {
          _statusMessage = 'Gemini API kaliti saqlandi.';
        });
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

  Future<void> _testKey() async {
    final key = normalizeApiKey(_keyController.text);
    if (key.isEmpty) {
      setState(() {
        _error = 'Tekshirish uchun avval Gemini API key kiriting.';
        _statusMessage = null;
      });
      return;
    }
    _keyController.text = key;
    _testController?.cancel();
    final request = GeminiRequestController();
    _testController = request;
    setState(() {
      _testing = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      final api = widget.apiService ?? GeminiApiService();
      final model = await api.testApiKey(key, controller: request);
      if (!mounted) return;
      final store = StudyStoreProvider.of(context);
      await store.setGeminiApiKey(key);
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Kalit ishlayapti va saqlandi ($model).';
      });
    } on GeminiRequestCancelled {
      // Ignore cancelled checks when navigating away.
    } on GeminiApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Kalitni tekshirib bo‘lmadi.');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _remove() async {
    setState(() {
      _saving = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      await StudyStoreProvider.of(context).setGeminiApiKey(null);
      _keyController.clear();
      _userEdited = true;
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
    final busy = _saving || _testing;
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
            enabled: !busy,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            onChanged: (_) => _userEdited = true,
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
              maxLines: 4,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ],
          if (_statusMessage != null) ...<Widget>[
            const SizedBox(height: 10),
            AppText(
              _statusMessage!,
              maxLines: 3,
              style: const TextStyle(
                color: Color(0xFF4ADE80),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppButton(
            label: _saving ? 'Saving…' : 'Save key',
            icon: Icons.lock_rounded,
            onPressed: busy ? null : _save,
          ),
          const SizedBox(height: 8),
          AppButton(
            label: _testing ? 'Testing…' : 'Test key',
            icon: Icons.verified_user_rounded,
            outlined: true,
            onPressed: busy ? null : _testKey,
          ),
          if (hasKey) ...<Widget>[
            const SizedBox(height: 8),
            AppButton(
              label: 'Remove saved key',
              icon: Icons.delete_outline_rounded,
              outlined: true,
              onPressed: busy ? null : _remove,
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
