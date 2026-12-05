import React, { useEffect, useState } from 'react';
import { Linking, Pressable, Text, TextInput, View } from 'react-native';
import { supabase } from '../supabase';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { COSAS_A_SABER, AMBIENTE, TEXTO_AMBIENTE } from '../datos';
import { Boton, textoError, s as estilos } from '../ui';
import CompartirEvento from './CompartirEvento';
import { Avatar } from '../avatar';
import { DelCirculo, EventoMio, textoFecha, textoLugares, textoAnotados } from '../eventos';

/** Personas de mi círculo que van al evento: avatares superpuestos y una frase. Al pasar el mouse (o tocar) se ve el nombre completo. */
function GenteDelCirculo({ gente }: { gente: DelCirculo[] }) {
  const [activo, setActivo] = useState<DelCirculo | null>(null);
  const MAX = 4;
  const visibles = gente.slice(0, MAX);
  const resto = gente.length - visibles.length;
  const nombres = gente.map((g) => g.nombre);
  const resumen = gente.length === 1
    ? `${gente[0].nombre} ${gente[0].apellido} va`
    : gente.length === 2 ? `${nombres[0]} y ${nombres[1]} van` : `${nombres[0]}, ${nombres[1]} y ${gente.length - 2} más van`;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center' }}>
        {visibles.map((g, i) => (
          <Pressable
            key={g.usuario_id}
            accessibilityRole="button"
            accessibilityLabel={`${g.nombre} ${g.apellido} va a este evento`}
            onPress={() => setActivo((a) => (a?.usuario_id === g.usuario_id ? null : g))}
            onHoverIn={() => setActivo(g)}
            onHoverOut={() => setActivo((a) => (a?.usuario_id === g.usuario_id ? null : a))}
            style={{ marginLeft: i === 0 ? 0 : -10, borderRadius: 20, borderWidth: 2, borderColor: C.white, zIndex: MAX - i }}
          >
            <Avatar url={null} nombre={g.nombre} apellido={g.apellido} tam={34} />
          </Pressable>
        ))}
        {resto > 0 ? (
          <View style={{ marginLeft: -10, height: 38, minWidth: 38, paddingHorizontal: 6, borderRadius: 19, backgroundColor: C.bg, borderWidth: 2, borderColor: C.white, alignItems: 'center', justifyContent: 'center' }}>
            <Text style={{ fontSize: 13, fontWeight: '700', color: C.muted }}>+{resto}</Text>
          </View>
        ) : null}
      </View>
      <Text accessibilityLiveRegion="polite" style={{ flex: 1, fontSize: 15, color: C.ink }}>
        <Text style={{ color: C.muted }}>De tu círculo: </Text>{activo ? `${activo.nombre} ${activo.apellido}` : resumen}
      </Text>
    </View>
  );
}

/** Fila con icono y texto (fecha, lugar, precio). */
function Dato({ icono, texto, fuerte }: { icono: string; texto: string; fuerte?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10 }}>
      <View style={{ marginTop: 1 }}><Icono nombre={icono} tam={18} color={fuerte ? C.accTxt : C.muted} grosor={2} /></View>
      <Text style={{ flex: 1, fontSize: fuerte ? 16 : 15, lineHeight: 21, fontWeight: fuerte ? '700' : '400', color: fuerte ? C.ink : C.muted }}>{texto}</Text>
    </View>
  );
}

function Chip({ texto, tono }: { texto: string; tono: 'ok' | 'acc' | 'gente' | 'err' | 'neutro' }) {
  const t = { ok: [C.okSoft, C.ok], acc: [C.soft, C.accTxt], gente: [C.genteSoft, C.genteTxt], err: [C.errSoft, C.err], neutro: [C.bg, C.muted] }[tono];
  return <Text style={{ alignSelf: 'flex-start', fontSize: 13, fontWeight: '700', color: t[1], backgroundColor: t[0], borderRadius: 999, paddingHorizontal: 10, paddingVertical: 4, overflow: 'hidden' }}>{texto}</Text>;
}

/** Para quien organiza: lista de personas anotadas (nombre y apellido), siempre visible. Se pide al abrir y cada vez que cambia la cantidad. */
function QuienesVan({ eventoId, anotados }: { eventoId: string; anotados: number }) {
  const MAX = 5;
  const [verTodos, setVerTodos] = useState(false);
  const [lista, setLista] = useState<{ usuario_id: string; nombre: string; apellido: string; del_circulo: boolean }[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    setError(null);
    supabase.rpc('anotados_de_mi_evento', { p_evento: eventoId }).then(({ data, error: e }) => {
      if (e) setError(textoError(e)); else setLista((data ?? []) as NonNullable<typeof lista>);
    });
  }, [eventoId, anotados]);
  if (error) return <Text style={{ fontSize: 14, color: C.err }}>{error}</Text>;
  if (lista === null || lista.length === 0) return null;
  const visibles = verTodos ? lista : lista.slice(0, MAX);
  return (
    <View style={{ gap: 8 }}>
      {visibles.map((p) => (
        <View key={p.usuario_id} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <Avatar url={null} nombre={p.nombre} apellido={p.apellido} tam={32} />
          <Text style={{ flex: 1, fontSize: 15, color: C.ink }}>{p.nombre} {p.apellido}</Text>
          {p.del_circulo ? <Text style={{ fontSize: 12, fontWeight: '700', color: C.genteTxt, backgroundColor: C.genteSoft, borderRadius: 999, paddingHorizontal: 8, paddingVertical: 2, overflow: 'hidden' }}>De tu círculo</Text> : null}
        </View>
      ))}
      {lista.length > MAX ? (
        <Pressable onPress={() => setVerTodos((v) => !v)} accessibilityRole="button" style={{ minHeight: 32, justifyContent: 'center' }}>
          <Text style={{ fontSize: 14, fontWeight: '700', color: C.acc }}>{verTodos ? 'Ver menos' : `Ver las ${lista.length - MAX} personas restantes`}</Text>
        </Pressable>
      ) : null}
    </View>
  );
}

export function Descartado({ titulo, onDeshacer }: { titulo: string; onDeshacer: () => void }) {
  return (
    <View accessibilityLiveRegion="polite" style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.border, borderRadius: 12, padding: 12 }}>
      <Text style={{ flex: 1, fontSize: 15, color: C.ink }}>Sacamos "{titulo}" de tu lista.</Text>
      <Pressable onPress={onDeshacer} accessibilityRole="button" style={{ minHeight: 40, justifyContent: 'center', paddingHorizontal: 8 }}>
        <Text style={{ fontSize: 15, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>Deshacer</Text>
      </Pressable>
    </View>
  );
}

const SOMBRA = { shadowColor: C.sombra, shadowOffset: { width: 0, height: 2 }, shadowOpacity: 0.07, shadowRadius: 10, elevation: 2 } as const;
const AMBIENTE_VISIBLE = 3;

export function Tarjeta({ ev, nombre, ancho, ocupado, onResponder, onEditar, onCancelar, onFinalizar, onFeedback, circulo }: {
  ev: EventoMio; nombre?: string; ancho: '48.5%' | '100%'; ocupado: boolean;
  onResponder: (r: 'me_anoto' | 'no_me_interesa' | 'pendiente') => void; onEditar: () => void; onCancelar: (motivo: string) => Promise<boolean>; onFinalizar: () => Promise<boolean>; onFeedback: () => void; circulo: DelCirculo[];
}) {
  const cancelado = ev.estado === 'cancelado';
  const finalizado = !!ev.finalizado;
  const [finalizando, setFinalizando] = useState(false);
  const anotado = ev.estado === 'me_anoto';
  const [compartiendo, setCompartiendo] = useState(false);
  const [cancelando, setCancelando] = useState(false);
  const [motivo, setMotivo] = useState('');
  const [enviando, setEnviando] = useState(false);
  const [verTodo, setVerTodo] = useState(false);
  const [comprobando, setComprobando] = useState(false);
  /** Aviso previo a sumarse: aparece cuando quien organiza todavía no está en mi círculo. `nombre` es null si no se pudo averiguar. */
  const [avisoOrg, setAvisoOrg] = useState<{ nombre: string | null } | null>(null);
  const donde = [ev.lugar, ev.barrio].filter(Boolean).join(' · ');
  const completo = ev.aforo !== null && ev.anotados >= ev.aforo;
  const ambienteTxt = ev.ambiente ? AMBIENTE.flatMap((q) => (ev.ambiente?.[q.pregunta] ?? []).map((k) => TEXTO_AMBIENTE[k])).filter(Boolean) : [];
  const ambienteVista = verTodo ? ambienteTxt : ambienteTxt.slice(0, AMBIENTE_VISIBLE);
  const ambienteOculto = ambienteTxt.length - ambienteVista.length;
  const cosas = COSAS_A_SABER.filter((c) => ev.cosas_a_saber?.includes(c.clave));
  const categorias = ev.intereses.length === 0 ? (ev.categorias ?? []) : [];
  async function intentarSumarse() {
    setComprobando(true);
    const { data, error: e } = await supabase.rpc('organizador_del_evento', { p_evento: ev.id });
    setComprobando(false);
    const org = ((data ?? []) as { nombre: string; en_mi_circulo: boolean; es_mio: boolean }[])[0];
    if (e) return setAvisoOrg({ nombre: null });
    if (org && !org.es_mio) return setAvisoOrg({ nombre: org.nombre });
    onResponder('me_anoto');
  }
  const sociales = !cancelado && circulo.length > 0;
  return (
    <View style={[{ width: ancho, backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 18, padding: 20, gap: 16, justifyContent: 'space-between', opacity: cancelado ? 0.85 : 1 }, SOMBRA]}>
      <View style={{ gap: 12 }}>
        {cancelado || finalizado || anotado || ev.es_mio || (ev.invitado && !anotado) ? (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
            {cancelado ? <Chip texto="Cancelado" tono="err" /> : null}
            {finalizado ? <Chip texto="Finalizado" tono="ok" /> : null}
            {anotado ? (
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5, backgroundColor: C.okSoft, borderRadius: 999, paddingHorizontal: 10, paddingVertical: 4 }}>
                <Icono nombre="check" tam={13} color={C.ok} grosor={3} />
                <Text style={{ fontSize: 13, fontWeight: '700', color: C.ok }}>Estás anotado/a</Text>
              </View>
            ) : null}
            {ev.invitado && !anotado && !cancelado ? <Chip texto="Te invitaron" tono="gente" /> : null}
            {ev.es_mio ? <Chip texto="Lo creaste vos" tono="neutro" /> : null}
          </View>
        ) : null}
        {cancelado && ev.cancelado_motivo ? <Text style={{ fontSize: 15, color: C.ink }}>Motivo: {ev.cancelado_motivo}</Text> : null}
        <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 21, lineHeight: 27, fontWeight: '700', color: C.ink, textDecorationLine: cancelado ? 'line-through' : 'none' }}>{ev.titulo}</Text>
        <View style={{ gap: 6 }}>
          <Dato icono="calendario" fuerte texto={textoFecha(ev.fecha_inicio, ev.fecha_fin, ev.con_hora)} />
          {donde || ev.direccion ? <Dato icono="lugar" texto={[donde, ev.direccion].filter(Boolean).join(' — ')} /> : null}
          {ev.precio_texto ? <Dato icono="precio" texto={ev.precio_texto} /> : null}
        </View>
        {ev.descripcion ? <Text numberOfLines={3} style={{ fontSize: 15, lineHeight: 22, color: C.ink }}>{ev.descripcion}</Text> : null}
        <View accessibilityLabel={textoAnotados(ev.anotados, anotado)} style={{ gap: 10, backgroundColor: C.bg, borderRadius: 12, paddingHorizontal: 14, paddingVertical: 12 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', flexWrap: 'wrap', columnGap: 8, rowGap: 2 }}>
            <Icono nombre="gente" tam={20} color={C.accTxt} />
            <Text style={{ flexGrow: 1, flexShrink: 1, fontSize: 15, fontWeight: '700', color: C.accTxt }}>{textoAnotados(ev.anotados, anotado)}</Text>
            {ev.aforo !== null ? <Text style={{ fontSize: 13, fontWeight: '600', color: completo ? C.err : C.muted }}>{textoLugares(ev.aforo, ev.anotados)}</Text> : null}
          </View>
          {sociales && !ev.es_mio ? <GenteDelCirculo gente={circulo} /> : null}
          {ev.es_mio && !cancelado && ev.anotados > 1 ? <QuienesVan eventoId={ev.id} anotados={ev.anotados} /> : null}
        </View>
        {ambienteTxt.length > 0 || cosas.length > 0 ? (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6, alignItems: 'center' }}>
            {cosas.map((c) => (
              <View key={c.clave} style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 10, paddingVertical: 4, borderRadius: 999, backgroundColor: C.okSoft }}>
                <Icono nombre={c.clave} tam={16} color={C.ok} grosor={2} />
                <Text style={{ fontSize: 13, fontWeight: '600', color: C.ok }}>{c.texto}</Text>
              </View>
            ))}
            {ambienteVista.map((t) => (
              <View key={t} style={{ paddingHorizontal: 10, paddingVertical: 4, borderRadius: 999, backgroundColor: C.bg, borderWidth: 1, borderColor: C.line }}>
                <Text style={{ fontSize: 13, color: C.muted }}>{t}</Text>
              </View>
            ))}
            {ambienteOculto > 0 || verTodo ? (
              <Pressable onPress={() => setVerTodo((v) => !v)} accessibilityRole="button" accessibilityLabel={verTodo ? 'Ver menos características' : `Ver ${ambienteOculto} características más`} hitSlop={6} style={{ paddingHorizontal: 8, paddingVertical: 4 }}>
                <Text style={{ fontSize: 13, fontWeight: '700', color: C.acc }}>{verTodo ? 'Ver menos' : `+${ambienteOculto} más`}</Text>
              </Pressable>
            ) : null}
          </View>
        ) : null}
        {categorias.length > 0 ? <Text style={{ fontSize: 14, color: C.muted }}>Categoría: {categorias.join(', ')}</Text> : null}
        {ev.intereses.length > 0 ? (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6, alignItems: 'center' }}>
            <Icono nombre="estrella" tam={16} color={C.accTxt} grosor={2} />
            <Text style={{ fontSize: 13, color: C.muted }}>Coincide con</Text>
            {ev.intereses.map((i) => (
              <View key={i} style={{ paddingHorizontal: 10, paddingVertical: 3, borderRadius: 999, backgroundColor: C.soft }}>
                <Text style={{ fontSize: 13, fontWeight: '600', color: C.accTxt }}>{i}</Text>
              </View>
            ))}
          </View>
        ) : null}
        {ev.url ? (
          <Pressable onPress={() => Linking.openURL(ev.url!)} accessibilityRole="link" style={{ minHeight: 32, justifyContent: 'center', alignSelf: 'flex-start' }}>
            <Text style={{ fontSize: 15, color: C.acc, textDecorationLine: 'underline', fontWeight: '600' }}>Más información</Text>
          </Pressable>
        ) : null}
      </View>

      <View style={{ gap: 10, borderTopWidth: 1, borderTopColor: C.line, paddingTop: 16 }}>
        {avisoOrg ? (
          <View style={{ gap: 10 }}>
            <Text style={{ fontSize: 16, fontWeight: '700', color: C.ink }}>Antes de sumarte</Text>
            <Text style={{ fontSize: 15, lineHeight: 22, color: C.muted }}>
              Al sumarte, {avisoOrg.nombre ?? 'quien organiza este evento'}{avisoOrg.nombre ? ', quien organiza este evento,' : ''} va a poder ver que vas a participar: tu nombre, tu apellido y tu celular, para pedirte tu opinión por WhatsApp cuando termine.
            </Text>
            <Text style={{ fontSize: 15, lineHeight: 22, color: C.muted }}>
              Si después contás que fuiste, las demás personas que fueron también van a ver tu nombre y tu celular, para invitarte a conectar.
            </Text>
            <Boton texto="Sí, sumarme" compacto cargando={ocupado} onPress={() => { setAvisoOrg(null); onResponder('me_anoto'); }} />
            <Boton texto="Volver" secundario compacto onPress={() => setAvisoOrg(null)} />
          </View>
        ) : ev.es_mio && finalizado ? (
          <Boton texto="Obtener feedback" compacto onPress={onFeedback} />
        ) : ev.es_mio && !cancelado && finalizando ? (
          <View style={{ gap: 10 }}>
            <Text style={{ fontSize: 16, fontWeight: '700', color: C.ink }}>¿Dar por finalizado este evento?</Text>
            <Text style={{ fontSize: 15, lineHeight: 21, color: C.muted }}>Ya no se va a poder editar, cancelar ni compartir. Vas a poder pedirle feedback a quienes se sumaron.</Text>
            <Boton texto="Sí, dar por finalizado" cargando={enviando} onPress={async () => { setEnviando(true); const ok = await onFinalizar(); setEnviando(false); if (ok) setFinalizando(false); }} />
            <Boton texto="Volver" secundario onPress={() => setFinalizando(false)} />
          </View>
        ) : ev.es_mio && !cancelado && compartiendo ? (
          <View style={{ gap: 8 }}>
            <CompartirEvento evento={{ id: ev.id, titulo: ev.titulo, lugar: ev.lugar, cuando: textoFecha(ev.fecha_inicio, ev.fecha_fin, ev.con_hora) }} nombre={nombre} />
            <Boton texto="Cerrar" secundario onPress={() => setCompartiendo(false)} />
          </View>
        ) : ev.es_mio && !cancelado && cancelando ? (
          <View style={{ gap: 10 }}>
            <Text style={{ fontSize: 16, fontWeight: '700', color: C.ink }}>¿Cancelar este evento?</Text>
            <Text style={{ fontSize: 15, lineHeight: 21, color: C.muted }}>
              {ev.anotados > 1 ? `Hay ${ev.anotados - 1} ${ev.anotados - 1 === 1 ? 'persona anotada' : 'personas anotadas'} además de vos. ` : ''}
              Les va a aparecer como cancelado y nadie más podrá sumarse. No se puede deshacer.
            </Text>
            <TextInput accessibilityLabel="Motivo (opcional)" placeholder="Motivo (opcional), por ejemplo: se suspende por lluvia" placeholderTextColor={C.placeholder} maxLength={300} value={motivo} onChangeText={setMotivo} style={[estilos.input, { minWidth: 0, flex: 0 }]} />
            <Boton texto="Sí, cancelar el evento" cargando={enviando} onPress={async () => { setEnviando(true); const ok = await onCancelar(motivo); setEnviando(false); if (!ok) return; }} />
            <Boton texto="Volver" secundario onPress={() => setCancelando(false)} />
          </View>
        ) : ev.es_mio && !cancelado ? (
          <>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <View style={{ flex: anotado ? 2 : 1 }}><Boton texto="Compartir invitación" compacto onPress={() => setCompartiendo(true)} /></View>
              {anotado ? <View style={{ flex: 1 }}><Boton texto="Ya no voy" secundario compacto cargando={ocupado} onPress={() => onResponder('pendiente')} /></View> : null}
            </View>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              <View style={{ flex: 1 }}><Boton texto="Editar" contorno compacto onPress={onEditar} /></View>
              <View style={{ flex: 1 }}><Boton texto="Cancelar" contorno compacto onPress={() => setCancelando(true)} /></View>
              <View style={{ flex: 1.4 }}><Boton texto="Dar por finalizado" contorno compacto onPress={() => setFinalizando(true)} /></View>
            </View>
          </>
        ) : cancelado ? (
          <Boton texto="Quitar de mi lista" contorno compacto cargando={ocupado} onPress={() => onResponder('no_me_interesa')} />
        ) : anotado ? (
          <Boton texto="Ya no voy" contorno compacto cargando={ocupado} onPress={() => onResponder('pendiente')} />
        ) : (
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <View style={{ flex: 1 }}><Boton texto={completo ? 'Completo' : 'Me sumo'} compacto habilitado={!completo} cargando={ocupado || comprobando} onPress={intentarSumarse} /></View>
            <View style={{ flex: 1 }}><Boton texto="No me va" contorno compacto habilitado={!ocupado} onPress={() => onResponder('no_me_interesa')} /></View>
          </View>
        )}
      </View>
    </View>
  );
}
