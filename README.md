# Turno da Noite

Jogo de terror em primeira pessoa (Godot 4.8, GDScript). Aguenta cinco noites, das 00:00 às 06:00, num escritório velho.
Abre o projeto no Godot 4.8 e carrega em F5.

## Controlos
| Tecla | Ação |
|---|---|
| W A S D | andar |
| Rato | olhar |
| Shift | correr (faz barulho) |
| Ctrl | agachar (mais silencioso) |
| F | lanterna |
| E | interagir (manter E: assinar, escutar na grelha, religar o quadro) |
| Q | inventário: pegar numa câmara comprada (E coloca-a numa parede ou no teto, Q troca ou guarda) |
| 1-9 / 0 | monitor: saltar para a câmara N / desligar |
| Esc | pausa |

## Ideia
Cada segundo na secretária a trabalhar é um segundo sem vigiar. Os documentos pagam as melhorias da loja
(computador do escritório, ou entre noites), mas há três ameaças:
- **O Arquivista** (noite 1+): reage a barulho. Fecha a porta do escritório quando ouvires passos.
- **A Visita** (noite 2+): anda na rua à volta da casa e tenta forçar as janelas. Fecha a janela e depois baixa o estore de metal (só se baixa com a janela fechada). Se ela entrar, aponta-lhe a lanterna. Com ela na rua, o telefone do escritório chama a polícia (gasta bateria).
- **O Inquilino** (noite 3+): vive nas condutas e só se ouve. Fecha a grelha certa.

Fechar portas, estores e grelhas gasta energia (a janela fechada não gasta) e cada item ligado a mais encarece o consumo de todos. Não há limite de cargas: o que acaba é a bateria, que só carrega às escuras. No quadro da sala técnica manténs E para cortar a energia (apagão: tudo abre) e para a religar.
O calor sobe no escritório e na sala do quadro: abre a janela (com o estore levantado) para arejar, mas a Visita entra sem barulho.
As compras chegam em encomendas à receção: confere a etiqueta (trocada pode ser bomba). As câmaras vão para o inventário e colocas onde quiseres.

## Onde afinar a dificuldade
Tudo está em `scripts/config.gd`: velocidades, tempos de aviso, paga dos documentos, preços da loja e limites de energia.

## Testes automáticos
```
godot --headless --fixed-fps 60 --path . -- --walktest
godot --headless --fixed-fps 60 --path . -- --desktest
godot --headless --fixed-fps 60 --path . -- --systest
godot --headless --fixed-fps 60 --path . -- --uitest
godot --headless --fixed-fps 60 --path . -- --archtest=kill   (door, sight, hide, hidefound, retry)
godot --headless --fixed-fps 60 --path . -- --creaturetest=visita_kill   (visita_blind, visita_light, inq_kill, inq_grille, shop, save)
godot --headless --fixed-fps 60 --path . -- --finaltest=full
godot --headless --fixed-fps 60 --path . -- --finaltest=bot:5:defend:0.7   (noite : defend|idle : habilidade)
godot --path . -- --finaltest=fps
godot --path . --resolution 1280x720 -- --shots=shots
```
