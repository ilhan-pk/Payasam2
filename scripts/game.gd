extends Node
# Game rules and saved state. No drawing and no UI here.

const Data = preload("res://scripts/data.gd")
const L = preload("res://scripts/lang.gd")

signal toast(text)
signal sound(kind)
signal changed
signal expanded
signal served_one
signal stirred
signal day_over(info)

const SAVE_PATH = "user://payasam_save.json"
const SLOT_ORDER = [2, 3, 1, 4, 0, 5]

var money = 100
var earned = 0
var served = 0
var lost = 0
var rating = 3.0
var stage = 0
var unlocked = ["semiya"]
var levels = {}
var pots = {}
var sound_on = true
var lang = "" # empty until the player has chosen
var won = false
var seen_intro = false
var day = 1
var day_time = 0.0
var today = {"served": 0, "lost": 0, "earned": 0}

# Not saved
var no_save = false
var paused = false
var day_waiting = false
var maveli_done = false
var holding = ""
var customers = []
var floaters = []
var speech = {}
var event = {}
var next_id = 1
var spawn_timer = 1.0
var helper_timer = 0.0
var event_timer = 30.0
var save_timer = 0.0
var bus_left = 0
var bus_timer = 0.0
var combo = 0
var combo_timer = 0.0


func _init():
	for key in Data.UPGRADES:
		levels[key] = 0
	for key in Data.ORDER:
		pots[key] = {"stock": 0, "batch": 0, "left": 0.0, "total": 1.0}
	pots["semiya"]["stock"] = 4


# ---------- derived values ----------

func capacity():
	return Data.VESSEL[levels["uruli"]]


func price(key):
	var p = Data.PAYASAM[key]["price"]
	return int(round(p * (1.0 + 0.15 * levels["ghee"]) * (1.0 + 0.1 * stage)))


func cook_time(key):
	return Data.PAYASAM[key]["time"] * Data.STOVE_TIME[levels["stove"]]


func burners():
	return stage + 1


func cooking_count():
	var n = 0
	for key in unlocked:
		if pots[key]["batch"] > 0:
			n += 1
	return n


func queue_size():
	return 3 + levels["bench"]


func cook_glasses(key):
	var need = capacity() - pots[key]["stock"]
	var affordable = int(money / Data.PAYASAM[key]["cost"])
	return maxi(0, mini(need, affordable))


func can_cook(key):
	return pots[key]["batch"] == 0 and cooking_count() < burners() and cook_glasses(key) > 0


func is_onam():
	return day % 5 == 0


func day_goal():
	return mini(6 + day, 18)


func day_bonus():
	return int(day_goal() * price(unlocked.back()) * 0.8)


# ---------- actions ----------

func start_cook(key, quiet = false):
	if not can_cook(key):
		if not quiet:
			if pots[key]["batch"] == 0 and cooking_count() >= burners():
				toast.emit(L.t("All stoves busy! Expand the shop for more."))
			elif pots[key]["stock"] >= capacity():
				toast.emit(L.t("Uruli is already full."))
			elif money < Data.PAYASAM[key]["cost"]:
				toast.emit(L.t("Not enough money for ingredients."))
		return
	var glasses = cook_glasses(key)
	money -= glasses * Data.PAYASAM[key]["cost"]
	var t = cook_time(key)
	pots[key]["batch"] = glasses
	pots[key]["left"] = t
	pots[key]["total"] = t
	if not quiet:
		sound.emit("cook")


func stir(key):
	if pots[key]["batch"] > 0:
		pots[key]["left"] -= 0.4
		sound.emit("stir")
		stirred.emit()


func use_pot(key):
	if pots[key]["batch"] > 0:
		stir(key)
	else:
		start_cook(key)


func pick_topping(key):
	holding = "" if holding == key else key
	sound.emit("stir")


func say(c, text):
	speech = {"id": c["id"], "who": L.t(Data.PEOPLE[c["kind"]]["name"]), "text": L.t(text), "t": 2.8}


func serve(c, by_helper = false):
	if c["state"] != "wait" or c["walk"] > 0.25:
		return
	var pot = pots[c["want"]]
	if pot["stock"] < c["qty"]:
		if not by_helper:
			say(c, "പായസം എവിടെ? (Cook more!)")
			sound.emit("no")
		return
	var person = Data.PEOPLE[c["kind"]]
	pot["stock"] -= c["qty"]
	var pay = price(c["want"]) * c["qty"] * person["pay"]
	if is_onam():
		pay *= 1.25
	var tip = 0.0
	if c["patience"] / c["max"] > 0.6:
		tip = pay * 0.25
		if event.get("type", "") == "rain":
			tip *= 2.0
	combo = combo + 1 if combo_timer > 0.0 else 1
	combo_timer = 6.0
	tip += pay * 0.05 * mini(combo - 1, 5)
	var line = person["yay"].pick_random()
	if c["top"] != "":
		if not by_helper and holding == c["top"]:
			tip += pay * 0.2 + 5.0 * c["qty"]
		else:
			line = Data.TOPPINGS[c["top"]]["miss"]
	if not by_helper:
		holding = ""
	var total = int(round(pay + tip))
	money += total
	earned += total
	served += 1
	today["served"] += 1
	today["earned"] += total
	rating = minf(5.0, rating + (0.4 if person["look"] == "vlogger" else 0.04))
	var label = "+₹%d" % total
	if combo >= 3:
		label += "  x%d!" % combo
	floaters.append({"id": c["id"], "slot": c["slot"], "text": label, "t": 1.3})
	say(c, line)
	c["state"] = "leave"
	c["happy"] = true
	c["leave"] = 0.0
	sound.emit("coin")
	sound.emit("pour")
	if not by_helper:
		served_one.emit()
	if person["look"] == "neta":
		bus_left += 2
		bus_timer = 0.8
		toast.emit(L.t("അണികൾ വരുന്നു! The Neta's followers are coming."))


func buy_upgrade(key):
	var lv = levels[key]
	var costs = Data.UPGRADES[key]["costs"]
	if lv >= costs.size() or money < costs[lv]:
		return
	money -= costs[lv]
	levels[key] = lv + 1
	sound.emit("buy")
	toast.emit(L.t("%s upgraded!") % L.t(Data.UPGRADES[key]["name"]))
	changed.emit()
	save_game()


func unlock_variety(key):
	var info = Data.PAYASAM[key]
	if key in unlocked or stage < info["stage"] or money < info["unlock"]:
		return
	money -= info["unlock"]
	unlocked.append(key)
	sound.emit("buy")
	toast.emit(L.t("New on the menu: %s!") % L.t(info["name"]))
	changed.emit()
	_check_win()
	save_game()


func expand_shop():
	if stage >= Data.STAGES.size() - 1:
		return
	var cost = Data.STAGES[stage + 1]["cost"]
	if money < cost:
		return
	money -= cost
	stage += 1
	sound.emit("buy")
	var extra = L.t("  Customers now ask for പഴം and പപ്പടം!") if stage == 1 else ""
	toast.emit(L.t("Welcome to your %s!") % L.t(Data.STAGES[stage]["name"]) + extra)
	changed.emit()
	expanded.emit()
	_check_win()
	save_game()


func _check_win():
	if not won and stage == Data.STAGES.size() - 1 and unlocked.size() == Data.ORDER.size():
		won = true
		toast.emit(L.t("കേരളത്തിന്റെ പായസ രാജാവ്! You are the Payasam King!"))


# ---------- events ----------

func shoo():
	var type = event.get("type", "")
	if type != "crow" and type != "cow":
		return
	event = {}
	money += 10
	earned += 10
	today["earned"] += 10
	if type == "crow":
		toast.emit(L.t("കാക്ക ഓടി! You saved the payasam. +₹10"))
		sound.emit("crow")
	else:
		toast.emit(L.t("പശു പോയി! The road is clear. +₹10"))
		sound.emit("moo")


func deliver_wedding():
	if event.get("type", "") != "wedding":
		return
	var key = event["want"]
	if pots[key]["stock"] < event["qty"]:
		toast.emit(L.t("Need %d glasses of %s first!") % [event["qty"], L.t(Data.PAYASAM[key]["name"])])
		sound.emit("no")
		return
	pots[key]["stock"] -= event["qty"]
	money += event["reward"]
	earned += event["reward"]
	today["earned"] += event["reward"]
	rating = minf(5.0, rating + 0.3)
	toast.emit(L.t("കല്യാണം ഗംഭീരം! Wedding order paid ₹%d") % event["reward"])
	event = {}
	sound.emit("drum")


func start_random_event():
	var kinds = ["bus", "crow", "rain", "wedding", "elephant", "cow"]
	if levels["helper"] > 0 or levels["machine"] > 0:
		kinds.append("powercut")
	start_event(kinds.pick_random())


func start_event(type):
	if type == "bus":
		event = {"type": type, "time": 9.0}
		bus_left = 4
		bus_timer = 2.5
		toast.emit(L.t("KSRTC bus stopped! Rush time!"))
		sound.emit("horn")
	elif type == "crow":
		event = {"type": type, "time": 6.0, "x": randf_range(-2.0, 2.0)}
		toast.emit(L.t("A crow is eyeing your payasam. TAP IT!"))
		sound.emit("crow")
	elif type == "rain":
		event = {"type": type, "time": 22.0}
		toast.emit(L.t("മഴ! Fewer customers, double tips."))
	elif type == "elephant":
		event = {"type": type, "time": 13.0}
		toast.emit(L.t("ആന! Everyone is busy watching. Nobody gets impatient."))
		sound.emit("trumpet")
	elif type == "cow":
		event = {"type": type, "time": 10.0}
		toast.emit(L.t("A cow is blocking your customers. TAP IT!"))
		sound.emit("moo")
	elif type == "powercut":
		event = {"type": type, "time": 12.0}
		toast.emit(L.t("Current പോയി! Helper and machine are resting."))
		sound.emit("no")
	else:
		var key = unlocked.pick_random()
		var cap = capacity()
		var qty = randi_range(int(cap * 0.6), cap)
		event = {"type": "wedding", "time": 45.0, "want": key, "qty": qty,
			"reward": int(price(key) * qty * 1.8)}
		toast.emit(L.t("കല്യാണ order! Fill it before time runs out."))
		sound.emit("drum")


func _end_event():
	var type = event.get("type", "")
	if type == "crow":
		var full = []
		for key in unlocked:
			if pots[key]["stock"] > 0:
				full.append(key)
		if not full.is_empty():
			var key = full.pick_random()
			var gone = int(ceil(pots[key]["stock"] / 3.0))
			pots[key]["stock"] -= gone
			toast.emit(L.t("The crow took %d glasses. Shameless!") % gone)
	elif type == "wedding":
		toast.emit(L.t("Wedding party bought from the other shop."))
	event = {}


# ---------- simulation ----------

func _free_slot(limit):
	var used = []
	for c in customers:
		used.append(c["slot"])
	for i in range(limit):
		if not SLOT_ORDER[i] in used:
			return SLOT_ORDER[i]
	return -1


func _pick_kind():
	var total = 0.0
	for p in Data.PEOPLE:
		total += p["w"]
	var r = randf() * total
	for i in range(Data.PEOPLE.size()):
		r -= Data.PEOPLE[i]["w"]
		if r <= 0.0:
			return i
	return 0


func spawn_customer(limit, forced = -1):
	var slot = _free_slot(limit)
	if slot < 0:
		return false
	var kind = forced if forced >= 0 else _pick_kind()
	var person = Data.PEOPLE[kind]
	var want = unlocked.pick_random()
	var qty = mini(randi_range(person["min"], person["max"]), capacity())
	var patience = (26.0 + 4.0 * levels["bench"]) * person["patience"]
	var top = ""
	if stage >= 1 and randf() < 0.3:
		top = ["pazham", "pappadam"].pick_random()
	var c = {"id": next_id, "kind": kind, "want": want, "qty": qty, "top": top,
		"patience": patience, "max": patience, "slot": slot, "state": "wait",
		"walk": 1.0, "leave": 0.0, "happy": false}
	next_id += 1
	customers.append(c)
	if randf() < 0.45 or person["look"] == "maveli":
		say(c, person["hi"].pick_random())
	return true


func _process(delta):
	if paused or day_waiting:
		return
	day_time += delta
	var closing = day_time >= Data.DAY_LENGTH

	for key in unlocked:
		var pot = pots[key]
		if pot["batch"] > 0:
			pot["left"] -= delta
			if pot["left"] <= 0.0:
				pot["stock"] += pot["batch"]
				pot["batch"] = 0
				sound.emit("ready")

	combo_timer -= delta
	if not speech.is_empty():
		speech["t"] -= delta
		if speech["t"] <= 0.0:
			speech = {}
	for f in floaters:
		f["t"] -= delta
	floaters = floaters.filter(func(f): return f["t"] > 0.0)

	_update_customers(delta)
	var type = event.get("type", "")

	spawn_timer -= delta
	if spawn_timer <= 0.0 and not closing and type != "cow":
		spawn_customer(queue_size())
		var wait = Data.SPAWN_TIME[levels["board"]] * (1.3 - rating * 0.1) / (1.0 + 0.12 * stage)
		if type == "rain":
			wait *= 1.5
		if is_onam():
			wait *= 0.7
		spawn_timer = wait * randf_range(0.8, 1.2)

	if is_onam() and not maveli_done and day_time > 25.0 and not closing:
		if spawn_customer(6, Data.PEOPLE.size() - 1):
			maveli_done = true
			toast.emit(L.t("മാവേലി വന്നു! Serve the king for 5x pay."))
			sound.emit("drum")

	if bus_left > 0 and not closing:
		bus_timer -= delta
		if bus_timer <= 0.0:
			bus_timer = 0.6
			bus_left -= 1
			spawn_customer(6)

	if type != "powercut":
		if levels["helper"] > 0:
			helper_timer -= delta
			if helper_timer <= 0.0 and _helper_serve():
				helper_timer = Data.HELPER_TIME[levels["helper"]]
		if levels["machine"] > 0:
			for key in unlocked:
				if pots[key]["stock"] <= capacity() * 0.35 and can_cook(key):
					start_cook(key, true)

	if not event.is_empty():
		event["time"] -= delta
		if event["time"] <= 0.0:
			_end_event()
	elif served >= 5 and not closing:
		event_timer -= delta
		if event_timer <= 0.0:
			event_timer = randf_range(25.0, 40.0)
			start_random_event()

	_rescue_if_broke()

	save_timer += delta
	if save_timer >= 5.0:
		save_timer = 0.0
		save_game()

	if closing and (customers.is_empty() or day_time >= Data.DAY_LENGTH + 12.0):
		_end_day()


func _end_day():
	var info = {"day": day, "served": today["served"], "lost": today["lost"],
		"earned": today["earned"], "goal": day_goal(), "bonus": 0}
	if today["served"] >= day_goal():
		info["bonus"] = day_bonus()
		money += info["bonus"]
		earned += info["bonus"]
	customers = []
	floaters = []
	speech = {}
	event = {}
	holding = ""
	bus_left = 0
	combo = 0
	day += 1
	day_time = 0.0
	today = {"served": 0, "lost": 0, "earned": 0}
	maveli_done = false
	spawn_timer = 1.5
	day_waiting = true
	save_game()
	sound.emit("drum")
	day_over.emit(info)


func next_day():
	day_waiting = false
	if is_onam():
		toast.emit(L.t("ഓണാശംസകൾ! Onam rush, 25% more pay."))


func _update_customers(delta):
	var distracted = event.get("type", "") == "elephant"
	for c in customers:
		c["walk"] = maxf(0.0, c["walk"] - delta * 0.65)
		if c["state"] == "wait":
			if not distracted:
				c["patience"] -= delta
			if c["patience"] <= 0.0:
				c["state"] = "leave"
				lost += 1
				today["lost"] += 1
				combo = 0
				rating = maxf(1.0, rating - 0.15)
				say(c, Data.ANGRY.pick_random())
				sound.emit("no")
		else:
			c["leave"] += delta
	customers = customers.filter(func(c): return c["leave"] < 2.6)


func _helper_serve():
	var best = null
	for c in customers:
		if c["state"] != "wait" or c["walk"] > 0.0 or pots[c["want"]]["stock"] < c["qty"]:
			continue
		# Leave topping orders for the player unless the customer is about to go.
		if c["top"] != "" and c["patience"] / c["max"] > 0.4:
			continue
		if c["kind"] == Data.PEOPLE.size() - 1:
			continue
		if best == null or c["patience"] < best["patience"]:
			best = c
	if best == null:
		return false
	serve(best, true)
	return true


func _rescue_if_broke():
	# The player must never be stuck with no money and no payasam.
	if money >= Data.PAYASAM["semiya"]["cost"] or cooking_count() > 0:
		return
	for key in unlocked:
		if pots[key]["stock"] > 0:
			return
	pots["semiya"]["batch"] = 4
	pots["semiya"]["left"] = 4.0
	pots["semiya"]["total"] = 4.0
	toast.emit(L.t("Ammachi gave you free semiya. Don't waste it!"))


# ---------- save / load ----------

func save_game():
	if no_save:
		return
	var stocks = {}
	for key in Data.ORDER:
		# A batch still on the stove is already paid for, so keep it.
		stocks[key] = pots[key]["stock"] + pots[key]["batch"]
	var d = {"money": money, "earned": earned, "served": served, "lost": lost,
		"rating": rating, "stage": stage, "unlocked": unlocked, "levels": levels,
		"stocks": stocks, "sound": sound_on, "lang": lang, "won": won, "intro": seen_intro,
		"day": day, "day_time": day_time, "today": today}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_game():
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	money = int(d.get("money", money))
	earned = int(d.get("earned", 0))
	served = int(d.get("served", 0))
	lost = int(d.get("lost", 0))
	rating = float(d.get("rating", 3.0))
	stage = clampi(int(d.get("stage", 0)), 0, Data.STAGES.size() - 1)
	sound_on = bool(d.get("sound", true))
	lang = str(d.get("lang", ""))
	won = bool(d.get("won", false))
	seen_intro = bool(d.get("intro", false))
	day = maxi(1, int(d.get("day", 1)))
	day_time = float(d.get("day_time", 0.0))
	var saved_today = d.get("today", {})
	for key in today:
		today[key] = int(saved_today.get(key, 0))
	unlocked = []
	for key in d.get("unlocked", ["semiya"]):
		if key in Data.PAYASAM:
			unlocked.append(key)
	if unlocked.is_empty():
		unlocked = ["semiya"]
	var saved_levels = d.get("levels", {})
	for key in Data.UPGRADES:
		levels[key] = clampi(int(saved_levels.get(key, 0)), 0, Data.UPGRADES[key]["costs"].size())
	var stocks = d.get("stocks", {})
	for key in Data.ORDER:
		pots[key]["stock"] = int(stocks.get(key, 0))


func reset_game():
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
