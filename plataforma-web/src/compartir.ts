export function esCelular(): boolean {
  if (typeof navigator === 'undefined') return false;
  const ua = navigator.userAgent || '';
  const tactil = /Macintosh/.test(ua) && (navigator.maxTouchPoints || 0) > 1; // iPad
  return /Android|iPhone|iPad|iPod|Mobile/i.test(ua) || tactil;
}

/** Abre WhatsApp con un mensaje ya escrito. Celular: selector de chats de la app. Computadora: app de escritorio o WhatsApp Web. */
export function abrirWhatsApp(texto: string, celular?: string) {
  const q = encodeURIComponent(texto);
  const num = (celular ?? '').replace(/\D/g, '');
  const url = num ? `https://wa.me/${num}?text=${q}` : esCelular() ? `https://wa.me/?text=${q}` : `https://api.whatsapp.com/send/?text=${q}&type=custom_url&app_absent=0`;
  // Sin la opción "noopener": con ella window.open siempre devuelve null y se creería que el navegador bloqueó la ventana.
  const w = window.open(url, '_blank');
  if (w) w.opener = null;
  else window.location.href = url; // solo si el navegador bloqueó la pestaña nueva
}

/** Link para que quien se sumó a un evento ya finalizado cuente cómo le fue. */
export function linkFeedback(eventoId: string): string {
  const base = (process.env.EXPO_PUBLIC_URL_PUBLICA || window.location.origin).replace(/\/+$/, '');
  return `${base}/?feedback=${eventoId}`;
}

/** Link para invitar a Wemi (y, si se pasa, a un evento puntual). */
export function linkInvitacion(codigo: string, eventoId?: string): string {
  const p = new URLSearchParams();
  if (eventoId) p.set('evento', eventoId);
  p.set('inv', codigo);
  // EXPO_PUBLIC_URL_PUBLICA permite que los links apunten al sitio publicado aunque se esté probando en localhost.
  const base = (process.env.EXPO_PUBLIC_URL_PUBLICA || window.location.origin).replace(/\/+$/, '');
  return `${base}/?${p.toString()}`;
}

export function textoInvitacionEvento(o: { nombre?: string; titulo: string; cuando?: string; lugar?: string | null; link: string }): string {
  const donde = o.lugar ? ` en ${o.lugar}` : '';
  const cuando = o.cuando ? ` (${o.cuando})` : '';
  const quien = o.nombre ? `${o.nombre} te invita` : 'Te invito';
  return `${quien} a "${o.titulo}"${cuando}${donde}. Mirá los detalles y confirmá si venís en Wemi: ${o.link}`;
}

export const puedeCompartirNativo = () => typeof navigator !== 'undefined' && typeof (navigator as { share?: unknown }).share === 'function';

export async function compartirNativo(texto: string, titulo: string) {
  try { await (navigator as unknown as { share: (d: { title: string; text: string }) => Promise<void> }).share({ title: titulo, text: texto }); } catch { /* la persona cerró el menú */ }
}

export async function copiarTexto(texto: string): Promise<boolean> {
  try { await navigator.clipboard.writeText(texto); return true; } catch { return false; }
}
