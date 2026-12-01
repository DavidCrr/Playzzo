import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:playzzo/models/palavra.dart';
import 'package:playzzo/models/rodada_jogada.dart';
import 'package:playzzo/services/auth_service.dart';
import 'package:playzzo/services/partida_service.dart';
import 'package:playzzo/views/tela_selecao_jogo.dart';
import 'package:playzzo/widgets/playzzo_app_bar.dart';


const Color azulCobalto = Color(0xFF1A4B9F);
const Color azulCeleste = Color(0xFF72BBE0);
const Color brancoPuro = Color(0xFFFFFFFF);
const Color azulMarinho = Color(0xFF0A1B3F);
const Color rosaCoral = Color(0xFFF07A9A);
const Color rosaVibrante = Color(0xFFE84A78);

class MimicaGameScreen extends StatefulWidget {
  final List<String> participantes;
  final String tempoSelecionado;
  final String tema;
  final int? temaId;
  final int limiteRodadas;

  const MimicaGameScreen({
    Key? key,
    required this.participantes,
    required this.tempoSelecionado,
    required this.tema,
    this.temaId,
    this.limiteRodadas = 10,
  }) : super(key: key);

  @override
  State<MimicaGameScreen> createState() => _MimicaGameScreenState();
}

class _MimicaGameScreenState extends State<MimicaGameScreen> {
  final Random _random = Random();
  final Map _pontuacoes = {};
  final List _rodadasJogadas = [];

  List _palavrasDoTema = [];
  List _palavrasRestantes = [];
  int? _temaIdAtivo;
  String _temaAtivo = '';
  Palavra? _palavraAtual;
  String? _mensagemErroBanco;
  bool _carregandoDados = true;
  bool _salvandoPartida = false;
  bool _partidaEncerrada = false;
  String _statusSalvamentoFinal = '';
  bool _palavraVisivel = false;
  int _rodadaAtual = 1;
  int _indiceJogadorAtual = 0;
  late int _tempoInicialSegundos;
  late int _segundosRestantes;
  Timer? _timer;
  bool _rodando = false;

  int _extrairSegundos(String textoTempo) {
    if (textoTempo.contains('30')) return 30;
    if (textoTempo.contains('90')) return 90;
    return 60;
  }

  Future<void> _carregarTemaEPalavrasDoBanco() async {
    try {
      final nomeTemaResolvido =
          widget.tema.trim().isNotEmpty ? widget.tema.trim() : 'Geral';
      final temaIdResolvido = widget.temaId ??
          await PartidaService.buscarTemaId('MIMICA', nomeTemaResolvido);

      final palavras = await PartidaService.buscarPalavras(temaIdResolvido);

      _temaIdAtivo = temaIdResolvido;
      _temaAtivo = nomeTemaResolvido;
      _palavrasDoTema = palavras;

      if (_palavrasDoTema.isEmpty) {
        _mensagemErroBanco =
            'Nenhuma palavra ativa encontrada para o tema "$_temaAtivo".';
      } else {
        _palavrasRestantes = List.from(_palavrasDoTema)..shuffle(_random);
        _sortearNovaPalavra();
      }
    } on ErroApi catch (e) {
      _mensagemErroBanco = e.mensagem;
    } catch (e) {
      _mensagemErroBanco = 'Erro ao carregar dados da partida: $e';
    }

    if (mounted) {
      setState(() {
        _carregandoDados = false;
      });
    }
  }

  void _sortearNovaPalavra() {
    if (_palavrasDoTema.isEmpty) {
      _palavraAtual = null;
      return;
    }

    if (_palavrasRestantes.isEmpty) {
      _palavrasRestantes = List.from(_palavrasDoTema)..shuffle(_random);
    }

    final palavraAnteriorId = _palavraAtual?.id;
    var escolhida = _palavrasRestantes.removeLast() as Palavra;

    if (escolhida.id == palavraAnteriorId && _palavrasRestantes.isNotEmpty) {
      final alternativa = _palavrasRestantes.removeLast() as Palavra;
      _palavrasRestantes.add(escolhida);
      escolhida = alternativa;
    }

    _palavraAtual = escolhida;
  }

  void _iniciarTurno() {
    if (_rodando || _carregandoDados || _palavraAtual == null) return;
    setState(() {
      _rodando = true;
      _palavraVisivel = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_segundosRestantes > 1) {
        setState(() {
          _segundosRestantes--;
        });
      } else {
        setState(() {
          _segundosRestantes = 0;
          _rodando = false;
        });
        timer.cancel();
        _encerrarRodada(acertou: false, tempoEsgotado: true);
      }
    });
  }

  void _pausarTimer() {
    _timer?.cancel();
    if (mounted) {
      setState(() {
        _rodando = false;
      });
    }
  }

  void _pularPalavra() {
    if (!_rodando || _palavraAtual == null) return;

    _rodadasJogadas.add(
      RodadaJogada(
        palavraId: _palavraAtual!.id,
        indiceJogador: _indiceJogadorAtual,
        resultado: 'PULOU',
        pontos: 0,
      ),
    );

    setState(() {
      _sortearNovaPalavra();
    });
  }

  void _encerrarRodada({
    required bool acertou,
    bool tempoEsgotado = false,
  }) {
    _pausarTimer();

    final mimico = widget.participantes.isNotEmpty
        ? widget.participantes[_indiceJogadorAtual]
        : 'Jogador';

    final palavraTexto = _palavraAtual?.texto ?? '';

    if (_palavraAtual != null) {
      _rodadasJogadas.add(
        RodadaJogada(
          palavraId: _palavraAtual!.id,
          indiceJogador: _indiceJogadorAtual,
          resultado: acertou ? 'ACERTOU' : 'TEMPO_ESGOTADO',
          pontos: acertou ? 100 : 0,
        ),
      );
    }

    if (acertou && widget.participantes.isNotEmpty) {
      setState(() {
        _pontuacoes[mimico] = ((_pontuacoes[mimico] ?? 0) as int) + 100;
      });
    }

    final atingiuLimiteRodadas = _rodadaAtual >= widget.limiteRodadas;

    final mensagem = acertou
        ? '$mimico marcou +100 pontos com a palavra "$palavraTexto".'
        : tempoEsgotado
            ? 'O tempo acabou! A palavra era "$palavraTexto".'
            : 'Rodada encerrada para $mimico.';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: brancoPuro,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            acertou
                ? 'Ponto da Mímica!'
                : tempoEsgotado
                    ? 'Tempo Esgotado'
                    : 'Fim da Rodada',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: azulMarinho,
            ),
          ),
          content: Text(
            mensagem,
            style: const TextStyle(color: azulMarinho),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                if (atingiuLimiteRodadas) {
                  _finalizarESalvarPartida();
                } else {
                  _prepararProximaRodada();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    atingiuLimiteRodadas ? rosaVibrante : azulCobalto,
                foregroundColor: brancoPuro,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                atingiuLimiteRodadas ? 'Finalizar Partida' : 'Próxima Rodada',
              ),
            ),
          ],
        );
      },
    );
  }

  void _prepararProximaRodada() {
    setState(() {
      _rodadaAtual++;
      if (widget.participantes.isNotEmpty) {
        _indiceJogadorAtual =
            (_indiceJogadorAtual + 1) % widget.participantes.length;
      }
      _segundosRestantes = _tempoInicialSegundos;
      _palavraVisivel = false;
      _sortearNovaPalavra();
    });
  }

  void _reiniciarPartidaMesmaConfig() {
    _timer?.cancel();
    setState(() {
      for (final nome in widget.participantes) {
        _pontuacoes[nome] = 0;
      }
      _rodadasJogadas.clear();
      _palavrasRestantes = List.from(_palavrasDoTema)..shuffle(_random);
      _sortearNovaPalavra();
      _palavraVisivel = false;
      _rodadaAtual = 1;
      _indiceJogadorAtual = 0;
      _segundosRestantes = _tempoInicialSegundos;
      _rodando = false;
      _partidaEncerrada = false;
      _statusSalvamentoFinal = '';
    });
  }

  Future<void> _finalizarESalvarPartida() async {
    setState(() {
      _statusSalvamentoFinal = 'Salvando partida...';
      _partidaEncerrada = true;
    });

    String statusSalvamento = 'Partida salva no histórico!';

    try {
      if (_temaIdAtivo == null) {
        statusSalvamento = 'Tema não identificado para salvar a partida.';
      } else {
        final rodadasTipadas = [
          for (final item in _rodadasJogadas) item as RodadaJogada,
        ];

        await PartidaService.salvarPartida(
          codigoJogo: 'MIMICA',
          temaId: _temaIdAtivo!,
          participantes: widget.participantes,
          limiteRodadas: widget.limiteRodadas,
          rodadas: rodadasTipadas,
        );
      }
    } on ErroApi catch (e) {
      statusSalvamento = e.mensagem;
    } catch (e) {
      statusSalvamento = 'Aviso: não foi possível salvar no histórico.';
    }

    if (!mounted) return;

    setState(() {
      _statusSalvamentoFinal = statusSalvamento;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(statusSalvamento)),
    );
  }

  void _mostrarResultadoFinal(String statusSalvamento) {
  setState(() {
    _statusSalvamentoFinal = statusSalvamento;
    _partidaEncerrada = true;
  });
}

  @override
  void initState() {
    super.initState();
    for (final nome in widget.participantes) {
      _pontuacoes[nome] = 0;
    }
    _tempoInicialSegundos = _extrairSegundos(widget.tempoSelecionado);
    _segundosRestantes = _tempoInicialSegundos;
    _temaAtivo = widget.tema;
    _temaIdAtivo = widget.temaId;
    _carregarTemaEPalavrasDoBanco();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jogadorDaVez = widget.participantes.isNotEmpty
        ? widget.participantes[_indiceJogadorAtual]
        : 'Jogador';

  if (_partidaEncerrada) {
      return _buildTelaFimDeJogo();
  }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: azulCobalto,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: brancoPuro),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              'assets/icons/mask.svg',
              width: 24,
              height: 24,
              colorFilter: const ColorFilter.mode(brancoPuro, BlendMode.srcIn),
            ),
            const SizedBox(width: 8),
            const Text(
              'Mímica',
              style: TextStyle(
                color: brancoPuro,
                fontWeight: FontWeight.w900,
                fontSize: 20,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: (_carregandoDados || _salvandoPartida)
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: azulCobalto),
                    if (_salvandoPartida) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Salvando partida no histórico...',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: azulMarinho,
                        ),
                      ),
                    ],
                  ],
                ),
              )
            : _mensagemErroBanco != null
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20.0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: brancoPuro,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _mensagemErroBanco!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: azulMarinho,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _carregandoDados = true;
                                  _mensagemErroBanco = null;
                                });
                                _carregarTemaEPalavrasDoBanco();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: azulCobalto,
                                foregroundColor: brancoPuro,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Tentar Novamente'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final bool telaCompacta = constraints.maxHeight < 680;
                      final double hPad =
                          constraints.maxWidth < 380 ? 16.0 : 24.0;
                      final double vGap = telaCompacta ? 10.0 : 14.0;
                      final double caixaPalavraV = telaCompacta ? 18.0 : 26.0;

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(hPad, 14.0, hPad, 18.0),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight - 32.0,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: brancoPuro,
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: [
                                        BoxShadow(
                                          color: azulCeleste.withOpacity(0.18),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Rodada $_rodadaAtual de ${widget.limiteRodadas} • $_temaAtivo',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: azulCobalto,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Vez de: $jogadorDaVez',
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize:
                                                      telaCompacta ? 16 : 18,
                                                  fontWeight: FontWeight.w900,
                                                  color: azulMarinho,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _segundosRestantes <= 10 &&
                                                    _rodando
                                                ? rosaVibrante.withOpacity(0.16)
                                                : azulCeleste.withOpacity(0.18),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Text(
                                            '${_segundosRestantes}s',
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w900,
                                              color: _segundosRestantes <= 10 &&
                                                      _rodando
                                                  ? rosaVibrante
                                                  : azulMarinho,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: vGap),
                                  Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.all(
                                      telaCompacta ? 18 : 22,
                                    ),
                                    decoration: BoxDecoration(
                                      color: brancoPuro,
                                      borderRadius: BorderRadius.circular(24),
                                      boxShadow: [
                                        BoxShadow(
                                          color: azulCeleste.withOpacity(0.18),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _palavraVisivel
                                              ? 'FAÇA A MÍMICA SEM FALAR'
                                              : 'PASSE O CELULAR PARA $jogadorDaVez'
                                                  .toUpperCase(),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                            color: azulMarinho.withOpacity(0.6),
                                          ),
                                        ),
                                        SizedBox(height: vGap),
                                        Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: caixaPalavraV,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF5F7FA),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                          ),
                                          child: Text(
                                            _palavraVisivel
                                                ? (_palavraAtual?.texto ?? '')
                                                : '• • • • •',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: telaCompacta ? 22 : 26,
                                              fontWeight: FontWeight.w900,
                                              color: azulMarinho,
                                            ),
                                          ),
                                        ),
                                        if (!_rodando) ...[
                                          SizedBox(height: vGap + 4),
                                          SizedBox(
                                            width: double.infinity,
                                            height: 48,
                                            child: ElevatedButton.icon(
                                              onPressed: _iniciarTurno,
                                              icon: const Icon(
                                                Icons.play_arrow_rounded,
                                              ),
                                              label: const Text(
                                                'Revelar e Iniciar Tempo',
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 14,
                                                ),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: azulCobalto,
                                                foregroundColor: brancoPuro,
                                                elevation: 0,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                children: [
                                  SizedBox(height: vGap),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: brancoPuro,
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: [
                                        BoxShadow(
                                          color: azulCeleste.withOpacity(0.14),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Placar (${widget.limiteRodadas} rodadas)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: azulMarinho.withOpacity(0.7),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children:
                                              widget.participantes.map((nome) {
                                            final pts =
                                                (_pontuacoes[nome] ?? 0) as int;
                                            final ativo = nome == jogadorDaVez;
                                            return Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: ativo
                                                    ? azulCobalto
                                                    : azulCeleste
                                                        .withOpacity(0.18),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '$nome: $pts',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: ativo
                                                      ? brancoPuro
                                                      : azulMarinho,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: vGap),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 50,
                                          child: OutlinedButton(
                                            onPressed:
                                                _rodando ? _pularPalavra : null,
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: azulMarinho,
                                              side: BorderSide(
                                                color: _rodando
                                                    ? azulCobalto
                                                    : azulCobalto
                                                        .withOpacity(0.3),
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ),
                                            child: const Text(
                                              'Pular',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        flex: 2,
                                        child: SizedBox(
                                          height: 50,
                                          child: ElevatedButton(
                                            onPressed: _rodando
                                                ? () => _encerrarRodada(
                                                      acertou: true,
                                                    )
                                                : null,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: _rodando
                                                  ? rosaVibrante
                                                  : rosaCoral.withOpacity(0.45),
                                              foregroundColor: brancoPuro,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ),
                                            child: const Text(
                                              'Acertaram!',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
  
  Widget _buildTelaFimDeJogo() {
    final entradas = [];
    for (final nome in widget.participantes) {
      entradas.add({
        'nome': nome,
        'pontos': (_pontuacoes[nome] ?? 0) as int,
      });
    }

    entradas.sort(
      (a, b) =>
          ((b as Map)['pontos'] as int).compareTo((a as Map)['pontos'] as int),
    );

    final primeiro = entradas.isNotEmpty ? entradas[0] as Map : null;
    final segundo = entradas.length > 1 ? entradas[1] as Map : null;
    final terceiro = entradas.length > 2 ? entradas[2] as Map : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: const PlayzzoAppBar(),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: azulCeleste.withOpacity(0.22),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'MÍMICA',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: azulCobalto,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.emoji_events_rounded, color: Color(0xFFE5A93C), size: 28),
              SizedBox(width: 8),
              Text(
                'FIM DE JOGO!',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: azulMarinho,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Confira a classificação final da rodada',
              style: TextStyle(
                fontSize: 13,
                color: azulMarinho.withOpacity(0.65),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            decoration: BoxDecoration(
              color: brancoPuro,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: azulCeleste.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (segundo != null)
                  _blocoPodio(
                    posicao: '2º',
                    nome: segundo['nome'].toString(),
                    pontos: segundo['pontos'] as int,
                    alturaBarra: 64,
                    corBarra: azulCeleste.withOpacity(0.35),
                    corCirculo: azulCeleste.withOpacity(0.45),
                    destaque: false,
                  )
                else
                  const SizedBox(width: 72),
                if (primeiro != null)
                  _blocoPodio(
                    posicao: '1º',
                    nome: primeiro['nome'].toString(),
                    pontos: primeiro['pontos'] as int,
                    alturaBarra: 96,
                    corBarra: azulCobalto,
                    corCirculo: azulCobalto,
                    destaque: true,
                  ),
                if (terceiro != null)
                  _blocoPodio(
                    posicao: '3º',
                    nome: terceiro['nome'].toString(),
                    pontos: terceiro['pontos'] as int,
                    alturaBarra: 52,
                    corBarra: azulCeleste.withOpacity(0.28),
                    corCirculo: rosaCoral.withOpacity(0.35),
                    destaque: false,
                  )
                else
                  const SizedBox(width: 72),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Classificação Geral',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: azulMarinho,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < entradas.length; i++) ...[
            Builder(
              builder: (context) {
                final item = entradas[i] as Map;
                final nome = item['nome'].toString();
                final pts = item['pontos'] as int;
                final acertos = (pts / 100).round();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: brancoPuro,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: i == 0
                          ? const Color(0xFFE5A93C).withOpacity(0.55)
                          : azulCeleste.withOpacity(0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: i == 0
                            ? const Color(0xFFE5A93C).withOpacity(0.22)
                            : azulCeleste.withOpacity(0.2),
                        child: Text(
                          '${i + 1}º',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: azulMarinho,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nome,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: azulMarinho,
                              ),
                            ),
                            Text(
                              '$acertos acerto(s)',
                              style: TextStyle(
                                fontSize: 12,
                                color: azulMarinho.withOpacity(0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: azulCeleste.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$pts pts',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: azulCobalto,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _reiniciarPartidaMesmaConfig,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text(
                'Jogar Novamente',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: azulCobalto,
                foregroundColor: brancoPuro,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (context) => const GameSelectionScreen(),
                  ),
                  (route) => false,
                );
              },
              icon: const Icon(Icons.grid_view_rounded),
              label: const Text(
                'Escolher Outro Jogo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: brancoPuro,
                foregroundColor: azulMarinho,
                side: BorderSide(color: azulCeleste.withOpacity(0.45)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocoPodio({
    required String posicao,
    required String nome,
    required int pontos,
    required double alturaBarra,
    required Color corBarra,
    required Color corCirculo,
    required bool destaque,
  }) {
    final inicial = nome.isNotEmpty ? nome[0].toUpperCase() : '?';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (destaque)
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFE5A93C), size: 22),
          ),
        CircleAvatar(
          radius: destaque ? 26 : 20,
          backgroundColor: corCirculo,
          child: Text(
            inicial,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: destaque ? 18 : 14,
              color: destaque ? brancoPuro : azulMarinho,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          nome,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: azulMarinho,
          ),
        ),
        Text(
          '$pontos pts',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: destaque ? azulCobalto : azulMarinho.withOpacity(0.65),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: destaque ? 76 : 64,
          height: alturaBarra,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: corBarra,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            posicao,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: destaque ? 16 : 14,
              color: destaque ? brancoPuro : azulMarinho.withOpacity(0.75),
            ),
          ),
        ),
      ],
    );
  }
}
