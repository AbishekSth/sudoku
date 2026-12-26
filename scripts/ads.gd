class_name Ads
# TODO: replace the body with your AdMob plugin's rewarded ad.
# Call done.call(true) only from the "reward earned" callback, done.call(false) if no ad.
static func rewarded(done: Callable) -> void:
	done.call(OS.is_debug_build())
