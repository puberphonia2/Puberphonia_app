import 'package:flutter_test/flutter_test.dart';
import 'package:puberphonia_voice_app/main.dart';
import 'package:puberphonia_voice_app/services/firebase_service.dart';

void main() {
  testWidgets('PuberphoniaApp initial verification screen smoke test', (WidgetTester tester) async {
    const testResult = FirebaseInitResult(
      isSuccess: false,
      appName: 'Unknown',
      projectId: 'puberphonia-fae17',
      errorMessage: 'Initialization deferred for test runner',
    );

    // Build app with failed/deferred initialization result to render ConnectionVerificationScreen safely without native Firebase calls
    await tester.pumpWidget(const PuberphoniaApp(firebaseResult: testResult));
    await tester.pumpAndSettle();

    // Verify application title & connection status message exist
    expect(find.text('Puberphonia Voice Therapy'), findsWidgets);
    expect(find.text('Firebase Initialization Failed'), findsOneWidget);
  });
}
