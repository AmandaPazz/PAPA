import 'package:flutter/material.dart';
// Importamos o pacote do Supabase para comunicação com o banco
import 'package:supabase_flutter/supabase_flutter.dart';

import 'problem_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<dynamic>> _problemasFuture;

  @override
  void initState() {
    super.initState();
    _problemasFuture = buscarProblemas();
  }

  // 1. Função assíncrona para buscar os dados na tabela oficial
  Future<List<dynamic>> buscarProblemas() async {
    // Apontamos para a tabela 'problems' criada pelo seu schema
    // e pedimos para trazer as colunas id, title, difficulty e topic
    final resposta = await Supabase.instance.client
        .from('problems')
        .select('id, title, difficulty, topic')
        .order('id', ascending: true);

    // Retornamos a lista de problemas recebida
    return resposta;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      // Adicionamos uma barra superior para deixar com cara de app real
      appBar: AppBar(
        title: const Text('PAPA - Lista de Problemas'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<dynamic>>(
        // Conectamos o construtor à nossa função de busca
        future: _problemasFuture,
        builder: (context, snapshot) {
          // Estado A: Carregando (aguardando a internet)
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          // Estado B: Erro (falha na conexão ou bloqueio de permissão)
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  'Erro ao conectar:\n${snapshot.error}',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final problemas = snapshot.data;

          // Estado C: Conectou, mas a tabela está vazia
          if (problemas == null || problemas.isEmpty) {
            return const Center(
              child: Text(
                'Nenhum problema encontrado no banco de dados.',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            );
          }

          // Estado D: Sucesso! Vamos desenhar uma lista (ListView) com os dados.
          return ListView.builder(
            itemCount: problemas.length,
            itemBuilder: (context, index) {
              final problema =
                  problemas[index]; // Pega o problema atual da lista

              // O Card cria um retângulo visual elegante para cada item
              return Card(
                color: Colors.grey[850],
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  onTap: () {
                    final int? problemId = (problema['id'] as num?)?.toInt();
                    if (problemId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProblemDetailScreen(
                            problemId: problemId,
                          ),
                        ),
                      );
                    }
                  },
                  // Exibe o título do problema (ex: "Jogo das Conchas")
                  title: Text(
                    problema['title'] ?? 'Sem título',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  // Exibe o tópico e a dificuldade como subtítulo
                  subtitle: Text(
                    'Tópico: ${problema['topic']} | Nível: ${problema['difficulty']}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  leading: const Icon(Icons.code, color: Colors.greenAccent),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.white54,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
