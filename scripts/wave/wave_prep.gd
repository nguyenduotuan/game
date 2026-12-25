class_name WavePrep
extends RefCounted
## The preparation time between two waves. The host's mode starts it when a wave is cleared,
## counts it down and may skip it; clients only count it down to show the timer.

const SECONDS := 20.0

var left: float = 0.0


func is_active() -> bool:
	return left > 0.0


func begin(seconds: float = SECONDS) -> void:
	left = maxf(0.0, seconds)


func cancel() -> void:
	left = 0.0


## Counts down; true on the call that ends the preparation.
func tick(delta: float) -> bool:
	if left <= 0.0:
		return false
	left = maxf(0.0, left - delta)
	return left <= 0.0


## Ends the preparation now. True when there was something to skip.
func skip() -> bool:
	if left <= 0.0:
		return false
	left = 0.0
	return true
