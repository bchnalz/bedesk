import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/piksel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget page(Widget child) => MaterialApp(
        home: Scaffold(
          // The title bar around the buttons also drags the window.
          body: GestureDetector(
            onTap: () {},
            onPanStart: (_) {},
            child: Center(child: child),
          ),
        ),
      );

  testWidgets('a selected button returns to its resting position',
      (tester) async {
    var selected = false;
    await tester.pumpWidget(page(StatefulBuilder(
      builder: (_, setState) => TombolPiksel(
        label: 'Beranda',
        terpilih: selected,
        onTap: () => setState(() => selected = true),
      ),
    )));
    final text = find.text('Beranda');
    final rest = tester.getTopLeft(text);
    final restColor = tester.widget<Text>(text).style!.color;

    // Down and up within one frame, the fastest possible click.
    await tester.tap(text);
    await tester.pump();
    expect(selected, isTrue);
    expect(tester.getTopLeft(text).dy, greaterThan(rest.dy));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(text).dy, greaterThan(rest.dy));

    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(text), rest);
    expect(tester.widget<Text>(text).style!.color, isNot(restColor));
  });

  testWidgets('a held button stays down until released', (tester) async {
    await tester
        .pumpWidget(page(TombolPiksel(label: 'Beranda', onTap: () {})));
    final text = find.text('Beranda');
    final rest = tester.getTopLeft(text);
    final press = await tester.startGesture(tester.getCenter(text));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(text).dy, greaterThan(rest.dy));
    await press.up();
    await tester.pump();
    expect(tester.getTopLeft(text), rest);
  });

  testWidgets('stock buttons show the same press, disabled ones do not',
      (tester) async {
    Widget button(String label, VoidCallback? onPressed) => ElevatedButton(
        style: ElevatedButton.styleFrom(
            backgroundBuilder: TekanPiksel.tombol),
        onPressed: onPressed,
        child: Text(label));
    await tester.pumpWidget(page(Column(
        children: [button('Ubah', () {}), button('Mati', null)])));
    for (final (label, moves) in [('Ubah', true), ('Mati', false)]) {
      final text = find.text(label);
      final rest = tester.getTopLeft(text);
      await tester.tap(text);
      await tester.pump();
      expect(tester.getTopLeft(text).dy > rest.dy, moves);
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getTopLeft(text), rest);
    }
  });

  testWidgets('a button removed while pressed leaves no timer behind',
      (tester) async {
    await tester
        .pumpWidget(page(TombolPiksel(label: 'Beranda', onTap: () {})));
    await tester.tap(find.text('Beranda'));
    await tester.pump();
    await tester.pumpWidget(page(const SizedBox()));
  });
}
