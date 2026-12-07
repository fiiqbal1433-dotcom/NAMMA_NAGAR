extends Node
## Client for AI/flood_service.py (OpenVINO, 127.0.0.1 only).
## Starts the service itself if it isn't running. If it can't be reached, falls back to the
## physics rule and SAYS SO in the UI: never pretend the fallback is the AI.

signal risk_ready(risk: PackedFloat32Array, ms: float, source: String)
signal status_changed(info: Dictionary)

const URL := "http://127.0.0.1:8765"
const HEADERS := ["Content-Type: application/json"]

var online := false
var info := {}          # last /health response
var _http_predict: HTTPRequest
var _http_ctrl: HTTPRequest
var _retry: Timer
var _busy := false
var _queued_ward = null
var _service_pid := -1
var _start_attempted := false


func _ready() -> void:
	_http_predict = HTTPRequest.new()
	_http_ctrl = HTTPRequest.new()
	_http_predict.timeout = 5.0
	_http_ctrl.timeout = 15.0  # NPU/GPU compile can take a few seconds
	add_child(_http_predict)
	add_child(_http_ctrl)
	_http_predict.request_completed.connect(_on_predict_done)
	_http_ctrl.request_completed.connect(_on_ctrl_done)
	_retry = Timer.new()
	_retry.wait_time = 2.0
	_retry.timeout.connect(check_health)
	add_child(_retry)
	check_health()


func check_health() -> void:
	if _http_ctrl.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_http_ctrl.request(URL + "/health")


func set_device(device: String) -> void:
	_http_ctrl.cancel_request()
	_http_ctrl.request(URL + "/device", HEADERS, HTTPClient.METHOD_POST, JSON.stringify({"device": device}))


func request_risk(ward) -> void:
	if not online:
		var t := Time.get_ticks_usec()
		var risk: PackedFloat32Array = ward.fallback_risk()
		risk_ready.emit(risk, (Time.get_ticks_usec() - t) / 1000.0, "Fallback rule (AI offline)")
		return
	if _busy:
		_queued_ward = ward  # only the latest state matters
		return
	_busy = true
	var body := JSON.stringify({"features": ward.feature_rows()})
	if _http_predict.request(URL + "/predict", HEADERS, HTTPClient.METHOD_POST, body) != OK:
		_busy = false
		_set_online(false)


func _on_predict_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_online(false)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) == TYPE_DICTIONARY and data.has("risk"):
		risk_ready.emit(PackedFloat32Array(data.risk), float(data.ms), "OpenVINO %s" % data.device)
	if _queued_ward != null:
		var w = _queued_ward
		_queued_ward = null
		request_risk(w)


func _on_ctrl_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var data = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else null
	if code == 200 and typeof(data) == TYPE_DICTIONARY:
		info = data
		_set_online(true)
	elif code == 400 and typeof(data) == TYPE_DICTIONARY:
		info["error"] = str(data.get("detail", "device error"))  # e.g. NPU missing: stay on old device
		status_changed.emit(info)
	else:
		if not _start_attempted:
			_start_service()
		_set_online(false)


func _set_online(value: bool) -> void:
	var changed := value != online
	online = value
	if online:
		_retry.stop()
	elif _retry.is_stopped():
		_retry.start()
	if changed or online:
		status_changed.emit(info if online else {"ok": false})


## Launches the Python service from the repo's .venv (dev layout: GAME/ next to AI/ and .venv/).
func _start_service() -> void:
	_start_attempted = true
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var python := root.path_join(".venv/Scripts/python.exe")
	var script := root.path_join("AI/flood_service.py")
	if not FileAccess.file_exists(python) or not FileAccess.file_exists(script):
		push_warning("AI service not found at %s" % root)
		return
	_service_pid = OS.create_process(python, [script, "--device", "CPU"])


func _exit_tree() -> void:
	if _service_pid > 0:
		OS.kill(_service_pid)
