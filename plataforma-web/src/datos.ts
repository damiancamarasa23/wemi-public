export type Pais = 'AR' | 'ES';

export const PAISES: { clave: Pais; texto: string; prefijo: string }[] = [
  { clave: 'AR', texto: 'Argentina', prefijo: '+54' },
  { clave: 'ES', texto: 'España', prefijo: '+34' },
];

export const PROVINCIAS: Record<Pais, string[]> = {
  AR: [
    'Ciudad Autónoma de Buenos Aires', 'Buenos Aires', 'Catamarca', 'Chaco', 'Chubut', 'Córdoba', 'Corrientes',
    'Entre Ríos', 'Formosa', 'Jujuy', 'La Pampa', 'La Rioja', 'Mendoza', 'Misiones', 'Neuquén', 'Río Negro',
    'Salta', 'San Juan', 'San Luis', 'Santa Cruz', 'Santa Fe', 'Santiago del Estero', 'Tierra del Fuego', 'Tucumán',
  ],
  ES: [
    'Álava', 'Albacete', 'Alicante', 'Almería', 'Asturias', 'Ávila', 'Badajoz', 'Barcelona', 'Bizkaia', 'Burgos',
    'Cáceres', 'Cádiz', 'Cantabria', 'Castellón', 'Ceuta', 'Ciudad Real', 'Córdoba', 'A Coruña', 'Cuenca', 'Gipuzkoa',
    'Girona', 'Granada', 'Guadalajara', 'Huelva', 'Huesca', 'Illes Balears', 'Jaén', 'La Rioja', 'Las Palmas', 'León',
    'Lleida', 'Lugo', 'Madrid', 'Málaga', 'Melilla', 'Murcia', 'Navarra', 'Ourense', 'Palencia', 'Pontevedra',
    'Salamanca', 'Santa Cruz de Tenerife', 'Segovia', 'Sevilla', 'Soria', 'Tarragona', 'Teruel', 'Toledo', 'Valencia',
    'Valladolid', 'Zamora', 'Zaragoza',
  ],
};

export const RANGOS: { clave: string; texto: string }[] = [
  { clave: '18-34', texto: '18 a 34' },
  { clave: '35-44', texto: '35 a 44' },
  { clave: '45-54', texto: '45 a 54' },
  { clave: '55-64', texto: '55 a 64' },
  { clave: '65-74', texto: '65 a 74' },
  { clave: '75+', texto: '75 o más' },
];

export const MOTIVACIONES: { clave: string; texto: string }[] = [
  { clave: 'conocer_gente', texto: 'Conocer gente nueva' },
  { clave: 'reconectar', texto: 'Reconectar con conocidos con quienes te ves poco' },
  { clave: 'afianzar', texto: 'Afianzar vínculos con personas que ya ves' },
  { clave: 'probar_cosas', texto: 'Probar cosas nuevas' },
];

export const GRUPOS: Record<string, string> = {
  comer_beber: 'Comer y beber',
  arte_cultura: 'Arte y cultura',
  aire_movimiento: 'Aire libre y movimiento',
  hacer_compartir: 'Hacer y compartir',
};
export const ORDEN_GRUPOS = ['comer_beber', 'arte_cultura', 'aire_movimiento', 'hacer_compartir'];

export const AMBIENTE: { pregunta: string; opciones: { clave: string; texto: string }[] }[] = [
  { pregunta: 'ambiente_aforo', opciones: [{ clave: 'multitudinario', texto: 'Multitudinario' }, { clave: 'intimo', texto: 'Íntimo' }] },
  { pregunta: 'ambiente_energia', opciones: [{ clave: 'animado', texto: 'Animado' }, { clave: 'tranquilo', texto: 'Tranquilo' }] },
  { pregunta: 'ambiente_formalidad', opciones: [{ clave: 'formal', texto: 'Formal' }, { clave: 'informal', texto: 'Informal' }] },
  { pregunta: 'ambiente_lugar', opciones: [{ clave: 'aire_libre', texto: 'Aire libre' }, { clave: 'bajo_techo', texto: 'Bajo techo' }] },
  { pregunta: 'ambiente_momento', opciones: [{ clave: 'de_dia', texto: 'De día' }, { clave: 'de_noche', texto: 'De noche' }] },
  { pregunta: 'ambiente_movimiento', opciones: [{ clave: 'sentado', texto: 'Sentado' }, { clave: 'en_movimiento', texto: 'En movimiento' }] },
];

/** Arma el celular en formato internacional. Devuelve null si no tiene el largo esperado. */
export function aE164(pais: Pais, entrada: string): string | null {
  let d = entrada.replace(/\D/g, '');
  if (pais === 'AR') {
    d = d.replace(/^0+/, '');
    return d.length === 10 ? '+549' + d : null;
  }
  return d.length === 9 ? '+34' + d : null;
}

export const AYUDA_CELULAR: Record<Pais, string> = {
  AR: 'Código de área y número, sin 0 ni 15. Ejemplo: 11 2345 6789',
  ES: 'Los 9 números del celular. Ejemplo: 612 345 678',
};

/* ---------- Tu estilo social ---------- */
export const ESTILO_SOCIAL = {
  sociable: { pregunta: 'social_sociable', texto: 'Del 1 al 5, ¿te describirías como una persona reservada o muy sociable?', izq: 'Reservada', der: 'Muy sociable' },
  desconocidos: { pregunta: 'social_desconocidos', texto: 'Del 1 al 5, ¿qué tan fácil te resulta conversar con desconocidos?', izq: 'Muy difícil', der: 'Muy fácil' },
  grupo: {
    pregunta: 'social_tamano_grupo', texto: '¿Qué tamaño de grupo te resulta cómodo?', ayuda: 'Marcá todos los que apliquen.',
    opciones: [{ clave: '2_3', texto: '2-3' }, { clave: '4_5', texto: '4-5' }, { clave: '6_8', texto: '6-8' }, { clave: '9_12', texto: '9-12' }, { clave: 'mas_12', texto: 'Más de 12' }],
  },
  encuentro: {
    pregunta: 'social_tipo_encuentro', texto: '¿Qué tipo de encuentro preferís?', ayuda: 'Marcá todos los que apliquen.',
    opciones: [
      { clave: 'foco_comun', texto: 'Con intereses comunes (una cata, una película, etc.)' },
      { clave: 'conversacion_libre', texto: 'Conversación libre' },
    ],
  },
};

/** Lee lo guardado del tipo de encuentro. Antes se elegía una sola opción ("ambos" = las dos); se sigue entendiendo. */
export function leerEncuentro(v: unknown): string[] {
  if (Array.isArray(v)) return v.filter((x): x is string => typeof x === 'string');
  if (v === 'ambos') return ['foco_comun', 'conversacion_libre'];
  return typeof v === 'string' ? [v] : [];
}

/* ---------- Logística y recurrencia ---------- */
export const LOGISTICA = {
  mes: {
    pregunta: 'logistica_encuentros_mes', texto: '¿Cuántos encuentros al mes sería lo ideal para vos?', ayuda: 'Marcá todos los que apliquen.',
    opciones: [{ clave: '1', texto: '1' }, { clave: '2', texto: '2' }, { clave: '3_4', texto: '3-4' }, { clave: 'mas_4', texto: 'Más de 4' }],
  },
  rutina: {
    pregunta: 'logistica_rutina', texto: '¿Preferís que los encuentros sean siempre el mismo día y a la misma hora, o que varíen?', ayuda: 'Marcá todos los que apliquen.',
    opciones: [{ clave: 'fijo', texto: 'Siempre el mismo día y a la misma hora' }, { clave: 'variable', texto: 'Que varíen' }],
  },
  disponibilidad: {
    pregunta: 'disponibilidad', texto: '¿Cuándo estás disponible?', ayuda: 'Elegí las franjas que te sirven. Podés marcar varias.',
    dias: [{ clave: 'semana', texto: 'Entre semana' }, { clave: 'fin_de_semana', texto: 'Fines de semana' }],
    franjas: [{ clave: 'manana', texto: 'Mañana' }, { clave: 'tarde', texto: 'Tarde' }, { clave: 'noche', texto: 'Noche' }],
  },
};

/* ---------- Eventos ---------- */
export const COSAS_A_SABER: { clave: string; texto: string }[] = [
  { clave: 'movilidad_reducida', texto: 'Movilidad reducida' },
  { clave: 'kids_friendly', texto: 'Kids friendly' },
  { clave: 'pets_friendly', texto: 'Pets friendly' },
];

/** Texto de cada opción de ambiente (para mostrar en las tarjetas). */
export const TEXTO_AMBIENTE: Record<string, string> = Object.fromEntries(
  AMBIENTE.flatMap((q) => q.opciones.map((o) => [o.clave, o.texto])),
);

/** Lee una respuesta de "marcar varias". Antes algunas se elegían de a una (un texto suelto); se sigue entendiendo. */
export function leerVarias(v: unknown): string[] {
  if (Array.isArray(v)) return v.filter((x): x is string => typeof x === 'string');
  return typeof v === 'string' ? [v] : [];
}
