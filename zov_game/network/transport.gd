extends RefCounted

# Actor is bound by the endpoint, never taken from the payload.
func send(_command: Dictionary) -> bool:
	return false
