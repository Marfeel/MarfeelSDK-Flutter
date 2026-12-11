import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marfeel_sdk/marfeel_sdk.dart';
import 'package:marfeel_sdk/src/method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  Object? Function(MethodCall)? responder;

  setUp(() {
    calls = [];
    responder = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MarfeelSdkChannel.channel, (call) async {
      calls.add(call);
      return responder?.call(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MarfeelSdkChannel.channel, null);
  });

  Map<String, Object?> newsletterMap() => {
        'id': 'daily',
        'name': 'Daily',
        'slug': 'daily',
        'description': 'Every morning',
        'image': 'https://example.com/daily.png',
        'tags': ['news', 'morning'],
        'schedule': {
          'type': 'DAILY',
          'timezoneId': 3,
          'slots': [
            {'hour': 5, 'minute': 30}
          ],
        },
        'timezone': 'Europe/Madrid',
        'brand': 'Main',
        'category': 'News',
        'subscribersOnly': true,
        'state': 'subscribed',
      };

  PlatformException newsletterError(String message, [int? status]) =>
      PlatformException(
          code: 'NEWSLETTER_ERROR', message: message, details: status);

  group('getNewsletters', () {
    test('calls the channel with no arguments and reads every field', () async {
      responder = (_) => [newsletterMap()];

      final list = await Newsletters.getNewsletters();

      expect(calls.last.method, 'newsletters.getNewsletters');
      expect(calls.last.arguments, isNull);
      expect(list, hasLength(1));
      final n = list.first;
      expect(n.id, 'daily');
      expect(n.name, 'Daily');
      expect(n.slug, 'daily');
      expect(n.description, 'Every morning');
      expect(n.image, 'https://example.com/daily.png');
      expect(n.tags, ['news', 'morning']);
      expect(n.timezone, 'Europe/Madrid');
      expect(n.brand, 'Main');
      expect(n.category, 'News');
      expect(n.subscribersOnly, isTrue);
      expect(n.state, NewsletterState.subscribed);
    });

    test('gives the schedule as nested string-keyed maps', () async {
      responder = (_) => [newsletterMap()];

      final schedule = (await Newsletters.getNewsletters()).first.schedule!;

      expect(schedule, isA<Map<String, dynamic>>());
      expect(schedule['type'], 'DAILY');
      expect(schedule['timezoneId'], 3);
      final slot = (schedule['slots'] as List).first;
      expect(slot, isA<Map<String, dynamic>>());
      expect(slot['hour'], 5);
      expect(slot['minute'], 30);
    });

    test('a whole number that arrives as a double is an int', () async {
      responder = (_) => [
            {
              'id': 'daily',
              'name': 'Daily',
              'schedule': {
                'slots': [
                  {'hour': 5.0, 'minute': 30.5}
                ],
              },
            }
          ];

      final schedule = (await Newsletters.getNewsletters()).first.schedule!;
      final slot = (schedule['slots'] as List).first as Map<String, dynamic>;

      expect(slot['hour'], isA<int>());
      expect(slot['hour'], 5);
      expect(slot['minute'], 30.5);
    });

    test('a newsletter with only id and name gets the defaults', () async {
      responder = (_) => [
            {'id': 'weekly', 'name': 'Weekly'}
          ];

      final n = (await Newsletters.getNewsletters()).first;

      expect(n.slug, isNull);
      expect(n.description, isNull);
      expect(n.image, isNull);
      expect(n.tags, isEmpty);
      expect(n.schedule, isNull);
      expect(n.timezone, isNull);
      expect(n.brand, isNull);
      expect(n.category, isNull);
      expect(n.subscribersOnly, isFalse);
      expect(n.state, isNull);
    });

    test('a null answer is an empty list', () async {
      responder = (_) => null;
      expect(await Newsletters.getNewsletters(), isEmpty);
    });

    test('a server error throws NewsletterException with its status',
        () async {
      responder = (_) => throw newsletterError('contact lists are off', 403);

      expect(
        Newsletters.getNewsletters,
        throwsA(isA<NewsletterException>()
            .having((e) => e.status, 'status', 403)
            .having((e) => e.message, 'message', 'contact lists are off')),
      );
    });

    test('a timeout throws NewsletterException with no status', () async {
      responder = (_) => throw newsletterError('timeout');

      expect(
        Newsletters.getNewsletters,
        throwsA(isA<NewsletterException>()
            .having((e) => e.status, 'status', isNull)
            .having((e) => e.message, 'message', 'timeout')),
      );
    });

    test('another PlatformException is not changed', () async {
      responder =
          (_) => throw PlatformException(code: 'ERROR', message: 'boom');

      expect(
        Newsletters.getNewsletters,
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'ERROR')),
      );
    });
  });

  group('getSampleEdition', () {
    test('sends the id and returns the HTML', () async {
      responder = (_) => '<html><body>Hi</body></html>';

      final html = await Newsletters.getSampleEdition('daily id');

      expect(calls.last.method, 'newsletters.getSampleEdition');
      expect(calls.last.arguments, {'id': 'daily id'});
      expect(html, '<html><body>Hi</body></html>');
    });

    test('no sample throws NewsletterException with status 404', () async {
      responder = (_) => throw newsletterError('sample not found', 404);

      expect(
        () => Newsletters.getSampleEdition('daily'),
        throwsA(isA<NewsletterException>()
            .having((e) => e.status, 'status', 404)
            .having((e) => e.message, 'message', 'sample not found')),
      );
    });
  });

  group('subscribe', () {
    test('sends ids, email and consents, and reads the results', () async {
      responder = (_) => [
            {'id': 'daily', 'status': 'accepted'},
            {'id': 'ghost', 'status': 'not_found'},
          ];

      final results = await Newsletters.subscribe(
        ['daily', 'ghost'],
        'reader@example.com',
        consents: const [
          NewsletterConsent(id: 'newsletter-terms', versionId: 'placement-1'),
        ],
      );

      expect(calls.last.method, 'newsletters.subscribe');
      expect(calls.last.arguments, {
        'newsletterIds': ['daily', 'ghost'],
        'email': 'reader@example.com',
        'consents': [
          {'id': 'newsletter-terms', 'versionId': 'placement-1'},
        ],
      });
      expect(results, hasLength(2));
      expect(results[0].id, 'daily');
      expect(results[0].status, NewsletterSubscribeStatus.accepted);
      expect(results[1].id, 'ghost');
      expect(results[1].status, NewsletterSubscribeStatus.notFound);
    });

    test('without consents sends an empty list', () async {
      responder = (_) => [];

      await Newsletters.subscribe(['daily'], 'reader@example.com');

      expect((calls.last.arguments as Map)['consents'], isEmpty);
    });

    test('too many attempts throws NewsletterException with status 429',
        () async {
      responder =
          (_) => throw newsletterError('too many subscribe requests', 429);

      expect(
        () => Newsletters.subscribe(['daily'], 'reader@example.com'),
        throwsA(isA<NewsletterException>()
            .having((e) => e.status, 'status', 429)
            .having(
                (e) => e.message, 'message', 'too many subscribe requests')),
      );
    });
  });
}
