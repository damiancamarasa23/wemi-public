import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { usePerfilGuardado } from '../perfil';
import { ORDEN_GRUPOS } from '../datos';
import { C } from '../theme';
import { Aviso, Cargando, PieRegistro, CampoTexto, Pantalla, useAncho, Progreso, Subtitulo, Titulo, textoError } from '../ui';

export type Interes = { clave: string; nombre: string; grupo: string; orden: number };
export type Nivel = 'habitual' | 'interesa' | 'no_interesa';

const OPCIONES: { clave: Nivel; texto: string }[] = [
  { clave: 'habitual', texto: 'Lo hago habitualmente' },
  { clave: 'interesa', texto: 'Me interesa pero no lo hago' },
  { clave: 'no_interesa', texto: 'No me interesa' },
];

export default function Intereses({ onListo, onSalir, onVolver }: { onListo: () => void; onSalir: () => void; onVolver: () => void }) {
  const guardado = usePerfilGuardado();
  const [catalogo, setCatalogo] = useState<Interes[]>([]);
  const [niveles, setNiveles] = useState<Record<string, Nivel>>({});
  const [otroPlan, setOtroPlan] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(true);
  const [guardando, setGuardando] = useState(false);

  useEffect(() => {
    supabase.from('intereses').select('clave,nombre,grupo,orden').order('orden').then(({ data, error: e }) => {
      setCargando(false);
      if (e) setError(textoError(e));
      else setCatalogo((data ?? []) as Interes[]);
    });
  }, []);

  // Al volver a este paso, se muestra marcado lo que ya se había contestado (solo actividades que siguen en la lista).
  useEffect(() => {
    if (!guardado || catalogo.length === 0) return;
    const claves = new Set(catalogo.map((i) => i.clave));
    const previos: Record<string, Nivel> = {};
    guardado.intereses.forEach((i) => { if (i.nivel && claves.has(i.interes)) previos[i.interes] = i.nivel as Nivel; });
    setNiveles((a) => ({ ...previos, ...a }));
    const extra = guardado.respuestas.plan_extra;
    if (typeof extra === 'string') setOtroPlan((o) => o || extra);
  }, [guardado, catalogo]);

  const lista = [...catalogo].sort((a, b) => ORDEN_GRUPOS.indexOf(a.grupo) - ORDEN_GRUPOS.indexOf(b.grupo) || a.orden - b.orden);
  const grande = useAncho();
  const total = catalogo.length;
  const contestadas = catalogo.filter((i) => niveles[i.clave]).length;
  const MINIMO = 3;
  const faltan = Math.max(0, Math.min(MINIMO, total) - contestadas);   // cuántas faltan para poder continuar

  function elegir(clave: string, n: Nivel) {
    setNiveles((a) => ({ ...a, [clave]: n }));
  }

  async function continuar() {
    setError(null);
    setGuardando(true);
    const { error: e } = await supabase.rpc('guardar_intereses', { p_niveles: niveles });
    if (e) { setGuardando(false); return setError(textoError(e)); }
    if (otroPlan.trim()) {
      const { error: e2 } = await supabase.rpc('guardar_respuestas', { p_respuestas: [{ pregunta: 'plan_extra', valor: otroPlan.trim() }] });
      if (e2) { setGuardando(false); return setError(textoError(e2)); }
    }
    setGuardando(false);
    onListo();
  }

  return (
    <Pantalla
      ancho="ancho"
      onSalir={onSalir}
      pie={<PieRegistro texto={total === 0 || faltan > 0 ? `Faltan ${faltan || ''}`.trim() : 'Continuar'} habilitado={total > 0 && faltan === 0} cargando={guardando} onSeguir={continuar} onVolver={onVolver} />}
    >
      <Progreso n={3} />
      <Titulo>¿Qué te gusta hacer?</Titulo>
      <Subtitulo>Contanos sobre las cosas que te interesan. Contestá sobre al menos 3 categorías.</Subtitulo>
      <View accessibilityLiveRegion="polite" style={{ borderRadius: 12, padding: 12, backgroundColor: total > 0 && faltan === 0 ? C.okSoft : C.white, borderWidth: total > 0 && faltan === 0 ? 0 : 1.5, borderColor: C.border }}>
        <Text style={{ fontSize: 16, fontWeight: '600', color: total > 0 && faltan === 0 ? C.ok : C.ink }}>
          {total > 0 && faltan === 0 ? `Contestaste ${contestadas}. Ya podés continuar, o seguir sumando` : `Contestaste ${contestadas}. Faltan ${faltan} para llegar a ${MINIMO}`}
        </Text>
      </View>
      {error ? <Aviso texto={error} /> : null}
      {cargando ? <Cargando filas={4} alto={90} /> : null}
      <View style={{ gap: 16, flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between' }}>
        {lista.map((i) => (
          <View key={i.clave} accessibilityRole="radiogroup" style={{ backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 12, gap: 8, width: grande ? '49%' : '100%' }}>
            <Text style={{ fontSize: 18, fontWeight: '700', color: C.ink }}>{i.nombre}</Text>
            {OPCIONES.map((o) => {
              const on = niveles[i.clave] === o.clave;
              return (
                <Pressable
                  key={o.clave}
                  onPress={() => elegir(i.clave, o.clave)}
                  accessibilityRole="radio"
                  accessibilityLabel={`${i.nombre}: ${o.texto}`}
                  accessibilityState={{ checked: on }}
                  style={{ minHeight: 48, borderRadius: 12, paddingHorizontal: 12, flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}
                >
                  <View style={{ width: 22, height: 22, borderRadius: 11, borderWidth: 2, borderColor: on ? C.acc : C.muted, alignItems: 'center', justifyContent: 'center' }}>
                    {on ? <View style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: C.acc }} /> : null}
                  </View>
                  <Text style={{ flex: 1, fontSize: 16, color: on ? C.accTxt : C.ink, fontWeight: on ? '600' : '500' }}>{o.texto}</Text>
                </Pressable>
              );
            })}
          </View>
        ))}
      </View>
      <CampoTexto
        etiqueta="¿Hay algún otro plan simple que te gustaría hacer en grupo y no está en la lista?"
        ayuda="Es opcional."
        multilinea
        maxLength={300}
        value={otroPlan}
        onChangeText={setOtroPlan}
      />
    </Pantalla>
  );
}
