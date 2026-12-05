import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { MOTIVACIONES } from './datos';
import { C } from './theme';
import { Icono } from './iconos';

/** Lista de motivos para marcar (uno o varios). No hay orden: alcanza con saber qué te trae. */
export function ElegirMotivos({ elegidos, onChange, compacto = false }: { elegidos: string[]; onChange: (claves: string[]) => void; compacto?: boolean }) {
  function alternar(clave: string) {
    onChange(elegidos.includes(clave) ? elegidos.filter((c) => c !== clave) : [...elegidos, clave]);
  }
  return (
    <View style={{ gap: compacto ? 10 : 12 }} accessibilityRole="list">
      {MOTIVACIONES.map((m) => {
        const marcado = elegidos.includes(m.clave);
        return (
          <Pressable
            key={m.clave}
            onPress={() => alternar(m.clave)}
            accessibilityRole="checkbox"
            accessibilityState={{ checked: marcado }}
            accessibilityLabel={m.texto}
            style={{
              flexDirection: 'row', alignItems: 'center', gap: 14, minHeight: compacto ? 60 : 72,
              paddingVertical: 12, paddingHorizontal: 16, borderRadius: 16,
              backgroundColor: marcado ? C.soft : C.white, borderWidth: 2, borderColor: marcado ? C.acc : C.line,
            }}
          >
            <View style={{ width: 28, height: 28, borderRadius: 8, borderWidth: 2, borderColor: marcado ? C.acc : C.border, backgroundColor: marcado ? C.acc : C.white, alignItems: 'center', justifyContent: 'center' }}>
              {marcado ? <Icono nombre="check" tam={18} color={C.white} grosor={3} /> : null}
            </View>
            <Text style={{ flex: 1, fontSize: compacto ? 17 : 18, lineHeight: 24, fontWeight: marcado ? '700' : '600', color: C.ink }}>{m.texto}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}
