class_name ShopArt
extends RefCounted

static var item_atlas: Texture2D = preload("res://assets/art/items.png")
static var customer_atlas: Texture2D = preload("res://assets/art/customers.png")

static func icon(index: int) -> AtlasTexture:
	var atlas = AtlasTexture.new()
	atlas.atlas = item_atlas
	atlas.region = Rect2((index % 6)*209, (index / 6)*209, 209, 209)
	atlas.filter_clip = true
	return atlas

static func portrait(index: int) -> AtlasTexture:
	var atlas = AtlasTexture.new()
	atlas.atlas = customer_atlas
	atlas.region = Rect2((index % 4)*443.5, (index / 4)*443.5, 443.5, 443.5)
	atlas.filter_clip = true
	return atlas
