import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/piksel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a selected button returns to its resting position',
      (tester) async {
    var selected = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (_, setState) => TombolPiksel(
              label: 'Beranda',
              terpilih: selected,
              onTap: () => setState(() => selected = true),
            ),
          ),
        ),
      ),
    ));
    final text = find.text('Beranda');
    final rest = tester.getTopLeft(text);
    final restColor = tester.widget<Text>(text).style!.color;

    final press = await tester.startGesture(tester.getCenter(text));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(text).dy, greaterThan(rest.dy));

    await press.up();
    await tester.pumpAndSettle();
    expect(selected, isTrue);
    expect(tester.getTopLeft(text), rest);
    expect(tester.widget<Text>(text).style!.color, isNot(restColor));
  });
}
