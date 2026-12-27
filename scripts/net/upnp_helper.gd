class_name UPnPHelper
extends RefCounted

# Non-blocking threaded UPnP discovery and TCP port mapping helper with graceful fallback.

signal mapping_finished(result: Dictionary)

var _thread: Thread = null
var _upnp: UPNP = null
var _mapped_port: int = -1
var _active: bool = false
var _mutex := Mutex.new()
var _pending_result: Dictionary = {}
var _has_pending_result: bool = false


func is_busy() -> bool:
	return _active


func get_mapped_port() -> int:
	return _mapped_port


func request_tcp_mapping(port: int, description: String = "GHOSTBAND Server") -> bool:
	if _active:
		return false
	_active = true
	_has_pending_result = false
	_thread = Thread.new()
	var err := _thread.start(_worker_map.bind(port, description))
	if err != OK:
		_active = false
		_finish_immediate({
			"ok": false,
			"external_ip": "",
			"port": port,
			"status": "THREAD_ERROR",
			"message": "Failed to start UPnP discovery thread. Use manual port-forward or tunnel URL."
		})
		return false
	return true


func poll() -> Dictionary:
	if not _has_pending_result:
		return {}
	_mutex.lock()
	var res := _pending_result.duplicate(true)
	_pending_result.clear()
	_has_pending_result = false
	_mutex.unlock()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null
	_active = false
	mapping_finished.emit(res)
	return res


func release_mapping() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null
	_active = false
	if _upnp != null and _mapped_port > 0:
		_upnp.delete_port_mapping(_mapped_port, "TCP")
	_mapped_port = -1
	_upnp = null


func _worker_map(port: int, description: String) -> void:
	var result := {
		"ok": false,
		"external_ip": "",
		"port": port,
		"status": "UNAVAILABLE",
		"message": "UPnP gateway not found. Use manual TCP port-forward or a wss:// tunnel URL."
	}
	var upnp := UPNP.new()
	var discover_err := upnp.discover(2000, 2, "InternetGatewayDevice")
	if discover_err != UPNP.UPNP_RESULT_SUCCESS:
		result["status"] = "DISCOVER_FAILED"
		result["code"] = discover_err
		result["message"] = "UPnP discovery failed (%d). Use manual port-forward or a wss:// tunnel." % discover_err
		_store_result(result)
		return

	var gateway := upnp.get_gateway()
	if gateway == null or not gateway.is_valid_gateway():
		result["status"] = "NO_VALID_GATEWAY"
		result["message"] = "No valid UPnP router gateway detected. Use manual port-forward or a wss:// tunnel."
		_store_result(result)
		return

	var map_err := upnp.add_port_mapping(port, port, description, "TCP", 0)
	if map_err != UPNP.UPNP_RESULT_SUCCESS:
		result["status"] = "MAP_FAILED"
		result["code"] = map_err
		result["message"] = "Router rejected UPnP TCP mapping (%d). Forward TCP port %d manually or use a tunnel." % [map_err, port]
		_store_result(result)
		return

	var ext_ip := upnp.query_external_address()
	_upnp = upnp
	_mapped_port = port
	result["ok"] = true
	result["external_ip"] = ext_ip
	result["status"] = "MAPPED"
	result["message"] = "UPnP mapped TCP %d -> %s:%d" % [port, ext_ip, port]
	_store_result(result)


func _store_result(res: Dictionary) -> void:
	_mutex.lock()
	_pending_result = res
	_has_pending_result = true
	_mutex.unlock()


func _finish_immediate(res: Dictionary) -> void:
	mapping_finished.emit(res)
