import { supabase } from './supabase';
import { AMBIENTE } from './datos';

export type Fase =
  | 'cargando' | 'bienvenida' | 'ingreso' | 'cuenta' | 'cuenta-completar'
  | 'motivacion' | 'intereses' | 'ambiente' | 'social' | 'logistica' | 'home';

/** Mira qué parte del registro completo falta y devuelve el paso que corresponde ('home' si ya está todo). */
export async function pasoPendiente(): Promise<Fase> {
  const { data: p } = await supabase.from('mi_perfil').select('motivacion,intereses,respuestas').maybeSingle();
  if (!p || !p.motivacion || p.motivacion.length === 0) return 'motivacion';
  // Basta con haber contestado intereses alguna vez: si después se suma una categoría nueva al catálogo,
  // no se obliga a repetir el registro (la persona la completa desde "Mis intereses").
  const contestadas = (p.intereses ?? []).filter((i: { nivel: string | null }) => i.nivel).length;
  if (contestadas === 0) return 'intereses';
  const respuestas = (p.respuestas ?? {}) as Record<string, unknown>;
  if (!AMBIENTE.some((q) => q.pregunta in respuestas)) return 'ambiente';
  if (!('social_sociable' in respuestas)) return 'social';
  if (!('logistica_rutina' in respuestas)) return 'logistica';
  return 'home';
}
