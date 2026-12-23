extends Node
## Dinheiro, série de acertos e estatísticas da noite.

signal money_changed(total: int)

var money: int = 0
var streak: int = 0
var night_earned: int = 0
var docs_ok: int = 0
var docs_bad: int = 0
var doc_counter: int = 0

func begin_night() -> void:
	streak = 0
	night_earned = 0
	docs_ok = 0
	docs_bad = 0

## Regista um documento arquivado. Devolve {delta, correct, streak}.
func file_document(doc_type: String, tray: String) -> Dictionary:
	var correct := doc_type == tray
	var delta := 0
	if correct:
		var base: int = Config.DOC_PAY[doc_type]
		var bonus := int(base * Config.STREAK_BONUS * mini(streak, Config.STREAK_MAX))
		streak += 1
		docs_ok += 1
		delta = base + bonus
		night_earned += delta
	else:
		streak = 0
		docs_bad += 1
		delta = -mini(Config.DOC_PENALTY, money)
	money += delta
	money_changed.emit(money)
	return {"delta": delta, "correct": correct, "streak": streak}

## Dinheiro extra que não é de um documento (encomendas).
func add_bonus(amount: int) -> void:
	money += amount
	night_earned += amount
	money_changed.emit(money)

func can_afford(price: int) -> bool:
	return money >= price

func spend(price: int) -> bool:
	if money < price:
		return false
	money -= price
	money_changed.emit(money)
	return true

static func fmt(v: int) -> String:
	return "%d €" % v
