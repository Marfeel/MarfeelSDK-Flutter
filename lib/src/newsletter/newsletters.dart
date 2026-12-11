import 'package:flutter/services.dart';

import '../method_channel.dart';
import 'models.dart';

/// The newsletters of the site: list them, read a sample edition and subscribe
/// the reader. It gives the same answers as the web `newsletter` SDK and the
/// native `Newsletters` modules (Android 1.20.0, iOS 2.20.0).
///
/// Each call has a limit of 3 seconds and throws a [NewsletterException] when
/// it fails: with the HTTP status when the server answered, without it for a
/// timeout, a network error or an SDK that is not initialized. Catch it and
/// keep the screen usable without the newsletter block. An error of the
/// channel itself (a platform with no plugin, for example) is not changed.
class Newsletters {
  Newsletters._();

  static const _channel = MarfeelSdkChannel.channel;

  /// The code of the `PlatformException` that both native plugins send for a
  /// newsletter failure. Its `details` is the HTTP status, or `null`.
  static const _errorCode = 'NEWSLETTER_ERROR';

  /// The newsletters that the site lists on its subscription page.
  ///
  /// Each one has a `state` only when the SDK already has the master id of the
  /// reader: it was initialized with `enableCdp: true`, the reader did not
  /// refuse consent, and a resolve ended. The call does not wait for it.
  static Future<List<Newsletter>> getNewsletters() async {
    final result = await _call<List<dynamic>>('newsletters.getNewsletters');
    return (result ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map(Newsletter.fromMap)
        .toList();
  }

  /// The HTML of the latest sent edition of a listed newsletter. Throws a
  /// [NewsletterException] with status 404 when the newsletter is not listed
  /// or has no sent edition.
  static Future<String> getSampleEdition(String id) async {
    final result =
        await _call<String>('newsletters.getSampleEdition', {'id': id});
    return result ?? '';
  }

  /// Subscribes [email] to the newsletters, with the consents that the reader
  /// accepted (10 at most).
  ///
  /// The result has one answer for each newsletter. `accepted` does not confirm
  /// that the reader is subscribed: call [getNewsletters] again. Throws a
  /// [NewsletterException] with status 429 after too many attempts.
  static Future<List<NewsletterSubscribeResult>> subscribe(
    List<String> newsletterIds,
    String email, {
    List<NewsletterConsent> consents = const [],
  }) async {
    final result = await _call<List<dynamic>>('newsletters.subscribe', {
      'newsletterIds': newsletterIds,
      'email': email,
      'consents': consents.map((consent) => consent.toMap()).toList(),
    });
    return (result ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map(NewsletterSubscribeResult.fromMap)
        .toList();
  }

  static Future<T?> _call<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      if (e.code == _errorCode) {
        final status = e.details;
        throw NewsletterException(status is int ? status : null, e.message ?? '');
      }
      rethrow;
    }
  }
}
