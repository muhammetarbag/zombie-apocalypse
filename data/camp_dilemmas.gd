## Sabah kamp ikilemleri: kart verisi ve efekt uygulama katmanı.
##
## Kullanım:
##   var kart: Dictionary = CampDilemmas.get_dilemma_for_day(day, seen_ids)
##   CampDilemmas.apply_option(camp_state, kart, 1)
##   var gece: Dictionary = CampDilemmas.consume_night_modifiers(camp_state)
##
## Durum sözleşmesi:
##   scrap: int, ammo_pct: float (0-100), grenade/molotov/landmine: int,
##   camp_hp / camp_hp_max: float, blueprints: Array[String],
##   next_night_crates: int (geceye delta, negatif olabilir), next_night_horde_mult: float, next_night_scrap_mult: float.
##
## next_night_* değerleri taban değerle çarpılır (1.0 = değişiklik yok) ve gece
## çözülünce consume_night_modifiers ile tüketilir. DILEMMAS salt okunurdur;
## get_dilemma_for_day derin kopya döndürür.
class_name CampDilemmas
extends RefCounted

const DILEMMAS: Array[Dictionary] = [
	{
		"id": "tanker",
		"title": {"tr": "Sızdıran Tanker", "en": "The Leaking Tanker"},
		"description": {
			"tr": "Kampın iki sokak ötesinde bir akaryakıt tankeri yan yatmış. Depo dolu; koku rüzgârla kampa geliyor.",
			"en": "A fuel tanker lies on its side two streets from camp. The tank is still full, and the wind carries the smell to your gate.",
		},
		"options": [
			{
				"id": "tanker_siphon",
				"text": {"tr": "Hortumu tak, bidonları doldur.", "en": "Run a hose. Fill every can."},
				"effects": {"molotov": 3, "scrap": 15, "next_night_horde_mult": 1.3},
				"outcome": {
					"tr": "Bidonlar doldu, hava da doldu. Sürü bu kokuyu gece boyunca takip edecek.",
					"en": "The cans are full. So is the air. The horde will follow that smell all night.",
				},
			},
			{
				"id": "tanker_strip",
				"text": {"tr": "Kabin sök, motoru parçala.", "en": "Strip the cab. Break the engine down."},
				"effects": {"scrap": 55, "repair_hp": 10.0},
				"outcome": {
					"tr": "Ağır ağır söktün. Kapıya yeni sac, barikata yeni cıvata.",
					"en": "You took it apart piece by piece. New sheet metal for the gate, new bolts for the barricade.",
				},
			},
			{
				"id": "tanker_burn",
				"text": {"tr": "Yak, kokuyu kes.", "en": "Burn it. Kill the smell."},
				"effects": {"molotov": -1, "next_night_horde_mult": 0.85},
				"outcome": {
					"tr": "Alevi uzaktan izledin. Duman, çürük kokusunu bastırdı.",
					"en": "You watched the fire from a distance. The smoke drowned out the rot.",
				},
			},
		],
	},
	{
		"id": "well",
		"blueprint_id": "blueprint_hand_pump",
		"title": {"tr": "Kuyudaki Ses", "en": "The Voice in the Well"},
		"description": {
			"tr": "Kuyunun beton kapağının altından bir ses geliyor. İnsan gibi. Neredeyse.",
			"en": "A voice crawls out from under the well's concrete lid. Almost human.",
		},
		"options": [
			{
				"id": "well_rescue",
				"text": {"tr": "Halatı sarkıt, yukarı çek.", "en": "Lower a rope. Pull them up."},
				"effects": {"repair_hp": 18.0, "grant_blueprint": true, "next_night_crates": -1},
				"outcome": {
					"tr": "Elleri kanlı bir tamirci çıktı. El pompasının planını biliyor; yemek de yiyor.",
					"en": "A mechanic climbs out, hands bloody. He knows a hand-pump blueprint. He also eats.",
				},
			},
			{
				"id": "well_burn",
				"text": {"tr": "Benzin dök, kibriti at.", "en": "Pour gas. Drop a match."},
				"effects": {"molotov": -1, "scrap": 20},
				"outcome": {
					"tr": "Ses kesildi. Çantada birkaç alet, paslı bir tabanca vardı.",
					"en": "The voice stopped. The pack held a few tools and a rusted pistol.",
				},
			},
			{
				"id": "well_seal",
				"text": {"tr": "Kapağı çimentoyla mühürle.", "en": "Seal the lid with cement."},
				"effects": {"next_night_horde_mult": 0.85, "scrap": 5},
				"outcome": {
					"tr": "Ses sabaha kadar vurdu, sonra sustu. Kapak sağlam.",
					"en": "It knocked until dawn, then stopped. The lid held.",
				},
			},
		],
	},
	{
		"id": "generator",
		"title": {"tr": "Değirmendeki Jeneratör", "en": "The Generator in the Mill"},
		"description": {
			"tr": "Un değirmeninin bodrumunda dizel bir jeneratör var. Yakıtı yok, kasası sağlam.",
			"en": "A diesel generator sits in the mill's basement. No fuel, but the block is sound.",
		},
		"options": [
			{
				"id": "generator_haul",
				"text": {"tr": "Sök, kampın arkasına taşı.", "en": "Pull it out. Drag it behind the wall."},
				"effects": {"repair_hp": 25.0, "next_night_horde_mult": 1.25},
				"outcome": {
					"tr": "Barikatın arkasında artık güç var. Gürültüsü de cabası.",
					"en": "There is power behind the barricade now. And noise to go with it.",
				},
			},
			{
				"id": "generator_copper",
				"text": {"tr": "Bakırı sök, gövdeyi bırak.", "en": "Strip the copper. Leave the frame."},
				"effects": {"scrap": 60},
				"outcome": {
					"tr": "Ellerin kesildi ama bakır temiz. O gövdeyi kimse özlemeyecek.",
					"en": "Your hands are cut, but the copper is clean. Nobody will miss the frame.",
				},
			},
			{
				"id": "generator_lights",
				"text": {"tr": "Kabloyu çite çek, projektörü yak.", "en": "Run cable to the fence. Light the floodlamp."},
				"effects": {"next_night_horde_mult": 0.8, "scrap": -15},
				"outcome": {
					"tr": "Projektör yandı. Sürü ışığa baktı, sonra yönünü değiştirdi.",
					"en": "The floodlamp caught. The horde stared into it, then changed course.",
				},
			},
		],
	},
	{
		"id": "convoy",
		"title": {"tr": "Köprüdeki Konvoy", "en": "The Convoy on the Bridge"},
		"description": {
			"tr": "Köprüde terk edilmiş bir askeri konvoy var. Sandıklar sağlam; köprü değil.",
			"en": "An abandoned military convoy blocks the bridge. The crates hold. The bridge doesn't.",
		},
		"options": [
			{
				"id": "convoy_crates",
				"text": {"tr": "Köprüye çık, sandıkları kes.", "en": "Climb the span. Cut the crates loose."},
				"effects": {"next_night_crates": 2, "scrap": 20, "repair_hp": -12.0},
				"outcome": {
					"tr": "Sandıklar düştü, sen de düştün. Kaburga çatlak, erzak tam.",
					"en": "The crates came down. So did you. Cracked rib, full pantry.",
				},
			},
			{
				"id": "convoy_blast",
				"text": {"tr": "Sıkışan konteyneri mayınla patlat.", "en": "Blow the jammed container with a mine."},
				"effects": {"landmine": -1, "scrap": 70, "next_night_horde_mult": 1.3},
				"outcome": {
					"tr": "Patlama şehri uyandırdı. Konteyner açıldı, çevre de açıldı.",
					"en": "The blast woke the city. The container opened. So did everything around it.",
				},
			},
			{
				"id": "convoy_mark",
				"text": {"tr": "İşaretle, geri dön.", "en": "Mark it. Fall back."},
				"effects": {"scrap": 5},
				"outcome": {
					"tr": "Köprüyü haritaya işledin. Cesaretiniz olursa başka bir gün.",
					"en": "You marked the bridge on the map. For a braver day.",
				},
			},
		],
	},
	{
		"id": "dog",
		"blueprint_id": "blueprint_water_filter",
		"title": {"tr": "Çitteki Köpek", "en": "The Dog at the Fence"},
		"description": {
			"tr": "Çitin dibinde bir köpek uluyor. Tasması yok; boynunda pirinç bir künye var.",
			"en": "A dog whines at the fence line. No collar, just a brass tag on a chain.",
		},
		"options": [
			{
				"id": "dog_tag",
				"text": {"tr": "Künyeyi oku, izini sür.", "en": "Read the tag. Follow the trail."},
				"effects": {"grant_blueprint": true, "next_night_horde_mult": 1.15},
				"outcome": {
					"tr": "Künyedeki numara bir bakım dolabını açtı. İçinde su filtresi planı var.",
					"en": "The number on the tag opened a maintenance locker: a water-filter blueprint.",
				},
			},
			{
				"id": "dog_feed",
				"text": {"tr": "İçeri al, ekmek ver.", "en": "Bring it inside. Feed it."},
				"effects": {"scrap": -15, "next_night_horde_mult": 0.85},
				"outcome": {
					"tr": "Yedi, köşeye kıvrıldı. Gece ilk hırlayan o olacak.",
					"en": "It ate, then curled into the corner. It will growl first tonight.",
				},
			},
			{
				"id": "dog_chase",
				"text": {"tr": "Taş at, kovala.", "en": "Throw a stone. Chase it off."},
				"effects": {"next_night_crates": 1},
				"outcome": {
					"tr": "Köpek gitti, ekmek sende kaldı. Gece sessiz geçecek.",
					"en": "The dog left. The bread stayed. The night will be quiet.",
				},
			},
		],
	},
	{
		"id": "cistern",
		"title": {"tr": "Yağmur Deposu", "en": "The Rain Cistern"},
		"description": {
			"tr": "Kampın altındaki sarnıç ağzına kadar dolu. Suyun rengi yağ gibi.",
			"en": "The cistern under camp is full to the brim. The water looks like oil.",
		},
		"options": [
			{
				"id": "cistern_boil",
				"text": {"tr": "Kaynat, tenekeleri doldur.", "en": "Boil it. Fill every container."},
				"effects": {"scrap": -20, "next_night_horde_mult": 0.9},
				"outcome": {
					"tr": "Yakıt gitti, su temiz. Kimse ateşlenmedi.",
					"en": "Fuel spent, water clean. Nobody spiked a fever.",
				},
			},
			{
				"id": "cistern_drink",
				"text": {"tr": "Olduğu gibi iç.", "en": "Drink it as it is."},
				"effects": {"repair_hp": -15.0, "next_night_crates": 1},
				"outcome": {
					"tr": "Tat yok, kramp var. Sabaha kadar iki kişi kusuyor.",
					"en": "No taste, just cramps. Two of you are puking by dawn.",
				},
			},
		],
	},
	{
		"id": "herd",
		"title": {"tr": "Çitin Ardındaki Sürü", "en": "The Herd Beyond the Fence"},
		"description": {
			"tr": "Sürü çitin öbür yanında, jeneratörün sesine doğru yürüyor. Kırk, belki daha fazla.",
			"en": "The herd drifts along the far side of the fence, toward the generator's hum. Forty. Maybe more.",
		},
		"options": [
			{
				"id": "herd_fight",
				"text": {"tr": "Şimdi vur, bitir.", "en": "Hit them now. Finish it."},
				"effects": {"ammo_pct": -18.0, "scrap": 35},
				"outcome": {
					"tr": "Cephane eridi, çit temiz. Cesetler üst üste yığıldı.",
					"en": "Ammo drained, fence clear. The bodies stacked up.",
				},
			},
			{
				"id": "herd_dark",
				"text": {"tr": "Elektriği kes, bekle.", "en": "Cut the power. Wait."},
				"effects": {"next_night_horde_mult": 0.75, "next_night_crates": -1},
				"outcome": {
					"tr": "Karanlıkta dağıldılar. Kaybettiğin bir gecelik iş.",
					"en": "They lost themselves in the dark. You lost a night's work.",
				},
			},
		],
	},
	{
		"id": "minefield",
		"title": {"tr": "Tuzaklı Tarla", "en": "The Mined Field"},
		"description": {
			"tr": "Kampın kuzeyindeki tarla mayınla dolu. Kimse nerede olduklarını hatırlamıyor.",
			"en": "The field north of camp is sown with mines. Nobody remembers where.",
		},
		"options": [
			{
				"id": "field_dig",
				"text": {"tr": "Tek tek sök, topla.", "en": "Dig them out, one by one."},
				"effects": {"landmine": 3, "repair_hp": -12.0},
				"outcome": {
					"tr": "Üç mayın masada. İki parmağın sargıda.",
					"en": "Three mines on the table. Two fingers in bandages.",
				},
			},
			{
				"id": "field_truck",
				"text": {"tr": "Kamyonu tarladan geçir.", "en": "Drive the truck straight through."},
				"effects": {"repair_hp": -25.0, "scrap": 40, "landmine": 1},
				"outcome": {
					"tr": "Kamyon sarsıldı, durmadı. Kasada bir mayın sağlam kaldı.",
					"en": "The truck bucked, kept rolling. One mine survived in the bed.",
				},
			},
			{
				"id": "field_fence",
				"text": {"tr": "Etrafını çitle çevir, yol aç.", "en": "Fence it off. Mark a safe path."},
				"effects": {"scrap": -10, "next_night_scrap_mult": 1.15},
				"outcome": {
					"tr": "Tarlanın etrafı çevrildi. Hurda toplamak artık daha kolay.",
					"en": "The field is closed off. Scrap runs will be easier now.",
				},
			},
		],
	},
	{
		"id": "stranger",
		"blueprint_id": "blueprint_quiet_generator",
		"title": {"tr": "Kapıdaki Yabancı", "en": "The Stranger at the Gate"},
		"description": {
			"tr": "Kapıda yaralı bir adam duruyor. Sırtında çanta var, elleri boş.",
			"en": "A wounded man stands at the gate. A pack on his back, his hands empty.",
		},
		"options": [
			{
				"id": "stranger_trade",
				"text": {"tr": "Çantadaki planı takas et.", "en": "Trade for the plan in his pack."},
				"effects": {"scrap": -60, "grant_blueprint": true},
				"outcome": {
					"tr": "Sessiz jeneratör planı sende. Adamın dikişleri de.",
					"en": "The quiet generator plan is yours. So is stitching him up.",
				},
			},
			{
				"id": "stranger_rob",
				"text": {"tr": "Çantayı al, adamı gönder.", "en": "Take the pack. Send him off."},
				"effects": {"scrap": 70, "ammo_pct": 8.0, "next_night_horde_mult": 1.2},
				"outcome": {
					"tr": "İçinde mermi ve hurda vardı. Arkandan bağırdı, sonra sustu.",
					"en": "Ammo and scrap inside. He shouted after you, then went quiet.",
				},
			},
			{
				"id": "stranger_water",
				"text": {"tr": "Su ver, doğuya yolla.", "en": "Give him water. Point him east."},
				"effects": {"scrap": -15, "next_night_scrap_mult": 1.15},
				"outcome": {
					"tr": "Haritaya güvenli bir yol çizdi. Karşılığında sadece su aldı.",
					"en": "He drew a safe route on your map. All he took was water.",
				},
			},
		],
	},
	{
		"id": "precinct",
		"title": {"tr": "Karakol Bodrumu", "en": "The Precinct Basement"},
		"description": {
			"tr": "Karakolun bodrum kapısı kilitli. İçeriden metal sesi geliyor.",
			"en": "The precinct basement is locked. Metal scrapes on the other side.",
		},
		"options": [
			{
				"id": "precinct_break",
				"text": {"tr": "Kapıyı kır, içeri gir.", "en": "Break the door. Go in."},
				"effects": {"ammo_pct": 25.0, "grenade": 2, "next_night_horde_mult": 1.3},
				"outcome": {
					"tr": "Kafes doluydu: mermi, el bombası. Kapıyı kırarken çıkardığın gürültü de cabası.",
					"en": "The cage was full: ammo, grenades. So was the noise you made getting in.",
				},
			},
			{
				"id": "precinct_dark",
				"text": {"tr": "Geceyi bekle, sessiz gir.", "en": "Wait for dark. Go in quiet."},
				"effects": {"molotov": -1, "scrap": 30, "next_night_crates": 1},
				"outcome": {
					"tr": "İçerideki şey karanlıkta yandı. Kafesten ne kurtardıysan kâr.",
					"en": "Whatever was inside burned in the dark. Whatever you saved from the cage is profit.",
				},
			},
			{
				"id": "precinct_seal",
				"text": {"tr": "Merdiveni mayınla kapat.", "en": "Mine the stairwell. Seal it."},
				"effects": {"landmine": -1, "next_night_horde_mult": 0.8, "scrap": 10},
				"outcome": {
					"tr": "Bodrum kapandı. İçerideki ses artık dışarı çıkamaz.",
					"en": "The basement is sealed. Whatever is down there stays down.",
				},
			},
		],
	},
]


## Gün numarasına göre deterministik kart seçer; görülmüş kartları atlar.
## Tüm kartlar görüldüyse havuz baştan açılır, böylece asla boş sözlük dönmez.
static func get_dilemma_for_day(day: int, seen_ids: Array) -> Dictionary:
	var pool: Array[Dictionary] = []
	for entry: Dictionary in DILEMMAS:
		if not seen_ids.has(entry.get("id", "")):
			pool.append(entry)
	if pool.is_empty():
		pool.assign(DILEMMAS)
	var safe_day: int = maxi(day, 1)
	var index: int = posmod(hash("camp_dilemma:%d" % safe_day), pool.size())
	var picked: Dictionary = pool[index].duplicate(true)
	return picked


## Seçeneğin kaynak maliyetini (hurda, el bombası, molotof, mayın) karşılayıp
## karşılayamadığını söyler. UI, seçenekleri pasifleştirmek için bunu kullanmalı.
static func can_afford(state: Dictionary, effects: Dictionary) -> bool:
	var owned: Dictionary = {
		"scrap": int(state.get("scrap", 0)),
		"grenade": int(state.get("grenade", 0)),
		"molotov": int(state.get("molotov", 0)),
		"landmine": int(state.get("landmine", 0)),
	}
	for key in owned:
		var delta: int = int(effects.get(key, 0))
		if delta < 0 and int(owned[key]) + delta < 0:
			return false
	return true


## Seçilen seçeneğin efektlerini kamp durumuna uygular; durumu yerinde günceller.
## Maliyet karşılanmıyorsa hiçbir şey uygulanmaz ve durum olduğu gibi döner.
static func apply_option(state: Dictionary, dilemma: Dictionary, option_index: int) -> Dictionary:
	var options: Array = dilemma.get("options", [])
	if option_index < 0 or option_index >= options.size():
		push_error("camp_dilemmas: geçersiz seçenek indeksi %d" % option_index)
		return state
	var option: Dictionary = options[option_index]
	var effects: Dictionary = option.get("effects", {})
	if not can_afford(state, effects):
		push_warning("camp_dilemmas: kaynak yetersiz, seçenek uygulanmadı: %s" % str(option.get("id", "")))
		return state
	var blueprint_id: String = str(dilemma.get("blueprint_id", ""))
	return apply_effects(state, effects, blueprint_id)


## Efektleri uygular. Bilinmeyen anahtar sessizce yutulmaz, uyarı basar.
## next_night_* çarpanları çarpılarak birikir; diğerleri toplanır ve kırpılır.
static func apply_effects(state: Dictionary, effects: Dictionary, blueprint_id: String = "") -> Dictionary:
	for key in effects:
		var value: Variant = effects[key]
		match str(key):
			"scrap":
				state["scrap"] = maxi(0, int(state.get("scrap", 0)) + int(value))
			"ammo_pct":
				state["ammo_pct"] = clampf(float(state.get("ammo_pct", 100.0)) + float(value), 0.0, 100.0)
			"grenade":
				state["grenade"] = maxi(0, int(state.get("grenade", 0)) + int(value))
			"molotov":
				state["molotov"] = maxi(0, int(state.get("molotov", 0)) + int(value))
			"landmine":
				state["landmine"] = maxi(0, int(state.get("landmine", 0)) + int(value))
			"repair_hp":
				var hp_max: float = float(state.get("camp_hp_max", 100.0))
				var hp: float = float(state.get("camp_hp", hp_max))
				state["camp_hp"] = clampf(hp + float(value), 0.0, hp_max)
			"next_night_crates":
				state["next_night_crates"] = int(state.get("next_night_crates", 0)) + int(value)
			"next_night_horde_mult":
				var horde: float = float(state.get("next_night_horde_mult", 1.0))
				state["next_night_horde_mult"] = clampf(horde * float(value), 0.3, 3.0)
			"next_night_scrap_mult":
				var scrap_mult: float = float(state.get("next_night_scrap_mult", 1.0))
				state["next_night_scrap_mult"] = clampf(scrap_mult * float(value), 0.3, 3.0)
			"grant_blueprint":
				if not bool(value):
					continue
				if blueprint_id.is_empty():
					push_warning("camp_dilemmas: grant_blueprint için blueprint_id tanımsız")
					continue
				var blueprints: Array = state.get("blueprints", [])
				if not blueprints.has(blueprint_id):
					blueprints.append(blueprint_id)
					state["blueprints"] = blueprints
			_:
				push_warning("camp_dilemmas: tanımsız efekt anahtarı '%s'" % str(key))
	return state


## Gece çözümünden önce tek gecelik çarpanları okur, sonra sıfırlar.
## Dönen sözlük: {"crates": int, "horde_mult": float, "scrap_mult": float}.
static func consume_night_modifiers(state: Dictionary) -> Dictionary:
	var night: Dictionary = {
		"crates": maxi(0, int(state.get("next_night_crates", 0))),
		"horde_mult": float(state.get("next_night_horde_mult", 1.0)),
		"scrap_mult": float(state.get("next_night_scrap_mult", 1.0)),
	}
	state["next_night_crates"] = 0
	state["next_night_horde_mult"] = 1.0
	state["next_night_scrap_mult"] = 1.0
	return night


## Yeni oyun / yükleme için başlangıç durumu.
static func initial_state(camp_hp: float = 100.0, camp_hp_max: float = 100.0) -> Dictionary:
	var blueprints: Array[String] = []
	return {
		"scrap": 0,
		"ammo_pct": 100.0,
		"grenade": 0,
		"molotov": 0,
		"landmine": 0,
		"camp_hp": clampf(camp_hp, 0.0, camp_hp_max),
		"camp_hp_max": camp_hp_max,
		"next_night_crates": 0,
		"next_night_horde_mult": 1.0,
		"next_night_scrap_mult": 1.0,
		"blueprints": blueprints,
	}


## TR/EN metin sözlüğünden istenen dili seçer; yoksa İngilizceye düşer.
static func localized(text: Dictionary, locale: String) -> String:
	return str(text.get(locale, text.get("en", "")))
