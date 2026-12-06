extends SceneTree
## Visual smoke test: renders the key screens and saves PNGs for inspection.
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/screenshot.gd

const OUT := "/tmp/shots"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_shot("01_leader_select")

	var ls0 = main.current_scene
	ls0.open_tutorial()
	await process_frame
	_shot("01b_tut_loop")
	ls0.tut._on_next()
	await process_frame
	_shot("01c_tut_nuke")
	ls0.tut._on_next()
	await process_frame
	_shot("01d_tut_diplomacy")
	ls0.tut._on_next()
	await process_frame
	_shot("01e_tut_controls")
	ls0.tut._on_back()
	await process_frame

	# Hotseat: 2 humans + 3 AI.
	main._on_game_requested(["raygun", "castro", "mao", "farmer", "ghanji"], [true, true, false, false, false], 42)
	await process_frame
	_shot("02_pass")

	main._on_pass_ready()
	await process_frame
	_shot("03_diplomacy")

	var d0 = main.current_scene
	d0._on_view(1)  # idle enemy view shows a catchphrase in the cream box
	await process_frame
	_shot("03b_enemy_quote")
	d0._on_view(0)
	await process_frame

	var st = d0.flow.state
	var orig_cities = st.nations[0]["cities"].duplicate()
	st.nations[0]["cities"] = [3, 8, 15, 25, 40]
	d0.refresh()
	await process_frame
	_shot("03c_city_tiers")
	st.nations[0]["cities"] = [0, 60, 5, 5, 5]
	st.nations[0]["domed"][1] = true
	d0.refresh()
	await process_frame
	_shot("03d_crater_dome")
	st.nations[0]["cities"] = orig_cities
	st.nations[0]["domed"][1] = false
	d0.refresh()
	await process_frame

	var d = main.current_scene
	d._on_action("propaganda")
	d._on_view(1)  # view Castro
	await process_frame
	_shot("04_targeting")
	d._on_city(0)
	await process_frame
	d._on_action("build")
	await process_frame
	_shot("05_picker")
	d._on_pick(3)  # Pacifier
	await process_frame
	_shot("06_planned")
	d._on_commit()
	await process_frame
	_shot("07_pass_second_human")

	main._on_pass_ready()
	await process_frame
	var d2 = main.current_scene
	d2._on_action("pass")
	d2._on_commit()
	await process_frame
	for i in 40:
		await process_frame
	_shot("08_monitor_mid")

	var m = main.current_scene
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	m._on_any_click(click)  # fast-forward
	await process_frame
	await process_frame
	_shot("09_monitor_full")
	m.continue_btn.pressed.emit()
	await process_frame
	_shot("10_turn2_pass")

	# Force the game-over screen for visual check.
	main.flow.state.game_over = true
	main.flow.state.winner = 1
	main.flow.phase = "game_over"
	main._next_phase()
	await process_frame
	_shot("11_game_over")
	print("screenshots saved to ", OUT)
	quit()


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + "/" + name + ".png")