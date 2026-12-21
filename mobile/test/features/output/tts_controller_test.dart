import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/tts_service.dart';
import 'package:mobile/features/output/providers/tts_provider.dart';

import '../../support/fakes.dart';

void main() {
  late FakeFlutterTts tts;
  late TtsController controller;

  setUp(() {
    tts = FakeFlutterTts();
    controller = TtsController(TtsService(tts: tts));
  });

  test('state awal dan kecepatan awal dikirim ke mesin', () {
    expect(controller.state.isSpeaking, isFalse);
    expect(controller.state.speechRate, 0.5);
    expect(tts.calls, contains('rate:0.5'));
  });

  test('TtsPlaybackState.copyWith', () {
    const s = TtsPlaybackState();
    expect(s.copyWith(isSpeaking: true).isSpeaking, isTrue);
    expect(s.copyWith(speechRate: 0.9).speechRate, 0.9);
    expect(s.copyWith().speechRate, 0.5);
  });

  test('play menyetel bahasa terdeteksi lalu bicara', () async {
    await controller.play('The cat is on the table and it is happy');
    expect(controller.state.isSpeaking, isTrue);
    expect(
      tts.calls,
      containsAllInOrder([
        'lang:en-US',
        'speak:The cat is on the table and it is happy',
      ]),
    );
  });

  test('play merapatkan spasi dan tab berulang', () async {
    await controller.play('a  \t b');
    expect(tts.calls.last, 'speak:a b');
  });

  test('bahasa yang sama tidak disetel ulang', () async {
    const t = 'The cat is on the table and it is happy';
    await controller.play(t);
    await controller.play(t);
    expect(tts.calls.where((c) => c == 'lang:en-US'), hasLength(1));
  });

  test('teks tak terdeteksi memakai bahasa pilihan pengguna', () async {
    await controller.setLanguageFromBahasa('en');
    tts.calls.clear();
    await controller.play('apel jeruk mangga');
    // bahasa dasar sudah aktif, jadi tidak ada setLanguage tambahan
    expect(tts.calls.where((c) => c.startsWith('lang:')), isEmpty);
    expect(tts.calls.last, 'speak:apel jeruk mangga');
  });

  test('setLanguageFromBahasa memetakan id dan en', () async {
    await controller.setLanguageFromBahasa('en');
    await controller.setLanguageFromBahasa('id');
    expect(tts.calls.where((c) => c.startsWith('lang:')), [
      'lang:en-US',
      'lang:id-ID',
    ]);
  });

  test('selesai berbicara mengembalikan isSpeaking ke false', () async {
    await controller.play('halo');
    expect(controller.state.isSpeaking, isTrue);
    tts.completion!();
    expect(controller.state.isSpeaking, isFalse);
  });

  test('stop menghentikan mesin dan mengubah state', () async {
    await controller.play('halo');
    await controller.stop();
    expect(controller.state.isSpeaking, isFalse);
    expect(tts.calls.last, 'stop');
  });

  test('setSpeechRate mengubah state dan mesin', () async {
    await controller.setSpeechRate(0.8);
    expect(controller.state.speechRate, 0.8);
    expect(tts.calls.last, 'rate:0.8');
  });

  test('setSpeechRateAndApply saat diam hanya mengubah kecepatan', () async {
    tts.calls.clear();
    await controller.setSpeechRateAndApply(0.9);
    expect(controller.state.speechRate, 0.9);
    expect(tts.calls, ['rate:0.9']);
  });

  test('setSpeechRateAndApply saat bicara mengulang dari awal', () async {
    await controller.play('halo dunia');
    tts.calls.clear();
    await controller.setSpeechRateAndApply(0.3);
    expect(
      tts.calls,
      containsAllInOrder(['rate:0.3', 'stop', 'speak:halo dunia']),
    );
    expect(controller.state.speechRate, 0.3);
  });

  test(
    'mesin tidak pernah mulai: dicoba ulang lalu isSpeaking false',
    () async {
      tts.startOnSpeak = false;
      await controller.play('halo');
      await controller.replay('halo');
      expect(
        tts.calls.where((c) => c == 'speak:halo').length,
        greaterThanOrEqualTo(3),
      );
      expect(controller.state.isSpeaking, isFalse);
    },
  );

  test('kalimat campuran berganti bahasa di antara potongan', () async {
    tts.calls.clear();
    await controller.play('Saya suka main game online di rumah.');
    expect(
      tts.calls,
      containsAllInOrder(['lang:id-ID', 'speak:Saya suka main']),
    );
    expect(controller.state.isSpeaking, isTrue);

    tts.completion!();
    await Future<void>.delayed(Duration.zero);
    expect(tts.calls, containsAllInOrder(['lang:en-US', 'speak:game online']));
    expect(controller.state.isSpeaking, isTrue);

    tts.completion!();
    await Future<void>.delayed(Duration.zero);
    expect(tts.calls, containsAllInOrder(['lang:id-ID', 'speak:di rumah.']));
    expect(controller.state.isSpeaking, isTrue);

    tts.completion!();
    expect(controller.state.isSpeaking, isFalse);
  });
}
