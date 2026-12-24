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
	check(game.state == game.GameState.MENU, "starts in MENU")
	check(game.world_root != null, "menu world built")
	check(game.hud != null, "hud created")

	game.start_game(0, "sd", "medium")
	await process_frame
	check(game.state == game.GameState.PLAYING, "SD round playing")
	check(game.player != null and game.player.alive, "player spawned")
	check(game.allies.size() == 2, "2 allies spawned")
	check(game.enemies.size() == 5, "5 enemies spawned")
	check(game.bomb != null, "bomb spawned")
	await frames(240)
	check(game.navigation != null, "navigation graph built")
	check(game.player != null and is_instance_valid(game.player), "player still valid after AI combat")

	var enemy = game.enemies[0]
	var hp_before: float = enemy.health
	enemy.take_damage(30.0, game.player)
	check(enemy.health == hp_before - 30.0, "enemy takes damage")
	game.player.take_damage(20.0, enemy)
	check(game.player.health == 80.0, "player takes damage")

	game.bomb.pick_up(game.player)
	check(game.bomb.carrier == game.player, "player picks up bomb")
	game.player.global_position = game.map_data.sites[0].position
	for i in range(40):
		game.update_player_interaction(game.player, 0.1, true)
	check(game.bomb.planted, "bomb planted at site after hold")
	game.bomb.defuse_bomb()
	check(game.state == game.GameState.ROUND_OVER, "defuse ends round for defenders")

	game.next_round()
	await process_frame
	check(game.state == game.GameState.PLAYING, "next round starts")
	check(game.round_number == 2, "round number increments")

	game.end_round(0)
	game.return_to_menu()
	await process_frame
	check(game.state == game.GameState.MENU, "return to menu works")

	game.start_game(1, "tdm", "hard")
	await process_frame
	check(game.state == game.GameState.PLAYING, "TDM on map 2 playing")
	check(game.bomb == null, "no bomb in TDM")
	await frames(120)
	var score_before: int = game.scores[0]
	game.on_enemy_died(game.enemies[0], game.player)
	check(game.scores[0] == score_before + 1, "TDM kill scores")
	check(game.respawn_queue.size() == 1, "TDM enemy queued for respawn")

	game.pause_game()
	check(game.state == game.GameState.PAUSED, "pause works")
	game.resume_game()
	check(game.state == game.GameState.PLAYING, "resume works")

	game.return_to_menu()
	await process_frame
	print("SMOKE RESULT: ", "ALL PASS" if failures.is_empty() else str(failures.size()) + " FAILURES")
	quit(0 if failures.is_empty() else 1)
