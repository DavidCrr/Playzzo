import 'package:flutter/material.dart';
import 'package:playzzo/services/auth_service.dart';
import 'package:playzzo/services/partida_service.dart';

const Color azulCobalto = Color(0xFF1A4B9F);
const Color azulCeleste = Color(0xFF72BBE0);
const Color brancoPuro = Color(0xFFFFFFFF);
const Color azulMarinho = Color(0xFF0A1B3F);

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

class TelaHistorico extends StatefulWidget {
  const TelaHistorico({Key? key}) : super(key: key);

  @override
  State<TelaHistorico> createState() => _TelaHistoricoState();
}

class _TelaHistoricoState extends State<TelaHistorico> {
  List _partidasHistorico = [];
  bool _carregandoHistorico = true;
  String? _erroHistorico;

  @override
  void initState() {
    super.initState();
    _carregarHistorico();
  }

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

  @override
  Widget build(BuildContext context) {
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
}