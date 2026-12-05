import React, { useEffect, useState } from 'react';
import { supabase } from '../supabase';
import { ElegirMotivos } from '../motivos';
import { usePerfilGuardado } from '../perfil';
import { Aviso, Boton, Pantalla, Progreso, Subtitulo, Titulo, textoError } from '../ui';

export default function Motivacion({ onListo, onSalir }: { onListo: () => void; onSalir: () => void }) {
  const guardado = usePerfilGuardado();
  const [elegidos, setElegidos] = useState<string[]>([]);
  useEffect(() => { if (guardado) setElegidos(guardado.motivacion); }, [guardado]);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  async function seguir() {
    setError(null);
    setCargando(true);
    const { error: e } = await supabase.rpc('guardar_motivacion', { p_orden: elegidos });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<Boton texto="Continuar" onPress={seguir} cargando={cargando} habilitado={elegidos.length > 0} />}>
      <Progreso n={2} />
      <Titulo>¿Qué te trae por acá?</Titulo>
      <Subtitulo>Seleccioná qué te motiva a ser parte de Wemi. Podés elegir más de una.</Subtitulo>
      <ElegirMotivos elegidos={elegidos} onChange={setElegidos} />
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
