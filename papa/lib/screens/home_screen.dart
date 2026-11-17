import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// O '../' serve para sair da pasta 'screens' e entrar na pasta 'components'
import '../components/header_widget.dart';
import '../components/welcome_card_widget.dart';
import '../components/section_title_widget.dart';
import '../components/progress_card_widget.dart';
import '../components/problem_card_widget.dart';
import '../components/bottom_nav_bar.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // 1. Função assíncrona para buscar os dados na tabela oficial do Supabase
  Future<List<dynamic>> buscarProblemas() async {
    final resposta = await Supabase.instance.client
        .from('problems')
        .select('title, difficulty, topic');

    return resposta;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA), // Mantém o fundo limpo do design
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

              // FutureBuilder integrado dentro do layout da home
              FutureBuilder<List<dynamic>>(
                future: buscarProblemas(),
                builder: (context, snapshot) {
                  // Estado A: Carregando
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: CircularProgressIndicator(color: Color(0xFF0052FF)),
                      ),
                    );
                  }

                  // Estado B: Erro
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        'Erro ao carregar problemas: ${snapshot.error}',
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    );
                  }

                  final problemas = snapshot.data;

                  // Estado C: Vazio
                  if (problemas == null || problemas.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'Nenhum problema encontrado.',
                        style: TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                      ),
                    );
                  }

                  // Estado D: Sucesso - Renderiza os cards usando o componente reutilizável!
                  return ListView.builder(
                    shrinkWrap: true, // Essencial para funcionar dentro de um SingleChildScrollView
                    physics: const NeverScrollableScrollPhysics(), // Desativa o scroll próprio da lista interna
                    itemCount: problemas.length,
                    itemBuilder: (context, index) {
                      final problema = problemas[index];
                      
                      // Tratamento de dados vindos do banco
                      final titulo = problema['title'] ?? 'Sem título';
                      final topico = problema['topic'] ?? 'Geral';
                      final dificuldade = problema['difficulty'] ?? 'Iniciante';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: ProblemCardWidget(
                          status: dificuldade, // Exibindo a dificuldade mapeada no banco
                          statusColor: const Color(0xFF0052FF),
                          statusBgColor: const Color(0xFFE5EEFF),
                          title: '${index + 1}. $titulo',
                          description: 'Tópico: $topico',
                          onTap: () {
                            // Ação ao clicar no card do problema
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
      // Barra de navegação inferior fixa
      bottomNavigationBar: const CustomBottomNavBar(),
    );
  }
}