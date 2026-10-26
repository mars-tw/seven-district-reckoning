extends Node
## No services or network. The autoload precedes parsing the main scene.
static var _mirror: FileAccess
static func mark(event: String, fields: Dictionary = {}) -> void:
	var record := fields.duplicate()
	record["event"] = event
	record["ticks_ms"] = Time.get_ticks_msec()
	record["utc"] = Time.get_datetime_string_from_system(true, true)
	record["static_memory_bytes"] = OS.get_static_memory_usage()
	var line := "[BOOT] "+JSON.stringify(record)
	print(line)
	if _mirror != null:
		_mirror.store_line(line)
		_mirror.flush()
func _init() -> void:
	# iOS may route engine stdout separately from simctl's native console.
	# Keep a bounded per-launch validation log in this app's own data container.
	if OS.has_feature("boot_validation"): _mirror = FileAccess.open("user://boot-events.log",FileAccess.WRITE)
	mark("autoload_init")
func _ready() -> void:
	mark("autoload_ready", {"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"debug":OS.is_debug_build()})
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if DisplayServer.get_name() != "headless" and ("software" in adapter or "llvmpipe" in adapter or "swiftshader" in adapter):
		configure_software_viewport(get_window())
static func configure_software_viewport(window: Window) -> void:
	# Canvas-items stretching renders every UI layer at the physical Retina
	# resolution. A software adapter needs the existing logical framebuffer
	# scaled to the display instead. Device/DPI layout and GUI input stay intact.
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	mark("software_viewport", {"base_size":str(window.content_scale_size),"native_window_size":str(window.size),"scale_mode":"viewport"})
