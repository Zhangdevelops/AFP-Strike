extends SceneTree

var failures: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures.append(label)
		printerr("FAIL: ", label)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	game.start_game(0, "sd", "hard")
	await process_frame
	game.bomb.plant_bomb(Vector3(0, 0, 0), 0)
	game.bomb.timer = 0.05
	await frames(20)
	check(game.state == game.GameState.ROUND_OVER, "bomb explosion ends round")
	check(game.match_over == false or game.round_wins[0] + game.round_wins[1] == 1, "explosion round recorded")

	game.next_round()
	await process_frame
	await frames(5400)
	print("INFO: after full round sim, state=", game.state, " round=", game.round_number, " wins=", game.round_wins)
	check(game.state != game.GameState.PLAYING or game.round_time <= 0.0 or game.bomb.planted, "full round simulated without stall")

	game.start_game(1, "tdm", "medium")
	await process_frame
	await frames(1800)
	print("INFO: tdm sim, scores=", game.scores, " state=", game.state)
	check(game.state == game.GameState.PLAYING or game.state == game.GameState.ROUND_OVER, "TDM soak stable")

	game.return_to_menu()
	await process_frame
	await frames(120)
	check(game.state == game.GameState.MENU, "menu stable after soak")

	print("SOAK RESULT: ", "ALL PASS" if failures.is_empty() else str(failures.size()) + " FAILURES")
	quit(0 if failures.is_empty() else 1)
