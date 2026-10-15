import 'package:flutter/material.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Aqui ficam definidas as CORES e os ESTILOS visuais usados em todo o app,
// num lugar só. A vantagem de centralizar isso aqui é simples: se um dia
// quiserem trocar, por exemplo, a cor de "alerta" do app inteiro, basta
// mudar em UM lugar (FarmColors.alert) em vez de procurar e trocar em cada
// tela separadamente.
// ============================================================================

/// Paleta de cores do app. Cada cor é um "Color(0xFF......)": o 0xFF no
/// início representa a opacidade total (sem transparência) e os 6
/// caracteres depois são o código da cor em hexadecimal (o mesmo formato
/// usado em CSS/design, ex: #19192E).
class FarmColors {
  static const background = Color(0xFF19192E); // fundo geral das telas
  static const panel = Color(0xFF041642); // fundo dos "cartões"/painéis
  static const active = Color(0xFF003E91); // cor dos botões principais

  static const accent = Color(0xFF4DA3FF); // cor de destaque (detalhes)
  static const text = Color(0xFFE6ECFA); // cor do texto normal
  static const textDim = Color(0xFF8A97B8); // cor do texto "apagado"/secundário
  static const border = Color(0xFF12296A); // cor das bordas dos painéis
  static const ok = Color(0xFF3DDC97); // verde: tudo certo / conectado
  static const warn = Color(0xFFFFB84D); // amarelo: atenção / conectando
  static const alert = Color(0xFFFF5C6C); // vermelho: erro / alerta
}

/// Monta o "ThemeData" (tema) que é passado para o MaterialApp em
/// main.dart. Isso configura, de uma vez só, o fundo das telas e as cores
/// principais usadas pelos componentes prontos do Flutter (botões,
/// switches, etc.).
ThemeData farmTheme() => ThemeData(
      useMaterial3: true, // usa a versão mais nova do design "Material" do Google
      brightness: Brightness.dark, // tema escuro
      scaffoldBackgroundColor: FarmColors.background,
      colorScheme: const ColorScheme.dark(
        primary: FarmColors.active,
        secondary: FarmColors.accent,
        surface: FarmColors.panel,
        error: FarmColors.alert,
      ),
    );

/// Estilo de texto usado para números (telemetria, porcentagens, etc.).
/// FontFeature.tabularFigures() faz os dígitos terem sempre a mesma
/// largura — assim os números não "tremem" visualmente quando mudam
/// rapidamente (por exemplo, a bateria contando de 100% a 99%, 98%...).
const numberStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
  fontWeight: FontWeight.w600,
);
