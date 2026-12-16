import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/localization/app_strings.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/features/settings/providers/settings_provider.dart';

import '../support/fake_api_client.dart';

void main() {
  const id = AppStrings('id');
  const en = AppStrings('en');

  test('nama aplikasi sama di semua bahasa', () {
    expect(id.appName, 'JELAS');
    expect(en.appName, 'JELAS');
  });

  test('teks Indonesia dan Inggris berbeda untuk label umum', () {
    expect(id.cancel, 'Batal');
    expect(en.cancel, 'Cancel');
    expect(id.logout, 'Keluar');
    expect(en.logout, 'Log Out');
    expect(id.settingsTitle, 'Pengaturan');
    expect(en.settingsTitle, 'Settings');
  });

  test('bahasa tidak dikenal jatuh ke Indonesia', () {
    expect(const AppStrings('fr').cancel, 'Batal');
  });

  test('deleteConfirmBody memuat jumlah', () {
    expect(id.deleteConfirmBody(3), contains('3'));
    expect(en.deleteConfirmBody(3), contains('3'));
    expect(id.deleteConfirmBody(3), isNot(en.deleteConfirmBody(3)));
  });

  test('provider mengikuti bahasa di pengaturan', () async {
    final repo = ApiRepository(client: FakeApiClient());
    final controller = SettingsController(repo);
    final c = ProviderContainer(overrides: [
      settingsControllerProvider.overrideWith((ref) => controller),
    ]);
    addTearDown(c.dispose);

    expect(c.read(appStringsProvider).lang, 'id');
    await controller.setBahasa('en');
    expect(c.read(appStringsProvider).lang, 'en');
    expect(c.read(appStringsProvider).cancel, 'Cancel');
  });
}
