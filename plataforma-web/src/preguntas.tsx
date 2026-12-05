import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { C } from './theme';
import { Icono } from './iconos';
import { useAncho } from './ui';

export type Opcion = { clave: string; texto: string };

export function Enunciado({ texto, ayuda }: { texto: string; ayuda?: string }) {
  return (
    <View style={{ gap: 4 }}>
      <Text accessibilityRole="header" style={{ fontSize: 18, lineHeight: 24, fontWeight: '700', color: C.ink }}>{texto}</Text>
      {ayuda ? <Text style={{ fontSize: 15, color: C.muted }}>{ayuda}</Text> : null}
    </View>
  );
}

/** Escala del 1 al 5 con una etiqueta en cada punta. Tocar de nuevo la opción elegida la quita. */
export function Escala({ texto, izq, der, valor, onChange }: { texto: string; izq: string; der: string; valor: number | null; onChange: (v: number | null) => void }) {
  return (
    <View style={{ gap: 10 }}>
      <Enunciado texto={texto} />
      <View accessibilityRole="radiogroup" style={{ flexDirection: 'row', gap: 8 }}>
        {[1, 2, 3, 4, 5].map((n) => {
          const on = valor === n;
          return (
            <Pressable
              key={n}
              onPress={() => onChange(on ? null : n)}
              accessibilityRole="radio"
              accessibilityLabel={`${n}${n === 1 ? `, ${izq}` : n === 5 ? `, ${der}` : ''}`}
              accessibilityState={{ checked: on }}
              style={{ flex: 1, height: 52, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: on ? C.acc : C.white, borderWidth: on ? 0 : 1.5, borderColor: C.border }}
            >
              <Text style={{ fontSize: 18, fontWeight: '700', color: on ? C.white : C.ink }}>{n}</Text>
            </Pressable>
          );
        })}
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
        <Text style={{ fontSize: 14, color: C.muted }}>{izq}</Text>
        <Text style={{ fontSize: 14, color: C.muted }}>{der}</Text>
      </View>
    </View>
  );
}

/** Lista de opciones: de a una (círculo) o varias (tilde). Tocar de nuevo una elegida la quita. */
export function Opciones({ texto, ayuda, opciones, multiple, valor, onChange, compacta = false }: {
  texto: string; ayuda?: string; opciones: Opcion[]; multiple: boolean; valor: string[]; onChange: (v: string[]) => void;
  /** Opciones cortas (por ejemplo "2-3"): botones angostos que se reparten en una sola fila si hay lugar. */
  compacta?: boolean;
}) {
  const grande = useAncho();
  function tocar(clave: string) {
    const esta = valor.includes(clave);
    if (multiple) onChange(esta ? valor.filter((x) => x !== clave) : [...valor, clave]);
    else onChange(esta ? [] : [clave]);
  }
  return (
    <View style={{ gap: 10 }}>
      <Enunciado texto={texto} ayuda={ayuda} />
      <View accessibilityRole={multiple ? undefined : 'radiogroup'} style={{ gap: 8, flexDirection: 'row', flexWrap: 'wrap', justifyContent: compacta ? 'flex-start' : 'space-between' }}>
        {opciones.map((o) => {
          const on = valor.includes(o.clave);
          if (compacta) {
            return (
              <Pressable
                key={o.clave}
                onPress={() => tocar(o.clave)}
                accessibilityRole={multiple ? 'checkbox' : 'radio'}
                accessibilityLabel={o.texto}
                accessibilityState={{ checked: on }}
                style={{ flexGrow: 1, flexBasis: 0, minWidth: 88, minHeight: 52, borderRadius: 12, paddingHorizontal: 12, paddingVertical: 8, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}
              >
                {on ? <View style={{ flexShrink: 0 }}><Icono nombre="check" tam={16} color={C.accTxt} grosor={3} /></View> : null}
                <Text style={{ fontSize: 17, lineHeight: 22, textAlign: 'center', color: on ? C.accTxt : C.ink, fontWeight: on ? '700' : '500' }}>{o.texto}</Text>
              </Pressable>
            );
          }
          return (
            <Pressable
              key={o.clave}
              onPress={() => tocar(o.clave)}
              accessibilityRole={multiple ? 'checkbox' : 'radio'}
              accessibilityLabel={o.texto}
              accessibilityState={{ checked: on }}
              style={{ width: grande ? '49%' : '100%', minHeight: 52, borderRadius: 12, paddingHorizontal: 14, paddingVertical: 8, flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}
            >
              <View style={{ width: 24, height: 24, borderRadius: multiple ? 7 : 12, borderWidth: on ? 0 : 2, borderColor: C.muted, backgroundColor: on ? C.acc : C.white, alignItems: 'center', justifyContent: 'center' }}>
                {on ? <Icono nombre="check" tam={15} color={C.white} grosor={3.5} /> : null}
              </View>
              <Text style={{ flex: 1, fontSize: 17, lineHeight: 22, color: on ? C.accTxt : C.ink, fontWeight: on ? '600' : '500' }}>{o.texto}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

export type Celda = { dia: string; franja: string };

/** Disponibilidad: por cada grupo de días (entre semana / fines de semana), las franjas que sirven. */
export function Disponibilidad({ texto, ayuda, dias, franjas, valor, onChange }: {
  texto: string; ayuda?: string; dias: Opcion[]; franjas: Opcion[]; valor: Celda[]; onChange: (v: Celda[]) => void;
}) {
  const grande = useAncho();
  function tocar(dia: string, franja: string) {
    const esta = valor.some((c) => c.dia === dia && c.franja === franja);
    onChange(esta ? valor.filter((c) => !(c.dia === dia && c.franja === franja)) : [...valor, { dia, franja }]);
  }
  return (
    <View style={{ gap: 10 }}>
      <Enunciado texto={texto} ayuda={ayuda} />
      <View style={{ flexDirection: grande ? 'row' : 'column', gap: 10 }}>
      {dias.map((d) => (
        <View key={d.clave} style={{ flex: 1, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 12, gap: 10 }}>
          <Text style={{ fontSize: 17, fontWeight: '700', color: C.ink }}>{d.texto}</Text>
          <View style={{ flexDirection: 'row', gap: 8 }}>
            {franjas.map((f) => {
              const on = valor.some((c) => c.dia === d.clave && c.franja === f.clave);
              return (
                <Pressable
                  key={f.clave}
                  onPress={() => tocar(d.clave, f.clave)}
                  accessibilityRole="checkbox"
                  accessibilityLabel={`${d.texto}, ${f.texto}`}
                  accessibilityState={{ checked: on }}
                  style={{ flex: 1, minHeight: 48, borderRadius: 12, alignItems: 'center', justifyContent: 'center', flexDirection: 'row', gap: 6, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}
                >
                  {on ? <Icono nombre="check" tam={16} color={C.accTxt} grosor={3} /> : null}
                  <Text style={{ fontSize: 16, color: on ? C.accTxt : C.ink, fontWeight: on ? '700' : '500' }}>{f.texto}</Text>
                </Pressable>
              );
            })}
          </View>
        </View>
      ))}
      </View>
    </View>
  );
}
