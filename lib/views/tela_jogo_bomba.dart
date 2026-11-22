import 'dart:async';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/resultado_jogo.dart';
import '../models/setup_jogo_impostor_model.dart';
import 'tela_ranking.dart';

const Color _azulPrimario = Color(0xFF1A4B9F);
const Color _azulEscuro = Color(0xFF0A1B3F);
const Color _azulClaro = Color(0xFF72BBE0);
const Color _fundoCampo = Color(0xFFF0F7FB);
const Color _rosa = Color(0xFFF07A9A);
const Color _rosaClaro = Color(0xFFFFF0F3);
const Color _borda = Color(0xFFE2EDF5);
const Color _cinzaTexto = Color(0xFF434652);

enum FaseBomba {
  pronto, // Aguardando armar a bomba
  contando, // Tic-tac rolando, celular passando de mão em mão
  explodiu, // Fim da rodada
}

/// Tela de Gameplay do jogo **Bomba Relógio** (Passe & Jogue).
class TelaJogoBomba extends StatefulWidget {
  const TelaJogoBomba({super.key});

  @override
  State<TelaJogoBomba> createState() => _TelaJogoBombaState();
}

class _TelaJogoBombaState extends State<TelaJogoBomba> with WidgetsBindingObserver {
  // Tempo secreto sorteado a cada rodada
  static const int _tempoMinimoMs = 20000;
  static const int _tempoMaximoMs = 60000;
  // O tic-tac só acelera nos últimos 10 segundos
  static const int _inicioAceleracaoMs = 10000;

  final Random _random = Random();
  final AudioPlayer _somTic = AudioPlayer();
  final AudioPlayer _somExplosao = AudioPlayer();
  Timer? _timer;

  FaseBomba _fase = FaseBomba.pronto;
  int _rodadaAtual = 1;
  int _indiceAtual = 0;
  int _msRestantes = 0;
  bool _pausado = false;
  bool _somLigado = true;
  bool _batidaTic = true; // Alterna tic/tac e o pulso da bomba
  late List<int> _explosoes; // Quantas vezes cada jogador explodiu

  // Banco local de categorias (até integrar com o Supabase)
  final List<String> _categorias = [
    'Coisas da geladeira',
    'Marcas de carro',
    'Frutas',
    'Animais',
    'Times de futebol',
    'Países',
    'Profissões',
    'Coisas da praia',
    'Comidas de festa',
    'Objetos da escola',
    'Cantores e bandas',
    'Partes do corpo',
  ];

  String get _categoriaAtual => _categorias[(_rodadaAtual - 1) % _categorias.length];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) _somTic.setPlayerMode(PlayerMode.lowLatency);
    _categorias.shuffle(_random);

    final jogadores = Provider.of<SetupState>(context, listen: false).jogadores;
    final indiceAnfitriao = jogadores.indexWhere((p) => p.isHost);
    _explosoes = List.filled(jogadores.length, 0);
    _indiceAtual = indiceAnfitriao >= 0 ? indiceAnfitriao : 0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _somTic.dispose();
    _somExplosao.dispose();
    super.dispose();
  }

  /// Pausa automaticamente se o app for para segundo plano
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _fase == FaseBomba.contando && !_pausado) {
      _alternarPausa();
    }
  }

  // =========================================================================
  // LÓGICA DO TIMER SECRETO
  // =========================================================================
  void _iniciarRodada() {
    _msRestantes = _tempoMinimoMs + _random.nextInt(_tempoMaximoMs - _tempoMinimoMs + 1);
    setState(() {
      _fase = FaseBomba.contando;
      _pausado = false;
    });
    _tocarTic();
    _agendarProximoTic();
  }

  /// 1 batida por segundo; nos últimos 10s acelera de 1000ms até 150ms
  int get _intervaloAtual {
    if (_msRestantes > _inicioAceleracaoMs) return 1000;
    return (150 + 850 * _msRestantes / _inicioAceleracaoMs).round();
  }

  void _agendarProximoTic() {
    _timer?.cancel();
    final intervalo = min(_intervaloAtual, max(_msRestantes, 1));
    _timer = Timer(Duration(milliseconds: intervalo), () {
      _msRestantes -= intervalo;
      if (_msRestantes <= 0) {
        _explodir();
        return;
      }
      _tocarTic();
      _agendarProximoTic();
    });
  }

  void _tocarTic() {
    if (!mounted) return;
    setState(() => _batidaTic = !_batidaTic);
    if (_somLigado) {
      _somTic.play(AssetSource(_batidaTic ? 'sons/tic.wav' : 'sons/tac.wav'));
    }
  }

  void _passarBomba(int totalJogadores) {
    HapticFeedback.lightImpact();
    setState(() => _indiceAtual = (_indiceAtual + 1) % totalJogadores);
  }

  void _alternarPausa() {
    if (_pausado) {
      setState(() => _pausado = false);
      _agendarProximoTic();
    } else {
      _timer?.cancel();
      _somTic.stop();
      setState(() => _pausado = true);
    }
  }

  void _explodir() {
    _timer?.cancel();
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    if (_somLigado) _somExplosao.play(AssetSource('sons/explosao.wav'));
    setState(() {
      _explosoes[_indiceAtual]++;
      _fase = FaseBomba.explodiu;
    });
  }

  /// Quem explodiu começa a próxima rodada (o índice atual não muda)
  void _proximaRodada(SetupState setup) {
    if (_rodadaAtual >= setup.rodadasSelecionadas) {
      _irParaRanking(setup);
      return;
    }
    _somExplosao.stop();
    setState(() {
      _rodadaAtual++;
      _fase = FaseBomba.pronto;
    });
  }

  void _irParaRanking(SetupState setup) {
    final jogadores = setup.jogadores;
    final totalRodadas = setup.rodadasSelecionadas;
    final menosExplosoes = _explosoes.reduce(min);
    final indicePerdedor = _explosoes.indexOf(_explosoes.reduce(max));

    final ranking = [
      for (int i = 0; i < jogadores.length; i++)
        JogadorPontuacao(
          nome: jogadores[i].name,
          pontos: (totalRodadas - _explosoes[i]) * 100,
          detalhe: _explosoes[i] == 0 ? 'Nunca explodiu' : 'Explodiu ${_explosoes[i]}x',
          destaqueVencedor: _explosoes[i] == menosExplosoes,
        ),
    ];

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => TelaRanking(
          resultado: ResultadoPartida(
            nomeJogo: 'Bomba Relógio',
            prenda: setup.desafioAtivo ? setup.penalidade : null,
            nomePerdedorPrenda: jogadores[indicePerdedor].name,
            ranking: ranking,
            onJogarNovamente: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const TelaJogoBomba()),
              );
            },
            onVoltarMenu: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // INTERFACE
  // =========================================================================
  @override
  Widget build(BuildContext context) {
    final setup = Provider.of<SetupState>(context);
    final jogadores = setup.jogadores;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _azulEscuro),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer, color: _azulPrimario, size: 26),
            SizedBox(width: 8),
            Text(
              'BOMBA RELÓGIO',
              style: TextStyle(color: _azulPrimario, fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_somLigado ? Icons.volume_up : Icons.volume_off, color: _azulPrimario),
            onPressed: () {
              setState(() => _somLigado = !_somLigado);
              if (!_somLigado) _somTic.stop();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: _chipRodada(setup.rodadasSelecionadas)),
              const SizedBox(height: 16),
              _cardJogadorAtual(jogadores),
              const SizedBox(height: 28),
              _bomba(),
              const SizedBox(height: 28),
              _cardCategoria(),
              const SizedBox(height: 16),
              if (_fase != FaseBomba.explodiu) ...[
                _filaPassagem(jogadores),
                const SizedBox(height: 24),
              ],
              ..._botoes(setup, jogadores),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipRodada(int totalRodadas) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: _rosaClaro,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _rosa.withValues(alpha: 0.4)),
      ),
      child: Text(
        'RODADA $_rodadaAtual DE $totalRodadas',
        style: const TextStyle(
          color: _azulEscuro,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _cardJogadorAtual(List<Player> jogadores) {
    final explodiu = _fase == FaseBomba.explodiu;
    final rotulo = switch (_fase) {
      FaseBomba.pronto => 'COMEÇA COM',
      FaseBomba.contando => 'NA MÃO DE',
      FaseBomba.explodiu => 'EXPLODIU NA MÃO DE',
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: explodiu ? _rosaClaro : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: explodiu ? _rosa : _azulClaro, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            rotulo,
            style: TextStyle(
              color: explodiu ? _rosa : _cinzaTexto,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            jogadores[_indiceAtual].name,
            style: const TextStyle(color: _azulEscuro, fontSize: 28, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _bomba() {
    final explodiu = _fase == FaseBomba.explodiu;
    final ativa = _fase == FaseBomba.contando && !_pausado;
    final status = switch (_fase) {
      FaseBomba.pronto => 'Pronta para armar',
      FaseBomba.contando => _pausado ? 'PAUSADO' : 'Tempo secreto ativo',
      FaseBomba.explodiu => 'BOOM!',
    };

    return Column(
      children: [
        AnimatedScale(
          scale: ativa && _batidaTic ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              color: explodiu ? _rosa : _azulEscuro,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (explodiu ? _rosa : _azulPrimario).withValues(alpha: 0.35),
                  blurRadius: 30,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: Icon(
              explodiu ? Icons.flash_on : Icons.local_fire_department,
              color: explodiu ? Colors.white : _rosa,
              size: 64,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          status,
          style: TextStyle(
            color: explodiu ? _rosa : _cinzaTexto,
            fontSize: explodiu ? 24 : 13,
            fontWeight: explodiu ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _cardCategoria() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _fundoCampo,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borda),
      ),
      child: Column(
        children: [
          const Text(
            'CATEGORIA',
            style: TextStyle(
              color: _azulPrimario,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _categoriaAtual,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _azulEscuro, fontSize: 22, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  /// Fila horizontal começando por quem está com a bomba
  Widget _filaPassagem(List<Player> jogadores) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: jogadores.length,
        separatorBuilder: (context, index) => const Icon(Icons.chevron_right, color: _azulClaro),
        itemBuilder: (context, posicao) {
          final indice = (_indiceAtual + posicao) % jogadores.length;
          final atual = posicao == 0;
          final proximo = posicao == 1;
          return Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: atual ? _rosaClaro : (proximo ? _fundoCampo : Colors.white),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: atual ? _rosa : (proximo ? _azulClaro : _borda)),
            ),
            child: Text(
              jogadores[indice].name,
              style: TextStyle(
                color: atual || proximo ? _azulEscuro : _cinzaTexto,
                fontWeight: atual || proximo ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _botoes(SetupState setup, List<Player> jogadores) {
    final estiloBotao = ElevatedButton.styleFrom(
      backgroundColor: _azulPrimario,
      foregroundColor: Colors.white,
      disabledBackgroundColor: _borda,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    const estiloTexto = TextStyle(fontSize: 16, fontWeight: FontWeight.bold);

    switch (_fase) {
      case FaseBomba.pronto:
        return [
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _iniciarRodada,
              style: estiloBotao,
              icon: const Icon(Icons.play_arrow),
              label: const Text('ARMAR BOMBA', style: estiloTexto),
            ),
          ),
        ];

      case FaseBomba.contando:
        final proximo = jogadores[(_indiceAtual + 1) % jogadores.length].name;
        return [
          SizedBox(
            height: 70,
            child: ElevatedButton(
              onPressed: _pausado ? null : () => _passarBomba(jogadores.length),
              style: estiloBotao,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('FALEI! PASSAR', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('Para $proximo', style: const TextStyle(fontSize: 12, color: _azulClaro)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _alternarPausa,
              style: OutlinedButton.styleFrom(
                foregroundColor: _azulEscuro,
                side: const BorderSide(color: _azulClaro),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: Icon(_pausado ? Icons.play_circle : Icons.pause_circle, color: _azulPrimario),
              label: Text(_pausado ? 'Continuar' : 'Pausar'),
            ),
          ),
        ];

      case FaseBomba.explodiu:
        final ultimaRodada = _rodadaAtual >= setup.rodadasSelecionadas;
        return [
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              onPressed: () => _proximaRodada(setup),
              style: estiloBotao,
              icon: Icon(ultimaRodada ? Icons.emoji_events : Icons.replay),
              label: Text(ultimaRodada ? 'Ver Pódio' : 'Próxima Rodada', style: estiloTexto),
            ),
          ),
        ];
    }
  }
}
