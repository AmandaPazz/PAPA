import 'package:flutter/material.dart';
// Importamos o Supabase para podermos conversar com o banco de dados
import 'package:supabase_flutter/supabase_flutter.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // 1. Criamos a função que vai buscar os dados no Supabase.
  // Usamos "Future" porque a resposta não é imediata, ela vem do futuro (depende da internet).
  Future<String> testarConexao() async {
    try {
      // Retiramos o .single() e deixamos apenas o .limit(1).
      // Agora o Supabase vai nos devolver uma LISTA (que pode estar vazia ou ter 1 item).
      final resposta = await Supabase.instance.client
          .from('teste')
          .select('mensagem')
          .limit(1);

      // Verificamos se a lista veio vazia (zero linhas).
      // Isso evita o erro de JSON e nos dá uma mensagem amigável.
      if (resposta.isEmpty) {
        return "Nenhuma mensagem encontrada. Verifique se a tabela tem dados ou se o RLS está bloqueando.";
      }

      // Como sabemos que a lista não está vazia, pegamos o primeiro item (posição 0)
      // e extraímos a coluna 'mensagem'.
      return resposta[0]['mensagem'] as String;
    } catch (erro) {
      // Se qualquer outro erro bizarro acontecer, nós o capturamos aqui
      return "Erro técnico: $erro";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        // 2. O FutureBuilder é o componente que gerencia a nossa função assíncrona.
        child: FutureBuilder<String>(
          future: testarConexao(), // Dizemos a ele qual função ele deve esperar
          builder: (context, snapshot) {
            // Estado A: O aplicativo ainda está esperando a resposta da internet
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator(color: Colors.white);
            }

            // Estado B: Deu algum erro na conexão (ex: chaves erradas ou sem internet)
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  'Erro de conexão:\n${snapshot.error}',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 18),
                  textAlign: TextAlign.center,
                ),
              );
            }

            // Estado C: Sucesso! Os dados chegaram perfeitamente.
            // Extraímos a mensagem (se por acaso vier nula, usamos um texto padrão)
            final mensagemDoBanco =
                snapshot.data ?? 'Nenhuma mensagem encontrada.';

            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                mensagemDoBanco,
                style: const TextStyle(
                  color:
                      Colors.greenAccent, // Verde para comemorarmos o sucesso!
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            );
          },
        ),
      ),
    );
  }
}
