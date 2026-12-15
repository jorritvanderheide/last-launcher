package nl.bw20.last_launcher

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** One concern's share of the method channel `MainActivity` answers. */
interface ChannelHandler {
    /** Answers [call] and returns true when it's one of this handler's. */
    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean
}

/** The argument [name], or null once INVALID_ARGUMENT has been answered. */
fun <T> MethodCall.required(name: String, result: MethodChannel.Result): T? =
    argument<T>(name) ?: run {
        result.error("INVALID_ARGUMENT", "$name is required", null)
        null
    }
