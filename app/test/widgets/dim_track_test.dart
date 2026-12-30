import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/features/settings/sections/appearance_sections.dart';
import 'package:homedeck/ui/hd_tokens.dart';

void main() {
  testWidgets('Dim track: every segment is drawn 12 px tall, the filled ones in the accent colour', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(alignment: Alignment.topLeft, child: DimTrack(dim: 50, focused: true)),
        ),
      ),
    );

    final segments = find.descendant(of: find.byType(DimTrack), matching: find.byType(DecoratedBox));
    expect(segments, findsNWidgets(8));
    var filled = 0;
    for (final element in segments.evaluate()) {
      final box = element.renderObject! as RenderBox;
      expect(box.size.height, 12, reason: 'a 0 px segment is invisible on the TV');
      expect(box.size.width, greaterThan(60));
      final decoration = (element.widget as DecoratedBox).decoration as BoxDecoration;
      if (decoration.color == HdTokens.accent) filled++;
    }
    expect(filled, 5);
  });
}
