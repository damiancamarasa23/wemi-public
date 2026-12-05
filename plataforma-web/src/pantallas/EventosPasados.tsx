import React, { useEffect, useState } from 'react';
import { Linking, Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { C, FUENTE } from '../theme';
import { Boton } from '../ui';
import { textoFecha } from '../eventos';

type Pasado = {
  id: string; titulo: string; descripcion: string | null; fecha_inicio: string | null; fecha_fin: string | null; con_hora: boolean;
  lugar: string | null; direccion: string | null; barrio: string | null; url: string | null; organizador: string | null;
  es_mio: boolean; cancelado: boolean; cancelado_motivo: string | null; finalizado: boolean; anotados: number; mi_puntaje: number | null;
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

/** Eventos que ya pasaron, para consultarlos. Plegado y al final de la lista: es lo de menor prioridad. */
export default function EventosPasados({ version, onFeedback }: { version: number; onFeedback: (e: { id: string; titulo: string }) => void }) {
  const [lista, setLista] = useState<Pasado[]>([]);
  const [abierto, setAbierto] = useState(false);
  useEffect(() => {
    supabase.rpc('mis_eventos_pasados').then(({ data }) => setLista((data ?? []) as Pasado[]));
  }, [version]);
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
