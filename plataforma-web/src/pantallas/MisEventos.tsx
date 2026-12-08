import React, { useCallback, useEffect, useState } from 'react';
import { Text, View } from 'react-native';
import { supabase } from '../supabase';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Cargando, textoError, useAncho } from '../ui';
import { DelCirculo, EventoMio } from '../eventos';
import { Descartado, Tarjeta } from './TarjetaEvento';
import EventosPasados, { FinalizadosRecientes, Pasado } from './EventosPasados';

type PropsGrupo = {
  titulo: string; ayuda?: string; lista: EventoMio[]; grande: boolean; nombre?: string; trabajando: string | null; delCirculo: DelCirculo[];
  onResponder: (ev: EventoMio, r: 'me_anoto' | 'no_me_interesa' | 'pendiente', participacion?: string) => void;
  onEditar: (id: string) => void; onCancelar: (ev: EventoMio, motivo: string) => Promise<boolean>;
  onFinalizar: (ev: EventoMio) => Promise<boolean>; onFeedback: (ev: EventoMio) => void;
};

/**
 * Grupo de tarjetas con título. Está FUERA de MisEventos a propósito: definido adentro, React lo trata como un
 * componente nuevo en cada actualización y vuelve a crear las tarjetas (se cerraban los paneles de cancelar/compartir).
 */
function Grupo({ titulo, ayuda, lista, grande, nombre, trabajando, delCirculo, onResponder, onEditar, onCancelar, onFinalizar, onFeedback }: PropsGrupo) {
  if (lista.length === 0) return null;
  return (
    <View style={{ gap: 12 }}>
      <View style={{ gap: 2 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink }}>{titulo}</Text>
          <Text style={{ fontSize: 13, fontWeight: '700', color: C.muted, backgroundColor: C.line, borderRadius: 999, paddingHorizontal: 9, paddingVertical: 2, overflow: 'hidden' }}>{lista.length}</Text>
        </View>
        {ayuda ? <Text style={{ fontSize: 15, color: C.muted }}>{ayuda}</Text> : null}
      </View>
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 16, alignItems: 'stretch', justifyContent: 'space-between' }}>
        {lista.map((ev) => (
          <Tarjeta
            key={ev.id} ev={ev} nombre={nombre} ancho={grande ? '48.5%' : '100%'} ocupado={trabajando === ev.id}
            onResponder={(r, p) => onResponder(ev, r, p)} onEditar={() => onEditar(ev.id)} onCancelar={(m) => onCancelar(ev, m)} onFinalizar={() => onFinalizar(ev)} onFeedback={() => onFeedback(ev)}
            circulo={delCirculo.filter((c) => c.evento_id === ev.id)}
          />
        ))}
      </View>
    </View>
  );
}

export default function MisEventos({ onIrAIntereses, aviso, nombre, destacado, onEditar, onFeedback }: { onIrAIntereses: () => void; aviso?: string | null; nombre?: string; destacado?: string | null; onEditar: (id: string) => void; onFeedback: (ev: { id: string; titulo: string }) => void }) {
  const grande = useAncho();
  const [eventos, setEventos] = useState<EventoMio[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [trabajando, setTrabajando] = useState<string | null>(null);
  const [deshacer, setDeshacer] = useState<{ id: string; titulo: string } | null>(null);
  const [delCirculo, setDelCirculo] = useState<DelCirculo[]>([]);
  const [pasados, setPasados] = useState<Pasado[]>([]);

  const cargar = useCallback(async () => {
    // Las dos consultas salen juntas. Si la del círculo falla, la lista de eventos igual se muestra.
    const [{ data, error: e }, { data: c }, { data: p }] = await Promise.all([supabase.rpc('mis_eventos'), supabase.rpc('circulo_en_eventos'), supabase.rpc('mis_eventos_pasados')]);
    if (e) return setError(textoError(e));
    setError(null);
    setEventos((data ?? []) as EventoMio[]);
    setDelCirculo((c ?? []) as DelCirculo[]);
    setPasados((p ?? []) as Pasado[]);
  }, []);

  useEffect(() => { cargar(); }, [cargar]);

  async function responder(ev: EventoMio, respuesta: 'me_anoto' | 'no_me_interesa' | 'pendiente', participacion?: string) {
    setTrabajando(ev.id);
    setError(null);
    const { error: e } = await supabase.rpc('responder_evento', { p_evento: ev.id, p_respuesta: respuesta, p_participacion: participacion ?? null });
    setTrabajando(null);
    if (e) return setError(textoError(e));
    setDeshacer(respuesta === 'no_me_interesa' ? { id: ev.id, titulo: ev.titulo } : null);
    await cargar();
  }

  async function cancelarEvento(ev: EventoMio, motivo: string): Promise<boolean> {
    setError(null);
    const { error: e } = await supabase.rpc('cancelar_evento', { p_evento: ev.id, p_motivo: motivo.trim() || null });
    if (e) { setError(textoError(e)); return false; }
    await cargar();
    return true;
  }

  async function finalizarEvento(ev: EventoMio): Promise<boolean> {
    setError(null);
    const { error: e } = await supabase.rpc('finalizar_evento', { p_evento: ev.id });
    if (e) { setError(textoError(e)); return false; }
    await cargar();
    onFeedback({ id: ev.id, titulo: ev.titulo });
    return true;
  }

  async function deshacerDescarte() {
    if (!deshacer) return;
    const { id } = deshacer;
    setDeshacer(null);
    const { error: e } = await supabase.rpc('responder_evento', { p_evento: id, p_respuesta: 'pendiente' });
    if (e) setError(textoError(e));
    await cargar();
  }

  if (!eventos) return error ? <Aviso texto={error} /> : <Cargando />;

  // Las invitaciones por link van arriba de todo; la del link que se acaba de abrir, primera.
  const invitaciones = eventos
    .filter((e) => e.estado === 'pendiente' && e.invitado && !e.finalizado)
    .sort((a, b) => Number(b.id === destacado) - Number(a.id === destacado));
  const anotados = eventos.filter((e) => e.estado === 'me_anoto' && !e.finalizado);
  const propuestos = eventos.filter((e) => e.estado === 'pendiente' && !e.invitado && !e.finalizado);
  const cancelados = eventos.filter((e) => e.estado === 'cancelado' && !e.finalizado);
  const yaAnotadoDestacado = destacado ? anotados.find((e) => e.id === destacado) : undefined;

  if (eventos.length === 0) {
    return (
      <View style={{ gap: 14 }}>
        {aviso ? <Aviso tipo="ok" texto={aviso} /> : null}
        <FinalizadosRecientes lista={pasados} onFeedback={onFeedback} />
        {error ? <Aviso texto={error} /> : null}
        {deshacer ? <Descartado titulo={deshacer.titulo} onDeshacer={deshacerDescarte} /> : null}
        <View style={{ alignItems: 'center', gap: 14, paddingVertical: 24, maxWidth: 560, alignSelf: 'center', width: '100%' }}>
          <View style={{ width: 72, height: 72, borderRadius: 36, backgroundColor: C.soft, alignItems: 'center', justifyContent: 'center' }}>
            <Icono nombre="calendario" color={C.accTxt} tam={34} />
          </View>
          <Text style={{ fontFamily: FUENTE.titulo, fontSize: 20, fontWeight: '700', color: C.ink, textAlign: 'center' }}>Todavía no hay eventos para vos</Text>
          <Text style={{ fontSize: 16, lineHeight: 23, color: C.muted, textAlign: 'center' }}>
            Te vamos a proponer eventos que coincidan con tus intereses. Mientras tanto, podés revisar y ajustar lo que marcaste.
          </Text>
          <View style={{ width: '100%', maxWidth: 280 }}><Boton texto="Ver mis intereses" onPress={onIrAIntereses} /></View>
        </View>
        <EventosPasados lista={pasados} onFeedback={onFeedback} />
      </View>
    );
  }

  return (
    <View style={{ gap: 24 }}>
      {aviso ? <Aviso tipo="ok" texto={aviso} /> : null}
      <FinalizadosRecientes lista={pasados} onFeedback={onFeedback} />
      {error ? <Aviso texto={error} /> : null}
      {deshacer ? <Descartado titulo={deshacer.titulo} onDeshacer={deshacerDescarte} /> : null}
      {yaAnotadoDestacado ? <Aviso tipo="ok" texto={`Ya estás anotado en "${yaAnotadoDestacado.titulo}".`} /> : null}
      <Grupo grande={grande} nombre={nombre} trabajando={trabajando} onResponder={responder} onEditar={onEditar} onCancelar={cancelarEvento} onFinalizar={finalizarEvento} onFeedback={onFeedback} delCirculo={delCirculo} titulo={invitaciones.length === 1 ? 'Te invitaron a este evento' : 'Te invitaron'} ayuda="Decidinos si querés sumarte." lista={invitaciones} />
      <Grupo grande={grande} nombre={nombre} trabajando={trabajando} onResponder={responder} onEditar={onEditar} onCancelar={cancelarEvento} onFinalizar={finalizarEvento} onFeedback={onFeedback} delCirculo={delCirculo} titulo="Eventos a los que te sumaste" lista={anotados} />
      <Grupo grande={grande} nombre={nombre} trabajando={trabajando} onResponder={responder} onEditar={onEditar} onCancelar={cancelarEvento} onFinalizar={finalizarEvento} onFeedback={onFeedback} delCirculo={delCirculo} titulo="Te proponemos" ayuda="Coinciden con tus intereses. Decidinos si querés sumarte." lista={propuestos} />
      <Grupo grande={grande} nombre={nombre} trabajando={trabajando} onResponder={responder} onEditar={onEditar} onCancelar={cancelarEvento} onFinalizar={finalizarEvento} onFeedback={onFeedback} delCirculo={delCirculo} titulo="Eventos cancelados" ayuda="Se cancelaron. Podés quitarlos de tu lista." lista={cancelados} />
      <EventosPasados lista={pasados} onFeedback={onFeedback} />
    </View>
  );
}
