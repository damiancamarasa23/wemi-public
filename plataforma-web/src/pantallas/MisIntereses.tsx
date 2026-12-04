import React, { useCallback, useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { AMBIENTE, ESTILO_SOCIAL as ES, LOGISTICA as LG, MOTIVACIONES } from '../datos';
import { Celda, Disponibilidad, Escala, Opciones } from '../preguntas';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Cargando, Subtitulo, textoError, useAncho } from '../ui';

type Nivel = 'habitual' | 'interesa' | 'no_interesa';
type Interes = { clave: string; nombre: string; grupo: string; orden: number };
type Perfil = {
  motivacion: string[];
  intereses: { interes: string; nivel: Nivel | null }[];
  respuestas: Record<string, unknown>;
};
type Bloque = 'motivacion' | 'intereses' | 'ambiente' | 'social' | 'logistica';

const NIVELES: { clave: Nivel; texto: string; corto: string }[] = [
  { clave: 'habitual', texto: 'Lo hago habitualmente', corto: 'Lo hago habitualmente' },
  { clave: 'interesa', texto: 'Me interesa pero no lo hago', corto: 'Me interesa pero no lo hago' },
  { clave: 'no_interesa', texto: 'No me interesa', corto: 'No me interesa' },
];

const textoMotivo = (c: string) => MOTIVACIONES.find((m) => m.clave === c)?.texto ?? c;
const textoDe = (ops: { clave: string; texto: string }[], c: unknown) => ops.find((o) => o.clave === c)?.texto ?? String(c);
const lista = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);
const unico = (v: unknown): string[] => (typeof v === 'string' ? [v] : []);
const numero = (v: unknown): number | null => (typeof v === 'number' ? v : null);
const celdas = (v: unknown): Celda[] =>
  Array.isArray(v) ? v.filter((x): x is Celda => !!x && typeof x === 'object' && 'dia' in x && 'franja' in x) : [];

export default function MisIntereses() {
  const grande = useAncho();
  const [perfil, setPerfil] = useState<Perfil | null>(null);
  const [catalogo, setCatalogo] = useState<Interes[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [editando, setEditando] = useState<Bloque | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);

  const cargar = useCallback(async () => {
    const [p, c] = await Promise.all([
      supabase.from('mi_perfil').select('motivacion,intereses,respuestas').maybeSingle(),
      supabase.from('intereses').select('clave,nombre,grupo,orden').order('orden'),
    ]);
    if (p.error || c.error) return setError(textoError((p.error ?? c.error) as { message?: string }));
    setError(null);
    setPerfil((p.data as Perfil | null) ?? { motivacion: [], intereses: [], respuestas: {} });
    setCatalogo((c.data ?? []) as Interes[]);
  }, []);

  useEffect(() => { cargar(); }, [cargar]);

  async function terminado(texto: string) {
    setEditando(null);
    setAviso(texto);
    await cargar();
  }

  if (error && !perfil) return <Aviso texto={error} />;
  if (!perfil) return <Cargando filas={3} alto={120} />;
  const r = perfil.respuestas;

  const tarjetas: { id: Bloque; titulo: string; resumen: React.ReactNode; editor: (fin: () => void, cancelar: () => void) => React.ReactNode }[] = [
    {
      id: 'motivacion', titulo: 'Qué te trae por acá',
      resumen: perfil.motivacion.length === 0 ? <Vacio /> : (
        <View style={{ gap: 6 }}>
          {perfil.motivacion.map((m, i) => <Text key={m} style={t.cuerpo}>{i + 1}. {textoMotivo(m)}</Text>)}
        </View>
      ),
      editor: (fin, cancelar) => <EditorMotivacion inicial={perfil.motivacion} onGuardado={fin} onCancelar={cancelar} />,
    },
    {
      id: 'intereses', titulo: 'Tus intereses',
      resumen: perfil.intereses.length === 0 ? <Vacio /> : (
        <View style={{ gap: 12 }}>
          {NIVELES.map((n) => {
            const claves = perfil.intereses.filter((i) => i.nivel === n.clave).map((i) => i.interes);
            const items = catalogo.filter((c) => claves.includes(c.clave));
            if (items.length === 0) return null;
            return (
              <View key={n.clave} style={{ gap: 6 }}>
                <Text style={t.sub}>{n.corto}</Text>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                  {items.map((i) => <Chip key={i.clave} texto={i.nombre} tono={n.clave} />)}
                </View>
              </View>
            );
          })}
        </View>
      ),
      editor: (fin, cancelar) => <EditorIntereses catalogo={catalogo} inicial={perfil.intereses} onGuardado={fin} onCancelar={cancelar} />,
    },
    {
      id: 'ambiente', titulo: 'Ambiente que te gusta',
      resumen: (() => {
        const sel = AMBIENTE.flatMap((q) => lista(r[q.pregunta]).map((c) => textoDe(q.opciones, c)));
        return sel.length === 0 ? <Vacio /> : (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>{sel.map((x) => <Chip key={x} texto={x} />)}</View>
        );
      })(),
      editor: (fin, cancelar) => <EditorAmbiente respuestas={r} onGuardado={fin} onCancelar={cancelar} />,
    },
    {
      id: 'social', titulo: 'Tu estilo social',
      resumen: (
        <View style={{ gap: 8 }}>
          <Dato etiqueta={`${ES.sociable.izq} ↔ ${ES.sociable.der}`} valor={numero(r[ES.sociable.pregunta]) ? `${numero(r[ES.sociable.pregunta])} de 5` : null} />
          <Dato etiqueta={`Conversar con desconocidos (${ES.desconocidos.izq.toLowerCase()} ↔ ${ES.desconocidos.der.toLowerCase()})`} valor={numero(r[ES.desconocidos.pregunta]) ? `${numero(r[ES.desconocidos.pregunta])} de 5` : null} />
          <Dato etiqueta="Tamaño de grupo cómodo" valor={lista(r[ES.grupo.pregunta]).length ? lista(r[ES.grupo.pregunta]).map((c) => textoDe(ES.grupo.opciones, c)).join(', ') : null} />
          <Dato etiqueta="Tipo de encuentro" valor={unico(r[ES.encuentro.pregunta])[0] ? textoDe(ES.encuentro.opciones, unico(r[ES.encuentro.pregunta])[0]) : null} />
        </View>
      ),
      editor: (fin, cancelar) => <EditorSocial respuestas={r} onGuardado={fin} onCancelar={cancelar} />,
    },
    {
      id: 'logistica', titulo: 'Logística y recurrencia',
      resumen: (
        <View style={{ gap: 8 }}>
          <Dato etiqueta="Encuentros al mes" valor={unico(r[LG.mes.pregunta])[0] ? textoDe(LG.mes.opciones, unico(r[LG.mes.pregunta])[0]) : null} />
          <Dato etiqueta="Rutina" valor={unico(r[LG.rutina.pregunta])[0] ? textoDe(LG.rutina.opciones, unico(r[LG.rutina.pregunta])[0]) : null} />
          {LG.disponibilidad.dias.map((d) => {
            const fr = celdas(r[LG.disponibilidad.pregunta]).filter((c) => c.dia === d.clave).map((c) => textoDe(LG.disponibilidad.franjas, c.franja));
            return <Dato key={d.clave} etiqueta={`Disponibilidad: ${d.texto.toLowerCase()}`} valor={fr.length ? fr.join(', ') : null} />;
          })}
        </View>
      ),
      editor: (fin, cancelar) => <EditorLogistica respuestas={r} onGuardado={fin} onCancelar={cancelar} />,
    },
  ];

  return (
    <View style={{ gap: 16 }}>
      <Subtitulo>Esto es lo que respondiste al registrarte. Podés cambiarlo cuando quieras.</Subtitulo>
      {aviso ? <Aviso tipo="ok" texto={aviso} /> : null}
      <View style={{ gap: 16, flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', alignItems: 'flex-start' }}>
        {tarjetas.map((b) => {
          const abierta = editando === b.id;
          const ancha = abierta || b.id === 'intereses';
          return (
            <View key={b.id} style={{ width: grande && !ancha ? '49%' : '100%', backgroundColor: C.white, borderWidth: abierta ? 2 : 1, borderColor: abierta ? C.acc : C.line, borderRadius: 18, padding: 20, gap: 14, shadowColor: C.sombra, shadowOffset: { width: 0, height: 2 }, shadowOpacity: 0.06, shadowRadius: 10, elevation: 2 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
                <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink, flex: 1 }}>{b.titulo}</Text>
                {!abierta ? (
                  <Pressable onPress={() => { setAviso(null); setEditando(b.id); }} accessibilityRole="button" accessibilityLabel={`Editar: ${b.titulo}`} style={{ minHeight: 40, paddingHorizontal: 14, borderRadius: 10, borderWidth: 1.5, borderColor: C.line, backgroundColor: C.white, justifyContent: 'center' }}>
                    <Text style={{ fontSize: 15, fontWeight: '700', color: C.ink }}>Editar</Text>
                  </Pressable>
                ) : null}
              </View>
              {abierta ? b.editor(() => terminado('Listo, guardamos tus cambios.'), () => setEditando(null)) : b.resumen}
            </View>
          );
        })}
      </View>
    </View>
  );
}

const t = {
  cuerpo: { fontSize: 16, lineHeight: 23, color: C.ink } as const,
  sub: { fontSize: 14, fontWeight: '600', color: C.muted } as const,
};

function Vacio() {
  return <Text style={{ fontSize: 15, color: C.muted }}>Sin respuesta</Text>;
}

function Dato({ etiqueta, valor }: { etiqueta: string; valor: string | null }) {
  return (
    <View style={{ gap: 2 }}>
      <Text style={t.sub}>{etiqueta}</Text>
      <Text style={{ fontSize: 16, color: valor ? C.ink : C.muted }}>{valor ?? 'Sin respuesta'}</Text>
    </View>
  );
}

function Chip({ texto, tono }: { texto: string; tono?: Nivel }) {
  const fondo = tono === 'habitual' ? C.soft : tono === 'no_interesa' ? C.hundido : C.white;
  const borde = tono === 'habitual' ? C.acc : C.line;
  return (
    <View style={{ paddingHorizontal: 12, paddingVertical: 6, borderRadius: 999, backgroundColor: fondo, borderWidth: 1.5, borderColor: borde }}>
      <Text style={{ fontSize: 15, color: tono === 'habitual' ? C.accTxt : C.ink }}>{texto}</Text>
    </View>
  );
}

/** Botones de guardar y cancelar de cada editor. */
function Acciones({ guardando, habilitado = true, onGuardar, onCancelar, error }: { guardando: boolean; habilitado?: boolean; onGuardar: () => void; onCancelar: () => void; error: string | null }) {
  return (
    <View style={{ gap: 8, marginTop: 4 }}>
      {error ? <Aviso texto={error} /> : null}
      <View style={{ width: '100%', maxWidth: 380, alignSelf: 'center', gap: 4 }}>
        <Boton texto="Guardar cambios" habilitado={habilitado} cargando={guardando} onPress={onGuardar} />
        <Boton texto="Cancelar" secundario onPress={onCancelar} />
      </View>
    </View>
  );
}

function usarGuardado(onGuardado: () => void) {
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  async function guardar(llamada: () => PromiseLike<{ error: { message?: string } | null }>) {
    setError(null);
    setGuardando(true);
    const { error: e } = await llamada();
    setGuardando(false);
    if (e) return setError(textoError(e));
    onGuardado();
  }
  return { guardando, error, guardar };
}

/* ---------- Editores ---------- */
function EditorMotivacion({ inicial, onGuardado, onCancelar }: { inicial: string[]; onGuardado: () => void; onCancelar: () => void }) {
  const base = MOTIVACIONES.map((m) => m.clave);
  const [orden, setOrden] = useState(inicial.length === 4 ? inicial : base);
  const { guardando, error, guardar } = usarGuardado(onGuardado);
  function mover(i: number, d: -1 | 1) {
    const j = i + d;
    if (j < 0 || j >= orden.length) return;
    const n = [...orden];
    [n[i], n[j]] = [n[j], n[i]];
    setOrden(n);
  }
  return (
    <View style={{ gap: 10 }}>
      <Text style={{ fontSize: 15, color: C.muted }}>Ordenalas con las flechas, de la más a la menos importante.</Text>
      {orden.map((clave, i) => (
        <View key={clave} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.bg, borderWidth: 1.5, borderColor: C.line, borderRadius: 14, padding: 10 }}>
          <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: C.acc, alignItems: 'center', justifyContent: 'center' }}>
            <Text style={{ color: C.white, fontSize: 16, fontWeight: '700' }}>{i + 1}</Text>
          </View>
          <Text style={{ flex: 1, fontSize: 17, fontWeight: '600', color: C.ink }}>{textoMotivo(clave)}</Text>
          <Flecha nombre="arriba" etiqueta={`Subir: ${textoMotivo(clave)}`} deshabilitada={i === 0} onPress={() => mover(i, -1)} />
          <Flecha nombre="abajo" etiqueta={`Bajar: ${textoMotivo(clave)}`} deshabilitada={i === orden.length - 1} onPress={() => mover(i, 1)} />
        </View>
      ))}
      <Acciones guardando={guardando} error={error} onCancelar={onCancelar} onGuardar={() => guardar(() => supabase.rpc('guardar_motivacion', { p_orden: orden }))} />
    </View>
  );
}

function Flecha({ nombre, etiqueta, deshabilitada, onPress }: { nombre: string; etiqueta: string; deshabilitada: boolean; onPress: () => void }) {
  return (
    <Pressable onPress={deshabilitada ? undefined : onPress} accessibilityRole="button" accessibilityLabel={etiqueta} accessibilityState={{ disabled: deshabilitada }}
      style={{ width: 44, height: 40, borderRadius: 10, borderWidth: 1.5, borderColor: deshabilitada ? C.line : C.border, backgroundColor: C.white, alignItems: 'center', justifyContent: 'center' }}>
      <Icono nombre={nombre} color={deshabilitada ? C.iconoOff : C.ink} grosor={2.4} />
    </Pressable>
  );
}

function EditorIntereses({ catalogo, inicial, onGuardado, onCancelar }: { catalogo: Interes[]; inicial: Perfil['intereses']; onGuardado: () => void; onCancelar: () => void }) {
  const grande = useAncho();
  const [niveles, setNiveles] = useState<Record<string, Nivel>>(() => {
    const o: Record<string, Nivel> = {};
    inicial.forEach((i) => { if (i.nivel) o[i.interes] = i.nivel; });
    return o;
  });
  const { guardando, error, guardar } = usarGuardado(onGuardado);
  const faltan = catalogo.filter((c) => !niveles[c.clave]).length;
  return (
    <View style={{ gap: 12 }}>
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12, justifyContent: 'space-between' }}>
        {catalogo.map((i) => (
          <View key={i.clave} accessibilityRole="radiogroup" style={{ width: grande ? '49%' : '100%', backgroundColor: C.bg, borderWidth: 1.5, borderColor: C.line, borderRadius: 14, padding: 10, gap: 6 }}>
            <Text style={{ fontSize: 17, fontWeight: '700', color: C.ink }}>{i.nombre}</Text>
            {NIVELES.map((n) => {
              const on = niveles[i.clave] === n.clave;
              return (
                <Pressable key={n.clave} onPress={() => setNiveles((a) => ({ ...a, [i.clave]: n.clave }))} accessibilityRole="radio" accessibilityLabel={`${i.nombre}: ${n.texto}`} accessibilityState={{ checked: on }}
                  style={{ minHeight: 44, borderRadius: 10, paddingHorizontal: 10, flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}>
                  <View style={{ width: 20, height: 20, borderRadius: 10, borderWidth: 2, borderColor: on ? C.acc : C.muted, alignItems: 'center', justifyContent: 'center' }}>
                    {on ? <View style={{ width: 9, height: 9, borderRadius: 5, backgroundColor: C.acc }} /> : null}
                  </View>
                  <Text style={{ flex: 1, fontSize: 15, color: on ? C.accTxt : C.ink, fontWeight: on ? '600' : '500' }}>{n.texto}</Text>
                </Pressable>
              );
            })}
          </View>
        ))}
      </View>
      {faltan > 0 ? <Text style={{ fontSize: 15, color: C.muted }}>Faltan {faltan} por contestar.</Text> : null}
      <Acciones guardando={guardando} habilitado={catalogo.length > 0 && faltan === 0} error={error} onCancelar={onCancelar} onGuardar={() => guardar(() => supabase.rpc('guardar_intereses', { p_niveles: niveles }))} />
    </View>
  );
}

function EditorAmbiente({ respuestas, onGuardado, onCancelar }: { respuestas: Record<string, unknown>; onGuardado: () => void; onCancelar: () => void }) {
  const [sel, setSel] = useState<Record<string, string[]>>(() => Object.fromEntries(AMBIENTE.map((q) => [q.pregunta, lista(respuestas[q.pregunta])])));
  const { guardando, error, guardar } = usarGuardado(onGuardado);
  function alternar(p: string, c: string) {
    setSel((s) => {
      const a = s[p] ?? [];
      return { ...s, [p]: a.includes(c) ? a.filter((x) => x !== c) : [...a, c] };
    });
  }
  return (
    <View style={{ gap: 10 }}>
      <Text style={{ fontSize: 15, color: C.muted }}>Tocá lo que te gusta. Si te gustan las dos, tocalas a las dos.</Text>
      {AMBIENTE.map((q) => (
        <View key={q.pregunta} style={{ flexDirection: 'row', gap: 10 }}>
          {q.opciones.map((o) => {
            const on = (sel[q.pregunta] ?? []).includes(o.clave);
            return (
              <Pressable key={o.clave} onPress={() => alternar(q.pregunta, o.clave)} accessibilityRole="checkbox" accessibilityState={{ checked: on }} accessibilityLabel={o.texto}
                style={{ flex: 1, minHeight: 56, borderRadius: 12, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, padding: 8, backgroundColor: on ? C.soft : C.white, borderWidth: on ? 2 : 1.5, borderColor: on ? C.acc : C.border }}>
                <Icono nombre={o.clave} tam={22} color={on ? C.accTxt : C.ink} grosor={1.8} />
                <Text style={{ fontSize: 15, color: on ? C.accTxt : C.ink, fontWeight: on ? '700' : '600' }}>{o.texto}</Text>
              </Pressable>
            );
          })}
        </View>
      ))}
      <Acciones guardando={guardando} error={error} onCancelar={onCancelar}
        onGuardar={() => guardar(() => supabase.rpc('guardar_respuestas', { p_respuestas: AMBIENTE.map((q) => ({ pregunta: q.pregunta, valor: (sel[q.pregunta] ?? []).length > 0 ? sel[q.pregunta] : null })) }))} />
    </View>
  );
}

function EditorSocial({ respuestas, onGuardado, onCancelar }: { respuestas: Record<string, unknown>; onGuardado: () => void; onCancelar: () => void }) {
  const [sociable, setSociable] = useState<number | null>(numero(respuestas[ES.sociable.pregunta]));
  const [desconocidos, setDesconocidos] = useState<number | null>(numero(respuestas[ES.desconocidos.pregunta]));
  const [grupo, setGrupo] = useState<string[]>(lista(respuestas[ES.grupo.pregunta]));
  const [encuentro, setEncuentro] = useState<string[]>(unico(respuestas[ES.encuentro.pregunta]));
  const { guardando, error, guardar } = usarGuardado(onGuardado);
  return (
    <View style={{ gap: 24 }}>
      <Escala texto={ES.sociable.texto} izq={ES.sociable.izq} der={ES.sociable.der} valor={sociable} onChange={setSociable} />
      <Escala texto={ES.desconocidos.texto} izq={ES.desconocidos.izq} der={ES.desconocidos.der} valor={desconocidos} onChange={setDesconocidos} />
      <Opciones texto={ES.grupo.texto} ayuda={ES.grupo.ayuda} opciones={ES.grupo.opciones} multiple valor={grupo} onChange={setGrupo} />
      <Opciones texto={ES.encuentro.texto} opciones={ES.encuentro.opciones} multiple={false} valor={encuentro} onChange={setEncuentro} />
      <Acciones guardando={guardando} error={error} onCancelar={onCancelar}
        onGuardar={() => guardar(() => supabase.rpc('guardar_respuestas', { p_respuestas: [
          { pregunta: ES.sociable.pregunta, valor: sociable },
          { pregunta: ES.desconocidos.pregunta, valor: desconocidos },
          { pregunta: ES.grupo.pregunta, valor: grupo.length > 0 ? grupo : null },
          { pregunta: ES.encuentro.pregunta, valor: encuentro[0] ?? null },
        ] }))} />
    </View>
  );
}

function EditorLogistica({ respuestas, onGuardado, onCancelar }: { respuestas: Record<string, unknown>; onGuardado: () => void; onCancelar: () => void }) {
  const [mes, setMes] = useState<string[]>(unico(respuestas[LG.mes.pregunta]));
  const [rutina, setRutina] = useState<string[]>(unico(respuestas[LG.rutina.pregunta]));
  const [disp, setDisp] = useState<Celda[]>(celdas(respuestas[LG.disponibilidad.pregunta]));
  const { guardando, error, guardar } = usarGuardado(onGuardado);
  return (
    <View style={{ gap: 24 }}>
      <Opciones texto={LG.mes.texto} opciones={LG.mes.opciones} multiple={false} valor={mes} onChange={setMes} />
      <Opciones texto={LG.rutina.texto} opciones={LG.rutina.opciones} multiple={false} valor={rutina} onChange={setRutina} />
      <Disponibilidad texto={LG.disponibilidad.texto} ayuda={LG.disponibilidad.ayuda} dias={LG.disponibilidad.dias} franjas={LG.disponibilidad.franjas} valor={disp} onChange={setDisp} />
      <Acciones guardando={guardando} error={error} onCancelar={onCancelar}
        onGuardar={() => guardar(() => supabase.rpc('guardar_respuestas', { p_respuestas: [
          { pregunta: LG.mes.pregunta, valor: mes[0] ?? null },
          { pregunta: LG.rutina.pregunta, valor: rutina[0] ?? null },
          { pregunta: LG.disponibilidad.pregunta, valor: disp.length > 0 ? disp : null },
        ] }))} />
    </View>
  );
}
