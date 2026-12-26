extends RefCounted
# All balancing numbers and text live here. Change these to tune the game.

const ORDER = ["semiya", "parippu", "palada", "ada", "gothambu", "chakka"]

const PAYASAM = {
	"semiya": {"name": "Semiya Payasam", "ml": "സേമിയ", "price": 20, "cost": 5, "time": 6.0,
		"unlock": 0, "stage": 0, "color": Color("#f6e3b0")},
	"parippu": {"name": "Parippu Pradhaman", "ml": "പരിപ്പ്", "price": 30, "cost": 8, "time": 8.0,
		"unlock": 300, "stage": 0, "color": Color("#a8672c")},
	"palada": {"name": "Palada Pradhaman", "ml": "പാലട", "price": 45, "cost": 12, "time": 10.0,
		"unlock": 1200, "stage": 1, "color": Color("#f5c3bd")},
	"ada": {"name": "Ada Pradhaman", "ml": "അട", "price": 60, "cost": 17, "time": 12.0,
		"unlock": 3500, "stage": 1, "color": Color("#6b3514")},
	"gothambu": {"name": "Gothambu Payasam", "ml": "ഗോതമ്പ്", "price": 80, "cost": 22, "time": 14.0,
		"unlock": 9000, "stage": 2, "color": Color("#c4892f")},
	"chakka": {"name": "Chakka Pradhaman", "ml": "ചക്ക", "price": 120, "cost": 32, "time": 16.0,
		"unlock": 18000, "stage": 2, "color": Color("#eda51f")},
}

const STAGES = [
	{"name": "Under-Bridge Stall", "sign": "പാലത്തിനടിയിലെ പായസം", "cost": 0},
	{"name": "Thattukada", "sign": "കുട്ടൻസ് പായസ തട്ടുകട", "cost": 1000},
	{"name": "Payasam Kada", "sign": "ശ്രീ മധുരം പായസക്കട", "cost": 8000},
	{"name": "Payasam Kottaram", "sign": "★ പായസം കൊട്ടാരം ★", "cost": 40000},
]

# Upgrade costs: one entry per level that can be bought.
const UPGRADES = {
	"uruli": {"name": "Bigger Uruli", "desc": "More glasses per pot",
		"costs": [150, 450, 1200, 3000, 7500, 18000]},
	"stove": {"name": "Better Stove", "desc": "Firewood > Gas > Burner > Steam boiler",
		"costs": [200, 800, 3000, 10000]},
	"ghee": {"name": "Ghee & Cashews", "desc": "+15% price per level",
		"costs": [250, 700, 2000, 5500, 14000]},
	"board": {"name": "Malayalam Sign Board", "desc": "More customers come",
		"costs": [120, 500, 1500, 4500, 12000]},
	"bench": {"name": "Wooden Bench", "desc": "Longer queue, more patience",
		"costs": [300, 1500, 6000]},
	"helper": {"name": "Helper Kunjappan", "desc": "Serves customers for you",
		"costs": [1500, 6000, 20000]},
	"machine": {"name": "Auto Stirring Machine", "desc": "Refills low pots by itself",
		"costs": [2500]},
}

const VESSEL = [8, 14, 22, 34, 50, 75, 110]
const STOVE_TIME = [1.0, 0.8, 0.64, 0.5, 0.4]
const SPAWN_TIME = [6.0, 5.0, 4.2, 3.6, 3.0, 2.5]
const HELPER_TIME = [0.0, 4.0, 2.5, 1.4]
const DAY_LENGTH = 110.0

const TOPPINGS = {
	"pazham": {"ml": "പഴം", "name": "Banana", "miss": "പഴം ഇല്ലേ? എന്തൊരു കട!"},
	"pappadam": {"ml": "പപ്പടം", "name": "Pappadam", "miss": "പപ്പടം പൊടിച്ചു കഴിക്കാനായിരുന്നു..."},
}

# w = how often they come. patience and pay are multipliers.
const PEOPLE = [
	{"name": "Thomachayan", "look": "moustache", "shirt": Color("#f4f4f4"), "w": 10.0, "patience": 1.0, "pay": 1.0, "min": 2, "max": 3,
		"hi": ["ഡാ, നല്ല മധുരം വേണം!", "Sugar ഉണ്ട്... സാരമില്ല, താ!"], "yay": ["അടിപൊളി മോനേ!", "ഇത് കലക്കി!"]},
	{"name": "Shantha Chechi", "look": "saree", "shirt": Color("#d6336c"), "w": 10.0, "patience": 1.1, "pay": 1.0, "min": 1, "max": 3,
		"hi": ["മോളുടെ അമ്മായിയമ്മ വരുന്നുണ്ട്!", "അണ്ടിപ്പരിപ്പ് കൂടുതൽ ഇടണേ!"], "yay": ["Recipe പറഞ്ഞു തരുമോ?", "എന്റെ പായസത്തേക്കാൾ കൊള്ളാം!"]},
	{"name": "Kunjumon", "look": "kid", "shirt": Color("#2f9e44"), "w": 8.0, "patience": 0.9, "pay": 1.0, "min": 1, "max": 1,
		"hi": ["അമ്മ അറിയണ്ട!", "ചേട്ടാ, വലിയ glass!"], "yay": ["സൂപ്പർ!", "ഒന്നൂടെ വേണം!"]},
	{"name": "Freakan Dude", "look": "freak", "shirt": Color("#7048e8"), "w": 7.0, "patience": 0.65, "pay": 1.5, "min": 1, "max": 2,
		"hi": ["Bro, വേഗം! Reel എടുക്കണം!", "Sugar-free ഉണ്ടോ? ചുമ്മാ ചോദിച്ചതാ."], "yay": ["Vibe സാനം!", "Poli bro, poli!"]},
	{"name": "Appooppan", "look": "old", "shirt": Color("#e8d8a8"), "w": 7.0, "patience": 1.6, "pay": 1.0, "min": 1, "max": 2,
		"hi": ["പണ്ടത്തെ പായസം ആയിരുന്നു പായസം...", "Doctor കാണരുത് കേട്ടോ!"], "yay": ["പണ്ടത്തെ രുചി!", "പല്ലില്ലെങ്കിലും കുടിക്കാം!"]},
	{"name": "Auto Suresh", "look": "auto", "shirt": Color("#c49a3a"), "w": 8.0, "patience": 0.85, "pay": 1.1, "min": 1, "max": 2,
		"hi": ["Meter ഇട്ട് നിക്കുവാ, വേഗം!", "പാലം വഴി വന്നതാ!"], "yay": ["Return ഓട്ടം free!", "കിടിലൻ!"]},
	{"name": "Saayippu Tourist", "look": "tourist", "shirt": Color("#1c9ac9"), "w": 4.0, "patience": 1.2, "pay": 2.0, "min": 1, "max": 2,
		"hi": ["One sweet soup, please!", "Very famous bridge payasam, yes?"], "yay": ["Adipoli! I learned that!", "Amazing! Very sweet!"]},
	{"name": "Food Vlogger", "look": "vlogger", "shirt": Color("#f76707"), "w": 2.0, "patience": 0.8, "pay": 1.3, "min": 1, "max": 1,
		"hi": ["Hello guys! ഇന്ന് നമ്മൾ...", "Camera on ആണ് ചേട്ടാ!"], "yay": ["10/10! Must try spot!", "Guys, ഇത് വേറെ level!"]},
	{"name": "Gulf Shaji", "look": "gulf", "shirt": Color("#f08c00"), "w": 3.0, "patience": 1.0, "pay": 2.2, "min": 3, "max": 4,
		"hi": ["ദുബായിൽ ഇങ്ങനെ കിട്ടൂല്ല!", "Leave തീരുന്നതിന് മുൻപ് കുടിക്കണം!"], "yay": ["ദിർഹം tip തരട്ടെ?", "Suitcase-ൽ കൊണ്ടുപോകാമോ?"]},
	{"name": "Gym Jithin", "look": "gym", "shirt": Color("#212529"), "w": 5.0, "patience": 0.9, "pay": 1.0, "min": 3, "max": 4,
		"hi": ["Cheat day ആണ് bro!", "ഇതിൽ protein ഉണ്ടോ?"], "yay": ["നാളെ 200 pushup!", "Muscle-ന് മധുരം വേണം!"]},
	{"name": "Sarojini Teacher", "look": "teacher", "shirt": Color("#0ca678"), "w": 5.0, "patience": 1.3, "pay": 1.1, "min": 1, "max": 2,
		"hi": ["Line തെറ്റിക്കരുത്!", "Board-ലെ spelling ഞാൻ നോക്കി!"], "yay": ["Full marks!", "നൂറിൽ നൂറ്!"]},
	{"name": "Neta Sasidharan", "look": "neta", "shirt": Color("#ffffff"), "w": 2.0, "patience": 1.0, "pay": 1.0, "min": 1, "max": 2,
		"hi": ["ഞാൻ ജയിച്ചാൽ പായസം free!", "ഒരു photo എടുക്കട്ടെ?"], "yay": ["അണികളേ, വരൂ!", "ഇതാണ് വികസനം!"]},
	{"name": "Broker Pappan", "look": "broker", "shirt": Color("#74c0fc"), "w": 4.0, "patience": 1.1, "pay": 1.0, "min": 1, "max": 2,
		"hi": ["നല്ലൊരു ആലോചനയുണ്ട്, നോക്കുന്നോ?", "കല്യാണത്തിന് പായസം നിങ്ങളുടെ!"], "yay": ["ഈ രുചി മതി, കല്യാണം ഉറപ്പ്!", "Commission ആയി ഒരു glass കൂടി?"]},
	{"name": "Maveli Thampuran", "look": "maveli", "shirt": Color("#c92a2a"), "w": 0.0, "patience": 2.0, "pay": 5.0, "min": 4, "max": 4,
		"hi": ["പ്രജകളേ, സുഖമല്ലേ?", "പാതാളത്തിൽ ഈ സാധനം ഇല്ല!"], "yay": ["അടുത്ത ഓണത്തിനും വരും!", "എന്റെ നാട് സൂപ്പർ തന്നെ!"]},
]

const ANGRY = ["ഞാൻ പോണു!", "Bus പോയി, ഞാനും പോണു!", "അപ്പുറത്തെ കടയിൽ പോകാം!", "പായസം ഇല്ലേൽ പറയണ്ടേ!"]
