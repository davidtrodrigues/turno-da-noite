class_name Config
extends RefCounted
## Ficheiro único de afinação: preços, velocidades e dificuldade.

# --- Jogador ---
const WALK_SPEED := 3.2
const RUN_SPEED := 5.6
const CROUCH_SPEED := 1.6
const ACCEL := 14.0
const DECEL := 18.0
const STEP_STRIDE := 1.9        # metros por passo
const MOUSE_SENS := 0.0022

# --- Ruído (0..1) emitido por ação ---
const NOISE_CROUCH := 0.12
const NOISE_WALK := 0.45
const NOISE_RUN := 1.0

# --- Noite ---
const NIGHT_REAL_SECONDS := 480.0   # 00:00 -> 06:00
const NIGHTS := 5

# --- Documentos e dinheiro ---
# Medido com um bot que só trabalha na secretária: ~1450 € por noite sem parar. Um jogador que também
# vigia e reage fica por 35-40% disso (~550 €), o que dá 1-2 compras por noite.
const DOC_PAY := {"fatura": 14, "contrato": 6, "relatorio": 12}
const DOC_PENALTY := 10             # arquivar no tabuleiro errado
# Contratos ficam no tabuleiro da secretária (rápidos, pagam pouco). Faturas vão à Receção e relatórios ao
# Arquivo (obrigam a sair da secretária, pagam mais).
const DOC_DEST := {"fatura": "rececao", "relatorio": "arquivo", "contrato": "escritorio"}
# Encomendas: chegam à porta de entrada, levam-se ao escritório e abrem-se (paga a mais).
const PARCEL_FIRST := 50.0          # segundos até à primeira de cada noite
const PARCEL_EVERY_MIN := 70.0
const PARCEL_EVERY_MAX := 100.0
const PARCEL_EXPIRE := 55.0         # se ninguém a apanhar, desaparece
const PARCEL_PAY := 45
const COFFEE_SIGN_FACTOR := 0.7     # café: assinar mais depressa
const COFFEE_DURATION := 60.0
const COFFEE_COOLDOWN := 90.0
const STREAK_BONUS := 0.1           # +10% por acerto seguido
const STREAK_MAX := 5
const SIGN_TIME_MIN := 3.0          # segundos a manter E para assinar
const SIGN_TIME_MAX := 5.0
const NOISE_STAMP := 0.8

# --- Energia: o que está ativo gasta; acima do limite o quadro dispara ---
# Sem limite de cargas: podes ligar o que quiseres, mas cada item ligado a mais encarece TODOS (consumo progressivo).
const POWER_PROGRESSIVE := 0.25     # +25% de consumo por cada item ligado além do primeiro
const GENERATOR_SAVING := 0.15      # cada nível do gerador poupa 15% de consumo
const DOOR_COST := 1.5
const BLIND_COST := 1.0
const WINDOW_COST := 0.0            # a janela fechada não gasta energia: só o estore fechado gasta
# Bateria: descarrega sempre (mais com consumo ligado) e só carrega durante um apagão (cortado à mão ou disparado).
const BATTERY_MAX := 100.0
const BATTERY_BASE_DRAIN := 0.2     # por segundo
const BATTERY_LOAD_DRAIN := 0.12    # por segundo e por unidade de consumo
const BATTERY_CHARGE := 4.5         # por segundo, às escuras
const BATTERY_MIN_RESTORE := 10.0   # abaixo disto o quadro não volta a ligar
const BATTERY_LOW := 20.0           # aviso
# Calor: sobe sempre; estores e janelas fechados sobem-no mais; cada janela aberta (com o estore levantado) arrefece.
const HEAT_START := 20.0
const HEAT_RISE := 0.25
const HEAT_RISE_BLIND := 0.15
const HEAT_RISE_WINDOW := 0.10
const HEAT_COOL_PER_OPEN := 0.9
const HEAT_WARN := 60.0             # avisa e fica a vermelho
const HEAT_BAD := 80.0              # assinar demora mais
const HEAT_SIGN_FACTOR := 1.3
const BOMB_CHANCE_WRONG := 0.6      # encomenda errada: probabilidade de ser bomba
const WRONG_PARCEL_CHANCE := 0.3    # probabilidade de a encomenda vir trocada
const FLASH_REPEL_TIME := 0.8       # segundos de lanterna na Visita (dentro do edifício) até fugir pela janela
const FLASH_REPEL_COOLDOWN := 6.0
const GRILLE_COST := 1.0
const CAMERA_COST := 0.5            # monitor ligado
# Polícia (telefone do escritório): afasta a Visita enquanto está na rua, mas gasta bateria e tem de esperar para voltar a ligar.
const POLICE_COST := 15.0           # % de bateria
const POLICE_COOLDOWN := 45.0       # segundos até se poder voltar a chamar
const POLICE_PEACE := 20.0          # segundos extra de sossego antes de a Visita voltar
const BREAKER_HOLD := 2.5           # segundos a manter E para religar o quadro

# --- Arquivista (por noite). aggro_rate: quão depressa perde a paciência e vem ao escritório;
# speed: ronda; chase: perseguição (o jogador a correr, 5.6, foge-lhe); sight: distância a que vê.
# roam: segundos que ronda o interior de cada vez, antes de sair do edifício; cool: segundos fora até voltar.
# Assim não anda sempre lá dentro: aparece, ronda um bocado e desaparece.
const ARCHIVIST := {
	1: {"start_delay": 30.0, "aggro_rate": 2.2, "speed": 1.6, "chase": 3.6, "sight": 9.0, "noise": 1.0, "cool": 38.0, "roam": 24.0},
	2: {"start_delay": 25.0, "aggro_rate": 2.8, "speed": 1.8, "chase": 3.9, "sight": 10.0, "noise": 1.1, "cool": 32.0, "roam": 26.0},
	3: {"start_delay": 20.0, "aggro_rate": 3.4, "speed": 2.0, "chase": 4.2, "sight": 11.0, "noise": 1.2, "cool": 27.0, "roam": 28.0},
	4: {"start_delay": 15.0, "aggro_rate": 4.0, "speed": 2.1, "chase": 4.4, "sight": 12.0, "noise": 1.3, "cool": 23.0, "roam": 30.0},
	5: {"start_delay": 10.0, "aggro_rate": 4.8, "speed": 2.2, "chase": 4.6, "sight": 13.0, "noise": 1.4, "cool": 19.0, "roam": 32.0},
}
# Segundos a rondar a porta antes de entrar, por noite (mínimo justo: 4.0). Mais folga nas primeiras noites.
const ARCH_TELEGRAPH_BY_NIGHT := {1: 7.0, 2: 6.0, 3: 5.0, 4: 4.5, 5: 4.2}
const ARCH_KNOCK_TIME := 3.0        # a bater numa porta fechada antes de desistir
const ARCH_CATCH_DIST := 0.95       # distância a que apanha o jogador
const ARCH_REACTION := 0.7         # tempo de reação do jogador quando é visto

# --- A Visita (noites 2+): vem à janela. aggro_rate: paciência; watch: segundos à janela antes de entrar
# (nunca menos de 4); light_mult: quanto mais depressa vem se o jogador usa a lanterna perto de uma janela.
const VISITA := {
	2: {"start_delay": 40.0, "aggro_rate": 1.6, "watch": 9.0, "chase": 3.4, "walk": 1.5, "light_mult": 2.5, "cool": 20.0},
	3: {"start_delay": 35.0, "aggro_rate": 1.9, "watch": 8.0, "chase": 3.6, "walk": 1.6, "light_mult": 2.5, "cool": 18.0},
	4: {"start_delay": 30.0, "aggro_rate": 2.3, "watch": 7.0, "chase": 3.8, "walk": 1.7, "light_mult": 2.8, "cool": 16.0},
	5: {"start_delay": 25.0, "aggro_rate": 2.8, "watch": 6.0, "chase": 4.0, "walk": 1.8, "light_mult": 3.0, "cool": 14.0},
}
const VISITA_GIVEUP := 3.5          # tempo que fica a olhar para um estore fechado antes de desistir
const VISITA_FORCE_RATE := 0.4      # com a janela fechada (e o estore aberto) o tempo de espera corre a esta fração: tem de a forçar
const VISITA_CATCH_DIST := 0.95

# --- O Inquilino (noites 3+): vive nas condutas. still_time: segundos parado no mesmo sítio até ele reparar;
# warn: segundos a arranhar a grelha antes de sair (nunca menos de 4).
const INQUILINO := {
	3: {"start_delay": 45.0, "still_time": 22.0, "warn": 6.0, "move": 11.0, "bang": 4.0, "cool": 22.0},
	4: {"start_delay": 35.0, "still_time": 18.0, "warn": 5.5, "move": 9.0, "bang": 4.0, "cool": 18.0},
	5: {"start_delay": 25.0, "still_time": 14.0, "warn": 5.0, "move": 8.0, "bang": 4.0, "cool": 15.0},
}
const INQ_STILL_RADIUS := 1.8       # o jogador conta como "parado" se não sair deste raio

# --- Loja: id -> {nome, preço, máx, descrição}. Preços pensados para 1-2 compras por noite.
const SHOP := {
	"cam_arquivo": {"nome": "Câmara 3", "preco": 300, "max": 1, "desc": "Câmara extra: colocas onde quiseres (Q para a pegar)."},
	"cam_copa": {"nome": "Câmara 4", "preco": 300, "max": 1, "desc": "Câmara extra: colocas onde quiseres (Q para a pegar)."},
	"cam_wc": {"nome": "Câmara 5", "preco": 380, "max": 1, "desc": "Câmara extra: colocas onde quiseres (Q para a pegar)."},
	"cam_tecnica": {"nome": "Câmara 6", "preco": 420, "max": 1, "desc": "Câmara extra: colocas onde quiseres (Q para a pegar)."},
	"sensor": {"nome": "Sensor de movimento", "preco": 500, "max": 1, "desc": "Luz vermelha na grelha quando há algo na conduta."},
	"alarme": {"nome": "Alarme de janela", "preco": 420, "max": 1, "desc": "Avisa quando alguém aparece numa janela."},
	"generator": {"nome": "Gerador melhor", "preco": 560, "max": 2, "desc": "Gasta menos 15% de energia por nível."},
	"lanterna": {"nome": "Lanterna melhor", "preco": 340, "max": 1, "desc": "Feixe mais forte e mais longo."},
}
const SHOP_ORDER := ["cam_arquivo", "cam_copa", "alarme", "sensor", "generator", "lanterna", "cam_wc", "cam_tecnica"]

# --- Debug: desligado na versão final. Ligar para testar à mão (F9 acelera o tempo, F8 salta para as 06:00). ---
const DEBUG := false
const DEBUG_TIME_MULT := 15.0       # F9 acelera o tempo; F8 salta para o fim da noite
