import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/settings/providers/settings_provider.dart';
import 'package:mobile/features/tutorial/providers/konten_provider.dart';

import '../../support/fake_api_client.dart';
import '../../support/fakes.dart';

void main() {
  late FakeApiClient client;
  late FakeTutorialTranslator translator;

  ProviderContainer make({String bahasa = 'id'}) {
    final repo = ApiRepository(client: client);
    final c = ProviderContainer(overrides: [
      authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
      apiRepositoryProvider.overrideWithValue(repo),
      settingsControllerProvider.overrideWith((ref) {
        final controller = SettingsController(repo);
        if (bahasa != 'id') controller.setBahasa(bahasa); // state berubah sinkron
        return controller;
      }),
      tutorialTranslatorProvider.overrideWithValue(translator),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    client = FakeApiClient();
    translator = FakeTutorialTranslator();
    client.responses['GET konten'] = [
      {'id_konten': 1, 'judul': 'Satu', 'deskripsi': 'Deskripsi satu', 'video': 'v'},
      {
        'id_konten': 2,
        'judul': 'Dua',
        'deskripsi': 'Deskripsi dua',
        'video': 'v',
        'judul_en': 'Two',
        'deskripsi_en': 'Description two',
      },
    ];
  });

  test('kontenListProvider memuat daftar', () async {
    final list = await make().read(kontenListProvider.future);
    expect(list.map((e) => e.judul), ['Satu', 'Dua']);
  });

  test('bahasa Indonesia memakai teks asli tanpa menerjemahkan', () async {
    final k = await make().read(localizedKontenProvider(2).future);
    expect(k.judul, 'Dua');
    expect(translator.calls, 0);
  });

  test('bahasa Inggris memakai terjemahan server bila lengkap', () async {
    final k = await make(bahasa: 'en').read(localizedKontenProvider(2).future);
    expect(k.judul, 'Two');
    expect(k.deskripsi, 'Description two');
    expect(translator.calls, 0);
  });

  test('bahasa Inggris tanpa terjemahan server memakai penerjemah perangkat', () async {
    final k = await make(bahasa: 'en').read(localizedKontenProvider(1).future);
    expect(k.judul, 'EN Satu');
    expect(translator.calls, 1);
  });

  test('id tidak ditemukan menjadi error', () async {
    await expectLater(make().read(localizedKontenProvider(99).future), throwsA(isA<StateError>()));
  });
}
