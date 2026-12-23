import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/legacy.dart';

import '../../../data/models/user_setting.dart';
import '../../../data/repositories/api_repository.dart';
import '../../auth/providers/auth_provider.dart';

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, UserSetting>((ref) {
  // Watch auth supaya controller dibuat ulang (dan load ulang) saat akun ganti.
  ref.watch(authStateProvider);
  final controller = SettingsController(ref.watch(apiRepositoryProvider));
  controller.load();
  return controller;
});

class SettingsController extends StateNotifier<UserSetting> {
  SettingsController(this._api) : super(UserSetting.defaultValue);

  final ApiRepository _api;

  bool _dimuat = false;
  // Pilihan pengguna yang dibuat saat load() masih berjalan tidak boleh
  // ditimpa oleh nilai lama dari server.
  bool _bahasaDiubah = false;
  bool _kecepatanDiubah = false;

  Future<void> load() async {
    try {
      final setting = await _api.fetchUserSetting();
      if (!mounted) return;
      state = UserSetting(
        bahasa: _bahasaDiubah ? state.bahasa : setting.bahasa,
        kecepatanSuara: _kecepatanDiubah ? state.kecepatanSuara : setting.kecepatanSuara,
      );
      _dimuat = true;
    } catch (e, st) {
      debugPrint('SettingsController.load error: $e\n$st');
    }
  }

  Future<void> setBahasa(String bahasa) async {
    _bahasaDiubah = true;
    state = state.copyWith(bahasa: bahasa);
    await _persist();
  }

  Future<void> setKecepatanSuara(double rate) async {
    _kecepatanDiubah = true;
    state = state.copyWith(kecepatanSuara: rate);
    await _persist();
  }

  Future<void> _persist() async {
    try {
      // Sebelum data server termuat, kirim hanya kolom yang diubah pengguna
      // supaya nilai default tidak menimpa pengaturan yang tersimpan.
      await _api.updateUserSetting(
        bahasa: _dimuat || _bahasaDiubah ? state.bahasa : null,
        kecepatanSuara: _dimuat || _kecepatanDiubah ? state.kecepatanSuara : null,
      );
    } catch (e, st) {
      debugPrint('SettingsController._persist error: $e\n$st');
    }
  }
}