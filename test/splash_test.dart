import 'package:camlink/presentation/screens/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app({required bool ready}) => MaterialApp(
      home: SplashHost(
        ready: ready,
        child: const Scaffold(body: Center(child: Text('App content'))),
      ),
    );

void main() {
  testWidgets('holds the brand frame until the app is ready', (tester) async {
    await tester.pumpWidget(_app(ready: false));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('CamLink'), findsOneWidget);

    await tester.pumpWidget(_app(ready: true));
    await tester.pumpAndSettle();

    expect(find.text('CamLink'), findsNothing);
    expect(find.text('App content'), findsOneWidget);
  });

  testWidgets('reveals the app once ready', (tester) async {
    await tester.pumpWidget(_app(ready: true));
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();

    expect(find.text('CamLink'), findsNothing);
    expect(find.text('App content'), findsOneWidget);
  });

  testWidgets('reduced motion skips the choreography', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const SplashHost(
              ready: true,
              child: Scaffold(body: Center(child: Text('App content'))),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CamLink'), findsNothing);
    expect(find.text('App content'), findsOneWidget);
  });
}
