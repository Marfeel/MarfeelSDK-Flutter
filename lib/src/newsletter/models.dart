/// A newsletter that the site lists on its subscription page.
class Newsletter {
  final String id;
  final String name;
  final String? slug;
  final String? description;
  final String? image;
  final List<String> tags;

  /// The schedule as stored. The hour and minute of each slot are in [timezone].
  /// A whole number is an `int`.
  final Map<String, dynamic>? schedule;

  /// IANA zone of the schedule.
  final String? timezone;
  final String? brand;
  final String? category;

  /// Display data only: Marfeel does not restrict who subscribes, so your app
  /// (or your server) decides whom its form lets subscribe.
  final bool subscribersOnly;

  /// [NewsletterState.subscribed] or [NewsletterState.notSubscribed]. It is
  /// `null` when the SDK has no master id for the reader yet: the CDP is off,
  /// the reader refused consent, or no resolve ended.
  final String? state;

  const Newsletter({
    required this.id,
    required this.name,
    this.slug,
    this.description,
    this.image,
    this.tags = const [],
    this.schedule,
    this.timezone,
    this.brand,
    this.category,
    this.subscribersOnly = false,
    this.state,
  });

  factory Newsletter.fromMap(Map<dynamic, dynamic> map) {
    return Newsletter(
      id: map['id'] as String,
      name: map['name'] as String? ?? '',
      slug: map['slug'] as String?,
      description: map['description'] as String?,
      image: map['image'] as String?,
      tags: (map['tags'] as List<dynamic>?)?.whereType<String>().toList() ??
          const [],
      schedule: _plainMap(map['schedule']),
      timezone: map['timezone'] as String?,
      brand: map['brand'] as String?,
      category: map['category'] as String?,
      subscribersOnly: map['subscribersOnly'] as bool? ?? false,
      state: map['state'] as String?,
    );
  }

  /// The channel gives `Map<Object?, Object?>` at every level.
  static Map<String, dynamic>? _plainMap(dynamic value) {
    if (value is! Map) return null;
    return value.map((key, item) => MapEntry(key.toString(), _plain(item)));
  }

  static dynamic _plain(dynamic value) {
    if (value is Map) return _plainMap(value);
    if (value is List) return value.map(_plain).toList();
    // Android gives a whole number as an int also when the server wrote 5.0; iOS gives a
    // double. Make them equal, so that `as int` works on both.
    if (value is double && value.isFinite && value == value.truncateToDouble()) {
      return value.toInt();
    }
    return value;
  }
}

/// The values of [Newsletter.state].
class NewsletterState {
  NewsletterState._();

  static const String subscribed = 'subscribed';
  static const String notSubscribed = 'not_subscribed';
}

/// A publisher consent that the reader accepted with the subscription.
class NewsletterConsent {
  /// The Consent ID (lookup key).
  final String id;

  /// The placement that the reader saw.
  final String versionId;

  const NewsletterConsent({required this.id, required this.versionId});

  Map<String, dynamic> toMap() => {'id': id, 'versionId': versionId};
}

/// The answer for one newsletter of a subscribe call. [status] is
/// [NewsletterSubscribeStatus.accepted] or [NewsletterSubscribeStatus.notFound].
/// `accepted` does not confirm that the reader is subscribed: call
/// `Newsletters.getNewsletters` again to read the state.
class NewsletterSubscribeResult {
  final String id;
  final String status;

  const NewsletterSubscribeResult({required this.id, required this.status});

  factory NewsletterSubscribeResult.fromMap(Map<dynamic, dynamic> map) {
    return NewsletterSubscribeResult(
      id: map['id'] as String,
      status: map['status'] as String? ?? '',
    );
  }
}

/// The values of [NewsletterSubscribeResult.status].
class NewsletterSubscribeStatus {
  NewsletterSubscribeStatus._();

  static const String accepted = 'accepted';
  static const String notFound = 'not_found';
}

/// The failure of a newsletter call.
///
/// [status] is the HTTP status of the answer (400, 403, 404, 429, 503, ...).
/// It is `null` when there was no answer: the 3 second timeout (message
/// `timeout`), a network error, an answer that cannot be read, or an SDK that
/// is not initialized. [message] is the error text of the server, or
/// `HTTP <status>` when the server gave none.
class NewsletterException implements Exception {
  final int? status;
  final String message;

  const NewsletterException(this.status, this.message);

  @override
  String toString() => 'NewsletterException(status: $status, message: $message)';
}
