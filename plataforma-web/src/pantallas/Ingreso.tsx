import React, { useState } from 'react';
import { View } from 'react-native';
import { supabase } from '../supabase';
import { AYUDA_CELULAR, PAISES, Pais, aE164 } from '../datos';
import { Aviso, Boton, Campo, Pantalla, Selector, Subtitulo, Titulo, textoError } from '../ui';

export default function Ingreso({ onCrearCuenta, onListo, inicial, invitacion }: {
  onCrearCuenta: () => void; onListo: () => void;
  /** país y celular ya escritos en la pantalla anterior */
  inicial?: { pais: Pais; celular: string } | null;
  /** texto de la invitación que se va a aplicar al ingresar */
  invitacion?: string | null;
}) {
  const [pais, setPais] = useState<Pais>(inicial?.pais ?? 'AR');
  const [celular, setCelular] = useState(inicial?.celular ?? '');
  const [clave, setClave] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);
  const prefijo = PAISES.find((p) => p.clave === pais)!.prefijo;

  async function entrar() {
    setError(null);
    const tel = aE164(pais, celular);
    if (!tel) return setError('Revisá el celular. ' + AYUDA_CELULAR[pais]);
    if (!clave) return setError('Escribí tu contraseña.');
    setCargando(true);
    const { error: e } = await supabase.auth.signInWithPassword({ phone: tel, password: clave });
    setCargando(false);
    if (e) setError(/Invalid login/i.test(e.message) ? 'El celular o la contraseña no coinciden.' : textoError(e));
    else onListo();
  }

  return (
    <Pantalla pie={<View style={{ gap: 6 }}><Boton texto="Ingresar" onPress={entrar} cargando={cargando} /><Boton texto="Crear cuenta nueva" secundario onPress={onCrearCuenta} /></View>}>
      <Titulo>Ingresá a tu cuenta</Titulo>
      {invitacion ? <Aviso tipo="info" texto={invitacion} /> : null}
      <Subtitulo>Usá tu celular y tu contraseña.</Subtitulo>
      <Selector etiqueta="País" valor={pais} opciones={PAISES.map((p) => ({ clave: p.clave, texto: p.texto }))} onChange={(v) => setPais(v as Pais)} placeholder="Elegí tu país" />
      <View style={{ flexDirection: 'row' }}>
        <Campo etiqueta="Celular" prefijo={prefijo} value={celular} onChangeText={setCelular} keyboardType="phone-pad" placeholder="11 2345 6789" ayuda={AYUDA_CELULAR[pais]} />
      </View>
      <View style={{ flexDirection: 'row' }}>
        <Campo etiqueta="Contraseña" value={clave} onChangeText={setClave} secureTextEntry autoCapitalize="none" autoCorrect={false} />
      </View>
      {error ? <Aviso texto={error} /> : null}
    </Pantalla>
  );
}
