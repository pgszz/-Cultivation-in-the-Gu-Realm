extends RefCounted

## populationtest 的凡人交易夹具。行商始终由 PopulationSystem 安置和推进。
const TRADER := PopulationSystem.SOUTH_TRADER
var game:Node
var test:RefCounted

func shot(label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_south_trader_"+label+".png")==OK,"southern trader screenshot "+label)

func run(suite:RefCounted) -> void:
	test=suite
	game=suite.game
	var population:PopulationSystem=game.population
	var person:WorldPerson=population.actors[TRADER]
	var inv:Inventory=game.get_node("/root/Inv")
	var village:VillageUI=game.village_ui
	var ui:NpcInspectUI=game.npc_inspect_ui
	var caravan:Dictionary=population.actors.caravan_merchant.save_possessions()
	test.expect(game.player.rank==0 and not person.caravan and not CanonPeople.has(TRADER) and not population.caravan_ids.has(TRADER),"independent local trader available before awakening")
	test.expect(person.save_possessions()=={"items":{"moon_petals":20,"bandage":3,"bamboo_wine":2},"crystals":12},"finite personal supplies and wallet")
	game.player.position=PopulationSystem.site("southland_ledge")
	await test.key(KEY_E)
	test.expect(village.visible and village.mode=="camp","camp centre remains accessible during a trading stop")
	village.close()
	game.player.position=person.position+Vector2(32,32)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0)
	game.fog.reveal(game.player.position,game.fog.radius_world())
	game.world.queue_redraw()
	await shot("camp")
	await test.key(KEY_E)
	var service:Button=village.actions.get_node_or_null("Talk_service")
	test.expect(village.visible and village.mode=="conversation" and service!=null,"E opens the local trader conversation")
	if service==null: return
	await test.click(service)
	test.expect(village.mode=="traveler" and village.caravan_buttons.is_empty() and village.description.text.contains(person.route_names[1]),"itinerary has the next camp and no borrowed caravan stock")
	await shot("route")
	var exchange:Button=null
	for button in village.actions.get_children():
		if button is Button and button.text.contains("买卖"): exchange=button
	test.expect(exchange!=null,"personal trade action available")
	if exchange==null: return
	await test.click(exchange)
	test.expect(ui.visible and ui.person==person and ui.active_tab=="items" and game.paused and ui.item_buttons.size()==3,"original items tab lists the trader's own supplies")
	if not ui.item_buttons.has("moon_petals"): return
	var money:int=game.player.crystals
	var petals:=inv.get_item_count("moon_petals")
	test.expect(ui.item_buttons.moon_petals.disabled and not PersonExchange.trade(game,person,"moon_petals",1,true),"single petals cannot be bought for a pack price")
	await shot("items")
	ui.quantity.value=10
	await test.click(ui.item_buttons.moon_petals)
	test.expect(inv.get_item_count("moon_petals")==petals+10 and game.player.crystals==money-1 and person.carried_items.moon_petals==10 and person.carried_crystals==13,"GUI transfers ten petals for one stone")
	await shot("purchase")
	ui.close()
	test.expect(game._load_save(),"load the immediate purchase save")
	person=population.actors[TRADER]
	test.expect(person.carried_items.moon_petals==10 and person.carried_crystals==13 and inv.get_item_count("moon_petals")==petals+10 and game.player.crystals==money-1 and person.wait_left==18,"reload preserves both sides and the trading stop")
	test.expect(not PersonExchange.trade(game,person,"moon_petals",9,false) and PersonExchange.trade(game,person,"moon_petals",10,false) and game.player.crystals==money,"same packaging applies to sales")
	test.expect(population.buy(person,"moon_petals") and population.buy(person,"moon_petals") and not population.buy(person,"moon_petals") and not person.carried_items.has("moon_petals"),"two packs exhaust stock")
	test.expect(PersonExchange.trade(game,person,"bandage",1,true) and PersonExchange.trade(game,person,"bamboo_wine",1,true) and game.player.crystals==money-7,"existing personal prices for bandage and wine")
	test.expect(population.actors.caravan_merchant.save_possessions()==caravan and game.claimed_camps.is_empty() and game.player.rank==0,"trading leaves the caravan, camp supplies and mortal rank alone")
	var remaining:=person.save_possessions()
	var character_id:String=game.character_id
	game.character_id="missing_profile"
	var result:=PersonExchange.trade(game,person,"bandage",1,true)
	game.character_id=character_id
	test.expect(not result and person.save_possessions()==remaining and game.player.crystals==money-7,"failed save rolls back personal trade")
	person.receive_hit(999,null)
	test.expect(game._load_save(),"reload after trader death")
	person=population.actors[TRADER]
	var grave:=person.position
	for frame in 120: population.tick(0.2)
	test.expect(person.dead and person.position==grave and person.save_possessions()==remaining and not population.buy(person,"bandage"),"dead trader stays put with only unsold goods and cannot trade")
	test.expect(PersonExchange.loot(game,person,"",1,true) and game._load_save(),"collect and reload the actual remaining belongings")
	person=population.actors[TRADER]
	test.expect(person.dead and person.carried_items.is_empty() and person.carried_crystals==0 and not PersonExchange.loot(game,person,"",1,true),"no revival, refill or repeat loot")
