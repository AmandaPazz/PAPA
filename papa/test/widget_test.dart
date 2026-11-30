import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/container_dot.dart';

void main() {
  testWidgets('ContainerDot aparece na tela', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ContainerDot(color: Colors.red, size: 8)),
    );
    expect(find.byType(ContainerDot), findsOneWidget);
  });
}
