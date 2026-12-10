import Flutter
import UIKit
import MarfeelSDK_iOS

public class MarfeelSdkPlugin: NSObject, FlutterPlugin {
    private var experienceCache: [String: Experience] = [:]
    private let cacheLock = NSLock()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "com.marfeel.sdk/compass", binaryMessenger: registrar.messenger())
        let instance = MarfeelSdkPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]

        switch call.method {
        case "initialize":
            let accountId = args?["accountId"] as? String ?? ""
            let accountIdInt = Int(accountId) ?? 0
            let enableCdp = args?["enableCdp"] as? Bool ?? false
            if let pageTechnology = args?["pageTechnology"] as? Int {
                CompassTracker.initialize(accountId: accountIdInt, pageTechnology: pageTechnology, enableCdp: enableCdp)
            } else {
                CompassTracker.initialize(accountId: accountIdInt, enableCdp: enableCdp)
            }
            result(nil)

        case "trackNewPage":
            let url = args?["url"] as? String ?? ""
            let rs = args?["rs"] as? String
            guard let pageUrl = URL(string: url) else {
                result(nil)
                return
            }
            CompassTracker.shared.trackNewPage(url: pageUrl, scrollView: nil, rs: rs)
            result(nil)

        case "trackScreen":
            let screen = args?["screen"] as? String ?? ""
            let rs = args?["rs"] as? String
            CompassTracker.shared.trackScreen(name: screen, scrollView: nil, rs: rs)
            result(nil)

        case "stopTracking":
            CompassTracker.shared.stopTracking()
            result(nil)

        case "setLandingPage":
            let landingPage = args?["landingPage"] as? String ?? ""
            CompassTracker.shared.setLandingPage(landingPage)
            result(nil)

        case "setSiteUserId":
            let userId = args?["userId"] as? String ?? ""
            CompassTracker.shared.setSiteUserId(userId)
            result(nil)

        case "getUserId":
            let userId = CompassTracker.shared.getUserId()
            result(userId)

        case "getSessionId":
            let sessionId = CompassTracker.shared.getSessionId()
            result(sessionId)

        case "getUserSegments":
            result(CompassTracker.shared.getUserSegments())

        case "getUserSegmentsAsync":
            CompassTracker.shared.getUserSegments { segments in
                DispatchQueue.main.async { result(segments) }
            }

        case "getUserVars":
            result(CompassTracker.shared.getUserVars())

        case "getUserVarsAsync":
            CompassTracker.shared.getUserVars { vars in
                DispatchQueue.main.async { result(vars) }
            }

        case "resetUser":
            CompassTracker.shared.resetUser {
                DispatchQueue.main.async { result(nil) }
            }

        case "setUserType":
            let userType = args?["userType"] as? Int ?? 0
            let type: UserType
            switch userType {
            case 0, 1: type = .anonymous
            case 2: type = .logged
            case 3: type = .paid
            default: type = .custom(userType)
            }
            CompassTracker.shared.setUserType(type)
            result(nil)

        case "getRFV":
            CompassTracker.shared.getRFV { rfv in
                if let rfv = rfv {
                    let json: [String: Any] = [
                        "rfv": rfv.rfv,
                        "r": rfv.r,
                        "f": rfv.f,
                        "v": rfv.v
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: json),
                       let jsonString = String(data: data, encoding: .utf8) {
                        result(jsonString)
                    } else {
                        result(nil)
                    }
                } else {
                    result(nil)
                }
            }

        case "setPageVar":
            let name = args?["name"] as? String ?? ""
            let value = args?["value"] as? String ?? ""
            CompassTracker.shared.setPageVar(name: name, value: value)
            result(nil)

        case "setPageMetric":
            let name = args?["name"] as? String ?? ""
            let value = args?["value"] as? Int ?? 0
            CompassTracker.shared.setPageMetric(name: name, value: value)
            result(nil)

        case "setSessionVar":
            let name = args?["name"] as? String ?? ""
            let value = args?["value"] as? String ?? ""
            CompassTracker.shared.setSessionVar(name: name, value: value)
            result(nil)

        case "setUserVar":
            let name = args?["name"] as? String ?? ""
            let value = args?["value"] as? String ?? ""
            CompassTracker.shared.setUserVar(name: name, value: value)
            result(nil)

        case "addUserSegment":
            let segment = args?["segment"] as? String ?? ""
            CompassTracker.shared.addUserSegment(segment)
            result(nil)

        case "setUserSegments":
            let segments = args?["segments"] as? [String] ?? []
            CompassTracker.shared.setUserSegments(segments)
            result(nil)

        case "removeUserSegment":
            let segment = args?["segment"] as? String ?? ""
            CompassTracker.shared.removeUserSegment(segment)
            result(nil)

        case "clearUserSegments":
            CompassTracker.shared.clearUserSegments()
            result(nil)

        case "trackConversion":
            let conversion = args?["conversion"] as? String ?? ""
            let initiator = args?["initiator"] as? String
            let id = args?["id"] as? String
            let value = args?["value"] as? String
            let meta = args?["meta"] as? [String: String]
            let scope = args?["scope"] as? String

            let conversionScope: ConversionScope?
            switch scope {
            case "user": conversionScope = .user
            case "session": conversionScope = .session
            case "page": conversionScope = .page
            default: conversionScope = nil
            }

            CompassTracker.shared.setPageVar(name: "ios-trackConversion", value: "\(conversion):\(id ?? "")")

            if initiator == nil && id == nil && value == nil && meta == nil && conversionScope == nil {
                CompassTracker.shared.trackConversion(conversion: conversion)
            } else {
                let options = ConversionOptions(
                    initiator: initiator,
                    id: id,
                    value: value,
                    meta: meta,
                    scope: conversionScope
                )
                CompassTracker.shared.trackConversion(conversion: conversion, options: options)
            }
            result(nil)

        case "setConsent":
            let hasConsent = args?["hasConsent"] as? Bool ?? false
            CompassTracker.shared.setConsent(hasConsent)
            result(nil)

        case "updateScrollPercentage":
            let percentage = args?["percentage"] as? Int ?? 0
            CompassTracker.shared.updateScrollPercentage(Float(percentage))
            result(nil)

        case "initializeMultimediaItem":
            let id = args?["id"] as? String ?? ""
            let provider = args?["provider"] as? String ?? ""
            let providerId = args?["providerId"] as? String ?? ""
            let type = args?["type"] as? String ?? "video"
            let metadataStr = args?["metadata"] as? String ?? "{}"

            let mediaType: MarfeelSDK_iOS.`Type` = type == "audio" ? .AUDIO : .VIDEO

            var multimediaMetadata = MultimediaMetadata()
            if let data = metadataStr.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                multimediaMetadata = MultimediaMetadata(
                    isLive: json["isLive"] as? Bool ?? false,
                    title: json["title"] as? String,
                    description: json["description"] as? String,
                    url: (json["url"] as? String).flatMap { URL(string: $0) },
                    thumbnail: (json["thumbnail"] as? String).flatMap { URL(string: $0) },
                    authors: json["authors"] as? String,
                    publishTime: (json["publishTime"] as? Int64).flatMap { Date(timeIntervalSince1970: TimeInterval($0) / 1000) },
                    duration: json["duration"] as? Int
                )
            }

            CompassTrackerMultimedia.shared.initializeItem(
                id: id,
                provider: provider,
                providerId: providerId,
                type: mediaType,
                metadata: multimediaMetadata
            )
            result(nil)

        case "registerMultimediaEvent":
            let id = args?["id"] as? String ?? ""
            let event = args?["event"] as? String ?? ""
            let eventTime = args?["eventTime"] as? Int ?? 0

            let mediaEvent: Event
            switch event {
            case "play": mediaEvent = .PLAY
            case "pause": mediaEvent = .PAUSE
            case "end": mediaEvent = .END
            case "updateCurrentTime": mediaEvent = .UPDATE_CURRENT_TIME
            case "adPlay": mediaEvent = .AD_PLAY
            case "mute": mediaEvent = .MUTE
            case "unmute": mediaEvent = .UNMUTE
            case "fullscreen": mediaEvent = .FULL_SCREEN
            case "backscreen": mediaEvent = .BACK_SCREEN
            case "enterViewport": mediaEvent = .ENTER_VIEWPORT
            case "leaveViewport": mediaEvent = .LEAVE_VIEWPORT
            default:
                result(FlutterError(code: "INVALID_EVENT", message: "Unknown event: \(event)", details: nil))
                return
            }

            CompassTrackerMultimedia.shared.registerEvent(id: id, event: mediaEvent, eventTime: eventTime)
            result(nil)

        case "recirculation.trackEligible":
            let name = args?["name"] as? String ?? ""
            let links = parseLinks(args?["links"])
            Recirculation.shared.trackEligible(name: name, links: links)
            result(nil)

        case "recirculation.trackImpression":
            let name = args?["name"] as? String ?? ""
            let links = parseLinks(args?["links"])
            Recirculation.shared.trackImpression(name: name, links: links)
            result(nil)

        case "recirculation.trackImpressionLink":
            let name = args?["name"] as? String ?? ""
            let link = parseLink(args?["link"])
            Recirculation.shared.trackImpression(name: name, link: link)
            result(nil)

        case "recirculation.trackClick":
            let name = args?["name"] as? String ?? ""
            let link = parseLink(args?["link"])
            Recirculation.shared.trackClick(name: name, link: link)
            result(nil)

        case "experiences.addTargeting":
            let key = args?["key"] as? String ?? ""
            let value = args?["value"] as? String ?? ""
            Experiences.shared.addTargeting(key: key, value: value)
            result(nil)

        case "experiences.fetch":
            let filterByType = (args?["filterByType"] as? String).flatMap { ExperienceType(rawValue: $0) }
            let filterByFamily = (args?["filterByFamily"] as? String).flatMap { ExperienceFamily(rawValue: $0) }
            let resolve = args?["resolve"] as? Bool ?? false
            let url = args?["url"] as? String
            Experiences.shared.fetchExperiences(
                filterByType: filterByType,
                filterByFamily: filterByFamily,
                resolve: resolve,
                url: url
            ) { [weak self] experiences in
                guard let self = self else {
                    result([])
                    return
                }
                self.cacheLock.lock()
                self.experienceCache.removeAll()
                for exp in experiences {
                    self.experienceCache[exp.id] = exp
                }
                self.cacheLock.unlock()
                let payload = experiences.map { Self.encodeExperience($0) }
                result(payload)
            }

        case "experiences.trackEligible":
            let id = args?["experienceId"] as? String ?? ""
            let name = args?["experienceName"] as? String ?? ""
            let links = parseLinks(args?["links"])
            if let exp = lookupExperience(id: id) {
                Experiences.shared.trackEligible(experience: exp, links: links)
            } else {
                Recirculation.shared.trackEligible(name: name, links: links)
            }
            result(nil)

        case "experiences.trackImpression":
            let id = args?["experienceId"] as? String ?? ""
            let name = args?["experienceName"] as? String ?? ""
            let links = parseLinks(args?["links"])
            if let exp = lookupExperience(id: id) {
                Experiences.shared.trackImpression(experience: exp, links: links)
            } else {
                Recirculation.shared.trackImpression(name: name, links: links)
            }
            result(nil)

        case "experiences.trackImpressionLink":
            let id = args?["experienceId"] as? String ?? ""
            let name = args?["experienceName"] as? String ?? ""
            let link = parseLink(args?["link"])
            if let exp = lookupExperience(id: id) {
                Experiences.shared.trackImpression(experience: exp, link: link)
            } else {
                Recirculation.shared.trackImpression(name: name, link: link)
            }
            result(nil)

        case "experiences.trackClick":
            let id = args?["experienceId"] as? String ?? ""
            let name = args?["experienceName"] as? String ?? ""
            let link = parseLink(args?["link"])
            if let exp = lookupExperience(id: id) {
                Experiences.shared.trackClick(experience: exp, link: link)
            } else {
                Recirculation.shared.trackClick(name: name, link: link)
            }
            result(nil)

        case "experiences.trackClose":
            let id = args?["experienceId"] as? String ?? ""
            if let exp = lookupExperience(id: id) {
                Experiences.shared.trackClose(experience: exp)
            }
            result(nil)

        case "experiences.resolve":
            let id = args?["experienceId"] as? String ?? ""
            guard let exp = lookupExperience(id: id) else {
                result(nil)
                return
            }
            exp.resolve { content in
                result(content)
            }

        case "experiences.clearFrequencyCaps":
            Experiences.shared.clearFrequencyCaps()
            result(nil)

        case "experiences.getFrequencyCapCounts":
            let id = args?["experienceId"] as? String ?? ""
            result(Experiences.shared.getFrequencyCapCounts(experienceId: id))

        case "experiences.getFrequencyCapConfig":
            result(Experiences.shared.getFrequencyCapConfig())

        case "experiences.clearReadEditorials":
            Experiences.shared.clearReadEditorials()
            result(nil)

        case "experiences.getReadEditorials":
            result(Experiences.shared.getReadEditorials())

        case "experiences.getExperimentAssignments":
            result(Experiences.shared.getExperimentAssignments())

        case "experiences.setExperimentAssignment":
            let groupId = args?["groupId"] as? String ?? ""
            let variantId = args?["variantId"] as? String ?? ""
            Experiences.shared.setExperimentAssignment(groupId: groupId, variantId: variantId)
            result(nil)

        case "experiences.clearExperimentAssignments":
            Experiences.shared.clearExperimentAssignments()
            result(nil)

        case "cdp.setIdentity":
            let type = args?["type"] as? String ?? ""
            let value = args?["value"] as? String ?? ""
            let isDeterministic = args?["isDeterministic"] as? Bool ?? false
            guard !type.isEmpty, !value.isEmpty else {
                result(FlutterError(code: "CDP_INVALID_ARGUMENT", message: "Cdp.setIdentity: type and value are required", details: nil))
                return
            }
            Cdp.shared.setIdentity(type: type, value: value, isDeterministic: isDeterministic) {
                DispatchQueue.main.async { result(nil) }
            }

        case "cdp.deleteIdentity":
            let type = args?["type"] as? String ?? ""
            let value = args?["value"] as? String
            guard !type.isEmpty else {
                result(FlutterError(code: "CDP_INVALID_ARGUMENT", message: "Cdp.deleteIdentity: type is required", details: nil))
                return
            }
            Cdp.shared.deleteIdentity(type: type, value: value) {
                DispatchQueue.main.async { result(nil) }
            }

        case "cdp.getUserProfile":
            result(Self.encodeCdpData(Cdp.shared.getUserProfile()))

        case "cdp.getMasterId":
            result(Cdp.shared.getMasterId())

        case "cdp.trackConsent":
            guard let decision = Self.parseConsentDecision(args) else {
                result(FlutterError(code: "CDP_INVALID_ARGUMENT", message: "Cdp.trackConsent: consentId and versionId are required", details: nil))
                return
            }
            Cdp.shared.trackConsent(decision) { record in
                let payload = record.map { Self.encodeConsentRecord($0) }
                DispatchQueue.main.async { result(payload) }
            }

        case "cdp.getConsent":
            let consentId = args?["consentId"] as? String ?? ""
            let versionId = args?["versionId"] as? String
            Cdp.shared.getConsent(CdpConsentRef(consentId: consentId, versionId: versionId)) { definition in
                let payload = definition.map { Self.encodeConsentDefinition($0) }
                DispatchQueue.main.async { result(payload) }
            }

        case "cdp.hasConsent":
            let consentId = args?["consentId"] as? String ?? ""
            let versionId = args?["versionId"] as? String
            let email = args?["email"] as? String
            Cdp.shared.hasConsent(CdpConsentQuery(consentId: consentId, versionId: versionId, email: email)) { granted in
                DispatchQueue.main.async { result(granted) }
            }

        case "cdp.hashEmail":
            let email = args?["email"] as? String ?? ""
            result(Cdp.shared.hashEmail(email))

        case "cdp.hashPhone":
            let phone = args?["phone"] as? String ?? ""
            result(Cdp.shared.hashPhone(phone))

        case "cdp.listServerSegments":
            result(Cdp.shared.listServerSegments())

        case "cdp.getServerSegments":
            Cdp.shared.getServerSegments { segments in
                DispatchQueue.main.async { result(segments) }
            }

        case "cdp.listServerProperties":
            result(Cdp.shared.listServerProperties())

        case "cdp.getServerProperties":
            Cdp.shared.getServerProperties { properties in
                DispatchQueue.main.async { result(properties) }
            }

        case "cdp.addSegment":
            let segment = args?["segment"] as? String ?? ""
            Cdp.shared.addCdpSegment(segment)
            result(nil)

        case "cdp.removeSegment":
            let segment = args?["segment"] as? String ?? ""
            Cdp.shared.removeCdpSegment(segment)
            result(nil)

        case "cdp.setSegments":
            let segments = args?["segments"] as? [String] ?? []
            Cdp.shared.setCdpSegments(segments)
            result(nil)

        case "cdp.clearSegments":
            Cdp.shared.clearCdpSegments()
            result(nil)

        case "cdp.getSegments":
            result(Cdp.shared.getCdpSegments())

        case "cdp.getMeterSnapshot":
            Cdp.shared.getMeterSnapshot { meters in
                let payload = meters.map { Self.encodeMeter($0) }
                DispatchQueue.main.async { result(payload) }
            }

        case "cdp.getMeter":
            let name = args?["name"] as? String ?? ""
            if let meter = Cdp.shared.getMeter(name) {
                result(Self.encodeMeter(meter))
            } else {
                result(nil)
            }

        case "cdp.listMeters":
            result(Cdp.shared.listMeters().map { Self.encodeMeter($0) })

        case "cdp.incrementMeter":
            let name = args?["name"] as? String ?? ""
            Cdp.shared.incrementMeter(name) { outcome in
                DispatchQueue.main.async {
                    switch outcome {
                    case .success(let meter):
                        result(meter.map { Self.encodeMeter($0) })
                    case .failure(let error):
                        if let notFound = error as? MeterNotFoundError {
                            result(FlutterError(code: "METER_NOT_FOUND", message: "meter_not_found: \(notFound.meterName)", details: notFound.meterName))
                        } else {
                            result(FlutterError(code: "ERROR", message: error.localizedDescription, details: nil))
                        }
                    }
                }
            }

        case "newsletters.getNewsletters":
            Newsletters.shared.getNewsletters { outcome in
                Self.answerNewsletter(outcome, result) { $0.map(Self.encodeNewsletter) }
            }

        case "newsletters.getSampleEdition":
            let id = args?["id"] as? String ?? ""
            Newsletters.shared.getSampleEdition(id: id) { outcome in
                Self.answerNewsletter(outcome, result) { $0 }
            }

        case "newsletters.subscribe":
            let newsletterIds = args?["newsletterIds"] as? [String] ?? []
            let email = args?["email"] as? String ?? ""
            let consents: [NewsletterConsent] = (args?["consents"] as? [[String: Any]] ?? []).compactMap {
                guard let id = $0["id"] as? String, let versionId = $0["versionId"] as? String else { return nil }
                return NewsletterConsent(id: id, versionId: versionId)
            }
            Newsletters.shared.subscribe(newsletterIds: newsletterIds, email: email, consents: consents) { outcome in
                Self.answerNewsletter(outcome, result) { $0.map { ["id": $0.id, "status": $0.status] } }
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Answers on the main queue. A failure crosses the channel as NEWSLETTER_ERROR with the HTTP
    /// status in `details` (nil when there was no answer).
    private static func answerNewsletter<T>(
        _ outcome: Result<T, NewsletterError>,
        _ result: @escaping FlutterResult,
        _ encode: @escaping (T) -> Any
    ) {
        DispatchQueue.main.async {
            switch outcome {
            case .success(let value):
                result(encode(value))
            case .failure(let error):
                result(FlutterError(code: "NEWSLETTER_ERROR", message: error.message, details: error.status))
            }
        }
    }

    private static func encodeNewsletter(_ newsletter: Newsletter) -> [String: Any?] {
        return [
            "id": newsletter.id,
            "name": newsletter.name,
            "slug": newsletter.slug,
            "description": newsletter.description,
            "image": newsletter.image,
            "tags": newsletter.tags,
            "schedule": newsletter.schedule,
            "timezone": newsletter.timezone,
            "brand": newsletter.brand,
            "category": newsletter.category,
            "subscribersOnly": newsletter.subscribersOnly,
            "state": newsletter.state,
        ]
    }

    private static func encodeCdpData(_ data: CdpData) -> [String: Any?] {
        var rfv: [String: Any]?
        if let r = data.rfv {
            rfv = ["rfv": r.rfv, "r": r.r, "f": r.f, "v": r.v]
        }
        return [
            "masterId": data.masterId,
            "rfv": rfv,
            "cohorts": data.cohorts,
            "identityFresh": data.identityFresh,
        ]
    }

    private static func parseConsentDecision(_ args: [String: Any]?) -> CdpConsent? {
        guard let consentId = args?["consentId"] as? String, !consentId.isEmpty,
              let versionId = args?["versionId"] as? String, !versionId.isEmpty else { return nil }
        let metadata = (args?["metadata"] as? [AnyHashable: Any]).map { raw -> [String: String] in
            var out: [String: String] = [:]
            for (key, value) in raw { out[String(describing: key)] = (value as? String) ?? String(describing: value) }
            return out
        }
        return CdpConsent(
            consentId: consentId,
            versionId: versionId,
            status: (args?["status"] as? String)?.hasPrefix("accept") == true ? .accepted : .rejected,
            metadata: metadata,
            email: (args?["email"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        )
    }

    private static func encodeConsentRecord(_ record: CdpConsentRecordResponse) -> [String: Any?] {
        return [
            "masterId": record.masterId.flatMap { $0.isEmpty ? nil : $0 },
            "consentId": record.consentId,
            "consentVersionId": record.consentVersionId,
            "status": record.status,
            "recorded": record.recorded,
            "stored": record.stored,
        ]
    }

    private static func encodeConsentDefinition(_ definition: CdpConsentDefinition) -> [String: Any?] {
        let version: [String: Any?]? = definition.version.map {
            [
                "versionId": $0.versionId,
                "label": $0.label,
                "date": $0.date,
                "displayPrompt": $0.displayPrompt,
                "errorMessage": $0.errorMessage,
                "metadata": $0.metadata,
            ]
        }
        return [
            "consentId": definition.consentId,
            "name": definition.name,
            "purpose": definition.purpose,
            "mandatory": definition.mandatory,
            "acceptMethod": definition.acceptMethod,
            "showPolicy": definition.showPolicy.rawValue,
            "version": version,
        ]
    }

    private static func encodeMeter(_ meter: MeterState) -> [String: Any?] {
        func millis(_ date: Date?) -> Int? {
            guard let date = date else { return nil }
            return Int(date.timeIntervalSince1970 * 1000)
        }
        return [
            "name": meter.name,
            "count": meter.count,
            "threshold": meter.threshold,
            "reached": meter.reached,
            "remaining": meter.remaining,
            "startedAt": millis(meter.startedAt),
            "expiresAt": millis(meter.expiresAt),
            "window": [
                "duration": meter.window.duration,
                "period": meter.window.period,
                "tz": meter.window.tz,
            ],
        ]
    }

    private func lookupExperience(id: String) -> Experience? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return experienceCache[id]
    }

    private func parseLink(_ raw: Any?) -> RecirculationLink {
        let m = raw as? [String: Any] ?? [:]
        return RecirculationLink(
            url: m["url"] as? String ?? "",
            position: m["position"] as? Int ?? 0
        )
    }

    private func parseLinks(_ raw: Any?) -> [RecirculationLink] {
        let arr = raw as? [[String: Any]] ?? []
        return arr.map {
            RecirculationLink(
                url: $0["url"] as? String ?? "",
                position: $0["position"] as? Int ?? 0
            )
        }
    }

    private static func encodeExperience(_ e: Experience) -> [String: Any?] {
        return [
            "id": e.id,
            "name": e.name,
            "type": e.type.rawValue,
            "family": e.family?.rawValue,
            "placement": e.placement,
            "contentUrl": e.contentUrl,
            "contentType": e.contentType.rawValue,
            "features": e.features,
            "strategy": e.strategy,
            "selectors": e.selectors?.map { ["selector": $0.selector, "strategy": $0.strategy] as [String: Any] },
            "filters": e.filters?.map { ["key": $0.key, "operator": $0.`operator`.key, "values": $0.values] as [String: Any] },
            "rawJson": e.rawJson,
            "resolvedContent": e.resolvedContent,
            "experimentation": e.experimentation.map { ["isControl": $0.isControl, "name": $0.name] as [String: Any] },
        ]
    }
}
