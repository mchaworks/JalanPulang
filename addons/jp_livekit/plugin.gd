@tool
extends EditorPlugin

var export := AndroidJar.new()

func _enter_tree() -> void: add_export_plugin(export)
func _exit_tree() -> void: remove_export_plugin(export)

class AndroidJar extends EditorExportPlugin:
	func _get_name() -> String: return "JPLiveKit"
	func _supports_platform(platform: EditorExportPlatform) -> bool: return platform is EditorExportPlatformAndroid
	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["godot-livekit/bin/libwebrtc.jar"])
