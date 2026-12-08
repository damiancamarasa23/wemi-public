import React, { useEffect, useState } from 'react';
import { Text, View } from 'react-native';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { C } from '../theme';
import { Aviso, Boton, Cargando, Pantalla, Subtitulo, Titulo, textoError } from '../ui';
import { abrirWhatsApp, linkFeedback } from '../compartir';

type Participante = { usuario_id: string; nombre: string; apellido: string; celular: string; respondio: boolean; asistio: boolean | null; puntaje: number | null; comentario: string | null };

/** Para quien organiza: pide feedback, de a una persona, por WhatsApp, y ve lo que fueron contestando. */
export default function ObtenerFeedback({ evento, onVolver }: { evento: { id: string; titulo: string }; onVolver: () => void }) {
  const [lista, setLista] = useState<Participante[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [pedidos, setPedidos] = useState<string[]>([]);

  const cargar = () => supabase.rpc('participantes_para_feedback', { p_evento: evento.id }).then(({ data, error: e }) => {
    if (e) setError(textoError(e)); else { setError(null); setLista((data ?? []) as Participante[]); }
  });
  // Las respuestas se van actualizando solas mientras la pantalla está abierta.
  useEffect(() => {
    cargar();
    const t = setInterval(cargar, 15000);
    // Al volver a la pestaña (por ejemplo desde WhatsApp) se actualiza enseguida, para no pedirle de nuevo a quien ya contestó.
    const alVolver = () => { if (typeof document === 'undefined' || document.visibilityState === 'visible') cargar(); };
    if (typeof document !== 'undefined') document.addEventListener('visibilitychange', alVolver);
    return () => { clearInterval(t); if (typeof document !== 'undefined') document.removeEventListener('visibilitychange', alVolver); };
  }, [evento.id]);

  function pedir(p: Participante) {
    const texto = `¿Qué tal estuvo tu evento? Gracias por venir a "${evento.titulo}". Contame cómo la pasaste para que el próximo sea mejor: ${linkFeedback(evento.id)}`;
    abrirWhatsApp(texto, p.celular);
    setPedidos((x) => (x.includes(p.usuario_id) ? x : [...x, p.usuario_id]));
  }

  return (
    <Pantalla onSalir={onVolver} textoSalir="Volver" ancho="medio">
      <Titulo>Feedback de "{evento.titulo}"</Titulo>
      <Subtitulo>Pedile a cada persona que se sumó que cuente cómo le fue. Se abre WhatsApp con el mensaje listo para enviar. Las respuestas aparecen acá a medida que llegan.</Subtitulo>
      {error ? <Aviso texto={error} /> : null}
      {lista === null ? <Cargando filas={3} alto={72} /> : lista.length === 0 ? (
        <Aviso tipo="info" texto="Nadie más se sumó a este evento." />
      ) : (
        <View style={{ gap: 12 }}>
          {lista.map((p) => (
            <View key={p.usuario_id} style={{ backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 14, gap: 10 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
                <Avatar url={null} nombre={p.nombre} apellido={p.apellido} tam={44} />
                <Text numberOfLines={1} style={{ flex: 1, fontSize: 17, fontWeight: '600', color: C.ink }}>{`${p.nombre} ${p.apellido}`.trim()}</Text>
                {!p.respondio ? (
                  <View style={{ width: 190 }}><Boton texto={pedidos.includes(p.usuario_id) ? 'Pedir de nuevo' : 'Pedir feedback'} compacto contorno={pedidos.includes(p.usuario_id)} onPress={() => pedir(p)} /></View>
                ) : null}
              </View>
              {p.respondio ? (
                p.asistio ? (
                  <View style={{ gap: 4 }}>
                    <Text style={{ fontSize: 16, fontWeight: '700', color: C.ok }}>Puntaje: {p.puntaje} de 5</Text>
                    {p.comentario ? <Text style={{ fontSize: 15, lineHeight: 22, color: C.ink }}>{p.comentario}</Text> : null}
                  </View>
                ) : <Text style={{ fontSize: 15, color: C.muted }}>Dijo que no asistió.</Text>
              ) : null}
            </View>
          ))}
        </View>
      )}
    </Pantalla>
  );
}
