import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playzzo/models/usuario.dart';

class ErroApi implements Exception {
  final String mensagem;
  ErroApi(this.mensagem);
}

class AuthService {
  static SupabaseClient get _supabase => Supabase.instance.client;

  static Usuario? usuarioAtual;
  //Traduz os erros do supabase
  static ErroApi _erro(Object e) {
    debugPrint('ERRO SUPABASE: $e'); // mostra o erro real no console
    if (e is ErroApi) return e;

    if (e is AuthException) {
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return ErroApi('E-mail ou senha incorretos.');
      }
      if (msg.contains('already registered')) {
        return ErroApi('Este e-mail já está cadastrado.');
      }
      // Precisa vir ANTES da regra de tamanho: a mensagem do Supabase
      // "New password should be different from the old password" também
      // contém "password should be" e era traduzida errado como "mínimo 8".
      if (msg.contains('different from the old')) {
        return ErroApi('A nova senha deve ser diferente da atual.');
      }
      if (msg.contains('password should be at least')) {
        // Usa o mínimo que o próprio Supabase informou (ex.: "at least 10 characters")
        final minimo = RegExp(r'\d+').firstMatch(msg)?.group(0) ?? '8';
        return ErroApi('Senha fraca: use no mínimo $minimo caracteres.');
      }
      if (msg.contains('email not confirmed')) {
        return ErroApi('Confirme seu e-mail antes de entrar.');
      }
      if (msg.contains('token')) {
        return ErroApi('Código inválido ou expirado.');
      }
      if (msg.contains('rate limit') || msg.contains('security purposes')) {
        return ErroApi('Muitas tentativas. Aguarde alguns minutos e tente de novo.');
      }
      return ErroApi(e.message);
    }

    return ErroApi('Erro de conexão. Verifique a internet e tente novamente.');
  }

  static Future<Usuario> _carregarUsuario() async {
    final user = _supabase.auth.currentUser!;

    final dados = await _supabase
    .from('usuario')
    .select()
    .eq('id', user.id)
    .single();

    if (dados['ativo'] == false) {
      await _supabase.auth.signOut();
      throw ErroApi('Esta conta está desativada.');
    }
    usuarioAtual = Usuario(
      id: dados['id'],
      nome: dados['nome'],
      email: dados['email'],
    );
    return usuarioAtual!;
  }
  //login
  static Future<Usuario> login(String email, String senha) async {
    try {
      await _supabase.auth.signInWithPassword(
        email: email,
        password: senha,
      );
      return await _carregarUsuario();
    }
    catch (e) {
      throw _erro(e);
    }
  }
  //cadatro
  static Future<void> cadastrar(String nome, String email, String senha) async {
    try {
      await _supabase.auth.signUp(
        email: email,
        password: senha,
        data: {'nome': nome}, //trigger
      );
      await _supabase.auth.signOut(); //signOut para o usuário logar novamente
    }
    catch (e) {
      throw _erro(e);
    }
  }
  //atualizar o nome
  static Future<void> atualizarPerfil(String nome) async {
    try {
      final id = usuarioAtual!.id;
      await _supabase.from('usuario').update({'nome': nome}).eq('id', id);
      usuarioAtual = Usuario(id: id, nome: nome, email: usuarioAtual!.email);
    }
    catch (e){
      throw _erro(e);
    }
  }
  //alteração de senha
  static Future<void> alterarSenha(String senhaAtual, String novaSenha) async {
    try{
      await _supabase.auth.signInWithPassword(
        email: usuarioAtual!.email,
        password: senhaAtual,
      );
    }
    catch (_){
      throw ErroApi('Senha atual incorreta');
    }
    try{
      await _supabase.auth.updateUser(UserAttributes(password: novaSenha));
    }
    catch (e){
      throw _erro(e);
    }
  }
  //sair
  static Future<void> logout() async{
    await _supabase.auth.signOut();
    usuarioAtual = null;
  }
  //Enviar um código no e-mail para iniciar a recuperação
  static Future<void> enviarCodigoRecuperacao(String email) async {
    try{
      await _supabase.auth.resetPasswordForEmail(email);
    } 
    catch (e) {
      throw _erro(e);
    }
  }
  //Redefinir senha, aqui ele confere o código e grava a nova senha
  static Future<void> redefinirSenha(String email, String codigo, String novaSenha) async {
    //verifica o token e permite trocar a senha
    try{
      await _supabase.auth.verifyOTP(
        email: email,
        token: codigo,
        type: OtpType.recovery,
      );
      //grava o registro da nova senha
      await _supabase.auth.updateUser(UserAttributes(password: novaSenha));
    }
    catch (e) {
      throw _erro(e);
    }
    finally {
      //encerra a sessão
      await _supabase.auth.signOut();
    }
  }
}