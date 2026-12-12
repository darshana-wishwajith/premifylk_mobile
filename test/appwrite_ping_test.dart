import 'package:appwrite/appwrite.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:premify_lk/core/config.dart';
import 'package:premify_lk/core/theme/app_theme.dart';
import 'package:premify_lk/core/theme/tokens.dart';
import 'package:premify_lk/data/backend.dart';
import 'package:premify_lk/widgets/appwrite_ping.dart';

class FakeClient implements Client {
  FakeClient(this.reply);
  final Future<String> Function() reply;
  @override
  Future<String> ping() => reply();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget _app(Client client) => ProviderScope(
      overrides: [clientProvider.overrideWithValue(client)],
      child: MaterialApp(theme: buildTheme(PremifyColors.light), home: const Scaffold(body: SingleChildScrollView(child: AppwritePing()))),
    );

void main() {
  test('defaults point at the Premify LK project', () {
    expect(Env.endpoint, 'https://sgp.cloud.appwrite.io/v1');
    expect(Env.project, '692b1aec002a2d833dd1');
    expect(Env.projectName, 'Premify LK');
  });

  testWidgets('ping shows success', (t) async {
    await t.pumpWidget(_app(FakeClient(() async => 'Pong')));
    expect(find.text('Send a ping'), findsOneWidget);
    await t.tap(find.text('Send a ping'));
    await t.pumpAndSettle();
    expect(find.textContaining('Connected in'), findsOneWidget);
    expect(find.textContaining('Pong'), findsOneWidget);
  });

  testWidgets('ping shows the error', (t) async {
    await t.pumpWidget(_app(FakeClient(() async => throw AppwriteException('Project not found', 404, 'project_not_found'))));
    await t.tap(find.text('Send a ping'));
    await t.pumpAndSettle();
    expect(find.textContaining('Connected in'), findsNothing);
    expect(find.text('Send a ping'), findsOneWidget);
  });
}
