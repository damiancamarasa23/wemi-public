import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { C } from '../theme';
import { Casilla } from '../ui';

/** De más amplio a más restringido. */
export type NivelParticipacion = 'todos' | 'circulo_de_circulo' | 'circulo' | 'creador';

/** Qué niveles puede elegir quien se suma, según el alcance que definió quien organiza (nunca más amplio que el evento). */
export function nivelesPermitidos(visibilidad?: string | null, conCreador = true): NivelParticipacion[] {
  const base: NivelParticipacion[] =
    visibilidad === 'circulo' ? ['circulo']
    : visibilidad === 'circulo_de_circulo' ? ['circulo_de_circulo', 'circulo']
    : ['todos', 'circulo_de_circulo', 'circulo'];
  return conCreador ? [...base, 'creador'] : base;
}

export function etiquetaNivel(n: string | null | undefined, visibilidad?: string | null): string {
  switch (n) {
    case 'todos': return visibilidad === 'todo_wemi' ? 'Todas las personas que ven el evento' : 'Todos los invitados al evento';
    case 'circulo_de_circulo': return 'Mis wemigos y los wemigos de mis wemigos';
    case 'circulo': return 'Solo mis wemigos';
    default: return 'Solo quien organiza';
  }
}

/** Lista de opciones (una sola elegible). */
export function SelectorNivel({ visibilidad, valor, onChange, conCreador = true }: { visibilidad?: string | null; valor: string; onChange: (n: NivelParticipacion) => void; conCreador?: boolean }) {
  return (
    <View accessibilityRole="radiogroup" style={{ gap: 2 }}>
      {nivelesPermitidos(visibilidad, conCreador).map((n) => {
        const activa = valor === n;
        return (
          <Pressable key={n} onPress={() => onChange(n)} accessibilityRole="radio" accessibilityState={{ checked: activa }}
            style={{ flexDirection: 'row', gap: 8, alignItems: 'center', minHeight: 26 }}>
            <View style={{ width: 16, height: 16, borderRadius: 8, borderWidth: 2, borderColor: activa ? C.acc : C.border, alignItems: 'center', justifyContent: 'center' }}>
              {activa ? <View style={{ width: 6, height: 6, borderRadius: 3, backgroundColor: C.acc }} /> : null}
            </View>
            <Text style={{ flex: 1, fontSize: 13, lineHeight: 18, color: C.ink }}>{etiquetaNivel(n, visibilidad)}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}

/** Debajo de "Me sumo": casilla para compartir la participación y, si se quiere, elegir con quién. Devuelve el nivel con `onNivel`. */
export function ElegirParticipacion({ visibilidad, onNivel }: { visibilidad?: string | null; onNivel: (n: NivelParticipacion) => void }) {
  const mayor = nivelesPermitidos(visibilidad)[0];
  const [compartir, setCompartir] = useState(true);
  const [nivel, setNivel] = useState<NivelParticipacion>(mayor);
  const [eligiendo, setEligiendo] = useState(false);
  useEffect(() => { onNivel(compartir ? nivel : 'creador'); }, [compartir, nivel]);
  return (
    <View style={{ gap: 2 }}>
      <Casilla marcada={compartir} onCambio={setCompartir} texto="Compartir mi participación con los invitados al evento" compacta />
      {compartir ? (
        <View style={{ paddingLeft: 28, gap: 0, flexDirection: eligiendo ? 'column' : 'row', flexWrap: 'wrap', alignItems: 'center', columnGap: 8 }}>
          {eligiendo ? (
            <SelectorNivel visibilidad={visibilidad} valor={nivel} onChange={setNivel} conCreador={false} />
          ) : (
            <Text style={{ fontSize: 12, lineHeight: 16, color: C.muted }}>La ve: {etiquetaNivel(nivel, visibilidad)}.</Text>
          )}
          <Pressable onPress={() => setEligiendo((v) => !v)} accessibilityRole="button" style={{ minHeight: 24, justifyContent: 'center', alignSelf: 'flex-start' }}>
            <Text style={{ fontSize: 12, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>{eligiendo ? 'Listo' : 'Elegir quiénes'}</Text>
          </Pressable>
        </View>
      ) : <Text style={{ paddingLeft: 28, fontSize: 12, lineHeight: 16, color: C.muted }}>Solo quien organiza va a ver que vas.</Text>}
    </View>
  );
}

/** Para quien ya se sumó: ver y cambiar quién ve que va. */
export function MiParticipacion({ visibilidad, actual, ocupado, onGuardar }: { visibilidad?: string | null; actual: string; ocupado: boolean; onGuardar: (n: NivelParticipacion) => void }) {
  const [cambiando, setCambiando] = useState(false);
  const [nuevo, setNuevo] = useState<string>(actual);
  useEffect(() => { setNuevo(actual); }, [actual]);
  if (!cambiando) {
    return (
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
        <Text style={{ flexShrink: 1, fontSize: 14, color: C.muted }}>Ve que vas: {etiquetaNivel(actual, visibilidad)}.</Text>
        <Pressable onPress={() => setCambiando(true)} accessibilityRole="button" style={{ minHeight: 32, justifyContent: 'center' }}>
          <Text style={{ fontSize: 14, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>Cambiar</Text>
        </Pressable>
      </View>
    );
  }
  return (
    <View style={{ gap: 6 }}>
      <Text style={{ fontSize: 15, fontWeight: '700', color: C.ink }}>¿Quién puede ver que vas?</Text>
      <SelectorNivel visibilidad={visibilidad} valor={nuevo} onChange={setNuevo} />
      <View style={{ flexDirection: 'row', gap: 16 }}>
        <Pressable disabled={ocupado} onPress={() => { onGuardar(nuevo as NivelParticipacion); setCambiando(false); }} accessibilityRole="button" style={{ minHeight: 40, justifyContent: 'center' }}>
          <Text style={{ fontSize: 15, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>Guardar</Text>
        </Pressable>
        <Pressable onPress={() => { setNuevo(actual); setCambiando(false); }} accessibilityRole="button" style={{ minHeight: 40, justifyContent: 'center' }}>
          <Text style={{ fontSize: 15, color: C.muted, textDecorationLine: 'underline' }}>Cancelar</Text>
        </Pressable>
      </View>
    </View>
  );
}

type Visible = { usuario_id: string; nombre: string; apellido: string; es_organizador: boolean; del_circulo: boolean };

/** Quién organiza y quién más va (de fuera de mi círculo), según lo que cada persona permite ver. */
export function OtrosQueVan({ eventoId, anotados }: { eventoId: string; anotados: number }) {
  const [lista, setLista] = useState<Visible[]>([]);
  useEffect(() => {
    supabase.rpc('participantes_visibles', { p_evento: eventoId }).then(({ data }) => setLista(((data ?? []) as Visible[]).filter((p) => !p.del_circulo)));
  }, [eventoId, anotados]);
  if (lista.length === 0) return null;
  const MAX = 3;
  const org = lista.find((p) => p.es_organizador);
  const resto = lista.filter((p) => !p.es_organizador);
  const nom = (p: Visible) => `${p.nombre} ${p.apellido.charAt(0)}.`;
  const nombres = resto.slice(0, MAX).map(nom).join(', ');
  const mas = resto.length - MAX;
  return (
    <Text style={{ fontSize: 14, lineHeight: 20, color: C.muted }}>
      {org ? `Organiza ${org.nombre} ${org.apellido}. ` : ''}
      {resto.length > 0 ? `También van: ${nombres}${mas > 0 ? ` y ${mas} más` : ''}.` : ''}
    </Text>
  );
}
