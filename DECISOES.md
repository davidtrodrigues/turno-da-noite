# Decisões

- **Pasta do projeto:** `D:\Ideias\JogoTerror` (o utilizador escolheu esta pasta em vez de `D:/jogo20262027/turno-da-noite`).
- **Versão do Godot:** o instalado é o 4.8 (não o 4.7 do pedido). `config/features` aponta para 4.8.
- **Verificação sem o editor aberto:** o Godot não estava aberto, por isso corro-o pela linha de comandos
  (`Godot_v4.8-stable_win64_console.exe`). As capturas são tiradas pelo próprio jogo (`-- --shots=<pasta>`),
  sem precisar de controlar o ecrã. Não foi pedido acesso ao ecrã.
- **Cenas em código:** o edifício, a mobília e o HUD são gerados por GDScript (`Building`, `Hud`); as cenas `.tscn`
  são mínimas. Evita conflitos com o editor aberto e facilita afinar medidas.
- **Input por código:** as ações (WASD, Shift, Ctrl, F, E, Esc) são registadas no autoload `Game`, não no `project.godot`.
- **Texturas:** geradas por código (64x64, filtro nearest, UV triplanar em mundo) em `Mats`. Sem ficheiros externos.
- **Layout:** corredor central de 22x3 m (eixo X); escritório, arquivo e sala técnica a norte; receção, copa e casa de
  banho a sul. Janelas a norte (escritório) e a sul (receção, copa). Porta extra arquivo↔sala técnica.
- **Interação:** raycast contra corpos físicos (camada 2 `interativos`), nunca Area3D.
- **Debug:** `--shots=<pasta>` (capturas) e `--walktest` (colisões). Ficam só como argumentos de linha de comandos.

## Fase 4
- O Arquivista anda por um grafo de pontos (sem NavMesh): mais simples e previsível; as portas são nós, e uma porta fechada bloqueia o nó.
- Justiça: ARCH_TELEGRAPH = 4,5 s de ronda à porta antes de entrar; ARCH_REACTION = 0,7 s quando é visto. Valores em scripts/config.gd.
- Esconder-se: agachado e sem lanterna, não é visto; se ele perder o jogador de vista vai ao último sítio e procura 3,5 s.
- Game.creature_sound é um sinal; o som real liga-se na fase 6.

## Fase 5
- Carimbo automático cortado (regra do prompt: é o primeiro a cortar se faltar tempo).
- Preços (Config.SHOP): câmaras 160-220, sensor 260, alarme 220, lanterna 180, gerador 300 (nível 2: 600). Pensados para 1-2 compras por noite; confirmar jogando.
- Sem menu ainda: a gravação é carregada ao abrir. Testes (qualquer argumento de linha de comandos) desligam a gravação.
- A Visita entra por um estore aberto e persegue como o Arquivista; esconder-se também a engana.
- O Inquilino só se ouve; até haver som, escutar na grelha mostra um texto, e o sensor comprado acende um LED.

## Fase 6
- Sons gerados em memória ao arrancar (22 kHz mono); os .wav em audio/ são só uma exportação para os ouvir fora do jogo.
- Opções em user://opcoes.json, separadas da gravação, para 'Novo jogo' não as apagar.
- Pausa a sério (get_tree().paused): o relógio da noite e as criaturas param.
- 'Menu principal' recarrega a cena (o Game é um autoload e sobrevive, por isso o menu apaga o estado da noite ao abrir).

## Fase 7
- Paga e preços recalibrados com bots (ver PROGRESSO.md); o limite é o mesmo ficheiro (scripts/config.gd).
- Aviso do Arquivista maior nas primeiras noites, para a noite 1 ensinar.
- Sombras só na divisão do jogador (os ecrãs das câmaras não mostram as sombras das outras divisões).
- Carimbo automático ficou de fora (cortado na fase 5).

## Fase 8
- Porta de correr em vez de dobradiça: resolve o sentido de abertura de vez. O alvo de interação é separado da folha (cobre sempre o vão).
- Janela fechada atrasa (taxa 0,4) em vez de bloquear: o estore é que faz desistir, para os dois sistemas terem papéis diferentes.
- Pagas reduzidas (contrato 6, fatura 14, relatório 12, encomenda 45) porque as entregas obrigam a andar; bot a trabalhar sem parar rende ~500 € por noite.
- Entrada de encomendas é uma porta decorativa na parede da receção com ranhura (não há exterior jogável).

## Ronda 3 de pedidos
- "Tempo restante até ao fim": os relógios mostram a hora (00:00 a 06:00) e, em letra pequena, quanto falta para as 06:00. Decidi não mostrar só uma contagem decrescente porque a hora de jogo continua a ser a referência da noite.
- O 4.º ponto (monstro só na rua) mantém a Visita capaz de entrar por uma janela aberta com o estore levantado (é o risco de arejar). Fora disso nunca está dentro de casa.
- Polícia: só afasta a Visita na rua. Se já entrou, só a lanterna resulta (mantém a regra de uma forma própria de afastar cada monstro).
- Câmaras: as compradas deixaram de ter nome de divisão ("Câmara 3" a "Câmara 6"), porque agora a divisão é onde o jogador a pôr. O nome mostrado no monitor vem da divisão onde ficou. Gravações antigas mantêm as câmaras no sítio por omissão.
- Sem limite de cargas, a derrota por bateria passa a ser o risco: o apagão abre portas, estores e grelhas, e os bots perdem na noite 5 sobretudo aí.
