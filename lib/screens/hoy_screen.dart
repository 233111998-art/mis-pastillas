import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../data/app_state.dart';
import '../models/cita.dart';
import '../models/medicina.dart';
import '../services/notificaciones.dart';
import '../theme.dart';
import '../utils/fechas.dart';
import '../widgets/avance.dart';
import '../widgets/cita_widgets.dart';
import '../widgets/comunes.dart';
import '../widgets/confirmar_toma_sheet.dart';
import '../widgets/posponer.dart';
import 'registro_screen.dart';

class HoyScreen extends StatefulWidget {
  const HoyScreen({super.key, required this.alAgregar});

  final VoidCallback alAgregar;

  @override
  State<HoyScreen> createState() => _HoyScreenState();
}

class _HoyScreenState extends State<HoyScreen> {
  Timer? _reloj;

  /// Grupos que la persona abrió o cerró a mano.
  final Map<String, bool> _abiertos = {};

  @override
  void initState() {
    super.initState();
    // Revisa seguido si alguna toma ya llegó a su hora (para desbloquear el botón).
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _marcar(Dosis d) async {
    final ok = await AppState.instance.marcarTomada(d.medicina.id, d.dia, d.minutos);
    if (!ok) {
      mostrarMensaje('Todavía no es hora de esta toma.');
      return;
    }
    mostrarMensaje(
      '✓ ${d.medicina.nombre} registrada. ${mensajeAnimo(d.medicina, d.dia)}',
      accion: SnackBarAction(
        label: 'Deshacer',
        onPressed: () => AppState.instance.desmarcar(d.medicina.id, d.dia, d.minutos),
      ),
    );
  }

  void _abrir(Dosis d) {
    mostrarConfirmacionToma(
      context,
      medicina: d.medicina,
      dia: d.dia,
      minutos: d.minutos,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final ahora = DateTime.now();
        final estado = AppState.instance;
        final dosis = estado.dosisDelDia(ahora);
        final tomadas = dosis.where((d) => d.tomadaA != null).length;
        final proximas = estado
            .proximasCitas(ahora)
            .where((c) => diasEntre(ahora, c.fecha) <= 7)
            .toList();
        final Cita? proxima = proximas.isEmpty ? null : proximas.first;

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Encabezado(
                ahora: ahora,
                total: dosis.length,
                tomadas: tomadas,
              ),
            ),
            if (proxima != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: TarjetaCita(
                    cita: proxima,
                    ahora: ahora,
                    etiquetaArriba: proximas.length > 1
                        ? 'Próxima cita (+${proximas.length - 1} esta semana)'
                        : 'Próxima cita',
                    alTocar: () {
                      estado.pestana.value = AppState.pestanaAgenda;
                      estado.citaEnfocada.value = proxima.id;
                    },
                  ),
                ),
              ),
            if (estado.medicinas.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: EstadoVacio(
                    icono: Icons.medication_rounded,
                    titulo: 'Aún no tienes pastillas',
                    mensaje: 'Agrega la primera y te avisaré cuando sea hora de tomarla.',
                    accion: FilledButton.icon(
                      onPressed: widget.alAgregar,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Agregar pastilla'),
                    ),
                  ),
                ),
              )
            else if (dosis.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: EstadoVacio(
                    icono: Icons.wb_sunny_rounded,
                    titulo: 'Hoy no te toca ninguna',
                    mensaje: 'Disfruta tu día. Revisa la pestaña "Pastillas" para ver las próximas.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                sliver: SliverList.list(children: _contenido(dosis, ahora)),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _contenido(List<Dosis> dosis, DateTime ahora) {
    final sinTomar = dosis.where((d) => d.tomadaA == null).toList();
    final atrasadas =
        sinTomar.where((d) => d.estado(ahora) == EstadoDosis.atrasada).toList();
    final Dosis? sigue = atrasadas.isNotEmpty
        ? atrasadas.first
        : sinTomar.isNotEmpty
            ? sinTomar.first
            : null;

    const grupos = [
      (nombre: 'Madrugada', desde: 0, hasta: 7 * 60),
      (nombre: 'Mañana', desde: 7 * 60, hasta: 12 * 60),
      (nombre: 'Tarde', desde: 12 * 60, hasta: 19 * 60),
      (nombre: 'Noche', desde: 19 * 60, hasta: 24 * 60),
    ];

    return [
      if (sigue == null)
        const Tarjeta(
          child: Text(
            '¡Completaste todas las de hoy! 🎉',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
        )
      else
        _Siguiente(
          dosis: sigue,
          ahora: ahora,
          otrasAtrasadas: atrasadas.length > 1 ? atrasadas.length - 1 : 0,
          alMarcar: () => _marcar(sigue),
          alPosponer: (min) async {
            await AppState.instance
                .posponer(sigue.medicina.id, sigue.dia, sigue.minutos, min);
            mostrarMensaje('Te vuelvo a avisar en $min minutos.');
          },
          alTocar: () => _abrir(sigue),
        ),
      const SizedBox(height: 18),
      for (final g in grupos)
        if (dosis.any((d) => d.minutos >= g.desde && d.minutos < g.hasta))
          _grupo(
            g.nombre,
            dosis.where((d) => d.minutos >= g.desde && d.minutos < g.hasta).toList(),
            ahora,
          ),
    ];
  }

  Widget _grupo(String nombre, List<Dosis> tomas, DateTime ahora) {
    final atrasadas =
        tomas.where((d) => d.estado(ahora) == EstadoDosis.atrasada).length;
    final porTomar = tomas.where((d) => d.tomadaA == null).length;
    final abierto = _abiertos[nombre] ?? atrasadas > 0;
    final resumen = porTomar == 0
        ? 'Todo listo ✓'
        : atrasadas > 0
            ? '$atrasadas sin marcar · $porTomar por tomar'
            : '$porTomar por tomar · desde ${formatoHora(tomas.firstWhere((d) => d.tomadaA == null).minutos)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Tarjeta(
        padding: EdgeInsets.zero,
        borde: atrasadas > 0 ? Cafe.ambar : null,
        child: Column(
          children: [
            ListTile(
              minVerticalPadding: 14,
              title: Text(
                nombre,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                resumen,
                style: TextStyle(
                  fontSize: 16,
                  color: atrasadas > 0 ? Cafe.ambar : Cafe.textoSuave,
                ),
              ),
              trailing: Icon(abierto ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              onTap: () => setState(() => _abiertos[nombre] = !abierto),
            ),
            if (abierto)
              for (final d in tomas)
                ListTile(
                  leading: Icon(
                    d.tomadaA != null
                        ? Icons.check_circle_rounded
                        : d.estado(ahora) == EstadoDosis.atrasada
                            ? Icons.schedule_rounded
                            : Icons.circle_outlined,
                    color: d.tomadaA != null
                        ? Cafe.verde
                        : Cafe.colorPastilla(d.medicina.color),
                  ),
                  title: Text(
                    d.medicina.nombre,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  subtitle: d.dosisTexto.isEmpty && d.medicina.notas.trim().isEmpty
                      ? null
                      : Text(
                          [d.dosisTexto, d.medicina.notas.trim()]
                              .where((t) => t.isNotEmpty)
                              .join(' · '),
                          style: const TextStyle(fontSize: 16),
                        ),
                  trailing: Text(
                    formatoHora(d.minutos),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  onTap: () => _abrir(d),
                ),
          ],
        ),
      ),
    );
  }
}

/// La toma que sigue (o la que falta por marcar), en grande.
class _Siguiente extends StatelessWidget {
  const _Siguiente({
    required this.dosis,
    required this.ahora,
    required this.otrasAtrasadas,
    required this.alMarcar,
    required this.alPosponer,
    required this.alTocar,
  });

  final void Function(int minutos) alPosponer;
  final Dosis dosis;
  final DateTime ahora;
  final int otrasAtrasadas;
  final VoidCallback alMarcar;
  final VoidCallback alTocar;

  String get _cuanto {
    final hasta = AppState.instance
        .pospuestaHasta(dosis.medicina.id, dosis.dia, dosis.minutos);
    if (hasta != null) return 'POSPUESTA · suena a las ${formatoHoraDe(hasta)}';
    if (dosis.estado(ahora) == EstadoDosis.atrasada) return 'YA ES HORA';
    final faltan = dosis.momento.difference(ahora).inMinutes + 1;
    if (faltan < 60) return 'SIGUE · en $faltan min';
    return 'SIGUE · en ${faltan ~/ 60} h ${faltan % 60} min';
  }

  @override
  Widget build(BuildContext context) {
    final disponible = dosis.disponible(ahora);
    return Material(
      color: Cafe.espresso,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _cuanto,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Cafe.latte,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                formatoHora(dosis.minutos),
                style: const TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                dosis.medicina.nombre,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              for (final t in [dosis.dosisTexto, dosis.medicina.notas.trim()])
                if (t.isNotEmpty)
                  Text(t, style: const TextStyle(fontSize: 19, color: Cafe.latte)),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Cafe.verde,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Cafe.cafe,
                  disabledForegroundColor: Cafe.latte,
                  minimumSize: const Size.fromHeight(60),
                ),
                onPressed: disponible ? alMarcar : null,
                icon: Icon(disponible ? Icons.check_rounded : Icons.lock_clock_rounded),
                label: Text(disponible ? 'Ya me la tomé' : 'Todavía no es la hora'),
              ),
              if (disponible) ...[
                const SizedBox(height: 12),
                BotonesPosponer(alElegir: alPosponer, color: Cafe.latte),
              ],
              if (otrasAtrasadas > 0) ...[
                const SizedBox(height: 10),
                Text(
                  'Además, $otrasAtrasadas sin marcar abajo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Cafe.latte),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.ahora,
    required this.total,
    required this.tomadas,
  });

  final DateTime ahora;
  final int total;
  final int tomadas;

  @override
  Widget build(BuildContext context) {
    final arriba = MediaQuery.paddingOf(context).top;

    return Container(
      padding: EdgeInsets.fromLTRB(24, arriba + 14, 16, 18),
      decoration: const BoxDecoration(
        gradient: Cafe.degradado,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${saludo(ahora)},',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Cafe.latte.withValues(alpha: 0.9),
                      ),
                    ),
                    Text(
                      AppState.instance.nombre,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      fechaLarga(ahora),
                      style: TextStyle(
                        fontSize: 17,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Ajustes',
                onPressed: () => mostrarAjustesAvisos(context),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(52, 52),
                ),
                icon: const Icon(Icons.settings_rounded, size: 26),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            total == 1 ? '$tomadas de 1 toma' : '$tomadas de $total tomas',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Ajustes de avisos
// -----------------------------------------------------------------------------

Future<void> mostrarAjustesAvisos(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _AjustesAvisos(),
  );
}

class _AjustesAvisos extends StatefulWidget {
  const _AjustesAvisos();

  @override
  State<_AjustesAvisos> createState() => _AjustesAvisosState();
}

class _AjustesAvisosState extends State<_AjustesAvisos> {
  bool? _permitidos;
  bool? _exactos;

  final _avisos = Notificaciones.instance;

  @override
  void initState() {
    super.initState();
    _revisar();
  }

  Future<void> _revisar() async {
    bool permitidos;
    bool exactos;
    try {
      permitidos = await _avisos.avisosActivados();
      exactos = await _avisos.alarmasExactasPermitidas();
    } catch (_) {
      permitidos = false;
      exactos = false;
    }
    if (!mounted) return;
    setState(() {
      _permitidos = permitidos;
      _exactos = exactos;
    });
  }

  void _cambiarNombre() {
    final nav = Navigator.of(context);
    nav.pop(); // cierra Ajustes
    nav.push(
      MaterialPageRoute<void>(builder: (_) => const RegistroScreen()),
    );
  }

  Future<void> _activarAvisos() async {
    final ok = await _avisos.pedirPermisos();
    await _revisar();
    if (!ok) {
      mostrarMensaje('Actívalos en Ajustes del teléfono > Apps > $kNombreApp > Notificaciones');
    }
  }

  Future<void> _activarExactos() async {
    await _avisos.pedirAlarmasExactas();
    mostrarMensaje('Activa el permiso y vuelve a abrir la app.');
  }

  Future<void> _probarAhora() async {
    await _avisos.mostrarPrueba();
    mostrarMensaje('Listo, revisa tus notificaciones.');
  }

  Future<void> _probarEnUnMinuto() async {
    await _avisos.programarPruebaEnUnMinuto();
    mostrarMensaje('Te llegará un aviso en 1 minuto. Puedes salir de la app.');
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ajustes', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          Tarjeta(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            onTap: _cambiarNombre,
            child: Row(
              children: [
                const Icon(Icons.person_rounded, color: Cafe.cafe, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tu nombre',
                        style: TextStyle(fontSize: 14, color: Cafe.textoSuave),
                      ),
                      Text(
                        AppState.instance.nombre,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: _cambiarNombre, child: const Text('Cambiar')),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('Avisos', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Revisa que todo esté listo para que te lleguen los recordatorios.',
            style: TextStyle(fontSize: 16, color: Cafe.textoSuave),
          ),
          const SizedBox(height: 14),
          _fila(
            icono: Icons.notifications_rounded,
            titulo: 'Permiso para avisar',
            ok: _permitidos,
            textoBoton: 'Activar',
            alPresionar: _activarAvisos,
          ),
          const SizedBox(height: 10),
          _fila(
            icono: Icons.alarm_on_rounded,
            titulo: 'Avisos a la hora exacta',
            ok: _exactos,
            textoBoton: 'Permitir',
            alPresionar: _activarExactos,
          ),
          const SizedBox(height: 22),
          Text('Volumen de la alarma', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Suave')),
              ButtonSegment(value: 1, label: Text('Media')),
              ButtonSegment(value: 2, label: Text('Fuerte')),
            ],
            selected: {AppState.instance.volumen},
            onSelectionChanged: (s) async {
              await AppState.instance.cambiarVolumen(s.first);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _probarAhora,
            icon: const Icon(Icons.notifications_rounded),
            label: const Text('Probar un aviso ahora'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _probarEnUnMinuto,
            icon: const Icon(Icons.timer_rounded),
            label: const Text('Probar en 1 minuto'),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Cafe.ambarClaro,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.battery_alert_rounded, color: Cafe.ambar),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Si los avisos no llegan, entra a Ajustes del teléfono > Batería '
                    'y quita el ahorro de batería para esta app.',
                    style: TextStyle(fontSize: 15, color: Cafe.espresso),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fila({
    required IconData icono,
    required String titulo,
    required bool? ok,
    required String textoBoton,
    required VoidCallback alPresionar,
  }) {
    return Tarjeta(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icono, color: Cafe.cafe, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          if (ok == null)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else if (ok)
            const Etiqueta(
              icono: Icons.check_rounded,
              texto: 'Listo',
              color: Cafe.verde,
              fondo: Cafe.verdeClaro,
            )
          else
            TextButton(onPressed: alPresionar, child: Text(textoBoton)),
        ],
      ),
    );
  }
}
