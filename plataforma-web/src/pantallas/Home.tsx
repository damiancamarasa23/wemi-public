import React, { useCallback, useEffect, useState } from 'react';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { useMiUsuario } from '../perfil';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, textoError, useAncho, Marca } from '../ui';
import Perfil from './Perfil';
import MisIntereses from './MisIntereses';
import MisEventos from './MisEventos';
import CrearEvento from './CrearEvento';
import MiCirculo from './MiCirculo';
import { pasoPendiente } from '../pasos';
import ObtenerFeedback from './ObtenerFeedback';
import FeedbackEvento from './FeedbackEvento';
import { feedbackGuardado, olvidarFeedback } from '../invitacion';

type Seccion = 'inicio' | 'crear' | 'circulo' | 'intereses';
type Vista = 'principal' | 'perfil';
type Pendiente = { vinculo_id: string; nombre: string; apellido: string };

/** Invitaciones a unirse al círculo de otra persona, para aceptar o rechazar. */
function BannerInvitaciones({ lista, ocupado, error, onResponder }: { lista: Pendiente[]; ocupado: string | null; error: string | null; onResponder: (id: string, acepta: boolean) => void }) {
  if (lista.length === 0 && !error) return null;
  return (
    <View style={{ gap: 10 }}>
      {error ? <Aviso texto={error} /> : null}
      {lista.map((p) => (
        <View key={p.vinculo_id} accessibilityLiveRegion="polite" style={{ backgroundColor: C.genteSoft, borderWidth: 1.5, borderColor: C.gente, borderRadius: 16, padding: 16, gap: 12 }}>
          <Text style={{ fontSize: 17, lineHeight: 24, color: C.ink }}>
            <Text style={{ fontWeight: '700' }}>{`${p.nombre} ${p.apellido}`.trim()}</Text> te invitó a su círculo. Si aceptás, se ven en el círculo de los dos y pueden ver a qué planes se anotan.
          </Text>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10, maxWidth: 420 }}>
            <View style={{ flexGrow: 1, minWidth: 200 }}><Boton texto="Aceptar invitación" cargando={ocupado === p.vinculo_id} onPress={() => onResponder(p.vinculo_id, true)} /></View>
            <View style={{ flexGrow: 1, minWidth: 120 }}><Boton texto="No, gracias" secundario habilitado={ocupado !== p.vinculo_id} onPress={() => onResponder(p.vinculo_id, false)} /></View>
          </View>
        </View>
      ))}
    </View>
  );
}

function Pestana({ icono, texto, activa, onPress }: { icono: string; texto: string; activa: boolean; onPress: () => void }) {
  const color = activa ? C.acc : C.muted;
  return (
    <Pressable onPress={onPress} accessibilityRole="tab" accessibilityLabel={texto} accessibilityState={{ selected: activa }} style={{ flex: 1, minHeight: 56, alignItems: 'center', justifyContent: 'center', gap: 4 }}>
      <Icono nombre={icono} color={color} tam={26} />
      <Text style={{ fontSize: 13, color, fontWeight: activa ? '700' : '500' }}>{texto}</Text>
    </Pressable>
  );
}

function NavWeb({ icono, texto, activa, onPress }: { icono: string; texto: string; activa: boolean; onPress: () => void }) {
  const color = activa ? C.acc : C.muted;
  return (
    <Pressable onPress={onPress} accessibilityRole="tab" accessibilityState={{ selected: activa }} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 44, paddingHorizontal: 14, borderRadius: 12, backgroundColor: activa ? C.soft : 'transparent' }}>
      <Icono nombre={icono} color={color} tam={22} />
      <Text style={{ fontSize: 16, color, fontWeight: activa ? '700' : '500' }}>{texto}</Text>
    </Pressable>
  );
}

export default function Home({ onSalir, onCompletarPerfil, eventoDestacado }: { onSalir: () => void; onCompletarPerfil: () => void; eventoDestacado?: string | null }) {
  const { usuario, fotoUrl, cargando, recargar } = useMiUsuario();
  const [vista, setVista] = useState<Vista>('principal');
  const [seccion, setSeccion] = useState<Seccion>('inicio');
  const [avisoCreado, setAvisoCreado] = useState<string | null>(null);
  const [pendientes, setPendientes] = useState<Pendiente[]>([]);
  const [ocupado, setOcupado] = useState<string | null>(null);
  const [errorInv, setErrorInv] = useState<string | null>(null);
  const [nuevoAmigo, setNuevoAmigo] = useState<string | null>(null);
  const [versionCirculo, setVersionCirculo] = useState(0);
  const [versionCrear, setVersionCrear] = useState(0);
  const [editandoId, setEditandoId] = useState<string | null>(null);
  const [perfilIncompleto, setPerfilIncompleto] = useState(false);
  const [pidiendo, setPidiendo] = useState<{ id: string; titulo: string } | null>(null);
  const [respondiendo, setRespondiendo] = useState<string | null>(() => feedbackGuardado());
  useEffect(() => { pasoPendiente().then((p) => setPerfilIncompleto(p !== 'home')); }, []);

  const cargarPendientes = useCallback(async () => {
    const { data } = await supabase.rpc('invitaciones_pendientes');
    setPendientes((data ?? []) as Pendiente[]);
  }, []);
  useEffect(() => { cargarPendientes(); }, [cargarPendientes]);

  async function responderInvitacion(id: string, acepta: boolean) {
    setOcupado(id); setErrorInv(null); setNuevoAmigo(null);
    const quien = pendientes.find((p) => p.vinculo_id === id);
    const { error } = await supabase.rpc('responder_invitacion', { p_vinculo: id, p_acepta: acepta });
    setOcupado(null);
    if (error) setErrorInv(textoError(error));
    else {
      setVersionCirculo((v) => v + 1);
      if (acepta && quien) setNuevoAmigo(`${quien.nombre} ${quien.apellido}`.trim());
    }
    await cargarPendientes();
  }
  const banner = (seccion === 'inicio' || seccion === 'circulo') ? (
    <View style={{ gap: 12 }}>
      {perfilIncompleto ? (
        <View style={{ backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 16, gap: 10 }}>
          <Text style={{ fontSize: 17, fontWeight: '700', color: C.ink }}>Completá tu perfil</Text>
          <Text style={{ fontSize: 16, lineHeight: 23, color: C.muted }}>Contanos qué te gusta hacer y cómo preferís los planes. Así te proponemos eventos que realmente te interesen. Lleva unos minutos.</Text>
          <View style={{ maxWidth: 300 }}><Boton texto="Completar mi perfil" onPress={onCompletarPerfil} /></View>
        </View>
      ) : null}
      {nuevoAmigo ? <Aviso tipo="ok" texto={`Ahora ${nuevoAmigo} y vos son amigos.`} /> : null}
      <BannerInvitaciones lista={pendientes} ocupado={ocupado} error={errorInv} onResponder={responderInvitacion} />
    </View>
  ) : null;
  const grande = useAncho();
  useEffect(() => { if (seccion !== 'inicio') setAvisoCreado(null); }, [seccion]);
  const irACrear = () => { if (editandoId) setVersionCrear((v) => v + 1); setEditandoId(null); setSeccion('crear'); };

  if (respondiendo) {
    return <FeedbackEvento eventoId={respondiendo} onTerminar={() => { olvidarFeedback(); setRespondiendo(null); }} />;
  }
  if (pidiendo) {
    return <ObtenerFeedback evento={pidiendo} onVolver={() => setPidiendo(null)} />;
  }

  if (vista === 'perfil' && usuario) {
    return <Perfil usuario={usuario} fotoUrl={fotoUrl} onCambio={recargar} onVolver={() => setVista('principal')} onSalir={onSalir} />;
  }

  const contenido = {
    inicio: <MisEventos destacado={eventoDestacado} onIrAIntereses={() => setSeccion('intereses')} aviso={avisoCreado} nombre={usuario?.nombre} onEditar={(id) => { setEditandoId(id); setSeccion('crear'); }} onFeedback={setPidiendo} />,
    crear: <CrearEvento key={`${versionCrear}-${editandoId ?? 'nuevo'}`} editarId={editandoId} pais={usuario?.pais} nombre={usuario?.nombre} onVerEventos={(aviso) => { setEditandoId(null); setAvisoCreado(aviso ?? null); setSeccion('inicio'); }} onOtro={() => setVersionCrear((v) => v + 1)} />,
    circulo: <MiCirculo nombre={usuario?.nombre} version={versionCirculo} />,
    intereses: <MisIntereses />,
  }[seccion];

  const titulo = { inicio: 'Mis eventos', crear: editandoId ? 'Editar evento' : 'Crear evento', circulo: 'Mi círculo', intereses: 'Mis intereses' }[seccion];
  const nombre = cargando ? ' ' : `${usuario?.nombre ?? ''} ${usuario?.apellido ?? ''}`.trim();

  if (grande) {
    return (
      <SafeAreaView style={{ flex: 1, backgroundColor: C.bg }} edges={['top']}>
        <View style={{ backgroundColor: C.white, borderBottomWidth: 1, borderBottomColor: C.line, paddingHorizontal: 32 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 68, width: '100%', maxWidth: 1100, alignSelf: 'center' }}>
            <Pressable onPress={() => setSeccion('inicio')} accessibilityRole="button" accessibilityLabel="Ir a Mis eventos">
              <View style={{ marginRight: 24 }}><Marca /></View>
            </Pressable>
            <NavWeb icono="calendario" texto="Mis eventos" activa={seccion === 'inicio'} onPress={() => setSeccion('inicio')} />
            <NavWeb icono="mas" texto="Crear evento" activa={seccion === 'crear'} onPress={irACrear} />
            <NavWeb icono="gente" texto="Mi círculo" activa={seccion === 'circulo'} onPress={() => setSeccion('circulo')} />
            <NavWeb icono="estrella" texto="Mis intereses" activa={seccion === 'intereses'} onPress={() => setSeccion('intereses')} />
            <View style={{ flex: 1 }} />
            <Pressable onPress={() => setVista('perfil')} disabled={!usuario} accessibilityRole="button" accessibilityLabel="Ir a mi perfil" style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 48 }}>
              <Text numberOfLines={1} style={{ fontSize: 16, fontWeight: '600', color: C.ink }}>{nombre}</Text>
              <Avatar url={fotoUrl} nombre={usuario?.nombre} apellido={usuario?.apellido} tam={44} />
            </Pressable>
          </View>
        </View>
        <ScrollView contentContainerStyle={{ padding: 32, alignItems: 'center', flexGrow: 1 }}>
          <View style={{ width: '100%', maxWidth: 1100, gap: 16, flex: 1 }}>
            <View style={{ flexDirection: 'row', alignItems: 'baseline', justifyContent: 'space-between', gap: 12, flexWrap: 'wrap' }}>
              <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 28, fontWeight: '700', color: C.ink }}>{titulo}</Text>
              <Text style={{ fontSize: 15, color: C.muted }}>Hola, {usuario?.nombre ?? ''}</Text>
            </View>
            {banner}
            {contenido}
          </View>
        </ScrollView>
      </SafeAreaView>
    );
  }

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: C.bg }} edges={['top']}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 22, paddingTop: 12, paddingBottom: 8 }}>
        <Pressable onPress={() => setVista('perfil')} disabled={!usuario} accessibilityRole="button" accessibilityLabel="Ir a mi perfil" hitSlop={8}>
          <Avatar url={fotoUrl} nombre={usuario?.nombre} apellido={usuario?.apellido} tam={48} />
        </Pressable>
        <View style={{ flex: 1 }}>
          <Text style={{ fontSize: 14, color: C.muted }}>Hola,</Text>
          <Text numberOfLines={1} style={{ fontFamily: FUENTE.titulo, fontSize: 22, fontWeight: '700', color: C.ink }}>{cargando ? ' ' : `${usuario?.nombre ?? ''} ${usuario?.apellido ?? ''}`.trim()}</Text>
        </View>
      </View>
      <View style={{ flex: 1, paddingHorizontal: 22, paddingTop: 8, paddingBottom: 12 }}>
        <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 20, fontWeight: '700', color: C.ink, marginBottom: 8 }}>
          {{ inicio: 'Mis eventos', crear: editandoId ? 'Editar evento' : 'Crear evento', circulo: 'Mi círculo', intereses: 'Mis intereses' }[seccion]}
        </Text>
        <ScrollView contentContainerStyle={{ gap: 12 }}>{banner}{contenido}</ScrollView>
      </View>
      <SafeAreaView edges={['bottom']} style={{ backgroundColor: C.white, borderTopWidth: 1.5, borderTopColor: C.line }}>
        <View accessibilityRole="tablist" style={{ flexDirection: 'row', alignItems: 'flex-end', paddingHorizontal: 6 }}>
          <Pestana icono="calendario" texto="Eventos" activa={seccion === 'inicio'} onPress={() => setSeccion('inicio')} />
          <Pestana icono="mas" texto="Crear" activa={seccion === 'crear'} onPress={irACrear} />
          <Pestana icono="gente" texto="Mi círculo" activa={seccion === 'circulo'} onPress={() => setSeccion('circulo')} />
          <Pestana icono="estrella" texto="Intereses" activa={seccion === 'intereses'} onPress={() => setSeccion('intereses')} />
        </View>
      </SafeAreaView>
    </SafeAreaView>
  );
}
