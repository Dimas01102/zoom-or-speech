import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/konten.dart';
import '../../../data/repositories/api_repository.dart';
import '../../../data/services/tutorial_translator.dart';
import '../../auth/providers/auth_provider.dart';
import '../../settings/providers/settings_provider.dart';

/// Daftar konten tutorial dari API. Fetch ulang saat akun ganti.
final kontenListProvider = FutureProvider<List<Konten>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(apiRepositoryProvider).fetchKonten();
});

final tutorialTranslatorProvider = Provider<TutorialTranslator>((ref) {
  final translator = TutorialTranslator();
  ref.onDispose(translator.dispose);
  return translator;
});

/// Konten sesuai bahasa di Pengaturan. Bahasa Indonesia = teks asli.
/// Bahasa Inggris = terjemahan dari server bila ada, jika tidak diterjemahkan
/// di perangkat. Selama menerjemahkan, tampilan memakai teks asli.
final localizedKontenProvider = FutureProvider.family<Konten, int>((ref, id) async {
  final lang = ref.watch(settingsControllerProvider.select((s) => s.bahasa));
  final list = await ref.watch(kontenListProvider.future);
  final konten = list.firstWhere((e) => e.id == id);
  if (lang != 'en') return konten;

  final hasServerEn =
      (konten.judulEn?.trim().isNotEmpty ?? false) && (konten.deskripsiEn?.trim().isNotEmpty ?? false);
  if (hasServerEn) return konten.forLang('en');
  return ref.watch(tutorialTranslatorProvider).toEnglish(konten);
});