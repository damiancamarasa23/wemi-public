// Tipos y textos de los eventos (fechas, lugares, anotados). Sin pantallas ni llamadas a Supabase.

export type DelCirculo = { evento_id: string; usuario_id: string; nombre: string; apellido: string };

export type EventoMio = {
  id: string; titulo: string; descripcion: string | null; fecha_inicio: string | null; fecha_fin: string | null; con_hora: boolean;
  lugar: string | null; direccion: string | null; barrio: string | null; precio_texto: string | null; url: string | null;
  origen: 'propio' | 'importado'; estado: 'me_anoto' | 'pendiente' | 'cancelado'; intereses: string[]; anotados: number;
  aforo: number | null; ambiente: Record<string, string[]> | null; cosas_a_saber: string[]; categorias: string[]; es_mio: boolean; invitado: boolean;
  cancelado?: boolean; cancelado_motivo?: string | null; finalizado?: boolean;
  visibilidad?: 'todo_wemi' | 'circulo_de_circulo' | 'circulo' | 'invitados'; mi_participacion?: string;
};

const DIAS = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/** Lee "2026-11-12T20:00:00" sin pasar por zonas horarias (la hora es la local del lugar). */
function partes(s: string) {
  const m = /^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2}))?/.exec(s);
  if (!m) return null;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  return { y, mo, d, hh: m[4], mm: m[5], dia: DIAS[new Date(Date.UTC(y, mo - 1, d)).getUTCDay()] };
}

export function textoFecha(inicio: string | null, fin: string | null, conHora: boolean): string {
  const a = inicio ? partes(inicio) : null;
  const b = fin ? partes(fin) : null;
  if (!a && !b) return 'Fecha a confirmar';
  const una = (p: NonNullable<ReturnType<typeof partes>>, hora: boolean) =>
    `${p.dia} ${p.d} ${MESES[p.mo - 1]}${hora && p.hh ? `, ${p.hh}:${p.mm} hs` : ''}`;
  if (a && (!b || (a.y === b.y && a.mo === b.mo && a.d === b.d))) return una(a, conHora);
  if (a && b) return `Del ${a.d} ${MESES[a.mo - 1]}${a.y !== b.y ? ` ${a.y}` : ''} al ${b.d} ${MESES[b.mo - 1]} ${b.y}`;
  return una((a ?? b)!, conHora);
}

export function textoLugares(aforo: number, anotados: number): string {
  const quedan = aforo - anotados;
  if (quedan <= 0) return `Completo: ${aforo} lugares`;
  return quedan === 1 ? `Queda 1 lugar de ${aforo}` : `Quedan ${quedan} lugares de ${aforo}`;
}

export function textoAnotados(n: number, anotado: boolean): string {
  if (anotado) return n <= 1 ? 'Sos la primera persona en sumarte' : n === 2 ? 'Te sumaste con 1 persona más' : `Te sumaste con otras ${n - 1} personas`;
  if (n === 0) return 'Sé la primera persona en sumarte';
  return n === 1 ? '1 persona ya se sumó' : `${n} personas ya se sumaron`;
}
