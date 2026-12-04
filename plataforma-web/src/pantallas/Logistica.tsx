import React, { useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { LOGISTICA as Q } from '../datos';
import { Celda, Disponibilidad, Opciones } from '../preguntas';
import { Aviso, Boton, Pantalla, Progreso, Titulo, textoError } from '../ui';

export default function Logistica({ onListo, onSalir }: { onListo: () => void; onSalir: () => void }) {
  const [mes, setMes] = useState<string[]>([]);
  const [rutina, setRutina] = useState<string[]>([]);
  const [disp, setDisp] = useState<Celda[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  async function seguir() {
    setError(null);
    setCargando(true);
    const p_respuestas = [
      { pregunta: Q.mes.pregunta, valor: mes[0] ?? null },
      { pregunta: Q.rutina.pregunta, valor: rutina[0] ?? null },
      { pregunta: Q.disponibilidad.pregunta, valor: disp.length > 0 ? disp : null },
    ];
    const { error: e } = await supabase.rpc('guardar_respuestas', { p_respuestas });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<Boton texto="Continuar" onPress={seguir} cargando={cargando} />}>
      <Progreso n={6} />
      <Titulo>Logística y recurrencia</Titulo>
      <View style={{ gap: 28 }}>
        <Opciones texto={Q.mes.texto} opciones={Q.mes.opciones} multiple={false} valor={mes} onChange={setMes} />
        <Opciones texto={Q.rutina.texto} opciones={Q.rutina.opciones} multiple={false} valor={rutina} onChange={setRutina} />
        <Disponibilidad texto={Q.disponibilidad.texto} ayuda={Q.disponibilidad.ayuda} dias={Q.disponibilidad.dias} franjas={Q.disponibilidad.franjas} valor={disp} onChange={setDisp} />
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
