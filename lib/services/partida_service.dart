import 'package:supabase_flutter/supabase_flutter.dart';

class PartidaService {
  static Future<int?> salvarResumoPartida({
    required int jogoId,
    required int? temaId,
    required int limiteRodadas,
    required DateTime dataInicioPartida,
    required DateTime dataFimPartida,
    required List<String> participantes,
    required Map pontuacoesFinais,
  }) async {
    final client = Supabase.instance.client;
    final usuarioId = client.auth.currentUser?.id;

    if (usuarioId == null) {
      throw Exception('Usuário não autenticado para salvar a partida.');
    }

    final partidaInsert = await client
        .from('partida')
        .insert({
          'usuario_id': usuarioId,
          'jogo_id': jogoId,
          'tema_id': temaId,
          'tema_livre': null,
          'quantidade_participantes': participantes.length,
          'modo_jogo': 'NORMAL',
          'limite_rodadas': limiteRodadas,
          'status': 'ENCERRADA',
          'data_inicio': dataInicioPartida.toUtc().toIso8601String(),
          'data_fim': dataFimPartida.toUtc().toIso8601String(),
        })
        .select('id')
        .single();

    final partidaMap = partidaInsert as Map;
    final partidaId = partidaMap['id'] is int
        ? partidaMap['id'] as int
        : int.parse(partidaMap['id'].toString());

    final participantesPayload = [];
    for (int i = 0; i < participantes.length; i++) {
      participantesPayload.add({
        'partida_id': partidaId,
        'nome': participantes[i].trim(),
        'ordem': i + 1,
      });
    }

    final participantesInsert = await client
        .from('participante')
        .insert(participantesPayload)
        .select('id, nome');

    final participantesSalvos = participantesInsert as List;

    int totalPontosPartida = 0;
    for (final nome in participantes) {
      final pts = (pontuacoesFinais[nome] ?? 0) as int;
      if (pts > 0) {
        totalPontosPartida += pts;
      }
    }

    if (totalPontosPartida > 0) {
      final rodadaResumoInsert = await client
          .from('rodada')
          .insert({
            'partida_id': partidaId,
            'palavra_id': null,
            'participante_vez_id': null,
            'numero': 1,
            'status': 'ENCERRADA',
            'resultado': 'ACERTOU',
            'data_inicio': dataInicioPartida.toUtc().toIso8601String(),
            'data_fim': dataFimPartida.toUtc().toIso8601String(),
          })
          .select('id')
          .single();

      final rodadaResumoMap = rodadaResumoInsert as Map;
      final rodadaResumoId = rodadaResumoMap['id'] is int
          ? rodadaResumoMap['id'] as int
          : int.parse(rodadaResumoMap['id'].toString());

      for (final rawP in participantesSalvos) {
        final p = rawP as Map;
        final nome = p['nome'].toString();
        final pid =
            p['id'] is int ? p['id'] as int : int.parse(p['id'].toString());
        final pts = (pontuacoesFinais[nome] ?? 0) as int;

        if (pts > 0) {
          await client.from('pontuacao').insert({
            'rodada_id': rodadaResumoId,
            'participante_id': pid,
            'pontos': pts,
            'motivo': 'PONTUACAO_FINAL',
          });
        }
      }
    }

    return partidaId;
  }
}