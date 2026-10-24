package dev.sidekick.transport

/** Classification only. The future coordinator owns replay identity, backoff and snapshot ordering. */
internal object BridgeRetry {
    fun action(status: Int, serverCode: String? = null): RetryAction = when {
        status == 401 -> RetryAction.AUTHENTICATE
        status == 410 -> RetryAction.REGISTER
        status == 429 -> RetryAction.RATE_LIMITED
        status == 409 && serverCode == "RESYNC_REQUIRED" -> RetryAction.RESYNC
        status in 500..599 -> RetryAction.TRANSIENT
        else -> RetryAction.STOP
    }

    fun invalidResponse(status: Int): BridgeClientException = BridgeClientException(
        BridgeFailure.INVALID_RESPONSE, action(status), status
    )

    fun error(status: Int, body: String, retryAfter: String?): BridgeClientException {
        val serverCode = try {
            if (body.isEmpty()) null else {
                val root = BridgeJson.root(body)
                val error = BridgeJson.required(root, "error")
                if (!error.isJsonObject) BridgeJson.fail()
                BridgeJson.text(BridgeJson.required(error.asJsonObject, "code"))
            }
        } catch (_: BridgeClientException) { return invalidResponse(status) }
        val failure = if (status == 409 && serverCode == "PROTOCOL_MISMATCH") BridgeFailure.PROTOCOL_MISMATCH else BridgeFailure.HTTP_ERROR
        val seconds = retryAfter?.takeIf { it.isNotEmpty() && it.all { c -> c in '0'..'9' } }?.toLongOrNull()
        return BridgeClientException(failure, action(status, serverCode), status, seconds.takeIf { status == 429 })
    }
}
