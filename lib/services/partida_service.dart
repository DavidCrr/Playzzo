import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playzzo/models/palavra.dart';
import 'package:playzzo/models/rodada_jogada.dart';
import 'package:playzzo/services/auth_service.dart';

class PartidaService {
  static SupabaseClient get _supabase => Supabase.instance.client;

  static String? _obterUsuarioId() {
    final idAuth = _supabase.auth.currentUser?.id;
    if (idAuth != null && idAuth.isNotEmpty) return idAuth;
    return AuthService.usuarioAtual?.id;
  }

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
    int? temaId,
    String? temaLivre,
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

      final usuarioId = _obterUsuarioId();
      final dadosPartida = {
        'jogo_id': jogo['id'],
        if (temaId != null) 'tema_id': temaId,
        if (temaLivre != null) 'tema_livre': temaLivre,
        'quantidade_participantes': participantes.length,
        'limite_rodadas': limiteRodadas,
        if (usuarioId != null) 'usuario_id': usuarioId,
      };

      final partida = await _supabase
          .from('partida')
          .insert(dadosPartida)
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
              if (r.palavraId != null) 'palavra_id': r.palavraId,
              'participante_vez_id': participanteId,
              'numero': i + 1,
            })
            .select('id')
            .single();
        final int rodadaId = rodada['id'];

        // 9b e 9c. Registra participantes e pontos da rodada
        if (r.pontosPorJogador != null) {
          // Modo multi-jogador (Impostor e Bomba Relógio): vários participam/pontuam na mesma rodada
          final agora = DateTime.now().toIso8601String();
          await _supabase.from('rodada_participante').insert([
            for (final idx in r.pontosPorJogador!.keys)
              {
                'rodada_id': rodadaId,
                'participante_id': idsParticipantes[idx],
                if (r.indiceImpostor != null) ...{
                  'papel': idx == r.indiceImpostor ? 'IMPOSTOR' : 'JOGADOR',
                  'ordem_revelacao': idx + 1,
                  'voto_em_participante_id': idsParticipantes[
                      r.indiceAcusado != null && r.indiceAcusado != idx
                          ? r.indiceAcusado!
                          : (idx + 1) % idsParticipantes.length],
                  'data_voto': agora,
                },
              },
          ]);

          final lancamentos = [
            for (final entry in r.pontosPorJogador!.entries)
              if (entry.value > 0)
                {
                  'rodada_id': rodadaId,
                  'participante_id': idsParticipantes[entry.key],
                  'pontos': entry.value,
                  'motivo': r.motivo,
                },
          ];
          if (lancamentos.isNotEmpty) {
            await _supabase.from('pontuacao').insert(lancamentos);
          }
        } else {
          // Modo 1 jogador por rodada (Quem Sou Eu e Mímica): comportamento original preservado
          await _supabase.from('rodada_participante').insert({
            'rodada_id': rodadaId,
            'participante_id': participanteId,
          });

          if (r.pontos > 0) {
            await _supabase.from('pontuacao').insert({
              'rodada_id': rodadaId,
              'participante_id': participanteId,
              'pontos': r.pontos,
              'motivo': r.motivo,
            });
          }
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
      throw ErroApi('Não foi possível salvar a partida: $e');
    }
  }

  static Future<List> buscarHistoricoPartidas() async {
    try {
      final usuarioId = _obterUsuarioId();
      if (usuarioId == null || usuarioId.isEmpty) {
        return [];
      }

      final linhas = await _supabase
          .from('partida')
          .select('id, limite_rodadas, data_fim, jogo(nome)')
          .eq('usuario_id', usuarioId)
          .eq('status', 'ENCERRADA')
          .order('id', ascending: false);

      final historico = [];

      for (final rawPartida in linhas) {
        final partida = rawPartida as Map;
        final partidaId = partida['id'];
        final jogoMap = partida['jogo'] as Map?;
        final nomeJogo = (jogoMap?['nome'] ?? 'Jogo').toString();

        final participantesLinhas = await _supabase
            .from('participante')
            .select('id, nome, ordem')
            .eq('partida_id', partidaId)
            .order('ordem');

        final pontosPorId = {};
        final nomesParticipantes = [];

        for (final rawP in participantesLinhas) {
          final p = rawP as Map;
          final pid = p['id'];
          final nome = (p['nome'] ?? '').toString();
          pontosPorId[pid] = 0;
          nomesParticipantes.add(nome);
        }

        final rodadasLinhas = await _supabase
            .from('rodada')
            .select('id')
            .eq('partida_id', partidaId);

        final idsRodadas = [
          for (final rawR in rodadasLinhas) (rawR as Map)['id'],
        ];

        if (idsRodadas.isNotEmpty) {
          final pontuacoesLinhas = await _supabase
              .from('pontuacao')
              .select('participante_id, pontos')
              .inFilter('rodada_id', idsRodadas);

          for (final rawPt in pontuacoesLinhas) {
            final pt = rawPt as Map;
            final pid = pt['participante_id'];
            final pts = (pt['pontos'] as int?) ?? 0;
            if (pontosPorId.containsKey(pid)) {
              pontosPorId[pid] = (pontosPorId[pid] as int) + pts;
            }
          }
        }

        final ranking = [];
        for (final rawP in participantesLinhas) {
          final p = rawP as Map;
          final pid = p['id'];
          final nome = (p['nome'] ?? '').toString();
          ranking.add({
            'nome': nome,
            'pontos': (pontosPorId[pid] as int?) ?? 0,
          });
        }

        ranking.sort(
          (a, b) =>
              ((b as Map)['pontos'] as int).compareTo((a as Map)['pontos'] as int),
        );

        final maiorPontuacao = ranking.isEmpty
            ? 0
            : ((ranking.first as Map)['pontos'] as int);
        final vencedores = [
          for (final item in ranking)
            if (((item as Map)['pontos'] as int) == maiorPontuacao &&
                maiorPontuacao > 0)
              (item as Map)['nome'].toString(),
        ];

        historico.add({
          'jogo': nomeJogo,
          'participantes': nomesParticipantes,
          'vencedores': vencedores,
          'pontuacaoVencedor': maiorPontuacao,
        });
      }

      return historico;
    } catch (e) {
      debugPrint('ERRO SUPABASE: $e');
      throw ErroApi('Não foi possível carregar o histórico: $e');
    }
  }
}