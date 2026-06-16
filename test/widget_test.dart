// test/widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:city_library/core/locale/locale_provider.dart';
import 'package:city_library/main.dart';
import 'package:city_library/core/theme/theme_provider.dart';
import 'package:city_library/providers/book_provider.dart';
import 'package:city_library/providers/room_provider.dart';
import 'package:city_library/providers/user_provider.dart';

void main() {
  testWidgets('CityLibraryApp renders', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ChangeNotifierProvider(create: (_) => UserProvider()),
          ChangeNotifierProvider(create: (_) => BookProvider()),
          ChangeNotifierProvider(create: (_) => RoomProvider()),
        ],
        child: const CityLibraryApp(),
      ),
    );

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
