extends Node
## Autoload. Godot only builds wireframe meshes for the wireframe debug view if asked before any mesh
## loads, so a render that needs the wireframe view passes --wire on the command line.

func _init() -> void:
	if "--wire" in OS.get_cmdline_user_args():
		RenderingServer.set_debug_generate_wireframes(true)
