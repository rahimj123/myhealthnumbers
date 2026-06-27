import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myhealthnumbers/presentation/app.dart';

void main() {
  testWidgets('app launches to home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyHealthNumbersApp()));
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
