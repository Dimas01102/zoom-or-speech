import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/tts_service.dart';

import '../../support/fakes.dart';

void main() {
  late FakeFlutterTts tts;
  late TtsService service;

  setUp(() {
    tts = FakeFlutterTts();
    service = TtsService(tts: tts);
  });

  test('meneruskan perintah ke mesin TTS', () async {
    await service.setLanguage('id-ID');
    await service.setSpeechRate(0.7);
    await service.speak('halo');
    await service.pause();
    await service.stop();
    expect(tts.calls, ['lang:id-ID', 'rate:0.7', 'speak:halo', 'pause', 'stop']);
  });

  test('dispose menghentikan suara', () async {
    await service.dispose();
    expect(tts.calls, ['stop']);
  });

  test('handler selesai dan mulai dipanggil', () {
    var done = 0, started = 0;
    service.onComplete = () => done++;
    service.onStart = () => started++;
    tts.completion!();
    tts.start!();
    tts.start!();
    expect((done, started), (1, 2));
  });

  test('handler tanpa callback tidak melempar', () {
    expect(() => tts.completion!(), returnsNormally);
    expect(() => tts.start!(), returnsNormally);
  });
}
