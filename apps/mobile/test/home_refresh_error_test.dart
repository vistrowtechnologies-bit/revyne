import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/home/dashboard.dart';
import 'package:revyne_app/features/home/home_screen.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final testClient = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

void main() {
  testWidgets('pull-to-refresh does not throw when the stats load fails', (t) async {
    var loads = 0;
    t.view.physicalSize = const Size(400 * 2, 900 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      retry: (_, _) => null, // Riverpod would otherwise retry the failed load with a back-off
      overrides: [
        supabaseProvider.overrideWithValue(testClient),
        notificationsProvider.overrideWith((ref) async => <AppNotification>[]),
        myPhotoUrlProvider.overrideWith((ref) async => null),
        myBusinessProvider.overrideWith((ref) async => null),
        dashboardStatsProvider.overrideWith((ref) async {
          loads++;
          if (loads > 1) throw Exception('offline');
          return const DashboardStats();
        }),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(loads, 1);

    var done = false;
    final refresh = t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show().then((_) => done = true);
    for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 300));
    }
    await refresh;
    expect(done, isTrue);

    expect(loads, 2, reason: 'the stats were reloaded and failed');
    expect(t.takeException(), isNull);
  });
}
