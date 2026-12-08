import React, { useEffect, useState } from 'react';
import { Pressable, Text, TextInput, View } from 'react-native';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { C } from '../theme';
import { Aviso, Boton, Cargando, Pantalla, Subtitulo, Titulo, textoError, s as estilos } from '../ui';
import { abrirWhatsApp, linkInvitacion } from '../compartir';

type Datos = { titulo: string; organizador: string; asistio: boolean | null; puntaje: number | null; comentario: string | null };
type Asistente = { usuario_id: string; nombre: string; apellido: string; celular: string; es_organizador: boolean };

/** Para quien se sumó a un evento finalizado: cuenta cómo le fue y, si fue, puede invitar a conectar a los demás. */
export default function FeedbackEvento({ eventoId, onTerminar }: { eventoId: string; onTerminar: () => void }) {
  const [datos, setDatos] = useState<Datos | null | undefined>(undefined);
  const [paso, setPaso] = useState<'feedback' | 'conectar'>('feedback');
  const [asistio, setAsistio] = useState<boolean | null>(null);
  const [puntaje, setPuntaje] = useState<number | null>(null);
  const [comentario, setComentario] = useState('');
  const [enviando, setEnviando] = useState(false);
  const [enviado, setEnviado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [yaRespondio, setYaRespondio] = useState(false);
  const [gente, setGente] = useState<Asistente[] | null>(null);
  const [codigo, setCodigo] = useState<string | null>(null);
  const [invitados, setInvitados] = useState<string[]>([]);

  useEffect(() => {
    supabase.rpc('evento_para_feedback', { p_evento: eventoId }).then(({ data, error: e }) => {
      if (e) { setError(textoError(e)); return setDatos(null); }
      const d = ((data ?? []) as Datos[])[0] ?? null;
      setDatos(d);
      if (d && d.asistio !== null) setYaRespondio(true);
    });
  }, [eventoId]);

  async function enviar() {
    if (asistio === null) return setError('Contanos si fuiste al evento.');
    if (asistio && puntaje === null) return setError('Elegí un puntaje del 1 al 5.');
    setEnviando(true); setError(null);
    const { error: e } = await supabase.rpc('guardar_feedback', { p_evento: eventoId, p_asistio: asistio, p_puntaje: asistio ? puntaje : null, p_comentario: asistio ? comentario : null });
    setEnviando(false);
    if (e) return setError(textoError(e));
    setEnviado(true);
  }

  async function continuar() {
    if (!asistio) return onTerminar();
    setPaso('conectar');
    const [{ data }, { data: cod }] = await Promise.all([supabase.rpc('asistentes_para_conectar', { p_evento: eventoId }), supabase.rpc('obtener_codigo_invitacion')]);
    setGente((data ?? []) as Asistente[]);
    setCodigo(cod ? String(cod) : null);
  }

  function invitar(p: Asistente) {
    if (!codigo || !datos) return;
    abrirWhatsApp(`Hemos compartido el evento "${datos.titulo}". ¿Te gustaría que seamos wemigos? Aceptar invitación: ${linkInvitacion(codigo)}`, p.celular);
    setInvitados((x) => (x.includes(p.usuario_id) ? x : [...x, p.usuario_id]));
  }

  if (datos === undefined) return <Pantalla><Cargando /></Pantalla>;
  if (datos === null) {
    return (
      <Pantalla>
        <Titulo>No encontramos este evento</Titulo>
        <Subtitulo>Solo pueden dar su opinión quienes se sumaron a un evento que ya terminó.</Subtitulo>
        {error ? <Aviso texto={error} /> : null}
        <Boton texto="Ir a Wemi" onPress={onTerminar} />
      </Pantalla>
    );
  }

  // La devolución se da una sola vez: si vuelve a abrir el link, solo le agradecemos.
  if (yaRespondio) {
    return (
      <Pantalla>
        <Titulo>¡Gracias por tu devolución!</Titulo>
        <Subtitulo>{`Ya nos contaste cómo te fue en ${datos.titulo}. Lo que nos dijiste ayuda a que los próximos eventos sean mejores.`}</Subtitulo>
        <Boton texto="Ir a Wemi" onPress={onTerminar} />
      </Pantalla>
    );
  }

  if (paso === 'conectar') {
    return (
      <Pantalla ancho="medio">
        <Titulo>{gente === null ? 'Un momento…' : gente.length === 0 ? '¡Listo!' : `Compartiste este evento con ${gente.length} ${gente.length === 1 ? 'persona' : 'personas'} fuera de tu círculo`}</Titulo>
        {gente === null ? <Cargando filas={2} alto={72} /> : gente.length === 0 ? (
          <Subtitulo>No hay nadie más para invitar a conectar.</Subtitulo>
        ) : (
          <>
            <Subtitulo>¿Querés invitarlas a conectar? Se abre WhatsApp con el mensaje listo; si aceptan, quedan en tu círculo.</Subtitulo>
            <View style={{ gap: 12 }}>
              {gente.map((p) => (
                <View key={p.usuario_id} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 14 }}>
                  <Avatar url={null} nombre={p.nombre} apellido={p.apellido} tam={44} />
                  <Text numberOfLines={1} style={{ flex: 1, fontSize: 17, fontWeight: '600', color: C.ink }}>{`${p.nombre} ${p.apellido}`.trim()}</Text>
                  <View style={{ minWidth: 150 }}><Boton texto={invitados.includes(p.usuario_id) ? 'Invitada/o' : 'Invitar a conectar'} compacto contorno={invitados.includes(p.usuario_id)} habilitado={!!codigo} onPress={() => invitar(p)} /></View>
                </View>
              ))}
            </View>
          </>
        )}
        <Boton texto="Terminar" secundario onPress={onTerminar} />
      </Pantalla>
    );
  }

  return (
    <Pantalla>
      <Titulo>¿Fuiste a {datos.titulo}?</Titulo>
      <View style={{ flexDirection: 'row', gap: 10 }}>
        <View style={{ flex: 1 }}><Boton texto="Asistí" contorno={asistio !== true} onPress={() => { setAsistio(true); setEnviado(false); }} /></View>
        <View style={{ flex: 1 }}><Boton texto="No asistí" contorno={asistio !== false} onPress={() => { setAsistio(false); setEnviado(false); }} /></View>
      </View>
      {asistio ? (
        <View style={{ gap: 16 }}>
          <View style={{ gap: 8 }}>
            <Text style={{ fontSize: 17, fontWeight: '600', color: C.ink }}>Del 1 al 5, ¿qué tal estuvo tu experiencia?</Text>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              {[1, 2, 3, 4, 5].map((n) => (
                <Pressable key={n} onPress={() => { setPuntaje(n); setEnviado(false); }} accessibilityRole="button" accessibilityLabel={`${n}`} accessibilityState={{ selected: puntaje === n }}
                  style={{ flex: 1, minHeight: 52, borderRadius: 12, alignItems: 'center', justifyContent: 'center', borderWidth: 1.5, borderColor: puntaje === n ? C.acc : C.line, backgroundColor: puntaje === n ? C.soft : C.white }}>
                  <Text style={{ fontSize: 20, fontWeight: '700', color: puntaje === n ? C.accTxt : C.ink }}>{n}</Text>
                </Pressable>
              ))}
            </View>
          </View>
          <View style={{ gap: 8 }}>
            <Text style={{ fontSize: 17, fontWeight: '600', color: C.ink }}>¿Algo más que quieras compartir con {datos.organizador}?</Text>
            <TextInput accessibilityLabel="Comentario" multiline maxLength={1000} value={comentario} onChangeText={(t) => { setComentario(t); setEnviado(false); }} placeholder="Opcional" placeholderTextColor={C.placeholder} style={[estilos.input, { minHeight: 96, textAlignVertical: 'top', minWidth: 0, flex: 0 }]} />
          </View>
        </View>
      ) : null}
      {error ? <Aviso texto={error} /> : null}
      {enviado ? <Aviso tipo="ok" texto="Gracias por tu devolución." /> : null}
      {enviado ? <Boton texto="Continuar" onPress={continuar} /> : <Boton texto="Enviar" cargando={enviando} habilitado={asistio !== null} onPress={enviar} />}
    </Pantalla>
  );
}
