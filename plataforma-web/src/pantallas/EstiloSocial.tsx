import React, { useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { ESTILO_SOCIAL as Q } from '../datos';
import { Escala, Opciones } from '../preguntas';
import { Aviso, Boton, Pantalla, Progreso, Titulo, textoError } from '../ui';

export default function EstiloSocial({ onListo, onSalir }: { onListo: () => void; onSalir: () => void }) {
  const [sociable, setSociable] = useState<number | null>(null);
  const [desconocidos, setDesconocidos] = useState<number | null>(null);
  const [grupo, setGrupo] = useState<string[]>([]);
  const [encuentro, setEncuentro] = useState<string[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  async function seguir() {
    setError(null);
    setCargando(true);
    // Lo que no se contesta se guarda como sin respuesta (valor nulo).
    const p_respuestas = [
      { pregunta: Q.sociable.pregunta, valor: sociable },
      { pregunta: Q.desconocidos.pregunta, valor: desconocidos },
      { pregunta: Q.grupo.pregunta, valor: grupo.length > 0 ? grupo : null },
      { pregunta: Q.encuentro.pregunta, valor: encuentro[0] ?? null },
    ];
    const { error: e } = await supabase.rpc('guardar_respuestas', { p_respuestas });
    setCargando(false);
    if (e) return setError(textoError(e));
    onListo();
  }

  return (
    <Pantalla ancho="medio" onSalir={onSalir} pie={<Boton texto="Continuar" onPress={seguir} cargando={cargando} />}>
      <Progreso n={5} />
      <Titulo>Tu estilo social</Titulo>
      <View style={{ gap: 28 }}>
        <Escala texto={Q.sociable.texto} izq={Q.sociable.izq} der={Q.sociable.der} valor={sociable} onChange={setSociable} />
        <Escala texto={Q.desconocidos.texto} izq={Q.desconocidos.izq} der={Q.desconocidos.der} valor={desconocidos} onChange={setDesconocidos} />
        <Opciones texto={Q.grupo.texto} ayuda={Q.grupo.ayuda} opciones={Q.grupo.opciones} multiple valor={grupo} onChange={setGrupo} />
        <Opciones texto={Q.encuentro.texto} opciones={Q.encuentro.opciones} multiple={false} valor={encuentro} onChange={setEncuentro} />
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
