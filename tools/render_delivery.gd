# 사용법: SHOT_DIR=/tmp/shots Godot --path . --resolution 720x1280 --script res://tools/render_delivery.gd
# 선물배달 홈·브리핑·선물 부족·결과 화면을 PNG로 저장해 화면을 눈으로 확인합니다.
extends SceneTree
var out := OS.get_environment("SHOT_DIR")

func _initialize() -> void:
	run.call_deferred()

func snap(name: String) -> void:
	for i in range(4):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	game.wallet = preload("res://modes/shared/gift_wallet.gd").new("user://render-wallet-d.cfg")
	root.add_child(game)
	await snap("delivery-home")
	game.show_briefing("jingle")
	await snap("delivery-briefing")
	game.show_briefing("rush")
	await snap("delivery-briefing-rush")
	game.wallet.summary = {"owned": 300000, "ready": 0, "dispatched": 0}
	game.show_briefing("carol")
	await snap("delivery-shortage")
	game.wallet.summary = {"owned": 5000000, "ready": 0, "dispatched": 0}
	game.request_start("carol")
	game.music.stop()
	for i in range(3):
		await process_frame
	game.complete_round()
	await snap("delivery-result")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://render-wallet-d.cfg"))
	quit()
