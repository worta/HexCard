extends Node

const GITHUB_LATEST_URL := "https://api.github.com/repos/worta/HexCard/releases/latest"
const UPDATE_DIR := "user://update"
const UPDATE_ZIP_PATH := "user://update/HexCard.zip"
const UPDATE_SCRIPT_PATH := "user://update/apply_update.ps1"

signal update_available(info: Dictionary)
signal up_to_date(current_ver: String)
signal check_failed(reason: String)

var _startup_checked: bool = false
var _dismissed_for_session: bool = false
var _is_checking: bool = false
var _is_downloading: bool = false
var _latest_info: Dictionary = {}

var _check_http: HTTPRequest = null
var _dl_http: HTTPRequest = null
var _modal_layer: CanvasLayer = null
var _progress_bar: ProgressBar = null
var _status_lbl: Label = null
var _update_btn: Button = null
var _later_btn: Button = null

func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.1.0"))

static func parse_semver(ver: String) -> Array[int]:
	var s := ver.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var dash := s.find("-")
	if dash >= 0:
		s = s.substr(0, dash)
	var parts := s.split(".")
	var out: Array[int] = [0, 0, 0]
	for i in range(mini(3, parts.size())):
		var digits := ""
		for ch in parts[i]:
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		if digits != "":
			out[i] = int(digits)
	return out

static func is_newer_version(latest: String, current: String) -> bool:
	var a := parse_semver(latest)
	var b := parse_semver(current)
	for i in range(3):
		if a[i] > b[i]:
			return true
		if a[i] < b[i]:
			return false
	return false

static func parse_release_payload(parsed: Dictionary, current_ver: String) -> Dictionary:
	var tag := str(parsed.get("tag_name", "")).strip_edges()
	if tag == "" or bool(parsed.get("draft", false)) or bool(parsed.get("prerelease", false)):
		return {}
	var dl_url := ""
	var asset_size := 0
	var assets = parsed.get("assets", [])
	if assets is Array:
		for a in assets:
			if a is Dictionary and str(a.get("name", "")).to_lower().ends_with(".zip"):
				dl_url = str(a.get("browser_download_url", ""))
				asset_size = int(a.get("size", 0))
				break
	return {
		"tag": tag,
		"name": str(parsed.get("name", tag)),
		"body": str(parsed.get("body", "")),
		"html_url": str(parsed.get("html_url", "https://github.com/worta/HexCard/releases/latest")),
		"download_url": dl_url,
		"asset_size": asset_size,
		"is_newer": is_newer_version(tag, current_ver),
	}

func check_on_startup() -> void:
	if _startup_checked or _dismissed_for_session:
		return
	if DisplayServer.get_name() == "headless":
		return
	_startup_checked = true
	check_for_updates(false)

func check_for_updates(manual: bool = false) -> void:
	if _is_checking or _is_downloading:
		return
	if DisplayServer.get_name() == "headless":
		return
	_is_checking = true
	if _check_http != null and is_instance_valid(_check_http):
		_check_http.queue_free()
	_check_http = HTTPRequest.new()
	_check_http.timeout = 8.0
	add_child(_check_http)
	_check_http.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray):
		_on_check_completed(result, code, body, manual)
	)
	var headers := PackedStringArray([
		"User-Agent: HexCard-Updater",
		"Accept: application/vnd.github+json",
	])
	var err := _check_http.request(GITHUB_LATEST_URL, headers)
	if err != OK:
		_is_checking = false
		if manual:
			check_failed.emit("Could not start update request (err %d)." % err)

func _on_check_completed(result: int, code: int, body: PackedByteArray, manual: bool) -> void:
	_is_checking = false
	if _check_http != null and is_instance_valid(_check_http):
		_check_http.queue_free()
		_check_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if manual:
			check_failed.emit("GitHub check failed (HTTP %d)." % code)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		if manual:
			check_failed.emit("Invalid GitHub release response.")
		return
	var info := parse_release_payload(parsed, get_current_version())
	if info.is_empty():
		if manual:
			up_to_date.emit(get_current_version())
		return
	_latest_info = info
	if bool(info.get("is_newer", false)):
		update_available.emit(info)
		if manual or not _dismissed_for_session:
			open_update_modal(info)
	else:
		if manual:
			up_to_date.emit(get_current_version())

func open_update_modal(info: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if _modal_layer != null and is_instance_valid(_modal_layer):
		_modal_layer.queue_free()

	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 55
	add_child(_modal_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.82)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(640, 440)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "UPDATE AVAILABLE: %s" % str(info.get("tag", "New Version"))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(1.0, 0.88, 0.44)
	vb.add_child(hdr)

	var sub := Label.new()
	sub.theme_type_variation = &"MutedLabel"
	var sz_mb := float(int(info.get("asset_size", 0))) / (1024.0 * 1024.0)
	var size_txt := "  •  %.1f MB" % sz_mb if sz_mb > 0.1 else ""
	sub.text = "Current: v%s  →  Latest: %s%s" % [get_current_version(), str(info.get("tag", "")), size_txt]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 210)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var notes_lbl := Label.new()
	notes_lbl.text = str(info.get("body", "A new release of HexCard is available on GitHub."))
	notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_lbl.add_theme_font_size_override("font_size", 16)
	scroll.add_child(notes_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.visible = false
	_progress_bar.custom_minimum_size = Vector2(0, 24)
	vb.add_child(_progress_bar)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 15)
	_status_lbl.modulate = Color(0.86, 0.90, 0.98)
	vb.add_child(_status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var is_editor := OS.has_feature("editor")
	var has_zip := str(info.get("download_url", "")) != ""

	_update_btn = Button.new()
	_update_btn.theme_type_variation = &"AccentButton"
	_update_btn.custom_minimum_size = Vector2(240, 48)
	if is_editor or not has_zip or OS.get_name() != "Windows":
		_update_btn.text = "Open Release Page"
		_update_btn.pressed.connect(func():
			OS.shell_open(str(info.get("html_url", "https://github.com/worta/HexCard/releases/latest")))
		)
	else:
		_update_btn.text = "Update & Restart"
		_update_btn.pressed.connect(func(): _start_download_and_apply(info))
	btn_row.add_child(_update_btn)

	_later_btn = Button.new()
	_later_btn.theme_type_variation = &"SecondaryButton"
	_later_btn.text = "Later"
	_later_btn.custom_minimum_size = Vector2(140, 48)
	_later_btn.pressed.connect(func():
		_dismissed_for_session = true
		if _dl_http != null and is_instance_valid(_dl_http):
			_dl_http.cancel_request()
			_dl_http.queue_free()
			_dl_http = null
		_is_downloading = false
		if _modal_layer != null and is_instance_valid(_modal_layer):
			_modal_layer.queue_free()
			_modal_layer = null
	)
	btn_row.add_child(_later_btn)

func _process(_delta: float) -> void:
	if _is_downloading and _dl_http != null and is_instance_valid(_dl_http) and _progress_bar != null:
		var got := _dl_http.get_downloaded_bytes()
		var tot := _dl_http.get_body_size()
		if tot <= 0:
			tot = int(_latest_info.get("asset_size", 0))
		if tot > 0:
			var pct := clampf(float(got) * 100.0 / float(tot), 0.0, 100.0)
			_progress_bar.value = pct
			if _status_lbl != null:
				_status_lbl.text = "Downloading update... %.1f / %.1f MB (%d%%)" % [float(got) / 1048576.0, float(tot) / 1048576.0, roundi(pct)]

func _start_download_and_apply(info: Dictionary) -> void:
	if _is_downloading:
		return
	var dl_url := str(info.get("download_url", ""))
	if dl_url == "":
		OS.shell_open(str(info.get("html_url", "https://github.com/worta/HexCard/releases/latest")))
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPDATE_DIR))
	if FileAccess.file_exists(UPDATE_ZIP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_ZIP_PATH))

	_is_downloading = true
	if _update_btn != null:
		_update_btn.disabled = true
	if _progress_bar != null:
		_progress_bar.visible = true
		_progress_bar.value = 0.0
	if _status_lbl != null:
		_status_lbl.text = "Connecting to GitHub..."

	if _dl_http != null and is_instance_valid(_dl_http):
		_dl_http.queue_free()
	_dl_http = HTTPRequest.new()
	_dl_http.download_file = UPDATE_ZIP_PATH
	_dl_http.timeout = 180.0
	add_child(_dl_http)
	_dl_http.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, _body: PackedByteArray):
		_on_download_completed(result, code, info)
	)
	var err := _dl_http.request(dl_url, PackedStringArray(["User-Agent: HexCard-Updater"]))
	if err != OK:
		_is_downloading = false
		if _update_btn != null:
			_update_btn.disabled = false
		if _status_lbl != null:
			_status_lbl.text = "Failed to start download (err %d)." % err

func _on_download_completed(result: int, code: int, info: Dictionary) -> void:
	_is_downloading = false
	if _dl_http != null and is_instance_valid(_dl_http):
		_dl_http.queue_free()
		_dl_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		if _update_btn != null:
			_update_btn.disabled = false
		if _status_lbl != null:
			_status_lbl.text = "Download failed (HTTP %d). Try opening the release page." % code
		return

	var expected_sz := int(info.get("asset_size", 0))
	var global_zip := ProjectSettings.globalize_path(UPDATE_ZIP_PATH)
	var f := FileAccess.open(UPDATE_ZIP_PATH, FileAccess.READ)
	var actual_sz := f.get_length() if f != null else 0
	if f != null:
		f.close()
	if actual_sz <= 1024 or (expected_sz > 0 and actual_sz != expected_sz):
		if _update_btn != null:
			_update_btn.disabled = false
		if _status_lbl != null:
			_status_lbl.text = "Downloaded file size mismatch. Please retry or download manually."
		return

	if _progress_bar != null:
		_progress_bar.value = 100.0
	if _status_lbl != null:
		_status_lbl.text = "Applying update and restarting..."

	var ps_script := """param(
  [int]$OldPid,
  [string]$ZipPath,
  [string]$InstallDir,
  [string]$ExePath
)
$ErrorActionPreference = 'Stop'
for ($i = 0; $i -lt 60; $i++) {
  if (-not (Get-Process -Id $OldPid -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 250
}
$stage = Join-Path ([System.IO.Path]::GetDirectoryName($ZipPath)) 'staging'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
Expand-Archive -Path $ZipPath -DestinationPath $stage -Force
Copy-Item -Path (Join-Path $stage '*') -Destination $InstallDir -Recurse -Force
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $ZipPath -Force -ErrorAction SilentlyContinue
Start-Process -FilePath $ExePath -WorkingDirectory $InstallDir
"""
	var sf := FileAccess.open(UPDATE_SCRIPT_PATH, FileAccess.WRITE)
	if sf == null:
		if _status_lbl != null:
			_status_lbl.text = "Could not write updater script; opening release page."
		OS.shell_open(str(info.get("html_url", "https://github.com/worta/HexCard/releases/latest")))
		return
	sf.store_string(ps_script)
	sf.close()

	var exe_path := OS.get_executable_path()
	var install_dir := exe_path.get_base_dir()
	var ps_path := ProjectSettings.globalize_path(UPDATE_SCRIPT_PATH)
	var pid := OS.get_process_id()
	var launched := OS.create_process("powershell.exe", PackedStringArray([
		"-NoProfile",
		"-ExecutionPolicy", "Bypass",
		"-WindowStyle", "Hidden",
		"-File", ps_path,
		"-OldPid", str(pid),
		"-ZipPath", global_zip,
		"-InstallDir", install_dir,
		"-ExePath", exe_path,
	]))
	if launched <= 0:
		if _status_lbl != null:
			_status_lbl.text = "Could not launch updater; opening release page."
		OS.shell_open(str(info.get("html_url", "https://github.com/worta/HexCard/releases/latest")))
		return
	get_tree().quit()
