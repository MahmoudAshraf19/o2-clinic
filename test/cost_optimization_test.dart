import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/core/services/cache/ttl_request_cache.dart';

void main() {
  setUp(() {
    TtlRequestCache.instance.clearAll();
    TtlRequestCache.instance.cacheHits = 0;
    TtlRequestCache.instance.cacheMisses = 0;
    TtlRequestCache.instance.deduplicatedInFlight = 0;
  });

  group('TtlRequestCache — Cost & Stampede Protection', () {
    test('deduplicates 50 simultaneous in-flight requests into 1 backend fetch', () async {
      int fetchCount = 0;

      final results = await Future.wait(
        List.generate(
          50,
          (_) => TtlRequestCache.instance.getOrFetch<String>(
            key: 'doctors:all',
            ttl: const Duration(minutes: 5),
            fetcher: () async {
              fetchCount += 1;
              await Future<void>.delayed(const Duration(milliseconds: 30));
              return 'payload';
            },
          ),
        ),
      );

      expect(fetchCount, 1);
      expect(results.every((r) => r == 'payload'), isTrue);
      expect(TtlRequestCache.instance.deduplicatedInFlight, 49);
    });

    test('serves subsequent requests from cache until TTL expires', () async {
      int fetchCount = 0;

      final first = await TtlRequestCache.instance.getOrFetch<int>(
        key: 'catalog:test',
        ttl: const Duration(milliseconds: 80),
        fetcher: () async => ++fetchCount,
      );
      final second = await TtlRequestCache.instance.getOrFetch<int>(
        key: 'catalog:test',
        ttl: const Duration(milliseconds: 80),
        fetcher: () async => ++fetchCount,
      );

      expect(first, 1);
      expect(second, 1);
      expect(fetchCount, 1);
      expect(TtlRequestCache.instance.cacheHits, 1);

      await Future<void>.delayed(const Duration(milliseconds: 100));

      final third = await TtlRequestCache.instance.getOrFetch<int>(
        key: 'catalog:test',
        ttl: const Duration(milliseconds: 80),
        fetcher: () async => ++fetchCount,
      );
      expect(third, 2);
      expect(fetchCount, 2);
    });

    test('invalidate clears cached key immediately', () async {
      int fetchCount = 0;

      await TtlRequestCache.instance.getOrFetch<int>(
        key: 'catalog:inv',
        ttl: const Duration(minutes: 5),
        fetcher: () async => ++fetchCount,
      );

      TtlRequestCache.instance.invalidate('catalog:inv');

      final after = await TtlRequestCache.instance.getOrFetch<int>(
        key: 'catalog:inv',
        ttl: const Duration(minutes: 5),
        fetcher: () async => ++fetchCount,
      );
      expect(after, 2);
    });
  });
}
