import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/cache/cache_provider.dart';
import 'package:buddy_up_flutter/core/cache/cache_service.dart';
import 'package:buddy_up_flutter/data/repositories/analytics_repository.dart';
import 'package:buddy_up_flutter/features/analytics/providers/analytics_provider.dart';

class _FakeRepo implements AnalyticsRepository {
  _FakeRepo({this.fail = false});
  bool fail;
  int summaryCalls = 0;

  @override
  Future<dynamic> getSummary({String? period}) async {
    summaryCalls++;
    if (fail) {
      throw DioException(
        requestOptions: RequestOptions(path: '/analytics/summary/'),
        type: DioExceptionType.connectionError,
      );
    }
    return {
      'data': {
        'activity': {
          'count': 3,
          'total_distance_km': 12.5,
          'total_duration_seconds': 3600,
          'total_calories_burned': 300,
          'total_steps': 9000,
          'by_type': [],
          'recent': [],
          'records': {},
          'trends': {},
          'goals': {},
        },
      },
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tmpDir;
  late CacheService cache;

  setUp(() async {
    // AuthNotifier reads secure storage on init; stub it (empty = signed
    // out, which the cache keys treat as the 'anon' bucket).
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    tmpDir = await Directory.systemTemp.createTemp('analytics_cache_test');
    cache = CacheService(tmpDir.path);
  });

  tearDown(() async {
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  });

  ProviderContainer containerWith(_FakeRepo repo) {
    return ProviderContainer(
      overrides: [
        analyticsRepositoryProvider.overrideWithValue(repo),
        cacheServiceProvider.overrideWith((ref) async => cache),
      ],
    );
  }

  test('successful load persists summary; offline load serves it', () async {
    final online = containerWith(_FakeRepo());
    addTearDown(online.dispose);
    await online.read(analyticsSummaryProvider.notifier).load(period: 'all');
    final onlineState = online.read(analyticsSummaryProvider);
    expect(onlineState.summary, isNotNull);
    expect(onlineState.summary!.activity.totalDistanceKm, 12.5);
    expect(onlineState.fromCache, isFalse);

    // Fresh container (cold start) sharing the same on-disk cache, now
    // with a repository that always fails as if offline.
    final offline = containerWith(_FakeRepo(fail: true));
    addTearDown(offline.dispose);
    await offline.read(analyticsSummaryProvider.notifier).load(period: 'all');
    final offlineState = offline.read(analyticsSummaryProvider);
    expect(offlineState.fromCache, isTrue);
    expect(offlineState.summary, isNotNull);
    expect(offlineState.summary!.activity.totalDistanceKm, 12.5);
    expect(offlineState.error, isNull);
  });
}
