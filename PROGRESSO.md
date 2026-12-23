# Progresso — Turno da Noite

## Como correr
- F5 no Godot 4.8 (cena principal `scenes/main.tscn`).
- Capturas: `Godot_v4.8-stable_win64_console.exe --path . --resolution 1280x720 -- --shots=D:/Ideias/JogoTerror/shots`
- Teste de colisões: `Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . -- --walktest`
- Teste da secretária e do fim de noite: igual, com `-- --desktest`
- Teste de câmaras/portas/estores/grelhas/energia: igual, com `-- --systest`
- Debug (só com `Config.DEBUG = true`): F9 acelera o tempo x15, F8 salta para o fim da noite.

## Fase 1 — projeto, edifício, jogador, interação: FEITA
- 7 divisões ligadas, mobília low-poly, luz de cor própria, rua; jogador completo; teste de colisões passa.

## Fase 2 — documentos, dinheiro, relógio, ciclo da noite: FEITA
- Autoloads `Game` (relógio 00:00→06:00 em 480 s, sinais da noite) e `Economy` (dinheiro, série, estatísticas).
- `DeskWork`: pegar documento → carimbar (ruído 0.8) → assinar a manter E (3–5 s) → arquivar no tabuleiro certo.
  Três tipos (fatura, contrato, relatório). Acerto paga + bónus por série (+10% até x5); erro tira 25 €.
- Interação de "manter E" no `Player`/`Interactable.hold_time`; barra de progresso no HUD.
- Dá para largar a secretária a qualquer momento (o documento fica à espera).
- HUD com noite, hora e dinheiro; relógio de parede no escritório; ecrã de resumo de fim de noite (continua para a seguinte).
- `--desktest` usa o input real e passou 8 de 8 corridas (apanhou e corrigiu tabuleiros tapados uns pelos outros).

## Fase 3 — câmaras, portas, estores, condutas, energia: FEITA
- `Power` (autoload): limite 5.0 (+1.5 por nível de gerador). Porta fechada 1.5, estore 1.0, grelha 1.0, monitor ligado 0.5.
  Passar o limite dispara o quadro: luzes fora, ambiente quase negro, tudo se abre, monitor apaga.
  Religar: manter E 2.5 s no quadro da sala técnica (mostra CARGA x / y e LED).
- `Door` (7 portas de dobradiça; fechada bloqueia o jogador), `Blind` (3 estores), `Grille` (3 grelhas nas condutas
  do escritório, arquivo e sala técnica: manter E = escutar com a vista tapada e zoom, alavanca por baixo = fechar).
- `CctvSystem`: UM SubViewport 320x240 e UMA câmara que salta entre divisões, por isso só a selecionada renderiza.
  E no monitor cicla desligado → 6 câmaras. Sem upgrade = "SEM SINAL" (estática, não renderiza).
  `Game.add_upgrade("cam_arquivo")` (etc.) liga a câmara e mostra o modelo físico no edifício.
  Shader `shaders/cctv.gdshader`: verde, estática, linhas, vinheta, tremor.
- HUD com energia; véu escuro ao escutar.
- Testes novos: `-- --systest` (câmaras, porta, estore, grelha, disparo e religação) passa; walktest e desktest continuam a passar.
- Por fazer nesta área: **o som da escuta** (direção e distância) vem com o som na fase 6; o Inquilino usa as grelhas na fase 5.

## Falta (por fase)
4. Arquivista, derrota e vitória
5. Visita, Inquilino, loja e gravação (o dinheiro ainda não é guardado)
6. Aspeto (grão, vinheta, chuva), som WAV (carimbo, papel, passos…), menus, tutorial
7. Testes e equilíbrio das 5 noites

## Bugs / notas conhecidas
- Sem som ainda: carimbo, papel e passos só têm animação.
- Sem som nas portas, estores, grelhas e quadro.
- Nenhuma ameaça usa ainda portas/estores/grelhas.
- Esc só liberta o rato (menu de pausa na fase 6).
- A noite começa logo ao abrir o jogo (menu principal na fase 6).
- Nevoeiro volumétrico quase invisível; corredor muito verde; afinar na fase 6.
- Fim da noite 5 mostra só um aviso (ecrã final na fase 6).

## Fase 4 - Arquivista, derrota e vitória (feita)
- Feito: O Arquivista (scripts/creatures/archivist.gd, grafo em 
av_graph.gd) com estados inativo/ronda/aproximação/ataque/recuo; reage a barulho (correr, carimbar); aviso de 4,5 s à porta do escritório (passos, luzes a falhar, batidas); porta fechada trava-o e ele desiste; fora do escritório vê e persegue; 2 esconderijos (cabine da casa de banho, balcão da receção); ecrã de derrota e repetição da noite com dinheiro/upgrades do início dela.
- Testado (--archtest=kill|door|sight|hide|hidefound|retry, todos passam): ficar na secretária sem vigiar perde; porta fechada aguenta até às 06:00; vê e apanha fora do escritório; esconder funciona (e é encontrado se estiver ao lado do último sítio visto); repetir noite restaura dinheiro/upgrades. Walk/desk/sys continuam a passar.
- Falta: som da criatura (só emite Game.creature_sound), balanceamento real jogando, noites 2-5 só mudam números, esconder-se não testado à mão.

## Fase 5 - Visita, Inquilino, loja e gravação (feita)
- A Visita (creatures/visita.gd, noites 2+): anda pela rua, vai a uma janela (prefere a divisão do jogador, a lanterna acesa junto a uma janela aberta acelera-a), fica 6-9 s à janela a bater no vidro e a fazer falhar as luzes; se o estore fechar a tempo desiste; se não, entra e persegue (esconder-se funciona).
- O Inquilino (creatures/inquilino.gd, noites 3+): só se ouve, nas condutas (3 troços ligados em cadeia). Repara em quem fica parado ~14-22 s, vai à grelha dessa divisão e arranha 5-6 s; grelha fechada = bate e desiste, aberta = sai e apanha. Texto provisório ao escutar na grelha ("Silêncio" / "ao longe" / "mesmo aqui") até haver som.
- Loja (ui/shop_screen.gd): computador do escritório (E) ou botão no resumo da noite; não pausa a noite; 8 upgrades em Config.SHOP (câmaras arquivo/copa/wc/técnica, sensor de movimento, alarme de janela, gerador x2, lanterna melhor). Aparecem fisicamente (gerador na sala técnica, LEDs nas grelhas, luzes nas janelas, câmaras).
- Gravação (systems/save_game.gd, user://save.json): noite, dinheiro, upgrades, sensibilidade. Grava ao comprar, ao fim de cada noite ganha e ao começar a seguinte. Testes e capturas não a tocam.
- Testes novos (--creaturetest=visita_kill|visita_blind|visita_light|inq_kill|inq_grille|shop|save): todos passam; walk/desk/sys/arch continuam a passar.
- Cortado por tempo: carimbo automático (o primeiro a cortar, conforme o prompt).
- Falta: som de tudo (incluindo escuta direcional nas condutas), equilíbrio real (o Inquilino volta muitas vezes a uma grelha já fechada), menu para "Novo jogo/Continuar" (o jogo carrega a gravação sozinho ao abrir), ecrã final.

## Fase 6 - Aspeto, som, menus e tutorial (feita)
- Som (utoload/sound.gd + udio/sound_gen.gd): 29 sons gerados por código (WAV 16 bits, 22 kHz) e também exportados para udio/*.wav (--exportaudio). Ambiente (zumbido + chuva, mais alta perto das janelas), passos em 3 variações, secretária, portas, estores, grelhas, quadro, monitor, um conjunto por criatura, alarme e captura. Sons 3D com atenuação por distância e abafados se vêm de outra divisão. Reverb muda por divisão (casa de banho muito, escritório pouco). Escutar numa grelha abafa tudo e amplifica o barramento da conduta; os sons do Inquilino saem na posição da grelha (direção e distância reais).
- Aspeto: grão de película, vinheta e aberração leve (shaders/film.gdshader), chuva lá fora (vê-se pelas janelas), nevoeiro volumétrico mais denso, luz do corredor menos verde.
- Menus (PT-PT): principal (continuar / novo jogo / opções / sair), pausa (Esc, pára mesmo o jogo), opções (volume, sensibilidade, brilho; gravadas à parte), ecrã final depois da noite 5 (apaga a gravação).
- Tutorial da noite 1: dicas que esperam pela ação (andar, pegar, carimbar, assinar, arquivar, câmara, porta, Shift/Ctrl/F).
- Teste novo --uitest (sons, escutar, reverb, menu, pausa, opções, tutorial): passa. Todos os testes anteriores continuam a passar.
- Falta: ouvir de facto o som (só testei por código, não por ouvido), equilíbrio de volumes, Config.DEBUG ainda ligado (desligar na fase 7).

## Fase 7 - Testes e equilíbrio (feita)
- Jogo completo (--finaltest=full): menu -> novo jogo -> noites 1 a 5 com resumo, loja entre noites, gravação, 'Continuar' a meio e ecrã final. Passa.
- Bots por noite (--finaltest=bot:<noite>:<defend|idle>:<habilidade>): parado perde sempre (entre 00:25 e 01:01 de jogo); defensor com habilidade 1.0 vence as 5 noites; com 0.5 vence a noite 1 e 3 mas perde a 5 (a dificuldade sobe como previsto).
- Economia: um bot que só trabalha fazia ~4000 EUR/noite, demasiado. Paga dividida por 2,5 e preços subidos: ~1450 EUR/noite sem parar, ~550 EUR para quem também vigia (1-2 compras por noite; a loja toda não se compra até à noite 5).
- Aviso do Arquivista por noite: 7 / 6 / 5 / 4,5 / 4,2 s (nunca abaixo de 4).
- Desempenho (GTX 1660 SUPER, 1280x720, vsync desligado): era 64 fps médios (mínimo 43); só a divisão onde o jogador está projeta sombras e a chuva tem menos gotas: agora 192 fps médios, mínimo 104.
- Config.DEBUG = false. Arranque normal sem erros nem avisos.
- Regressão final: walk, desk, sys, ui, arch x6, creature x7, final full: tudo passa.
- Por jogar à mão: nada foi testado com teclado, rato e ouvidos reais; o equilíbrio dos bots assume que o jogador repara no aviso.

## Fase 8 - Ajustes pós-protótipo (feita)
- Portas de ferro de correr (desliza para dentro da parede, nunca bloqueia nem abre para o lado errado), com som grave de ferro.
- Janelas de abrir (trinco): fechadas obrigam a Visita a forçar (mais devagar, pancadas que se ouvem em todo o edifício). Estore continua a fazer desistir. Gastam 0,5 de energia (estore 1,0).
- Arquivista: ronda `roam` s no interior, vai-se embora e demora `cool` s a voltar (medido: dentro ~43% do tempo).
- Funções: contratos na secretária; faturas -> Receção; relatórios -> Arquivo (levam-se nas mãos, HUD mostra o destino); encomendas chegam à entrada da receção, abrem-se no escritório; café na copa; placas nas portas do corredor.
- Loja com ícones desenhados por código; câmaras com imagem limpa (o ruído forte só no 'sem sinal').
- Testes novos: desktest cobre entregas/encomenda/café; creaturetest visita_window e arch_roam.

## Fase 9 - Mecânicas novas (feita)
- Bateria: descarrega sempre (mais com consumo ligado) e só carrega às escuras. O interruptor geral é o quadro (manter E). Bateria a 0 dispara o apagão; abaixo de 10% o quadro não liga.
- Calor: janelas abertas (com estore levantado) arejam; estores e janelas fechados aquecem; a 100 desmaia. Acima de 80 assinar demora mais.
- Janela com 3 estados: aberta (a Visita entra em silêncio, só as luzes falham), fechada (ela força com barulho) e estore (bloqueia, gasta energia).
- Cada monstro tem a sua forma de se afastar: Arquivista = porta de ferro fechada (ou esconder-se), Visita = lanterna nela lá dentro e sai pela janela por onde entrou, Inquilino = fechar a grelha.
- A loja só encomenda. Tudo chega à receção numa encomenda com etiqueta; trocada pode ser bomba (tique-taque). Abre-se na mesa do escritório. Câmaras ficam em stock e instalam-se à mão no suporte amarelo da divisão; o resto instala-se ao abrir.
- Tutorial seguro: o jogo novo começa sem monstros e com o relógio parado até acabarem as dicas (incluem janelas, bateria e encomendas).
- Testes novos: creaturetest orders, battery, heat, visita_flash, tutorial.

## Fase 10 - Regras de janelas, relógios, polícia, inventário (feita)
- Estore de metal só baixa com a janela fechada; a janela só se abre com o estore levantado. A janela fechada não gasta energia; só o estore fechado gasta.
- 4 janelas: escritório, receção, copa e sala do quadro. O calor é por zona (escritório e sala do quadro); o limite X é HEAT_BAD (36°): acima, assinar demora mais e o quadro gasta 60% mais bateria; a 100 desmaia.
- Energia sem limite de cargas: nada dispara por excesso. Cada item ligado além do primeiro agrava o consumo de todos (+25%); o gerador poupa 15% por nível. O que acaba é a bateria.
- Tutorial: nada pode matar o jogador (Game.end_night recusa derrotas), o relógio parado nas 00:00 e, ao acabar, aparece o aviso grande "TUTORIAL TERMINADO" e o cronómetro começa a contar.
- Relógios de parede sincronizados: escritório (digital LED vermelho), receção (digital LCD claro), copa (ponteiros). Mostram a hora e quanto falta para as 06:00. O HUD também.
- A Visita só aparece na rua: dá a volta à casa (circuito de 4 cantos) e vai à janela a forçá-la. Telefone na parede do escritório (polícia): afasta-a enquanto está na rua, custa 15% de bateria, espera de 45 s e ela demora +20 s a voltar.
- Câmaras compradas vão para o inventário (Q pega, E coloca numa parede ou no teto, onde quiseres; E na câmara colocada recolhe-a). Monitor maior; teclas 1-9 saltam direto para uma câmara, 0 desliga.
- Testes novos: creaturetest rules, police, visita_loop; heat por zona; systest com consumo progressivo, colocação de câmaras e teclas do monitor; uitest com relógios e aviso do tutorial.
