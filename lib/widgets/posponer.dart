import 'package:flutter/material.dart';

/// Botones "Posponer" 10, 20 y 30 minutos.
class BotonesPosponer extends StatelessWidget {
  const BotonesPosponer({super.key, required this.alElegir, this.color});

  final void Function(int minutos) alElegir;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Posponer',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final minutos in const [10, 20, 30])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 54),
                    ),
                    onPressed: () => alElegir(minutos),
                    child: Text('$minutos min'),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
