import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/config/app_config.dart';
import 'package:gida_app/core/config/config_error_screen.dart';

void main() {
  testWidgets('eksik değişken adlarını gösterir', (tester) async {
    await tester.pumpWidget(
      const ConfigErrorApp(
        issues: [ConfigIssue.missingSupabaseUrl, ConfigIssue.missingStadiaKey],
      ),
    );
    expect(find.text('Uygulama yapılandırması eksik'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
    expect(find.textContaining('STADIA_API_KEY'), findsOneWidget);
  });
}
