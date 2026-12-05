import React, { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, View } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import { useFonts } from 'expo-font';
import { ARCHIVOS_FUENTES } from './src/fuentes';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { claveSecreta, configurado, supabase } from './src/supabase';
import { pasoPendiente, Fase } from './src/pasos';
import { C } from './src/theme';
import { Aviso, Pantalla, Subtitulo, Titulo } from './src/ui';
import Ingreso from './src/pantallas/Ingreso';
import Cuenta from './src/pantallas/Cuenta';
import type { Pais } from './src/datos';
import Bienvenida from './src/pantallas/Bienvenida';
import Motivacion from './src/pantallas/Motivacion';
import Intereses from './src/pantallas/Intereses';
import Ambiente from './src/pantallas/Ambiente';
import EstiloSocial from './src/pantallas/EstiloSocial';
import Logistica from './src/pantallas/Logistica';
import Home from './src/pantallas/Home';
import { capturarCodigoDelLink, codigoGuardado, eventoGuardado, feedbackGuardado, nombreDeQuienInvita, procesarInvitacion, tituloDeEvento } from './src/invitacion';

// Si se abrió con un link de invitación (?inv=...), se guarda el código antes de que arranque la app.
capturarCodigoDelLink();

export default function App() {
  const [fuentesListas, errorFuentes] = useFonts(ARCHIVOS_FUENTES);
  const [fase, setFase] = useState<Fase>('cargando');
  const [quienInvita, setQuienInvita] = useState<string | null>(null);
  const [eventoInvitado, setEventoInvitado] = useState<string | null>(null);
  const [eventoDestacado, setEventoDestacado] = useState<string | null>(null);
  const [celularPrevio, setCelularPrevio] = useState<{ pais: Pais; celular: string } | null>(null);

  /**
   * Mira qué ya está guardado y devuelve el paso que corresponde.
   * Quien se registró desde el link de un evento (registro simplificado) entra directo a la app y
   * completa el resto cuando quiera; "completarRegistro" lo lleva a los pasos que le faltan.
   */
  const decidirPaso = useCallback(async (completarRegistro = false) => {
    const { data: u } = await supabase.from('usuarios').select('id,registro_simple').maybeSingle();
    if (!u) return setFase('cuenta-completar');
    const ev = await procesarInvitacion();
    if (ev) setEventoDestacado(ev);
    if ((u.registro_simple || feedbackGuardado()) && !completarRegistro) return setFase('home');
    setFase(await pasoPendiente());
  }, []);

  useEffect(() => {
    if (!configurado) return;
    supabase.auth.getSession().then(async ({ data }) => {
      if (!data.session) {
        // Quien llega por un link de invitación y no tiene sesión empieza por crear su cuenta.
        const cod = codigoGuardado();
        const ev = eventoGuardado();
        if (cod || ev) {
          if (cod) nombreDeQuienInvita(cod).then(setQuienInvita);
          if (ev) tituloDeEvento(ev).then(setEventoInvitado);
          return setFase('bienvenida');
        }
        return setFase('ingreso');
      }
      // Verifica con el servidor que la cuenta todavía existe (por ejemplo, si se borró desde Supabase).
      const { error } = await supabase.auth.getUser();
      if (error && [401, 403, 404].includes((error as { status?: number }).status ?? 0)) {
        await supabase.auth.signOut({ scope: 'local' });
        return setFase('ingreso');
      }
      decidirPaso();
    });
    const { data: sub } = supabase.auth.onAuthStateChange((evento) => {
      if (evento === 'SIGNED_OUT') { setQuienInvita(null); setEventoInvitado(null); setEventoDestacado(null); setFase('ingreso'); }
    });
    return () => sub.subscription.unsubscribe();
  }, [decidirPaso]);

  const salir = useCallback(async () => {
    await supabase.auth.signOut();
    setQuienInvita(null); setEventoInvitado(null); setEventoDestacado(null);
    setFase('ingreso');
  }, []);

  let contenido: React.ReactNode;
  if (!fuentesListas && !errorFuentes) {
    contenido = <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: C.bg }}><ActivityIndicator size="large" color={C.acc} /></View>;
  } else if (!configurado) {
    contenido = (
      <Pantalla>
        <Titulo>Falta configurar la app</Titulo>
        <Subtitulo>Creá el archivo .env en la carpeta del proyecto con la URL y la clave pública de tu Supabase (mirá el README) y volvé a abrir la app.</Subtitulo>
        {claveSecreta ? <Aviso texto="La clave que pusiste parece la SECRETA. Tiene que ser la pública (anon o publishable)." /> : null}
      </Pantalla>
    );
  } else {
    switch (fase) {
      case 'cargando':
        contenido = <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: C.bg }}><ActivityIndicator size="large" color={C.acc} /></View>;
        break;
      case 'bienvenida':
        contenido = <Bienvenida quienInvita={quienInvita} eventoInvitado={eventoInvitado} onTengoCuenta={() => setFase('ingreso')} onCrearCuenta={() => setFase('cuenta')} />;
        break;
      case 'ingreso':
        contenido = <Ingreso inicial={celularPrevio} invitacion={eventoInvitado ? `Ingresá y se te suma la invitación a "${eventoInvitado}".` : quienInvita ? `Ingresá y vas a poder aceptar la invitación de ${quienInvita}.` : null} onCrearCuenta={() => setFase('cuenta')} onListo={() => decidirPaso()} />;
        break;
      case 'cuenta':
      case 'cuenta-completar':
        contenido = <Cuenta completando={fase === 'cuenta-completar'} quienInvita={quienInvita} eventoInvitado={eventoInvitado} onListo={async () => {
          const porEvento = await procesarInvitacion();
          if (porEvento) setEventoDestacado(porEvento);
          // Quien llegó por el link de un evento hace solo la creación de cuenta: lo demás lo completa después.
          if (porEvento) await supabase.rpc('marcar_registro_simplificado');
          decidirPaso();
        }} onYaTengoCuenta={(c) => { setCelularPrevio(c ?? null); setFase('ingreso'); }} />;
        break;
      case 'motivacion':
        contenido = <Motivacion onListo={() => setFase('intereses')} onSalir={salir} />;
        break;
      case 'intereses':
        contenido = <Intereses onSalir={salir} onListo={() => setFase('ambiente')} onVolver={() => setFase('motivacion')} />;
        break;
      case 'ambiente':
        contenido = <Ambiente onSalir={salir} onListo={() => setFase('social')} onVolver={() => setFase('intereses')} />;
        break;
      case 'social':
        contenido = <EstiloSocial onSalir={salir} onListo={() => setFase('logistica')} onVolver={() => setFase('ambiente')} />;
        break;
      case 'logistica':
        contenido = <Logistica onSalir={salir} onListo={() => setFase('home')} onVolver={() => setFase('social')} />;
        break;
      case 'home':
        contenido = <Home eventoDestacado={eventoDestacado} onSalir={salir} onCompletarPerfil={() => decidirPaso(true)} />;
        break;
    }
  }

  return (
    <SafeAreaProvider>
      <StatusBar style="dark" />
      <View style={{ flex: 1, backgroundColor: C.bg }}>{contenido}</View>
    </SafeAreaProvider>
  );
}
