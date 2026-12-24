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

	check(game.hud.health_bar != null, "HUD health bar created")
	check(game.hud.score_label != null, "HUD match score label created")
	check(ResourceLoader.exists("res://afp_strike_logo.svg"), "menu logo asset exists")

	game.start_game(0, "sd", "medium")
	await process_frame
	check(game.match_target == 5, "SD match target is 5 rounds")
	check(game.round_wins == [0, 0], "round wins initialized")

	game.player.take_damage(50.0, null)
	check(game.player.health == 50.0, "player damaged to 50")
	game.player.time_since_damage = 5.1
	await frames(30)
	check(game.player.health > 50.0, "player health regenerates after 5s")

	game.round_wins = [4, 0]
	game.end_round(0)
	check(game.round_wins[0] == 5, "round win recorded")
	check(game.match_over, "match over at target")
	check(game.match_winner == 0, "match winner recorded")
	check(game.hud.next_button.text == "NEW MATCH", "round panel offers new match")

	game.next_round()
	await process_frame
	check(game.state == game.GameState.PLAYING, "new match starts after match over")
	check(game.round_number == 1, "match resets round number")
	check(game.round_wins == [0, 0], "match resets round wins")
	check(not game.match_over, "match over flag cleared")

	game.on_enemy_died(game.enemies[0], game.player)
	check(not game.hud.feed.is_empty() and game.hud.feed[0].text.find("YOU") >= 0, "kill feed shows player kill")

	game.start_game(1, "tdm", "easy")
	await process_frame
	check(game.match_target == 3, "TDM match target is 3 rounds")
	game.end_round(1)
	check(game.round_wins[1] == 1, "TDM round win recorded")
	check(not game.match_over, "TDM match continues")

	game.next_round()
	await process_frame
	game.end_round(1)
	check(not game.match_over, "TDM match continues at 2 wins")
	game.next_round()
	await process_frame
	game.end_round(1)
	check(game.match_over and game.match_winner == 1, "TDM match ends at 3 round wins")

	game.return_to_menu()
	await process_frame
	print("V2 SMOKE RESULT: ", "ALL PASS" if failures.is_empty() else str(failures.size()) + " FAILURES")
	quit(0 if failures.is_empty() else 1)
