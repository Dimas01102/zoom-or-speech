import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/api_client.dart';
import 'package:mobile/features/settings/providers/settings_provider.dart';

import '../../support/fake_api_client.dart';

void main() {
  late FakeApiClient client;
  late SettingsController controller;

  setUp(() {
    client = FakeApiClient();
    controller = SettingsController(ApiRepository(client: client));
  });

  test('state awal adalah default', () {
    expect(controller.state.bahasa, UserSetting.defaultValue.bahasa);
    expect(controller.state.kecepatanSuara, UserSetting.defaultValue.kecepatanSuara);
  });

  test('load menerapkan pengaturan dari server', () async {
    client.responses['GET user-setting'] = {'bahasa': 'en', 'kecepatan_suara': 0.9};
    await controller.load();
    expect(controller.state.bahasa, 'en');
    expect(controller.state.kecepatanSuara, 0.9);
  });

  test('load gagal mempertahankan default', () async {
    client.error = ApiException(500, 'x');
    await controller.load();
    expect(controller.state.bahasa, 'id');
  });

  test('setBahasa mengubah state dan menyimpan ke server', () async {
    await controller.setBahasa('en');
    expect(controller.state.bahasa, 'en');
    final c = client.calls.single;
    expect((c.method, c.path), ('PUT', 'user-setting'));
    expect(c.body, {'bahasa': 'en', 'kecepatan_suara': 0.5});
  });

  test('setKecepatanSuara mengubah state dan menyimpan ke server', () async {
    await controller.setKecepatanSuara(0.8);
    expect(controller.state.kecepatanSuara, 0.8);
    expect(client.calls.single.body, {'bahasa': 'id', 'kecepatan_suara': 0.8});
  });

  test('gagal menyimpan tidak melempar dan state tetap berubah', () async {
    client.error = ApiException(500, 'x');
    await controller.setBahasa('en');
    expect(controller.state.bahasa, 'en');
  });
}
