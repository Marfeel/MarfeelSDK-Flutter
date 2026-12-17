# Marfeel SDK for Flutter

Flutter plugin for the [Marfeel Compass](https://www.marfeel.com) analytics SDK. Provides page tracking, scroll depth, multimedia events, conversions, and user engagement metrics on both Android and iOS.

## Platform requirements

| Platform | Minimum version |
|----------|----------------|
| Android  | API 23 (6.0)   |
| iOS      | 15.0           |
| Flutter  | 3.22.0         |
| Dart     | 3.4.0          |

## Installation

```yaml
dependencies:
  marfeel_sdk: ^0.3.0
```

### Android setup

Add the Marfeel Maven repository to your app's `android/build.gradle`:

```gradle
allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url "https://maven.mrf.io/" }
    }
}
```

In a Kotlin file (`android/build.gradle.kts`), the line is `maven { url = uri("https://maven.mrf.io/") }`. If your app declares its repositories in `android/settings.gradle` (`dependencyResolutionManagement`), add the line there.

If your app has `https://repositories.mrf.io/nexus/repository/mvn-marfeel-public/` from an earlier version of this guide, replace it with the URL above. The earlier repository will stop being public, and it does not have the version of the native SDK that this plugin needs.

### iOS setup

The native iOS SDK is no longer published to the CocoaPods trunk (its last version there is 2.19.1). Add its git tag to the target of your app in `ios/Podfile`, so CocoaPods can install the version this plugin needs:

```ruby
pod 'MarfeelSDK-iOS', :git => 'https://github.com/Marfeel/MarfeelSDK-iOS.git', :tag => '2.21.0'
```

If your `Podfile.lock` has an earlier version, run `pod update MarfeelSDK-iOS` in the `ios` folder. The tag must be the version of `MarfeelSDK-iOS` that the installed plugin needs: change it when you update the plugin.

`MarfeelSDK-iOS` declares iOS 11.0, and Xcode versions that accept only 15.0 or later refuse to build it. If your build fails for that reason, raise the target of the pods in the `post_install` block of your `ios/Podfile` (Flutter projects already have one: add the inner loop to it):

```ruby
post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      if config.build_settings[IPHONEOS_DEPLOYMENT_TARGET].to_f < 15.0
        config.build_settings[IPHONEOS_DEPLOYMENT_TARGET] = 15.0
      end
    end
  end
end
```

## Quick start

```dart
import 'package:marfeel_sdk/marfeel_sdk.dart';

// Initialize the SDK
CompassTracking.initialize('YOUR_ACCOUNT_ID');
CompassTracking.setConsent(true);
CompassTracking.setLandingPage('https://yoursite.com/');

// Track a screen
CompassTracking.trackScreen('home');
```

## Usage

### Page and screen tracking

```dart
// Track a web page by URL
CompassTracking.trackNewPage('https://yoursite.com/article/123');

// Track a named screen
CompassTracking.trackScreen('profile');

// Stop tracking the current page
CompassTracking.stopTracking();
```

### Scroll tracking

Wrap your scrollable content with `CompassScrollView` to automatically track scroll depth:

```dart
CompassScrollView(
  child: Column(
    children: [
      // Your content here
    ],
  ),
)
```

You can also report scroll percentage manually:

```dart
CompassTracking.updateScrollPercentage(75);
```

### Conversions

```dart
CompassTracking.trackConversion('signup');

// With options
CompassTracking.trackConversion(
  'purchase',
  options: ConversionOptions(
    initiator: 'checkout_button',
    id: 'order_123',
    value: '29.99',
    scope: ConversionScope.session,
    meta: {'currency': 'EUR'},
  ),
);
```

### User identity and segmentation

```dart
// Set user identity
CompassTracking.setSiteUserId('user_456');
CompassTracking.setUserType(UserType.logged);

// Get the Marfeel-assigned user ID
final userId = await CompassTracking.getUserId();

// User segments
CompassTracking.addUserSegment('premium');
CompassTracking.setUserSegments(['premium', 'newsletter']);
CompassTracking.removeUserSegment('newsletter');
CompassTracking.clearUserSegments();
```

### Custom variables and metrics

```dart
// Page-scoped
CompassTracking.setPageVar('category', 'technology');
CompassTracking.setPageMetric('wordCount', 1200);

// Session-scoped
CompassTracking.setSessionVar('theme', 'dark');

// User-scoped
CompassTracking.setUserVar('preferredLanguage', 'en');
```

### RFV metrics

```dart
final rfv = await CompassTracking.getRFV();
if (rfv != null) {
  print('RFV: ${rfv.rfv}, R: ${rfv.r}, F: ${rfv.f}, V: ${rfv.v}');
}
```

### Customer Data Platform (CDP)

The CDP assigns a stable visitor `master_id`, carries read-only RFV + cohorts,
lets you push segments, mirrors the Server Segments / Server Properties the CDP
computes for the visitor, exposes server-authoritative meters (e.g. metered
paywalls) and records publisher consents. It is strictly fail-open: a CDP
outage never breaks tracking.

The identity subsystem is gated behind **two** conditions — both must hold or
every identity call no-ops and no network request is made:

1. CDP is enabled for your site in Marfeel.
2. Personalization consent (`CompassTracking.setConsent(true)`).

```dart
CompassTracking.initialize('YOUR_ACCOUNT_ID');
CompassTracking.setConsent(true);
```

The SDK reads the site setting by itself, there is nothing to pass at
`initialize`:

- On the first launch the CDP is off until the answer arrives, then it turns on
  in the same session.
- On later launches the SDK starts with the answer stored on the device.
- The SDK asks for the setting again at most every 30 minutes.
- When the setting turns off, the CDP stops at the next app start.

Migration from 0.2.x: `initialize` has no `enableCdp` parameter. Delete it from
your call.

#### Identity

```dart
// Link a known identifier to the current visitor. Completes once the link
// round-trip finishes; throws ArgumentError on an empty type or value.
await Cdp.setIdentity(CdpIdentityTypes.registeredUserId, 'user_456',
    isDeterministic: true);

// Emails and phones are hashed on the device before they leave
final digest = await Cdp.hashEmail(' Foo@Bar.com ');   // trim + lower-case, SHA-256 hex
await Cdp.setIdentity(CdpIdentityTypes.emailSha256, digest);
await Cdp.setIdentity(CdpIdentityTypes.phoneSha256, await Cdp.hashPhone('+34600111222'));

// Unlink one identity, or every identity of a type
await Cdp.deleteIdentity(CdpIdentityTypes.emailSha256, value: digest);
await Cdp.deleteIdentity(CdpIdentityTypes.registeredUserId);

// Read the resolved identity
final masterId = await Cdp.getMasterId();
final profile = await Cdp.getUserProfile(); // masterId, rfv, cohorts, identityFresh
```

`CdpIdentityTypes` lists the accepted types: the `stable` ones identify a
registered user and are kept permanently, the `deviceBound` ones are anonymous
and age out 180 days after the last write.

#### Sign-out

```dart
// Forget the current user on the device (new user id, session, user vars,
// segments, CDP identity and caches) and reset the identity server-side.
// Keeps the CMP consent. Never throws; completes within ~5 s.
await CompassTracking.resetUser();
```

#### Segments and Server Segments / Properties

```dart
// Device-owned CDP segments (separate from the legacy CompassTracking.*UserSegment APIs)
Cdp.addCdpSegment('sports_fan');
Cdp.setCdpSegments(['sports_fan', 'subscriber']);
Cdp.removeCdpSegment('sports_fan');
Cdp.clearCdpSegments();
final segments = await Cdp.getCdpSegments();

// Segments and properties the CDP asserts for this visitor
final serverSegments = await Cdp.listServerSegments();     // known right now
final resolvedSegments = await Cdp.getServerSegments();    // after an identity resolve
final serverProperties = await Cdp.listServerProperties();
final resolvedProperties = await Cdp.getServerProperties();

// What a beacon carries: Server Segments first, then device-owned ones,
// deduplicated and trimmed to 100; Server Properties under device-owned vars.
final useg = await CompassTracking.getUserSegments();
final uvar = await CompassTracking.getUserVars();
```

Server Segments cannot be claimed through `CompassTracking.setUserSegments`;
use `addUserSegment` to take ownership of one. When the union exceeds 100
segments the user var `mrf_tooManySegments` is set to `"true"`.

#### Publisher consents

Publisher consents (a privacy policy, a newsletter opt-in) are unrelated to the
CMP consent set through `setConsent`. They only require that CDP is enabled
for your site.

```dart
final record = await Cdp.trackConsent(CdpConsent(
  consentId: 'privacy_policy',
  versionId: '3',
  status: CdpConsentStatus.accepted,
  metadata: {'source': 'settings'},
  email: 'foo@bar.com', // optional; hashed on the device
));
// null on failure or when CDP is disabled; an anonymous decision is
// remembered on the device and replayed once a master_id exists.

final definition = await Cdp.getConsent(CdpConsentRef(consentId: 'privacy_policy'));
if (definition?.acceptMethod == CdpConsentAcceptMethod.formSubmit) {
  // show no checkbox — submitting the form is the consent
}
if (definition?.showPolicy == CdpConsentShowPolicy.ifNotAccepted &&
    await Cdp.hasConsent(CdpConsentQuery(consentId: 'privacy_policy'))) {
  // already accepted — skip the prompt
}
```

#### Meters

```dart
final meters = await Cdp.getMeterSnapshot();   // refresh + return all meters
final meter = await Cdp.getMeter('paywall');   // cached read of one meter
final all = await Cdp.listMeters();            // cached read of all meters

try {
  final updated = await Cdp.incrementMeter('paywall');
  print('count: ${updated?.count} / ${updated?.threshold}');
} on MeterNotFoundError catch (e) {
  print('Meter "${e.meterName}" is not configured for this site');
}
```

> The CDP segment APIs (`addCdpSegment`, `setCdpSegments`, …) are **separate**
> from the legacy `CompassTracking.addUserSegment` / `setUserSegments` family,
> which remain unchanged. `cdpDoIdentityLink`, `getCdpData` and
> `getCdpMasterId` are deprecated aliases of `setIdentity`, `getUserProfile`
> and `getMasterId`.

### Newsletters

List the newsletters of your site, show a sample edition and subscribe the reader. The answers are the same as in the web SDK.

```dart
try {
  // id, name, slug, description, image, brand, category, subscribersOnly, tags, schedule, timezone, state
  final newsletters = await Newsletters.getNewsletters();

  // The HTML of the latest sent edition. Show it in a WebView with JavaScript turned off
  final html = await Newsletters.getSampleEdition(newsletters.first.id);

  // Subscribe the reader. The consents are optional (10 at most)
  final results = await Newsletters.subscribe(
    [newsletters.first.id],
    'reader@example.com',
    consents: [NewsletterConsent(id: 'newsletter-terms', versionId: '<placement-id>')],
  );
  // One answer for each newsletter: accepted or not_found
} on NewsletterException catch (e) {
  print('status ${e.status}: ${e.message}');
}
```

- `state` is `subscribed` or `not_subscribed`. It is there only when the SDK already has the reader's Master ID: CDP must be enabled for your site, and your app must track a page or a screen first. The SDK does not wait for it.
- `subscribersOnly` is display data only. `subscribe` does not check membership: for newsletters reserved to members, subscribe from your server.
- `accepted` does not confirm that the reader is subscribed: call `getNewsletters` again.
- Each call has a limit of 3 seconds. A failed call throws a `NewsletterException` with the HTTP `status` (`400`, `403`, `404`, `429`, `503`) and a `message`. `status` is `null` for a timeout (message `timeout`), a network error, or an SDK that is not initialized.
- Unsubscribing is not in the SDK: use the subscribe and unsubscribe API from your server.

### Multimedia tracking

```dart
// Initialize a multimedia item
MultimediaTracking.initializeItem(
  id: 'video_1',
  provider: 'youtube',
  providerId: 'dQw4w9WgXcQ',
  type: MultimediaType.video,
  metadata: MultimediaMetadata(
    title: 'My Video',
    duration: 212,
  ),
);

// Track playback events
MultimediaTracking.registerEvent(
  id: 'video_1',
  event: MultimediaEvent.play,
  eventTime: 0,
);

MultimediaTracking.registerEvent(
  id: 'video_1',
  event: MultimediaEvent.pause,
  eventTime: 45,
);
```

Available multimedia events: `play`, `pause`, `end`, `updateCurrentTime`, `adPlay`, `mute`, `unmute`, `fullScreen`, `backScreen`, `enterViewport`, `leaveViewport`.

### Experiences and experiments

`Experiences.fetchExperiences()` returns the experiences that apply to the current page. Experiments are evaluated on the device: losing variants are dropped, and each returned experience says whether it belongs to an experiment through `experimentation`.

```dart
final experiences = await Experiences.fetchExperiences();

for (final experience in experiences) {
  if (experience.experimentation?.isControl ?? false) {
    // Control arm: keep your own module instead of rendering the experience.
    renderOwnModule();
  } else {
    renderExperience(experience);
  }
  // Track both arms so the experiment can compare them.
  Experiences.trackEligible(experience: experience, links: links);
}
```

`experimentation` is `null` when the experience is not part of an experiment. Otherwise it is an `Experimentation` with `isControl` and `name`, the test version sent with the tracking events. Since 0.2.3 the control arm is included in the list, so check `isControl` before rendering.

## Example app

See the [example](example/) directory for a complete sample app demonstrating all SDK features.

## License

MIT - see [LICENSE](LICENSE) for details.
