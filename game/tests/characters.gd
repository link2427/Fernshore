extends "res://tests/bot.gd"
# parts: reconnect, roster+returning
## Local host simulation. No Steam client or external peer is needed.
const Book := preload("res://scripts/characters.gd")
const ALPHA := "acb00000000000000000000000000001"
const BETA := "acb00000000000000000000000000002"
const GAMMA := "acb00000000000000000000000000003"

func _enter(peer: int, title: String, key: String, selection := "") -> Actor:
	main._welcome(peer,title,main.VERSION,key,selection)
	return main.actors.get(peer)

func _remember(a: Actor, item: String, offset: Vector2, skill: float, name: String) -> Dictionary:
	a.bag = {item:1}
	a.position = main.me.position+offset
	a.goal = a.position
	var pet: Actor = main.animals.make("fernback",a.position+Vector2(0,30))
	main.mod.taming.own(pet,a.character_id)
	pet.mind.name = name
	main.mod.craft.of(a).skills.taming = skill
	main.mod.story.load_player(a,[{"text":name,"who":a.title}])
	return {"id":a.character_id,"title":a.title,"item":item,"at":a.position,"skill":skill,"pet":name}

func _verify(a: Actor, record: Dictionary, where: String) -> void:
	check(where+" identity", a.character_id == record.id)
	check(where+" inventory",a.bag.get(record.item,0)==1 and a.bag.size()==1,a.bag)
	check(where+" position",a.position.is_equal_approx(record.at),a.position)
	check(where+" skills",is_equal_approx(main.mod.craft.skill(a,"taming"),record.skill))
	var pets: Array = main.mod.taming.stats(a)
	check(where+" companion",pets.size()==1 and pets[0][2]==record.pet,pets)
	if pets.size()==1:
		var animal: Actor = main.actors[pets[0][0]]
		check(where+" trust",animal.mind.trust.get(a.character_id)==1. and animal.traits.tame == a.character_id)
	var entries: Array = main.mod.story.save_player(a)
	check(where+" history",entries.size()==1 and entries[0].text==record.pet and entries[0].owner==a.character_id)

func _old_save(number: int, a: Dictionary, b: Dictionary) -> void:
	var old := Saves.read(number)
	old.erase("characters")
	old.host.erase("title")
	var names := {}
	names[a.id] = "Player"
	names[b.id] = "Player 2"
	old.friends = {"Player":old.friends[a.id],"Player 2":old.friends[b.id]}
	for guest: Dictionary in old.friends.values():
		guest.erase("title")
	for beast: Array in old.animals:
		var mind: Dictionary = beast[7]
		if not mind.has("tame"): continue
		var name: String = names[mind.tame.owner]
		mind.tame.owner = name
		mind.trust = {name:1.}
	var objects: Array = old.mods.objects
	objects[1].append([objects[0],"nest",old.host.at,{"eggs":1,"kind":"fernback","owner":"Player","left":150.}])
	objects[0] += 1
	check("write isolated legacy fixture",Saves.write(number,old))

func reconnect() -> void:
	await wait(.1)
	var local: String = main.characters.profile()
	check("profile survives restarting the game",local.length()==32 and Book.new().profile()==local)
	var menu: GameMenu = main.hud.menu
	menu.open("join")
	await get_tree().process_frame
	var previews := menu.find_children("*","Actor",true,false)
	check("Join shows the selected survivor",previews.size()==1 and previews[0].title==menu.who())
	menu.open("appearance")
	await get_tree().process_frame
	check("editor returns to Join",menu.return_page=="join")
	menu.open("join")
	await get_tree().process_frame
	check("appearance closes cleanly",menu.find_children("*","UIAppearance",true,false).is_empty() and is_instance_valid(menu.name_box))
	main.joining = true
	menu.legacy({"prior":"Player 2"})
	menu._review_legacy("prior")
	check("legacy claim requires confirmation",main.characters.choosing and main.characters.claim=="")
	menu._review_legacy(Book.NEW)
	check("starting fresh also requires confirmation",main.characters.choosing and main.characters.claim=="")
	menu._cancel_legacy()
	check("cancel leaves a legacy survivor untouched",not main.joining and not main.characters.choosing)
	main.host_game("Player",4242)
	var number: int = main.number
	var original_host: String = main.me.character_id
	var first := _enter(31,"Player",ALPHA)
	var second := _enter(32,"Player",BETA)
	check("three equal display names",first.title==second.title and first.title==main.me.title)
	check("three distinct IDs",first.character_id!=second.character_id and first.character_id!=original_host and second.character_id!=original_host)
	var a := _remember(first,"axe",Vector2(-42,21),.276,"Holly")
	var b := _remember(second,"spear",Vector2(37,-16),.592,"Briar")
	main._peer_left(31)
	main._peer_left(32)
	first = _enter(34,"River",BETA)
	second = _enter(35,"Rook",ALPHA)
	_verify(first,b,"second guest returning first")
	_verify(second,a,"first guest returning second")
	main.stop()
	await wait(.12)
	main.host_game("New host name",0,number)
	check("host rename retains ID",main.me.character_id==original_host)
	_verify(_enter(42,"Player",ALPHA),a,"reloaded A")
	_verify(_enter(41,"Player",BETA),b,"reloaded B")
	main.stop()
	await wait(.12)
	_old_save(number,a,b)
	main.host_game("Another name",0,number)
	var pending: Dictionary = main.characters.resolve(ALPHA)
	check("old saves require an explicit claim", pending.get("choices",{}).size()==2 and not pending.has("id"))
	a.id = main.characters.legacy_ids["Player"]
	b.id = main.characters.legacy_ids["Player 2"]
	_verify(_enter(51,"New display name",BETA,b.id),b,"claimed B")
	check("claim cannot be repeated by another guest",main.characters.resolve(GAMMA,b.id).has("error"))
	check("fresh starts preserve other saves",main.characters.resolve(GAMMA,Book.NEW).id!=a.id and main.characters.resolve(ALPHA).choices.has(a.id))
	check("pending egg follows the original guest",main.mod.objects.of("nest").any(func(n: Dictionary) -> bool: return n.data.get("owner","")==a.id))
	main.stop()
	await wait(.12)
	main.host_game("New host name",0,number)
	_verify(_enter(66,"B renamed",BETA),b,"claimed B after reload")
	_verify(_enter(65,"A renamed",ALPHA,a.id),a,"offline claim after reload")
	check("bad local profiles cannot match a public ID",main.characters.resolve("").has("error") and main.characters.resolve(a.id).id!=a.id)
	var elsewhere := Book.new()
	elsewhere.start({})
	check("same local profile has independent island IDs",elsewhere.resolve(ALPHA).id!=a.id)
	main.stop()
	Saves.erase(number)
	print("[%s] failures: " % part,fails)
	get_tree().quit(int(fails>0))

## Packet-level check against a legacy island. Both peers use the same test port.
func roster() -> void:
	main.host_game("Player",4242)
	var number: int = main.number
	var a := _remember(_enter(71,"Player",ALPHA),"axe",Vector2(-42,21),.276,"Holly")
	var b := _remember(_enter(72,"Player 2",BETA),"spear",Vector2(37,-16),.592,"Briar")
	main.stop()
	await wait(.13)
	_old_save(number,a,b)
	main.host_game("Player",0,number)
	calm()
	var connected := await until(func() -> bool: return main.players().size()==2,18.)
	check("guest confirmed an old survivor",connected)
	if connected:
		var guest: Actor = main.players()[1]
		check("same display name allowed over LAN",guest.title == main.me.title)
		check("guest owns chosen inventory",guest.bag.has("spear") and not guest.bag.has("axe"))
		var id := guest.character_id
		check("guest disconnected",await until(func() -> bool: return main.players().size()==1))
		var back := await until(func() -> bool: return main.players().size()==2,12.)
		check("renamed guest resumed automatically",back and main.players()[1].title=="Rowan" and main.players()[1].character_id==id)
		await until(func() -> bool: return main.players().size()==1,3.)
	main.stop()
	Saves.erase(number)
	print("[%s] failures: " % part,fails)
	get_tree().quit(int(fails>0))

func returning() -> void:
	await wait(5.)
	main.join_game("Player","127.0.0.1")
	var menu: GameMenu = main.hud.menu
	var offered := await until(func() -> bool: return menu.page=="legacy",10.)
	check("guest offered legacy choices",offered and menu.unclaimed.size()==2)
	if offered:
		menu._review_legacy(menu.unclaimed.find_key("Player 2"))
		menu._confirm_legacy(menu.confirm_id)
		var connected := await until(func() -> bool: return main.playing and have("spear")==1)
		check("guest got the right gear",connected)
		if connected:
			var id: String = main.me.character_id
			check("guest sees the right pet",await until(func() -> bool: return main.mod.taming.mine.size()==1 and main.mod.taming.mine[0][2]=="Briar"))
			main.stop()
			await wait(.85)
			main.join_game("Rowan","127.0.0.1")
			check("same profile rejoins without a second claim",await until(func() -> bool: return main.playing and main.me.character_id==id and have("spear")==1))
	main.stop()
	print("[%s] failures: " % part,fails)
	get_tree().quit(int(fails>0))

func preview() -> void:
	main.hud.menu.open("join")
	await wait(.55)
	await shot("survivor_join")
	main.joining = true
	main.hud.menu.legacy({"a":"Player","b":"Player 2"})
	await wait(.2)
	await shot("survivor_claim")
	print(ProjectSettings.globalize_path("user://survivor_join.png"))
	get_tree().quit()
