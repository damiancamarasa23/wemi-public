import React, { useState } from 'react';
import { Linking, Pressable, Text, View } from 'react-native';
import { C, FUENTE } from '../theme';
import { Boton } from '../ui';
import { textoFecha } from '../eventos';

export type Pasado = {
  id: string; titulo: string; descripcion: string | null; fecha_inicio: string | null; fecha_fin: string | null; con_hora: boolean;
  lugar: string | null; direccion: string | null; barrio: string | null; url: string | null; organizador: string | null;
  es_mio: boolean; cancelado: boolean; cancelado_motivo: string | null; finalizado: boolean; finalizado_en: string | null; anotados: number; mi_puntaje: number | null; feedback_pendientes: number | null;
};

function Fila({ ev, onFeedback }: { ev: Pasado; onFeedback: (e: { id: string; titulo: string }) => void }) {
  const [abierto, setAbierto] = useState(false);
  const donde = [ev.lugar, ev.barrio].filter(Boolean).join(' · ');
  return (
    <View style={{ backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 14 }}>
      <Pressable onPress={() => setAbierto((v) => !v)} accessibilityRole="button" accessibilityState={{ expanded: abierto }} style={{ padding: 14, gap: 4, minHeight: 56, justifyContent: 'center' }}>
        <Text style={{ fontSize: 16, fontWeight: '600', color: C.ink }}>{ev.titulo}</Text>
        <Text style={{ fontSize: 14, color: C.muted }}>
          {textoFecha(ev.fecha_inicio, ev.fecha_fin, ev.con_hora)}
          {ev.cancelado ? ' · Cancelado' : ev.mi_puntaje ? ` · Tu puntaje: ${ev.mi_puntaje}` : ''}
        </Text>
      </Pressable>
      {abierto ? (
        <View style={{ gap: 8, paddingHorizontal: 14, paddingBottom: 14 }}>
          {ev.cancelado && ev.cancelado_motivo ? <Text style={{ fontSize: 15, color: C.ink }}>Motivo: {ev.cancelado_motivo}</Text> : null}
          {donde || ev.direccion ? <Text style={{ fontSize: 15, color: C.muted }}>{[donde, ev.direccion].filter(Boolean).join(' — ')}</Text> : null}
          {ev.descripcion ? <Text style={{ fontSize: 15, lineHeight: 22, color: C.ink }}>{ev.descripcion}</Text> : null}
          <Text style={{ fontSize: 14, color: C.muted }}>
            {ev.es_mio ? 'Lo organizaste vos.' : ev.organizador ? `Organizó ${ev.organizador}.` : ''}
            {ev.anotados > 0 ? ` Se sumaron ${ev.anotados} ${ev.anotados === 1 ? 'persona' : 'personas'}.` : ''}
          </Text>
          {ev.url ? (
            <Pressable onPress={() => Linking.openURL(ev.url!)} accessibilityRole="link" style={{ minHeight: 32, justifyContent: 'center', alignSelf: 'flex-start' }}>
              <Text style={{ fontSize: 15, color: C.acc, textDecorationLine: 'underline', fontWeight: '600' }}>Más información</Text>
            </Pressable>
          ) : null}
          {ev.es_mio && ev.finalizado ? <Boton texto="Ver feedback" compacto contorno onPress={() => onFeedback({ id: ev.id, titulo: ev.titulo })} /> : null}
        </View>
      ) : null}
    </View>
  );
}

const SEMANA = 7 * 24 * 3600 * 1000;
/** Eventos que quien organiza finalizó en la última semana y a los que todavía les falta feedback: se muestran arriba para que no se olvide de pedirlo. Cuando ya contestaron todos pasan a "Eventos pasados", con "Ver feedback". */
export const esReciente = (e: Pasado) => e.es_mio && e.finalizado && (e.feedback_pendientes ?? 0) > 0 && !!e.finalizado_en && Date.now() - new Date(e.finalizado_en).getTime() < SEMANA;

export function FinalizadosRecientes({ lista, onFeedback }: { lista: Pasado[]; onFeedback: (e: { id: string; titulo: string }) => void }) {
  const recientes = lista.filter(esReciente);
  if (recientes.length === 0) return null;
  return (
    <View style={{ gap: 12 }}>
      <View style={{ gap: 2 }}>
        <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink }}>Pedí feedback de tus eventos recientes</Text>
        <Text style={{ fontSize: 15, color: C.muted }}>Contanos cómo les fue a quienes se sumaron y proponeles conectar.</Text>
      </View>
      {recientes.map((e) => (
        <View key={e.id} style={{ backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 16, padding: 16, gap: 10 }}>
          <Text style={{ fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink }}>{e.titulo}</Text>
          <Text style={{ fontSize: 15, color: C.muted }}>
            {textoFecha(e.fecha_inicio, e.fecha_fin, e.con_hora)}
            {e.anotados > 1 ? ` · Se sumaron ${e.anotados - 1} ${e.anotados - 1 === 1 ? 'persona' : 'personas'} más` : ''}
          </Text>
          <View style={{ maxWidth: 280 }}><Boton texto="Obtener feedback" compacto onPress={() => onFeedback({ id: e.id, titulo: e.titulo })} /></View>
        </View>
      ))}
    </View>
  );
}

/** Eventos que ya pasaron, para consultarlos. Plegado y al final de la lista: es lo de menor prioridad. */
export default function EventosPasados({ lista: todos, onFeedback }: { lista: Pasado[]; onFeedback: (e: { id: string; titulo: string }) => void }) {
  const lista = todos.filter((e) => !esReciente(e));
  const [abierto, setAbierto] = useState(false);
  if (lista.length === 0) return null;
  return (
    <View style={{ gap: 12 }}>
      <Pressable onPress={() => setAbierto((v) => !v)} accessibilityRole="button" accessibilityState={{ expanded: abierto }} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 44 }}>
        <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 17, fontWeight: '700', color: C.muted }}>Eventos pasados ({lista.length})</Text>
        <Text style={{ fontSize: 14, fontWeight: '700', color: C.acc }}>{abierto ? 'Ocultar' : 'Ver'}</Text>
      </Pressable>
      {abierto ? <View style={{ gap: 8 }}>{lista.map((e) => <Fila key={e.id} ev={e} onFeedback={onFeedback} />)}</View> : null}
    </View>
  );
}
