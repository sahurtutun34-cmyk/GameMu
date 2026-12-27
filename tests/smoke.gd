extends SceneTree
# Прогон глав и концовок без экрана: ловит ошибки скриптов.

var game

func frames(n):
	for i in n:
		await physics_frame
		await process_frame

func _init():
	run()

func run():
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	game.settings_menu(game.main_menu)
	game.change_setting("sens", game.main_menu)
	game.main_menu()
	await frames(10)
	game.new_game()
	await frames(10)
	game.cheat_god = true
	game.cheat_ammo = true
	for chapter in 4:
		print("SMOKE chapter ", chapter)
		game.state = game.fresh_state()
		game.start_chapter(chapter)
		await frames(10)
		for w in ["pistol", "shotgun", "rifle"]:
			game.state.weapons.append(w)
			game.state.weapon = w
			game.state.mags[w] = 3
			game.player.show_weapon()
			game.player.firing = true
			await frames(20)
			game.player.firing = false
			game.player.reload()
			await frames(5)
		for e in get_nodes_in_group("enemies"):
			game.player.global_position = e.global_position + Vector3(0, 0.1, 3)
			game.player.move_input = Vector2(0, -1)
			await frames(30)
			e.hit(99999.0, e.global_position)
			await frames(3)
		game.player.move_input = Vector2.ZERO
		for it in game.interactables.duplicate():
			if it.prompt == "Передатчик":
				continue
			game.player.global_position = it.pos + Vector3(0, -0.9, 0)
			game.use()
			game.resume()
			await frames(2)
		game.pause_menu()
		game.resume()
		game.admin_menu()
		game.resume()
		game.save_game()
		game.load_game()
		await frames(10)
	Engine.time_scale = 30.0
	for kind in ["bad", "good", "secret"]:
		print("SMOKE ending ", kind)
		game.state = game.fresh_state()
		game.play_ending(kind)
		await create_timer(35.0).timeout
	print("SMOKE OK")
	quit()
