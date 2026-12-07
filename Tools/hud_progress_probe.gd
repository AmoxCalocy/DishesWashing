extends RefCounted
## Explicitly preloaded by each verifier, independent of cached base scripts.

static func status_card(game: Node, dish: DishBody) -> Node:
	for card: Node in game.get_node("GameHUD/Cleanliness").get_children():
		if card.visible and card.dish_id == dish.instance_id:
			return card
	return null
