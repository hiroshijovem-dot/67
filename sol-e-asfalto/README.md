# Sol & Asfalto

Jogo de mundo aberto em 3D feito na Godot 4.7: uma cidade praiana inventada, a Baía do Caju, com missões, carros, polícia, lojas e gente vivendo a vida. Feito para computador, com teclado e mouse.

## Como jogar pela Godot

1. Instale a Godot 4.7 (versão comum, sem .NET).
2. Na Godot, clique em **Importar** e escolha o `project.godot` desta pasta.
3. Aperte **F5**.

## Controles

| Tecla | O que faz |
| --- | --- |
| WASD e mouse | andar, dirigir e olhar |
| F | entrar e sair de carro ou moto |
| E | falar, comprar, salvar (segure para arrombar ou consertar) |
| Botão esquerdo / direito | bater ou atirar / mirar |
| Q ou rodinha | trocar de arma |
| Shift / Espaço | correr / pular ou freio de mão |
| M ou Tab / T / R | mapa / celular / rádio |
| H / V / C | buzina / câmera / olhar para trás |
| Esc | pausa |

## O que tem

- **História**: 6 missões, corridas de táxi, rachas e 20 cajus dourados escondidos.
- **Lojas inteligentes**: 13 lojas onde dá para entrar. O dinheiro do caixa depende da hora, do movimento, da chuva e do bairro; quando enche, vai para o cofre. Loja assaltada fecha, volta com vigia e lembra de você.
- **Cidade viva**: trânsito com semáforo, gente com rotina, boteco, futebol, praia, roda de som, cachorros e acontecimentos na rua.
- **Minimapa 3D**: maquete inclinada da cidade que gira junto com a câmera.

## Pastas

- `scripts/`: código do jogo. `mundo/` gera a cidade, `veiculos/`, `pessoas/` e `ui/` cuidam do resto.
- `shaders/`, `audio/`, `fontes/`: visual, sons (gerados por `ferramentas/gerar_audio.py`) e letras.
- `ferramentas/teste.tscn`: testes automáticos, por exemplo `godot --headless --fixed-fps 60 res://ferramentas/teste.tscn -- m1`.
- `web/montar.sh`: gera a versão de navegador em `exportado/pagina`.
