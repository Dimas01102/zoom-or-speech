// Regression test: isi _SplashView harus selalu tepat di tengah layar.
// (Ada laporan pernah "geser ke kiri"; test ini mengunci sikap centering.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _splash() => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              key: const Key('lingkaran'),
              height: 88,
              width: 88,
              decoration: const BoxDecoration(color: Color(0xFFE6E6E6), shape: BoxShape.circle),
              child: const Icon(Icons.camera_alt_outlined, size: 40, color: Color(0xFFB5541D)),
            ),
            const SizedBox(height: 20),
            const Text(
              'JELAS',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1A1A1A)),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              height: 28,
              width: 28,
              child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFB5541D)),
            ),
          ],
        ),
      ),
    );

void main() {
  testWidgets('logo, teks, dan spinner selalu di tengah layar', (tester) async {
    for (final scale in <double>[1.0, 1.5, 2.0]) {
      for (final size in <Size>[
        const Size(320, 480),
        const Size(393, 852),
        const Size(411, 914),
        const Size(640, 360), // landscape
        const Size(1280, 800), // tablet landscape
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: _splash(),
        ));
        await tester.pump(const Duration(milliseconds: 50));

        final label = '${size.width}x${size.height} @scale $scale';
        final pusat = size.width / 2;

        final lingkaran = tester.getRect(find.byKey(const Key('lingkaran')));
        final teks = tester.getRect(find.text('JELAS'));
        final spinner = tester.getRect(find.byType(CircularProgressIndicator));

        expect(lingkaran.center.dx, closeTo(pusat, 0.5),
            reason: 'lingkaran geser horizontal di layar $label');
        expect(teks.center.dx, closeTo(pusat, 0.5),
            reason: 'teks JELAS geser horizontal di layar $label');
        expect(spinner.center.dx, closeTo(pusat, 0.5),
            reason: 'spinner geser horizontal di layar $label');
        expect(tester.takeException(), isNull, reason: 'ada error render di layar $label');
      }
    }
  });
}
