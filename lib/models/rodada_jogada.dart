// Uma carta jogada na partida.
// Fica guardada na memória e é gravada no banco quando o jogo termina.
class RodadaJogada {
  final int palavraId; // id da palavra no banco
  final int indiceJogador; // posição do jogador na lista de participantes (0, 1, 2...)
  final String resultado; // 'ACERTOU', 'PULOU' ou 'TEMPO_ESGOTADO'
  final int pontos; // 100 se acertou, 0 nos outros casos

  RodadaJogada({
    required this.palavraId,
    required this.indiceJogador,
    required this.resultado,
    required this.pontos,
  });
}
