// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:farm_drone/main.dart';
import 'package:farm_drone/drone_controller.dart';

// Este arquivo era o teste "de exemplo" que o próprio Flutter cria em todo
// projeto novo (o antigo "contador" que soma 1 a cada toque). Ele testava um
// app que não existe mais, então nem compilava. Trocamos por um teste simples
// de verdade: só confere se a tela inicial (de conexão) abre sem quebrar.
void main() {
  testWidgets('App abre na tela de conexao sem quebrar', (tester) async {
    await tester.pumpWidget(DroneApp(drone: DroneController()));
    await tester.pump();

    expect(find.text('F.A.R.M'), findsOneWidget);
  });
}
