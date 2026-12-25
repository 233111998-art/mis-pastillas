import 'package:flutter/material.dart';

import '../models/medicina.dart';
import '../theme.dart';
import '../utils/fechas.dart';

/// Día del tratamiento en el que va (solo temporales).
int diaDelTratamiento(Medicina m, DateTime hoy) =>
    (diasEntre(m.fechaInicio, hoy) + 1).clamp(0, m.dias).toInt();

/// Frase de ánimo según cuánto lleva.
String mensajeAnimo(Medicina m, DateTime hoy) {
  if (m.esPermanente) return '¡Muy bien por cuidarte todos los días!';
  if (m.terminadaEn(hoy)) return '¡Felicidades, completaste tu tratamiento!';
  if (m.porEmpezarEn(hoy)) return 'Pronto empiezas. ¡Tú puedes!';
  final dia = diaDelTratamiento(m, hoy);
  final faltan = m.dias - dia;
  if (faltan == 0) return '¡Último día! Lo estás logrando.';
  if (faltan == 1) return '¡Ya casi terminas! Solo falta 1 día.';
  if (faltan <= 3) return '¡Ya casi terminas! Solo faltan $faltan días.';
  if (dia == 1) return '¡Buen comienzo! Un día a la vez.';
  if (dia * 2 >= m.dias) return '¡Ya pasaste la mitad! Sigue así.';
  return '¡Muy bien! Cada toma cuenta.';
}

/// Barra de progreso de un tratamiento temporal.
class BarraAvance extends StatelessWidget {
  const BarraAvance({super.key, required this.medicina, required this.hoy});

  final Medicina medicina;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final dia = diaDelTratamiento(medicina, hoy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: dia / medicina.dias,
            minHeight: 10,
            backgroundColor: Cafe.latte,
            valueColor: AlwaysStoppedAnimation(Cafe.colorPastilla(medicina.color)),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Día $dia de ${medicina.dias}',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Cafe.textoSuave,
          ),
        ),
      ],
    );
  }
}

/// Ventana con el mensaje de ánimo al tocar una pastilla.
Future<void> mostrarAnimo(
  BuildContext context,
  Medicina m, {
  required VoidCallback alEditar,
}) {
  final hoy = DateTime.now();
  return showDialog<void>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: Text(m.nombre),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            mensajeAnimo(m, hoy),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          if (!m.esPermanente) ...[
            const SizedBox(height: 16),
            BarraAvance(medicina: m, hoy: hoy),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(contexto).pop();
            alEditar();
          },
          child: const Text('Editar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(100, 50)),
          onPressed: () => Navigator.of(contexto).pop(),
          child: const Text('¡Gracias!'),
        ),
      ],
    ),
  );
}
