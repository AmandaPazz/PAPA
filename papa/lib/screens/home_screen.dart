import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:convert'; // Para converter os dados em formato de texto (JSON)

import 'package:shared_preferences/shared_preferences.dart'; // Para salvar no celular

// O '../' serve para sair da pasta 'screens' e entrar na pasta 'components'
import '../components/header_widget.dart';
import '../components/welcome_card_widget.dart';
import '../components/section_title_widget.dart';
import '../components/progress_card_widget.dart';
import '../components/problem_card_widget.dart';
import '../components/bottom_nav_bar.dart';

// 1. Transformamos em StatefulWidget para permitir atualizar a tela (Estratégia de Retry)
import 'problem_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Variável que vai guardar a nossa requisição ao banco
  late Future<List<dynamic>> _problemasFuture;

  @override
  void initState() {
    super.initState();
    _carregarProblemas(); // Carrega os problemas assim que a tela abre
  }

  // 2. Método para buscar/recarregar os dados
  void _carregarProblemas() {
    setState(() {
      _problemasFuture = buscarProblemas();
    });
  }

  // 3. Função assíncrona para buscar os dados (Agora com Offline First!)
  Future<List<dynamic>> buscarProblemas() async {
    // Acessa o armazenamento físico do celular
    final prefs = await SharedPreferences.getInstance();

    try {
      // 1. Tenta buscar os dados novos do Supabase (Internet)
      final resposta = await Supabase.instance.client
          .from('problems')
          .select('title, difficulty, topic, description');

      // 2. Se deu certo, salva uma cópia no celular (converte para texto JSON)
      await prefs.setString('cache_problemas', jsonEncode(resposta));

      return resposta;
    } catch (erro) {
      // 3. Se a internet caiu ou deu erro, verificamos se há algo salvo no celular
      final dadosSalvos = prefs.getString('cache_problemas');

      if (dadosSalvos != null) {
        // Se achou dados antigos no celular, converte de volta para Lista e mostra na tela!
        return jsonDecode(dadosSalvos);
      } else {
        // Se não tem internet E não tem nada salvo no celular (primeiro acesso da vida do usuário)
        // Repassamos o erro para a tela mostrar o botão de "Tentar novamente"
        rethrow;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(
        0xFFF8F9FA,
      ), // Mantém o fundo limpo do design
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Cabeçalho (Logo e Streak)
              const HeaderWidget(),
              const SizedBox(height: 20),

              // 2. Card de Boas-vindas com o Robô
              const WelcomeCardWidget(
                userName: 'Ana',
                userSubtitle: 'Pronta para destravar\nmais um raciocínio hoje?',
                buttonText: 'USACO Bronze',
              ),
              const SizedBox(height: 24),

              // 3. Seção de Progresso (Estática por enquanto)
              const SectionTitleWidget(title: 'Seu progresso'),
              const SizedBox(height: 12),
              const ProgressCardWidget(
                title: 'Trilha Lógica Bronze',
                progressPercentage: '40%',
                progressValue: 0.4,
                completedText: '4 concluídos',
                inProgressText: '2 em andamento',
              ),
              const SizedBox(height: 24),

              // 4. Seção de Problemas Disponíveis (Dinâmica via Supabase)
              const SectionTitleWidget(title: 'Problemas disponíveis'),
              const SizedBox(height: 12),

              // FutureBuilder consumindo a variável de estado
              FutureBuilder<List<dynamic>>(
                future: _problemasFuture,
                builder: (context, snapshot) {
                  // Estado A: Carregando
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: CircularProgressIndicator(
                          color: Color(0xFF0052FF),
                        ),
                      ),
                    );
                  }

                  // Estado B: Erro (Com estratégia de Retry solicitada no print)
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ops! Tivemos um problema de conexão.',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            onPressed: _carregarProblemas, // Recarrega a consulta sem quebrar o app
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Tentar novamente'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0052FF),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final problemas = snapshot.data;

                  // Estado C: Vazio (Tratamento de estados vazios)
                  if (problemas == null || problemas.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'Nenhum problema encontrado no momento.',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                      ),
                    );
                  }

                  // Estado D: Sucesso - Renderiza os cards
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: problemas.length,
                    itemBuilder: (context, index) {
                      final problema = problemas[index];

                      // Tratamento de estados vazios (evitando quebras se o campo for nulo no BD)
                      final titulo = problema['title'] ?? 'Sem título';
                      final dificuldade = problema['difficulty'] ?? 'Iniciante';
                      // Agora usando o 'description' para a descrição
                      final descricao =
                          problema['description'] ?? 'Descrição não disponível';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: ProblemCardWidget(
                          status: dificuldade,
                          statusColor: const Color(0xFF0052FF),
                          statusBgColor: const Color(0xFFE5EEFF),
                          title: '${index + 1}. $titulo',
                          description: descricao, // Descrição atualizada para pegar do banco
                          onTap: () {
                            // Ação ao clicar no card do problema
                          },
                        ),
                      );
                    },
                  );
                },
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
      // Barra de navegação inferior fixa
      bottomNavigationBar: const CustomBottomNavBar(),
    );
  }
}
