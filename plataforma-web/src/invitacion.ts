import { supabase } from './supabase';

const CLAVE = 'wemi_inv';
const CLAVE_EVENTO = 'wemi_evento';
const CLAVE_FEEDBACK = 'wemi_feedback';

/** Si la página se abrió con un link de invitación (?inv=CODIGO), guarda el código y limpia la dirección. */
export function capturarCodigoDelLink() {
  try {
    const u = new URL(window.location.href);
    const c = u.searchParams.get('inv');
    const ev = u.searchParams.get('evento');
    const fb = u.searchParams.get('feedback');
    if (c) localStorage.setItem(CLAVE, c.slice(0, 40));
    if (ev && /^[0-9a-f-]{36}$/i.test(ev)) localStorage.setItem(CLAVE_EVENTO, ev);
    if (fb && /^[0-9a-f-]{36}$/i.test(fb)) localStorage.setItem(CLAVE_FEEDBACK, fb);
    if (c || ev || fb) {
      u.searchParams.delete('inv');
      u.searchParams.delete('evento');
      u.searchParams.delete('feedback');
      window.history.replaceState({}, '', u.pathname + u.search + u.hash);
    }
  } catch { /* si el navegador no deja guardar, se sigue sin invitación */ }
}

export function codigoGuardado(): string | null {
  try { return localStorage.getItem(CLAVE); } catch { return null; }
}

export function eventoGuardado(): string | null {
  try { return localStorage.getItem(CLAVE_EVENTO); } catch { return null; }
}

export function feedbackGuardado(): string | null {
  try { return localStorage.getItem(CLAVE_FEEDBACK); } catch { return null; }
}

export function olvidarFeedback() { olvidar(CLAVE_FEEDBACK); }

function olvidar(clave: string) {
  try { localStorage.removeItem(clave); } catch { /* nada */ }
}

/** Título del evento al que invitaron (para mostrarlo antes de crear la cuenta). */
export async function tituloDeEvento(id: string): Promise<string | null> {
  const { data, error } = await supabase.rpc('evento_titulo_publico', { p_evento: id });
  return error || !data ? null : String(data);
}

/** Nombre de pila de quien invitó (para mostrarlo antes de crear la cuenta). */
export async function nombreDeQuienInvita(codigo: string): Promise<string | null> {
  const { data, error } = await supabase.rpc('nombre_de_quien_invita', { p_codigo: codigo });
  return error || !data ? null : String(data);
}

/**
 * Con la sesión ya iniciada, registra la invitación al círculo y/o al evento.
 * Si falla por conexión, conserva los datos para reintentar.
 * Devuelve el id del evento si la persona llegó por el link de un evento (y se registró bien), o null.
 */
export async function procesarInvitacion(): Promise<string | null> {
  const codigo = codigoGuardado();
  if (codigo) {
    const { error } = await supabase.rpc('registrar_invitacion', { p_codigo: codigo });
    if (!error) olvidar(CLAVE);
  }
  let porEvento: string | null = null;
  const evento = eventoGuardado();
  if (evento) {
    const { data, error } = await supabase.rpc('registrar_invitacion_evento', { p_evento: evento });
    if (!error) { olvidar(CLAVE_EVENTO); if (data === 'ok') porEvento = evento; }
  }
  return porEvento;
}
