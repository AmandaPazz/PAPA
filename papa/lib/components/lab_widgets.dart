import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'trail_style.dart';

/// Duração de [ms] milissegundos, ou zero com animações reduzidas.
Duration labDuration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Cartão branco "flutuando" (mesmo estilo dos cartões de trilha).
class LabCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  const LabCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: raio,
        boxShadow: TrailStyle.floatingShadow,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1.5),
      ),
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              borderRadius: raio,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
  }
}

/// Botão pequeno quadrado e arredondado com ícone, azul-claro.
class LabIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;

  const LabIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = ProgressStyle.blue,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onPressed == null
            ? ProgressStyle.neutral
            : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null ? ProgressStyle.muted : color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Botão de texto pequeno em pílula (ações dentro dos blocos).
class LabPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool selected;
  final Color color;

  const LabPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
    this.color = ProgressStyle.blue,
  });

  @override
  Widget build(BuildContext context) {
    final frente = selected ? Colors.white : color;
    return Material(
      color: selected ? color : color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: frente),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: ProgressStyle.strong(12.5, frente),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pede um texto numa caixa de diálogo; nulo se cancelar.
Future<String?> pedirTexto(
  BuildContext context, {
  required String titulo,
  String inicial = '',
  bool numero = false,
  String? dica,
  String? Function(String texto)? validar,
}) => showDialog<String>(
  context: context,
  builder: (_) => _DialogoTexto(
    titulo: titulo,
    inicial: inicial,
    numero: numero,
    dica: dica,
    validar: validar,
  ),
);

class _DialogoTexto extends StatefulWidget {
  final String titulo;
  final String inicial;
  final bool numero;
  final String? dica;

  /// Motivo para recusar o texto (mostrado embaixo); nulo se pode salvar.
  final String? Function(String texto)? validar;

  const _DialogoTexto({
    required this.titulo,
    required this.inicial,
    required this.numero,
    required this.dica,
    this.validar,
  });

  @override
  State<_DialogoTexto> createState() => _DialogoTextoState();
}

class _DialogoTextoState extends State<_DialogoTexto> {
  late final _campo = TextEditingController(text: widget.inicial);
  String? _erro;

  void _salvar() {
    final erro = widget.validar?.call(_campo.text.trim());
    if (erro != null) return setState(() => _erro = erro);
    Navigator.of(context).pop(_campo.text);
  }

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.titulo, style: ProgressStyle.title(17)),
      content: TextField(
        controller: _campo,
        autofocus: true,
        keyboardType: widget.numero
            ? const TextInputType.numberWithOptions(signed: true)
            : TextInputType.text,
        decoration: InputDecoration(
          hintText: widget.dica,
          errorText: _erro,
          errorMaxLines: 2,
          filled: true,
          fillColor: ProgressStyle.neutral,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
        onChanged: (_) {
          if (_erro != null) setState(() => _erro = null);
        },
        onSubmitted: (_) => _salvar(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ProgressStyle.blue),
          onPressed: _salvar,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Anima a mudança de tamanho de [child]; com animações reduzidas, muda na
/// hora (AnimatedSize não aceita duração zero).
class LabAnimatedSize extends StatelessWidget {
  final Widget child;

  const LabAnimatedSize({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
