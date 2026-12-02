import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playzzo/models/palavra.dart';
import 'package:playzzo/models/rodada_jogada.dart';
import 'package:playzzo/services/auth_service.dart'; // ErroApi e usuário logado

class PartidaService {
  static SupabaseClient get _supabase => Supabase.instance.client;

  // =====================================
  // BUSCAR O ID DE UM TEMA PELO NOME
  // (usado quando a tela não recebe o temaId)
  // =====================================
  static Future<int> buscarTemaId(String codigoJogo, String nomeTema) async {
    try {
      // SELECT t.id FROM tema t JOIN jogo j ON j.id = t.jogo_id
      //  WHERE j.codigo = '...' AND t.nome_tema = '...' AND t.ativo
      final tema = await _supabase
          .from('tema')
          .select('id, jogo!inner(codigo)')
          .eq('jogo.codigo', codigoJogo)
          .ilike('nome_tema', nomeTema) // ignora maiúsculas/minúsculas
          .eq('ativo', true)
          .single();
      return tema['id'];
    } catch (e) {
      debugPrint('ERRO SUPABASE: $e');
      throw ErroApi('Tema "$nomeTema" não encontrado.');
    }
  }

  // =====================================
  // PUXA AS PALAVRAS NO BANCO DE UM DETERMINADO TEMA
  // =====================================
  static Future<List<Palavra>> buscarPalavras(int temaId) async {
    try {
      // SELECT id, texto_palavra FROM palavra WHERE tema_id = ... AND ativo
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

  // =====================================
  // SALVAR A PARTIDA INTEIRA (no fim do jogo)
  // A ordem dos passos é a que os triggers do banco exigem.
  // =====================================
  static Future<void> salvarPartida({
    required String codigoJogo, // ex.: 'QUEM_SOU_EU'
    required int temaId,
    required List<String> participantes, // nomes digitados, anfitrião incluído
    required int limiteRodadas,
    required List<RodadaJogada> rodadas,
  }) async {
    if (rodadas.isEmpty) return; // ninguém jogou: nada para salvar

    try {
      // 1. Busca o id do jogo pelo código
      final jogo = await _supabase
          .from('jogo')
          .select('id')
          .eq('codigo', codigoJogo)
          .single();

      // 2. Cria a partida (status CONFIGURANDO).
      //    O banco preenche usuario_id com o usuário logado e
      //    cadastra o anfitrião como participante de ordem 1 (trigger).
      final partida = await _supabase
          .from('partida')
          .insert({
            'jogo_id': jogo['id'],
            'tema_id': temaId,
            'quantidade_participantes': participantes.length,
            'limite_rodadas': limiteRodadas,
          })
          .select('id') // devolve o id que o banco gerou
          .single();
      final int partidaId = partida['id'];

      // 3. Descobre qual nome digitado é o anfitrião (o usuário logado)
      final nomeLogado =
          (AuthService.usuarioAtual?.nome ?? '').trim().toLowerCase();
      var posAnfitriao = participantes.indexWhere(
        (nome) => nome.trim().toLowerCase() == nomeLogado,
      );
      if (posAnfitriao == -1) posAnfitriao = 0; // não achou: o primeiro é o anfitrião

      // 4. Troca o nome do anfitrião (ordem 1) pelo nome digitado
      await _supabase
          .from('participante')
          .update({'nome': participantes[posAnfitriao]})
          .eq('partida_id', partidaId)
          .eq('ordem', 1);

      // 5. Insere os OUTROS participantes (ordem 2, 3, 4...)
      final outros = [
        for (var i = 0; i < participantes.length; i++)
          if (i != posAnfitriao) participantes[i],
      ];
      await _supabase.from('participante').insert([
        for (var i = 0; i < outros.length; i++)
          {'partida_id': partidaId, 'nome': outros[i], 'ordem': i + 2},
      ]);

      // 6. Inicia a partida (o banco confere se todos foram cadastrados)
      await _supabase
          .from('partida')
          .update({'status': 'EM_ANDAMENTO'})
          .eq('id', partidaId);

      // 7. Busca os ids na ordem do banco (1 = anfitrião, 2, 3... = outros)
      final linhas = await _supabase
          .from('participante')
          .select('id')
          .eq('partida_id', partidaId)
          .order('ordem');
      final idsPorOrdem = [for (final l in linhas) l['id'] as int];

      // 8. Coloca os ids na ordem DIGITADA (a mesma do jogo)
      final idsParticipantes = <int>[];
      var proximo = 1;
      for (var i = 0; i < participantes.length; i++) {
        if (i == posAnfitriao) {
          idsParticipantes.add(idsPorOrdem[0]);
        } else {
          idsParticipantes.add(idsPorOrdem[proximo]);
          proximo++;
        }
      }

      // 9. Grava cada carta jogada
      for (var i = 0; i < rodadas.length; i++) {
        final r = rodadas[i];
        final participanteId = idsParticipantes[r.indiceJogador];

        // 9a. Abre a rodada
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

        // 9b e 9c. Registra participantes e pontos da rodada
        if (r.pontosPorJogador != null) {
          // Modo multi-jogador (Impostor e Bomba Relógio): vários participam/pontuam na mesma rodada
          await _supabase.from('rodada_participante').insert([
            for (final idx in r.pontosPorJogador!.keys)
              {'rodada_id': rodadaId, 'participante_id': idsParticipantes[idx]},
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
          // Modo 1 jogador por rodada (Quem Sou Eu): comportamento original preservado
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

        // 9d. Fecha a rodada com o resultado
        await _supabase
            .from('rodada')
            .update({'status': 'ENCERRADA', 'resultado': r.resultado})
            .eq('id', rodadaId);
      }

      // 10. Encerra a partida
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
