import 'dart:async'; // necessário para o Timer (cronômetro)
import 'package:flutter/material.dart';
import 'package:playzzo/widgets/playzzo_app_bar.dart';
import 'package:playzzo/models/palavra.dart';
import 'package:playzzo/models/rodada_jogada.dart';
import 'package:playzzo/services/auth_service.dart'; // ErroApi
import 'package:playzzo/services/partida_service.dart';
import '../models/resultado_jogo.dart';
import 'tela_ranking.dart';

const Color _azulPrimario = Color(0xFF1A4B9F);
const Color _azulEscuro = Color(0xFF0A1B3F);
const Color _fundoCampo = Color(0xFFF0F7FB);
const Color _rosa = Color(0xFFF08BA0);

const String _codigoJogo = 'QUEM_SOU_EU'; // código do jogo na tabela "jogo"

class TelaQuemSouEu extends StatefulWidget {
  // Dados que vêm da tela de configuração (os mesmos da Mímica)
  final List<String> participantes; // nomes digitados, anfitrião incluído
  final String tempoSelecionado; // ex.: 'Médio - 60 seg'
  final String tema; // ex.: 'Personagens'
  final int? temaId; // id do tema no banco (se vier nulo, buscamos pelo nome)
  final int limiteRodadas; // máximo de cartas da partida

  const TelaQuemSouEu({
    super.key,
    required this.participantes,
    required this.tempoSelecionado,
    required this.tema,
    this.temaId,
    this.limiteRodadas = 10,
  });

  @override
  State<TelaQuemSouEu> createState() => _TelaQuemSouEuState();
}

class _TelaQuemSouEuState extends State<TelaQuemSouEu> {
  // Palavras do tema, carregadas do banco
  List<Palavra> _palavras = [];
  int? _temaId;
  bool _carregando = true;

  int _indice = 0; // qual carta está aparecendo
  late List<int> _pontos; // pontos de cada jogador (mesma posição da lista)
  int _segundos = 0;
  Timer? _timer;

  // true = pausa para o celular passar para o próximo jogador
  // (o cronômetro fica parado e a palavra fica escondida)
  bool _aguardandoJogador = false;

  // Cartas jogadas nesta partida (gravadas no banco no fim do jogo)
  final List<RodadaJogada> _rodadasJogadas = [];

  // =====================================
  // GETTERS (valores calculados)
  // =====================================

  // 'Médio - 60 seg' → 60
  late final int _tempoTotal = _converterTempo(widget.tempoSelecionado);

  Palavra get _palavraAtual => _palavras[_indice];

  // A vez passa para o próximo jogador a cada carta: Ana → Bruno → Carla → Ana...
  int get _indiceJogador => _indice % widget.participantes.length;
  String get _nomeJogador => widget.participantes[_indiceJogador];

  // =====================================
  // CICLO DE VIDA DA TELA
  // =====================================
  @override
  void initState() {
    super.initState();
    _pontos = List<int>.filled(widget.participantes.length, 0);
    _carregarPalavras(); // busca as palavras antes de começar
  }

  @override
  void dispose() {
    _timer?.cancel(); // para o cronômetro ao sair da tela
    super.dispose();
  }

  // =====================================
  // CARREGAR DADOS DO BANCO
  // =====================================
  Future<void> _carregarPalavras() async {
    try {
      final temaId = widget.temaId ??
          await PartidaService.buscarTemaId(_codigoJogo, widget.tema);
      final palavras = await PartidaService.buscarPalavras(temaId);
      if (!mounted) return;

      if (palavras.isEmpty) {
        _sairComErro('Este tema ainda não tem palavras cadastradas.');
        return;
      }

      setState(() {
        _temaId = temaId;
        _palavras = palavras;
        _carregando = false;
      });
      _novaPartida(); // só começa o cronômetro depois de carregar
    } on ErroApi catch (erro) {
      _sairComErro(erro.mensagem);
    }
  }

  void _sairComErro(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem)),
    );
    Navigator.pop(context);
  }

  // 'Médio - 60 seg' → 60 (se não achar número, usa 60)
  int _converterTempo(String texto) {
    final numero = RegExp(r'\d+').firstMatch(texto);
    return int.tryParse(numero?.group(0) ?? '') ?? 60;
  }

  // =====================================
  // LÓGICA DO JOGO
  // =====================================
  void _novaPartida() {
    _palavras.shuffle(); // embaralha as cartas
    _indice = 0;
    _pontos = List<int>.filled(widget.participantes.length, 0);
    _rodadasJogadas.clear();
    _prepararVez(); // o primeiro jogador também pega o celular antes de começar
  }

  // Pausa entre as cartas: para o cronômetro, esconde a palavra e
  // espera o próximo jogador pegar o celular e tocar em "Começar"
  void _prepararVez() {
    _timer?.cancel();
    setState(() {
      _aguardandoJogador = true;
      _segundos = _tempoTotal; // mostra o cronômetro cheio
    });

    showDialog(
      context: context,
      barrierDismissible: false, // só sai tocando no botão
      builder: (contextoDialogo) => AlertDialog(
        title: Text('Vez de $_nomeJogador'),
        content: Text(
          'Passe o celular para $_nomeJogador.\n'
          'Coloque o celular na testa e toque em "Começar".',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(contextoDialogo); // fecha a caixa
              setState(() => _aguardandoJogador = false); // mostra a palavra
              _iniciarCronometro();
            },
            child: const Text('Começar!'),
          ),
        ],
      ),
    );
  }

  // Cada carta (a vez de um jogador) tem o seu próprio tempo
  void _iniciarCronometro() {
    _segundos = _tempoTotal;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _segundos--);
      if (_segundos == 0) _encerrarCarta('TEMPO_ESGOTADO');
    });
  }

  // Fecha a carta atual: guarda o resultado e passa a vez.
  // resultado: 'ACERTOU', 'PULOU' ou 'TEMPO_ESGOTADO' (valores do banco)
  void _encerrarCarta(String resultado) {
    final acertou = resultado == 'ACERTOU';

    _rodadasJogadas.add(RodadaJogada(
      palavraId: _palavraAtual.id,
      indiceJogador: _indiceJogador,
      resultado: resultado,
      pontos: acertou ? 100 : 0,
    ));

    // Acaba quando chega no limite de rodadas ou quando as palavras acabam
    final acabou = _rodadasJogadas.length >= widget.limiteRodadas ||
        _indice == _palavras.length - 1;

    setState(() {
      if (acertou) _pontos[_indiceJogador] += 100;
      if (!acabou) _indice++;
    });

    if (acabou) {
      _fimDeJogo();
    } else {
      _prepararVez(); // pausa para passar o celular ao próximo jogador
    }
  }

  void _fimDeJogo() {
    _timer?.cancel();
    _salvarPartida(); // grava no banco sem travar a tela

    // Ranking com os pontos reais de cada jogador
    final maior = _pontos.reduce((a, b) => a > b ? a : b);
    final ranking = [
      for (var i = 0; i < widget.participantes.length; i++)
        JogadorPontuacao(
          nome: widget.participantes[i],
          pontos: _pontos[i],
          detalhe: '${_pontos[i] ~/ 100} carta(s) acertada(s)',
          destaqueVencedor: maior > 0 && _pontos[i] == maior,
        ),
    ];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TelaRanking(
          resultado: ResultadoPartida(
            nomeJogo: 'Quem Sou Eu?',
            ranking: ranking,
            onJogarNovamente: () {
              Navigator.pop(context); // fecha a tela de ranking
              _novaPartida(); // recomeça o jogo (já abre a pausa do 1º jogador)
            },
            onVoltarMenu: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ),
      ),
    );
  }

  // Grava a partida no Supabase (partida, participantes, rodadas e pontos)
  Future<void> _salvarPartida() async {
    // Pega o "mensageiro" antes: depois do await a tela pode ter mudado
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await PartidaService.salvarPartida(
        codigoJogo: _codigoJogo,
        temaId: _temaId!,
        participantes: widget.participantes,
        limiteRodadas: widget.limiteRodadas,
        rodadas: List.of(_rodadasJogadas), // cópia: "Jogar de novo" limpa a original
      );
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Partida salva no histórico!')),
      );
    } on ErroApi catch (erro) {
      mensageiro.showSnackBar(SnackBar(content: Text(erro.mensagem)));
    }
  }

  // 75 -> "01:15"
  String _formatarTempo(int total) {
    final minutos = total ~/ 60; // divisão inteira
    final segundos = total % 60; // resto da divisão
    return '${minutos.toString().padLeft(2, '0')}:'
        '${segundos.toString().padLeft(2, '0')}';
  }

  // =====================================
  // PEDAÇOS DA TELA
  // =====================================
  Widget _cardBranco({required Widget child, double padding = 12}) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  /*// Quadradinho SIM / NÃO / TALVEZ
  Widget _respostaPermitida(String texto, Color cor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: cor, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            const SizedBox(height: 4),
            Text(
              texto,
              style: TextStyle(color: cor, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }*/

  // Botões PULAR / ACERTOU
  Widget _botaoAcao({
    required String titulo,
    required String subtitulo,
    required IconData icone,
    required Color cor,
    required VoidCallback aoClicar,
  }) {
    return SizedBox(
      height: 70,
      child: ElevatedButton(
        onPressed: aoClicar,
        style: ElevatedButton.styleFrom(
          backgroundColor: cor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icone, size: 18),
                const SizedBox(width: 6),
                Text(
                  titulo,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(subtitulo, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  // =====================================
  // CONSTRUÇÃO DA TELA
  // =====================================
  @override
  Widget build(BuildContext context) {
    // Enquanto as palavras chegam do banco, mostra a bolinha girando
    if (_carregando) {
      return const Scaffold(
        appBar: PlayzzoAppBar(),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: const PlayzzoAppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // =====================================
              // JOGADOR + PONTOS
              // =====================================
              Row(
                children: [
                  Expanded(
                    child: _cardBranco(
                      child: Row(
                        children: [
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Jogador da vez:',
                                  style: TextStyle(
                                    color: _azulPrimario,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  _nomeJogador,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _azulEscuro,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _cardBranco(
                    child: Row(
                      children: [
                        const Icon(Icons.stars, color: _azulPrimario),
                        const SizedBox(width: 6),
                        Text(
                          '${_pontos[_indiceJogador]} pts', // pontos de quem está na vez
                          style: const TextStyle(
                            color: _azulEscuro,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // =====================================
              // CRONÔMETRO
              // =====================================
              Center(
                child: SizedBox(
                  width: 130,
                  height: 130,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: _segundos / _tempoTotal, // de 1.0 até 0.0
                        strokeWidth: 8,
                        backgroundColor: const Color(0xFFE0E6F0),
                        // fica vermelho nos últimos 10 segundos
                        color: _segundos <= 10 ? Colors.red : _azulPrimario,
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _formatarTempo(_segundos),
                            style: const TextStyle(
                              color: _azulEscuro,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'SEGUNDOS',
                            style: TextStyle(
                              color: _azulPrimario,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // =====================================
              // CARTA
              // =====================================
              _cardBranco(
                padding: 24,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _fundoCampo,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.tema.toUpperCase(),
                        style: const TextStyle(
                          color: _azulPrimario,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      // Escondida enquanto o celular passa de mão
                      _aguardandoJogador
                          ? '???'
                          : _palavraAtual.texto.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _azulEscuro,
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),

              const SizedBox(height: 16),

                //Não concordei com essa parte, vou tirar do código, aguardando o restante dos colaboradores darem o aval.
              // =====================================
              // REGRA DE OURO
              // =====================================
              /*_cardBranco(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'REGRA DE OURO DA MESA',
                          style: TextStyle(
                            color: _cinzaTexto,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          ' só ouve:',
                          style: const TextStyle(
                            color: _azulEscuro,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _respostaPermitida('SIM', _azulPrimario),
                        const SizedBox(width: 8),
                        _respostaPermitida('NÃO', _rosa),
                        const SizedBox(width: 8),
                        _respostaPermitida('TALVEZ', Colors.orange),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              */

              // =====================================
              // BOTÕES PULAR / ACERTOU
              // =====================================
              Row(
                children: [
                  Expanded(
                    child: _botaoAcao(
                      titulo: 'PULAR',
                      subtitulo: 'Passar vez (0 pts)',
                      icone: Icons.fast_forward,
                      cor: _rosa,
                      aoClicar: () => _encerrarCarta('PULOU'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _botaoAcao(
                      titulo: 'ACERTOU!',
                      subtitulo: '+100 pontos',
                      icone: Icons.check_circle,
                      cor: _azulPrimario,
                      aoClicar: () => _encerrarCarta('ACERTOU'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}