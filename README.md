# Playzzo

Repositório da disciplina de desenvolvimento para dispositivos móveis.

## O que o app faz

O Playzzo é um app de **jogos de festa para jogar em grupo no mesmo celular**. Só o anfitrião precisa ter conta: ele faz login, escolhe um jogo, cadastra os nomes dos participantes e passa o celular entre eles.

Jogos disponíveis:

- **Quem Sou Eu?**: o jogador coloca o celular na testa e tenta adivinhar a palavra com as dicas da galera.
- **Mímica**: um jogador faz a mímica e os outros tentam acertar.
- **O Impostor**: todos recebem a palavra secreta, menos o impostor, que precisa blefar até a votação.
- **Bomba Relógio**: fala rápido e passa o celular antes da bomba explodir.

Também tem cadastro, login, recuperação e troca de senha, perfil, ranking ao fim de cada partida e histórico de partidas.

Os dados ficam no **Supabase**: contas de usuário (Supabase Auth), temas e palavras dos jogos, e as partidas jogadas (participantes, rodadas e pontuação) em um banco PostgreSQL.

## Como rodar

**Pré-requisitos:** [Flutter](https://docs.flutter.dev/get-started/install) instalado (Dart 3.13 ou superior) e um dispositivo para rodar: navegador Chrome, emulador Android ou celular conectado.

1. Clone o repositório e entre na pasta:

   ```bash
   git clone https://github.com/DavidCrr/Playzzo.git
   cd Playzzo
   ```

2. Instale as dependências:

   ```bash
   flutter pub get
   ```

3. Rode o app:

   ```bash
   flutter run
   ```

   Para escolher o dispositivo, use por exemplo `flutter run -d chrome`. O comando `flutter devices` lista os disponíveis.

A conexão com o Supabase já está configurada em `lib/main.dart`. Para entrar, crie uma conta pela tela de cadastro e confirme o e-mail pelo link recebido.

## Quem fez o quê

| Integrante | GitHub | Contribuição |
|---|---|---|
| **Marcus Vinicius** | MarcusViniciusSI | Login, cadastro, recuperação e troca de senha e perfil, com autenticação no Supabase (`auth_service.dart`). Jogo **Quem Sou Eu?**. Serviço de gravação de partidas no banco (`partida_service.dart`). AppBar padrão do app e models (`Usuario`, `Palavra`, `Tema`, `RodadaJogada`). |
| **Marcos Felipe** | marcosfpp | Tela de seleção de jogos, tela de configuração da partida (participantes, tempo, rodadas e temas vindos do banco), jogo **Mímica** e tela de **histórico** de partidas. |
| **David Corrêa Duarte** | DavidCrr | Jogos **O Impostor** e **Bomba Relógio**, tela de **ranking** ao fim das partidas e integração do Impostor e da Bomba com a gravação de partidas no banco. |

## Estrutura do código

```
lib/
├── main.dart        # inicia o Supabase e abre o app
├── models/          # formato dos dados (Usuario, Palavra, Tema, RodadaJogada...)
├── services/        # acesso ao Supabase (autenticação, partidas, ranking)
├── views/           # telas do app
└── widgets/         # componentes reutilizados (AppBar padrão)
```
