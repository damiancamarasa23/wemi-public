import React, { useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { AYUDA_CELULAR, PAISES, PROVINCIAS, RANGOS, Pais, aE164 } from '../datos';
import { Aviso, Boton, Campo, Casilla, Pantalla, Progreso, Selector, Subtitulo, Titulo, textoError } from '../ui';

type Props = {
  /** true si ya hay una sesión iniciada pero faltó cargar los datos de la persona */
  completando: boolean;
  onListo: () => void;
  onYaTengoCuenta: (celular?: { pais: Pais; celular: string }) => void;
  /** nombre de pila de quien mandó el link de invitación, si llegó por uno */
  quienInvita?: string | null;
  /** título del evento al que invitaron, si el link era de un evento */
  eventoInvitado?: string | null;
};

export default function Cuenta({ completando, onListo, onYaTengoCuenta, quienInvita, eventoInvitado }: Props) {
  const [nombre, setNombre] = useState('');
  const [apellido, setApellido] = useState('');
  const [pais, setPais] = useState<Pais>('AR');
  const [celular, setCelular] = useState('');
  const [clave, setClave] = useState('');
  const [provincia, setProvincia] = useState<string | null>(null);
  const [localidad, setLocalidad] = useState('');
  const [rango, setRango] = useState<string | null>(null);
  const [acepta, setAcepta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);
  const [yaExiste, setYaExiste] = useState(false);
  const prefijo = PAISES.find((p) => p.clave === pais)!.prefijo;

  /** Al salir del campo celular, avisa si ese número ya tiene cuenta. */
  async function revisarCelular() {
    const tel = aE164(pais, celular);
    if (completando || !tel) return setYaExiste(false);
    const { data } = await supabase.rpc('celular_registrado', { p_celular: tel });
    setYaExiste(data === true);
  }

  async function crear() {
    setError(null);
    const tel = aE164(pais, celular);
    if (!nombre.trim() || !apellido.trim()) return setError('Completá tu nombre y apellido.');
    if (!tel) return setError('Revisá el celular. ' + AYUDA_CELULAR[pais]);
    if (!completando && clave.length < 8) return setError('La contraseña tiene que tener al menos 8 caracteres.');
    if (!provincia) return setError('Elegí tu provincia.');
    if (!localidad.trim()) return setError('Escribí tu localidad.');
    if (!rango) return setError('Elegí tu rango de edad.');
    if (!acepta) return setError('Para continuar tenés que aceptar los términos.');

    setCargando(true);
    if (!completando) {
      const { data, error: e } = await supabase.auth.signUp({ phone: tel, password: clave });
      if (e) {
        setCargando(false);
        return setError(/already|registered/i.test(e.message) ? 'Ese celular ya tiene una cuenta. Tocá "Ya tengo cuenta" para ingresar.' : textoError(e));
      }
      if (!data.session) {
        setCargando(false);
        return setError('La cuenta se creó pero Supabase pide confirmar el celular. Hay que apagar "Enable phone confirmations".');
      }
    }
    const { error: e2 } = await supabase.rpc('crear_usuario', {
      p_nombre: nombre.trim(), p_apellido: apellido.trim(), p_celular: tel, p_rango_etario: rango,
      p_pais: pais, p_provincia: provincia, p_localidad: localidad.trim(), p_acepta: acepta,
    });
    setCargando(false);
    if (e2) {
      if (/usuarios_id_fkey|foreign key/i.test(e2.message)) {
        // La sesión guardada es de una cuenta que ya no existe: se cierra y se vuelve al ingreso.
        await supabase.auth.signOut({ scope: 'local' });
        return;
      }
      return setError(textoError(e2));
    }
    onListo();
  }

  return (
    <Pantalla ancho="medio" pie={<View style={{ gap: 6 }}><Boton texto="Crear cuenta" onPress={crear} cargando={cargando} />{!completando ? <Boton texto="Ya tengo cuenta" secundario onPress={() => onYaTengoCuenta()} /> : null}</View>}>
      {eventoInvitado ? null : <Progreso n={1} />}
      <Titulo>Creá tu cuenta</Titulo>
      {quienInvita || eventoInvitado ? (
        <Aviso tipo="info" texto={
          eventoInvitado
            ? `${quienInvita ? `${quienInvita} te invitó` : 'Te invitaron'} a "${eventoInvitado}". Creá tu cuenta y ya podés confirmar si vas. El resto de tu perfil lo completás después.`
            : `${quienInvita} te invitó a Wemi. Creá tu cuenta y, cuando termines, vas a poder elegir si sumarte a su círculo.`
        } />
      ) : null}
      <Subtitulo>Usá tu celular para ingresar.</Subtitulo>
      <View style={{ flexDirection: 'row', gap: 10 }}>
        <Campo etiqueta="Nombre" value={nombre} onChangeText={setNombre} autoCapitalize="words" textContentType="givenName" />
        <Campo etiqueta="Apellido" value={apellido} onChangeText={setApellido} autoCapitalize="words" textContentType="familyName" />
      </View>
      <Selector etiqueta="País" valor={pais} opciones={PAISES.map((p) => ({ clave: p.clave, texto: p.texto }))} onChange={(v) => { setPais(v as Pais); setProvincia(null); }} placeholder="Elegí tu país" />
      <View style={{ flexDirection: 'row' }}>
        <Campo etiqueta="Celular" prefijo={prefijo} value={celular} onChangeText={(v) => { setCelular(v); setYaExiste(false); }} onBlur={revisarCelular} keyboardType="phone-pad" placeholder={pais === 'AR' ? '11 2345 6789' : '612 345 678'} ayuda={AYUDA_CELULAR[pais]} />
      </View>
      {yaExiste ? (
        <View style={{ gap: 8 }}>
          <Aviso tipo="info" texto="Este celular ya tiene cuenta en Wemi. Ingresá con tu contraseña en lugar de crear otra." />
          <Boton texto="Ingresar con este celular" onPress={() => onYaTengoCuenta({ pais, celular })} />
        </View>
      ) : null}
      {!completando ? (
        <View style={{ flexDirection: 'row' }}>
          <Campo etiqueta="Contraseña" value={clave} onChangeText={setClave} secureTextEntry autoCapitalize="none" autoCorrect={false} placeholder="Mínimo 8 caracteres" />
        </View>
      ) : null}
      <Selector etiqueta="Provincia" valor={provincia} opciones={PROVINCIAS[pais].map((p) => ({ clave: p, texto: p }))} onChange={setProvincia} placeholder="Elegí tu provincia" />
      <View style={{ flexDirection: 'row' }}>
        <Campo etiqueta="Localidad" value={localidad} onChangeText={setLocalidad} autoCapitalize="words" placeholder="Tu ciudad o barrio" />
      </View>
      <Selector etiqueta="Rango de edad" valor={rango} opciones={RANGOS} onChange={setRango} placeholder="Elegí tu rango" />
      <Casilla marcada={acepta} onCambio={setAcepta} texto="Acepto los términos y que se usen mis respuestas en el piloto. No se comparten con otras personas." />
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
