import React, { useEffect, useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { usePerfilGuardado } from '../perfil';
import { ESTILO_SOCIAL as Q, leerEncuentro } from '../datos';
import { Escala, Opciones } from '../preguntas';
import { Aviso, Pantalla, PieRegistro, Progreso, Titulo, textoError } from '../ui';

export default function EstiloSocial({ onListo, onSalir, onVolver }: { onListo: () => void; onSalir: () => void; onVolver: () => void }) {
  const guardado = usePerfilGuardado();
  const [sociable, setSociable] = useState<number | null>(null);
  const [desconocidos, setDesconocidos] = useState<number | null>(null);
  const [grupo, setGrupo] = useState<string[]>([]);
  const [encuentro, setEncuentro] = useState<string[]>([]);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    if (!guardado) return;
    const r = guardado.respuestas;
    if (typeof r[Q.sociable.pregunta] === 'number') setSociable(r[Q.sociable.pregunta] as number);
    if (typeof r[Q.desconocidos.pregunta] === 'number') setDesconocidos(r[Q.desconocidos.pregunta] as number);
    if (Array.isArray(r[Q.grupo.pregunta])) setGrupo((r[Q.grupo.pregunta] as unknown[]).filter((x): x is string => typeof x === 'string'));
    setEncuentro(leerEncuentro(r[Q.encuentro.pregunta]));
  }, [guardado]);
  const [cargando, setCargando] = useState(false);

  async function seguir() {
    setError(null);
    setCargando(true);
    // Lo que no se contesta se guarda como sin respuesta (valor nulo).
    const p_respuestas = [
      { pregunta: Q.sociable.pregunta, valor: sociable },
      { pregunta: Q.desconocidos.pregunta, valor: desconocidos },
      { pregunta: Q.grupo.pregunta, valor: grupo.length > 0 ? grupo : null },
      { pregunta: Q.encuentro.pregunta, valor: encuentro.length > 0 ? encuentro : null },
    ];
    const { error: e } = await supabase.rpc('guardar_respuestas', { p_respuestas });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<PieRegistro onSeguir={seguir} cargando={cargando} onVolver={onVolver} />}>
      <Progreso n={5} />
      <Titulo>Tu estilo social</Titulo>
      <View style={{ gap: 28 }}>
        <Escala texto={Q.sociable.texto} izq={Q.sociable.izq} der={Q.sociable.der} valor={sociable} onChange={setSociable} />
        <Escala texto={Q.desconocidos.texto} izq={Q.desconocidos.izq} der={Q.desconocidos.der} valor={desconocidos} onChange={setDesconocidos} />
        <Opciones texto={Q.grupo.texto} ayuda={Q.grupo.ayuda} opciones={Q.grupo.opciones} multiple compacta valor={grupo} onChange={setGrupo} />
        <Opciones texto={Q.encuentro.texto} ayuda={Q.encuentro.ayuda} opciones={Q.encuentro.opciones} multiple compacta valor={encuentro} onChange={setEncuentro} />
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
