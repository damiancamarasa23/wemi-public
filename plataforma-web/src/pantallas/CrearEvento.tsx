import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { AMBIENTE, COSAS_A_SABER } from '../datos';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Casilla, CampoTexto, Seccion, Cargando, textoError, useAncho } from '../ui';
import { SelectorFecha, SelectorHora, hoyISO } from '../selectores';
import CompartirEvento, { DatosCompartir } from './CompartirEvento';
import { textoFecha } from '../eventos';
import type { Interes } from './Intereses';
import { ORDEN_GRUPOS } from '../datos';

/** Tarjeta con ícono y nombre, igual a las del paso "Ambiente" del registro. */
function Opcion({ clave, texto, activa, onPress, alto = 84, rol = 'checkbox' }: {
  clave: string; texto: string; activa: boolean; onPress: () => void; alto?: number; rol?: 'checkbox' | 'radio';
}) {
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole={rol}
      accessibilityState={{ checked: activa }}
      accessibilityLabel={texto}
      style={{ flex: 1, minWidth: 0, height: alto, borderRadius: 16, alignItems: 'center', justifyContent: 'center', gap: 6, padding: 8, backgroundColor: activa ? C.soft : C.white, borderWidth: activa ? 2 : 1.5, borderColor: activa ? C.acc : C.border }}
    >
      {activa ? (
        <View style={{ position: 'absolute', top: 8, right: 8, width: 22, height: 22, borderRadius: 11, backgroundColor: C.acc, alignItems: 'center', justifyContent: 'center' }}>
          <Icono nombre="check" tam={14} color={C.white} grosor={3.5} />
        </View>
      ) : null}
      <Icono nombre={clave} tam={30} color={activa ? C.accTxt : C.ink} grosor={1.8} />
      <Text style={{ fontSize: 15, lineHeight: 19, color: activa ? C.accTxt : C.ink, fontWeight: activa ? '700' : '600', textAlign: 'center' }}>{texto}</Text>
    </Pressable>
  );
}

const VISIBILIDADES = [
  { clave: 'todo_wemi', titulo: 'Todo Wemi', texto: 'Lo ve cualquier persona de Wemi de tu país a la que le interese algo de lo que elegiste.' },
  { clave: 'circulo_de_circulo', titulo: 'Wemigos de wemigos', texto: 'Lo ven tus wemigos y los wemigos de cada uno de ellos.' },
  { clave: 'circulo', titulo: 'Tus wemigos', texto: 'Lo ven las personas de tu círculo.' },
  { clave: 'invitados', titulo: 'Solo amigos por invitación', texto: 'Lo ven únicamente las personas a las que invites con el link.' },
];

export default function CrearEvento({ pais, nombre, onVerEventos, onOtro, editarId }: {
  pais?: string; nombre?: string; onVerEventos: (aviso?: string) => void; onOtro: () => void;
  /** si viene, el formulario edita ese evento en lugar de crear uno nuevo */
  editarId?: string | null;
}) {
  const grande = useAncho();
  const [titulo, setTitulo] = useState('');
  const [descripcion, setDescripcion] = useState('');
  const [fecha, setFecha] = useState('');
  const [horaIni, setHoraIni] = useState('');
  const [horaFin, setHoraFin] = useState('');
  const [lugar, setLugar] = useState('');
  const [categorias, setCategorias] = useState<string[]>([]);
  const [aforo, setAforo] = useState('');
  const [ambiente, setAmbiente] = useState<Record<string, string[]>>({});
  const [cosas, setCosas] = useState<string[]>([]);
  const [precio, setPrecio] = useState('');
  const [gratis, setGratis] = useState(false);
  const [catalogo, setCatalogo] = useState<Interes[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [guardando, setGuardando] = useState(false);
  const [creado, setCreado] = useState<DatosCompartir | null>(null);
  const [cargandoEdicion, setCargandoEdicion] = useState(!!editarId);
  const [anotadosPrevios, setAnotadosPrevios] = useState(0);
  const [visibilidad, setVisibilidad] = useState<string>('invitados');

  useEffect(() => {
    supabase.from('intereses').select('clave,nombre,grupo,orden').order('orden').then(({ data, error: e }) => {
      if (e) setError(textoError(e));
      else setCatalogo((data ?? []) as Interes[]);
    });
  }, []);

  // Al editar, el formulario arranca con los datos actuales del evento.
  useEffect(() => {
    if (!editarId) return;
    supabase.rpc('evento_editable', { p_evento: editarId }).then(({ data, error: e }) => {
      setCargandoEdicion(false);
      if (e || !data) return setError(e ? textoError(e) : 'No se pudo cargar el evento.');
      const d = data as {
        titulo: string; descripcion: string; lugar: string; fecha: string; hora_inicio: string | null; hora_fin: string | null;
        categorias: string[]; aforo: number | null; ambiente: Record<string, string[]> | null; cosas: string[]; precio: number | null; anotados: number; visibilidad?: string;
      };
      setTitulo(d.titulo); setDescripcion(d.descripcion ?? ''); setLugar(d.lugar ?? ''); setFecha(d.fecha);
      setHoraIni(d.hora_inicio ?? ''); setHoraFin(d.hora_fin ?? '');
      setCategorias(d.categorias ?? []); setAforo(d.aforo ? String(d.aforo) : '');
      setAmbiente(d.ambiente ?? {}); setCosas(d.cosas ?? []);
      if (d.precio === 0) { setGratis(true); setPrecio(''); }
      else if (d.precio !== null) setPrecio(String(d.precio).replace(/\.00$/, '').replace('.', ','));
      setAnotadosPrevios(d.anotados);
      if (d.visibilidad) setVisibilidad(d.visibilidad);
    });
  }, [editarId]);

  const listaCategorias = [...catalogo].sort((a, b) => ORDEN_GRUPOS.indexOf(a.grupo) - ORDEN_GRUPOS.indexOf(b.grupo) || a.orden - b.orden);
  const moneda = pais === 'ES' ? '€' : '$ (ARS)';

  function alternarAmbiente(pregunta: string, clave: string) {
    setAmbiente((a) => {
      const x = a[pregunta] ?? [];
      return { ...a, [pregunta]: x.includes(clave) ? x.filter((k) => k !== clave) : [...x, clave] };
    });
  }
  function alternarCosa(clave: string) {
    setCosas((c) => (c.includes(clave) ? c.filter((k) => k !== clave) : [...c, clave]));
  }

  const faltan: string[] = [];
  if (!titulo.trim()) faltan.push('el título');
  if (!descripcion.trim()) faltan.push('la descripción');
  if (!fecha) faltan.push('la fecha');
  if (!lugar.trim()) faltan.push('el lugar');

  async function crear() {
    setError(null);
    if (faltan.length > 0) return setError(`Falta completar: ${faltan.join(', ')}.`);
    if (fecha < hoyISO()) return setError('La fecha no puede ser anterior a hoy.');
    if (horaFin && !horaIni) return setError('Si ponés hora de fin, poné también la de inicio.');
    if (horaFin && horaFin <= horaIni) return setError('La hora de fin tiene que ser posterior a la de inicio.');
    const nAforo = aforo.trim() ? Number(aforo) : null;
    if (nAforo !== null && (!Number.isInteger(nAforo) || nAforo < 2)) return setError('El aforo tiene que ser un número de 2 o más personas.');
    let nPrecio: number | null = null;
    if (gratis) nPrecio = 0;
    else if (precio.trim()) {
      nPrecio = Number(precio.replace(/\./g, '').replace(',', '.'));
      if (!Number.isFinite(nPrecio) || nPrecio < 0) return setError('El precio no es válido. Usá solo números.');
    }
    const amb: Record<string, string[]> = {};
    for (const q of AMBIENTE) if ((ambiente[q.pregunta] ?? []).length > 0) amb[q.pregunta] = ambiente[q.pregunta];

    setGuardando(true);
    const datos = {
      p_titulo: titulo.trim(), p_descripcion: descripcion.trim(), p_fecha: fecha,
      p_hora_inicio: horaIni || null, p_hora_fin: horaFin || null, p_lugar: lugar.trim(),
      p_categorias: categorias, p_aforo: nAforo, p_ambiente: Object.keys(amb).length > 0 ? amb : null,
      p_cosas: cosas, p_precio: nPrecio, p_visibilidad: visibilidad,
    };
    if (editarId) {
      const { error: eEd } = await supabase.rpc('editar_evento', { p_evento: editarId, ...datos });
      setGuardando(false);
      if (eEd) return setError(textoError(eEd));
      return onVerEventos('Guardamos los cambios del evento.');
    }
    const { data: nuevoId, error: e } = await supabase.rpc('crear_evento', datos);
    setGuardando(false);
    if (e) return setError(textoError(e));
    setCreado({
      id: String(nuevoId), titulo: titulo.trim(), lugar: lugar.trim(),
      cuando: textoFecha(`${fecha}T${horaIni || '00:00'}:00`, horaFin ? `${fecha}T${horaFin}:00` : null, !!horaIni),
    });
  }

  const colCat = grande ? '24%' : '48%';

  if (cargandoEdicion) return <Cargando filas={2} alto={160} />;

  if (creado) {
    return (
      <View style={{ gap: 16, width: '100%', maxWidth: 620 }}>
        <View style={{ backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 20, padding: 22, gap: 14 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.okSoft, borderRadius: 14, padding: 14 }}>
            <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: C.ok, alignItems: 'center', justifyContent: 'center' }}>
              <Icono nombre="check" tam={20} color={C.white} grosor={3} />
            </View>
            <Text style={{ flex: 1, fontSize: 16, lineHeight: 22, fontWeight: '700', color: C.ok }}>¡Listo! Tu evento ya está creado y quedaste anotado/a.</Text>
          </View>
          <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 22, fontWeight: '700', color: C.ink }}>{creado.titulo}</Text>
          <Text style={{ fontSize: 16, color: C.muted }}>{creado.cuando}{creado.lugar ? ` · ${creado.lugar}` : ''}</Text>
          <Text style={{ fontSize: 17, fontWeight: '700', color: C.ink, marginTop: 6 }}>Invitá a tus amigos</Text>
          <CompartirEvento evento={creado} nombre={nombre} />
        </View>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
          <View style={{ flex: 1, minWidth: 200 }}><Boton texto="Ver mis eventos" onPress={() => onVerEventos()} /></View>
          <View style={{ flex: 1, minWidth: 200 }}><Boton texto="Crear otro evento" secundario onPress={onOtro} /></View>
        </View>
      </View>
    );
  }

  return (
    <View style={{ gap: 16, width: '100%', maxWidth: 820 }}>
      <Text style={{ fontSize: 16, lineHeight: 23, color: C.muted }}>
        {editarId ? 'Cambiá lo que necesites. Lo que tiene * es obligatorio.' : 'Armá un plan y compartilo. Lo que tiene * es obligatorio. Vos quedás anotado/a automáticamente.'}
      </Text>
      {editarId && anotadosPrevios > 1 ? (
        <Aviso tipo="info" texto={`Ya hay ${anotadosPrevios - 1} ${anotadosPrevios - 1 === 1 ? 'persona anotada' : 'personas anotadas'} además de vos. Si cambiás la fecha, la hora o el lugar, avisales por fuera de Wemi: por ahora no reciben una notificación.`} />
      ) : null}

      <Seccion titulo="Lo básico">
        <CampoTexto etiqueta="Título" obligatorio value={titulo} onChangeText={setTitulo} maxLength={200} placeholder="Ej.: Asado en casa" />
        <CampoTexto etiqueta="Descripción" obligatorio multilinea value={descripcion} onChangeText={setDescripcion} maxLength={2000} placeholder="Contá de qué se trata, qué hay que llevar, cómo llegar…" />
        <CampoTexto etiqueta="Lugar" obligatorio value={lugar} onChangeText={setLugar} maxLength={200} placeholder="Ej.: Parque Centenario, entrada por Díaz Vélez" />
      </Seccion>

      <Seccion titulo="Cuándo" elevada>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12 }}>
          <SelectorFecha valor={fecha} onChange={setFecha} obligatorio />
          <SelectorHora etiqueta="Hora de inicio" valor={horaIni} onChange={(h) => { setHoraIni(h); if (!h || (horaFin && horaFin <= h)) setHoraFin(''); }} />
          <SelectorHora etiqueta="Hora de fin" valor={horaFin} onChange={setHoraFin} desde={horaIni || undefined} deshabilitado={!horaIni} ayudaVacio="Elegí primero el inicio" />
        </View>
      </Seccion>

      <Seccion titulo="Categorías" ayuda="Elegí todas las que describan el plan.">
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
          {listaCategorias.map((c) => (
            <View key={c.clave} style={{ width: colCat, flexDirection: 'row' }}>
              <Opcion clave={c.clave} texto={c.nombre} activa={categorias.includes(c.clave)} alto={96} onPress={() => setCategorias((x) => (x.includes(c.clave) ? x.filter((k) => k !== c.clave) : [...x, c.clave]))} />
            </View>
          ))}
        </View>
      </Seccion>

      <Seccion titulo="Ambiente" ayuda="Tocá lo que describe el plan. Si son las dos, tocalas a las dos.">
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12, justifyContent: 'space-between' }}>
          {AMBIENTE.map((q) => (
            <View key={q.pregunta} style={{ flexDirection: 'row', gap: 10, width: grande ? '49%' : '100%' }}>
              {q.opciones.map((o) => (
                <Opcion key={o.clave} clave={o.clave} texto={o.texto} activa={(ambiente[q.pregunta] ?? []).includes(o.clave)} onPress={() => alternarAmbiente(q.pregunta, o.clave)} />
              ))}
            </View>
          ))}
        </View>
      </Seccion>

      <Seccion titulo="Cosas a saber" ayuda="Podés marcar más de una.">
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
          {COSAS_A_SABER.map((o) => (
            <View key={o.clave} style={{ width: grande ? '32%' : '100%', flexDirection: 'row' }}>
              <Opcion clave={o.clave} texto={o.texto} activa={cosas.includes(o.clave)} onPress={() => alternarCosa(o.clave)} />
            </View>
          ))}
        </View>
      </Seccion>

      <Seccion titulo="Cupo y precio">
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12 }}>
          <View style={{ flex: 1, minWidth: 220 }}>
            <CampoTexto etiqueta="Aforo (cantidad de personas)" value={aforo} onChangeText={(t) => setAforo(t.replace(/\D/g, '').slice(0, 6))} keyboardType="numeric" placeholder="Sin límite" ayuda="Contás a quien crea el evento. Al llegar al cupo, nadie más puede sumarse." />
          </View>
          <View style={{ flex: 1, minWidth: 220, gap: 10 }}>
            <CampoTexto etiqueta={`Precio por persona, en ${moneda}`} value={gratis ? '' : precio} onChangeText={(t) => setPrecio(t.replace(/[^\d.,]/g, '').slice(0, 12))} keyboardType="decimal-pad" placeholder={gratis ? 'Gratis' : 'Sin definir'} ayuda="Dejalo vacío si no está definido." />
            <Casilla marcada={gratis} onCambio={setGratis} texto="Es gratis" />
          </View>
        </View>
      </Seccion>

      <Seccion titulo="¿Quién puede ver este evento y sumarse?" ayuda="Siempre vas a poder invitar a quien quieras con el link, sin importar lo que elijas.">
        <View style={{ gap: 10 }}>
          {VISIBILIDADES.map((o) => {
            const activa = visibilidad === o.clave;
            return (
              <Pressable key={o.clave} onPress={() => setVisibilidad(o.clave)} accessibilityRole="radio" accessibilityState={{ checked: activa }}
                style={{ flexDirection: 'row', gap: 12, alignItems: 'flex-start', padding: 14, borderRadius: 14, borderWidth: 1.5, borderColor: activa ? C.acc : C.line, backgroundColor: activa ? C.soft : C.white }}>
                <View style={{ width: 24, height: 24, borderRadius: 12, borderWidth: 2, borderColor: activa ? C.acc : C.border, alignItems: 'center', justifyContent: 'center', marginTop: 1 }}>
                  {activa ? <View style={{ width: 12, height: 12, borderRadius: 6, backgroundColor: C.acc }} /> : null}
                </View>
                <View style={{ flex: 1, gap: 2 }}>
                  <Text style={{ fontSize: 16, fontWeight: '700', color: C.ink }}>{o.titulo}</Text>
                  <Text style={{ fontSize: 14, lineHeight: 20, color: C.muted }}>{o.texto}</Text>
                </View>
              </Pressable>
            );
          })}
        </View>
      </Seccion>

      {error ? <Aviso texto={error} /> : null}
      <View style={{ maxWidth: grande ? 380 : undefined, gap: 6 }}>
        <Boton texto={editarId ? 'Guardar cambios' : 'Crear evento'} onPress={crear} cargando={guardando} habilitado={!cargandoEdicion} />
        {editarId ? <Boton texto="Volver sin guardar" secundario onPress={() => onVerEventos()} /> : null}
      </View>
    </View>
  );
}
