import React, { useEffect, useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { usePerfilGuardado } from '../perfil';
import { LOGISTICA as Q, leerVarias } from '../datos';
import { Celda, Disponibilidad, Opciones } from '../preguntas';
import { Aviso, Pantalla, PieRegistro, Progreso, Titulo, textoError } from '../ui';

export default function Logistica({ onListo, onSalir, onVolver }: { onListo: () => void; onSalir: () => void; onVolver: () => void }) {
  const guardado = usePerfilGuardado();
  const [mes, setMes] = useState<string[]>([]);
  const [rutina, setRutina] = useState<string[]>([]);
  const [disp, setDisp] = useState<Celda[]>([]);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    if (!guardado) return;
    const r = guardado.respuestas;
    setMes(leerVarias(r[Q.mes.pregunta]));
    if (typeof r[Q.rutina.pregunta] === 'string') setRutina([r[Q.rutina.pregunta] as string]);
    if (Array.isArray(r[Q.disponibilidad.pregunta])) setDisp(r[Q.disponibilidad.pregunta] as Celda[]);
  }, [guardado]);
  const [cargando, setCargando] = useState(false);

  async function seguir() {
    setError(null);
    setCargando(true);
    const p_respuestas = [
      { pregunta: Q.mes.pregunta, valor: mes.length > 0 ? mes : null },
      { pregunta: Q.rutina.pregunta, valor: rutina[0] ?? null },
      { pregunta: Q.disponibilidad.pregunta, valor: disp.length > 0 ? disp : null },
    ];
    const { error: e } = await supabase.rpc('guardar_respuestas', { p_respuestas });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<PieRegistro onSeguir={seguir} cargando={cargando} onVolver={onVolver} />}>
      <Progreso n={6} />
      <Titulo>Logística y recurrencia</Titulo>
      <View style={{ gap: 28 }}>
        <Opciones texto={Q.mes.texto} ayuda={Q.mes.ayuda} opciones={Q.mes.opciones} multiple compacta valor={mes} onChange={setMes} />
        <Opciones texto={Q.rutina.texto} opciones={Q.rutina.opciones} multiple={false} valor={rutina} onChange={setRutina} />
        <Disponibilidad texto={Q.disponibilidad.texto} ayuda={Q.disponibilidad.ayuda} dias={Q.disponibilidad.dias} franjas={Q.disponibilidad.franjas} valor={disp} onChange={setDisp} />
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
