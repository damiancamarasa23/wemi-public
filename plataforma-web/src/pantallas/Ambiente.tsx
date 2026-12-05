import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { usePerfilGuardado } from '../perfil';
import { AMBIENTE } from '../datos';
import { C } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Pantalla, PieRegistro, useAncho, Progreso, Subtitulo, Titulo, textoError } from '../ui';

export default function Ambiente({ onListo, onSalir, onVolver }: { onListo: () => void; onSalir: () => void; onVolver: () => void }) {
  const guardado = usePerfilGuardado();
  const grande = useAncho();
  const [sel, setSel] = useState<Record<string, string[]>>({});
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    if (!guardado) return;
    const previos: Record<string, string[]> = {};
    AMBIENTE.forEach((q) => { const v = guardado.respuestas[q.pregunta]; if (Array.isArray(v)) previos[q.pregunta] = v.filter((x): x is string => typeof x === 'string'); });
    setSel((a) => ({ ...previos, ...a }));
  }, [guardado]);
  const [cargando, setCargando] = useState(false);

  function alternar(pregunta: string, clave: string) {
    setSel((s) => {
      const a = s[pregunta] ?? [];
      return { ...s, [pregunta]: a.includes(clave) ? a.filter((x) => x !== clave) : [...a, clave] };
    });
  }

  async function seguir() {
    setError(null);
    setCargando(true);
    // Tocar una, la otra o las dos. Ninguna = sin respuesta (valor nulo).
    const p_respuestas = AMBIENTE.map((q) => ({ pregunta: q.pregunta, valor: (sel[q.pregunta] ?? []).length > 0 ? sel[q.pregunta] : null }));
    const { error: e } = await supabase.rpc('guardar_respuestas', { p_respuestas });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="ancho" onSalir={onSalir} pie={<PieRegistro onSeguir={seguir} cargando={cargando} onVolver={onVolver} />}>
      <Progreso n={4} />
      <Titulo>¿Qué ambiente te gusta?</Titulo>
      <Subtitulo>Tocá lo que te gusta. Si te gustan las dos, tocalas a las dos.</Subtitulo>
      <View style={{ gap: 12, flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between' }}>
        {AMBIENTE.map((q) => (
          <View key={q.pregunta} accessibilityRole="radiogroup" style={{ flexDirection: 'row', gap: 10, width: grande ? '49%' : '100%' }}>
            {q.opciones.map((o) => {
              const on = (sel[q.pregunta] ?? []).includes(o.clave);
              return (
                <Pressable
                  key={o.clave}
                  onPress={() => alternar(q.pregunta, o.clave)}
                  accessibilityRole="checkbox"
                  accessibilityState={{ checked: on }}
                  accessibilityLabel={o.texto}
                  style={{ flex: 1, height: 84, borderRadius: 16, alignItems: 'center', justifyContent: 'center', gap: 6, padding: 8, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}
                >
                  {on ? (
                    <View style={{ position: 'absolute', top: 8, right: 8, width: 22, height: 22, borderRadius: 11, backgroundColor: C.acc, alignItems: 'center', justifyContent: 'center' }}>
                      <Icono nombre="check" tam={14} color={C.white} grosor={3.5} />
                    </View>
                  ) : null}
                  <Icono nombre={o.clave} tam={30} color={on ? C.accTxt : C.ink} grosor={1.8} />
                  <Text style={{ fontSize: 16, lineHeight: 20, color: on ? C.accTxt : C.ink, fontWeight: on ? '700' : '600', textAlign: 'center' }}>{o.texto}</Text>
                </Pressable>
              );
            })}
          </View>
        ))}
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
