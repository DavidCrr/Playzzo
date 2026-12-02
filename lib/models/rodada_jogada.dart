// Uma rodada jogada na partida.
// Fica guardada na memória e é gravada no banco quando o jogo termina.
class RodadaJogada {
  final int? palavraId; // id da palavra no banco (null em jogos com tema_livre, ex.: Bomba Relógio)
  final int indiceJogador; // posição do jogador da vez na lista de participantes (0, 1, 2...)
  final String resultado; // 'ACERTOU', 'PULOU' ou 'TEMPO_ESGOTADO'
  final int pontos; // pontos do jogador da vez (usado quando só 1 jogador pontua)
  final Map<int, int>? pontosPorJogador; // opcional: pontos de vários jogadores na mesma rodada
  final String motivo; // descrição gravada na tabela pontuacao
  final int? indiceImpostor; // opcional (Impostor): índice de quem era o impostor
  final int? indiceAcusado; // opcional (Impostor): índice de quem a mesa acusou

  RodadaJogada({
    this.palavraId,
    required this.indiceJogador,
    required this.resultado,
    required this.pontos,
    this.pontosPorJogador,
    this.motivo = 'Acertou a palavra',
    this.indiceImpostor,
    this.indiceAcusado,
  });
}
