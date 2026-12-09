import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abyss_chat/main.dart';

void main() {
  testWidgets('AbyssApp smoke test builds root MaterialApp', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: AbyssApp()));
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
