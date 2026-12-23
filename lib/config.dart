/// Ajustes rápidos de la app.

/// Nombre que aparece arriba en la app.
const String kNombreApp = 'Mis Pastillas';

/// Máximo de días para un tratamiento temporal (Android permite
/// un número limitado de avisos programados por app).
const int kMaxDiasTemporal = 90;

/// Cuántos minutos ANTES de la hora se puede marcar "Ya me la tomé".
/// 0 = el botón se activa exactamente a la hora de la toma.
/// (Por ejemplo, con 15 se podría marcar desde las 7:45 una toma de las 8:00).
const int kMinutosAntesPermitidos = 0;

/// Hora del aviso "mañana tienes cita" (minutos desde la medianoche).
const int kHoraAvisoDiaAntes = 20 * 60; // 8:00 p. m.

/// Si no marca la pastilla, la alarma vuelve a sonar cada tantos minutos...
const int kMinutosEntreAlarmas = 10;

/// ...este número de veces (12 x 10 min = 2 horas).
const int kRepeticiones = 12;

/// Cuánto suena cada alarma si nadie la atiende.
const int kSegundosSonando = 60;

/// Días por adelantado y máximo de alarmas repetidas que se dejan programadas.
const int kDiasInsistenciaProgramados = 7;
const int kMaxRepeticionesProgramadas = 200;
