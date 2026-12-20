package com.kizuna.app

import android.content.Intent
import android.net.Uri
import androidx.annotation.Keep
import com.android.billingclient.api.*
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Available only in the Play build. The server verifies and acknowledges every token. */
@Keep
class PlayBridge(private val activity: MainActivity, engine: FlutterEngine) :
    AutoCloseable, PurchasesUpdatedListener, MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "kizuna/play")
    private val client = BillingClient.newBuilder(activity)
        .setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection()
        .build()
    private var checkout: MethodChannel.Result? = null

    init { channel.setMethodCallHandler(this) }

    override fun close() {
        channel.setMethodCallHandler(null)
        checkout = null
        client.endConnection()
    }

    private fun MethodChannel.Result.unavailable() {
        error("store", "Google Play is unavailable. Check your Play account and try again.", null)
    }

    override fun onMethodCall(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "manage") {
            val url = "https://play.google.com/store/account/subscriptions?sku=kizuna_plus&package=" + activity.packageName
            try {
                activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                reply.success(null)
            } catch (_: android.content.ActivityNotFoundException) { reply.unavailable() }
            return
        }
        if (call.method !in listOf("price", "buy", "restore")) return reply.notImplemented()
        if (checkout != null || call.argument<String>("product") != "kizuna_plus" ||
            call.argument<String>("plan") != "monthly") return reply.unavailable()
        if (client.isReady) return request(call, reply)
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) request(call, reply)
                else reply.unavailable()
            }
            override fun onBillingServiceDisconnected() {}
        })
    }

    private fun request(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "restore") {
            val query = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.SUBS).build()
            client.queryPurchasesAsync(query) { result, list -> deliver(reply, result, list) }
            return
        }
        val product = QueryProductDetailsParams.Product.newBuilder()
            .setProductId("kizuna_plus").setProductType(BillingClient.ProductType.SUBS).build()
        val query = QueryProductDetailsParams.newBuilder().setProductList(listOf(product)).build()
        client.queryProductDetailsAsync(query) { result, response ->
            val details = response.productDetailsList.firstOrNull { it.productId == "kizuna_plus" }
            val offer = details?.subscriptionOfferDetails?.firstOrNull {
                it.basePlanId == "monthly" && it.offerId == null
            }
            val phase = offer?.pricingPhases?.pricingPhaseList?.singleOrNull()
            if (result.responseCode != BillingClient.BillingResponseCode.OK || details == null ||
                offer == null || phase == null || phase.billingPeriod != "P1M" ||
                phase.recurrenceMode != ProductDetails.RecurrenceMode.INFINITE_RECURRING) {
                reply.unavailable()
            } else if (call.method == "price") {
                reply.success(phase.formattedPrice)
            } else if (phase.formattedPrice != call.argument<String>("price")) {
                reply.error("price", "The price changed. Check availability again.", null)
            } else {
                val account = call.argument<String>("account") ?: return@queryProductDetailsAsync reply.unavailable()
                val item = BillingFlowParams.ProductDetailsParams.newBuilder()
                    .setProductDetails(details).setOfferToken(offer.offerToken).build()
                val flow = BillingFlowParams.newBuilder().setObfuscatedAccountId(account)
                    .setProductDetailsParamsList(listOf(item)).build()
                activity.runOnUiThread {
                    if (activity.isFinishing || activity.isDestroyed) {
                        reply.unavailable()
                    } else {
                        checkout = reply
                        val started = client.launchBillingFlow(activity, flow)
                        if (started.responseCode != BillingClient.BillingResponseCode.OK) {
                            checkout = null
                            deliver(reply, started, null)
                        }
                    }
                }
            }
        }
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        val reply = checkout ?: return
        checkout = null
        deliver(reply, result, purchases)
    }

    private fun deliver(reply: MethodChannel.Result, result: BillingResult, purchases: List<Purchase>?) {
        when (result.responseCode) {
            BillingClient.BillingResponseCode.USER_CANCELED -> reply.success(null)
            BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED ->
                reply.error("owned", "Use Restore purchases to verify your subscription.", null)
            BillingClient.BillingResponseCode.OK -> {
                val item = purchases?.firstOrNull { "kizuna_plus" in it.products }
                when (item?.purchaseState) {
                    Purchase.PurchaseState.PURCHASED -> reply.success(item.purchaseToken)
                    Purchase.PurchaseState.PENDING -> reply.error("pending",
                        "Payment is pending. Restore purchases after Google confirms it.", null)
                    else -> reply.success(null)
                }
            }
            else -> reply.unavailable()
        }
    }
}
