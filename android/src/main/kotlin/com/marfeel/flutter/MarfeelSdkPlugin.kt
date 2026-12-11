package com.marfeel.flutter

import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import com.marfeel.compass.cdp.Cdp
import com.marfeel.compass.cdp.model.CdpConsent
import com.marfeel.compass.cdp.model.CdpConsentDefinition
import com.marfeel.compass.cdp.model.CdpConsentQuery
import com.marfeel.compass.cdp.model.CdpConsentRecordResponse
import com.marfeel.compass.cdp.model.CdpConsentRef
import com.marfeel.compass.cdp.model.CdpConsentStatus
import com.marfeel.compass.cdp.model.CdpData
import com.marfeel.compass.cdp.model.MeterNotFoundError
import com.marfeel.compass.cdp.model.MeterState
import com.marfeel.compass.core.model.compass.ConversionOptions
import com.marfeel.compass.core.model.compass.ConversionScope
import com.marfeel.compass.core.model.compass.UserType
import com.marfeel.compass.core.model.multimedia.Event
import com.marfeel.compass.core.model.multimedia.MultimediaMetadata
import com.marfeel.compass.core.model.multimedia.Type
import com.marfeel.compass.experiences.Experiences
import com.marfeel.compass.experiences.Recirculation
import com.marfeel.compass.experiences.model.Experience
import com.marfeel.compass.experiences.model.ExperienceContentType
import com.marfeel.compass.experiences.model.ExperienceFamily
import com.marfeel.compass.experiences.model.ExperienceType
import com.marfeel.compass.experiences.model.RecirculationLink
import com.marfeel.compass.newsletter.Newsletters
import com.marfeel.compass.newsletter.model.Newsletter
import com.marfeel.compass.newsletter.model.NewsletterConsent
import com.marfeel.compass.newsletter.model.NewsletterException
import com.marfeel.compass.tracker.CompassTracking
import com.marfeel.compass.tracker.multimedia.MultimediaTracking
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject

class MarfeelSdkPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {

    companion object {
        private const val TAG = "MarfeelSdk"
        private const val CHANNEL = "com.marfeel.sdk/compass"
    }

    private lateinit var channel: MethodChannel
    private var binding: FlutterPlugin.FlutterPluginBinding? = null
    private var activityBinding: ActivityPluginBinding? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pluginScope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    private val experienceCache = mutableMapOf<String, Experience>()
    private val cacheLock = Any()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        this.binding = binding
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        pluginScope.cancel()
        this.binding = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
    }

    override fun onDetachedFromActivity() {
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activityBinding = binding
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "initialize" -> {
                val accountId = call.argument<String>("accountId")!!
                val pageTechnology = call.argument<Int>("pageTechnology")
                val enableCdp = call.argument<Boolean>("enableCdp") ?: false
                val context = binding?.applicationContext ?: return result.error("NO_CONTEXT", "No application context", null)
                mainHandler.post {
                    try {
                        if (pageTechnology != null) {
                            CompassTracking.initialize(context, accountId, pageTechnology, enableCdp)
                        } else {
                            CompassTracking.initialize(context, accountId, enableCdp = enableCdp)
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "initialize error: ${e.message}", e)
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "trackNewPage" -> {
                val url = call.argument<String>("url")!!
                val rs = call.argument<String>("rs")
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().trackNewPage(url, rs)
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "trackNewPage error: ${e.message}", e)
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "trackScreen" -> {
                val screen = call.argument<String>("screen")!!
                val rs = call.argument<String>("rs")
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().trackScreen(screen, rs)
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "trackScreen error: ${e.message}", e)
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "stopTracking" -> {
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().stopTracking()
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setLandingPage" -> {
                val landingPage = call.argument<String>("landingPage")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setLandingPage(landingPage)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setSiteUserId" -> {
                val userId = call.argument<String>("userId")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setSiteUserId(userId)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getUserId" -> {
                mainHandler.post {
                    try {
                        val userId = CompassTracking.getInstance().getUserId()
                        result.success(userId)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getSessionId" -> {
                mainHandler.post {
                    try {
                        val sessionId = CompassTracking.getInstance().getSessionId()
                        result.success(sessionId)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getUserSegments" -> {
                mainHandler.post {
                    try {
                        result.success(CompassTracking.getInstance().getUserSegments())
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getUserSegmentsAsync" -> {
                pluginScope.launch {
                    try {
                        val segments = CompassTracking.getInstance().getUserSegmentsAsync()
                        withContext(Dispatchers.Main) { result.success(segments) }
                    } catch (e: Exception) {
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "getUserVars" -> {
                mainHandler.post {
                    try {
                        result.success(CompassTracking.getInstance().getUserVars())
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getUserVarsAsync" -> {
                pluginScope.launch {
                    try {
                        val vars = CompassTracking.getInstance().getUserVarsAsync()
                        withContext(Dispatchers.Main) { result.success(vars) }
                    } catch (e: Exception) {
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "resetUser" -> {
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().resetUser {
                            mainHandler.post { result.success(null) }
                        }
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setUserType" -> {
                val userType = call.argument<Int>("userType")!!
                mainHandler.post {
                    try {
                        val type = when (userType) {
                            0, 1 -> UserType.Anonymous
                            2 -> UserType.Logged
                            3 -> UserType.Paid
                            else -> UserType.Custom(userType)
                        }
                        CompassTracking.getInstance().setUserType(type)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "getRFV" -> {
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().getRFV { rfv ->
                            result.success(rfv)
                        }
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setPageVar" -> {
                val name = call.argument<String>("name")!!
                val value = call.argument<String>("value")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setPageVar(name, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setPageMetric" -> {
                val name = call.argument<String>("name")!!
                val value = call.argument<Int>("value")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setPageMetric(name, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setSessionVar" -> {
                val name = call.argument<String>("name")!!
                val value = call.argument<String>("value")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setSessionVar(name, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setUserVar" -> {
                val name = call.argument<String>("name")!!
                val value = call.argument<String>("value")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setUserVar(name, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "addUserSegment" -> {
                val segment = call.argument<String>("segment")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().addUserSegment(segment)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setUserSegments" -> {
                val segments = call.argument<List<String>>("segments")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setUserSegments(segments)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "removeUserSegment" -> {
                val segment = call.argument<String>("segment")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().removeUserSegment(segment)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "clearUserSegments" -> {
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().clearUserSegments()
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "trackConversion" -> {
                val conversion = call.argument<String>("conversion")!!
                val initiator = call.argument<String>("initiator")
                val id = call.argument<String>("id")
                val value = call.argument<String>("value")
                val meta = call.argument<Map<String, String>>("meta")
                val scope = call.argument<String>("scope")
                mainHandler.post {
                    try {
                        val conversionScope = when (scope) {
                            "user" -> ConversionScope.User
                            "session" -> ConversionScope.Session
                            "page" -> ConversionScope.Page
                            else -> null
                        }
                        if (initiator == null && id == null && value == null && meta == null && conversionScope == null) {
                            CompassTracking.getInstance().trackConversion(conversion)
                        } else {
                            CompassTracking.getInstance().trackConversion(
                                conversion,
                                ConversionOptions(
                                    initiator = initiator,
                                    id = id,
                                    value = value,
                                    meta = meta,
                                    scope = conversionScope
                                )
                            )
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "setConsent" -> {
                val hasConsent = call.argument<Boolean>("hasConsent")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().setUserConsent(hasConsent)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "updateScrollPercentage" -> {
                val percentage = call.argument<Int>("percentage")!!
                mainHandler.post {
                    try {
                        CompassTracking.getInstance().updateScrollPercentage(percentage)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "initializeMultimediaItem" -> {
                val id = call.argument<String>("id")!!
                val provider = call.argument<String>("provider")!!
                val providerId = call.argument<String>("providerId")!!
                val type = call.argument<String>("type")!!
                val metadataJson = call.argument<String>("metadata")!!
                mainHandler.post {
                    try {
                        val mediaType = if (type == "audio") Type.AUDIO else Type.VIDEO
                        val json = JSONObject(metadataJson)
                        val metadata = MultimediaMetadata(
                            isLive = if (json.has("isLive")) json.getBoolean("isLive") else false,
                            title = if (json.has("title")) json.getString("title") else null,
                            description = if (json.has("description")) json.getString("description") else null,
                            url = if (json.has("url")) json.getString("url") else null,
                            thumbnail = if (json.has("thumbnail")) json.getString("thumbnail") else null,
                            authors = if (json.has("authors")) json.getString("authors") else null,
                            publishTime = if (json.has("publishTime")) json.getLong("publishTime") else null,
                            duration = if (json.has("duration")) json.getInt("duration") else null
                        )
                        MultimediaTracking.getInstance().initializeItem(id, provider, providerId, mediaType, metadata)
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "initializeMultimediaItem error: ${e.message}", e)
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "registerMultimediaEvent" -> {
                val id = call.argument<String>("id")!!
                val event = call.argument<String>("event")!!
                val eventTime = call.argument<Int>("eventTime")!!
                val mediaEvent = when (event) {
                    "play" -> Event.PLAY
                    "pause" -> Event.PAUSE
                    "end" -> Event.END
                    "updateCurrentTime" -> Event.UPDATE_CURRENT_TIME
                    "adPlay" -> Event.AD_PLAY
                    "mute" -> Event.MUTE
                    "unmute" -> Event.UNMUTE
                    "fullscreen" -> Event.FULL_SCREEN
                    "backscreen" -> Event.BACK_SCREEN
                    "enterViewport" -> Event.ENTER_VIEWPORT
                    "leaveViewport" -> Event.LEAVE_VIEWPORT
                    else -> return result.error("INVALID_EVENT", "Unknown event: $event", null)
                }
                mainHandler.post {
                    try {
                        MultimediaTracking.getInstance().registerEvent(id, mediaEvent, eventTime)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "recirculation.trackEligible" -> {
                val name = call.argument<String>("name")!!
                val links = parseLinks(call.argument("links"))
                mainHandler.post {
                    try {
                        Recirculation.getInstance().trackEligible(name, links)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "recirculation.trackImpression" -> {
                val name = call.argument<String>("name")!!
                val links = parseLinks(call.argument("links"))
                mainHandler.post {
                    try {
                        Recirculation.getInstance().trackImpression(name, links)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "recirculation.trackImpressionLink" -> {
                val name = call.argument<String>("name")!!
                val link = parseLink(call.argument("link")!!)
                mainHandler.post {
                    try {
                        Recirculation.getInstance().trackImpression(name, link)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "recirculation.trackClick" -> {
                val name = call.argument<String>("name")!!
                val link = parseLink(call.argument("link")!!)
                mainHandler.post {
                    try {
                        Recirculation.getInstance().trackClick(name, link)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.addTargeting" -> {
                val key = call.argument<String>("key")!!
                val value = call.argument<String>("value")!!
                mainHandler.post {
                    try {
                        Experiences.getInstance().addTargeting(key, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.fetch" -> {
                val filterByType = call.argument<String>("filterByType")?.let { ExperienceType.fromKey(it) }
                val filterByFamily = call.argument<String>("filterByFamily")?.let { ExperienceFamily.fromKey(it) }
                val resolve = call.argument<Boolean>("resolve") ?: false
                val url = call.argument<String>("url")
                pluginScope.launch {
                    try {
                        val exps = Experiences.getInstance().fetchExperiences(
                            filterByType, filterByFamily, resolve, url
                        )
                        synchronized(cacheLock) {
                            experienceCache.clear()
                            exps.forEach { experienceCache[it.id] = it }
                        }
                        val payload = exps.map(::encodeExperience)
                        withContext(Dispatchers.Main) { result.success(payload) }
                    } catch (e: Exception) {
                        Log.e(TAG, "experiences.fetch error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "experiences.trackEligible" -> {
                val id = call.argument<String>("experienceId")!!
                val name = call.argument<String>("experienceName")!!
                val links = parseLinks(call.argument("links"))
                val exp = lookupExperience(id) ?: stubExperience(id, name)
                mainHandler.post {
                    try {
                        Experiences.getInstance().trackEligible(exp, links)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.trackImpression" -> {
                val id = call.argument<String>("experienceId")!!
                val name = call.argument<String>("experienceName")!!
                val links = parseLinks(call.argument("links"))
                val exp = lookupExperience(id) ?: stubExperience(id, name)
                mainHandler.post {
                    try {
                        Experiences.getInstance().trackImpression(exp, links)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.trackImpressionLink" -> {
                val id = call.argument<String>("experienceId")!!
                val name = call.argument<String>("experienceName")!!
                val link = parseLink(call.argument("link")!!)
                val exp = lookupExperience(id) ?: stubExperience(id, name)
                mainHandler.post {
                    try {
                        Experiences.getInstance().trackImpression(exp, link)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.trackClick" -> {
                val id = call.argument<String>("experienceId")!!
                val name = call.argument<String>("experienceName")!!
                val link = parseLink(call.argument("link")!!)
                val exp = lookupExperience(id) ?: stubExperience(id, name)
                mainHandler.post {
                    try {
                        Experiences.getInstance().trackClick(exp, link)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.trackClose" -> {
                val id = call.argument<String>("experienceId")!!
                val exp = lookupExperience(id) ?: stubExperience(id, id)
                mainHandler.post {
                    try {
                        Experiences.getInstance().trackClose(exp)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
            }

            "experiences.resolve" -> {
                val id = call.argument<String>("experienceId")!!
                val exp = lookupExperience(id)
                if (exp == null) {
                    result.success(null)
                } else {
                    pluginScope.launch {
                        try {
                            val content = exp.resolve()
                            withContext(Dispatchers.Main) { result.success(content) }
                        } catch (e: Exception) {
                            Log.e(TAG, "experiences.resolve error: ${e.message}", e)
                            withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                        }
                    }
                }
            }

            "experiences.clearFrequencyCaps" -> {
                mainHandler.post {
                    Experiences.getInstance().clearFrequencyCaps()
                    result.success(null)
                }
            }

            "experiences.getFrequencyCapCounts" -> {
                val id = call.argument<String>("experienceId")!!
                mainHandler.post {
                    result.success(Experiences.getInstance().getFrequencyCapCounts(id))
                }
            }

            "experiences.getFrequencyCapConfig" -> {
                mainHandler.post {
                    result.success(Experiences.getInstance().getFrequencyCapConfig())
                }
            }

            "experiences.clearReadEditorials" -> {
                mainHandler.post {
                    Experiences.getInstance().clearReadEditorials()
                    result.success(null)
                }
            }

            "experiences.getReadEditorials" -> {
                mainHandler.post {
                    result.success(Experiences.getInstance().getReadEditorials())
                }
            }

            "experiences.getExperimentAssignments" -> {
                mainHandler.post {
                    result.success(Experiences.getInstance().getExperimentAssignments())
                }
            }

            "experiences.setExperimentAssignment" -> {
                val groupId = call.argument<String>("groupId")!!
                val variantId = call.argument<String>("variantId")!!
                mainHandler.post {
                    Experiences.getInstance().setExperimentAssignment(groupId, variantId)
                    result.success(null)
                }
            }

            "experiences.clearExperimentAssignments" -> {
                mainHandler.post {
                    Experiences.getInstance().clearExperimentAssignments()
                    result.success(null)
                }
            }

            "cdp.setIdentity" -> {
                val type = call.argument<String>("type")!!
                val value = call.argument<String>("value")!!
                val isDeterministic = call.argument<Boolean>("isDeterministic") ?: false
                pluginScope.launch {
                    try {
                        Cdp.getInstance().setIdentity(type, value, isDeterministic)
                        withContext(Dispatchers.Main) { result.success(null) }
                    } catch (e: IllegalArgumentException) {
                        withContext(Dispatchers.Main) { result.error("CDP_INVALID_ARGUMENT", e.message, null) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.setIdentity error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.deleteIdentity" -> {
                val type = call.argument<String>("type")!!
                val value = call.argument<String>("value")
                pluginScope.launch {
                    try {
                        Cdp.getInstance().deleteIdentity(type, value)
                        withContext(Dispatchers.Main) { result.success(null) }
                    } catch (e: IllegalArgumentException) {
                        withContext(Dispatchers.Main) { result.error("CDP_INVALID_ARGUMENT", e.message, null) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.deleteIdentity error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.getUserProfile" -> {
                try {
                    result.success(encodeCdpData(Cdp.getInstance().getUserProfile()))
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.getMasterId" -> {
                try {
                    result.success(Cdp.getInstance().getMasterId())
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.trackConsent" -> {
                val decision = try {
                    parseConsentDecision(call)
                } catch (e: Exception) {
                    result.error("CDP_INVALID_ARGUMENT", e.message, null)
                    return
                }
                pluginScope.launch {
                    try {
                        val record = Cdp.getInstance().trackConsent(decision)?.let(::encodeConsentRecord)
                        withContext(Dispatchers.Main) { result.success(record) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.trackConsent error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.getConsent" -> {
                val consentId = call.argument<String>("consentId")!!
                val versionId = call.argument<String>("versionId")
                pluginScope.launch {
                    try {
                        val definition = Cdp.getInstance()
                            .getConsent(CdpConsentRef(consentId, versionId))
                            ?.let(::encodeConsentDefinition)
                        withContext(Dispatchers.Main) { result.success(definition) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.getConsent error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.hasConsent" -> {
                val consentId = call.argument<String>("consentId")!!
                val versionId = call.argument<String>("versionId")
                val email = call.argument<String>("email")
                pluginScope.launch {
                    try {
                        val granted = Cdp.getInstance().hasConsent(CdpConsentQuery(consentId, versionId, email))
                        withContext(Dispatchers.Main) { result.success(granted) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.hasConsent error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.hashEmail" -> {
                val email = call.argument<String>("email")!!
                try {
                    result.success(Cdp.getInstance().hashEmail(email))
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.hashPhone" -> {
                val phone = call.argument<String>("phone")!!
                try {
                    result.success(Cdp.getInstance().hashPhone(phone))
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.listServerSegments" -> {
                try {
                    result.success(Cdp.getInstance().listServerSegments())
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.getServerSegments" -> {
                pluginScope.launch {
                    try {
                        val segments = Cdp.getInstance().getServerSegments()
                        withContext(Dispatchers.Main) { result.success(segments) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.getServerSegments error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.listServerProperties" -> {
                try {
                    result.success(Cdp.getInstance().listServerProperties())
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.getServerProperties" -> {
                pluginScope.launch {
                    try {
                        val properties = Cdp.getInstance().getServerProperties()
                        withContext(Dispatchers.Main) { result.success(properties) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.getServerProperties error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.addSegment" -> {
                val segment = call.argument<String>("segment")!!
                try {
                    Cdp.getInstance().addCdpSegment(segment)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.removeSegment" -> {
                val segment = call.argument<String>("segment")!!
                try {
                    Cdp.getInstance().removeCdpSegment(segment)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.setSegments" -> {
                val segments = call.argument<List<String>>("segments")!!
                try {
                    Cdp.getInstance().setCdpSegments(segments)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.clearSegments" -> {
                try {
                    Cdp.getInstance().clearCdpSegments()
                    result.success(null)
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.getSegments" -> {
                try {
                    result.success(Cdp.getInstance().getCdpSegments())
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.getMeterSnapshot" -> {
                pluginScope.launch {
                    try {
                        val meters = Cdp.getInstance().getMeterSnapshot().map(::encodeMeter)
                        withContext(Dispatchers.Main) { result.success(meters) }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.getMeterSnapshot error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "cdp.getMeter" -> {
                val name = call.argument<String>("name")!!
                try {
                    result.success(Cdp.getInstance().getMeter(name)?.let(::encodeMeter))
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.listMeters" -> {
                try {
                    result.success(Cdp.getInstance().listMeters().map(::encodeMeter))
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }

            "cdp.incrementMeter" -> {
                val name = call.argument<String>("name")!!
                pluginScope.launch {
                    try {
                        val meter = Cdp.getInstance().incrementMeter(name)?.let(::encodeMeter)
                        withContext(Dispatchers.Main) { result.success(meter) }
                    } catch (e: MeterNotFoundError) {
                        withContext(Dispatchers.Main) {
                            result.error("METER_NOT_FOUND", e.message, e.meterName)
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "cdp.incrementMeter error: ${e.message}", e)
                        withContext(Dispatchers.Main) { result.error("ERROR", e.message, null) }
                    }
                }
            }

            "newsletters.getNewsletters" -> newsletterCall(result) {
                Newsletters.getInstance().getNewsletters().map(::encodeNewsletter)
            }

            "newsletters.getSampleEdition" -> {
                val id = call.argument<String>("id") ?: ""
                newsletterCall(result) { Newsletters.getInstance().getSampleEdition(id) }
            }

            "newsletters.subscribe" -> {
                val newsletterIds = call.argument<List<String>>("newsletterIds") ?: emptyList()
                val email = call.argument<String>("email") ?: ""
                val consents = (call.argument<List<Map<String, Any?>>>("consents") ?: emptyList()).mapNotNull {
                    val id = it["id"] as? String ?: return@mapNotNull null
                    val versionId = it["versionId"] as? String ?: return@mapNotNull null
                    NewsletterConsent(id = id, versionId = versionId)
                }
                newsletterCall(result) {
                    Newsletters.getInstance().subscribe(newsletterIds, email, consents)
                        .map { mapOf("id" to it.id, "status" to it.status) }
                }
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Runs a newsletter call and answers on the main thread. A failure crosses the channel as
     * NEWSLETTER_ERROR with the HTTP status in `details` (null when there was no answer).
     */
    private fun newsletterCall(result: Result, block: suspend () -> Any?) {
        pluginScope.launch {
            try {
                val value = block()
                withContext(Dispatchers.Main) { result.success(value) }
            } catch (e: NewsletterException) {
                withContext(Dispatchers.Main) { result.error("NEWSLETTER_ERROR", e.message, e.status) }
            } catch (e: CancellationException) {
                // The engine detached: there is nobody to answer.
                throw e
            } catch (e: Exception) {
                Log.e(TAG, "newsletters error: ${e.message}", e)
                withContext(Dispatchers.Main) {
                    result.error("NEWSLETTER_ERROR", e.message ?: e.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun encodeNewsletter(newsletter: Newsletter): Map<String, Any?> = mapOf(
        "id" to newsletter.id,
        "name" to newsletter.name,
        "slug" to newsletter.slug,
        "description" to newsletter.description,
        "image" to newsletter.image,
        "tags" to newsletter.tags,
        "schedule" to newsletter.schedule,
        "timezone" to newsletter.timezone,
        "brand" to newsletter.brand,
        "category" to newsletter.category,
        "subscribersOnly" to newsletter.subscribersOnly,
        "state" to newsletter.state,
    )

    private fun encodeCdpData(data: CdpData): Map<String, Any?> = mapOf(
        "masterId" to data.masterId,
        "rfv" to data.rfv?.let {
            mapOf("rfv" to it.rfv, "r" to it.r, "f" to it.f, "v" to it.v)
        },
        "cohorts" to data.cohorts,
        "identityFresh" to data.identityFresh,
    )

    private fun parseConsentDecision(call: MethodCall): CdpConsent {
        val metadata = call.argument<Map<Any?, Any?>>("metadata")
            ?.entries
            ?.associate { (key, value) -> key.toString() to value.toString() }
        return CdpConsent(
            consentId = call.argument<String>("consentId")!!,
            versionId = call.argument<String>("versionId")!!,
            status = if (call.argument<String>("status")?.startsWith("accept") == true) {
                CdpConsentStatus.ACCEPTED
            } else {
                CdpConsentStatus.REJECTED
            },
            metadata = metadata,
            email = call.argument<String>("email")?.ifEmpty { null },
        )
    }

    private fun encodeConsentRecord(record: CdpConsentRecordResponse): Map<String, Any?> = mapOf(
        "masterId" to record.masterId?.ifEmpty { null },
        "consentId" to record.consentId,
        "consentVersionId" to record.consentVersionId,
        "status" to record.status,
        "recorded" to record.recorded,
        "stored" to record.stored,
    )

    private fun encodeConsentDefinition(definition: CdpConsentDefinition): Map<String, Any?> = mapOf(
        "consentId" to definition.consentId,
        "name" to definition.name,
        "purpose" to definition.purpose,
        "mandatory" to definition.mandatory,
        "acceptMethod" to definition.acceptMethod,
        "showPolicy" to definition.showPolicy.wireValue,
        "version" to definition.version?.let {
            mapOf(
                "versionId" to it.versionId,
                "label" to it.label,
                "date" to it.date,
                "displayPrompt" to it.displayPrompt,
                "errorMessage" to it.errorMessage,
                "metadata" to it.metadata,
            )
        },
    )

    private fun encodeMeter(meter: MeterState): Map<String, Any?> = mapOf(
        "name" to meter.name,
        "count" to meter.count,
        "threshold" to meter.threshold,
        "reached" to meter.reached,
        "remaining" to meter.remaining,
        "startedAt" to meter.startedAt?.time,
        "expiresAt" to meter.expiresAt?.time,
        "window" to mapOf(
            "duration" to meter.window.duration,
            "period" to meter.window.period,
            "tz" to meter.window.tz,
        ),
    )

    private fun lookupExperience(id: String): Experience? = synchronized(cacheLock) {
        experienceCache[id]
    }

    private fun parseLink(m: Map<String, Any>): RecirculationLink =
        RecirculationLink(
            url = m["url"] as String,
            position = (m["position"] as Number).toInt()
        )

    private fun parseLinks(list: List<Map<String, Any>>?): List<RecirculationLink> =
        list?.map(::parseLink) ?: emptyList()

    private fun stubExperience(id: String, name: String): Experience =
        Experience(
            id = id,
            name = name,
            type = ExperienceType.UNKNOWN,
            placement = null,
            contentUrl = null,
            contentType = ExperienceContentType.UNKNOWN,
            features = null,
            strategy = null,
            selectors = null,
            filters = null,
            rawJson = emptyMap(),
            family = null,
        )

    private fun encodeExperience(e: Experience): Map<String, Any?> = mapOf(
        "id" to e.id,
        "name" to e.name,
        "type" to e.type.key,
        "family" to e.family?.key,
        "placement" to e.placement,
        "contentUrl" to e.contentUrl,
        "contentType" to e.contentType.key,
        "features" to e.features,
        "strategy" to e.strategy,
        "selectors" to e.selectors?.map { mapOf("selector" to it.selector, "strategy" to it.strategy) },
        "filters" to e.filters?.map { mapOf("key" to it.key, "operator" to it.operator, "values" to it.values) },
        "rawJson" to e.rawJson,
        "resolvedContent" to e.resolvedContent,
        "experimentation" to e.experimentation?.let { mapOf("isControl" to it.isControl, "name" to it.name) },
    )
}
