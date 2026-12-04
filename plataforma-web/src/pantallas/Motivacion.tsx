import React, { useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { MOTIVACIONES } from '../datos';
import { C } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Pantalla, Progreso, Subtitulo, Titulo, textoError } from '../ui';

export default function Motivacion({ onListo, onSalir }: { onListo: () => void; onSalir: () => void }) {
  const [orden, setOrden] = useState(MOTIVACIONES.map((m) => m.clave));
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  function mover(i: number, d: -1 | 1) {
    const j = i + d;
    if (j < 0 || j >= orden.length) return;
    const n = [...orden];
    [n[i], n[j]] = [n[j], n[i]];
    setOrden(n);
  }

  async function seguir() {
    setError(null);
    setCargando(true);
    const { error: e } = await supabase.rpc('guardar_motivacion', { p_orden: orden });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  const texto = (clave: string) => MOTIVACIONES.find((m) => m.clave === clave)!.texto;

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<Boton texto="Continuar" onPress={seguir} cargando={cargando} />}>
      <Progreso n={2} />
      <Titulo>¿Qué te trae por acá?</Titulo>
      <Subtitulo>Ordenalas con las flechas, de la más a la menos importante. Lo que menos te importe, dejalo al final.</Subtitulo>
      <View style={{ gap: 12 }}>
        {orden.map((clave, i) => (
          <View key={clave} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, paddingVertical: 10, paddingLeft: 14, paddingRight: 10, minHeight: 92 }}>
            <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: C.acc, alignItems: 'center', justifyContent: 'center' }}>
              <Text style={{ color: C.white, fontSize: 18, fontWeight: '700' }}>{i + 1}</Text>
            </View>
            <Text style={{ flex: 1, fontSize: 18, lineHeight: 24, fontWeight: '600', color: C.ink }}>{texto(clave)}</Text>
            <View style={{ gap: 6 }}>
              <Flecha nombre="arriba" etiqueta={`Subir: ${texto(clave)}`} deshabilitada={i === 0} onPress={() => mover(i, -1)} />
              <Flecha nombre="abajo" etiqueta={`Bajar: ${texto(clave)}`} deshabilitada={i === orden.length - 1} onPress={() => mover(i, 1)} />
            </View>
          </View>
        ))}
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}

function Flecha({ nombre, etiqueta, deshabilitada, onPress }: { nombre: string; etiqueta: string; deshabilitada: boolean; onPress: () => void }) {
  return (
    <Pressable
      onPress={deshabilitada ? undefined : onPress}
      accessibilityRole="button"
      accessibilityLabel={etiqueta}
      accessibilityState={{ disabled: deshabilitada }}
      style={{ width: 48, height: 44, borderRadius: 12, borderWidth: 1.5, borderColor: deshabilitada ? '#D9CFC4' : C.border, backgroundColor: C.white, alignItems: 'center', justifyContent: 'center' }}
    >
      <Icono nombre={nombre} color={deshabilitada ? '#B8AEA3' : C.ink} grosor={2.4} />
    </Pressable>
  );
}
