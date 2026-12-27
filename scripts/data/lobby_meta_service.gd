class_name LobbyMetaService
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")

const CHAPTER_MILESTONES := [
	{"id": "ms_ch1", "chapter": 1, "stage_req": 2, "title": "Phá Giải Chương I • Bỉ Ngạn Lâm", "gold": 250, "gems": 80, "tickets": 1, "stones": 6},
	{"id": "ms_ch2", "chapter": 2, "stage_req": 3, "title": "Phá Giải Chương II • Tàn Kiếm Đài", "gold": 400, "gems": 120, "tickets": 1, "stones": 8},
	{"id": "ms_ch3", "chapter": 3, "stage_req": 6, "title": "Phá Giải Chương III • Cổ Ấn Mộ", "gold": 600, "gems": 180, "tickets": 2, "stones": 12},
	{"id": "ms_ch4", "chapter": 4, "stage_req": 11, "title": "Phá Giải Chương IV • Huyết Nguyệt Đỉnh", "gold": 900, "gems": 260, "tickets": 3, "stones": 16},
]

const STAMINA_REGEN_SEC: int = 300
const STAMINA_REFILL_GEM_COST: int = 20
const MAX_STARS: int = 5
const UNLOCK_SHARD_COST: int = 15
const STAR_SHARD_COSTS := [10, 20, 35, 50]

const TITLES := [
	"Kẻ Mang Ấn",
	"Thợ Săn Ngục Tối",
	"Kiếm Thánh Sảnh Cổ",
	"Bậc Thầy Triệu Hồi",
]

const MAILS := [
	{
		"id": "mail_welcome",
		"title": "Quà Chào Mừng Tân Thủ",
		"desc": "Chào mừng đến Sảnh Thánh Đường! Nhận quà khởi đầu.",
		"gold": 250, "gems": 100, "tickets": 1, "charms": 0,
	},
	{
		"id": "mail_launch",
		"title": "Quà Ra Mắt Glyphcast",
		"desc": "Tri ân người chơi trải nghiệm hệ thống Sảnh Mới.",
		"gold": 200, "gems": 150, "tickets": 2, "charms": 1,
	},
	{
		"id": "mail_comp",
		"title": "Đền Bù Bảo Trì Sảnh",
		"desc": "Cảm ơn bạn đã kiên nhẫn chờ nâng cấp Đài Triệu Hồi.",
		"gold": 150, "gems": 80, "tickets": 0, "charms": 1,
	},
]

const CHECKIN_REWARDS := [
	{"day": 1, "label": "100 V", "gold": 100, "gems": 0, "tickets": 0, "charms": 0},
	{"day": 2, "label": "50 KC", "gold": 0, "gems": 50, "tickets": 0, "charms": 0},
	{"day": 3, "label": "1 Vé", "gold": 0, "gems": 0, "tickets": 1, "charms": 0},
	{"day": 4, "label": "250 V", "gold": 250, "gems": 0, "tickets": 0, "charms": 0},
	{"day": 5, "label": "100 KC", "gold": 0, "gems": 100, "tickets": 0, "charms": 0},
	{"day": 6, "label": "2 Bùa", "gold": 0, "gems": 0, "tickets": 0, "charms": 2},
	{"day": 7, "label": "200KC+2Vé", "gold": 0, "gems": 200, "tickets": 2, "charms": 0},
]

const GIFTCODES := {
	"GLYPH2026": {"gold": 500, "gems": 200, "tickets": 2, "label": "+500V, +200KC, +2 Vé"},
	"SANCTUARY": {"gold": 300, "gems": 120, "tickets": 1, "label": "+300V, +120KC, +1 Vé"},
	"HEROTEST": {"gold": 200, "gems": 100, "tickets": 3, "label": "+200V, +100KC, +3 Vé"},
}


static func get_gems() -> int:
	return maxi(0, int(SaveManager.data.get("gems", 350)))


static func add_gems(delta: int) -> void:
	SaveManager.data["gems"] = maxi(0, get_gems() + delta)
	SaveManager.save_now()


static func get_tickets() -> int:
	return maxi(0, int(SaveManager.data.get("summon_tickets", 2)))


static func add_tickets(delta: int) -> void:
	SaveManager.data["summon_tickets"] = maxi(0, get_tickets() + delta)
	SaveManager.save_now()


static func get_stamina_max() -> int:
	return maxi(1, int(SaveManager.data.get("stamina_max", 10)))


static func get_stamina() -> int:
	var smax: int = get_stamina_max()
	var cur: int = clampi(int(SaveManager.data.get("stamina", smax)), 0, smax)
	var last_ts: int = maxi(0, int(SaveManager.data.get("stamina_last_ts", 0)))
	var now_ts: int = int(Time.get_unix_time_from_system())
	if cur < smax and last_ts > 0 and now_ts > last_ts:
		var gain: int = int((now_ts - last_ts) / STAMINA_REGEN_SEC)
		if gain > 0:
			cur = mini(smax, cur + gain)
			SaveManager.data["stamina"] = cur
			SaveManager.data["stamina_last_ts"] = now_ts if cur < smax else 0
			SaveManager.save_now()
	return cur


static func consume_stamina(cost: int = 1) -> bool:
	var cur: int = get_stamina()
	if cur < cost:
		return false
	cur -= cost
	SaveManager.data["stamina"] = cur
	if cur < get_stamina_max() and int(SaveManager.data.get("stamina_last_ts", 0)) <= 0:
		SaveManager.data["stamina_last_ts"] = int(Time.get_unix_time_from_system())
	SaveManager.save_now()
	return true


static func refill_stamina_with_gems(cost: int = STAMINA_REFILL_GEM_COST) -> bool:
	if get_gems() < cost:
		return false
	SaveManager.data["gems"] = get_gems() - cost
	SaveManager.data["stamina"] = get_stamina_max()
	SaveManager.data["stamina_last_ts"] = 0
	SaveManager.save_now()
	return true


static func add_stamina(delta: int) -> void:
	var smax: int = get_stamina_max()
	var nxt: int = clampi(get_stamina() + delta, 0, smax)
	SaveManager.data["stamina"] = nxt
	if nxt >= smax:
		SaveManager.data["stamina_last_ts"] = 0
	SaveManager.save_now()


static func get_player_title() -> String:
	return String(SaveManager.data.get("player_title", "Kẻ Mang Ấn"))


static func set_player_title(t: String) -> void:
	if TITLES.has(t):
		SaveManager.data["player_title"] = t
		SaveManager.save_now()


static func get_player_name() -> String:
	var n: String = String(SaveManager.data.get("player_name", "Lãng Khách")).strip_edges()
	return n if not n.is_empty() else "Lãng Khách"


static func set_player_name(raw: String) -> bool:
	var clean: String = raw.strip_edges().substr(0, 18)
	if clean.is_empty():
		return false
	SaveManager.data["player_name"] = clean
	SaveManager.save_now()
	return true


static func is_mail_deleted(mail_id: String) -> bool:
	return (SaveManager.data.get("deleted_mails", []) as Array).has(mail_id)


static func delete_claimed_mails() -> int:
	var del: Array = SaveManager.data.get("deleted_mails", [])
	var count: int = 0
	for m in MAILS:
		var mid: String = String(m["id"])
		if is_mail_claimed(mid) and not del.has(mid):
			del.append(mid)
			count += 1
	SaveManager.data["deleted_mails"] = del
	SaveManager.save_now()
	return count


static func is_milestone_claimed(idx: int) -> bool:
	if idx < 0 or idx >= CHAPTER_MILESTONES.size():
		return false
	var ms_id: String = String(CHAPTER_MILESTONES[idx]["id"])
	return (SaveManager.data.get("claimed_milestones", []) as Array).has(ms_id)


static func can_claim_milestone(idx: int) -> bool:
	if idx < 0 or idx >= CHAPTER_MILESTONES.size() or is_milestone_claimed(idx):
		return false
	var ms: Dictionary = CHAPTER_MILESTONES[idx]
	var mx: int = int(SaveManager.data.get("max_unlocked_stage", 1))
	var ch: Dictionary = _Chap.get_chapter_by_index(int(ms["chapter"]))
	var gid: String = String(ch.get("reward_glyph_id", ""))
	return mx >= int(ms["stage_req"]) or _Chap.is_glyph_unlocked(gid)


static func claim_milestone(idx: int) -> bool:
	if not can_claim_milestone(idx):
		return false
	var ms: Dictionary = CHAPTER_MILESTONES[idx]
	var arr: Array = SaveManager.data.get("claimed_milestones", [])
	arr.append(String(ms["id"]))
	SaveManager.data["claimed_milestones"] = arr
	_grant_bundle(int(ms["gold"]), int(ms["gems"]), int(ms["tickets"]), 0)
	_Chap.add_forge_stones(int(ms["stones"]))
	return true


static func has_unclaimed_event_reward() -> bool:
	if can_claim_checkin_today():
		return true
	for i in range(CHAPTER_MILESTONES.size()):
		if can_claim_milestone(i):
			return true
	return false


static func get_shop_bought(item_id: String) -> int:
	return maxi(0, int((SaveManager.data.get("shop_bought", {}) as Dictionary).get(item_id, 0)))


static func record_shop_bought(item_id: String) -> void:
	var sb: Dictionary = SaveManager.data.get("shop_bought", {})
	sb[item_id] = get_shop_bought(item_id) + 1
	SaveManager.data["shop_bought"] = sb
	SaveManager.save_now()


static func reset_shop_stock_with_gems(cost: int = 20) -> bool:
	if get_gems() < cost:
		return false
	SaveManager.data["gems"] = get_gems() - cost
	SaveManager.data["shop_bought"] = {}
	SaveManager.save_now()
	return true


static func get_hero_shards(hid: StringName) -> int:
	return maxi(0, int((SaveManager.data.get("hero_shards", {}) as Dictionary).get(String(hid), 0)))


static func add_hero_shards(hid: StringName, n: int) -> void:
	var d: Dictionary = SaveManager.data.get("hero_shards", {})
	d[String(hid)] = maxi(0, int(d.get(String(hid), 0)) + n)
	SaveManager.data["hero_shards"] = d
	SaveManager.save_now()


static func get_hero_stars(hid: StringName) -> int:
	return clampi(int((SaveManager.data.get("hero_stars", {}) as Dictionary).get(String(hid), 1)), 1, MAX_STARS)


static func shards_for_next_star(star: int) -> int:
	if star >= MAX_STARS:
		return 0
	return int(STAR_SHARD_COSTS[clampi(star - 1, 0, STAR_SHARD_COSTS.size() - 1)])


static func can_star_up(hid: StringName) -> bool:
	if not _Prog.is_hero_unlocked(hid):
		return get_hero_shards(hid) >= UNLOCK_SHARD_COST
	var st: int = get_hero_stars(hid)
	return st < MAX_STARS and get_hero_shards(hid) >= shards_for_next_star(st)


static func star_up_hero(hid: StringName) -> bool:
	if not can_star_up(hid):
		return false
	var shards: int = get_hero_shards(hid)
	if not _Prog.is_hero_unlocked(hid):
		add_hero_shards(hid, -UNLOCK_SHARD_COST)
		_Prog.unlock_hero_free(hid)
		return true
	var st: int = get_hero_stars(hid)
	var cost: int = shards_for_next_star(st)
	if shards < cost or st >= MAX_STARS:
		return false
	add_hero_shards(hid, -cost)
	var sd: Dictionary = SaveManager.data.get("hero_stars", {})
	sd[String(hid)] = st + 1
	SaveManager.data["hero_stars"] = sd
	SaveManager.save_now()
	return true


static func is_mail_claimed(mail_id: String) -> bool:
	return (SaveManager.data.get("claimed_mails", []) as Array).has(mail_id)


static func has_unclaimed_mail() -> bool:
	for m in MAILS:
		var mid: String = String(m["id"])
		if not is_mail_deleted(mid) and not is_mail_claimed(mid):
			return true
	return false


static func claim_mail(mail_id: String) -> bool:
	if is_mail_claimed(mail_id):
		return false
	for m in MAILS:
		if String(m["id"]) == mail_id:
			var arr: Array = SaveManager.data.get("claimed_mails", [])
			arr.append(mail_id)
			SaveManager.data["claimed_mails"] = arr
			_grant_bundle(int(m["gold"]), int(m["gems"]), int(m["tickets"]), int(m["charms"]))
			return true
	return false


static func claim_all_mails() -> int:
	var count: int = 0
	for m in MAILS:
		if claim_mail(String(m["id"])):
			count += 1
	return count


static func get_checkin_day() -> int:
	return clampi(int(SaveManager.data.get("checkin_day", 0)), 0, 7)


static func _today_str() -> String:
	return Time.get_date_string_from_system()


static func can_claim_checkin_today() -> bool:
	return get_checkin_day() < 7 and String(SaveManager.data.get("checkin_last_date", "")) != _today_str()


static func claim_checkin_today() -> bool:
	if not can_claim_checkin_today():
		return false
	var next_d: int = get_checkin_day() + 1
	var rw: Dictionary = CHECKIN_REWARDS[clampi(next_d - 1, 0, CHECKIN_REWARDS.size() - 1)]
	SaveManager.data["checkin_day"] = next_d
	SaveManager.data["checkin_last_date"] = _today_str()
	_grant_bundle(int(rw["gold"]), int(rw["gems"]), int(rw["tickets"]), int(rw["charms"]))
	return true


static func redeem_giftcode(raw: String) -> Dictionary:
	var code: String = raw.strip_edges().to_upper()
	if code.is_empty():
		return {"ok": false, "msg": "Vui lòng nhập mã quà tặng!"}
	if not GIFTCODES.has(code):
		return {"ok": false, "msg": "Mã '%s' không tồn tại!" % code}
	var used: Array = SaveManager.data.get("redeemed_codes", [])
	if used.has(code):
		return {"ok": false, "msg": "Mã '%s' đã được sử dụng!" % code}
	used.append(code)
	SaveManager.data["redeemed_codes"] = used
	var g: Dictionary = GIFTCODES[code]
	_grant_bundle(int(g["gold"]), int(g["gems"]), int(g["tickets"]), 0)
	return {"ok": true, "msg": "Nhận thành công: %s" % String(g["label"])}


static func _grant_bundle(gold_v: int, gems_v: int, tickets_v: int, charms_v: int) -> void:
	if gold_v > 0:
		GameState.add_gold(gold_v)
	if gems_v > 0:
		SaveManager.data["gems"] = get_gems() + gems_v
	if tickets_v > 0:
		SaveManager.data["summon_tickets"] = get_tickets() + tickets_v
	if charms_v > 0:
		SaveManager.data["protection_charms"] = mini(99, int(SaveManager.data.get("protection_charms", 0)) + charms_v)
	SaveManager.save_now()
