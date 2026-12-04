import { StyleSheet, Text, TextInput } from 'react-native';
import { AtkinsonHyperlegibleNext_400Regular } from '@expo-google-fonts/atkinson-hyperlegible-next/400Regular';
import { AtkinsonHyperlegibleNext_600SemiBold } from '@expo-google-fonts/atkinson-hyperlegible-next/600SemiBold';
import { AtkinsonHyperlegibleNext_700Bold } from '@expo-google-fonts/atkinson-hyperlegible-next/700Bold';
import { BricolageGrotesque_700Bold } from '@expo-google-fonts/bricolage-grotesque/700Bold';

/** Archivos que se cargan al abrir la app. Texto: Atkinson Hyperlegible Next. Títulos: Bricolage Grotesque. */
export const ARCHIVOS_FUENTES = {
  Atkinson_400: AtkinsonHyperlegibleNext_400Regular,
  Atkinson_600: AtkinsonHyperlegibleNext_600SemiBold,
  Atkinson_700: AtkinsonHyperlegibleNext_700Bold,
  Bricolage_700: BricolageGrotesque_700Bold,
};

const RESPALDO = 'system-ui, sans-serif';

function familiaPorPeso(peso: unknown): string {
  const n = peso === 'bold' ? 700 : Number(peso ?? 400);
  if (n >= 700) return `Atkinson_700, ${RESPALDO}`;
  if (n >= 600) return `Atkinson_600, ${RESPALDO}`;
  return `Atkinson_400, ${RESPALDO}`;
}

/**
 * Hace que todo Text y TextInput use la tipografía de Wemi sin tocar cada pantalla:
 * elige el archivo según el peso (400, 600 o 700) y, si un estilo ya trae su propia familia (los títulos), la respeta.
 * Cada archivo trae un solo peso, así que se anula el negrita simulado del navegador.
 */
export function aplicarFuentes() {
  for (const Comp of [Text, TextInput] as unknown as { render: (props: { style?: unknown }, ref: unknown) => unknown }[]) {
    const original = Comp.render;
    if (!original || (Comp as { __wemi?: boolean }).__wemi) continue;
    (Comp as { __wemi?: boolean }).__wemi = true;
    Comp.render = function (props, ref) {
      const plano = (StyleSheet.flatten(props.style as never) ?? {}) as { fontFamily?: string; fontWeight?: unknown };
      const familia = plano.fontFamily ?? familiaPorPeso(plano.fontWeight);
      return original.call(this, { ...props, style: [props.style, { fontFamily: familia, fontWeight: 'normal' }] }, ref);
    };
  }
}
