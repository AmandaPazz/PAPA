import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Carregamento da tela inicial inteira (Figma: home_papa_loading). Fica no
/// lugar do início até o perfil e os dados chegarem, para não piscar
/// "Oi, Estudante!" nem blocos vazios. Medidas e cores do Figma; o cartão das
/// trilhas usa a altura real dele.
class HomeLoadingView extends StatelessWidget {
  const HomeLoadingView({super.key});

  static const _bloco = Color(0xFFEAF0FF);
  static const _blocoClaro = Color(0xFFF2F6FF);

  /// Altura do cartão de trilha no início (TrailHomeCard) num celular.
  static const alturaTrilha = 248.0;

  static Widget _caixa(
    double altura, {
    double? largura,
    Color cor = _bloco,
    double raio = 16,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(raio),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando seus problemas',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho: logo e ofensiva
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  _caixa(32, largura: 100, raio: 12),
                  const Spacer(),
                  _caixa(28, largura: 72, raio: 14),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Cartão de boas-vindas: texto e o robô
            Container(
              height: 128,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: _bloco,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Carregando seus\nproblemas...',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _caixa(12, largura: 110, cor: Colors.white, raio: 6),
                      ],
                    ),
                  ),
                  // Só a cabeça do robô do PAPA
                  SizedBox(
                    width: 70,
                    height: 64,
                    child: ClipRect(
                      child: OverflowBox(
                        maxWidth: 92,
                        maxHeight: double.infinity,
                        // Janela só na cabeça (a mão que acena fica de fora)
                        alignment: const Alignment(-0.45, -1),
                        child: Image.asset(
                          'assets/images/robo_papa.png',
                          width: 92,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Cartão das trilhas, no lugar e na altura reais
            _caixa(alturaTrilha, raio: 24),
            const SizedBox(height: 20),

            // Seu progresso
            _caixa(16, largura: 120, raio: 8),
            const SizedBox(height: 10),
            _caixa(96, cor: _blocoClaro, raio: 20),
            const SizedBox(height: 20),

            // Problemas disponíveis
            _caixa(16, largura: 160, raio: 8),
            const SizedBox(height: 12),
            for (var i = 0; i < 3; i++) ...[
              _caixa(84, raio: 20),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
