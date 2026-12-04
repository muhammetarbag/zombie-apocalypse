extends Node

## Localization autoload registered as `Loc` in project.godot.
## Deliberately NO `class_name` - the autoload name must stay the only global
## handle (same contract as GameState / AudioManager in Godot 4).
##
## Usage: Loc.t("workshop.title"), Loc.t("hud.day", [GameState.day])
## Missing keys fall back to English, then to the raw key so the UI never blank.

signal language_changed(lang: String)

const SETTINGS_PATH := "user://settings.json"
const DEFAULT_LANGUAGE := "en"
const SUPPORTED_LANGUAGES: Array[String] = ["en", "tr"]

var language: String = "en"

## key -> { "en": String, "tr": String }
const STRINGS: Dictionary = {
	# --- Title / main menu ---
	"app.title": {"en": "Zombie Apocalypse", "tr": "Zombi Kıyameti"},
	"title.tagline": {"en": "Fifteen nights behind the barricade.", "tr": "Barikatın arkasında on beş gece."},
	"menu.new_game": {"en": "New Game", "tr": "Yeni Oyun"},
	"menu.continue": {"en": "Continue", "tr": "Devam Et"},
	"menu.settings": {"en": "Settings", "tr": "Ayarlar"},
	"menu.quit": {"en": "Quit", "tr": "Çıkış"},
	"menu.language": {"en": "Language", "tr": "Dil"},
	"menu.save_found": {"en": "Save found · Day %d", "tr": "Kayıt bulundu · Gün %d"},

	# --- HUD ---
	"hud.day": {"en": "Day %d", "tr": "Gün %d"},
	"hud.scrap": {"en": "Scrap", "tr": "Hurda"},
	"hud.kills": {"en": "Kills", "tr": "Öldürme"},
	"hud.headshots": {"en": "Headshots", "tr": "Kafa Vuruşu"},
	"hud.wave": {"en": "Wave %d", "tr": "Dalga %d"},
	"hud.remaining": {"en": "Remaining: %d", "tr": "Kalan: %d"},
	"hud.ammo": {"en": "Ammo", "tr": "Cephane"},
	"hud.health": {"en": "Health", "tr": "Can"},
	"hud.barricade": {"en": "Barricade", "tr": "Barikat"},
	"hud.reloading": {"en": "Reloading", "tr": "Şarjör Değişiyor"},
	"hud.low_ammo": {"en": "Low Ammo", "tr": "Cephane Az"},
	"hud.ally_down": {"en": "%s is down", "tr": "%s yaralandı"},
	"hud.interact_hint": {"en": "Press E to interact", "tr": "Etkileşim için E'ye bas"},

	# --- Pause ---
	"pause.title": {"en": "Paused", "tr": "Duraklatıldı"},
	"pause.resume": {"en": "Resume", "tr": "Devam Et"},
	"pause.restart": {"en": "Restart Night", "tr": "Geceyi Yeniden Başlat"},
	"pause.settings": {"en": "Settings", "tr": "Ayarlar"},
	"pause.main_menu": {"en": "Main Menu", "tr": "Ana Menü"},

	# --- Settings ---
	"settings.title": {"en": "Settings", "tr": "Ayarlar"},
	"settings.master": {"en": "Master Volume", "tr": "Ana Ses"},
	"settings.sfx": {"en": "SFX Volume", "tr": "Efekt Sesi"},
	"settings.ambience": {"en": "Ambience Volume", "tr": "Ortam Sesi"},
	"settings.muted": {"en": "Mute All", "tr": "Sesi Kapat"},
	"settings.language": {"en": "Language", "tr": "Dil"},
	"settings.close": {"en": "Close", "tr": "Kapat"},

	# --- Shelter workshop ---
	"workshop.title": {"en": "Shelter Workshop", "tr": "Sığınak Atölyesi"},
	"workshop.subtitle": {"en": "Spend scrap before the next wave.", "tr": "Bir sonraki dalgadan önce hurdayı harca."},
	"workshop.barricade": {"en": "Barricade", "tr": "Barikat"},
	"workshop.skills": {"en": "Survivor Skills", "tr": "Hayatta Kalan Nitelikleri"},
	"workshop.survivors": {"en": "Survivors", "tr": "Hayatta Kalanlar"},
	"workshop.armory": {"en": "Armory", "tr": "Cephanelik"},
	"workshop.weapon_select": {"en": "Select Weapon", "tr": "Silah Seç"},
	"workshop.attachments": {"en": "Attachments", "tr": "Eklentiler"},
	"workshop.ammo": {"en": "Ammo", "tr": "Cephane"},
	"workshop.slot_1": {"en": "Slot 1", "tr": "Yuva 1"},
	"workshop.slot_2": {"en": "Slot 2", "tr": "Yuva 2"},
	"workshop.start_night": {"en": "Start Night", "tr": "Geceyi Başlat"},
	"workshop.buy": {"en": "Buy", "tr": "Satın Al"},
	"workshop.installed": {"en": "Installed", "tr": "Takılı"},
	"workshop.equip": {"en": "Equip", "tr": "Kuşan"},
	"workshop.equipped": {"en": "Equipped", "tr": "Kuşanıldı"},
	"workshop.locked": {"en": "Locked", "tr": "Kilitli"},
	"workshop.unlock_day": {"en": "Unlocks on day %d", "tr": "Gün %d'de açılır"},
	"workshop.cost": {"en": "%d scrap", "tr": "%d hurda"},
	"workshop.free": {"en": "Free", "tr": "Bedava"},
	"workshop.upgrade": {"en": "Upgrade", "tr": "Yükselt"},
	"workshop.max_tier": {"en": "Max tier", "tr": "En üst kademe"},
	"workshop.repair": {"en": "Repair · %d", "tr": "Tamir Et · %d"},
	"workshop.tier": {"en": "Tier %d", "tr": "Kademe %d"},
	"workshop.level": {"en": "Level %d / %d", "tr": "Seviye %d / %d"},
	"workshop.maxed": {"en": "MAX", "tr": "MAKS"},
	"workshop.next_level": {"en": "Next level: %d", "tr": "Sonraki seviye: %d"},
	"workshop.stat_preview": {"en": "Preview", "tr": "Önizleme"},
	"workshop.recruit": {"en": "Recruit Survivor", "tr": "Hayatta Kalan Al"},
	"workshop.no_survivors": {"en": "No survivors yet", "tr": "Henüz hayatta kalan yok"},
	"workshop.ally_status": {"en": "%s · %s", "tr": "%s · %s"},

	# --- Stat labels ---
	"stat.damage": {"en": "Damage", "tr": "Hasar"},
	"stat.accuracy": {"en": "Accuracy", "tr": "İsabet"},
	"stat.fire_rate": {"en": "Fire Rate", "tr": "Atış Hızı"},
	"stat.stability": {"en": "Stability", "tr": "Denge"},
	"stat.handling": {"en": "Handling", "tr": "Kullanım"},
	"stat.magazine": {"en": "Magazine", "tr": "Şarjör"},
	"stat.reload": {"en": "Reload Speed", "tr": "Şarjör Hızı"},
	"stat.headshot": {"en": "Headshot", "tr": "Kafa Vuruşu"},
	"stat.blast": {"en": "Blast", "tr": "Patlama"},

	# --- Weapons ---
	"weapon.pistol.name": {"en": "9mm Pistol", "tr": "9mm Tabanca"},
	"weapon.pistol.desc": {"en": "Sidearm: cheap, accurate and always on your hip.", "tr": "Yan silah: ucuz, isabetli ve her zaman belinde."},
	"weapon.shotgun.name": {"en": "Pump Shotgun", "tr": "Pompalı Tüfek"},
	"weapon.shotgun.desc": {"en": "Seven pellets per shell. Devastating up close, brutal recoil.", "tr": "Fişek başına yedi saçma. Yakında yıkıcı, tekmesi ağır."},
	"weapon.smg.name": {"en": "Tactical SMG", "tr": "Taktik Hafif Makineli"},
	"weapon.smg.desc": {"en": "High rate of fire with moderate spread. Ideal for thinning the horde.", "tr": "Yüksek atış hızı, orta isabet. Sürüyü seyreltmek için ideal."},
	"weapon.rifle.name": {"en": "Marksman Rifle", "tr": "Nişancı Tüfeği"},
	"weapon.rifle.desc": {"en": "Slow, surgical and lethal at any range. Every round pierces three bodies.", "tr": "Yavaş, cerrahi ve her mesafede ölümcül. Her kurşun üç gövdeyi deler."},
	"weapon.assault_rifle.name": {"en": "Assault Rifle", "tr": "Taarruz Tüfeği"},
	"weapon.assault_rifle.desc": {"en": "Balanced full-auto: solid damage with manageable recoil.", "tr": "Dengeli tam otomatik: sağlam hasar, kontrol edilebilir tepme."},
	"weapon.rpg.name": {"en": "RPG Launcher", "tr": "RPG Lanseri"},
	"weapon.rpg.desc": {"en": "One rocket wipes a whole pack. Tiny magazine, slow reload.", "tr": "Tek roket bütün bir grubu siler. Küçük şarjör, yavaş dolum."},

	# --- Attachments ---
	"attachment.laser.name": {"en": "Laser Sight", "tr": "Lazer Nişangah"},
	"attachment.laser.desc": {"en": "Much tighter spread and steadier recoil, but the extra rail hardware slows reloads.", "tr": "Çok daha sıkı isabet ve daha oturaklı tepme; ancak ek ray donanımı şarjör değişimini yavaşlatır."},
	"attachment.red_dot.name": {"en": "Red Dot Optic", "tr": "Kırmızı Nokta Dürbün"},
	"attachment.red_dot.desc": {"en": "Best accuracy in the game and a big headshot bonus, at the cost of slower handling.", "tr": "Oyundaki en iyi isabet ve büyük kafa vuruşu bonusu; karşılığında kullanım yavaşlar."},
	"attachment.flash_hider.name": {"en": "Flash Hider", "tr": "Alev Gizleyici"},
	"attachment.flash_hider.desc": {"en": "Tames recoil and hides the muzzle flash, but the pressure bleed costs some damage.", "tr": "Tepmeyi dizginler ve namlu alevini gizler; basınç kaybı bir miktar hasar götürür."},
	"attachment.extended_mag.name": {"en": "Extended Mag", "tr": "Genişletilmiş Şarjör"},
	"attachment.extended_mag.desc": {"en": "Half again the magazine capacity. The heavier drum slows reload speed.", "tr": "Şarjör kapasitesi yarı yarıya artar. Ağırlaşan şarjör, dolum hızını düşürür."},
	"attachment.heavy_barrel.name": {"en": "Heavy Barrel", "tr": "Ağır Namlu"},
	"attachment.heavy_barrel.desc": {"en": "Big damage and blast boost, paid for with fire rate, stability and handling.", "tr": "Büyük hasar ve patlama artışı; bedeli atış hızı, denge ve kullanım."},

	# --- Barricade tiers ---
	"barricade.t0.name": {"en": "Wood Barricade", "tr": "Ahşap Barikat"},
	"barricade.t0.desc": {"en": "Reinforced timber planks holding the street entrance.", "tr": "Sokak girişini tutan takviyeli ahşap kalaslar."},
	"barricade.t1.name": {"en": "Steel Plating", "tr": "Çelik Kaplama"},
	"barricade.t1.desc": {"en": "Bolted sheet steel plates for heavy impact resistance.", "tr": "Ağır darbelere dayanıklı, cıvatalı çelik saclar."},
	"barricade.t2.name": {"en": "Barbed Wire", "tr": "Dikenli Tel"},
	"barricade.t2.desc": {"en": "Razor coils shred melee attackers for 15 thorns damage.", "tr": "Jiletli kangallar yakın saldırganları 15 diken hasarıyla parçalar."},
	"barricade.t3.name": {"en": "Shock Bunker Door", "tr": "Şoklu Bunker Kapısı"},
	"barricade.t3.desc": {"en": "Electrified bulkhead: 22 thorns damage and a 0.9s stun.", "tr": "Elektrikli kapı: 22 diken hasarı ve 0.9 sn sersemletme."},

	# --- Survivor skills ---
	"skill.marksmanship.name": {"en": "Marksmanship", "tr": "Nişancılık"},
	"skill.marksmanship.desc": {"en": "Each level tightens spread by 8% and adds +0.08x headshot damage.", "tr": "Her seviye isabeti %8 sıkılaştırır ve +0.08x kafa vuruşu hasarı ekler."},
	"skill.fast_hands.name": {"en": "Fast Hands", "tr": "Hızlı Eller"},
	"skill.fast_hands.desc": {"en": "Each level cuts reload time by 9%.", "tr": "Her seviye şarjör değiştirme süresini %9 kısaltır."},
	"skill.fortification.name": {"en": "Fortification", "tr": "Tahkimat"},
	"skill.fortification.desc": {"en": "Each level adds 15% barricade HP and cuts repair cost by 10% (floor 50%).", "tr": "Her seviye barikat canını %15 artırır, tamir maliyetini %10 düşürür (alt sınır %50)."},
	"skill.scavenger.name": {"en": "Scavenger", "tr": "Hurda Toplayıcı"},
	"skill.scavenger.desc": {"en": "Each level adds 12% scrap gain and 15% ammo pack size.", "tr": "Her seviye hurda kazancını %12, cephane paketi miktarını %15 artırır."},

	# --- Battle banners ---
	"banner.night_start": {"en": "Night %d", "tr": "Gece %d"},
	"banner.wave_start": {"en": "Wave %d incoming", "tr": "Dalga %d geliyor"},
	"banner.wave_cleared": {"en": "Wave cleared", "tr": "Dalga temizlendi"},
	"banner.day_cleared": {"en": "Day %d survived", "tr": "Gün %d atlatıldı"},
	"banner.final_wave": {"en": "Final wave", "tr": "Son dalga"},
	"banner.endless_wave": {"en": "Endless night %d", "tr": "Sonsuz gece %d"},
	"banner.barricade_breached": {"en": "Barricade breached!", "tr": "Barikat yarıldı!"},
	"banner.barricade_critical": {"en": "Barricade critical", "tr": "Barikat kritik"},
	"banner.weapon_unlocked": {"en": "%s unlocked", "tr": "%s açıldı"},
	"banner.attachment_installed": {"en": "%s installed", "tr": "%s takıldı"},
	"banner.skill_upgraded": {"en": "%s · level %d", "tr": "%s · seviye %d"},
	"banner.ally_recruited": {"en": "%s joined the shelter", "tr": "%s sığınağa katıldı"},
	"banner.out_of_ammo": {"en": "Out of ammo", "tr": "Cephane bitti"},
	"banner.boss_incoming": {"en": "Brute incoming", "tr": "Dev geliyor"},

	# --- Victory ---
	"victory.title": {"en": "You Survived", "tr": "Hayatta Kaldın"},
	"victory.body": {"en": "Fifteen nights behind the barricade. The street still holds.", "tr": "Barikatın arkasında on beş gece. Sokak hâlâ bizim."},
	"victory.days": {"en": "Days survived: %d", "tr": "Atlatılan gün: %d"},
	"victory.kills": {"en": "Total kills: %d", "tr": "Toplam öldürme: %d"},
	"victory.headshots": {"en": "Headshots: %d", "tr": "Kafa vuruşu: %d"},
	"victory.endless": {"en": "Continue Endless", "tr": "Sonsuz Moda Devam Et"},
	"victory.main_menu": {"en": "Main Menu", "tr": "Ana Menü"},

	# --- Game over ---
	"gameover.title": {"en": "You Died", "tr": "Öldün"},
	"gameover.body": {"en": "Day %d was one night too many.", "tr": "Gün %d bir gece fazla geldi."},
	"gameover.day": {"en": "Reached day %d", "tr": "Gün %d'ye ulaşıldı"},
	"gameover.kills": {"en": "Kills: %d", "tr": "Öldürme: %d"},
	"gameover.retry": {"en": "Retry", "tr": "Tekrar Dene"},
	"gameover.main_menu": {"en": "Main Menu", "tr": "Ana Menü"},

	# --- Common ---
	"common.on": {"en": "On", "tr": "Açık"},
	"common.off": {"en": "Off", "tr": "Kapalı"},
	"common.back": {"en": "Back", "tr": "Geri"},
	"common.close": {"en": "Close", "tr": "Kapat"},
	"common.confirm": {"en": "Confirm", "tr": "Onayla"},
	"common.cancel": {"en": "Cancel", "tr": "İptal"},
	"common.yes": {"en": "Yes", "tr": "Evet"},
	"common.no": {"en": "No", "tr": "Hayır"},
	"common.continue": {"en": "Continue", "tr": "Devam Et"},

	# --- Extra Settings / HUD / Workshop keys ---
	"settings.audio_mix": {"en": "Audio Mix", "tr": "Ses Karışımı"},
	"settings.master_desc": {"en": "Overall game output", "tr": "Genel oyun ses seviyesi"},
	"settings.sfx_desc": {"en": "Gunshots, reloads and impacts", "tr": "Silah, şarjör ve darbe sesleri"},
	"settings.ambience_desc": {"en": "Menu atmosphere and street rain", "tr": "Menü ambiyansı ve sokak yağmuru"},
	"settings.sound_on": {"en": "Sound On", "tr": "Ses Açık"},
	"settings.muted_label": {"en": "Muted", "tr": "Sessiz"},
	"settings.test_sound": {"en": "Test Sound", "tr": "Sesi Dene"},
	"hud.night_title": {"en": "NIGHT %d", "tr": "GECE %d"},
	"hud.hostiles": {"en": "%d / %d HOSTILES", "tr": "%d / %d DÜŞMAN"},
	"hud.integrity": {"en": "INTEGRITY %d / %d", "tr": "DAYANIKLILIK %d / %d"},
	"hud.survivors": {"en": "SURVIVORS %d / %d", "tr": "MÜTTEFİK %d / %d"},
	"hud.controls": {"en": "W/S MOVE  LMB FIRE  R RELOAD  Q SWAP  SPACE MELEE  ESC PAUSE", "tr": "W/S HAREKET  SOL TIK ATEŞ  R ŞARJÖR  Q SİLAH  BOŞLUK YAKIN  ESC DURAKLAT"},
	"hud.no_ammo_sub": {"en": "Press R to reload", "tr": "Şarjör için R'ye bas"},
	"hud.hostiles_street": {"en": "%d hostiles in the street", "tr": "Sokakta %d düşman var"},
	"hud.night_held_sub": {"en": "%d kills - %d headshots - %d scrap", "tr": "%d öldürme - %d kafa - %d hurda"},
	"hud.barricade_lost_sub": {"en": "Night %d is lost", "tr": "Gece %d kaybedildi"},
	"pause.esc_hint": {"en": "ESC resumes", "tr": "ESC devam ettirir"},
	"pause.status": {"en": "Barricade %d / %d  ·  %d hostiles left", "tr": "Barikat %d / %d  ·  %d düşman kaldı"},
	"workshop.night_expected": {"en": "Night %d of %d · %d hostiles expected", "tr": "Gece %d / %d · %d düşman bekleniyor"},
	"workshop.full_integrity": {"en": "Barricade at full integrity", "tr": "Barikat tam sağlam"},
	"workshop.buy_ammo": {"en": "+%d Ammo · %d Scrap", "tr": "+%d Cephane · %d Hurda"},
	"workshop.reserve_mag": {"en": "Reserve %d  ·  Mag %d / %d", "tr": "Yedek %d  ·  Şarjör %d / %d"},
	"workshop.defend_night": {"en": "Defend Night %d", "tr": "Gece %d'yi Savun"},
	"workshop.allies_max": {"en": "Squad Full (%d / %d)", "tr": "Ekip Dolu (%d / %d)"},
	"workshop.hover_hint": {"en": "Hover an attachment to preview stat changes", "tr": "Nitelik değişimini görmek için eklentinin üzerine gel"},
	"workshop.slot_active": {"en": "Slot %d", "tr": "Yuva %d"},

	# --- First-Encounter Zombie Field Dossier ---
	"intel.badge": {"en": "NEW THREAT IDENTIFIED", "tr": "YENİ TEHDİT TESPİT EDİLDİ"},
	"intel.threat": {"en": "Threat", "tr": "Tehdit"},
	"intel.hp": {"en": "Health", "tr": "Can"},
	"intel.speed": {"en": "Speed", "tr": "Hız"},
	"intel.damage": {"en": "Damage", "tr": "Hasar"},
	"intel.scrap": {"en": "Scrap", "tr": "Hurda"},
	"intel.ability_label": {"en": "Behavior & Ability", "tr": "Davranış ve Özellik"},
	"intel.tip_label": {"en": "Tactical Note", "tr": "Taktik Not"},
	"intel.continue": {"en": "Continue Combat", "tr": "Savaşa Devam Et"},
	"intel.hint": {"en": "Press Space, Enter or Esc to resume", "tr": "Devam etmek için Boşluk, Enter veya Esc"},

	"zombie.walker.name": {"en": "Walker", "tr": "Yürüyen"},
	"zombie.walker.threat": {"en": "LOW", "tr": "DÜŞÜK"},
	"zombie.walker.ability": {"en": "Slow relentless shambler that attacks the barricade in groups.", "tr": "Barikata sürü halinde saldıran yavaş ama inatçı zombi."},
	"zombie.walker.tip": {"en": "Aim for the head to conserve ammo and earn clean scrap.", "tr": "Cephane tasarrufu için kafaya nişan al."},

	"zombie.runner.name": {"en": "Runner", "tr": "Koşucu"},
	"zombie.runner.threat": {"en": "MEDIUM", "tr": "ORTA"},
	"zombie.runner.ability": {"en": "Sprints rapidly down the street and slashes the barricade fast.", "tr": "Sokakta hızla depar atıp barikatı seri darbelerle parçalar."},
	"zombie.runner.tip": {"en": "Prioritize Runners early with SMG or accurate sidearm bursts.", "tr": "Barikata varmadan önce Koşucuları öncelikli olarak indir."},

	"zombie.brute.name": {"en": "Brute", "tr": "Dev Zombi"},
	"zombie.brute.threat": {"en": "HIGH", "tr": "YÜKSEK"},
	"zombie.brute.ability": {"en": "Heavily armored hulk (35% body armor) that deals massive barricade damage.", "tr": "Zırhlı dev gövde (%35 gövde zırhı); barikata ağır hasar verir."},
	"zombie.brute.tip": {"en": "Body armor does NOT protect the head — use Marksman Rifle, Heavy Barrel or RPG.", "tr": "Gövde zırhı kafayı korumaz — Nişancı Tüfeği, Ağır Namlu veya RPG kullan."},

	"zombie.spitter.name": {"en": "Spitter", "tr": "Asit Tüküren"},
	"zombie.spitter.threat": {"en": "HIGH", "tr": "YÜKSEK"},
	"zombie.spitter.ability": {"en": "Stops mid-street and launches corrosive acid projectiles at the barricade.", "tr": "Yolun ortasında durup barikata uzaktan aşındırıcı asit tükürür."},
	"zombie.spitter.tip": {"en": "Eliminate from long range before it locks into firing position.", "tr": "Atış mesafesine girmeden uzaktan vurarak sustur."},

	"zombie.bloater.name": {"en": "Bloater", "tr": "Şişkin"},
	"zombie.bloater.threat": {"en": "CRITICAL", "tr": "KRİTİK"},
	"zombie.bloater.ability": {"en": "Volatile gas-filled corpse that explodes violently on death, damaging nearby barricade.", "tr": "Öldüğünde şiddetle patlayan gaz dolu ceset; yakındaysa barikata ağır hasar verir."},
	"zombie.bloater.tip": {"en": "NEVER let it reach the barricade! Detonate it far out in the street.", "tr": "Barikata ASLA yaklaştırma! Sokağın ortasındayken patlat."},

	# --- Gate Boss field dossier ---
	"zombie.boss.name": {"en": "Gate Boss", "tr": "Kapı Bossu"},
	"zombie.boss.subtitle": {"en": "The gate-breaker", "tr": "Kapıyı kıran"},
	"zombie.boss.role": {"en": "Wall-breaker · Heavy slam", "tr": "Duvar kırıcı · Ağır darbe"},
	"zombie.boss.hp_label": {"en": "Health", "tr": "Can"},
	"zombie.boss.speed_label": {"en": "Speed", "tr": "Hız"},
	"zombie.boss.threat": {"en": "EXTREME", "tr": "AŞIRI"},
	"zombie.boss.ability": {"en": "Lumbers across the whole lane, ignores body fire with 25% armor and slams the fence for 38 barricade damage every 2.1s.", "tr": "Bütün hattı ağır ağır geçer, %25 zırhıyla gövde ateşini yer ve her 2.1 sn'de barikata 38 hasarlık darbe indirir."},
	"zombie.boss.tip": {"en": "Headshots bypass the armor. Empty everything, call the turret and never let it stand alone at the fence.", "tr": "Kafa vuruşları zırhı deler. Ne varsa boşalt, taret desteğini çağır ve onu barikatta yalnız bırakma."},

	# --- Wipe Them Out! diorama HUD ---
	"wto.game_title": {"en": "Wipe Them Out", "tr": "Onları Sil"},
	"wto.scrap": {"en": "SCRAP", "tr": "HURDA"},
	"wto.wave_of": {"en": "WAVE %d/%d", "tr": "DALGA %d/%d"},
	"wto.wave_progress": {"en": "WAVE %d/%d", "tr": "DALGA %d/%d"},
	"wto.day_strip": {"en": "DAY %d", "tr": "GÜN %d"},
	"wto.kills_strip": {"en": "%d KILLS", "tr": "%d ÖLDÜRME"},
	"wto.remaining": {"en": "%d LEFT", "tr": "%d KALDI"},
	"wto.allies": {"en": "%d SURVIVORS", "tr": "%d HAYATTA KALAN"},
	"wto.barricade_caption": {"en": "BARRICADE", "tr": "BARİKAT"},
	"wto.boss_incoming": {"en": "THE GATE BOSS IS COMING", "tr": "KAPI BOSSU GELİYOR"},
	"wto.boss_banner_sub": {"en": "BREAK THE GATE AND THE LINE FALLS", "tr": "KAPI DÜŞERSE HAT DÜŞER"},
	"wto.boss_defeated": {"en": "GATE BOSS DOWN", "tr": "KAPI BOSSU DEVRİLDİ"},
	"wto.auto_aim": {"en": "AUTO-AIM", "tr": "OTO NİŞAN"},
	"wto.auto_aim_on": {"en": "AUTO-AIM ON", "tr": "OTO NİŞAN AÇIK"},
	"wto.auto_aim_off": {"en": "AUTO-AIM OFF", "tr": "OTO NİŞAN KAPALI"},
	"wto.auto_aim_hint": {"en": "TAB", "tr": "TAB"},
	"wto.turret": {"en": "TURRET", "tr": "TARET"},
	"wto.turret_offline": {"en": "TURRET LOCKED", "tr": "TARET KİLİTLİ"},
	"wto.wave_clear": {"en": "WAVE CLEARED", "tr": "DALGA TEMİZLENDİ"},
	"wto.mag": {"en": "MAG", "tr": "ŞARJÖR"},
	"wto.reserve": {"en": "RESERVE", "tr": "YEDEK"},
	"wto.slot": {"en": "SLOT %d", "tr": "YUVA %d"},
	"wto.controls": {"en": "W/S Move · LMB Fire · R Reload · Q Swap · G Grenade · F Molotov · Space Shove · Tab Auto-Aim · Esc Pause", "tr": "W/S Hareket · Sol Tık Ateş · R Şarjör · Q Silah · G Bomba · F Molotof · Boşluk İt · Tab Oto Nişan · Esc Duraklat"},
	"wto.night_start": {"en": "NIGHT %d", "tr": "GECE %d"},
	"wto.night_start_sub": {"en": "WIPE THEM OUT", "tr": "ONLARI SİL"},
	"wto.day_survived": {"en": "DAY %d SURVIVED", "tr": "GÜN %d ATLATILDI"},
	"wto.shelter_fallen": {"en": "THE SHELTER HAS FALLEN", "tr": "SIĞINAK DÜŞTÜ"},

	# --- 17-node branching upgrade tree ---
	"tree.dmg_boost.name": {"en": "Heavy Rounds", "tr": "Ağır Mermi"},
	"tree.dmg_boost.desc": {"en": "Weapon damage +12% per rank. Every gun node above leans on this one.", "tr": "Her kademe silah hasarını %12 artırır. Silah dalındaki her düğüm buna dayanır."},
	"tree.fire_rate.name": {"en": "Trigger Discipline", "tr": "Tetik Disiplini"},
	"tree.fire_rate.desc": {"en": "Fire rate +10% per rank. Faster bursts, same ammo discipline.", "tr": "Her kademe atış hızını %10 artırır. Daha hızlı seri, aynı cephane disiplini."},
	"tree.crit_chance.name": {"en": "Weak Point", "tr": "Zayıf Nokta"},
	"tree.crit_chance.desc": {"en": "Crit chance +8% and crit damage +20% per rank.", "tr": "Her kademe kritik şansını %8, kritik hasarını %20 artırır."},
	"tree.explosive_unlock.name": {"en": "Explosive Rounds", "tr": "Patlayıcı Mermi"},
	"tree.explosive_unlock.desc": {"en": "Unlocks 18% explosive rounds: every hit can tear a hole in the horde.", "tr": "%18 patlayıcı mermi açar: her isabet sürüde gedik açabilir."},
	"tree.explosive_power.name": {"en": "Demo Charge", "tr": "Tahrip Yükü"},
	"tree.explosive_power.desc": {"en": "Proc chance +6%, blast damage and radius +25% per rank.", "tr": "Her kademe tetiklenme şansını %6, patlama hasarı ve yarıçapını %25 artırır."},
	"tree.electric_unlock.name": {"en": "Arc Rounds", "tr": "Ark Mermisi"},
	"tree.electric_unlock.desc": {"en": "Unlocks 20% chain lightning that jumps from your target to the next body.", "tr": "%20 zincir yıldırım açar; hedeften bir sonraki gövdeye atlar."},
	"tree.electric_chance.name": {"en": "Overcharge", "tr": "Aşırı Yükleme"},
	"tree.electric_chance.desc": {"en": "Chain lightning chance +8% per rank.", "tr": "Her kademe zincir yıldırım şansını %8 artırır."},
	"tree.electric_chain.name": {"en": "Coil Array", "tr": "Bobin Dizisi"},
	"tree.electric_chain.desc": {"en": "One extra lightning jump per rank. Stacks straight down the lane.", "tr": "Her kademe bir ek yıldırım sıçraması. Hattı baştan sona dolaşır."},
	"tree.reload_speed.name": {"en": "Speed Reload", "tr": "Hızlı Şarjör"},
	"tree.reload_speed.desc": {"en": "Reload speed +12% per rank. Less time exposed behind the fence.", "tr": "Her kademe şarjör hızını %12 artırır. Çitin arkasında daha az açık kalırsın."},
	"tree.scrap_gain.name": {"en": "Scrapper", "tr": "Hurdacı"},
	"tree.scrap_gain.desc": {"en": "Scrap earned +20% per rank. Every corpse pays better.", "tr": "Her kademe hurda kazancını %20 artırır. Her ceset daha iyi öder."},
	"tree.wall_hp.name": {"en": "Concrete Pour", "tr": "Beton Dökümü"},
	"tree.wall_hp.desc": {"en": "Max barricade HP +80 per rank.", "tr": "Her kademede azami barikat canı 80 artar."},
	"tree.wall_regen.name": {"en": "Patch Crew", "tr": "Onarım Ekibi"},
	"tree.wall_regen.desc": {"en": "Auto-repairs 5 barricade HP per second for each rank.", "tr": "Her kademe saniyede 5 barikat canını kendiliğinden onarır."},
	"tree.turret_unlock.name": {"en": "Auto-Turret", "tr": "Otomatik Taret"},
	"tree.turret_unlock.desc": {"en": "Bolts the Auto-Turret onto the crate. Free fire, all night, no ammo.", "tr": "Otomatik tareti kasaya sabitler. Bütün gece bedava ateş, cephane yok."},
	"tree.turret_fire.name": {"en": "Turret Servo", "tr": "Taret Servosu"},
	"tree.turret_fire.desc": {"en": "Turret fire rate and damage +25% per rank.", "tr": "Her kademe taret atış hızını ve hasarını %25 artırır."},
	"tree.wall_thorns.name": {"en": "Spike Rake", "tr": "Dikenli Çit"},
	"tree.wall_thorns.desc": {"en": "Each rank reflects 14 damage and stuns whatever hits the barricade.", "tr": "Her kademe barikata vurana 14 hasar yansıtır ve onu sersemletir."},
	"tree.recruit_dax.name": {"en": "Recruit Dax", "tr": "Dax'ı Al"},
	"tree.recruit_dax.desc": {"en": "Signs Dax and his Tactical SMG. A second gun on the line.", "tr": "Dax'ı ve taktik hafif makinelisini kadroya katar. Hatta ikinci bir namlu."},
	"tree.recruit_mia.name": {"en": "Recruit Mia", "tr": "Mia'yı Al"},
	"tree.recruit_mia.desc": {"en": "Signs Mia and her Marksman Rifle. One shot, one body.", "tr": "Mia'yı ve nişancı tüfeğini kadroya katar. Bir atış, bir gövde."},

	# --- Camp hub ---
	"camp.title": {"en": "CAMP", "tr": "KAMP"},
	"camp.subtitle": {"en": "Spend it before the night spends you.", "tr": "Gece seni harcamadan sen harca."},
	"camp.scrap": {"en": "SCRAP", "tr": "HURDA"},
	"camp.barricade": {"en": "BARRICADE", "tr": "BARİKAT"},
	"camp.integrity": {"en": "INTEGRITY", "tr": "DAYANIKLILIK"},
	"camp.repair": {"en": "REPAIR", "tr": "ONAR"},
	"camp.repair_cost": {"en": "Repair · %d", "tr": "Onar · %d"},
	"camp.night": {"en": "NIGHT %d", "tr": "GECE %d"},
	"camp.start": {"en": "START THE NIGHT", "tr": "GECEYİ BAŞLAT"},
	"camp.settings": {"en": "SETTINGS", "tr": "AYARLAR"},
	"camp.main_menu": {"en": "MAIN MENU", "tr": "ANA MENÜ"},
	"camp.back": {"en": "BACK", "tr": "GERİ"},
	"camp.language": {"en": "LANGUAGE", "tr": "DİL"},
	"camp.tab.survivors": {"en": "SURVIVORS", "tr": "HAYATTA KALANLAR"},
	"camp.tab.craft": {"en": "CRAFT", "tr": "ATÖLYE"},
	"camp.tab.upgrades": {"en": "UPGRADES", "tr": "YÜKSELTMELER"},
	"camp.hotspot.survivors": {"en": "SURVIVORS", "tr": "HAYATTA KALANLAR"},
	"camp.hotspot.craft": {"en": "CRAFT", "tr": "ATÖLYE"},
	"camp.hotspot.upgrades": {"en": "UPGRADES", "tr": "YÜKSELTMELER"},
	"camp.hotspot.hint": {"en": "Click to open", "tr": "Açmak için tıkla"},
	"camp.notebook.title": {"en": "SURVIVOR NOTEBOOK", "tr": "HAYATTA KALAN DEFTERİ"},
	"camp.notebook.locked": {"en": "NOT RECRUITED", "tr": "HENÜZ KATILMADI"},
	"camp.notebook.select": {"en": "Pick a survivor", "tr": "Bir hayatta kalan seç"},
	"camp.notebook.weapons": {"en": "WEAPONS & ATTACHMENTS", "tr": "SİLAHLAR VE EKLENTİLER"},
	"camp.notebook.inventory": {"en": "INVENTORY", "tr": "ENVANTER"},
	"camp.notebook.service_record": {"en": "SERVICE RECORD", "tr": "HİZMET KAYDI"},
	"camp.record.empty": {"en": "No combat data yet", "tr": "Henüz savaş kaydı yok"},
	"camp.record.days": {"en": "DAYS HELD", "tr": "ATLATILAN GÜN"},
	"camp.record.kills": {"en": "KILLS", "tr": "ÖLDÜRME"},
	"camp.record.headshots": {"en": "HEADSHOTS", "tr": "KAFA VURUŞU"},
	"camp.record.damage": {"en": "DAMAGE DEALT", "tr": "VERİLEN HASAR"},
	"camp.record.electric": {"en": "ELECTRIC PROCS", "tr": "ELEKTRİK TETİKLEME"},
	"camp.record.explosive": {"en": "EXPLOSIVE PROCS", "tr": "PATLAYICI TETİKLEME"},
	"camp.record.scrap": {"en": "SCRAP EARNED", "tr": "KAZANILAN HURDA"},
	"camp.record.tree": {"en": "TREE INVESTED", "tr": "AĞACA YATIRIM"},
	"camp.craft.title": {"en": "CRAFT BENCH", "tr": "ATÖLYE TEZGÂHI"},
	"camp.craft.owned": {"en": "OWNED", "tr": "SAHİPSİN"},
	"camp.craft.craft": {"en": "CRAFT", "tr": "ÜRET"},
	"camp.craft.equip": {"en": "EQUIP", "tr": "KUŞAN"},
	"camp.craft.locked": {"en": "LOCKED", "tr": "KİLİTLİ"},
	"camp.craft.attachments": {"en": "ATTACHMENTS", "tr": "EKLENTİLER"},
	"camp.craft.install": {"en": "INSTALL", "tr": "TAK"},
	"camp.craft.installed": {"en": "INSTALLED", "tr": "TAKILI"},
	"camp.tree.title": {"en": "UPGRADE TREE", "tr": "YÜKSELTME AĞACI"},
	"camp.tree.refund": {"en": "REFUND ALL", "tr": "HEPSİNİ İADE ET"},
	"camp.tree.refund_hint": {"en": "Gives back all scrap invested in the tree.", "tr": "Ağaca yatırılan hurdanın tamamını geri verir."},
	"camp.tree.refunded": {"en": "%d scrap refunded", "tr": "%d hurda iade edildi"},
	"camp.tree.level": {"en": "LEVEL %d / %d", "tr": "SEVİYE %d / %d"},
	"camp.tree.max": {"en": "MAX", "tr": "MAKS"},
	"camp.tree.locked": {"en": "LOCKED", "tr": "KİLİTLİ"},
	"camp.tree.requires": {"en": "Requires %s", "tr": "%s gerekir"},
	"camp.tree.cost": {"en": "%d scrap", "tr": "%d hurda"},
	"camp.tree.buy": {"en": "BUY", "tr": "SATIN AL"},
	"camp.tree.spent": {"en": "Invested: %d", "tr": "Yatırım: %d"},
	"camp.tree.available": {"en": "Available: %d", "tr": "Mevcut: %d"},
	"camp.weapon.level": {"en": "LVL %d / %d", "tr": "SVY %d / %d"},
	"camp.weapon.upgrade": {"en": "UPGRADE", "tr": "YÜKSELT"},
	"camp.weapon.buy_ammo": {"en": "BUY AMMO", "tr": "CEPHANE AL"},
	"camp.weapon.equip_slot": {"en": "EQUIP SLOT %d", "tr": "YUVAYA KOY %d"},
	"camp.weapon.owned": {"en": "OWNED", "tr": "SAHİPSİN"},
	"camp.weapon.select": {"en": "Select a weapon", "tr": "Bir silah seç"},
	"camp.ammo.reserve": {"en": "Reserve %d · Mag %d / %d", "tr": "Yedek %d · Şarjör %d / %d"},
	"camp.stat.crit": {"en": "CRIT", "tr": "KRİTİK"},
	"camp.stat.electric": {"en": "ELECTRIC", "tr": "ELEKTRİK"},
	"camp.stat.explosive": {"en": "EXPLOSIVE", "tr": "PATLAYICI"},
	"camp.stat.level": {"en": "LVL", "tr": "SVY"},
	"camp.survivor.rex.name": {"en": "REX", "tr": "REX"},
	"camp.survivor.rex.role": {"en": "Rifleman · last one standing", "tr": "Piyade · ayakta kalan son kişi"},
	"camp.survivor.dax.name": {"en": "DAX", "tr": "DAX"},
	"camp.survivor.dax.role": {"en": "Breacher · Tactical SMG", "tr": "Kırıcı · Taktik Hafif Makineli"},
	"camp.survivor.mia.name": {"en": "MIA", "tr": "MIA"},
	"camp.survivor.mia.role": {"en": "Marksman · high ground", "tr": "Nişancı · yüksek zemin"},
	# --- Phase 3: Weapons, 2nd Boss, Barricade Tiers, Supply Crates, Night Summary ---
	"weapon.sniper.name": {"en": "Anti-Materiel Sniper", "tr": "Keskin Nişancı"},
	"weapon.sniper.desc": {"en": "Pierces 3 targets with 3.2x headshot damage.", "tr": "3 hedefi deler, 3.2x kafa vuruşu hasarı verir."},
	"weapon.flamethrower.name": {"en": "Incinerator", "tr": "Alev Makinesi"},
	"weapon.flamethrower.desc": {"en": "Torches crowds in a flame cone and ignites zombies.", "tr": "Sürüleri alev konisiyle yakar ve zamanla eritir."},
	"zombie.acid_titan.name": {"en": "Acid Titan", "tr": "Asit Devi"},
	"zombie.acid_titan.threat": {"en": "BOSS", "tr": "BOSS"},
	"zombie.acid_titan.ability": {"en": "Armored toxic colossus that launches triple acid barrages and detonates on death.", "tr": "Zırhlı zehirli dev; üçlü asit salvosu fırlatır ve ölünce patlar."},
	"zombie.acid_titan.tip": {"en": "Use Anti-Materiel Sniper or RPG on its head before its acid volleys melt the barricade.", "tr": "Asit salvoları barikatı eritmeden Keskin Nişancı veya RPG ile kafasına odaklan."},
	"camp.barricade_upgrade": {"en": "FORTIFY %d", "tr": "GÜÇLENDİR %d"},
	"camp.barricade_max": {"en": "MAX TIER", "tr": "SON SEVİYE"},
	"crate.scrap": {"en": "+%d SCRAP CRATE", "tr": "+%d HURDA SANDIĞI"},
	"crate.ammo": {"en": "+%d AMMO CRATE", "tr": "+%d CEPHANE SANDIĞI"},
	"crate.repair": {"en": "+%d BARRICADE REPAIR", "tr": "+%d BARİKAT TAMİRİ"},
	"summary.title": {"en": "NIGHT %d CLEARED", "tr": "GECE %d TAMAMLANDI"},
	"summary.subtitle": {"en": "The barricade held until dawn.", "tr": "Barikat şafağa kadar dayandı."},
	"summary.kills": {"en": "ZOMBIES KILLED", "tr": "ÖLDÜRÜLEN ZOMBİ"},
	"summary.headshots": {"en": "HEADSHOTS", "tr": "KAFA VURUŞU"},
	"summary.accuracy_hs": {"en": "HEADSHOT RATE", "tr": "KAFA VURUŞU ORANI"},
	"summary.barricade": {"en": "BARRICADE LEFT", "tr": "KALAN BARİKAT"},
	"summary.scrap_earned": {"en": "COMBAT SCRAP", "tr": "SAVAŞ HURDASI"},
	"summary.flawless_bonus": {"en": "FLAWLESS DEFENSE BONUS", "tr": "HASARSIZ SAVUNMA BONUSU"},
	"summary.crates": {"en": "SUPPLY CRATES", "tr": "İKMAL SANDIĞI"},
	"summary.return_camp": {"en": "RETURN TO CAMP", "tr": "KAMPA DÖN"},
	"summary.hint": {"en": "Press Space or Enter to return to camp", "tr": "Kampa dönmek için Boşluk veya Enter"},
	# --- Phase 4: Difficulty, Biomes, Squad Priority/Loadout, Traps, Combo, Achievements ---
	"diff.label": {"en": "DIFFICULTY", "tr": "ZORLUK"},
	"diff.normal.name": {"en": "NORMAL", "tr": "NORMAL"},
	"diff.normal.desc": {"en": "Standard survival balance", "tr": "Standart hayatta kalma dengesi"},
	"diff.hard.name": {"en": "HARD", "tr": "ZOR"},
	"diff.hard.desc": {"en": "+35% enemy HP · +30% scrap", "tr": "+%35 düşman canı · +%30 hurda"},
	"diff.nightmare.name": {"en": "NIGHTMARE", "tr": "KÂBUS"},
	"diff.nightmare.desc": {"en": "+75% enemy HP · +65% scrap", "tr": "+%75 düşman canı · +%65 hurda"},
	"biome.label": {"en": "ZONE", "tr": "BÖLGE"},
	"biome.auto": {"en": "AUTO", "tr": "OTO"},
	"biome.camp.name": {"en": "OUTPOST CAMP", "tr": "KIRSAL KAMP"},
	"biome.highway.name": {"en": "ABANDONED HIGHWAY", "tr": "TERK EDİLMİŞ OTOYOL"},
	"biome.city.name": {"en": "RUINED CITY GATE", "tr": "YIKIK ŞEHİR KAPISI"},
	"squad.loadout": {"en": "ALLY WEAPON & TARGETING", "tr": "MÜTTEFİK SİLAH VE HEDEFLEME"},
	"squad.assign_weapon": {"en": "ASSIGN SELECTED WEAPON", "tr": "SEÇİLİ SİLAHI ATA"},
	"squad.assigned": {"en": "ASSIGNED", "tr": "ATANDI"},
	"squad.prio.closest": {"en": "CLOSEST", "tr": "EN YAKIN"},
	"squad.prio.strongest": {"en": "STRONGEST", "tr": "EN GÜÇLÜ"},
	"squad.prio.fastest": {"en": "FASTEST", "tr": "HIZLILAR"},
	"trap.title": {"en": "TACTICAL SUPPLIES (TRAPS & THROWABLES)", "tr": "TAKTİK İKMAL (TUZAK & PATLAYICI)"},
	"trap.landmine.name": {"en": "LANDMINE", "tr": "KARA MAYINI"},
	"trap.landmine.short": {"en": "MINE", "tr": "MAYIN"},
	"trap.landmine.desc": {"en": "Explodes when a zombie steps on it (135 AoE dmg).", "tr": "Zombi üstüne basınca patlar (135 alan hasarı)."},
	"trap.spike_strip.name": {"en": "SPIKE STRIP", "tr": "ÇİVİLİ ŞERİT"},
	"trap.spike_strip.short": {"en": "SPIKES", "tr": "ÇİVİ"},
	"trap.spike_strip.desc": {"en": "Slows zombies by 50% and bleeds them all night.", "tr": "Zombileri %50 yavaşlatır ve gece boyunca kanatır."},
	"tactical.hud_caption": {"en": "TACTICAL GEAR  ·  SHOOT RED BARRELS", "tr": "TAKTİK EKİPMAN  ·  KIRMIZI VARİLLERİ VUR"},
	"tactical.grenade.name": {"en": "FRAG GRENADE", "tr": "EL BOMBASI"},
	"tactical.grenade.short": {"en": "FRAG", "tr": "BOMBA"},
	"tactical.grenade.desc": {"en": "Press [G] to lob an explosive grenade (185 AoE dmg + stun).", "tr": "[G] ile yüksek alan hasarlı ve sersemleten el bombası atar."},
	"tactical.molotov.name": {"en": "MOLOTOV", "tr": "MOLOTOF"},
	"tactical.molotov.short": {"en": "FIRE", "tr": "MOLOTOF"},
	"tactical.molotov.desc": {"en": "Press [F] to ignite a 6s burning zone that slows & melts hordes.", "tr": "[F] ile 6 sn yanan ve sürüyü yavaşlatıp eriten ateş alanı açar."},
	"tactical.barrel_boom": {"en": "FUEL BLAST!", "tr": "VARİL PATLADI!"},
	"tactical.pierce_pop": {"en": "PIERCE!", "tr": "DELİP GEÇTİ!"},
	"weapon.trait.pistol": {"en": "★ Fast reload · 2.2x Headshot", "tr": "★ Hızlı şarjör · 2.2x Kafa vuruşu"},
	"weapon.trait.shotgun": {"en": "★ Close-range knockback & stagger", "tr": "★ Yakından geri itme ve sersemletme"},
	"weapon.trait.smg": {"en": "★ +25% Move speed · Rapid fire", "tr": "★ +%25 Hareket hızı · Seri tarama"},
	"weapon.trait.rifle": {"en": "★ 3x Pierce · 35% Armor pierce", "tr": "★ 3x Delici · %35 Zırh delme"},
	"weapon.trait.assault_rifle": {"en": "★ 2x Pierce · Balanced full-auto", "tr": "★ 2x Delici · Dengeli tam otomatik"},
	"weapon.trait.sniper": {"en": "★ 4x Pierce · 75% Armor pierce", "tr": "★ 4x Delici · %75 Zırh delme"},
	"weapon.trait.flamethrower": {"en": "★ Ignites ground fire pools · DoT", "tr": "★ Zemini yakar · Sürekli ateş hasarı"},
	"weapon.trait.rpg": {"en": "★ Heavy AoE blast · Ignores armor", "tr": "★ Geniş patlama · Zırhı yok sayar"},
	"combo.badge": {"en": "HEADSHOT COMBO x%.2f  (%d)", "tr": "KAFA KOMBOSU x%.2f  (%d)"},
	"ach.tab": {"en": "MEDALS", "tr": "BAŞARIMLAR"},
	"ach.title": {"en": "FIELD MEDALS & ACHIEVEMENTS", "tr": "SAHA MADALYALARI VE BAŞARIMLAR"},
	"ach.unlocked_toast": {"en": "MEDAL COMPLETE: %s (+%d SCRAP · CLAIM IN CAMP)", "tr": "BAŞARIM TAMAMLANDI: %s (+%d HURDA · KAMPTA AL)"},
	"ach.done": {"en": "UNLOCKED", "tr": "AÇILDI"},
	"ach.locked": {"en": "LOCKED", "tr": "KİLİTLİ"},
	"ach.ready": {"en": "READY TO CLAIM", "tr": "ÖDÜL HAZIR"},
	"ach.claim": {"en": "CLAIM +%d", "tr": "ÖDÜLÜ AL +%d"},
	"ach.claimed": {"en": "CLAIMED", "tr": "ALINDI"},
	"ach.first_blood.name": {"en": "First Blood", "tr": "İlk Kan"},
	"ach.first_blood.desc": {"en": "Eliminate your first zombie.", "tr": "İlk zombiyi öldür."},
	"ach.sharpshooter_25.name": {"en": "Deadeye", "tr": "Keskin Göz"},
	"ach.sharpshooter_25.desc": {"en": "Land 25 total headshots.", "tr": "Toplam 25 kafa vuruşu yap."},
	"ach.sharpshooter_100.name": {"en": "Reaper", "tr": "Azrail"},
	"ach.sharpshooter_100.desc": {"en": "Land 100 total headshots.", "tr": "Toplam 100 kafa vuruşu yap."},
	"ach.combo_king.name": {"en": "Combo King", "tr": "Kombo Kralı"},
	"ach.combo_king.desc": {"en": "Reach a 10x headshot combo streak.", "tr": "10'lu kafa vuruşu kombosuna ulaş."},
	"ach.flawless_night.name": {"en": "Untouched", "tr": "Çiziksiz"},
	"ach.flawless_night.desc": {"en": "Survive a night with zero barricade damage.", "tr": "Barikat hiç hasar almadan bir geceyi bitir."},
	"ach.boss_slayer.name": {"en": "Titan Slayer", "tr": "Dev Avcısı"},
	"ach.boss_slayer.desc": {"en": "Defeat a Gate Boss or Acid Titan.", "tr": "Kapı Bossu veya Asit Devi'ni yen."},
	"ach.crate_hunter.name": {"en": "Scavenger", "tr": "İkmal Avcısı"},
	"ach.crate_hunter.desc": {"en": "Break open 5 Supply Crates.", "tr": "5 İkmal Sandığı kır."},
	"ach.fortress_max.name": {"en": "Iron Fortress", "tr": "Demir Kale"},
	"ach.fortress_max.desc": {"en": "Fortify the barricade to Shock Bunker Door.", "tr": "Barikatı son seviye Şok Kapısı'na yükselt."},
	"ach.full_squad.name": {"en": "Full Squad", "tr": "Tam Ekip"},
	"ach.full_squad.desc": {"en": "Recruit both Dax and Mia into camp.", "tr": "Hem Dax hem Mia'yı kampa kat."},
	"ach.arsenal_master.name": {"en": "Arsenal Master", "tr": "Cephanelik Ustası"},
	"ach.arsenal_master.desc": {"en": "Unlock 5 different weapons.", "tr": "5 farklı silah aç."},
	"tree.turret_range.name": {"en": "Turret Radar", "tr": "Taret Radarı"},
	"tree.turret_range.desc": {"en": "Long-range tracking sensor: +240px turret range per rank (covers whole street at max).", "tr": "Uzun menzilli hedef radarı: kademe başına +240px taret menzili (maksimumda tüm sokağı tarar)."},
	"tree.turret_twin.name": {"en": "Twin Turret", "tr": "İkinci Taret"},
	"tree.turret_twin.desc": {"en": "Deploys a second articulated heavy turret on the lower barricade flank.", "tr": "Alt barikat kanadına ikinci bir eklemli ağır makineli taret kurar."},
	# Phase 5: Daytime Scavenging / Extraction Loot Raids
	"camp.caption_scavenge": {"en": "SUPPLY RUN", "tr": "İKMAL ÇADIRI"},
	"camp.tab_scavenge": {"en": "SCAVENGE", "tr": "YAĞMA / KEŞİF"},
	"raid.panel_title": {"en": "DAYTIME SCAVENGE RAID", "tr": "GÜNDÜZ YAĞMA BASKINI"},
	"raid.panel_sub": {"en": "1 raid per day. Move with WASD, search containers with E, extract before sunset!", "tr": "Günde 1 baskın. WASD ile gez, E ile sandıkları yağmala, gün batmadan çıkışa dön!"},
	"raid.ready_today": {"en": "DAILY RAID READY", "tr": "GÜNLÜK YAĞMA HAZIR"},
	"raid.done_today": {"en": "ALREADY SCAVENGED TODAY — SURVIVE TONIGHT TO RESET", "tr": "BUGÜN YAĞMA YAPILDI — YENİ GÜNDE TEKRAR AÇILIR"},
	"raid.launch": {"en": "LAUNCH RAID", "tr": "YAĞMAYA ÇIK"},
	"raid.locked_day": {"en": "UNLOCKS DAY %d", "tr": "GÜN %d AÇILIR"},
	"raid.risk.low": {"en": "LOW RISK", "tr": "DÜŞÜK RİSK"},
	"raid.risk.medium": {"en": "MEDIUM RISK", "tr": "ORTA RİSK"},
	"raid.risk.high": {"en": "HIGH RISK", "tr": "YÜKSEK RİSK"},
	"raid.zone.market.name": {"en": "Abandoned Market", "tr": "Terk Edilmiş Market"},
	"raid.zone.market.desc": {"en": "Ruined corner store & parking lot. Light walker patrols, steady scrap, ammo & medkits.", "tr": "Yıkık köşe marketi ve otopark. Az sayıda yürüyen zombi; hurda, cephane ve ilk yardım."},
	"raid.zone.police.name": {"en": "Police Precinct", "tr": "Polis Karakolu"},
	"raid.zone.police.desc": {"en": "Breached precinct yard & armory bays. Mixed patrols guarding heavy ammo, traps & high scrap.", "tr": "Delinmiş karakol avlusu ve silah garajı. Karma devriyeler; bol cephane, tuzak ve yüksek hurda."},
	"raid.zone.convoy.name": {"en": "Military Convoy", "tr": "Askeri Konvoy"},
	"raid.zone.convoy.desc": {"en": "Ambushed highway blockade. Brutes & spitters protect massive scrap caches and military traps.", "tr": "Pusu yemiş otoyol barikatı. Devler ve asit tükürenler; dev hurda yığını ve askeri tuzaklar."},
	"raid.hud.sunset": {"en": "SUNSET", "tr": "GÜN BATIMI"},
	"raid.hud.horde_alert": {"en": "SUNSET HORDE! EXTRACT NOW!", "tr": "GÜN BATTI! HEMEN ÇIKIŞA KOŞ!"},
	"raid.hud.extract_zone": {"en": "EXTRACT ZONE", "tr": "ÇIKIŞ BÖLGESİ"},
	"raid.hud.extracting": {"en": "EXTRACTING... %d%%", "tr": "ÇIKIŞ YAPILIYOR... %d%%"},
	"raid.hud.search_hint": {"en": "HOLD [E] TO SEARCH", "tr": "ARAŞTIRMAK İÇİN [E] BASILI TUT"},
	"raid.hud.searching": {"en": "SEARCHING...", "tr": "ARANIYOR..."},
	"raid.hud.controls": {"en": "WASD MOVE · SHIFT SPRINT · LMB SHOOT · E SEARCH · 1/2/Q WEAPON · R RELOAD", "tr": "WASD HAREKET · SHIFT KOŞ · SOL TIK ATEŞ · E ARA · 1/2/Q SİLAH · R ŞARJÖR"},
	"raid.hud.hp": {"en": "HEALTH", "tr": "CAN"},
	"raid.hud.stamina": {"en": "STAMINA", "tr": "ENERJİ"},
	"raid.hud.containers": {"en": "LOOT %d / %d", "tr": "GANİMET %d / %d"},
	"raid.hud.ammo_lbl": {"en": "Ammo", "tr": "Cephane"},
	"raid.hud.traps_lbl": {"en": "Traps", "tr": "Tuzak"},
	"raid.card.patrols": {"en": "Zombie Patrols", "tr": "Devriye Zombi"},
	"raid.card.containers": {"en": "Loot Spots", "tr": "Ganimet Noktası"},
	"raid.pickup.scrap": {"en": "+%d SCRAP", "tr": "+%d HURDA"},
	"raid.pickup.ammo": {"en": "+%d AMMO", "tr": "+%d CEPHANE"},
	"raid.pickup.repair": {"en": "+%d WALL PARTS", "tr": "+%d BARİKAT PARÇASI"},
	"raid.pickup.mine": {"en": "+1 LANDMINE", "tr": "+1 KARA MAYINI"},
	"raid.pickup.spikes": {"en": "+1 SPIKE STRIP", "tr": "+1 ÇİVİLİ ŞERİT"},
	"raid.pickup.medkit": {"en": "+%d HP", "tr": "+%d CAN"},
	"raid.summary.extracted": {"en": "EXTRACTION SUCCESSFUL", "tr": "ÇIKIŞ BAŞARILI"},
	"raid.summary.downed": {"en": "OVERWHELMED — RETREATED", "tr": "AĞIR YARALANDIN — GERİ ÇEKİLDİN"},
	"raid.summary.extracted_sub": {"en": "100% of backpack haul safely hauled back to camp.", "tr": "Çantadaki tüm ganimet güvenle kampa taşındı."},
	"raid.summary.downed_sub": {"en": "Barely escaped alive — recovered 40% emergency pocket scrap.", "tr": "Son anda kaçtın — yalnızca acil cep hurdasının %40'ı kurtarıldı."},
	"raid.summary.containers": {"en": "Containers Looted", "tr": "Yağmalanan Sandık"},
	"raid.summary.zombies": {"en": "Hostiles Cleared", "tr": "Temizlenen Zombi"},
	"raid.summary.scrap": {"en": "Scrap Secured", "tr": "Kazanılan Hurda"},
	"raid.summary.bonus": {"en": "Sweep Bonus (+20%)", "tr": "Tam Temizlik Bonusu (+%20)"},
	"raid.summary.ammo": {"en": "Ammo Recovered", "tr": "Toplanan Cephane"},
	"raid.summary.repair": {"en": "Barricade Parts", "tr": "Barikat Tamiri"},
	"raid.summary.traps": {"en": "Field Traps Found", "tr": "Bulunan Tuzaklar"},
	# Tutorial / Onboarding System (What / Why / How)
	"tut.guide_btn": {"en": "Guide", "tr": "Rehber"},
	"tut.skip": {"en": "SKIP", "tr": "ATLA"},
	"tut.next": {"en": "NEXT", "tr": "İLERİ"},
	"tut.got_it": {"en": "GOT IT — START!", "tr": "ANLADIM — BAŞLA!"},
	"tut.what": {"en": "WHAT", "tr": "NE?"},
	"tut.why": {"en": "WHY", "tr": "NEDEN?"},
	"tut.how": {"en": "HOW", "tr": "NASIL?"},
	"tut.step_fmt": {"en": "BRIEFING %d / %d", "tr": "BRİFİNG %d / %d"},
	"tut.camp.1.title": {"en": "HOLD THE BARRICADE FOR 15 NIGHTS", "tr": "BARİKATI 15 GECE SAVUN"},
	"tut.camp.1.what": {"en": "Each night zombie hordes storm your fence; during daytime you prepare in this camp.", "tr": "Her gece zombi sürüleri barikatına saldırır; gündüzleri ise bu kampta hazırlanırsın."},
	"tut.camp.1.why": {"en": "If barricade HP hits 0 the shelter falls. Without scavenging and upgrading, later waves & bosses will overwhelm you.", "tr": "Barikat canı 0'a inerse sığınak düşer. Hurda toplayıp güçlenmeden ileri dalgalar ve Boss'lar durdurulamaz."},
	"tut.camp.1.how": {"en": "Click buildings directly on the camp map to prepare, then press START NIGHT at the bottom when ready.", "tr": "Kamp haritasındaki binalara doğrudan tıklayarak hazırlan, hazır olunca alttaki GECEYİ BAŞLAT butonuna bas."},
	"tut.camp.2.title": {"en": "DAYTIME SCAVENGE RAID (SUPPLY TENT)", "tr": "GÜNDÜZ YAĞMA BASKINI (İKMAL ÇADIRI)"},
	"tut.camp.2.what": {"en": "A playable extraction mission once per day in ruined maps (Market, Police Precinct, Military Convoy).", "tr": "Günde 1 kez yıkık haritalara (Market, Polis Karakolu, Askeri Konvoy) çıkılan oynanabilir yağma görevi."},
	"tut.camp.2.why": {"en": "Fastest way to earn free scrap, extra ammo, barricade repair parts, and field traps before nightfall.", "tr": "Gece öncesi bedava hurda, ekstra cephane, barikat tamir parçası ve kara mayını toplamanın en verimli yoludur."},
	"tut.camp.2.how": {"en": "Click the white SUPPLY RUN tent on the left, pick a zone, loot crates with [E], and return to the green Extract Zone before sunset.", "tr": "Soldaki beyaz İKMAL ÇADIRI'na tıkla, bölge seç, [E] ile sandıkları ara ve gün batmadan yeşil Çıkış Bölgesi'ne dön."},
	"tut.camp.3.title": {"en": "WEAPONS & ATTACHMENTS (CRAFT TENT)", "tr": "SİLAHLAR VE EKLENTİLER (ÜRETİM ÇADIRI)"},
	"tut.camp.3.what": {"en": "8 distinct firearms (Shotgun, SMG, Sniper, Flamethrower, RPG...) and weapon-specific visual attachments.", "tr": "8 farklı silah (Pompalı, SMG, Keskin Nişancı, Alev Makinesi, RPG...) ve silaha özel görünür eklentiler."},
	"tut.camp.3.why": {"en": "Your starter pistol won't hold later hordes. Attachments physically mount on your gun — e.g. Laser adds a live aiming beam and Red Dot boosts headshots.", "tr": "Başlangıç tabancası ileri gecelerde yetersiz kalır. Eklentiler silaha gerçekten takılır; Lazer canlı kırmızı nişan çizgisi, Red Dot kafa vuruşu verir."},
	"tut.camp.3.how": {"en": "Open the green CRAFT tent, unlock/level weapons, mount attachments, and assign two guns to SLOT 1 & SLOT 2.", "tr": "Yeşil ÜRETİM çadırını aç, silah ve eklenti al, iki silahı YUVA 1 ve YUVA 2'ye yerleştir."},
	"tut.camp.4.title": {"en": "UPGRADE TREE & TURRETS (GENERATOR)", "tr": "YETENEK AĞACI VE TARETLER (JENERATÖR)"},
	"tut.camp.4.what": {"en": "A 19-node skill tree unlocking damage, crits, chain lightning, explosive rounds, squadmates (Dax & Mia), and automated heavy turrets.", "tr": "Hasar, kritik, elektrik/patlayıcı mermi, ekip arkadaşları (Dax & Mia) ve otomatik taretleri açan 19 düğümlü ağaç."},
	"tut.camp.4.why": {"en": "Permanent power multipliers that transform your defense. You can experiment freely because REFUND ALL returns 100% of spent scrap.", "tr": "Savunmayı katlayan kalıcı güçlendirmeler verir. TÜMÜNÜ İADE tüm hurdanı %100 geri verdiği için dizilimini korkmadan deneyebilirsin."},
	"tut.camp.4.how": {"en": "Click the GENERATOR to invest scrap along connected branches (unlock Turret Radar & Twin Turret on the right column!).", "tr": "JENERATÖR'e tıkla ve bağlı dalları aç (sağ sütundan Otomatik Taret, Taret Radarı ve İkinci Taret açılır!)."},
	"tut.camp.5.title": {"en": "SQUAD, BARRICADE & FIELD TRAPS", "tr": "EKİP, BARİKAT VE SAHA TUZAKLARI"},
	"tut.camp.5.what": {"en": "The RV manages Dax & Mia's weapons & target priority; top-left fortifies your wall; bottom-right deploys Landmines & Spike Strips.", "tr": "RV'den Dax ve Mia'nın silahını ve hedef önceliğini ayarlarsın; sol üstten barikatı güçlendirir, sağ alttan Mayın ve Çivili Şerit alırsın."},
	"tut.camp.5.why": {"en": "Steel/Barbed/Shock walls reflect damage & stun attackers, while mines and squadmates thin crowds automatically.", "tr": "Çelik/Dikenli Tel/Şok barikatları vuran zombiye hasar verip sersemletir; tuzaklar ve ekip kalabalığı otomatik eritir."},
	"tut.camp.5.how": {"en": "Check the RV once Dax/Mia join, claim completed rewards in ACHIEVEMENTS at top-right, and deploy traps before big nights.", "tr": "Dax/Mia katılınca RV'den silahlarını seç, sağ üstteki BAŞARIMLAR'dan ödüllerini tek tek topla ve zor gecelerden önce tuzak kur."},
	"tut.battle.title": {"en": "NIGHT DEFENSE — COMBAT BRIEFING", "tr": "GECE SAVUNMASI — SAVAŞ BRİFİNGİ"},
	"tut.battle.what": {"en": "Hold the barricade against 3 escalating zombie waves. Shoot parachuting golden Supply Crates for instant scrap, ammo, or wall repair.", "tr": "Barikatı 3 dalga boyunca koru. Paraşütle inen altın İkmal Sandıkları'nı vurarak anında hurda, cephane veya barikat tamiri kazan."},
	"tut.battle.why": {"en": "Aiming at zombie heads triggers critical Headshots and builds a Scrap Combo multiplier. Keep zombies off the fence — if HP hits 0, the night fails.", "tr": "Zombilerin kafasına nişan almak kritik Kafa Vuruşu ve Hurda Kombo çarpanı kazandırır. Barikat yıkılırsa geceyi kaybedersin."},
	"tut.battle.how": {"en": "[W/S] Move along barricade · [LMB] Aim & Fire · [1/2/Q/Wheel] Switch Weapon · [R] Reload · [SPACE] Melee Shove · [TAB] Auto-Aim.", "tr": "[W/S] Barikatta hareket · [SOL TIK] Nişan & Ateş · [1/2/Q/Tekerlek] Silah değiştir · [R] Şarjör · [BOŞLUK] İtme · [TAB] Otomatik Nişan."},
	"tut.battle.task1": {"en": "Move with [W / S] behind the barricade", "tr": "[W / S] ile barikat arkasında hareket et"},
	"tut.battle.task2": {"en": "Shoot a zombie with Left Click (aim for the head!)", "tr": "Sol Tık ile zombi vur (kafaya nişan al!)"},
	"tut.battle.task3": {"en": "Reload with [R] or toggle Auto-Aim with [TAB]", "tr": "[R] ile şarjör doldur veya [TAB] Otomatik Nişan dene"},
	"tut.battle.done": {"en": "TRAINING COMPLETE — HOLD THE LINE!", "tr": "EĞİTİM TAMAMLANDI — HATTI TUT!"},
	"tut.raid.title": {"en": "SCAVENGE RAID — EXTRACTION RULES", "tr": "GÜNDÜZ YAĞMASI — ÇIKIŞ KURALLARI"},
	"tut.raid.what": {"en": "Explore the ruined zone, search glowing crates/medboxes/ammo cases, and haul supplies back before sunset.", "tr": "Yıkık bölgeyi gez, parlayan sandıkları, ecza kutularını ve mühimmat kasalarını yağmalayıp gün batmadan dön."},
	"tut.raid.why": {"en": "Extracting alive secures 100% of your backpack (+20% bonus for looting 60%+ crates). Getting downed drops heavy loot — you only keep 40% pocket scrap. Gunfire alerts nearby zombies!", "tr": "Sağ çıkarsan ganimetin %100'ü (+%60 sandık açarsan +%20 bonus) kampa geçer. Bayılırsan ağır ganimet gider, yalnızca %40 cep hurdası kurtulur. Silah sesi yakındaki zombileri uyandırır!"},
	"tut.raid.how": {"en": "[WASD] Move · [SHIFT] Sprint · [LMB] Shoot · Hold [E] next to a container until the bottom bar fills · Stand in the green EXTRACT ZONE to leave.", "tr": "[WASD] Yürü · [SHIFT] Koş · [SOL TIK] Ateş · Sandık yanında alttaki bar dolana kadar [E] basılı tut · Yeşil ÇIKIŞ BÖLGESİ'nde bekleyip dön."},
	"tut.raid.task1": {"en": "Move around with [WASD] (hold [SHIFT] to sprint)", "tr": "[WASD] ile hareket et ([SHIFT] ile koş)"},
	"tut.raid.task2": {"en": "Approach a glowing crate and HOLD [E] to search", "tr": "Parlayan sandığa yaklaş ve [E] BASILI TUT"},
	"tut.raid.task3": {"en": "Return to the green EXTRACT ZONE before sunset", "tr": "Gün batmadan yeşil ÇIKIŞ BÖLGESİ'ne dön"},
	"raid.hud.searching_pct": {"en": "SEARCHING... %d%%", "tr": "ARAŞTIRILIYOR... %d%%"},
	# Night Events & Elite Threats
	"event.blood_moon.name": {"en": "BLOOD MOON", "tr": "KANLI AY"},
	"event.blood_moon.desc": {"en": "+32% speed, +35% horde size, +25% scrap", "tr": "+%32 hız, +%35 sürü boyutu, +%25 hurda"},
	"event.runner_rush.name": {"en": "RUNNER STAMPEDE", "tr": "KOŞUCU BASKINI"},
	"event.runner_rush.desc": {"en": "Swarm of fast runners, rapid spawns, +15% scrap", "tr": "Hızlı koşucu sürüsü, sık doğuş, +%15 hurda"},
	"event.armored_push.name": {"en": "ARMORED PUSH", "tr": "ZIRHLI DALGA"},
	"event.armored_push.desc": {"en": "Heavy Brutes & Bloaters, +32% zombie HP, +20% scrap", "tr": "Ağır Dev ve Şişkin dalgası, +%32 zombi canı, +%20 hurda"},
	"event.dense_fog.name": {"en": "DENSE FOG", "tr": "YOĞUN SİS"},
	"event.dense_fog.desc": {"en": "Heavy mist, high Elite chance, +25% scrap", "tr": "Kalın sis, yüksek Elit zombi şansı, +%25 hurda"},
	"event.warning_prefix": {"en": "TONIGHT'S EVENT", "tr": "BU GECEKİ OLAY"},
	"zombie.elite_tag": {"en": "ELITE", "tr": "ELİT"},
	# Paket 2: Squad Roles & Raid Blueprints / Rescues
	"squad.role.label": {"en": "ROLE", "tr": "ROL"},
	"squad.passive.label": {"en": "COMBAT PASSIVE", "tr": "SAVAŞ PASİFİ"},
	"squad.role.rex": {"en": "COMMANDER", "tr": "KOMUTAN"},
	"squad.passive.rex": {"en": "Manual Headshots · Grenades [G] · Molotovs [F]", "tr": "Kafa Vuruşu · El Bombası [G] · Molotof [F]"},
	"squad.role.dax": {"en": "FIELD ENGINEER", "tr": "SAHA MÜHENDİSİ"},
	"squad.passive.dax": {"en": "+14 Barricade Weld / 6.5s · +45% Knockback", "tr": "6.5 sn'de +14 Barikat Onarımı · +%45 Geri İtme"},
	"squad.role.mia": {"en": "ELITE MARKSMAN", "tr": "ÖZEL NİŞANCI"},
	"squad.passive.mia": {"en": "45% Armor Pierce · +35% vs Spitter/Elite/Boss", "tr": "%45 Zırh Delme · Spitter/Elit/Boss +%35 Hasar"},
	"squad.dax.repair_pop": {"en": "DAX +%d WELD", "tr": "DAX +%d ONARIM"},
	"squad.recruit_hint_raid": {"en": "UPGRADE TREE OR RESCUE IN RAID", "tr": "YÜKSELTME AĞACI VEYA BASKINDA KURTAR"},
	"raid.tag.blueprint": {"en": "BLUEPRINT", "tr": "ŞEMA -%35"},
	"raid.pickup.blueprint": {"en": "BLUEPRINT: %s (-35%%)!", "tr": "ŞEMA BULUNDU: %s (-%%35)!"},
	"raid.pickup.rescue": {"en": "RESCUED %s! EXTRACT NOW!", "tr": "%s KURTARILDI! ÇIKIŞA DÖN!"},
	"raid.pickup.grenade": {"en": "+1 FRAG GRENADE", "tr": "+1 EL BOMBASI"},
	"raid.pickup.molotov": {"en": "+1 MOLOTOV", "tr": "+1 MOLOTOF"},
	"raid.summary.throwables": {"en": "Throwables Secured", "tr": "Alınan Patlayıcı"},
	"raid.summary.blueprint": {"en": "Weapon Blueprint", "tr": "Silah Şeması"},
	"raid.summary.rescued": {"en": "Survivor Rescued", "tr": "Kurtarılan Ekip Üyesi"},
	# Paket 3: Boss Phase 2 & 15-Day Radio Story
	"boss.hud.phase1": {"en": "PHASE 1", "tr": "FAZ 1"},
	"boss.hud.phase2": {"en": "PHASE 2 · ENRAGED!", "tr": "FAZ 2 · ÖFKELİ!"},
	"boss.phase2.title": {"en": "BOSS ENRAGED — PHASE 2!", "tr": "BOSS ÖFKELENDİ — FAZ 2!"},
	"boss.phase2.sub": {"en": "SPEED +28% · SPECIAL ATTACKS UNLEASHED", "tr": "HIZ +%28 · ÖZEL SALDIRILAR BAŞLADI"},
	"boss.phase2.pop": {"en": "ENRAGED!", "tr": "ÖFKELENDİ!"},
	"boss.special.slam": {"en": "GROUND SLAM + RUNNERS!", "tr": "ŞOK DALGASI + KOŞUCULAR!"},
	"boss.special.acid": {"en": "ACID RAIN BARRAGE!", "tr": "ASİT YAĞMURU!"},
	"radio.sender.watch": {"en": "NORTH TOWER RADIO", "tr": "KUZEY KULE TELSİZİ"},
	"radio.sender.alert": {"en": "PRIORITY ALERT", "tr": "ACİL TELSİZ UYARISI"},
	"radio.sender.evac": {"en": "EVAC CHOPPER ECHO-7", "tr": "TAHLİYE HELİKOPTERİ ECHO-7"},
	"radio.sender.endless": {"en": "OPEN FREQUENCY", "tr": "AÇIK FREKANS"},
	"radio.countdown_days": {"en": "EVAC IN %d DAYS", "tr": "TAHLİYEYE %d GÜN"},
	"radio.countdown_final": {"en": "FINAL NIGHT — HOLD UNTIL DAWN!", "tr": "SON GECE — ŞAFAĞA KADAR DAYAN!"},
	"radio.countdown_endless": {"en": "ENDLESS DEFENSE MODE", "tr": "SONSUZ SAVUNMA MODU"},
	"radio.day.1": {"en": "Echo-7 confirms evac corridor opens at dawn after Night 15. Fortify the fence and scavenge by day.", "tr": "Echo-7 onayladı: tahliye helikopteri 15. gece şafakta inecek. Çiti güçlendir ve gündüz yağmaya çık."},
	"radio.day.2": {"en": "Scouts spotted faster infected moving down the road. Craft a Pump Shotgun or stock grenades.", "tr": "Gözcüler yolda daha hızlı koşucular gördü. Pompalı tüfek üret veya el bombası stokla."},
	"radio.day.3": {"en": "Heavy seismic tremors near the perimeter — a Gate Boss is leading tonight's horde!", "tr": "Çevrede ağır sarsıntı — bu geceki sürünün başında dev bir Kapı Patronu var!"},
	"radio.day.4": {"en": "Blood Moon rising over the valley. Expect frenzied speed; save red fuel barrels for big clusters.", "tr": "Vadi üstünde Kanlı Ay yükseliyor. Hızlı saldırıya hazır ol; kırmızı varilleri kalabalığa sakla."},
	"radio.day.5": {"en": "Camp perimeter is cracking under runner waves. Survive tonight and we fall back to the Highway.", "tr": "Kamp çevresi koşucu dalgalarıyla zorlanıyor. Bu geceyi atlat, yarın Otoyol hattına çekiliyoruz."},
	"radio.day.6": {"en": "Highway barricade online. Bio-scanner detects an Acid Titan — watch for Phase 2 acid barrages!", "tr": "Otoyol barikatı kuruldu. Biyo-tarayıcı Asit Titanı tespit etti — Faz 2 asit yağmuruna dikkat!"},
	"radio.day.7": {"en": "Armored Brutes spotted on the overpass. Armor-piercing Sniper shots and Mia's passive shred them.", "tr": "Viyadükte zırhlı Devler ilerliyor. Keskin Nişancı ve Mia'nın zırh delici atışları onları eritir."},
	"radio.day.8": {"en": "Dense fog rolling in — Elite infected are slipping through the mist. Use Molotovs to light chokepoints.", "tr": "Yoğun sis çöktü — Elit zombiler sisin içinden sızıyor. Molotofla geçiş yollarını yak."},
	"radio.day.9": {"en": "Another Gate Boss breaching the highway! Hold the line and prepare to push into the City Gate.", "tr": "Otoyola yeni bir Kapı Patronu yaklaşıyor! Hattı tut, ardından Şehir Kapısı'na geçiyoruz."},
	"radio.day.10": {"en": "Convoy road cleared — six nights left until Echo-7 extraction. Scavenge the Military Convoy for blueprints.", "tr": "Konvoy yolu açıldı — Echo-7 tahliyesine 5 gece kaldı. Şema için Askeri Konvoy'u yağmala."},
	"radio.day.11": {"en": "Ruined City Gate secured. Dense urban hordes ahead — Twin Turrets and Shock Gate will save ammo.", "tr": "Yıkık Şehir Kapısı tutuldu. Şehir sürüsü yoğun — İkinci Taret ve Şok Kapısı cephane kurtarır."},
	"radio.day.12": {"en": "Acid Titan alpha approaching the city gate under cover of Blood Moon. Focus fire at 50% HP!", "tr": "Kanlı Ay altında alfa Asit Titanı şehir kapısına ilerliyor. Canı %50'ye inince tüm ateşi odakla!"},
	"radio.day.13": {"en": "Echo-7 is fueling at the northern carrier. Only three nights left — spend every scrap wisely.", "tr": "Echo-7 kuzey üssünde yakıt alıyor. Sadece 3 gece kaldı — elindeki her hurdayı akıllı harca."},
	"radio.day.14": {"en": "Evac chopper inbound tomorrow at dawn. Armored elites are throwing everything at our barricade.", "tr": "Tahliye helikopteri yarın şafakta iniyor. Zırhlı elitler son güçleriyle barikata yükleniyor."},
	"radio.day.15": {"en": "ECHO-7 ON FINAL APPROACH! Survive tonight's Boss assault and we get everyone out alive!", "tr": "ECHO-7 SON YAKLAŞMADA! Bu geceki son Boss saldırısını atlat, herkesi sağ çıkarıyoruz!"},
	"radio.day.endless": {"en": "You chose to stay and hold the safe zone. Every night grows deadlier — how long can your line stand?", "tr": "Güvenli bölgeyi tutmaya devam ediyorsun. Her gece daha ölümcül — hattın ne kadar dayanacak?"},
	# Paket 4: Tactical Zombies (Shielder & Howler), Raid Belt
	"tactical.raid_belt": {"en": "TACTICAL GEAR  [G] / [F]", "tr": "TAKTİK EKİPMAN  [G] / [F]"},
	"zombie.shield_pop": {"en": "SHIELD!", "tr": "KALKAN!"},
	"zombie.howl_pop": {"en": "HOWL! HORDE ENRAGED!", "tr": "ÇIĞLIK! SÜRÜ HIZLANDI!"},
	"zombie.shielder.name": {"en": "Riot Shielder", "tr": "Kalkanlı Zombi"},
	"zombie.shielder.subtitle": {"en": "BALLISTIC FRONTLINE", "tr": "BALİSTİK ÖN HAT"},
	"zombie.shielder.role": {"en": "Armored Vanguard", "tr": "Zırhlı Öncü"},
	"zombie.shielder.hp_label": {"en": "High + 78% Front Shield", "tr": "Yüksek + %78 Ön Kalkan"},
	"zombie.shielder.speed_label": {"en": "Slow March", "tr": "Ağır Yürüyüş"},
	"zombie.shielder.threat": {"en": "High", "tr": "Yüksek"},
	"zombie.shielder.ability": {"en": "Ballistic shield deflects 78% of body bullets.", "tr": "Balistik kalkan gövde mermilerinin %78'ini sektirir."},
	"zombie.shielder.tip": {"en": "Aim for the exposed head, use armor-piercing Sniper/Mia, or blast it with Grenades [G] and Molotovs [F].", "tr": "Kafasına nişan al, zırh delici Keskin Nişancı/Mia kullan veya El Bombası [G] / Molotof [F] ile patlat."},
	"zombie.howler.name": {"en": "Horde Howler", "tr": "Çığırtkan"},
	"zombie.howler.subtitle": {"en": "FRENZY CATALYST", "tr": "SÜRÜ HIZLANDIRICI"},
	"zombie.howler.role": {"en": "Backline Buffer", "tr": "Arka Hat Destekçisi"},
	"zombie.howler.hp_label": {"en": "Medium", "tr": "Orta"},
	"zombie.howler.speed_label": {"en": "Fast", "tr": "Hızlı"},
	"zombie.howler.threat": {"en": "Critical Priority", "tr": "Kritik Öncelik"},
	"zombie.howler.ability": {"en": "Stops behind the horde and shrieks, boosting nearby zombies' speed by +38%.", "tr": "Sürünün gerisinde durup çığlık atar, yakındaki tüm zombileri +%38 hızlandırır."},
	"zombie.howler.tip": {"en": "Snipe it immediately before it supercharges Brutes and Runners!", "tr": "Devleri ve Koşucuları hızlandırmadan önce ilk hedef olarak kes!"},
	# Morning Camp Dilemmas & Hall of Fame Records
	"dilemma.header": {"en": "MORNING CAMP DILEMMA  ·  DAY %d", "tr": "SABAH KAMP İKİLEMİ  ·  GÜN %d"},
	"dilemma.continue": {"en": "CONTINUE TO CAMP", "tr": "KAMPA DEVAM ET"},
	"dilemma.eff.crates_plus": {"en": "+%d Extra Night Crates", "tr": "+%d Ekstra Gece Sandığı"},
	"dilemma.eff.horde": {"en": "Tonight's Horde %s", "tr": "Bu Gece Sürü %s"},
	"dilemma.eff.scrap_mult": {"en": "Tonight's Scrap %s", "tr": "Bu Gece Hurda %s"},
	"dilemma.eff.blueprint": {"en": "Weapon Blueprint (-35%)", "tr": "Silah Şeması (-%35)"},
	"records.title": {"en": "HALL OF FAME  ·  ALL-TIME RECORDS", "tr": "ŞEREF TABLOSU  ·  EN İYİ REKORLAR"},
	"records.summary": {"en": "Best Day: %d  ·  Kills: %d  ·  Best Combo: %dx  ·  Evacuations: %d", "tr": "En İyi Gün: %d  ·  Öldürme: %d  ·  En İyi Kombo: %dx  ·  Tahliye: %d"},
	"victory.evac_banner": {"en": "ECHO-7 CHOPPER EVACUATION COMPLETE!", "tr": "ECHO-7 HELİKOPTER TAHLİYESİ BAŞARILI!"},
}


func _ready() -> void:
	load_language()


func set_language(lang: String) -> void:
	var normalized: String = _normalize(lang)
	if normalized == language:
		save_language()
		return
	language = normalized
	save_language()
	language_changed.emit(language)


func t(key: String, args: Array = []) -> String:
	var text: String = key
	var entry: Variant = STRINGS.get(key, null)
	if entry is Dictionary:
		var table: Dictionary = entry
		var candidate: Variant = table.get(language, null)
		if candidate is String and not (candidate as String).is_empty():
			text = String(candidate)
		else:
			var fallback: Variant = table.get(DEFAULT_LANGUAGE, null)
			text = String(fallback) if fallback is String else key
	if args.is_empty():
		return text
	return _format_safe(text, args)


func has_key(key: String) -> bool:
	return STRINGS.has(key)


func get_language() -> String:
	return language


func load_language() -> void:
	var data: Dictionary = _read_settings()
	var stored: Variant = data.get("language", null)
	var resolved: String = _normalize(String(stored)) if stored is String else DEFAULT_LANGUAGE
	if resolved == language:
		return
	language = resolved
	language_changed.emit(language)


func save_language() -> void:
	# Merge into settings.json so AudioManager's volume keys survive untouched.
	var data: Dictionary = _read_settings()
	data["language"] = language
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Loc: cannot write %s" % SETTINGS_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func _read_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return (parsed as Dictionary).duplicate(true)
	return {}


func _normalize(lang: String) -> String:
	var lowered: String = lang.strip_edges().to_lower()
	if lowered.begins_with("tr"):
		return "tr"
	return DEFAULT_LANGUAGE


func _format_safe(text: String, args: Array) -> String:
	var specs: Array = _find_specifiers(text)
	if specs.is_empty() or specs.size() != args.size():
		return text
	var converted: Array = []
	for index in specs.size():
		var spec: String = String(specs[index])
		var kind: String = spec.substr(spec.length() - 1, 1)
		var value: Variant = args[index]
		match kind:
			"d", "i", "x", "X", "o", "c":
				converted.append(int(value))
			"f":
				converted.append(float(value))
			_:
				converted.append(str(value))
	return text % converted


func _find_specifiers(text: String) -> Array:
	var specs: Array = []
	var index: int = 0
	var total: int = text.length()
	while index < total:
		if text.unicode_at(index) != 37:  # '%'
			index += 1
			continue
		index += 1
		if index >= total:
			break
		if text.unicode_at(index) == 37:  # literal '%%'
			index += 1
			continue
		var start: int = index - 1
		while index < total and _is_flag_char(text.unicode_at(index)):
			index += 1
		while index < total and _is_digit_char(text.unicode_at(index)):
			index += 1
		if index < total and text.unicode_at(index) == 46:  # '.'
			index += 1
			while index < total and _is_digit_char(text.unicode_at(index)):
				index += 1
		if index >= total:
			break
		var conversion: String = text.substr(index, 1)
		index += 1
		if "sdifxXoc".contains(conversion):
			specs.append(text.substr(start, index - start))
	return specs


func _is_flag_char(code: int) -> bool:
	return code == 45 or code == 43 or code == 32 or code == 48 or code == 35


func _is_digit_char(code: int) -> bool:
	return code >= 48 and code <= 57
