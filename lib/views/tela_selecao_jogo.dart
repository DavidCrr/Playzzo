import 'package:flutter/material.dart';
import 'package:playzzo/services/auth_service.dart';
import 'package:playzzo/services/partida_service.dart';
import 'package:playzzo/widgets/playzzo_app_bar.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'tela_config_jogo.dart';
import 'tela_perfil.dart';

const Color azulCobalto = Color(0xFF1A4B9F);
const Color azulCeleste = Color(0xFF72BBE0);
const Color brancoPuro = Color(0xFFFFFFFF);
const Color azulMarinho = Color(0xFF0A1B3F);
const Color rosaCoral = Color(0xFFF07A9A);

class _InfoTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoTag({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: azulCeleste.withOpacity(0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: azulCobalto),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: azulMarinho,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoricoCard extends StatelessWidget {
  final String nomeJogo;
  final String vencedorTexto;
  final String pontuacaoTexto;
  final List participantes;

  const _HistoricoCard({
    required this.nomeJogo,
    required this.vencedorTexto,
    required this.pontuacaoTexto,
    required this.participantes,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14.0),
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: brancoPuro,
        borderRadius: BorderRadius.circular(20.0),
        boxShadow: [
          BoxShadow(
            color: azulCeleste.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  nomeJogo,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: azulMarinho,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _InfoTag(
                icon: Icons.emoji_events_rounded,
                label: pontuacaoTexto,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.military_tech_rounded, size: 18, color: azulCobalto),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  vencedorTexto,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: azulCobalto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Participantes:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: azulMarinho.withOpacity(0.65),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final nome in participantes)
                _InfoTag(
                  icon: Icons.person_outline_rounded,
                  label: nome.toString(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class GameCard extends StatelessWidget {
  final String title;
  final String description;
  final Widget leadingIcon;
  final String primeiraTag;
  final IconData iconePrimeiraTag;
  final String segundaTag;
  final IconData iconeSegundaTag;
  final VoidCallback onTap;

  const GameCard({
    Key? key,
    required this.title,
    required this.description,
    required this.leadingIcon,
    required this.primeiraTag,
    required this.iconePrimeiraTag,
    required this.segundaTag,
    required this.iconeSegundaTag,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16.0),
        padding: const EdgeInsets.all(20.0),
        decoration: BoxDecoration(
          color: brancoPuro,
          borderRadius: BorderRadius.circular(20.0),
          boxShadow: [
            BoxShadow(
              color: azulCeleste.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: azulCobalto.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: leadingIcon,
            ),
            const SizedBox(width: 16.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: azulMarinho,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: azulMarinho.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 12.0),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoTag(icon: iconePrimeiraTag, label: primeiraTag),
                      _InfoTag(icon: iconeSegundaTag, label: segundaTag),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),
            const Icon(Icons.arrow_forward_ios, color: azulCeleste, size: 16),
          ],
        ),
      ),
    );
  }
}

class GameSelectionScreen extends StatefulWidget {
  const GameSelectionScreen({Key? key}) : super(key: key);

  @override
  State<GameSelectionScreen> createState() => _GameSelectionScreenState();
}

class _GameSelectionScreenState extends State<GameSelectionScreen> {
  int _indiceAtual = 0;
  List _partidasHistorico = [];
  bool _carregandoHistorico = false;
  String? _erroHistorico;

  Future<void> _carregarHistorico() async {
    setState(() {
      _carregandoHistorico = true;
      _erroHistorico = null;
    });

    try {
      final dados = await PartidaService.buscarHistoricoPartidas();
      if (!mounted) return;
      setState(() {
        _partidasHistorico = dados;
        _carregandoHistorico = false;
      });
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _erroHistorico = e.mensagem;
        _carregandoHistorico = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erroHistorico = 'Não foi possível carregar o histórico.';
        _carregandoHistorico = false;
      });
    }
  }

  Widget _buildConteudoHistorico() {
    if (_carregandoHistorico) {
      return const Center(
        child: CircularProgressIndicator(color: azulCobalto),
      );
    }

    if (_erroHistorico != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Container(
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              color: brancoPuro,
              borderRadius: BorderRadius.circular(20.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _erroHistorico!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: azulMarinho,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _carregarHistorico,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: azulCobalto,
                    foregroundColor: brancoPuro,
                    elevation: 0,
                  ),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_partidasHistorico.isEmpty) {
      return const Center(
        child: Text(
          'Nenhuma partida encerrada ainda.',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: azulMarinho,
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: azulCobalto,
      onRefresh: _carregarHistorico,
      child: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          const Text(
            'Histórico de Partidas',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: azulMarinho,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Suas partidas finalizadas',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: azulMarinho.withOpacity(0.65),
            ),
          ),
          const SizedBox(height: 16),
          for (final rawItem in _partidasHistorico) ...[
            Builder(
              builder: (context) {
                final item = rawItem as Map;
                final vencedores = (item['vencedores'] as List?) ?? [];
                final pontos = (item['pontuacaoVencedor'] as int?) ?? 0;
                final vencedorTexto = vencedores.isEmpty
                    ? 'Sem pontuação registrada'
                    : vencedores.length > 1
                        ? 'Empate: ${vencedores.join(', ')}'
                        : 'Vencedor: ${vencedores.first}';

                return _HistoricoCard(
                  nomeJogo: (item['jogo'] ?? 'Jogo').toString(),
                  vencedorTexto: vencedorTexto,
                  pontuacaoTexto: '$pontos pts',
                  participantes: (item['participantes'] as List?) ?? [],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConteudoAba() {
    if (_indiceAtual == 1) {
      return _buildConteudoHistorico();
    }

    if (_indiceAtual == 2) {
      return const TelaPerfil();
    }

    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jogos da Galera',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: azulMarinho,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Escolha um minigame para jogar no mesmo celular',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: azulMarinho.withOpacity(0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
        const SizedBox(height: 12),
        GameCard(
          title: 'Mímica',
          description: 'Gestos proibidos e risadas garantidas!',
          leadingIcon: SvgPicture.asset(
            'assets/icons/mask.svg',
            width: 32,
            height: 32,
            colorFilter: const ColorFilter.mode(azulCobalto, BlendMode.srcIn),
          ),
          primeiraTag: '3+ Jogadores',
          iconePrimeiraTag: Icons.groups_rounded,
          segundaTag: 'Sem Falar',
          iconeSegundaTag: Icons.mic_off_rounded,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const GameConfigScreen(gameTitle: 'Mímica'),
              ),
            );
          },
        ),
        GameCard(
          title: 'Quem Sou Eu?',
          description: 'Coloque na testa e adivinhe com as dicas da galera!',
          leadingIcon: SvgPicture.asset(
            'assets/icons/face.svg',
            width: 32,
            height: 32,
            colorFilter: const ColorFilter.mode(azulCobalto, BlendMode.srcIn),
          ),
          primeiraTag: '3 a 10 Jogadores',
          iconePrimeiraTag: Icons.groups_rounded,
          segundaTag: 'Na Testa',
          iconeSegundaTag: Icons.style_outlined,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const GameConfigScreen(gameTitle: 'Quem Sou Eu?'),
              ),
            );
          },
        ),
        GameCard(
          title: 'Bomba Relógio',
          description: 'Fale rápido e passe o celular antes da explosão',
          leadingIcon: SvgPicture.asset(
            'assets/icons/bomb.svg',
            width: 32,
            height: 32,
            colorFilter: const ColorFilter.mode(azulCobalto, BlendMode.srcIn),
          ),
          primeiraTag: '4+ Jogadores',
          iconePrimeiraTag: Icons.groups_rounded,
          segundaTag: 'Passe Rápido',
          iconeSegundaTag: Icons.bolt_rounded,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const GameConfigScreen(gameTitle: 'Bomba Relógio'),
              ),
            );
          },
        ),
        GameCard(
          title: 'O Impostor',
          description: 'Descubra quem não sabe a palavra secreta da rodada',
          leadingIcon: SvgPicture.asset(
            'assets/icons/spy.svg',
            width: 32,
            height: 32,
            colorFilter: const ColorFilter.mode(azulCobalto, BlendMode.srcIn),
          ),
          primeiraTag: '3 a 8 Jogadores',
          iconePrimeiraTag: Icons.groups_rounded,
          segundaTag: 'Papéis Secretos',
          iconeSegundaTag: Icons.visibility_off_outlined,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const GameConfigScreen(gameTitle: 'O Impostor'),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: const PlayzzoAppBar(),
      body: _buildConteudoAba(),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _indiceAtual,
        backgroundColor: brancoPuro,
        selectedItemColor: azulCobalto,
        unselectedItemColor: azulMarinho.withOpacity(0.55),
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
        onTap: (index) {
          setState(() {
            _indiceAtual = index;
          });
          if (index == 1) {
            _carregarHistorico();
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.sports_esports_rounded),
            label: 'Jogos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_rounded),
            label: 'Histórico',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}