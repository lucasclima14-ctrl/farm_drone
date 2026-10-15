import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Pense neste arquivo como o "cérebro" do app: ele não desenha nada na tela
// (quem faz isso são connection_screen.dart, flight_screen.dart e
// settings_screen.dart), mas guarda TODAS as informações importantes:
//   - Se o celular está conectado ao drone ou não.
//   - O que os joysticks estão mandando (acelerador, direção, inclinação).
//   - A "telemetria" do drone: bateria, altura, velocidade, motores, etc.
//   - O endereço (IP) e a porta de rede onde o drone (ESP32) está esperando.
//
// Enquanto o ESP32 (o microcontrolador que vai dentro do drone de verdade)
// ainda não existe fisicamente, esta classe FINGE que o drone está voando
// (isso é o "modo simulação" — veja a função _simulate no final do arquivo).
// Assim dá para apresentar o app funcionando mesmo sem o hardware pronto.
// ============================================================================

/// Os três "estados" possíveis da ligação com o drone.
/// Pense nisso como um semáforo: vermelho (off), amarelo (connecting),
/// verde (connected).
enum LinkState { off, connecting, connected }

/// Função auxiliar: "prende" um número dentro de um intervalo.
/// Exemplo: _clamp(1.5, 0, 1) devolve 1 (porque 1.5 é maior que o máximo 1).
/// Isso evita, por exemplo, que o acelerador passe de 100% ou fique negativo.
double _clamp(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

/// DroneController é uma "classe": um molde que agrupa dados (as variáveis
/// abaixo) e as ações que podem ser feitas com esses dados (as funções).
///
/// Ela estende (= "herda de") ChangeNotifier, uma ferramenta pronta do
/// Flutter que serve para avisar a tela: "ei, alguma coisa mudou aqui,
/// pode se redesenhar!". Isso é feito chamando notifyListeners() sempre que
/// um dado importante muda. As telas "escutam" esses avisos com o widget
/// ListenableBuilder (você vai ver isso em connection_screen.dart e
/// flight_screen.dart).
class DroneController extends ChangeNotifier {
  // -------------------- Configuração de rede (editável) --------------------
  // Antes esses valores eram fixos (constantes) e não podiam ser alterados
  // em tempo de execução. Agora são apenas variáveis normais, para que a
  // tela de Configurações (settings_screen.dart) possa trocar o IP e a
  // porta do drone sem precisar recompilar o app.
  //
  // IP = o "endereço" do drone na rede Wi-Fi (como o endereço de uma casa).
  // Porta = um "número de apartamento" dentro desse endereço: o mesmo
  // computador/dispositivo pode ter várias portas abertas para coisas
  // diferentes, então IP + porta identificam exatamente para onde mandar
  // os dados.
  String droneIp = '192.168.4.1';
  int dronePort = 4210;

  /// Intervalo entre o envio de cada pacote de comando, em milissegundos.
  /// 50 ms = 20 pacotes por segundo (1000 ms / 50 ms = 20). Quanto menor o
  /// número, mais "em tempo real" o controle fica, mas mais tráfego de rede
  /// é gerado.
  Duration sendInterval = const Duration(milliseconds: 50);

  /// Troca o IP e a porta do drone. Só é permitido fazer isso quando o app
  /// está desconectado (link == off), porque mudar o destino no meio de uma
  /// conexão ativa não faria sentido — por isso a função simplesmente não
  /// faz nada (return) se já estiver conectando ou conectado.
  void updateConnectionSettings({required String ip, required int port}) {
    if (link != LinkState.off) return;
    droneIp = ip;
    dronePort = port;
    notifyListeners(); // avisa a tela para redesenhar com os novos valores
  }

  /// Troca o intervalo de envio de pacotes (em milissegundos).
  /// Também só pode ser alterado quando desconectado, pelo mesmo motivo.
  void updateSendIntervalMs(int ms) {
    if (link != LinkState.off) return;
    sendInterval = Duration(milliseconds: ms);
    notifyListeners();
  }

  /// true = "modo simulação": o app NÃO tenta abrir uma conexão de rede de
  /// verdade, apenas finge que o drone está respondendo (dados inventados
  /// pela função _simulate). Útil para testar e apresentar o app sem o
  /// drone físico ligado.
  bool simulation = true;

  /// Estado atual da ligação (veja o enum LinkState acima).
  LinkState link = LinkState.off;

  /// Mensagem de erro para mostrar na tela, caso algo dê errado ao
  /// conectar. Fica "null" (vazio/nenhum) quando não há erro.
  String? error;

  // ---- Comandos (o que os joysticks da tela de voo estão mandando) ----
  // Esses números vão de -1 a 1 (ou 0 a 1), representando "quanto" de cada
  // comando está sendo pedido. O drone real vai interpretar esses números
  // para mover os motores.
  double throttle = 0; // acelerador: 0 (parado) a 1 (potência máxima)
  double yaw = 0, pitch = 0, roll = 0; // giro, inclinação frente/trás, lado-a-lado: -1..1
  bool cargoRelease = false; // true = comando para soltar a carga

  // ---- Telemetria (informações que "voltariam" do drone de verdade) ----
  double battery = 100; // porcentagem da bateria
  double altitude = 0; // altura em metros
  double speed = 0; // velocidade em metros por segundo
  List<double> motors = [0, 0, 0, 0]; // potência de cada um dos 4 motores (0..1)
  double imuPitch = 0, imuRoll = 0, imuYaw = 0; // ângulos do drone, em graus
  double accX = 0, accY = 0, accZ = 1; // aceleração nos 3 eixos, em "g" (gravidades)
  int packetsSent = 0; // contador de quantos pacotes já foram enviados

  // Variáveis "privadas" (o underscore _ na frente é a convenção do Dart
  // para dizer "isso é só uso interno desta classe, não é para ser acessado
  // de fora"). Guardam o soquete de rede, o timer que dispara a cada
  // "sendInterval", e uma semente para gerar números pseudoaleatórios.
  RawDatagramSocket? _socket;
  Timer? _timer;
  int _noiseSeed = 1;

  /// "Getter": funciona como uma variável só de leitura, calculada na hora.
  /// connected vira true quando link é exatamente LinkState.connected.
  bool get connected => link == LinkState.connected;

  /// Chamado pelo joystick esquerdo (veja flight_screen.dart / widgets.dart).
  /// x controla o giro (yaw) e y controla o acelerador (throttle).
  /// O joystick manda y entre -1 e 1; aqui convertemos para 0..1 porque o
  /// acelerador não tem sentido "negativo".
  void setLeftStick(double x, double y) {
    yaw = x;
    throttle = (y + 1) / 2;
  }

  /// Chamado pelo joystick direito: x controla a inclinação lateral (roll)
  /// e y controla a inclinação frente/trás (pitch).
  void setRightStick(double x, double y) {
    roll = x;
    pitch = y;
  }

  /// Alterna (liga/desliga) o comando de liberar a carga, e avisa a tela.
  void toggleCargo() {
    cargoRelease = !cargoRelease;
    notifyListeners();
  }

  /// Liga/desliga o "modo simulação". Só pode mudar quando a conexão está
  /// desligada (não dá para trocar de modo no meio do voo).
  void setSimulation(bool value) {
    if (link != LinkState.off) return;
    simulation = value;
    notifyListeners();
  }

  /// Tenta conectar ao drone. Essa função é "assíncrona" (a palavra `async`
  /// e o `await` abaixo): isso significa que ela pode "esperar" por tarefas
  /// demoradas (como abrir uma conexão de rede) sem travar o resto do app
  /// enquanto espera.
  Future<void> connect() async {
    if (link != LinkState.off) return; // já conectando/conectado: não faz nada
    error = null;
    link = LinkState.connecting;
    notifyListeners(); // a tela mostra "CONECTANDO..." imediatamente

    try {
      if (simulation) {
        // Sem hardware: só espera um tempinho para parecer uma conexão real.
        await Future.delayed(const Duration(milliseconds: 900));
      } else {
        // Com hardware: abre de fato um "soquete" UDP (uma porta de rede
        // para enviar/receber pacotes) e passa a escutar respostas.
        _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        _socket!.listen(_onSocketEvent);
      }
      _resetState();
      link = LinkState.connected;
      // Timer.periodic dispara a função _tick() repetidamente, a cada
      // "sendInterval" (por padrão, a cada 50 ms = 20 vezes por segundo).
      _timer = Timer.periodic(sendInterval, (_) => _tick());
    } catch (e) {
      // "catch" captura qualquer erro que tenha acontecido no bloco "try"
      // acima (por exemplo, falha ao abrir a rede) e evita que o app quebre.
      error = 'Nao foi possivel abrir a conexao: $e';
      _socket?.close();
      _socket = null;
      link = LinkState.off;
    }
    notifyListeners();
  }

  /// Desfaz a conexão: para o timer, fecha o soquete de rede e zera os
  /// valores de telemetria.
  void disconnect() {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
    link = LinkState.off;
    _resetState();
    notifyListeners();
  }

  /// Volta todos os valores de comando/telemetria para o "zero inicial".
  void _resetState() {
    throttle = 0;
    yaw = pitch = roll = 0;
    cargoRelease = false;
    battery = 100;
    altitude = 0;
    speed = 0;
    motors = [0, 0, 0, 0];
    imuPitch = imuRoll = imuYaw = 0;
    accX = accY = 0;
    accZ = 1;
    packetsSent = 0;
  }

  // ---------------------------- Rede (parte de verdade) ----------------------------

  /// Monta o "pacote" de 7 bytes que será enviado para o drone a cada ciclo.
  /// Isso é um formato provisório, combinado com quem for programar o
  /// firmware do ESP32 (o "cérebro" físico dentro do drone):
  ///   byte[0] = 0xFA  -> um "cabeçalho" fixo, para o ESP32 reconhecer que
  ///                       aquele pacote é mesmo do app (e não lixo de rede).
  ///   byte[1] = throttle, de 0 a 100 (porcentagem do acelerador)
  ///   byte[2] = yaw,   de -100 a 100
  ///   byte[3] = pitch, de -100 a 100
  ///   byte[4] = roll,  de -100 a 100
  ///   byte[5] = "flags" (sinalizadores): o bit 0 = 1 significa "libere a carga"
  ///   byte[6] = um "checksum" simples (XOR de todos os bytes anteriores),
  ///             usado pelo ESP32 para verificar se o pacote não chegou
  ///             corrompido pelo caminho.
  Uint8List _buildPacket() {
    // Converte um número -1..1 para um inteiro -100..100 (cabe em 1 byte).
    int s(double v) => (_clamp(v, -1, 1) * 100).round() & 0xFF;
    final b = Uint8List(7); // um "array" de 7 números de 0 a 255 (1 byte cada)
    b[0] = 0xFA;
    b[1] = (_clamp(throttle, 0, 1) * 100).round();
    b[2] = s(yaw);
    b[3] = s(pitch);
    b[4] = s(roll);
    b[5] = cargoRelease ? 1 : 0;
    b[6] = b[1] ^ b[2] ^ b[3] ^ b[4] ^ b[5]; // XOR = checksum simples
    return b;
  }

  /// Chamado automaticamente sempre que chega algum dado pela rede (ou seja,
  /// quando o ESP32 responder algo). Por enquanto isso ainda não está
  /// implementado — é um "ponto de extensão" para o futuro.
  void _onSocketEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    final dg = _socket?.receive();
    if (dg == null) return;
    // TODO: quando o ESP32 devolver telemetria de verdade, decodificar
    // dg.data aqui e preencher battery, altitude, speed, motors, imu*, acc*.
  }

  /// Roda a cada "sendInterval" enquanto o app está conectado.
  /// dt = "delta time", o tempo (em segundos) que passou desde o último
  /// tick — usado nas contas de física da simulação mais abaixo.
  void _tick() {
    const dt = 0.05; // 50 ms em segundos
    if (!simulation) {
      try {
        // Envia de fato o pacote de comando pela rede, para o IP/porta
        // configurados.
        _socket?.send(_buildPacket(), InternetAddress(droneIp), dronePort);
      } catch (_) {
        // Se o drone não estiver na rede ainda, simplesmente ignora o erro
        // e tenta de novo no próximo ciclo (50 ms depois).
      }
    }
    packetsSent++;
    if (simulation) _simulate(dt);
    notifyListeners(); // avisa a tela para redesenhar com os novos valores
  }

  // ---------------------------- Simulação (modo "sem hardware") ----------------------------
  // Tudo a partir daqui NÃO é o drone de verdade: é só matemática simples
  // para fazer os números na tela (altura, velocidade, motores, etc.)
  // se comportarem de um jeito parecido com um drone real, só para fins
  // de demonstração.

  /// Gera um número "quase aleatório" entre -0.5 e 0.5, usado para dar um
  /// pequeno tremor realista aos sensores simulados.
  double _noise() {
    _noiseSeed = (_noiseSeed * 1103515245 + 12345) & 0x7fffffff;
    return (_noiseSeed % 1000) / 1000 - 0.5;
  }

  void _simulate(double dt) {
    final flying = throttle > 0.05 || altitude > 0.05;

    // Altitude: se o acelerador está acima de 50%, o drone "sobe"; abaixo
    // disso, desce. Nunca deixa a altitude ficar negativa.
    var climb = (throttle - 0.5) * 2;
    if (altitude <= 0 && climb < 0) climb = 0;
    altitude = _clamp(altitude + climb * 2.0 * dt, 0, 120);

    // Velocidade horizontal: quanto maior a inclinação (pitch/roll), mais
    // rápido o drone "andaria" para os lados.
    final mag = (pitch * pitch + roll * roll);
    final target = altitude > 0.2 ? (mag > 1 ? 1 : mag) * 9.0 : 0.0;
    speed += (target - speed) * _clamp(dt * 2, 0, 1);

    // Suaviza a mudança de ângulo do drone (para não "pular" de um valor
    // para o outro de repente, parecendo mais natural).
    final k = _clamp(dt * 4, 0, 1);
    imuPitch += (pitch * 25 - imuPitch) * k;
    imuRoll += (roll * 25 - imuRoll) * k;
    imuYaw = (imuYaw + yaw * 60 * dt) % 360;
    if (imuYaw < 0) imuYaw += 360;

    // Calcula a potência de cada um dos 4 motores (formato "X-quad": os
    // motores ficam em X, não em +). Cada motor reage um pouco diferente
    // à inclinação e ao giro para o drone conseguir se mover.
    if (flying) {
      final base = 0.35 + throttle * 0.55;
      motors = [
        _clamp(base - pitch * 0.12 + roll * 0.12 + yaw * 0.08, 0, 1),
        _clamp(base - pitch * 0.12 - roll * 0.12 - yaw * 0.08, 0, 1),
        _clamp(base + pitch * 0.12 + roll * 0.12 - yaw * 0.08, 0, 1),
        _clamp(base + pitch * 0.12 - roll * 0.12 + yaw * 0.08, 0, 1),
      ];
    } else {
      motors = [0, 0, 0, 0];
    }

    // Bateria: gasta mais rápido quanto mais potência os motores estão
    // usando.
    final avg = motors.reduce((a, b) => a + b) / 4;
    battery = _clamp(battery - dt * (0.01 + avg * 0.12), 0, 100);

    // "Acelerômetro" fingido: baseado nos ângulos atuais, mais um
    // tremorzinho (_noise) para parecer um sensor real.
    accX = imuRoll / 90 + _noise() * 0.02;
    accY = -imuPitch / 90 + _noise() * 0.02;
    accZ = 1 - (imuRoll.abs() + imuPitch.abs()) / 900 + _noise() * 0.02;
  }

  /// Chamado automaticamente pelo Flutter quando este controller deixa de
  /// ser usado. Importante para "limpar a casa": parar o timer e fechar a
  /// conexão de rede, evitando desperdício de recursos.
  @override
  void dispose() {
    _timer?.cancel();
    _socket?.close();
    super.dispose();
  }
}
