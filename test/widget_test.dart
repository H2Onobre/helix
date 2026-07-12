import 'package:flutter_test/flutter_test.dart';
// NOTA: lib/main.dart ainda não existe neste pacote (ver
// doc/AUDITORIA_PROJETO.md). Este teste foi atualizado para o novo nome
// do pacote (helix) e do widget raiz esperado (HelixApp), mas continuará
// falhando até que lib/main.dart seja restaurado/criado.
import 'package:helix/main.dart';

void main() {
  testWidgets('HELIX smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HelixApp());
    expect(find.text('HELIX'), findsWidgets);
  });
}
