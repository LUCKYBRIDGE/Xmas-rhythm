extends RefCounted

static func run(game, check: Callable) -> void:
	var shown: Array = []
	var observe := func(details): shown.append(details)
	game.delivery_arrived.connect(observe)
	game.destination = {"areaId": "410", "name": "대한민국", "sent": 0, "target": 5000}
	var arrival := {"areaId": "410", "amount": 2500, "sent": 5000, "target": 5000, "completed": true, "firstArrival": false}
	var receipt := {"arrival": arrival, "gifts": 10000, "balances": {"ready": 7500}}
	var token: int = game.run_token
	game.on_round_settled({"ok": false}, 1, token)
	game.on_round_settled({"ok": true, "receipt": {"gifts": 10000}}, 1, token)
	game.on_round_settled({"ok": true, "receipt": receipt.merged({"replayed": true})}, 1, token)
	game.on_round_settled({"ok": true, "receipt": receipt}, 1, token - 1)
	game.intermission.hide()
	game.on_round_settled({"ok": true, "receipt": receipt}, 1, token)
	game.intermission.show()
	var empty := arrival.merged({"amount": 0, "sent": 0, "completed": false}, true)
	check.call(shown.is_empty(), "No arrival for failed, undirected, replayed, stale or hidden receipts")
	game.on_round_settled({"ok": true, "receipt": {"arrival": empty, "gifts": 0}}, 0, token)
	check.call(shown.is_empty() and game.result_wallet.text.contains("그대로") and not game.result_wallet.text.contains("모두 받았어요"),
		"A song that loaded no gifts goes straight to its result, says the stock is untouched and gives no completion credit")
	check.call(not game.result_world_button.visible, "Nothing to watch on the map after an empty run")
	game.run_token += 1
	token = game.run_token
	game.on_round_settled({"ok": true, "receipt": receipt}, 1, token)
	game.on_round_settled({"ok": true, "receipt": receipt}, 1, token)
	check.call(shown.size() == 1 and shown[0] == arrival.merged({"name": "대한민국", "reducedMotion": game.reduced_effects, "heldForLater": 7500}),
		"Show the committed amount once, even when the load overflowed the destination")
	check.call(game.intermission.visible and game.result_wallet.text.contains("선물 2,500개 도착")
		and game.result_wallet.text.contains("남은 7,500개는 지도에서 보낼 수 있어요")
		and game.result_wallet.text.contains("연주에 쓴 선물 1만개"),
		"The song result distinguishes the arrived, overflow and spent amounts from the same receipt")
	game.run_token += 1
	var full := {"areaId": "336", "name": "바티칸", "sent": 52, "target": 52}
	game.destination = full
	var full_arrival := {"areaId": "336", "amount": 0, "sent": 52, "target": 52}
	game.on_round_settled({"ok": true, "receipt": {"arrival": full_arrival, "gifts": 10000}}, 1, game.run_token)
	check.call(shown.size() == 2 and shown[-1].get("areaId") == "336" and shown[-1].get("amount") == 0,
		"A completed Vatican still opens its location when the song earns gifts for the shared sack")
	game.delivery_arrived.disconnect(observe)
	game.destination = {}
