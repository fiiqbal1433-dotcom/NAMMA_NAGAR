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
var _latest_ward = null
var _service_pid := -1
var _start_attempted := false
var _launch_count := 0
var _retry_after := 0


func _ready() -> void:
	_http_predict = HTTPRequest.new()
	_http_ctrl = HTTPRequest.new()
	_http_predict.timeout = 5.0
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
		_http_ctrl.timeout = 2.0   # a closed port should fail fast so we can start the service
		_http_ctrl.request(URL + "/health")


func set_device(device: String) -> void:
	_http_ctrl.cancel_request()
	_http_ctrl.timeout = 15.0      # NPU/GPU compile can take a few seconds
	_http_ctrl.request(URL + "/device", HEADERS, HTTPClient.METHOD_POST, JSON.stringify({"device": device}))


func request_risk(ward) -> void:
	_latest_ward = ward
	if not online:
		_queued_ward = null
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
		request_risk(ward)


func _on_predict_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not online:
		_set_online(false)
		if _latest_ward != null:
			request_risk(_latest_ward)
		return
	# A newer action arrived while this request was in flight. Never publish stale risk.
	if _queued_ward != null:
		var w = _queued_ward
		_queued_ward = null
		request_risk(w)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) == TYPE_DICTIONARY and data.has("risk") and data.risk is Array and data.risk.size() == 1024 and data.has("ms") and data.has("device"):
		risk_ready.emit(PackedFloat32Array(data.risk), float(data.ms), "OpenVINO %s" % data.device)
	else:
		_set_online(false)
		if _latest_ward != null:
			request_risk(_latest_ward)


func _on_ctrl_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var data = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else null
	if code == 200 and typeof(data) == TYPE_DICTIONARY:
		info = data
		_set_online(true)
	elif code == 400 and typeof(data) == TYPE_DICTIONARY:
		info["error"] = str(data.get("detail", "device error"))  # e.g. NPU missing: stay on old device
		status_changed.emit(info)
	else:
		# A previously running ward service may exit with a second game window.
		if _service_pid>0 and not OS.is_process_running(_service_pid):
			_service_pid = -1
			_start_attempted = false
		if not _start_attempted and _launch_count<3 and Time.get_ticks_msec()>=_retry_after:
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
	_launch_count += 1
	_retry_after = Time.get_ticks_msec()+5000
	var root := (ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()).path_join("..").simplify_path()
	var python := root.path_join(".venv/Scripts/python.exe") if OS.has_feature("editor") else root.path_join("runtime/python.exe")
	var script := root.path_join("AI/flood_service.py")
	if not FileAccess.file_exists(python) or not FileAccess.file_exists(script):
		push_warning("AI service not found at %s" % root)
		return
	_service_pid = OS.create_process(python, [script, "--device", "CPU"])
	if _service_pid<=0:
		_start_attempted = false


func prepare_shutdown() -> void:
	if is_instance_valid(_retry):
		_retry.stop()
	if is_instance_valid(_http_predict):
		_http_predict.cancel_request()
	if is_instance_valid(_http_ctrl):
		_http_ctrl.cancel_request()
	_queued_ward = null
	_latest_ward = null
	_busy = false

func _exit_tree() -> void:
	if _service_pid > 0 and OS.is_process_running(_service_pid):
		# .venv\Scripts\python.exe is a launcher that spawns the real interpreter as a child,
		# so OS.kill() alone leaves the service running. Kill the whole tree on Windows.
		if OS.get_name() == "Windows":
			OS.execute("taskkill", ["/PID", str(_service_pid), "/T", "/F"])
		else:
			OS.kill(_service_pid)
