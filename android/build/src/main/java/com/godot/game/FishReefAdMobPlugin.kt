package com.godot.game

import android.app.Activity
import android.util.Log
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Native Godot 4 Android plugin for Google AdMob Rewarded Ads + UMP Consent.
 * Registered via AndroidManifest meta-data: org.godotengine.plugin.v2.FishReefAdMob
 */
class FishReefAdMobPlugin(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "FishReefAdMob"
        private const val DEFAULT_REWARDED_UNIT_ID = "ca-app-pub-4818290372464100/6169986086"
    }

    private val mobileAdsInitialized = AtomicBoolean(false)
    @Volatile private var rewardedAd: RewardedAd? = null
    @Volatile private var isLoading: Boolean = false
    @Volatile private var activeUnitId: String = DEFAULT_REWARDED_UNIT_ID
    @Volatile private var rewardEarnedThisShow: Boolean = false

    override fun getPluginName(): String = "FishReefAdMob"

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo("rewarded_loaded"),
        SignalInfo("rewarded_failed_to_load", String::class.java),
        SignalInfo("rewarded_earned"),
        SignalInfo("rewarded_closed", Boolean::class.javaObjectType)
    )

    @UsedByGodot
    fun initialize(adUnitId: String) {
        if (adUnitId.isNotBlank()) {
            activeUnitId = adUnitId.trim()
        }
        val act: Activity = activity ?: return
        act.runOnUiThread {
            try {
                val consentInfo = UserMessagingPlatform.getConsentInformation(act)
                val params = ConsentRequestParameters.Builder().build()
                consentInfo.requestConsentInfoUpdate(
                    act,
                    params,
                    {
                        UserMessagingPlatform.loadAndShowConsentFormIfRequired(act) { formError ->
                            if (formError != null) {
                                Log.w(TAG, "UMP consent form warning: ${formError.message}")
                            }
                            if (consentInfo.canRequestAds()) {
                                startMobileAdsSdk(act)
                            }
                        }
                    },
                    { requestError ->
                        Log.w(TAG, "UMP consent info update failed: ${requestError.message}")
                        if (consentInfo.canRequestAds()) {
                            startMobileAdsSdk(act)
                        }
                    }
                )
                if (consentInfo.canRequestAds()) {
                    startMobileAdsSdk(act)
                }
            } catch (e: Exception) {
                Log.w(TAG, "UMP setup exception, falling back to MobileAds init: ${e.message}")
                startMobileAdsSdk(act)
            }
        }
    }

    private fun startMobileAdsSdk(act: Activity) {
        if (!mobileAdsInitialized.compareAndSet(false, true)) {
            if (rewardedAd == null && !isLoading) {
                loadRewardedInternal(act, activeUnitId)
            }
            return
        }
        Log.i(TAG, "Initializing Google Mobile Ads SDK...")
        MobileAds.initialize(act) {
            Log.i(TAG, "Google Mobile Ads SDK initialized; preloading rewarded ad.")
            act.runOnUiThread {
                loadRewardedInternal(act, activeUnitId)
            }
        }
    }

    @UsedByGodot
    fun load_rewarded(adUnitId: String) {
        if (adUnitId.isNotBlank()) {
            activeUnitId = adUnitId.trim()
        }
        val act: Activity = activity ?: return
        act.runOnUiThread {
            if (!mobileAdsInitialized.get()) {
                startMobileAdsSdk(act)
                return@runOnUiThread
            }
            loadRewardedInternal(act, activeUnitId)
        }
    }

    private fun loadRewardedInternal(act: Activity, unitId: String) {
        if (rewardedAd != null) {
            emitSignal("rewarded_loaded")
            return
        }
        if (isLoading) return
        isLoading = true
        val adRequest = AdRequest.Builder().build()
        RewardedAd.load(
            act,
            unitId,
            adRequest,
            object : RewardedAdLoadCallback() {
                override fun onAdLoaded(ad: RewardedAd) {
                    isLoading = false
                    rewardedAd = ad
                    Log.i(TAG, "Rewarded ad loaded.")
                    emitSignal("rewarded_loaded")
                }

                override fun onAdFailedToLoad(loadAdError: LoadAdError) {
                    isLoading = false
                    rewardedAd = null
                    Log.w(TAG, "Rewarded ad failed to load (${loadAdError.code}): ${loadAdError.message}")
                    emitSignal("rewarded_failed_to_load", loadAdError.message)
                }
            }
        )
    }

    @UsedByGodot
    fun is_rewarded_ready(): Boolean = rewardedAd != null

    @UsedByGodot
    fun show_rewarded() {
        val act: Activity = activity ?: run {
            emitSignal("rewarded_closed", false)
            return
        }
        act.runOnUiThread {
            val ad = rewardedAd
            if (ad == null) {
                Log.w(TAG, "show_rewarded called while no ad is ready; triggering reload.")
                loadRewardedInternal(act, activeUnitId)
                emitSignal("rewarded_closed", false)
                return@runOnUiThread
            }

            rewardEarnedThisShow = false
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    val granted = rewardEarnedThisShow
                    rewardedAd = null
                    rewardEarnedThisShow = false
                    Log.i(TAG, "Rewarded ad dismissed (granted=$granted).")
                    emitSignal("rewarded_closed", granted)
                    loadRewardedInternal(act, activeUnitId)
                }

                override fun onAdFailedToShowFullScreenContent(adError: AdError) {
                    rewardedAd = null
                    rewardEarnedThisShow = false
                    Log.w(TAG, "Rewarded ad failed to show: ${adError.message}")
                    emitSignal("rewarded_closed", false)
                    loadRewardedInternal(act, activeUnitId)
                }
            }

            ad.show(act) { rewardItem ->
                rewardEarnedThisShow = true
                Log.i(TAG, "User earned reward: ${rewardItem.amount} ${rewardItem.type}")
                emitSignal("rewarded_earned")
            }
        }
    }
}
