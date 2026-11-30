import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playzzo/models/palavra.dart';
import 'package:playzzo/models/rodada_jogada.dart';
import 'package:playzzo/services/auth_service.dart';

class PartidaService {
  static SupabaseClient get _supabase => Supabase.instance.client;

  static Future<int> buscarTemaId(String codigoJogo, String nomeTema) async {
    try {
      final tema = await _supabase
          .from('tema')
          .select('id, jogo!inner(codigo)')
          .eq('jogo.codigo', codigoJogo)
          .ilike('nome_tema', nomeTema)
          .eq('ativo', true)
          .single();
      return tema['id'];
    } catch (e) {
      debugPrint('ERRO SUPABASE: $e');
      throw ErroApi('Tema "$nomeTema" não encontrado.');
    }
  }

  static Future<List<Palavra>> buscarPalavras(int temaId) async {
    try {
      final linhas = await _supabase
          .from('palavra')
          .select('id, texto_palavra')
          .eq('tema_id', temaId)
          .eq('ativo', true);

      return [
        for (final linha in linhas)
          Palavra(id: linha['id'], texto: linha['texto_palavra']),
      ];
    } catch (e) {
      debugPrint('ERRO SUPABASE: $e');
      throw ErroApi('Não foi possível carregar as palavras.');
    }
  }

  static Future<void> salvarPartida({
    required String codigoJogo,
    required int temaId,
    required List<String> participantes,
    required int limiteRodadas,
    required List<RodadaJogada> rodadas,
  }) async {
    if (rodadas.isEmpty) return;

    try {
      final jogo = await _supabase
          .from('jogo')
          .select('id')
          .eq('codigo', codigoJogo)
          .single();

      final partida = await _supabase
          .from('partida')
          .insert({
            'jogo_id': jogo['id'],
            'tema_id': temaId,
            'quantidade_participantes': participantes.length,
            'limite_rodadas': limiteRodadas,
          })
          .select('id')
          .single();
      final int partidaId = partida['id'];

      final nomeLogado =
          (AuthService.usuarioAtual?.nome ?? '').trim().toLowerCase();
      var posAnfitriao = participantes.indexWhere(
        (nome) => nome.trim().toLowerCase() == nomeLogado,
      );
      if (posAnfitriao == -1) posAnfitriao = 0;

      await _supabase
          .from('participante')
          .update({'nome': participantes[posAnfitriao]})
          .eq('partida_id', partidaId)
          .eq('ordem', 1);

      final outros = [
        for (var i = 0; i < participantes.length; i++)
          if (i != posAnfitriao) participantes[i],
      ];
      await _supabase.from('participante').insert([
        for (var i = 0; i < outros.length; i++)
          {'partida_id': partidaId, 'nome': outros[i], 'ordem': i + 2},
      ]);

      await _supabase
          .from('partida')
          .update({'status': 'EM_ANDAMENTO'})
          .eq('id', partidaId);

      final linhas = await _supabase
          .from('participante')
          .select('id')
          .eq('partida_id', partidaId)
          .order('ordem');
      final idsPorOrdem = [for (final l in linhas) l['id'] as int];

      final idsParticipantes = [];
      var proximo = 1;
      for (var i = 0; i < participantes.length; i++) {
        if (i == posAnfitriao) {
          idsParticipantes.add(idsPorOrdem[0]);
        } else {
          idsParticipantes.add(idsPorOrdem[proximo]);
          proximo++;
        }
      }

      for (var i = 0; i < rodadas.length; i++) {
        final r = rodadas[i];
        final participanteId = idsParticipantes[r.indiceJogador] as int;

        final rodada = await _supabase
            .from('rodada')
            .insert({
              'partida_id': partidaId,
              'palavra_id': r.palavraId,
              'participante_vez_id': participanteId,
              'numero': i + 1,
            })
            .select('id')
            .single();
        final int rodadaId = rodada['id'];

        await _supabase.from('rodada_participante').insert({
          'rodada_id': rodadaId,
          'participante_id': participanteId,
        });

        if (r.pontos > 0) {
          await _supabase.from('pontuacao').insert({
            'rodada_id': rodadaId,
            'participante_id': participanteId,
            'pontos': r.pontos,
            'motivo': 'Acertou a palavra',
          });
        }

        await _supabase
            .from('rodada')
            .update({'status': 'ENCERRADA', 'resultado': r.resultado})
            .eq('id', rodadaId);
      }

      await _supabase
          .from('partida')
          .update({'status': 'ENCERRADA'})
          .eq('id', partidaId);
    } catch (e) {
      debugPrint('ERRO SUPABASE: $e');
      throw ErroApi('Não foi possível salvar a partida.');
    }
  }
}