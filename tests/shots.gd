extends SceneTree
# Снимки экрана для проверки картинки в CI.

var game

func frames(n):
	for i in n:
		await process_frame

func shot(title):
	await frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % title)
	print("SHOT ", title)

func _init():
	run()

func run():
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await shot("01_menu")
	game.new_game()
	game.cheat_god = true
	await create_timer(1.2).timeout
	await shot("02_start")
	for w in ["pistol", "shotgun", "rifle"]:
		game.state.weapons.append(w)
		game.state.weapon = w
		game.state.mags[w] = 6
		game.state.ammo[w] = 30
		game.player.show_weapon()
		await create_timer(0.6).timeout
		await shot("03_" + w)
	for e in get_nodes_in_group("enemies"):
		game.player.global_position = e.global_position + Vector3(0, 0.1, 3.5)
		game.player.rotation = Vector3.ZERO
		await create_timer(0.5).timeout
		await shot("04_enemy")
		break
	for i in [1, 2, 3]:
		game.state = game.fresh_state()
		game.start_chapter(i)
		await create_timer(1.2).timeout
		await shot("05_chapter%d" % i)
	game.state = game.fresh_state()
	game.play_ending("secret")
	await create_timer(2.0).timeout
	await shot("06_ending")
	quit()
