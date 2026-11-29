import 'package:flutter_test/flutter_test.dart';
import 'package:oro_mobile/main.dart';

void main() {
  testWidgets('la connexion exige une adresse et un mot de passe', (
    tester,
  ) async {
    await tester.pumpWidget(const OroApp());
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    expect(find.text('Saisissez une adresse e-mail valide.'), findsOneWidget);
    expect(find.text('Saisissez votre mot de passe.'), findsOneWidget);
  });
}
