extends Node
## Quest engine: the Training Grounds, every job-change quest (1st, 2nd, rebirth, high and
## transcendent classes) and the guidance marker. Quest givers stand where the original
## guild NPCs stood (positions from the imported data); the steps follow the structure of
## the original quests, and all dialogue is original writing for this project.
##
## Step types: talk, items (hand in), zeny (fee), kill (N monsters), quiz, course (reach the
## goal of a test map in time), trial (defeat the summoned monsters in time), dance (repeat a
## step sequence), visit (enter a map), change (become the job), rebirth.

signal updated

const TRAINING_START := ["new_1-1", 52, 91]

## Every first class a Novice can take from the Training Grounds (owner 2026-10-22): the town
## where its trial starts (the save point there), the quest whose first giver the Career
## Counselor sends you to (you arrive in front of them), and the pitch. The Druid has no trial:
## the Job Master in Prontera makes you one, so you arrive in front of the Job Master.
const PATHS := {
	"Swordman": {"city": "izlude", "cell": [128, 114], "quest": "job_Swordman", "pitch": "Steel and discipline. The Swordman Guild trains in Izlude, Prontera's harbor town."},
	"Mage": {"city": "geffen", "cell": [119, 59], "quest": "job_Mage", "pitch": "Study the elements at the Mage Guild in Geffen, city of magic."},
	"Archer": {"city": "payon", "cell": [162, 233], "quest": "job_Archer", "pitch": "Keen eyes and a steady hand. The Archer Guild is in the hills of Payon."},
	"Acolyte": {"city": "prontera", "cell": [236, 318], "quest": "job_Acolyte", "pitch": "Serve and heal. The Cathedral of Prontera trains every Acolyte."},
	"Merchant": {"city": "alberta", "cell": [192, 147], "quest": "job_Merchant", "pitch": "Coin opens every door. The Merchant Guild is in the port of Alberta."},
	"Thief": {"city": "morocc", "cell": [156, 93], "quest": "job_Thief", "pitch": "Quick hands and quicker feet. Find the Thief Guild beneath Morroc's pyramids."},
	"Taekwon": {"city": "payon", "cell": [162, 233], "quest": "job_Taekwon", "pitch": "Strength you carry in your own two legs. The Taekwon Master trains in Payon."},
	"Ninja": {"city": "alberta", "cell": [192, 147], "quest": "job_Ninja", "pitch": "Silence and shadow. A quiet stranger in Alberta knows the way to the hidden village."},
	"Gunslinger": {"city": "einbroch", "cell": [238, 198], "quest": "job_Gunslinger", "pitch": "Powder, steel and a steady hand. Master Miller's guild lies beyond Einbroch."},
	"Supernovice": {"city": "aldebaran", "cell": [143, 109], "quest": "job_Supernovice", "base": 45,
		"pitch": "No guild, no master. Tzerero in Al De Baran teaches the rare Novices who refuse to choose."},
	"Druid": {"city": "izlude", "cell": [128, 114], "quest": "job_Druid",
		"pitch": "The wild answers those who listen. A Druid by Izlude's northern edge knows the way to their hidden sanctuary."},
}
## The Career Counselor's questions (original writing): each answer leans toward some classes.
## The Super Novice is never recommended (it is a choice, not a temperament).
const PATH_QUIZ := [
	["Trouble on the road ahead. What do you do?", [
		["Walk straight up to it, weapon ready", {"Swordman": 3, "Taekwon": 1}],
		["Deal with it from a safe distance", {"Archer": 2, "Gunslinger": 2, "Mage": 1}],
		["Slip around it, unseen", {"Thief": 2, "Ninja": 2}],
		["Keep my companions on their feet", {"Acolyte": 3, "Druid": 1}],
		["See whether it can be bargained with", {"Merchant": 3}]]],
	["Which of these would you most like to master?", [
		["The sword and the shield", {"Swordman": 3}],
		["Fire, water, wind and earth", {"Mage": 3, "Druid": 1}],
		["The bow, or the gun", {"Archer": 2, "Gunslinger": 3}],
		["My own fists and feet", {"Taekwon": 3}],
		["Daggers, throwing stars and tricks", {"Thief": 2, "Ninja": 3}]]],
	["What would you rather be known for?", [
		["Never backing down", {"Swordman": 2, "Taekwon": 2}],
		["Healing the wounded", {"Acolyte": 3}],
		["The richest stall in town", {"Merchant": 3}],
		["Knowing what others don't", {"Mage": 2, "Druid": 1}],
		["Nobody knowing my name at all", {"Ninja": 2, "Thief": 2}]]],
	["Where do you feel most at home?", [
		["A busy market", {"Merchant": 2, "Gunslinger": 1}],
		["A quiet library", {"Mage": 3}],
		["Deep in the forest", {"Archer": 2, "Druid": 3}],
		["A temple at dawn", {"Acolyte": 2, "Taekwon": 1}],
		["The rooftops at night", {"Thief": 2, "Ninja": 2}]]],
	["Pick a companion for the journey.", [
		["A loyal falcon", {"Archer": 3}],
		["A spirit of the wild", {"Druid": 3}],
		["A cart full of goods", {"Merchant": 2}],
		["A comrade who guards my back", {"Swordman": 2, "Acolyte": 1}],
		["No one: I travel light", {"Thief": 1, "Ninja": 1, "Gunslinger": 2, "Taekwon": 1}]]],
]
const COUNSELOR := ["new_1-3", "Career Counselor", [85, 71]]   ## (owner 2026-11-14: "career counselor shall be located here", new_1-3 85,71)

const Q := {
	# ------------------------------------------------------------------ training grounds
	"training": {"title": "Training Grounds", "job": "", "steps": [
		{"t": "talk", "npc": ["new_1-1", "Shion"], "say": [
			"Welcome to the Training Grounds, %name%! I'm Shion, and I'll get you on your feet.",
			"Oh, and if things around here look a little mismatched, it's not your eyes. Monsters, people, even items are slipping in from other dimensions. Folks call it the Merge.",
			"Nobody knows how to stop it yet. They say if it keeps going, every dimension could collapse into one... So train hard, okay? The world might need you.",
			"Walk with W A S D, or click the ground (hold the button to keep walking). Right-drag turns the camera, the wheel zooms.",
			"The tutors are in the castle across the bridge. Follow the arrows on the ground: they will take you to the door. Learn what you can inside, then the Training Officer will send you to the practice field."],
			# (owner 2026-11-12: "shion shall navigate the player to the castle, instead of teleporting
			# player": no warp; the navigation arrows start for the next step, the first tutor)
			"guide": true, "goal": "Talk to Shion"},
		{"t": "talk", "npc": ["new_1-2", "Interfaces Tutor"], "say": [
			"Windows! Alt+E opens your bag, Alt+Q your equipment, Alt+A your status, Alt+S your skills, Alt+V the window menu.",
			"Drag potions and gear onto the hotbar. 1-9 are skills, Tab+1-9 items. Q and E are quick slots for consumables."],
			"reward": [["Red_Potion", 10]], "goal": "Talk to the Interfaces Tutor"},
		{"t": "talk", "npc": ["new_1-2", "Skill Tutor"], "say": [
			"Every job level gives you a skill point. Novices learn Basic Skill (up to level %basic%), Double Jump, and Play Dead or Call Baby.",
			"Open the skill window and press + to learn. Master Basic Skill before you choose your path!"],
			"goal": "Talk to the Skill Tutor"},
		{"t": "talk", "npc": ["new_1-2", "Item Tutor"], "say": [
			"Potions heal, Fly Wings teleport you somewhere random on the map, Butterfly Wings take you home to your save point.",
			"Too much weight and you stop healing! Sell junk to shops or put it in Kafra storage."],
			"reward": [["Wing_Of_Fly", 5], ["Orange_Potion", 5]], "goal": "Talk to the Item Tutor"},
		{"t": "talk", "npc": ["new_1-2", "Training Officer"], "say": [
			"Tutors done? Wonderful. Time for real practice: the field behind me is full of training monsters.",
			"Come back when you reach Job Level 10 and have mastered Basic Skill. Then we'll talk about your future."],
			"warp": ["new_1-3", 103, 100], "goal": "Talk to the Training Officer"},
		{"t": "level", "job_level": 10, "basic": true, "goal": "Reach Job Level 10 and master Basic Skill (practice field)"},
		{"t": "path", "npc": ["new_1-3", "Career Counselor"], "goal": "See the Career Counselor in the practice field and choose your path"},
	]},

	# ------------------------------------------------------------------ the Doram's Far-Star (owner 2026-11-10)
	# A Doram is born a Summoner on the Ravioli Plain outside Lasagna: the Vigilantes take the
	# newcomer in (after the official opening's beats; every line original).
	"doram": {"title": "Far-Star's Newcomer", "job": "", "steps": [
		{"t": "talk", "npc": ["lasa_fild01", "Vigilante Ajegna"], "say": [
			"Hey, newcomer! Over here! You look fresh off the boat, %name%. I'm Ajegna, Lasagna Vigilante.",
			"Walk with W A S D, or click the ground. Right-drag turns the view, the wheel zooms. Tail up, eyes open.",
			"Aglio keeps the camp down the path. He hands the new Summoners their first lessons. Go on, he doesn't bite. Much."],
			"goal": "Talk to Vigilante Ajegna"},
		{"t": "talk", "npc": ["lasa_fild01", "Vigilante Aglio"], "say": [
			"So you're the new one. Listen close: Alt+E is your bag, Alt+Q your gear, Alt+A your status, Alt+S your skills.",
			"A Summoner calls on three powers: the Land for magic, the Sea to heal and shield, the Life of wild things to strike. You'll choose as you grow.",
			"Words don't make a Summoner. The plain is full of Eggrings and Leaf Lunatics: thin them out and come back in one piece."],
			"reward": [["Red_Potion", 10]], "goal": "Talk to Vigilante Aglio at the camp"},
		{"t": "hunt", "mobs": {"DR_EGGRING": 3, "DR_LUNATIC": 3}, "goal": "Hunt 3 Eggrings and 3 Leaf Lunatics on the Ravioli Plain"},
		{"t": "talk", "npc": ["lasa_fild01", "Vigilante Gnocchi"], "say": [
			"Not bad! Every job level gives you a skill point. Open the skill window and learn Bite first, then follow a branch.",
			"Catnip and Silvervine answer the Land, shrimp and tuna the Sea, and Picky, Arclouse and Lunatic lend you the Life. Spirit Marble opens all three.",
			"Take these for the road. The town gate is north-east of here: the Vigilante Guide will show you around."],
			"reward": [["Wing_Of_Fly", 5], ["Orange_Potion", 5], ["Prawn", 10]], "goal": "Talk to Vigilante Gnocchi at the camp"},
		{"t": "talk", "npc": ["lasagna", "Vigilante Guide"], "say": [
			"Welcome to Lasagna, port city of the Doram! Tool Merchant by the south gate, Healer Haru next to him, the siblings' shops by the western houses.",
			"The Cat Paw Service on the plaza keeps your belongings and your save point. Chief Peperoncino wants a word with every newcomer: he stands with Olio east of the plaza."],
			"goal": "Enter Lasagna (north-east of the plain) and find the Vigilante Guide"},
		{"t": "talk", "npc": ["lasagna", "Chief Peperoncino"], "say": [
			"So you're %name%. Far-Star needs every paw. The basilisks have come down from the Dragon's Nest, and their scouts prowl the Ravioli Forest.",
			"You're green yet. Train on the plain and in the forest until you've grown, then show their scouts the way home."],
			"goal": "Speak with Chief Peperoncino in Lasagna"},
		{"t": "level", "job_level": 10, "goal": "Reach Job Level 10 (Ravioli Plain and Forest)"},
		{"t": "hunt", "mobs": {"DR_BASILISK1": 10}, "goal": "Drive back 10 Scout Basilisks (Ravioli Forest, Dragon's Nest F1)"},
		{"t": "talk", "npc": ["lasagna", "Chief Peperoncino"], "say": [
			"Ten scouts! The forest will sleep easier tonight. You've earned a Vigilante's kit, Summoner.",
			"The world is wider than Far-Star. When you're ready, the Kon-Kilina sails for the humans' continent from the north pier. Lasagna will be here when you come home."],
			"reward": [["Long_Foxtail", 1], ["Doram_Only_Cape_J", 1], ["Doram_Only_Shoes_J", 1]], "goal": "Report to Chief Peperoncino"},
	]},

	# Lasagna's second chapter and its folk's errands ("story" quests: anyone of the level may take them
	# from their first NPC; a "hunt" step counts by itself)
	"lasa_nest": {"title": "The Dragon's Nest", "job": "", "story": true, "min_base": 60, "steps": [
		{"t": "talk", "npc": ["lasagna", "Chief Peperoncino"], "say": [
			"You've grown, %name%. Good, because the Nest hasn't slept. The scouts were only the tail of it: below the first cave the Combat Basilisks drill day and night.",
			"My Vigilante holds the stairs on the first floor. Report to him, and bring a full pouch."],
			"goal": "Speak with Chief Peperoncino about the Dragon's Nest"},
		{"t": "talk", "npc": ["lasa_dun01", "Vigilante"], "say": [
			"The Chief sent you? Then listen. The second floor is theirs. Break twenty of their fighters and they'll pull back from the stairs.",
			"Panna keeps watch down there, behind the crystals. Find her when it's done."],
			"goal": "Report to the Vigilante on the Dragon's Nest's first floor (by the stairs down)"},
		{"t": "hunt", "mobs": {"DR_BASILISK2": 20}, "goal": "Defeat 20 Combat Basilisks (Dragon's Nest F2)"},
		{"t": "talk", "npc": ["lasa_dun02", "Panna"], "say": [
			"You're still standing. Most don't. Take this, it's seen worse than you.",
			"The Jungle Mandragoras feed the brood below: every root you cut is an egg that never hatches. Fifteen will do."],
			"reward": [["Doram_Only_Suit", 1]], "goal": "Find Panna on the second floor"},
		{"t": "hunt", "mobs": {"DR_MANDRAGORA": 15}, "goal": "Cut down 15 Jungle Mandragoras (Dragon's Nest F2)"},
		{"t": "talk", "npc": ["lasa_dun03", "Tartufi"], "say": [
			"...So the little port sends a Summoner where its soldiers will not go. I am Tartufi. I was old when your Far-Star was a reef.",
			"The brood on this floor answers to no one, not even to me. Quiet them, them and the spiders that fatten on their kills, and Lord Imuk may hear you out."],
			"goal": "Go down to the third floor and find Tartufi"},
		{"t": "hunt", "mobs": {"DR_BASILISK3": 20, "DR_POM_SPIDER": 10}, "goal": "Quiet the deep brood: 20 Combat Basilisks and 10 Fruits Pom Spiders (Dragon's Nest F3)"},
		{"t": "talk", "npc": ["lasa_dun03", "Lord Imuk"], "say": [
			"A cat with the Land, the Sea and the Life at its heel. I had not thought to see one again. The Nest will keep to its caves; tell your Chief he has my word, for what a dragon's word is worth.",
			"Take this from my hoard. It has waited long for someone who could wake it."],
			"reward": [["Strange_Foxtail", 1]], "goal": "Speak with Lord Imuk at the far end of the third floor"},
		{"t": "talk", "npc": ["lasagna", "Chief Peperoncino"], "say": [
			"Imuk's word? I never thought I'd live to hear it. Lasagna owes you its sleep, %name%.",
			"Wear these. From today the Vigilantes salute you first."],
			"reward": [["Doram_Only_Cape", 1], ["Doram_Only_Shoes", 1], ["Old_Blue_Box", 1]], "goal": "Bring Lord Imuk's word to Chief Peperoncino"},
	]},
	"lasa_florin": {"title": "Florin's Picnic", "job": "", "story": true, "min_base": 8, "steps": [
		{"t": "talk", "npc": ["lasa_fild02", "Florin"], "say": [
			"Every time I lay out a picnic the Wild Hornets carry off the honey cakes. Every. Time.",
			"Fifteen of them would teach the swarm some manners. I'd make it worth your while!"], "goal": "Talk to Florin in the Ravioli Forest"},
		{"t": "hunt", "mobs": {"DR_HORNET": 15}, "goal": "Swat 15 Wild Hornets (Ravioli Forest)"},
		{"t": "talk", "npc": ["lasa_fild02", "Florin"], "say": ["Peace and quiet! Here, the cakes are gone but the honey's fresh."],
			"reward": [["Honey", 5], ["Orange_Potion", 15]], "goal": "Tell Florin the hornets are dealt with"},
	]},
	"lasa_prok": {"title": "Prok's Lost Flock", "job": "", "story": true, "min_base": 12, "steps": [
		{"t": "talk", "npc": ["lasa_fild02", "Prok"], "say": [
			"The Hunter Desert Wolves have had three of my hens this week. A Summoner could even the count.",
			"Fifteen wolves, and the forest path is safe for a season."], "goal": "Talk to Prok in the Ravioli Forest"},
		{"t": "hunt", "mobs": {"DR_DESERT_WOLF_B": 15}, "goal": "Drive off 15 Hunter Desert Wolves (Ravioli Forest)"},
		{"t": "talk", "npc": ["lasa_fild02", "Prok"], "say": ["The hens will sleep tonight. Take my old slippers, they've walked this whole forest."],
			"reward": [["Hardwood_Slipper", 1], ["Meat", 10]], "goal": "Return to Prok"},
	]},
	"lasa_fisher": {"title": "Bait for the Fisher", "job": "", "story": true, "min_base": 10, "steps": [
		{"t": "talk", "npc": ["lasa_fild02", "Fisher"], "say": [
			"Nothing bites today. You know what the big ones can't resist? Sticky Webfoot, off the Sweet Roda Frogs.",
			"Bring me ten and I'll share the catch."], "goal": "Talk to the Fisher by the forest's shore"},
		{"t": "items", "npc": ["lasa_fild02", "Fisher"], "items": [["Sticky_Webfoot", 10]], "say": ["Now that's bait! Look at them jump. Here's your share, fresh off the hook."],
			"reward": [["Prawn", 30], ["Yellow_Potion", 5]], "goal": "Bring the Fisher 10 Sticky Webfoot (Sweet Roda Frogs)"},
	]},
	"lasa_shaman": {"title": "The Shaman's Brew", "job": "", "story": true, "min_base": 15, "steps": [
		{"t": "talk", "npc": ["lasagna", "Shaman meow"], "say": [
			"The spirits are thirsty, meow, and the brew wants Mushroom Spores. The Trans Spores in the Nest's first cave have the ripest.",
			"Ten spores, and I'll pour you a cup of what's left."], "goal": "Talk to the Shaman in Lasagna's south-west corner"},
		{"t": "items", "npc": ["lasagna", "Shaman meow"], "items": [["Mushroom_Spore", 10]], "say": ["Mmm. The spirits approve. Drink up, it only tingles a little."],
			"reward": [["Center_Potion", 5], ["Green_Potion", 10]], "goal": "Bring the Shaman 10 Mushroom Spores (Trans Spores)"},
	]},
	"lasa_workshop": {"title": "A Foxtail of Your Own", "job": "", "story": true, "min_base": 18, "steps": [
		{"t": "talk", "npc": ["lasagna", "Workshop Manager"], "say": [
			"A proper Foxtail isn't bought, it's made. Bring me the makings and I'll bind you one with a dragonfly's luck on it.",
			"Eight Animal Skins for the grip and ten tufts of Fluff for the brush."], "goal": "Talk to the Workshop Manager by Lasagna's pier"},
		{"t": "items", "npc": ["lasagna", "Workshop Manager"], "items": [["Animal's_Skin", 8], ["Fluff", 10]], "say": ["Good skins. Give me a moment... there. She'll sing for you."],
			"reward": [["DragonFry_Foxtail", 1]], "goal": "Bring the Workshop Manager 8 Animal Skins and 10 Fluff"},
	]},
	"lasa_machie": {"title": "The Big Eggring", "job": "", "story": true, "min_base": 20, "steps": [
		{"t": "talk", "npc": ["lasa_dun01", "Machie"], "say": [
			"See that shadow rolling about the cave? The Big Eggring. It flattened my lunch, my tent and nearly me.",
			"Nobody cracks it alone. Bring friends, crack it, and what it's sitting on is yours."], "goal": "Talk to Machie on the Dragon's Nest's first floor"},
		{"t": "hunt", "mobs": {"DR_BIG_EGGRING": 1}, "goal": "Defeat the Big Eggring (Dragon's Nest F1)"},
		{"t": "talk", "npc": ["lasa_dun01", "Machie"], "say": ["You cracked it! I found this under where it sat. Smells of egg, but it rattles nicely."],
			"reward": [["Old_Blue_Box", 1], ["White_Potion", 10]], "goal": "Return to Machie"},
	]},

	# ------------------------------------------------------------------ first classes
	"job_Swordman": {"title": "The Swordman Trial", "job": "Swordman", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["izlude_in", "Swordman"], "need_job10": true, "say": [
			"Want to swing a blade for a living? Words are cheap. Show me your legs and your nerve.",
			"Our test hall is an obstacle course over a pit. Cross it before the sand runs out. Fall, and you start again.",
			"The Test Hall Staff by the west wall will send you in. Good luck."], "goal": "Speak with the Swordman in Izlude's guild"},
		{"t": "course", "npc": ["izlude_in", "Test Hall Staff"], "map": "job_sword1", "start": [10, 245], "goal_rect": [216, 158, 30, 30],
			"time": 420, "back": ["izlude_in", 62, 165], "goal": "Cross the obstacle course (Test Hall Staff)"},
		{"t": "change", "npc": ["izlude_in", "Swordman"], "say": ["Ha! You made it across. From today you carry the Swordman's blade. Don't drop it."],
			"goal": "Return to the Swordman"},
	]},
	"job_Mage": {"title": "The Mage's Solution", "job": "Mage", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["geffen_in", "Mage Guildsman"], "need_job10": true, "say": [
			"A would-be mage? Magic starts with patience and precise ingredients.",
			"Bring me the components for a basic catalyst. The list is on your quest tracker."], "goal": "Speak with the Mage Guildsman in Geffen"},
		{"t": "items", "npc": ["geffen_in", "Mage Guildsman"], "items": [["Jellopy", 3], ["Fluff", 2], ["Empty_Bottle", 1]], "say": [
			"Let's see... Jellopy for binding, Fluff for lightness, a clean bottle. Into the mixer it goes...",
			"The solution glows blue. You have the knack."], "goal": "Bring 3 Jellopy, 2 Fluff and 1 Empty Bottle"},
		{"t": "change", "npc": ["geffen_in", "Mage Guildsman"], "say": ["Welcome to the guild, Mage. Read everything. Burn nothing important."], "goal": "Become a Mage"},
	]},
	"job_Archer": {"title": "Trunks for the Bowyer", "job": "Archer", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["payon_in02", "Archer Guildsman"], "need_job10": true, "say": [
			"Archers make their own bows. Willow trees around Payon drop good trunks when you cut them down.",
			"Bring me trunks worth 25 points. Fine-grained ones are worth the most."], "goal": "Speak with the Archer Guildsman in Payon"},
		{"t": "points", "npc": ["payon_in02", "Archer Guildsman"], "points": {"Tree_Of_Archer_1": 5, "Tree_Of_Archer_2": 3, "Tree_Of_Archer_3": 2}, "need": 25,
			"say": ["Good wood. This will make a fine first bow."], "goal": "Bring trunks worth 25 points (Willows around Payon)"},
		{"t": "change", "npc": ["payon_in02", "Archer Guildsman"], "say": ["Draw, breathe, release. You're an Archer now.", "Take these arrows, and equip them before you draw: a bow shoots nothing without them."],
			"reward": [["Arrow", 50]], "goal": "Become an Archer"},
	]},
	"job_Acolyte": {"title": "The Pilgrimage", "job": "Acolyte", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["prt_church", "Cleric"], "need_job10": true, "say": [
			"Faith is a road, child. Walk it. One of our ascetics prays in the fields east of the monastery road.",
			"Find the Ascetic in the north-eastern Prontera fields and receive their blessing."], "goal": "Speak with the Cleric in Prontera's Cathedral"},
		{"t": "talk", "npc": ["prt_fild03", "Ascetic"], "say": ["You walked all this way... then your heart is ready. Take my blessing back to the Cathedral."],
			"goal": "Find the Ascetic in the Prontera fields (prt_fild03)"},
		{"t": "change", "npc": ["prt_church", "Cleric"], "say": ["The blessing shines on you. Rise, Acolyte."], "goal": "Return to the Cleric"},
	]},
	"job_Merchant": {"title": "The Delivery", "job": "Merchant", "from": ["Novice"], "steps": [
		{"t": "zeny", "npc": ["alberta_in", "Merchant"], "need_job10": true, "amount": 1000, "say": [
			"A merchant's first lesson: everything costs something. The guild fee is 1,000 zeny.",
			"Second lesson: delivery. Take this parcel to the Kafra Employee at Prontera's south-east gate."], "goal": "Pay the 1,000 zeny fee to the Merchant in Alberta"},
		{"t": "talk", "npc": ["prontera", "Kafra Employee", [248, 42]], "say": ["A parcel from the Merchant Guild? Signed and received! Here's your receipt."],
			"goal": "Deliver the parcel to the Kafra Employee at Prontera's south-east"},
		{"t": "change", "npc": ["alberta_in", "Merchant"], "say": ["Delivered on time and nothing broken. You'll make a fine Merchant."], "goal": "Return to Alberta"},
	]},
	"job_Thief": {"title": "The Mushroom Farm", "job": "Thief", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["moc_prydb1", "Thief Guide"], "need_job10": true, "say": [
			"Found us, did you? Not bad. Prove you've got quick fingers.",
			"There's a mushroom farm nearby. Pick mushrooms without getting caught, worth at least 25 points."],
			"warp": ["job_thief1", 180, 15], "goal": "Find the Thief Guide under the pyramids near Morroc"},
		{"t": "points", "npc": ["moc_prydb1", "Thief Guide"], "points": {"Mushroom_Of_Thief_1": 3, "Mushroom_Of_Thief_2": 1}, "need": 25,
			"say": ["Heh, look at that haul. Nobody even noticed."], "goal": "Collect mushrooms worth 25 points (Orange Net 3, Orange Gooey 1), then return"},
		{"t": "change", "npc": ["moc_prydb1", "Thief Guide"], "say": ["Welcome to the family, Thief. Keep your hood up."], "goal": "Become a Thief"},
	]},

	# ------------------------------------------------------------------ second classes
	"job_Knight": {"title": "Chivalry's Trial", "job": "Knight", "from": ["Swordman"], "steps": [
		{"t": "talk", "npc": ["prt_in", "Chivalry Captain"], "need_job40": true, "say": [
			"So you wish to join the Knights of Prontera. Each of my knights will test a virtue. Begin with Sir Andrew."], "goal": "Speak with the Chivalry Captain in Prontera"},
		{"t": "items", "npc": ["prt_in", "Sir Andrew"], "items": [["Iron", 5], ["Phracon", 5]], "say": ["A knight provides for the realm. These supplies will arm our squires."],
			"goal": "Bring Sir Andrew 5 Iron and 5 Phracon"},
		{"t": "quiz", "npc": ["prt_in", "Sir Siracuse"], "pass": 3, "questions": [
			["A comrade is surrounded. You...", ["Charge in beside them", "Wait for better odds", "Leave them"], 0],
			["Which stat raises your maximum HP the most?", ["VIT", "DEX", "LUK"], 0],
			["A knight's sword exists to...", ["Protect those who cannot fight", "Win glory", "Collect bounties"], 0]],
			"goal": "Answer Sir Siracuse's questions"},
		{"t": "trial", "npc": ["prt_in", "Sir Windsor"], "map": "job_knt", "start": [89, 100], "mobs": [["ORK_WARRIOR", 4], ["HORONG", 2]], "time": 240,
			"back": ["prt_in", 79, 98], "goal": "Win Sir Windsor's combat trial"},
		{"t": "change", "npc": ["prt_in", "Chivalry Captain"], "say": ["Kneel. ...Rise, Knight of Prontera."], "goal": "Return to the Chivalry Captain"},
	]},
	"job_Crusader": {"title": "The Holy Crusade", "job": "Crusader", "from": ["Swordman"], "steps": [
		{"t": "talk", "npc": ["prt_castle", "Senior Crusader"], "need_job40": true, "say": ["The Crusaders guard the faith with shield and spear. First, prove your devotion."],
			"goal": "Speak with the Senior Crusader in Prontera Castle"},
		{"t": "items", "npc": ["prt_castle", "Senior Crusader"], "items": [["Rotten_Bandage", 10], ["Decayed_Nail", 10], ["Horrendous_Mouth", 5]],
			"say": ["Proof that you have laid the restless dead to rest. Good."], "goal": "Bring 10 Rotten Bandages, 10 Decayed Nails, 5 Horrendous Mouths"},
		{"t": "trial", "npc": ["prt_castle", "Patron Knight"], "map": "job_cru", "start": [24, 182], "mobs": [["ZOMBIE", 6], ["GHOUL", 1]], "time": 300,
			"back": ["prt_castle", 40, 160], "goal": "Purge the undead in the Patron Knight's trial"},
		{"t": "change", "npc": ["prt_castle", "Senior Crusader"], "say": ["Take up the cross and the shield. You are a Crusader."], "goal": "Return to the Senior Crusader"},
	]},
	"job_Priest": {"title": "Rites of the Priesthood", "job": "Priest", "from": ["Acolyte"], "steps": [
		{"t": "talk", "npc": ["prt_church", "High Bishop"], "need_job40": true, "say": ["To serve as a Priest you must know mercy, discipline and courage. Sister Cecilia will guide you."],
			"goal": "Speak with the High Bishop in the Cathedral"},
		{"t": "items", "npc": ["prt_church", "Sister Cecilia"], "items": [["Holy_Water", 3], ["Red_Gemstone", 1]], "say": ["Holy water and a gem for the altar. The rite may begin."],
			"goal": "Bring Sister Cecilia 3 Holy Water and 1 Red Gemstone"},
		{"t": "trial", "npc": ["prt_church", "Sister Cecilia"], "map": "job_prist", "start": [24, 180], "mobs": [["ZOMBIE", 8]], "time": 300,
			"back": ["prt_church", 20, 40], "goal": "Walk the corridor of the dead and lay them to rest"},
		{"t": "change", "npc": ["prt_church", "High Bishop"], "say": ["The goddess has seen your heart. Go forth, Priest."], "goal": "Return to the High Bishop"},
	]},
	"job_Monk": {"title": "The Way of the Fist", "job": "Monk", "from": ["Acolyte"], "steps": [
		{"t": "talk", "npc": ["prt_monk", "Guarding Monk"], "need_job40": true, "say": ["The monastery is open to those who seek strength of body and spirit. Sensei Moohae awaits inside."],
			"goal": "Visit the monastery north-east of Prontera"},
		{"t": "items", "npc": ["monk_in", "Sensei Moohae"], "items": [["Bear's_Foot", 5], ["Feather", 10]], "say": ["Offerings for the shrine. You may begin your trial."],
			"goal": "Bring Sensei Moohae 5 Bear's Footskins and 10 Feathers"},
		{"t": "trial", "npc": ["monk_in", "Sensei Moohae"], "map": "monk_test", "start": [330, 70], "mobs": [["ORK_WARRIOR", 4], ["WOLF", 4]], "time": 300,
			"back": ["monk_in", 99, 52], "goal": "Defeat the monastery's sparring trial"},
		{"t": "change", "npc": ["monk_in", "Sensei Moohae"], "say": ["Your fists are your prayer now. Welcome, Monk."], "goal": "Return to Sensei Moohae"},
	]},
	"job_Wizard": {"title": "The Elemental Arena", "job": "Wizard", "from": ["Mage"], "steps": [
		{"t": "items", "npc": ["gef_tower", "Wizard Guildsman"], "need_job40": true, "items": [["Blue_Gemstone", 3], ["Yellow_Gemstone", 3], ["Red_Gemstone", 3]],
			"say": ["Wizards spend gems like water. Show me you can afford it: three of each colour."], "goal": "Bring 3 Blue, 3 Yellow and 3 Red Gemstones to Geffen Tower"},
		{"t": "quiz", "npc": ["gef_tower", "Wizard Guildsman"], "pass": 3, "questions": [
			["Which element is strong against Fire?", ["Water", "Wind", "Earth"], 0],
			["Which stat shortens cast time?", ["DEX", "INT", "AGI"], 0],
			["Wind magic is strongest against...", ["Water", "Earth", "Fire"], 0]], "goal": "Answer the Wizard Guildsman"},
		{"t": "trial", "npc": ["gef_tower", "Wizard Guildsman"], "map": "job_wiz", "start": [50, 160], "mobs": [["MARINA", 3], ["KUKRE", 3], ["VADON", 2]], "time": 300,
			"back": ["gef_tower", 108, 33], "goal": "Survive the elemental arena"},
		{"t": "change", "npc": ["gef_tower", "Wizard Guildsman"], "say": ["The arena did not burn you. Well. Welcome, Wizard."], "goal": "Return to the Wizard Guildsman"},
	]},
	"job_Sage": {"title": "The Academy Exams", "job": "Sage", "from": ["Mage"], "steps": [
		{"t": "zeny", "npc": ["yuno_in02", "Dean of the Academy"], "need_job40": true, "amount": 70000, "say": [
			"The Academy of Juno admits few. Tuition is 70,000 zeny. Then your exams begin across the bridge."], "goal": "Pay tuition to the Dean of the Academy in Juno"},
		{"t": "quiz", "npc": ["yuno_in03", "Written Test Professor"], "pass": 3, "questions": [
			["Ghost element monsters resist...", ["Neutral attacks", "Holy attacks", "Fire attacks"], 0],
			["Free Cast lets a Sage...", ["Move while casting", "Cast for free", "Cast twice"], 0],
			["A Large monster takes full damage from...", ["Spears", "Daggers", "Fists"], 0]], "goal": "Pass the written test"},
		{"t": "trial", "npc": ["yuno_in03", "Practical Examination P"], "map": "job_sage", "start": [50, 160], "mobs": [["ELDER_WILOW", 3], ["SPORE", 3]], "time": 300,
			"back": ["yuno_in03", 165, 175], "goal": "Pass the practical exam"},
		{"t": "change", "npc": ["yuno_in02", "Dean of the Academy"], "say": ["Exams passed. You may call yourself a Sage."], "goal": "Return to the Dean"},
	]},
	"job_Hunter": {"title": "The Hunter's Mark", "job": "Hunter", "from": ["Archer"], "steps": [
		{"t": "items", "npc": ["hu_in01", "Hunter Guildsman"], "need_job40": true, "items": [["Animal's_Skin", 10], ["Feather_Of_Birds", 10]],
			"say": ["Hunters live off the wild. Bring hides and feathers so I know you can track game."], "goal": "Bring 10 Animal Skins and 10 Bird Feathers to the Hunter Guild in Hugel"},
		{"t": "trial", "npc": ["hu_in01", "Hunter Guildsman"], "map": "job_hunte", "start": [178, 30], "mobs": [["WOLF", 5], ["COCO", 3]], "time": 300,
			"back": ["hu_in01", 380, 372], "goal": "Hunt the marked beasts in the test grounds"},
		{"t": "change", "npc": ["hu_in01", "Hunter Guildsman"], "say": ["Clean shots. Here's your falconer's glove. You're a Hunter."], "goal": "Return to the Hunter Guildsman"},
	]},
	"job_Bard": {"title": "The Wandering Song", "job": "Bard", "from": ["Archer"], "gender": "M", "steps": [
		{"t": "talk", "npc": ["comodo", "Wandering Bard"], "need_job40": true, "say": ["A Bard? Then you must know the old road song. I'll sing a verse, you finish it."],
			"goal": "Find the Wandering Bard in Comodo"},
		{"t": "quiz", "npc": ["comodo", "Wandering Bard"], "pass": 3, "questions": [
			["'The road runs long beneath the...'", ["Silver moon", "Iron gate", "Busy market"], 0],
			["'And every step I take, I...'", ["Sing your name", "Count my coins", "Forget the way"], 0],
			["'Till dawn returns my heart to...'", ["The open sky", "A heavy purse", "The cellar door"], 0]], "goal": "Finish the Bard's song"},
		{"t": "items", "npc": ["comodo", "Wandering Bard"], "items": [["Wing_Of_Butterfly", 1], ["Clover", 10]], "say": ["For luck and for the road home."],
			"goal": "Bring 10 Clovers and a Butterfly Wing"},
		{"t": "change", "npc": ["comodo", "Wandering Bard"], "say": ["Play it like you mean it. You're a Bard now."], "goal": "Become a Bard"},
	]},
	"job_Dancer": {"title": "The Comodo Audition", "job": "Dancer", "from": ["Archer"], "gender": "F", "steps": [
		{"t": "talk", "npc": ["comodo", "Bor Robin"], "need_job40": true, "say": ["Dancers are the heart of Comodo. Pass Aile's audition on the stage and you're in."],
			"goal": "Find Bor Robin in Comodo"},
		{"t": "dance", "npc": ["comodo", "Bor Robin"], "rounds": 4, "goal": "Pass the dance audition"},
		{"t": "change", "npc": ["comodo", "Bor Robin"], "say": ["The crowd loved you. Welcome to the troupe, Dancer!"], "goal": "Become a Dancer"},
	]},
	"job_Blacksmith": {"title": "Forge and Hammer", "job": "Blacksmith", "from": ["Merchant"], "steps": [
		{"t": "zeny", "npc": ["ein_in01", "Guildsman"], "need_job40": true, "amount": 10000, "say": ["The forge doesn't run on wishes. 10,000 zeny for the guild's coal."],
			"goal": "Pay the Blacksmith Guild in Einbech"},
		{"t": "items", "npc": ["ein_in01", "Guildsman"], "items": [["Iron", 10], ["Coal", 5], ["Iron_Ore", 10]], "say": ["Ore, iron and coal. You'll learn to make something of them."],
			"goal": "Bring 10 Iron Ore, 10 Iron and 5 Coal"},
		{"t": "quiz", "npc": ["ein_in01", "Guildsman"], "pass": 3, "questions": [
			["Refining past the safe limit may...", ["Break the item", "Double its price", "Change its element"], 0],
			["Which stone refines armor?", ["Elunium", "Oridecon", "Phracon"], 0],
			["Adrenaline Rush speeds up attacks with...", ["Axes and maces", "Bows", "Daggers"], 0]], "goal": "Answer the Guildsman"},
		{"t": "change", "npc": ["ein_in01", "Guildsman"], "say": ["Here's your apron and hammer. You're a Blacksmith."], "goal": "Become a Blacksmith"},
	]},
	"job_Alchemist": {"title": "The Alchemist's Formula", "job": "Alchemist", "from": ["Merchant"], "steps": [
		{"t": "zeny", "npc": ["alde_alche", "Alchemist Guildsman"], "need_job40": true, "amount": 50000, "say": ["Alchemy is expensive. 50,000 zeny for your first lab equipment."],
			"goal": "Pay the Alchemist Guild in Al de Baran"},
		{"t": "items", "npc": ["alde_alche", "Alchemist Guildsman"], "items": [["Red_Herb", 10], ["Empty_Bottle", 10], ["Sticky_Mucus", 5]],
			"say": ["Herbs, bottles and a binding agent. Let's see if you can follow a formula."], "goal": "Bring 10 Red Herbs, 10 Empty Bottles, 5 Sticky Mucus"},
		{"t": "quiz", "npc": ["alde_alche", "Master Alchemist"], "pass": 3, "questions": [
			["Red Herb plus Empty Bottle makes...", ["Red Potion", "Blue Potion", "Poison"], 0],
			["Acid Terror ignores...", ["Defense", "Element", "Size"], 0],
			["A homunculus is created from...", ["An embryo", "A card", "A gemstone"], 0]], "goal": "Answer the Master Alchemist"},
		{"t": "change", "npc": ["alde_alche", "Alchemist Guildsman"], "say": ["Formula correct. Welcome, Alchemist."], "goal": "Become an Alchemist"},
	]},
	"job_Assassin": {"title": "The Silent Blade", "job": "Assassin", "from": ["Thief"], "steps": [
		{"t": "quiz", "npc": ["in_moc_16", "Guildsman"], "need_job40": true, "pass": 3, "questions": [
			["An assassin's greatest weapon is...", ["Patience", "Noise", "Pride"], 0],
			["Katars are wielded...", ["With both hands", "With one hand", "On the back"], 0],
			["Enchant Poison gives your weapon the...", ["Poison element", "Fire element", "Holy element"], 0]],
			"goal": "Find the Assassin Guild south of Morroc and answer its questions"},
		{"t": "trial", "npc": ["in_moc_16", "Guildsman"], "map": "in_moc_16", "start": [21, 160], "mobs": [["SCORPION", 4], ["SOLDIER_SKELETON", 2]], "time": 240,
			"back": ["in_moc_16", 19, 40], "goal": "Eliminate the targets"},
		{"t": "change", "npc": ["in_moc_16", "Guildsman"], "say": ["Clean work. Nobody will ever know your name, Assassin."], "goal": "Become an Assassin"},
	]},
	"job_Rogue": {"title": "Honor Among Rogues", "job": "Rogue", "from": ["Thief"], "steps": [
		{"t": "items", "npc": ["in_rogue", "Rogue Guildsman"], "need_job40": true, "items": [["Garlet", 10], ["Shell", 10], ["Feather", 10]],
			"say": ["Want in? Pay your dues in goods. No questions asked."], "goal": "Bring 10 Garlets, 10 Shells and 10 Feathers to the Rogue hideout"},
		{"t": "talk", "npc": ["in_rogue", "Mr. Smith"], "say": ["The Guildsman sent you? Fine. Tell him the package is... handled."], "goal": "Find Mr. Smith in the hideout"},
		{"t": "trial", "npc": ["in_rogue", "Rogue Guildsman"], "map": "in_rogue", "start": [360, 115], "mobs": [["DESERT_WOLF", 4], ["THIEF_BUG", 4]], "time": 240,
			"back": ["in_rogue", 360, 118], "goal": "Clear the hideout's tunnel"},
		{"t": "change", "npc": ["in_rogue", "Rogue Guildsman"], "say": ["You're one of us now, Rogue. Don't steal from family."], "goal": "Become a Rogue"},
	]},

	# ------------------------------------------------------------------ expanded classes
	"job_Supernovice": {"title": "The Stubborn Novice", "job": "Supernovice", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["aldeba_in", "Tzerero"], "need_job10": true, "need_base": 45, "say": [
			"Most Novices pick a guild and never look back. A rare few refuse to choose, and learn a little of everything instead.",
			"That path is lonely and hard. If you're stubborn enough, bring me proof you can provide for yourself."],
			"goal": "Speak with Tzerero in Al De Baran (Base Lv 45, Job Lv 10)"},
		{"t": "items", "npc": ["aldeba_in", "Tzerero"], "items": [["Sticky_Mucus", 30], ["Resin", 30]],
			"say": ["Good. Sticky work, and you didn't give up halfway. Now go and see Esseray."], "goal": "Bring Tzerero 30 Sticky Mucus and 30 Resin"},
		{"t": "talk", "npc": ["aldeba_in", "Esseray"], "say": [
			"Tzerero sent you? He always asks me the same thing: will this one carry on with no guild to lean on?",
			"I've watched you. Tell him I believe you will."], "goal": "Speak with Esseray"},
		{"t": "change", "npc": ["aldeba_in", "Tzerero"], "say": ["No guild, no master, no limits. Go on, Super Novice."], "goal": "Return to Tzerero"},
	]},
	"job_Taekwon": {"title": "The First Kick", "job": "Taekwon", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["payon", "Taekwon Master"], "need_job10": true, "say": [
			"Swords, bows, books... all borrowed strength. A Taekwon carries everything they need in their own two legs.",
			"Before I teach you, I want to know whether you listen."], "goal": "Find the Taekwon Master in Payon (Job Lv 10)"},
		{"t": "quiz", "npc": ["payon", "Taekwon Master"], "pass": 3, "questions": [
			["A Taekwon fights with...", ["Their feet", "A spear", "Borrowed magic"], 0],
			["Before a kick lands, you must first...", ["Find your stance", "Shout your name", "Close your eyes"], 0],
			["The strongest kick is the one that...", ["Flows from the one before", "Comes from the highest jump", "Uses the heaviest boots"], 0]],
			"goal": "Answer the Taekwon Master's questions"},
		{"t": "change", "npc": ["payon", "Taekwon Master"], "say": ["Bow. ...Good. From today you are a Taekwon."], "goal": "Become a Taekwon"},
	]},
	"job_Gunslinger": {"title": "The Gunsmith's Test", "job": "Gunslinger", "from": ["Novice"], "steps": [
		{"t": "items", "npc": ["que_ng", "Master Miller"], "need_job10": true, "items": [["Zargon", 3], ["Fluff", 3], ["Wooden_Block", 1], ["Shell", 10], ["Green_Herb", 3], ["Colorful_Shell", 3]],
			"say": ["A gun is a promise of a hundred careful parts. Bring me the makings of your first one and we'll see if you have the patience."],
			"goal": "Bring Master Miller (Gunslinger Guild, through Einbroch) 3 Zargon, 3 Fluff, 1 Wooden Block, 10 Shells, 3 Green Herbs, 3 Colorful Shells"},
		{"t": "items", "npc": ["payon", "Wise Bull Horn"], "items": [["Milk", 1]], "say": [
			"Miller's apprentice, eh? He sends every one of you to me. The bull spirit asks only one thing of a hunter: share what you have.",
			"...Fresh milk. The spirit is pleased. Tell Miller you have a steady hand."], "goal": "Bring the Wise Bull Horn in Payon a bottle of Milk"},
		{"t": "change", "npc": ["que_ng", "Master Miller"], "say": ["Steady hand, steady heart. Take this badge, Gunslinger, and keep your powder dry.",
			"And this Six Shooter. Johnny Waiker sells bullets; no gun fires without them."], "reward": [["Six_Shooter", 1]], "goal": "Return to Master Miller"},
	]},
	# kRO's Druid job change (owner 2026-10-22: "try importing the kRO Druid job change quest"):
	# kRO's own places and people (a Druid in Izlude, the Sanctuary of Veledor and its elder Bedr,
	# from the kRO client's navigation data and quest log; the map from its data.grf,
	# tools/import_veledor.py); the dialogue is our own, as kRO's is server-side
	"job_Druid": {"title": "The Whispering Sanctuary", "job": "Druid", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["izlude", "Druid"], "need_job10": true, "say": [
			"You hear it too, don't you? Under the noise of the harbour, the trees are talking.",
			"Few Novices notice. Those who do are welcome in our sanctuary. Hold still, the branches will carry you."],
			"warp": ["veledor", 150, 24], "goal": "Speak with the Druid at Izlude's northern edge (Job Lv 10)"},
		{"t": "talk", "npc": ["veledor", "Bedr"], "say": [
			"So the grove let you in. I am Bedr. Every Druid in Rune-Midgard has sat where you are standing.",
			"We do not borrow strength from blades or books. We listen to the three Truths: the Truth of Ice, the Truth of Wind, the Truth of Earth.",
			"Tell me what you have understood, and we shall see whether the Truths answer you."],
			"goal": "Find Bedr, the elder of the Sanctuary of Veledor"},
		{"t": "quiz", "npc": ["veledor", "Bedr"], "pass": 3, "questions": [
			["The Truth of Ice teaches...", ["Stillness: to wait until the moment comes", "To strike first, always", "To fear the cold"], 0],
			["The Truth of Wind teaches...", ["To move with what moves around you", "To stand against every storm", "To run from danger"], 0],
			["The Truth of Earth teaches...", ["Patience: what grows slowly holds firm", "To take what the land gives and leave", "To dig for treasure"], 0],
			["When a Druid takes the form of a wolf or a raptor, they...", ["Remain themselves, only wilder", "Forget who they were", "Become a monster"], 0]],
			"goal": "Answer Bedr's questions about the three Truths"},
		{"t": "items", "npc": ["veledor", "Bedr"], "items": [["Tree_Root", 5], ["Feather_Of_Birds", 5], ["Clover", 3]], "say": [
			"Roots for the earth, feathers for the wind, clover for the patience to look for it. Give them to the grove.",
			"...Listen. The leaves have gone quiet. They are listening to you now."],
			"goal": "Bring Bedr 5 Tree Roots, 5 Feathers of Birds and 3 Clovers"},
		{"t": "change", "npc": ["veledor", "Bedr"], "say": ["Rise, Druid. The wild will answer when you call it.",
			"Take this axe. A Druid clears their own path through the forest."], "reward": [["Axe", 1]], "goal": "Become a Druid"},
	], "access": [["izlude", "Druid", ["veledor", 150, 24], "Travel to the Sanctuary of Veledor"]]},
	"job_Ninja": {"title": "The Hidden Village", "job": "Ninja", "from": ["Novice"], "steps": [
		{"t": "talk", "npc": ["alberta", "Akagi"], "need_job10": true, "say": [
			"You noticed me. Few do. There is a village that does not appear on any map, and it is looking for students.",
			"Close your eyes."], "warp": ["que_ng", 30, 62], "goal": "Find the quiet stranger in Alberta (Job Lv 10)"},
		{"t": "items", "npc": ["que_ng", "Kuuga Gai"], "items": [["Cyfar", 5], ["Phracon", 1]],
			"say": ["Akagi brought you? Then you will train. First, bring what a ninja needs to make their own tools."], "goal": "Bring Kuuga Gai 5 Cyfar and 1 Phracon"},
		{"t": "quiz", "npc": ["que_ng", "Kuuga Gai"], "pass": 3, "questions": [
			["A ninja's first weapon is...", ["Silence", "A loud war cry", "Heavy armour"], 0],
			["When the enemy is stronger, you...", ["Strike from where they are not looking", "Charge them head on", "Surrender"], 0],
			["A ninja's name is known to...", ["Almost no one", "Everyone in town", "Every guild master"], 0]],
			"goal": "Answer Kuuga Gai's questions"},
		{"t": "change", "npc": ["que_ng", "Kuuga Gai"], "say": ["From now on, walk softly. You are a Ninja."], "goal": "Become a Ninja"},
	]},
	"job_Star_Gladiator": {"title": "The Sun, Moon and Stars", "job": "Star_Gladiator", "from": ["Taekwon"], "steps": [
		{"t": "talk", "npc": ["payon", "Moohyun"], "need_job40": true, "say": [
			"You want to borrow the strength of the heavens? The sun, the moon and the stars do not lend it lightly.",
			"Find the Wandering Master in Comodo. He knows the old way."], "goal": "Speak with Moohyun in Payon"},
		{"t": "items", "npc": ["comodo", "Wandering Master"], "items": [["Rough_Wind", 1], ["Great_Nature", 1], ["Mistic_Frozen", 1], ["Flame_Heart", 1]],
			"say": ["Wind, earth, water and fire. All four, and you may climb to the hall of the stars."], "goal": "Bring the Wandering Master one Rough Wind, Great Nature, Mystic Frozen and Flame Heart"},
		{"t": "talk", "npc": ["comodo", "Wandering Master"], "say": ["Then go. Three keepers wait for you."], "warp": ["job_star", 29, 28], "goal": "Ask the Wandering Master to send you to the hall"},
		{"t": "quiz", "npc": ["job_star", "Daru"], "pass": 3, "questions": [
			["The sun's strength is greatest...", ["At noon", "At midnight", "Under cover"], 0],
			["A Star Gladiator remembers...", ["The places and foes they choose", "Only their own name", "Nothing at all"], 0],
			["The stars reward...", ["Patience", "Haste", "Luck alone"], 0]],
			"goal": "Answer Daru, the first keeper"},
		{"t": "trial", "npc": ["job_star", "Beeryu"], "map": "job_star", "start": [95, 28], "mobs": [["ORK_WARRIOR", 4], ["MANTIS", 3]], "time": 240,
			"back": ["job_star", 95, 30], "goal": "Win Beeryu's trial of strength"},
		{"t": "items", "npc": ["job_star", "Cheehee"], "items": [["Star_Crumb", 1], ["Sparkling_Dust", 1]],
			"say": ["A crumb of a star and its dust. You have touched the sky."], "goal": "Bring Cheehee a Star Crumb and a Sparkling Dust"},
		{"t": "change", "npc": ["payon", "Moohyun"], "say": ["The heavens answer you now. Rise, Star Gladiator."], "goal": "Return to Moohyun in Payon"},
	]},
	"job_Soul_Linker": {"title": "Voices of the Spirits", "job": "Soul_Linker", "from": ["Taekwon"], "steps": [
		{"t": "items", "npc": ["morocc_in", "Kid"], "need_job40": true, "items": [["Crystal_Jewel__", 1], ["Immortal_Heart", 1], ["Witherless_Rose", 1]],
			"say": ["You hear them too, don't you? The ones who aren't there. Bring me something bright, something that won't die and something that won't wither."],
			"goal": "Bring the Kid in Morroc a 3 carat Diamond, an Immortal Heart and a Witherless Rose"},
		{"t": "talk", "npc": ["morocc_in", "Kid"], "say": ["Hold these and listen. Someone is waiting on the other side."], "warp": ["job_soul", 30, 27], "goal": "Let the Kid show you the way"},
		{"t": "talk", "npc": ["job_soul", "Monk Spirit"], "say": ["I trained my body my whole life. Lend me yours for a moment and I'll show you what it remembers."], "goal": "Listen to the Monk Spirit"},
		{"t": "talk", "npc": ["job_soul", "Sage Spirit"], "say": ["Knowledge doesn't end with the one who gathered it. Carry a little of mine."], "goal": "Listen to the Sage Spirit"},
		{"t": "talk", "npc": ["job_soul", "Alchemist Spirit"], "say": ["Every mixture I made is still out there somewhere. Remember me when you see one."], "goal": "Listen to the Alchemist Spirit"},
		{"t": "change", "npc": ["job_soul", "Maia", [30, 31]], "say": ["They chose you. From now on you will speak for them, Soul Linker."], "goal": "Speak with Maia"},
	]},

	# ------------------------------------------------------------------ access / story quests
	# (owner 2026-10-20) the dungeons these open are unreachable without them; once done, the
	# gate NPC ("access") takes you there any time
	"story_Thanatos": {"title": "The Tower of Thanatos", "job": "", "story": true, "min_base": 80, "steps": [
		{"t": "talk", "npc": ["hu_fild01", "Tower Keeper"], "need_base": 80, "say": [
			"Nobody climbs that tower and comes back the same. Something up there is still grieving, and its sorrow has teeth.",
			"If you must go, I'll open the way. Speak to the guide inside."], "warp": ["tha_scene01", 131, 220], "goal": "Speak with the Tower Keeper in the Hugel fields (Base Lv 80)"},
		{"t": "items", "npc": ["tha_t01", "Guide", [149, 78]], "items": [["Piece_Of_Memory_Green", 1], ["Piece_Of_Memory_Purple", 1]],
			"say": ["Fragments of the tower's memory... they glow when they're near each other. With these, the upper stair will answer you."],
			"goal": "Bring the tower's guide a green and a purple Piece of Memory (dropped inside)"},
		{"t": "talk", "npc": ["tha_t02", "Entrance Guide"], "say": ["The memories open the stair. Go up, and keep your wits."],
			"warp": ["tha_t03", 219, 159], "goal": "Show the Entrance Guide on the 2nd floor the way up"},
	], "access": [["hu_fild01", "Tower Keeper", ["tha_scene01", 131, 220], "Enter the Tower of Thanatos"],
		["tha_t02", "Entrance Guide", ["tha_t03", 219, 159], "Climb to the 3rd floor"]]},
	"story_Kiel": {"title": "The Robot Factory", "job": "", "story": true, "min_base": 60, "steps": [
		{"t": "items", "npc": ["yuno_in01", "Pub Master"], "need_base": 60, "items": [["Tavern_Wine", 1]],
			"say": ["Kiel Hyre's academy? Nobody's heard from the old man in years. Buy a drink and I'll tell you who might know more: the kid out by the fountain."],
			"goal": "Bring the Juno Pub Master a Tavern Wine (Base Lv 60)"},
		{"t": "items", "npc": ["yuno", "Little Kid"], "items": [["Cacao", 5], ["Milk", 7]],
			"say": ["Hot chocolate! The robots at the academy used to make it for us. My friend Hanie still waits by the academy gate."],
			"goal": "Bring the little kid in Juno 5 Cacao and 7 Milk"},
		{"t": "items", "npc": ["lighthalzen", "Windmill Owner"], "items": [["Cheese", 2]],
			"say": ["The academy bought its parts from my mill. Here, a card that once opened their gate. Don't tell anyone where you got it."],
			"goal": "Bring the Windmill Owner in Lighthalzen 2 Cheese"},
		{"t": "talk", "npc": ["yuno_fild08", "Hanie"], "say": ["You have the card? Then the guard will let you in. Please find out what happened to everyone."],
			"warp": ["kh_school", 71, 155], "goal": "Speak with Hanie at the academy gate (Juno fields)"},
		{"t": "talk", "npc": ["kh_school", "Lady"], "say": [
			"The students... they were never students. Kiel built them. When he vanished, so did his reason for keeping them kind.",
			"There's a grave behind the school. The way down to his factory starts there."], "goal": "Speak with the lady in the academy"},
		{"t": "talk", "npc": ["yuno_fild08", "Grave"], "say": ["\"Here lies the one who taught machines to dream.\" The stone slides aside onto a dark stair."],
			"warp": ["kh_dun01", 3, 230], "goal": "Find the grave behind the academy"},
	], "access": [["yuno_fild08", "Grave", ["kh_dun01", 3, 230], "Go down to the Robot Factory"],
		["yuno_fild08", "Hanie", ["kh_school", 71, 155], "Enter the academy"]]},
	"story_Juperos": {"title": "The Ruins of Juperos", "job": "", "story": true, "min_base": 60, "steps": [
		{"t": "talk", "npc": ["yuno_in04", "Scholar"], "need_base": 60, "say": [
			"Juperos was a city of machines long before Juno. Its lower levels are sealed, and the old records say how to wake the lifts.",
			"The files are on the desk behind me. Read them."], "goal": "Speak with the Scholar in Juno's library (Base Lv 60)"},
		{"t": "talk", "npc": ["yuno_in04", "Bundle of Files"], "say": ["A drawing of a bronze statue, its hand pointing down. Under it: \"the guardian opens the way for those who know its name\"."],
			"goal": "Read the bundle of files"},
		{"t": "talk", "npc": ["juperos_01", "Bronze Statue"], "say": ["You speak the name from the files. Gears grind deep below, and the floor at the statue's feet opens."],
			"warp": ["juperos_02", 128, 278], "goal": "Wake the bronze statue in the Juperos ruins"},
	], "access": [["juperos_01", "Bronze Statue", ["juperos_02", 128, 278], "Go down to the lower ruins"],
		["juperos_02", "3F Gate Switch", ["jupe_core", 150, 285], "Open the gate to the core"]]},
	"story_Sanctuary": {"title": "The Sanctuary of Rachel", "job": "", "story": true, "min_base": 70, "steps": [
		{"t": "talk", "npc": ["rachel", "Sincere Follower Urstia"], "need_base": 70, "say": [
			"The temple's inner sanctuary is closed to outsiders. The priests will only open it for someone the faithful vouch for.",
			"Help the people of Rachel. Start with Katinshuell, in the temple quarter."], "goal": "Speak with the follower Urstia in Rachel (Base Lv 70)"},
		{"t": "items", "npc": ["ra_in01", "Katinshuell"], "items": [["Holy_Water", 5], ["Crystal_Of_Snow", 1]],
			"say": ["Holy water for the sick and a snow crystal for the shrine. You're kind. Mr. Shendar should hear about you."],
			"goal": "Bring Katinshuell 5 Holy Water and a Snow Crystal"},
		{"t": "talk", "npc": ["ra_in01", "Mr. Shendar"], "say": ["Katinshuell vouches for you, and she trusts no one. Go to the temple; the doors will open."],
			"goal": "Speak with Mr. Shendar"},
		{"t": "talk", "npc": ["ra_temple", "Temple Entrance"], "say": ["The great doors swing open for you."], "warp": ["ra_temin", 169, 23],
			"goal": "Enter the temple of Rachel"},
	], "access": [["ra_temple", "Temple Entrance", ["ra_temin", 169, 23], "Enter the inner temple"],
		["ra_temple", "Temple Entrance", ["ra_temsky", 99, 11], "Go up to the sanctuary"]]},
	"story_IceCave": {"title": "The Man in the Ice", "job": "", "story": true, "min_base": 60, "steps": [
		{"t": "talk", "npc": ["ice_dun02", "Man Stuck in Ice"], "need_base": 60, "say": [
			"Don't stare, help! I came looking for the frozen necklace of the old legend and the cave froze around me.",
			"A hammer of wind could crack this. I'm sure the one I'm after is deeper in."], "goal": "Speak with the man stuck in the Ice Cave (Base Lv 60)"},
		{"t": "items", "npc": ["ice_dun02", "Man Stuck in Ice"], "items": [["Ice_Piece", 10]],
			"say": ["Ice from the deeper caves! Strike it here... there! I'm free. Take this, I'll never come back for it."],
			"reward": [["Magic_Necklace", 1]], "goal": "Bring 10 Ice Pieces to free the man in the ice"},
	]},

	# ------------------------------------------------------------------ rebirth / transcendent
	"rebirth": {"title": "The Book of Ymir", "job": "Novice_High", "steps": [
		{"t": "talk", "npc": ["yuno_in02", "Metheus Sylphe"], "need_rebirth": true, "say": [
			"You've reached the end of your path... the Book of Ymir says heroes may begin again, stronger.",
			"The Sage Castle asks a donation of 1,285,000 zeny to open the way."], "goal": "Speak with Metheus Sylphe in Juno's library"},
		{"t": "zeny", "npc": ["yuno_in02", "Metheus Sylphe"], "amount": 1285000, "say": ["The way is open. Touch the Heart of Ymir."], "goal": "Donate 1,285,000 zeny"},
		{"t": "talk", "npc": ["yuno_in05", "Heart of Ymir"], "say": ["The crystal heart pulses... and light swallows you."], "warp": ["valkyrie", 48, 80], "goal": "Touch the Heart of Ymir"},
		{"t": "rebirth", "npc": ["valkyrie", "Valkyrie"], "say": ["Hero, you will be born anew. Forget nothing that matters."], "goal": "Meet the Valkyrie"},
	]},
}

## Hidden-in-the-original or missing NPCs we place ourselves: [map, name, cell, model, facing].
const EXTRA_NPCS := [
	["ra_temple", "Temple Entrance", [119, 180], "", 0.0],
	["juperos_01", "Bronze Statue", [99, 112], "", 0.0],
	["yuno_in04", "Bundle of Files", [186, 125], "", 0.0],
	["yuno_fild08", "Grave", [71, 170], "", 0.0],
	["payon", "Taekwon Master", [157, 141], "npc_guard", 180.0],
	["nyd_dun02", "Yggdrasil Gatekeeper", [100, 201], "npc_priest", 180.0],
	["prt_fild03", "Ascetic", [365, 255], "npc_priest", 90.0],
	["prontera", "Kafra Employee", [248, 42], "npc_service", 180.0],
	["yuno_in05", "Heart of Ymir", [49, 43], "", 0.0],
	["valkyrie", "Valkyrie", [48, 86], "npc_priest", 180.0],
	["new_1-3", "Training Instructor", [105, 103], "npc_guard", 180.0],
	# (owner 2026-11-12: "the training grounds instructors shall teleport player to harder levels
	# if they want ... Maps containing willows, spores etc.": one in each harder field too)
	["new_2-3", "Training Instructor", [105, 103], "npc_guard", 180.0],
	["new_4-3", "Training Instructor", [105, 103], "npc_guard", 180.0],
	["new_1-2", "Training Officer", [109, 97], "npc_guard", 180.0],
	# the Career Counselor on every Training Ground level (owner 2026-11-14: "career counselor shall be
	# located here and shall appear in all training ground levels"): new_1-3 85,71, the same cell on the
	# other practice fields, the nearest open cell to it on the levels laid out differently. Every copy
	# is the same counselor (npc_key "new_1-3|Career Counselor", see spawn)
	["new_1-1", "Career Counselor", [94, 62], "npc_townsfolk_a", 0.0],
	["new_1-2", "Career Counselor", [80, 76], "npc_townsfolk_a", 0.0],
	["new_1-3", "Career Counselor", [85, 71], "npc_townsfolk_a", 0.0],
	["new_1-4", "Career Counselor", [88, 68], "npc_townsfolk_a", 0.0],
	["new_2-1", "Career Counselor", [94, 62], "npc_townsfolk_a", 0.0],
	["new_2-2", "Career Counselor", [80, 76], "npc_townsfolk_a", 0.0],
	["new_2-3", "Career Counselor", [85, 71], "npc_townsfolk_a", 0.0],
	["new_3-1", "Career Counselor", [94, 62], "npc_townsfolk_a", 0.0],
	["new_3-2", "Career Counselor", [80, 76], "npc_townsfolk_a", 0.0],
	["new_3-3", "Career Counselor", [85, 71], "npc_townsfolk_a", 0.0],
	["new_4-1", "Career Counselor", [94, 62], "npc_townsfolk_a", 0.0],
	["new_4-2", "Career Counselor", [80, 76], "npc_townsfolk_a", 0.0],
	["new_4-3", "Career Counselor", [85, 71], "npc_townsfolk_a", 0.0],
	["new_5-1", "Career Counselor", [94, 62], "npc_townsfolk_a", 0.0],
	["new_5-2", "Career Counselor", [80, 76], "npc_townsfolk_a", 0.0],
	["new_5-3", "Career Counselor", [85, 71], "npc_townsfolk_a", 0.0],
	# the Druid job change (kRO's places, from its navigation data)
	["izlude", "Druid", [117, 244], "ro3:Model_NPC_2MagicmasterHigh.glb", 180.0],
	["veledor", "Bedr", [77, 259], "ro3:Model_NPC_1KhkyelHigh.glb", 180.0],
	["veledor", "Little Ash Tree", [150, 16], "", 0.0],
]

var _active_trial := {}   ## {"quest", "left", "kills_needed"}
var _course := {}


func _ready() -> void:
	PlayerData.changed.connect(func(): _check_level_steps())
	PlayerData.job_changed.connect(func(_j): sync_far_star())


## Far-Star's quests (the Doram's opening and Lasagna's errands) are the Doram's own (owner
## 2026-11-11: "remove the lasagna / doram quests from all the other classes and characters. The
## other ones besides dorams shall show the main Episodes quests on that tab, not newer Lasagna
## stuff"): nobody else is offered them, shown them on the Story tab or keeps them in the log.
## A character that already had some (they were open to everyone) has them taken out of its log
## and put by under FAR_STAR_SHELF in its save, untouched; they return if it ever is a Doram
## (a Summoner made at the Job Master), step and kills as they were.
const FAR_STAR_SHELF := "far_star_shelf"


static func is_far_star(qid: String) -> bool:
	return qid == "doram" or qid.begins_with("lasa_")


func sync_far_star() -> void:
	var pd := PlayerData
	var shelf: Dictionary = pd.quests.get(FAR_STAR_SHELF, {})
	var moved := false
	if JobMeta.is_doram(pd.job):
		for qid in shelf.keys():
			if not pd.quests.has(qid):
				pd.quests[qid] = shelf[qid]
			moved = true
		pd.quests.erase(FAR_STAR_SHELF)
	else:
		for qid in pd.quests.keys():
			if is_far_star(String(qid)):
				shelf[qid] = pd.quests[qid]
				pd.quests.erase(qid)
				moved = true
		if not shelf.is_empty():
			pd.quests[FAR_STAR_SHELF] = shelf
	if moved:
		updated.emit()


# ------------------------------------------------------------------ state

func state(qid: String) -> Dictionary:
	return PlayerData.quests.get(qid, {})


func step_of(qid: String) -> int:
	return int(state(qid).get("step", -1))


func is_done(qid: String) -> bool:
	var d = state(qid).get("done", false)       # (only a quest's own flag: other entries keep lists under keys of their own)
	return d is bool and d


func start(qid: String) -> void:
	PlayerData.quests[qid] = {"step": 0, "kills": {}, "data": {}}
	updated.emit()


func advance(qid: String) -> void:
	var s := state(qid)
	if s.is_empty():
		start(qid)
		s = state(qid)
	s.step = int(s.step) + 1
	s.kills = {}
	if int(s.step) >= (Q[qid].steps as Array).size():
		s.done = true
	PlayerData.quests[qid] = s
	updated.emit()
	Game.save_game()


func current_step(qid: String) -> Dictionary:
	var i := step_of(qid)
	if i < 0 or is_done(qid):
		return {}
	var steps: Array = Q[qid].steps
	return steps[i] if i < steps.size() else {}


## The quest the tracker shows: training first, then the open job quest.
func active_quest() -> String:
	for qid in PlayerData.quests:
		if not is_done(qid) and Q.has(qid):
			return qid
	return ""


func objective_text() -> String:
	var hw := HalloweenTown.objective_text()
	if hw != "":
		return hw
	var inst := Instances.objective_text()
	if inst != "":
		return inst
	var owd := OverlookDungeon.objective_text()
	if owd != "":
		return owd
	var cos := CosmicDimension.objective_text()
	if cos != "":
		return cos
	var qid := active_quest()
	var road := TownPaths.tracker_line()      # the road quest of the map the player is on (one line)
	if qid == "":
		return road
	if road != "":
		return _job_objective(qid) + "\n" + road
	return _job_objective(qid)


func _job_objective(qid: String) -> String:
	var st := current_step(qid)
	var txt := String(st.get("goal", ""))
	match String(st.get("t", "")):
		"items":
			var parts: Array = []
			for it in st.items:
				parts.append("%s %d/%d" % [GameDB.item_name(String(it[0])), mini(PlayerData.count(String(it[0])), int(it[1])), int(it[1])])
			txt += "\n" + ", ".join(parts)
		"points":
			txt += "\nPoints: %d / %d" % [_points(st), int(st.need)]
		"level":
			if qid == "doram":
				txt += "\nJob Lv %d / %d" % [PlayerData.job_level, int(st.get("job_level", 10))]
			else:
				txt += "\nJob Lv %d / 10 · Basic Skill %d / %d" % [PlayerData.job_level, PlayerData.skill_level("NV_BASIC"), GameDB.BASIC_SKILL_MAX]
		"hunt":
			var kills: Dictionary = state(qid).get("kills", {})
			var parts2: Array = []
			for mid in st.mobs:
				parts2.append("%s %d/%d" % [String(GameDB.monster(String(mid)).get("name", mid)), mini(int(kills.get(mid, 0)), int(st.mobs[mid])), int(st.mobs[mid])])
			txt += "\n" + ", ".join(parts2)
	if not _active_trial.is_empty():
		txt += "\nTime left: %d:%02d · Targets left: %d" % [int(_active_trial.left) / 60, int(_active_trial.left) % 60, _trial_remaining()]
	if not _course.is_empty():
		txt += "\nTime left: %d:%02d" % [int(_course.left) / 60, int(_course.left) % 60]
	return "%s\n%s" % [Q[qid].title, txt]


# ------------------------------------------------------------------ the quest log (Alt+U)

## Where a quest's step happens: [map, NPC name, cell] (null cell when unknown).
func step_place(qid: String, i: int) -> Array:
	var steps: Array = Q[qid].steps
	if i < 0 or i >= steps.size() or not (steps[i] as Dictionary).has("npc"):
		return []
	var n: Array = steps[i].npc
	return [String(n[0]), String(n[1]), n[2] if n.size() > 2 else _npc_cell(String(n[0]), String(n[1]))]


## A NAVI link to a place ([map, name, cell]): clicking it starts the navigation there.
static func place_link(pl: Array, text := "") -> String:
	if pl.is_empty():
		return ""
	var label := text if text != "" else "%s (%s)" % [pl[1], WorldMap.display_name(String(pl[0])).split(",")[0]]
	if pl[2] == null:
		return "[color=#8fd0ff][url=map:%s]%s[/url][/color]" % [pl[0], label]
	return DialogBox.nav_link(label, String(pl[0]), int(pl[2][0]), int(pl[2][1]))


## The main story in order (owner 2026-10-22: "hyperlinks to connect player to the main story
## and objectives ... saved on alt + u quest tab"): the Training Grounds, the first and second
## jobs, rebirth and the transcendent classes, then the story quests by level. Each chapter:
## {"title", "state" (done | current | open | locked), "text", "link"}.
func story_chapters() -> Array:
	var pd := PlayerData
	var out: Array = []
	var job := base_form(pd.job)
	var t := JobMeta.tier(job)
	var trans := JobMeta.is_trans(pd.job) or pd.job == "Novice_High"
	# 1. the Training Grounds (a Doram: Far-Star's Newcomer instead)
	if pd.quests.has("doram"):
		var dd := is_done("doram")
		out.append({"title": "Far-Star's Newcomer", "state": "done" if dd else "current", "text": "" if dd else String(current_step("doram").get("goal", "")),
			"link": "" if dd else place_link(step_place("doram", step_of("doram")))})
	elif pd.quests.has("training") and not is_done("training"):
		out.append({"title": "Training Grounds", "state": "current", "text": String(current_step("training").get("goal", "")),
			"link": place_link(step_place("training", step_of("training")))})
	else:
		out.append({"title": "Training Grounds", "state": "done", "text": "", "link": ""})
	# 2. the first job
	if job == "Novice" and not trans:
		var chosen := String((pd.quests.get("path", {}) as Dictionary).get("data", {}).get("job", ""))
		if chosen != "" and PATHS.has(chosen):
			var qid := String(PATHS[chosen].get("quest", ""))
			var i := step_of(qid) if pd.quests.has(qid) else 0
			out.append({"title": "First job: %s" % JobMeta.display(chosen), "state": "current",
				"text": String(Q[qid].steps[i].get("goal", "")) if qid != "" else "", "link": place_link(step_place(qid, i))})
		else:
			out.append({"title": "First job", "state": "open" if pd.job_level >= 10 or is_done("training") else "locked",
				"text": "Choose a class with the Career Counselor (Job Lv 10).", "link": place_link(COUNSELOR)})
	else:
		out.append({"title": "First job", "state": "done", "text": JobMeta.display(pd.job if t == 1 else String(JobMeta.info(job).get("from", job))), "link": ""})
	# 3. the second job
	if t == 1 and not trans:
		var opts: Array = []
		for qid in Q:
			if (Q[qid].get("from", []) as Array).has(job) and JobMeta.tier(String(Q[qid].job)) == 2:
				var running := pd.quests.has(qid) and not is_done(qid)
				var i := step_of(qid) if running else 0
				opts.append("%s: %s" % [JobMeta.display(String(Q[qid].job)), place_link(step_place(qid, i))])
		out.append({"title": "Second job", "state": "current" if pd.job_level >= 40 else "locked",
			"text": ("Job Lv 40, then any of:" if pd.job_level < 40 else "Take a trial:") + "\n" + "\n".join(opts), "link": ""})
	elif t >= 2 or trans:
		out.append({"title": "Second job", "state": "done", "text": "", "link": ""})
	else:
		out.append({"title": "Second job", "state": "locked", "text": "After your first job.", "link": ""})
	# 4. rebirth and the transcendent classes
	if trans:
		out.append({"title": "Rebirth", "state": "done", "text": "", "link": ""})
		var high_done := JobMeta.tier(pd.job) >= 2
		out.append({"title": "Transcendent class", "state": "done" if high_done else "current",
			"text": "" if high_done else ("Visit your old guild as a High Novice; at Job Lv 40 the Valkyrie awaits."),
			"link": "" if high_done else place_link(["valkyrie", "Valkyrie", [48, 86]])})
	else:
		var ready := t >= 2 and pd.base_level >= 99 and pd.job_level >= 50
		var i := step_of("rebirth") if pd.quests.has("rebirth") else 0
		out.append({"title": "Rebirth", "state": "current" if ready or pd.quests.has("rebirth") else "locked",
			"text": String(Q["rebirth"].steps[i].get("goal", "")) if ready or pd.quests.has("rebirth") else "A second class at Base Lv 99 / Job Lv 50.",
			"link": place_link(step_place("rebirth", i)) if ready or pd.quests.has("rebirth") else ""})
	# 5. the story quests, by level
	# (the main episodes for everyone; Lasagna's chapters and errands for the Doram only)
	var doram := JobMeta.is_doram(pd.job)
	var story: Array = Q.keys().filter(func(q): return Q[q].get("story", false) and (doram or not is_far_star(String(q))))
	story.sort_custom(func(a, b): return int(Q[a].get("min_base", 1)) < int(Q[b].get("min_base", 1)))
	for qid in story:
		var q: Dictionary = Q[qid]
		var st := "done" if is_done(qid) else ("current" if pd.quests.has(qid) else ("open" if pd.base_level >= int(q.get("min_base", 1)) else "locked"))
		var i := step_of(qid) if pd.quests.has(qid) and not is_done(qid) else 0
		out.append({"title": String(q.title), "state": st,
			"text": "" if st == "done" else ("From Base Lv %d." % int(q.get("min_base", 1)) if st == "locked" else String(q.steps[i].get("goal", ""))),
			"link": "" if st == "done" or st == "locked" else place_link(step_place(qid, i))})
	# the Overlook Water Dungeon (Base Lv 30-85): five floors of hunts, then a card
	var ow: Dictionary = pd.quests.get("overlook", {})
	var ow_done := String(ow.get("card", "")) != ""
	var ow_state := "done" if ow_done else ("current" if int(ow.get("done", 0)) > 0 or int(ow.get("taken", 0)) > 0 else
		("open" if pd.base_level >= OverlookDungeon.MIN_LV and pd.base_level <= OverlookDungeon.MAX_LV else "locked"))
	var ow_text := "Base Lv %d ~ %d: five floors of hunts, then a Byalan card of your choice." % [OverlookDungeon.MIN_LV, OverlookDungeon.MAX_LV]
	if ow_state == "current":
		ow_text = OverlookDungeon.objective_text().substr(OverlookDungeon.objective_text().find("\n") + 1) if OverlookDungeon.objective_text() != "" \
			else "Floors cleared: %d / 5. Take the next floor's notice." % int(ow.get("done", 0))
	var ow_place: Array = OverlookDungeon.SIGN if ow_state != "current" or int(ow.get("taken", 0)) == 0 and int(ow.get("done", 0)) == 0 else \
		[OverlookDungeon.BOARDS[mini(maxi(int(ow.get("taken", 0)) - 1, int(ow.get("done", 0))), 4)][0], "Sign Board F%d" % (mini(maxi(int(ow.get("taken", 0)) - 1, int(ow.get("done", 0))), 4) + 1),
		OverlookDungeon.BOARDS[mini(maxi(int(ow.get("taken", 0)) - 1, int(ow.get("done", 0))), 4)][1]]
	out.append({"title": "Overlook Water Dungeon", "state": ow_state, "text": "" if ow_done else ow_text,
		"link": "" if ow_done or ow_state == "locked" else place_link(ow_place)})
	# New Dimensions (Base Lv 99): the cosmic dimension's main quest
	# then Endless Dimensions (owner 2026-11-17): the Cosmic Endless Tower, the last climb
	for cd in [CosmicDimension.chapter(), CosmicDimension.endless_chapter()]:
		if not cd.is_empty():
			out.append({"title": cd.title, "state": cd.state, "text": cd.text,
				"link": place_link(cd.place) if not (cd.place as Array).is_empty() and cd.state in ["open", "current"] else ""})
	return out


## Where the active objective is: {"map", "cell"} (for the guidance marker).
func objective_target() -> Dictionary:
	if OverlookDungeon.objective_text() != "" and Instances.objective_text() == "" and HalloweenTown.objective_text() == "":
		return OverlookDungeon.objective_target()
	if CosmicDimension.objective_text() != "" and Instances.objective_text() == "" and HalloweenTown.objective_text() == "":
		return CosmicDimension.objective_target()
	var qid := active_quest()
	if qid == "":
		return {}
	var st := current_step(qid)
	if st.has("npc"):
		var npc: Array = st.npc
		var cell = npc[2] if npc.size() > 2 else _npc_cell(String(npc[0]), String(npc[1]))
		return {"map": String(npc[0]), "cell": cell}
	return {}


func _npc_cell(map_id: String, name: String):
	var p := "res://data/maps/%s.json" % map_id
	if not FileAccess.file_exists(p):
		return null
	if not _cell_cache.has(map_id):
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		_cell_cache[map_id] = d.get("npcs", []) if d else []
	for n in _cell_cache[map_id]:
		if String(n.name) == name:
			return [int(n.x), int(n.y)]
	for e in EXTRA_NPCS + OverlookDungeon.extra_npcs() + Pvp.extra_npcs() + Cheffenia.extra_npcs() + CosmicDimension.extra_npcs() + Airships.extra_npcs() + CostumeTailor.extra_npcs() + TownPaths.extra_npcs():
		if e[0] == map_id and e[1] == name:
			return e[2]
	return null


var _cell_cache := {}


## Next map to walk into on the way from `from` to `to` (breadth-first over warp links).
func next_hop(from: String, to: String) -> String:
	if from == to:
		return to
	var idx := WorldMap.index()
	var prev := {from: ""}
	var queue: Array = [from]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for nb in idx.get(cur, {}).get("links", []):
			if prev.has(nb):
				continue
			prev[nb] = cur
			if nb == to:
				var step: String = nb
				while prev[step] != from:
					step = prev[step]
				return step
			queue.append(nb)
	return ""


# ------------------------------------------------------------------ NPC hooks

## Called while placing imported NPCs: quest givers become quest NPCs.
func npc_for(map_id: String, n: Dictionary) -> Dictionary:
	var name := String(n.name)
	if Instances.entry_for(map_id, name) != "" or Pvp.handles_npc(map_id, name):
		return {"npc_key": "%s|%s" % [map_id, name], "lines": ["..."]}
	if Lasagna.handles_npc(map_id, name):
		return {"npc_key": "%s|%s" % [map_id, name], "lines": ["..."]}
	if Exchanges.has(map_id, name) and not _is_step_npc(map_id, name):
		return {"npc_key": "%s|%s" % [map_id, name], "lines": ["..."], "n_shop": n.get("shop", [])}
	for qid in Q:
		for st in Q[qid].steps:
			if st.has("npc") and String(st.npc[0]) == map_id and String(st.npc[1]) == name:
				if st.npc.size() > 2 and (int(st.npc[2][0]) != int(n.x) or int(st.npc[2][1]) != int(n.y)):
					continue
				return {"npc_key": "%s|%s" % [map_id, name], "lines": NpcCatalog._lines(Game.main.map, name, String(n.sprite)) if Game.main and Game.main.map is WorldMap else ["..."]}
	return {}


## Whether the quest book has business with this NPC right now: a running quest's current step is
## here, or a quest the player may take starts here.
## The quest mark over an NPC's head and on the minimap, as in the official client (owner
## 2026-11-10: "put a quest balloon over npc's heads when a quest is available, just like in
## official RO"): "new" (a "!": a quest this character can take starts here), "go" (a "?": a
## running quest's next step is here), or "". Worked out at most twice a second.
var _marks := {}
var _marks_ms := 0


func npc_mark(key: String) -> String:
	var ms := Time.get_ticks_msec()
	if ms - _marks_ms > 500:
		_marks.clear()
		_marks_ms = ms
	if not _marks.has(key):
		_marks[key] = _npc_mark(key)
	return _marks[key]


func _npc_mark(key: String) -> String:
	if key == "":
		return ""
	if TownPaths.npc_mark(key) != "":
		return "go"
	for qid in PlayerData.quests:
		if Q.has(qid) and not is_done(qid):
			var st := current_step(qid)
			if st.has("npc") and "%s|%s" % [String(st.npc[0]), String(st.npc[1])] == key:
				return "go"
	for qid in Q:
		if PlayerData.quests.has(qid) or (Q[qid].steps as Array).is_empty():
			continue
		var st0: Dictionary = Q[qid].steps[0]
		if not st0.has("npc") or "%s|%s" % [String(st0.npc[0]), String(st0.npc[1])] != key or not _eligible(qid):
			continue
		# a class's guild only has something for a Novice who is ready for it
		if st0.get("need_job10", false) and (PlayerData.job_level < 10 or PlayerData.skill_level("NV_BASIC") < GameDB.BASIC_SKILL_MAX):
			continue
		return "new"
	return ""


func wants_npc(key: String) -> bool:
	for qid in PlayerData.quests:
		if Q.has(qid) and not is_done(qid):
			var st := current_step(qid)
			if st.has("npc") and "%s|%s" % [String(st.npc[0]), String(st.npc[1])] == key:
				return true
	for qid in Q:
		if not PlayerData.quests.has(qid) and (Q[qid].steps as Array).size() > 0:
			var st0: Dictionary = Q[qid].steps[0]
			if st0.has("npc") and "%s|%s" % [String(st0.npc[0]), String(st0.npc[1])] == key and _eligible(qid):
				return true
	return false


func _is_step_npc(map_id: String, name: String) -> bool:
	for qid in Q:
		for st in Q[qid].steps:
			if st.has("npc") and String(st.npc[0]) == map_id and String(st.npc[1]) == name:
				return true
	return false


## Adds quest NPCs the imported data doesn't show (hidden in the original) and trial props.
func decorate(map: WorldMap) -> void:
	var present := {}
	for c in map.get_children():
		if c is Npc:
			present[c.display_name + "@" + str(map.cell_at(c.global_position))] = true
	for e in EXTRA_NPCS + OverlookDungeon.extra_npcs() + Pvp.extra_npcs() + Cheffenia.extra_npcs() + CosmicDimension.extra_npcs() + Airships.extra_npcs() + CostumeTailor.extra_npcs() + TownPaths.extra_npcs():
		if e[0] != map.map_id:
			continue
		var cell := Vector2i(int(e[2][0]), int(e[2][1]))
		var found := false
		for c in map.get_children():
			if c is Npc and c.display_name == e[1] and map.cell_at(c.global_position).distance_to(cell) < 3:
				found = true
				break
		if found:
			continue
		var npc := Npc.new()
		npc.display_name = e[1]
		npc.kind = "quest"
		var nk := "%s|%s" % [e[0], e[1]]
		if e[1] == COUNSELOR[1]:
			nk = "%s|%s" % [COUNSELOR[0], COUNSELOR[1]]     # one counselor on every level: the same talk and marks
		npc.params = {"npc_key": nk, "lines": ["..."]}
		if e[3] is Dictionary:                      # a character's look (CharacterVisual): class, hair, clothes, gear
			npc.look = (e[3] as Dictionary).duplicate(true)
			npc.position = map.cell_center(map.nearest_walkable(cell))
			npc.rotation_degrees.y = e[4]
			map.add_child(npc)
			continue
		npc.model_path = AssetPaths.character(e[3] if e[3] != "" and not String(e[3]).contains(":") else "npc_priest")   # (ro3: / cosmic: below)
		if String(e[3]).begins_with("ro3:") and ResourceLoader.exists(NpcCatalog.RO3_NPCS + String(e[3]).substr(4)) \
				and not NpcCatalog.ro3_headless(String(e[3]).substr(4)):
			npc.model_path = NpcCatalog.RO3_NPCS + String(e[3]).substr(4)
			npc.model_scale = NpcCatalog.ro3_scale(npc.model_path)
		elif String(e[3]).begins_with("res://") and ResourceLoader.exists(String(e[3])):
			npc.model_path = String(e[3])             # a prop (the PvP ranking boards), [5] its scale
			npc.model_scale = float(e[5]) if e.size() > 5 else 1.0
			npc.set_meta("still", true)
		npc.hide_model = e[3] == "" or String(e[3]).begins_with("cosmic:")
		# (a crystal or a statue stands on its own spot, on its dais: the Heart of Ymir went 8 cells off it, onto the
		# nearest floor; it is talked to from that floor, Npc.talk_reach)
		npc.position = map.cell_center(cell if e[3] == "" else map.nearest_walkable(cell))
		npc.rotation_degrees.y = e[4]
		if e[1] == COUNSELOR[1]:
			npc.position = _hilltop(map, npc.position)
			npc.set_meta("keep_facing", true)
			npc.set_meta("center_model", true)
		if e[1] == Cheffenia.GATEKEEPER:
			npc.set_meta("keep_facing", true)     # (looks to the street's middle with Prontera's rows: owner 2026-11-27)
		map.add_child(npc)
		if e[3] == "":
			_crystal(map, npc.position)
		elif String(e[3]).begins_with("cosmic:"):
			npc.set_meta("rift_visual", CosmicDimension.rift_visual(map, npc.position, String(e[3]).substr(7)))
	CosmicDimension.decorate(map)


## The middle of the top of the ground round `at` (within 1.5 cells): the Career Counselor stands on her hill's
## top, not on the middle of a cell on its slope (owner 2026-11-30: "shall be better centered on top of her small
## hill"). Ground without a rise there: `at` as it was.
static func _hilltop(map: WorldMap, at: Vector3) -> Vector3:
	var pts: Array = []
	var top := -INF
	for iz in range(-6, 7):
		for ix in range(-6, 7):
			var q := at + Vector3(ix, 0, iz) * (WorldMap.CELL * 0.25)
			q.y = map.ground_height(q)
			pts.append(q)
			top = maxf(top, q.y)
	if top < map.ground_height(at) + 0.04:
		return at
	var sum := Vector3.ZERO
	var n := 0
	for q in pts:
		if (q as Vector3).y > top - 0.12:
			sum += q
			n += 1
	var mid := sum / float(n)
	mid.y = map.ground_height(mid)
	return mid


func _crystal(map: WorldMap, at: Vector3) -> void:
	var b := MeshBatch.new()
	b.cylinder(Transform3D(Basis(), at), 0.5, 0.0, 2.2, Color(0.6, 0.85, 1.0), 6, "glow")
	b.cylinder(Transform3D(Basis(Vector3.RIGHT, PI), at + Vector3(0, 2.2, 0)), 0.5, 0.0, 0.8, Color(0.6, 0.85, 1.0), 6, "glow")
	var holder := Node3D.new()
	map.add_child(holder)
	b.commit(holder, map._materials)


func talk(ui: UIRoot, npc: Npc) -> void:
	var key := String(npc.params.get("npc_key", ""))
	var name := npc.display_name
	if Cheffenia.handles(key):               # the Cheffenia MVP Dungeon's Gatekeeper (scripts/cheffenia/)
		await Cheffenia.talk(ui, npc)
		ui.dialog.finish()
		return
	if Pvp.handles(key):                     # the PvP Gate Keepers, Narrators, Receptions (scripts/pvp/pvp.gd)
		await Pvp.talk(ui, npc)
		ui.dialog.finish()
		return
	if OverlookDungeon.handles(key):         # the Overlook Water Dungeon (scripts/quests/overlook_dungeon.gd)
		await OverlookDungeon.talk(ui, npc)
		ui.dialog.finish()
		return
	if CostumeTailor.handles(key):           # headgear into costumes (scripts/world/costume_tailor.gd)
		await CostumeTailor.talk(ui, npc)
		ui.dialog.finish()
		return
	if await _test_staff(ui, npc):              # the job change tests' staff: the way out (and the Medic's care)
		ui.dialog.finish()
		return
	if TownPaths.handles(key):               # the Kafra Couriers of the road quests (scripts/quests/town_paths.gd)
		await TownPaths.talk(ui, npc)
		ui.dialog.finish()
		return
	if Airships.handles(key):                # the airships' staff (scripts/world/airships.gd)
		await Airships.talk(ui, npc)
		ui.dialog.finish()
		return
	if CosmicDimension.handles(key):         # New Dimensions, the cosmic dimension (scripts/quests/cosmic_dimension.gd)
		await CosmicDimension.talk(ui, npc)
		ui.dialog.finish()
		return
	if Lasagna.handles(key):                 # Lasagna's services and the Kon-Kilina (scripts/quests/lasagna.gd)
		await Lasagna.talk(ui, npc)
		ui.dialog.finish()
		return
	if HalloweenTown.handles(key):           # Halloween Town (autoload/halloween_town.gd)
		await HalloweenTown.talk(ui, npc)
		ui.dialog.finish()
		return
	# 0. an instance's entry NPC (autoload/instances.gd)
	if Instances.is_entry_key(key):
		await Instances.talk(ui, npc)
		ui.dialog.finish()
		return
	# 1. a running quest whose current step is at this NPC
	for qid in PlayerData.quests:
		if is_done(qid) or not Q.has(qid):
			continue
		var st := current_step(qid)
		if st.has("npc") and "%s|%s" % [st.npc[0], st.npc[1]] == key:
			await _run_step(ui, npc, qid, st)
			ui.dialog.finish()
			return
	# 2. a job quest this NPC can start
	for qid in Q:
		var q: Dictionary = Q[qid]
		if not PlayerData.quests.has(qid) and (q.steps as Array).size() > 0:
			var st0: Dictionary = q.steps[0]
			if st0.has("npc") and "%s|%s" % [st0.npc[0], st0.npc[1]] == key and _eligible(qid):
				start(qid)
				await _run_step(ui, npc, qid, st0)
				ui.dialog.finish()
				return
	# 3. high first class: a High Novice visiting their old guild changes instantly
	if PlayerData.job == "Novice_High":
		for qid in Q:
			var q: Dictionary = Q[qid]
			if String(q.job) in JobMeta.HIGH_FIRST and String(q.steps[0].npc[0]) + "|" + String(q.steps[0].npc[1]) == key:
				var high: String = JobMeta.HIGH_FIRST[String(q.job)]
				if JobMeta.next_jobs("Novice_High", PlayerData.gender, PlayerData.previous_second).has(high):
					var err := JobMeta.change_requirement(PlayerData, high)
					if err != "":
						await ui.dialog.say(name, "Ah, a returning hero. " + err)
					else:
						await ui.dialog.say(name, "I remember you... from another life, perhaps. No test is needed. Welcome back.")
						_change(high)
					ui.dialog.finish()
					return
	# 4. transcendent 2nd class at the Valkyrie
	if key == "valkyrie|Valkyrie" and JobMeta.tier(PlayerData.job) == 1 and JobMeta.is_trans(PlayerData.job):
		var opts := JobMeta.next_jobs(PlayerData.job, PlayerData.gender, PlayerData.previous_second)
		if opts.size() > 0:
			var err := JobMeta.change_requirement(PlayerData, opts[0])
			if err != "":
				await ui.dialog.say(name, err)
			else:
				await ui.dialog.say(name, "Your old strength answers your call. Rise, %s!" % JobMeta.display(opts[0]))
				_change(opts[0])
			ui.dialog.finish()
			return
	# 5a0. Veledor's ways in and out: the Little Ash Tree home to Izlude, the Izlude Druid back in
	if key == "veledor|Little Ash Tree":
		await ui.dialog.say(name, "The little tree's branches stir, pointing south toward the sea.")
		if await ui.dialog.menu(["Return to Izlude", "Stay"]) == 0:
			ui.dialog.finish()
			_warp(["izlude", 117, 240])
		ui.dialog.finish()
		return
	if key == "izlude|Druid" and PlayerData.quests.has("job_Druid") and not is_done("job_Druid"):
		await ui.dialog.say(name, "Bedr is still waiting for you. Shall the branches carry you back?")
		if await ui.dialog.menu(["Go to the Sanctuary of Veledor", "Not now"]) == 0:
			ui.dialog.finish()
			_warp(["veledor", 150, 24])
		ui.dialog.finish()
		return
	# 5a. the Career Counselor outside the path step. She judges the trainee, not the quest's step
	# (owner 2026-11-10: "it says player needs to master alt s skills before progressing, when the
	# skill lvl is already lvl5": a Novice who skipped a tutor, or who came back after choosing a
	# path, fell here and was always told to master Basic Skill)
	if key == "%s|%s" % [COUNSELOR[0], COUNSELOR[1]]:
		var basic := PlayerData.skill_level("NV_BASIC")
		if PlayerData.job != "Novice":
			await ui.dialog.say(name, "A %s! I knew you'd find your way." % JobMeta.display(PlayerData.job))
		elif PlayerData.job_level < 10:
			await ui.dialog.say(name, "Choosing a class? Come back when you're Job Level 10 and I'll help you find the path that suits you.")
		elif basic < GameDB.BASIC_SKILL_MAX:
			await ui.dialog.say(name, "Almost! Your Basic Skill is at level %d of %d. Open the skill window (Alt+S) and press + until it's mastered, then we'll talk about your future." % [basic, GameDB.BASIC_SKILL_MAX])
		else:
			_skip_to_path()
			await _choose_path(ui, name, "training")
		ui.dialog.finish()
		return
	# 5b. the Training Officer sends a trainee (or anyone) to the leveling camp any time
	if key == "new_1-2|Training Officer":
		if current_step("training").get("t", "") == "path":
			await ui.dialog.say(name, "Finished training? The Career Counselor in the practice field will help you choose your path.")
		await ui.dialog.say(name, "Ready for the practice fields? There are three, each rougher than the last. Start where you feel at home.")
		await _training_fields(ui, name, "", "Not yet")
		ui.dialog.finish()
		return
	# 5. the practice field's instructor walks you back to the tutors
	if key.begins_with("new_") and key.ends_with("|Training Instructor"):
		var here := key.get_slice("|", 0)
		if here == "new_1-3":
			await ui.dialog.say(name, "Keep swinging! When you're Job Level 10 with Basic Skill mastered, the Career Counselor here will see you.")
			await ui.dialog.say(name, "Too easy for you? I can send you on to a harder field. Say the word.")
		else:
			await ui.dialog.say(name, "These bite harder than the first field's. Had enough, or do you want worse?")
		await _training_fields(ui, name, here, "I'll keep training")
		ui.dialog.finish()
		return
	# 5b2. a finished story quest's gate: travel on any time
	var routes: Array = []
	for qid in Q:
		if is_done(qid):
			for a in Q[qid].get("access", []):
				if "%s|%s" % [a[0], a[1]] == key:
					routes.append(a)
	if not routes.is_empty():
		var c := await ui.dialog.menu(routes.map(func(a): return String(a[3])) + ["Not now"])
		if c >= 0 and c < routes.size():
			ui.dialog.finish()
			_warp(routes[c][2])
		ui.dialog.finish()
		return
	# 5c. a crafting / exchange NPC (autoload/exchanges.gd)
	if Exchanges.is_key(key):
		await Exchanges.talk(ui, npc)
		ui.dialog.finish()
		return
	# 6. small talk / hint
	var hint := _hint_for(key)
	var lines: Array = npc.params.get("lines", ["..."])
	if hint != "":
		lines = [hint]
	for l in lines:
		if await ui.dialog.say(name, l) < 0:
			break
	ui.dialog.finish()


## The practice fields of the Training Grounds, mildest first (owner 2026-11-12: "the training
## grounds instructors shall teleport player to harder levels if they want, like in original RO.
## Maps containing willows, spores etc."): [map, what the menu calls it, the level it suits].
## The original's five field maps hold three sets of monsters (new_3-3 repeats the second,
## new_5-3 the third with fewer): one map of each is used.
const TRAINING_FIELDS := [
	["new_1-3", "The first field: Porings, Drops, Lunatics, Chonchons", 1],
	["new_2-3", "The second field: Willows, Pickys, Condors, Roda Frogs", 4],
	["new_4-3", "The third field: Rockers, Thief Bugs, Spores", 8]]
const TRAINING_ARRIVE := [103, 100]


## An instructor's offer: any field but the one they stand in (`here`, "" in the castle), the way
## back to the tutors from a field, and staying put. They warn a trainee who picks a field well
## over their level, and send them anyway if they insist.
func _training_fields(ui: UIRoot, name: String, here: String, stay: String) -> void:
	var fields: Array = TRAINING_FIELDS.filter(func(f): return String(f[0]) != here and WorldMap.exists(String(f[0])))
	var options: Array = fields.map(func(f): return String(f[1]))
	if here != "":
		options.append("Take me back to the tutors")
	options.append(stay)
	var c := await ui.dialog.menu(options)
	if c < 0 or c >= options.size() - 1:
		return
	if c >= fields.size():
		ui.dialog.finish()
		_warp(["new_1-2", 107, 95])
		return
	var f: Array = fields[c]
	if PlayerData.base_level + 3 < int(f[2]):
		await ui.dialog.say(name, "That field is meant for Base Level %d and up, and you are %d. They will not go easy on you." % [int(f[2]), PlayerData.base_level])
		if await ui.dialog.menu(["Send me anyway", "On second thought, no"]) != 0:
			return
	ui.dialog.finish()
	_warp([String(f[0]), int(TRAINING_ARRIVE[0]), int(TRAINING_ARRIVE[1])])


func _eligible(qid: String) -> bool:
	var q: Dictionary = Q[qid]
	if qid == "training":
		return true
	if is_far_star(qid) and not JobMeta.is_doram(PlayerData.job):
		return false                        # Far-Star's quests are the Doram's own
	if qid == "doram":                      # a Summoner made at the Job Master takes the Doram's story from Ajegna
		return true
	if q.has("gender") and String(q.gender) != PlayerData.gender:
		return false
	if q.get("story", false):
		return PlayerData.base_level >= int(q.get("min_base", 1))
	if qid == "rebirth":
		return JobMeta.tier(PlayerData.job) == 2 and not JobMeta.is_trans(PlayerData.job) and not JobMeta.is_baby(PlayerData.job)
	return (q.get("from", []) as Array).has(base_form(PlayerData.job)) and target_job(qid) != ""


## A baby class takes the same quests as its grown-up class (Baby -> Novice, Baby_Mage -> Mage).
static func base_form(job: String) -> String:
	if job == "Baby":
		return "Novice"
	if job == "Super_Baby":
		return "Supernovice"
	return job.trim_prefix("Baby_") if JobMeta.is_baby(job) else job


## The job a quest turns this character into: babies become the baby version (if there is one).
func target_job(qid: String) -> String:
	var j := String(Q[qid].job)
	if not JobMeta.is_baby(PlayerData.job):
		return j
	var b := "Super_Baby" if j == "Supernovice" else "Baby_" + j
	return b if not JobMeta.info(b).is_empty() else ""


func _hint_for(key: String) -> String:
	for qid in Q:
		var q: Dictionary = Q[qid]
		var st0: Dictionary = q.steps[0]
		if st0.has("npc") and "%s|%s" % [st0.npc[0], st0.npc[1]] == key:
			if PlayerData.quests.has(qid) and is_done(qid):
				return "Keep training. Your path continues."
			if q.has("gender") and String(q.gender) != PlayerData.gender:
				return "This path isn't open to you, I'm afraid. Perhaps a sister path suits you better."
			var from: Array = q.get("from", [])
			if from.size() > 0 and not from.has(base_form(PlayerData.job)):
				return "I train %ss here. Come back if you walk the %s path." % [JobMeta.display(String(q.job)), JobMeta.display(String(from[0]))]
	return ""


func _sub(text: String) -> String:
	return text.replace("%name%", PlayerData.char_name).replace("%basic%", str(GameDB.BASIC_SKILL_MAX))


func _say_all(ui: UIRoot, name: String, lines: Array) -> bool:
	for l in lines:
		if await ui.dialog.say(name, _sub(String(l))) < 0:
			return false
	return true


func _run_step(ui: UIRoot, npc: Npc, qid: String, st: Dictionary) -> void:
	var name := npc.display_name
	var pd := PlayerData
	if st.get("need_job10", false) and (pd.job_level < 10 or pd.skill_level("NV_BASIC") < GameDB.BASIC_SKILL_MAX):
		await ui.dialog.say(name, "Come back at Job Level 10 with Basic Skill mastered (level %d)." % GameDB.BASIC_SKILL_MAX)
		if step_of(qid) == 0:
			PlayerData.quests.erase(qid)
		updated.emit()
		return
	if st.has("need_base") and pd.base_level < int(st.need_base):
		await ui.dialog.say(name, "You're not ready. Come back at Base Level %d." % int(st.need_base))
		if step_of(qid) == 0:
			PlayerData.quests.erase(qid)
		updated.emit()
		return
	if st.get("need_job40", false) and pd.job_level < 40:
		await ui.dialog.say(name, "You're not ready. Reach at least Job Level 40 as a %s (50 gives you the most skill points later)." % JobMeta.display(pd.job))
		if step_of(qid) == 0:
			PlayerData.quests.erase(qid)
		updated.emit()
		return
	if st.get("need_rebirth", false) and (pd.base_level < 99 or pd.job_level < 50):
		await ui.dialog.say(name, "The Book speaks only to those at the very peak: Base Level 99 and Job Level 50.")
		if step_of(qid) == 0:
			PlayerData.quests.erase(qid)
		updated.emit()
		return
	match String(st.t):
		"talk":
			if not await _say_all(ui, name, st.get("say", [])):
				return
			_reward(st)
			advance(qid)
			if st.has("warp"):
				ui.dialog.finish()
				_warp(st.warp)
			elif st.get("guide", false) and not is_done(qid):
				# the way to the next step shown on the ground instead of a teleport there
				ui.dialog.finish()
				var to := step_place(qid, step_of(qid))
				NavGuide.guide({"kind": "quest", "label": String(to[1]) if to.size() > 1 else String(Q[qid].title)})
		"zeny":
			if not await _say_all(ui, name, st.get("say", [])):
				return
			if await ui.dialog.menu(["Pay %s zeny" % Hud.commas(int(st.amount)), "Not now"]) != 0:
				return
			if not pd.pay(int(st.amount)):
				await ui.dialog.say(name, "Come back when you have %s zeny." % Hud.commas(int(st.amount)))
				return
			advance(qid)
		"items":
			var missing: Array = []
			for it in st.items:
				if pd.count(String(it[0])) < int(it[1]):
					missing.append("%d× %s" % [int(it[1]), GameDB.item_name(String(it[0]))])
			if missing.size() > 0:
				if step_of(qid) == 0 and st.has("say"):
					await ui.dialog.say(name, _sub(String(st.say[0])))
				await ui.dialog.say(name, "I still need: %s." % ", ".join(missing))
				return
			for it in st.items:
				pd.remove_item(String(it[0]), int(it[1]))
			await _say_all(ui, name, st.get("say", []))
			_reward(st)
			advance(qid)
			if st.has("warp"):
				ui.dialog.finish()
				_warp(st.warp)
		"points":
			var pts := _points(st)
			if pts < int(st.need):
				await ui.dialog.say(name, "That's only %d points. I need %d." % [pts, int(st.need)])
				return
			for id in st.points:
				pd.remove_item(String(id), pd.count(String(id)))
			await _say_all(ui, name, st.get("say", []))
			advance(qid)
		"quiz":
			var right := 0
			for q in st.questions:
				var opts: Array = (q[1] as Array).duplicate()
				var correct: String = opts[int(q[2])]
				opts.shuffle()
				await ui.dialog.say(name, String(q[0]))
				var c := await ui.dialog.menu(opts)
				if c >= 0 and opts[c] == correct:
					right += 1
			if right >= int(st.pass):
				await ui.dialog.say(name, "Correct, all of it. Well done.")
				advance(qid)
			else:
				await ui.dialog.say(name, "%d right out of %d. Study and try again." % [right, (st.questions as Array).size()])
		"course":
			await ui.dialog.say(name, "Cross to the far end before the timer runs out. Ready?")
			if await ui.dialog.menu(["I'm ready", "Not yet"]) == 0:
				ui.dialog.finish()
				_course = {"quest": qid, "left": float(st.time), "rect": st.goal_rect, "back": st.back, "map": st.map}
				_warp([st.map, st.start[0], st.start[1]])
		"trial":
			await ui.dialog.say(name, "Defeat every opponent in the arena before time runs out. Ready?")
			if await ui.dialog.menu(["Begin the trial", "Not yet"]) == 0:
				ui.dialog.finish()
				_active_trial = {"quest": qid, "left": float(st.time), "back": st.back, "map": st.map, "mobs": st.mobs, "spawned": false}
				_warp([st.map, st.start[0], st.start[1]])
		"dance":
			await _dance(ui, name, qid, int(st.rounds))
		"level":
			_check_level_steps()
		"path":
			await _choose_path(ui, name, qid)
		"change":
			var target := target_job(qid)
			var err := JobMeta.change_requirement(pd, target)
			if err != "":
				await ui.dialog.say(name, err)
				return
			await _say_all(ui, name, st.get("say", []))
			_change(target)
			_reward(st)          # the guild's gift (rAthena: Archers get arrows, Gunslingers a gun)
			advance(qid)
		"rebirth":
			if pd.skill_points > 0:
				await ui.dialog.say(name, "Spend your remaining skill points first. Leave nothing behind.")
				return
			await _say_all(ui, name, st.get("say", []))
			pd.rebirth()
			advance(qid)
			Game.message("You have been reborn as a High Novice!", Game.COLOR_GOOD)
			ui.dialog.finish()
			pd.save_point = {"map": "yuno", "cell": [157, 51]}
			_warp(["yuno", 157, 51])


func _reward(st: Dictionary) -> void:
	for r in st.get("reward", []):
		PlayerData.add_item(String(r[0]), int(r[1]), true)


func _points(st: Dictionary) -> int:
	var total := 0
	for id in st.points:
		total += PlayerData.count(String(id)) * int(st.points[id])
	return total


func _change(job: String) -> void:
	PlayerData.change_job(job)
	if Game.main and Game.main.player:
		Fx.sparkle(Game.main.map, Game.main.player.global_position, Color(1, 0.95, 0.6), 1.6)
		Game.main.announce("You are now a %s!" % JobMeta.display(job), Color(1.0, 0.92, 0.55), "star")
	Sound.play("levelup", 0.0)
	Game.message("Congratulations! You are now a %s." % JobMeta.display(job), Game.COLOR_GOOD)
	Game.save_game()


func _warp(dest: Array) -> void:
	# (a map still loading drops a new change: the Swordman course's end, reached as its last portal's load finished,
	# left the player in the final room, owner 2026-11-30) wait for it
	while Game.main and Game.main._loading:
		await get_tree().process_frame
	Game.change_map(String(dest[0]), "cell:%d,%d" % [int(dest[1]), int(dest[2])])


func _check_level_steps() -> void:
	# ready for a class (Job Lv 10, Basic Skill mastered): the quest points at the Career Counselor
	# from whatever step it was on (a trainee who went straight to the field never heard a tutor)
	if ready_for_path() and PlayerData.quests.has("training") and not is_done("training") and current_step("training").get("t", "") != "path":
		_skip_to_path()
		Game.message("Training complete! See the Career Counselor in the practice field to choose your path.", Game.COLOR_GOOD)
	var sd := current_step("doram") if PlayerData.quests.has("doram") and not is_done("doram") else {}
	if sd.get("t", "") == "level" and PlayerData.job_level >= int(sd.get("job_level", 10)):
		advance("doram")
		Game.message("You've grown, Summoner. %s" % String(current_step("doram").get("goal", "")), Game.COLOR_GOOD)
	_path_popup_check()


## Job Lv 10 inside the Training Grounds (owner 2026-10-22): once, a pop-up with a link to the
## Career Counselor (clicking it starts the navigation there).
var _popup_busy := false
var popup_for_tests := false        ## autotests keep it quiet unless they test it (it holds the player)


func _path_popup_check() -> void:
	if Settings.is_test_run() and not popup_for_tests:
		return
	if _popup_busy or PlayerData.job != "Novice" or PlayerData.job_level < 10 or not PlayerData.quests.has("training") or is_done("training"):
		return
	if Game.main == null or Game.main.ui == null or not String(Game.current_map_id).begins_with("new_"):
		return
	var data: Dictionary = (PlayerData.quests["training"] as Dictionary).get("data", {})
	if data.get("path_popup", false):
		return
	data["path_popup"] = true
	PlayerData.quests["training"]["data"] = data
	_popup_busy = true
	_path_popup.call_deferred()


func _path_popup() -> void:
	var ui: UIRoot = Game.main.ui
	while ui.dialog.is_active():           # after whatever conversation is open
		await get_tree().create_timer(0.5).timeout
	var link := DialogBox.nav_link(String(COUNSELOR[1]), String(COUNSELOR[0]), int(COUNSELOR[2][0]), int(COUNSELOR[2][1]))
	var text := "Job Level 10! You're ready to choose a class.\nThe %s in the practice field will ask you a few questions and recommend the path that suits you. Click the name and the arrows will lead you there." % link
	if PlayerData.skill_level("NV_BASIC") < GameDB.BASIC_SKILL_MAX:
		text += "\nFirst, master your Basic Skill (Alt+S): it is at level %d of %d, and every guild asks for it." % [PlayerData.skill_level("NV_BASIC"), GameDB.BASIC_SKILL_MAX]
	await ui.dialog.say("Training Grounds", text)
	ui.dialog.finish()
	_popup_busy = false


## The Career Counselor: a few questions, a recommended class; take it or pick another, then off
## to that class's trial (in front of its first quest giver; the Druid: Prontera's Job Master).
## A Novice who may choose a class: Job Lv 10 with Basic Skill mastered.
func ready_for_path() -> bool:
	return PlayerData.job == "Novice" and PlayerData.job_level >= 10 and PlayerData.skill_level("NV_BASIC") >= GameDB.BASIC_SKILL_MAX


## Moves the Training Grounds quest to the Career Counselor's step, whatever step it was on (none
## yet: it starts there). The gifts of the tutors left unheard come along.
func _skip_to_path() -> void:
	if is_done("training"):
		return
	var steps: Array = Q["training"].steps
	var at := steps.size() - 1
	for i in steps.size():
		if String(steps[i].get("t", "")) == "path":
			at = i
	if not PlayerData.quests.has("training"):
		start("training")
	var s := state("training")
	if int(s.step) >= at:
		return
	var from := int(s.step)
	s.step = at                       # first: a gift changes the bag, and that runs the level check again
	s.kills = {}
	PlayerData.quests["training"] = s
	for i in range(from, at):
		_reward(steps[i])
	updated.emit()
	Game.save_game()


func _choose_path(ui: UIRoot, name: String, qid: String) -> void:
	# back after choosing (still a Novice): the way to the guild again, or another choice
	var chosen := String((PlayerData.quests.get("path", {}) as Dictionary).get("data", {}).get("job", ""))
	if is_done(qid) and PATHS.has(chosen):
		var there := path_destination(chosen)
		await ui.dialog.say(name, "Back again? You set out to become a %s. I can send you to %s once more, or we can look for another path." % [JobMeta.display(chosen), there[1]])
		var back := await ui.dialog.menu(["Send me to %s" % there[1], "Let me choose again", "Not now"])
		if back == 0:
			ui.dialog.finish()
			go_to_npc(String(there[0]), String(there[1]), there[2])
			return
		if back != 1:
			return
	await ui.dialog.say(name, "Job Level 10 already? Then it's time to choose a class. Answer a few questions honestly and I'll tell you which path suits you.")
	var score := {}
	for q in PATH_QUIZ:
		await ui.dialog.say(name, String(q[0]))
		var c := await ui.dialog.menu((q[1] as Array).map(func(a): return String(a[0])))
		if c < 0:
			return
		var w: Dictionary = q[1][c][1]
		for j in w:
			score[j] = int(score.get(j, 0)) + int(w[j])
	var best := 0
	for j in score:
		best = maxi(best, int(score[j]))
	var top: Array = PATHS.keys().filter(func(j): return int(score.get(j, 0)) == best and best > 0)
	var job: String = top.pick_random() if not top.is_empty() else "Swordman"
	await ui.dialog.say(name, "I see a %s in you. %s" % [JobMeta.display(job), String(PATHS[job].pitch)])
	var pick := await ui.dialog.menu(["Become a %s" % JobMeta.display(job), "I'd rather choose another class", "Let me think"])
	if pick == 1:
		var jobs := PATHS.keys()
		var labels: Array = jobs.map(func(j): return "%s — %s" % [JobMeta.display(j), WorldMap.display_name(String(PATHS[j].city)).split(",")[0]])
		var c2 := await ui.dialog.menu(labels + ["Let me think"])
		if c2 < 0 or c2 >= jobs.size():
			return
		job = jobs[c2]
		await ui.dialog.say(name, String(PATHS[job].pitch))
	elif pick != 0:
		return
	var p: Dictionary = PATHS[job]
	if PlayerData.base_level < int(p.get("base", 0)):
		await ui.dialog.say(name, "Mind you, that path asks for Base Level %d. You can meet them now, but you'll want to train a little longer first." % int(p.base))
	var dest := path_destination(job)
	await ui.dialog.say(name, "Then off you go. I'll set your save point in %s, and you'll be standing right in front of %s." % [WorldMap.display_name(String(p.city)).split(",")[0], dest[1]])
	if not is_done(qid):
		advance(qid)
	PlayerData.save_point = {"map": String(p.city), "cell": p.cell}
	PlayerData.quests["path"] = {"step": 0, "done": true, "data": {"job": job}}
	ui.dialog.finish()
	go_to_npc(String(dest[0]), String(dest[1]), dest[2])


## Where a class's trial starts: [map, NPC name, cell].
func path_destination(job: String) -> Array:
	var p: Dictionary = PATHS[job]
	if p.has("npc"):
		return p.npc
	var n: Array = Q[String(p.quest)].steps[0].npc
	var cell = n[2] if n.size() > 2 else _npc_cell(String(n[0]), String(n[1]))
	return [n[0], n[1], cell if cell != null else p.cell]


## Warp to an NPC's map and stand in front of them, facing them.
var _front := ""


func go_to_npc(map_id: String, npc_name: String, cell) -> void:
	_front = npc_name
	_warp([map_id, int(cell[0]), int(cell[1])])


func _stand_in_front() -> void:
	var who := _front
	_front = ""
	var map = Game.main.map if Game.main else null
	var p: Player = Game.main.player if Game.main else null
	if map == null or p == null:
		return
	for n in map.find_children("*", "Npc", true, false):
		if (n as Npc).display_name != who:
			continue
		var npc := n as Npc
		var fwd := Vector3(sin(npc.global_rotation.y), 0, cos(npc.global_rotation.y))
		var to := npc.global_position + fwd * 1.4 * Game.CHAR_SCALE
		if map is WorldMap:
			var wm := map as WorldMap
			to = wm.cell_center(wm.nearest_walkable(wm.cell_at(to)))
		p.global_position = to + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		var d := npc.global_position - p.global_position
		p.visual.rotation.y = atan2(d.x, d.z) - p.rotation.y
		p.set_camera_yaw(rad_to_deg(atan2(-d.x, -d.z)))
		p.snap_camera()
		return


func _dance(ui: UIRoot, name: String, qid: String, rounds: int) -> void:
	var moves := ["Left", "Right", "Spin", "Clap"]
	await ui.dialog.say(name, "Watch Aile's steps, then repeat them. Ready... music!")
	for r in rounds:
		var seq: Array = []
		for i in 2 + r:
			seq.append(moves.pick_random())
		await ui.dialog.say(name, "Steps: " + "  ·  ".join(seq))
		for i in seq.size():
			var c := await ui.dialog.menu(moves)
			if c < 0 or moves[c] != seq[i]:
				await ui.dialog.say(name, "Ooh, you stumbled! Take a breath and try again from the top.")
				return
	await ui.dialog.say(name, "Bravo! The audience is on its feet!")
	advance(qid)


# ------------------------------------------------------------------ map events

func on_map_loaded(map_id: String) -> void:
	sync_far_star()
	if _front != "":
		_stand_in_front()
	Instances.on_map_loaded(map_id)
	HalloweenTown.on_map_loaded(map_id)
	CosmicDimension.on_map_loaded(map_id)
	TownPaths.on_map_loaded(map_id)
	_return_killer(map_id)
	if not _active_trial.is_empty():
		if map_id == _active_trial.map and not _active_trial.spawned:
			_active_trial.spawned = true
			var p: Vector3 = Game.main.player.global_position
			var open := _arena_cells(map_id, p)
			for e in _active_trial.mobs:
				for i in int(e[1]):
					var at: Vector3 = Game.main.map.cell_center(open.pick_random()) if not open.is_empty() else Game.main.map.random_point_near(p, 9.0)
					var m: Monster = Game.main.map.spawn_monster_at(String(e[0]), at, false)
					m.set_meta("trial", true)
		elif map_id != _active_trial.map:
			_active_trial = {}
	if not _course.is_empty() and map_id != _course.map:
		_course = {}
	# on a course whose quest step is it, without the run (the game was closed on the course, or a warp brought the
	# player in): it runs again from here, so its end still counts (owner 2026-11-30: "I got to the last stage of the
	# swordsman job change but the npc is not finishing the instance and teleporting me back")
	if _course.is_empty():
		for qid in PlayerData.quests:
			if not Q.has(qid) or is_done(qid):
				continue
			var cs := current_step(qid)
			if String(cs.get("t", "")) == "course" and String(cs.get("map", "")) == map_id:
				_course = {"quest": qid, "left": float(cs.time), "rect": cs.goal_rect, "back": cs.back, "map": cs.map}
	updated.emit()


## Training maps where a knocked-out player gets back up on the spot instead of at the save point.
const RESPAWN_IN_MAP := {"new_1-3": [103, 100], "new_2-3": [103, 100], "new_3-3": [103, 100], "new_4-3": [103, 100], "new_5-3": [103, 100]}


## A "hunt" step ({"t": "hunt", "mobs": {MOB: n}}): the kills count while it is the quest's current
## step, and the quest moves on by itself when every count is reached.
func _hunt_kill(monster_id: String) -> void:
	for qid in PlayerData.quests.keys():
		if not Q.has(qid) or is_done(qid):
			continue
		var st := current_step(qid)
		if String(st.get("t", "")) != "hunt" or not (st.mobs as Dictionary).has(monster_id):
			continue
		var stt: Dictionary = PlayerData.quests[qid]
		var kills: Dictionary = stt.get("kills", {})
		kills[monster_id] = int(kills.get(monster_id, 0)) + 1
		stt["kills"] = kills
		var done := true
		for mid in st.mobs:
			if int(kills.get(mid, 0)) < int(st.mobs[mid]):
				done = false
		if done:
			stt["kills"] = {}
			advance(qid)
			Game.message("Hunt complete! %s" % String(current_step(qid).get("goal", "")), Game.COLOR_GOOD)
		updated.emit()


func on_kill(monster_id: String) -> void:
	_hunt_kill(monster_id)
	Instances.on_kill(monster_id)
	OverlookDungeon.on_kill(monster_id)
	CosmicDimension.on_kill(monster_id)
	TownPaths.on_kill(monster_id)
	var tk: Dictionary = PlayerData.quests.get("tk_mission", {})
	if String(tk.get("target", "")) == monster_id:      # Taekwon Mission
		tk.count = int(tk.get("count", 0)) + 1
		if int(tk.count) >= 100:
			tk.count = 0
			tk.points = int(tk.get("points", 0)) + 1
			Game.message("Taekwon Mission complete! Ranking points: %d." % int(tk.points), Game.COLOR_GOOD)
	if not _active_trial.is_empty():
		await get_tree().process_frame
		# (several opponents downed in one frame, a Magnum Break: the first of them ends the trial)
		if not _active_trial.is_empty() and _trial_remaining() == 0:
			_finish_trial(true)
	updated.emit()


## Where a trial's opponents may stand: floor the player walks to from where they arrive, 3 to 12 cells off, never on a
## trap (the Monk's arena is a walled room: a 9 m circle put three of them on the far side of its wall, and the trial
## could not be won; found by the jobsweep test 2026-11-30).
func _arena_cells(map_id: String, from: Vector3) -> Array:
	var wm := Game.main.map as WorldMap
	if wm == null:
		return []
	var traps := {}
	for tr in _trap_specs().get(map_id, {}).get("traps", []):
		traps[Vector2i(int(tr[0]), int(tr[1]))] = true
	var start := wm.nearest_walkable(wm.cell_at(from), 6)
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	var out: Array = []
	var k := 0
	while k < todo.size():
		var c: Vector2i = todo[k]
		k += 1
		var d := maxi(absi(c.x - start.x), absi(c.y - start.y))
		if d >= 3:
			out.append(c)
		if d >= 12:
			continue
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if not seen.has(n) and not traps.has(n) and wm.is_walkable(n):
				seen[n] = true
				todo.append(n)
	return out


func _trial_remaining() -> int:
	if Game.main == null or Game.main.map == null:
		return 0
	var n := 0
	for c in Game.main.map.get_children():
		if c is Monster and c.has_meta("trial") and c.is_alive():
			n += 1
	return n


func _finish_trial(success: bool) -> void:
	var t := _active_trial
	_active_trial = {}
	if success:
		Game.message("Trial complete!", Game.COLOR_GOOD)
		advance(String(t.quest))
	else:
		Game.message("Time's up! The trial failed. Speak with the examiner to try again.", Game.COLOR_WARN)
	_warp(t.back)


func _process(delta: float) -> void:
	if not _active_trial.is_empty() and _active_trial.get("spawned", false):
		_active_trial.left = float(_active_trial.left) - delta
		if float(_active_trial.left) <= 0.0:
			_finish_trial(false)
	if Game.main and Game.main._loading:
		return                     # (not while a map loads: the player isn't placed yet, and a warp would be dropped)
	if not _course.is_empty() and Game.main and Game.main.player and Game.current_map_id == _course.map:
		_course.left = float(_course.left) - delta
		var wm := Game.main.map as WorldMap
		if wm:
			var c := wm.cell_at(Game.main.player.global_position)
			var r: Array = _course.rect
			if Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(c):
				var q := String(_course.quest)
				var back: Array = _course.back
				_course = {}
				Game.message("You made it across!", Game.COLOR_GOOD)
				advance(q)
				_warp(back)
				return
		if float(_course.left) <= 0.0:
			var back: Array = _course.back
			_course = {}
			Game.message("Time's up! Speak with the Test Hall Staff to try again.", Game.COLOR_WARN)
			_warp(back)
	_pit_check()


## A job change test's own staff (owner 2026-11-30): the Medic heals; the others let the player out of the test, back
## to its examiner (data/job_traps.json "back"), which ends the run. False: not such an NPC.
const TEST_STAFF := ["Mae", "Test Hall Staff", "Medic", "Guide"]


func _test_staff(ui: UIRoot, npc: Npc) -> bool:
	if not TEST_STAFF.has(npc.display_name):
		return false
	var spec: Dictionary = _trap_specs().get(Game.current_map_id, {})
	if spec.is_empty():
		return false
	var n := npc.display_name
	if n == "Medic":
		PlayerData.heal(PlayerData.max_hp(), PlayerData.max_sp())
		await ui.dialog.say(n, "There, all patched up. Keep going, and mind the holes!")
		return true
	await ui.dialog.say(n, "Hang in there, applicant. Or have you had enough for today?")
	if await ui.dialog.menu(["Keep going", "Leave the test"]) == 1:
		_course = {}
		_active_trial = {}
		ui.dialog.finish()
		_warp(spec.get("back", ["prontera", 156, 191]))
	return true


static func _trap_specs() -> Dictionary:
	if _traps == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/job_traps.json")) if FileAccess.file_exists("res://data/job_traps.json") else null
		_traps = d if d is Dictionary else {}
	return _traps


## The job change test maps' traps (data/job_traps.json, rAthena's own spots: the Swordman course's pits, the Hunter
## test grounds' snares): stepping on one fails the test and sends the player out to its examiner to try again (owner
## 2026-11-30: "when player falls into a dark pit inside swordsman job change map they shall be teleported outside the
## map to try again", "the hunter job change map also has glitched traps, fix them").
static var _traps = null
static var _pit_cache := {}
var _pit_cell := Vector2i(-1, -1)


## The hole cells of a test map (data/job_traps.json "holes": [x0, y, x1] runs): no walls are built round them
## (WorldMap._build_blockers), so a step into one is a fall.
static func pit_cells(map_id: String) -> Dictionary:
	if _pit_cache.has(map_id):
		return _pit_cache[map_id]
	if _traps == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/job_traps.json")) if FileAccess.file_exists("res://data/job_traps.json") else null
		_traps = d if d is Dictionary else {}
	var out := {}
	for r in ((_traps as Dictionary).get(map_id, {}) as Dictionary).get("holes", []):
		for x in range(int(r[0]), int(r[2]) + 1):
			out[Vector2i(x, int(r[1]))] = true
	_pit_cache[map_id] = out
	return out


func _pit_check() -> void:
	if Game.main == null or Game.main.player == null or not (Game.main.map is WorldMap):
		return
	if _traps == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/job_traps.json")) if FileAccess.file_exists("res://data/job_traps.json") else null
		_traps = d if d is Dictionary else {}
	var spec: Dictionary = (_traps as Dictionary).get(Game.current_map_id, {})
	if spec.is_empty():
		return
	var wm := Game.main.map as WorldMap
	var pl: Player = Game.main.player
	var c := wm.cell_at(pl.global_position)
	var fell := false
	if spec.has("holes"):
		# (owner 2026-11-30: "jumping over dark voids shall not qualify as failure, only when player steps inside the
		# hole"): a hole has no wall round it; standing in it is a fall, passing over it in a jump isn't
		fell = pit_cells(Game.current_map_id).has(c) and pl.is_on_floor()
	else:
		if c == _pit_cell or not pl.is_on_floor():
			return                  # (a snare is stepped on, not jumped over)
		_pit_cell = c
		for t in spec.get("traps", []):
			if absi(c.x - int(t[0])) <= int(t[2]) and absi(c.y - int(t[1])) <= int(t[3]):
				fell = true
				break
	if not fell:
		return
	var back: Array = spec.get("back", [])
	if not _course.is_empty():
		back = _course.back
	elif not _active_trial.is_empty():
		back = _active_trial.back
	_course = {}
	_active_trial = {}
	_pit_cell = Vector2i(-1, -1)
	Game.message(String(spec.get("message", "You stepped into a trap! Try again.")), Game.COLOR_WARN)
	Sound.play("warp")
	_warp(back)



## The monster that knocked the player out waits where it was (its HP as left) when the player
## comes back to that map.
func _return_killer(map_id: String) -> void:
	if Game.main == null or not Game.main.has_meta("killer"):
		return
	var k: Dictionary = Game.main.get_meta("killer")
	if String(k.map) != map_id or Game.main.map == null:
		return
	Game.main.remove_meta("killer")
	var m: Monster = Game.main.map.spawn_monster_at(String(k.id), k.pos, false)
	if m:
		m.hp = clampi(int(k.hp), 1, m.max_hp)
		m.set_meta("returned_killer", true)
