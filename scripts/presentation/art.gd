class_name ShopArt
extends RefCounted

static var item_atlas: Texture2D = preload("res://assets/art/items.png")
static var growth_atlas: Texture2D = preload("res://assets/art/trade_growth.png")
static var customer_atlas: Texture2D = preload("res://assets/art/customers.png")

static func icon(index: int) -> AtlasTexture:
	var atlas = AtlasTexture.new()
	if index>=36 and index<=38:
		atlas.atlas=growth_atlas
		var cell: float=growth_atlas.get_width()/3.0
		atlas.region=Rect2((index-36)*cell,0,cell,growth_atlas.get_height())
		atlas.filter_clip=true
		return atlas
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
