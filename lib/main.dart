import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'connection_screen.dart';
import 'drone_controller.dart';
import 'theme.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Este é o PONTO DE PARTIDA do app: é o primeiro código que roda quando o
// app é aberto. A função main() faz três coisas, em ordem:
//   1. Prepara o Flutter para funcionar (ensureInitialized).
//   2. Trava a orientação da tela em "paisagem" (landscape, horizontal),
//      que é como o drone vai ser operado nesta apresentação.
//   3. Manda o Flutter "desenhar" o app na tela, começando pelo widget
//      DroneApp.
//
// "Widget" é a palavra do Flutter para "pedaço de interface": pode ser
// algo simples (um texto, um botão) ou algo grande (uma tela inteira).
// Tudo que aparece na tela é montado combinando widgets, uns dentro dos
// outros, como peças de Lego.
// ============================================================================

void main() {
  // Toda vez que um app Flutter começa, é preciso "ligar" a conexão entre
  // o código Dart e o motor gráfico nativo do celular. Essa linha faz isso.
  WidgetsFlutterBinding.ensureInitialized();

  // setPreferredOrientations diz ao sistema (Android/iOS/Windows) que este
  // app só deve ser mostrado na horizontal (landscape), virado tanto para
  // um lado quanto para o outro. ".then(...)" significa "quando essa
  // tarefa terminar, faça o que está dentro do bloco a seguir" — aqui,
  // ligar o modo "imersivo" (esconde as barras do sistema) e, só então,
  // de fato iniciar o app com runApp.
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeRight,
    DeviceOrientation.landscapeLeft,
  ]).then((_) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // runApp é a função que efetivamente "liga a tela": a partir daqui, o
    // Flutter assume o controle e começa a desenhar o widget DroneApp.
    // Criamos aqui o DroneController (o "cérebro" do app — veja
    // drone_controller.dart) e entregamos ele para o DroneApp, que por sua
    // vez vai repassá-lo para todas as telas que precisarem dele.
    runApp(DroneApp(drone: DroneController()));
  });
}

/// DroneApp é o widget "raiz" (o mais de fora de todos) do aplicativo.
/// Ele é "Stateless" (sem estado próprio) porque só serve para configurar
/// coisas gerais do app (título, tema visual, qual tela abrir primeiro) —
/// ele mesmo não guarda nenhuma informação que mude com o tempo.
class DroneApp extends StatelessWidget {
  final DroneController drone;
  const DroneApp({super.key, required this.drone});

  /// Todo widget tem um método build, que descreve "como ele se parece".
  /// O Flutter chama esse método sempre que precisa (re)desenhar o widget.
  @override
  Widget build(BuildContext context) {
    // MaterialApp é um widget pronto do Flutter que já traz, de fábrica,
    // um monte de comportamento esperado de um app (navegação entre
    // telas, tema visual, etc.) — é como a "moldura" de todo o app.
    return MaterialApp(
      title: 'F.A.R.M Drone',
      // Esconde a faixa vermelha de "DEBUG" que o Flutter mostra por
      // padrão durante o desenvolvimento.
      debugShowCheckedModeBanner: false,
      // Define as cores/estilos visuais usados em todo o app (veja
      // theme.dart).
      theme: farmTheme(),
      // "home" é a PRIMEIRA tela mostrada ao abrir o app: a tela de
      // conexão (veja connection_screen.dart), que recebe o mesmo
      // DroneController criado em main().
      home: ConnectionScreen(drone: drone),
    );
  }
}
