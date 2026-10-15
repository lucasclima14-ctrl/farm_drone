import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'drone_controller.dart';
import 'theme.dart';
import 'widgets.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Esta é a tela de "painel de voo", mostrada depois que o usuário conecta
// ao drone (vinda de connection_screen.dart). O app roda na horizontal
// (paisagem):
//   - Uma barra no topo (_TopBar) com botão de desconectar, status e os
//     números de bateria/altura/velocidade.
//   - No meio, uma linha com: o joystick esquerdo encostado na borda
//     esquerda, os painéis de Motores e IMU no centro, e o joystick
//     direito encostado na borda direita — como um controle remoto de
//     verdade, com os polegares alcançando os dois cantos enquanto as
//     mãos seguram o aparelho pelas bordas. Os dois voltam sozinhos para
//     o centro assim que o dedo é solto.
//   - Embaixo de tudo, o botão de liberar carga, ocupando a largura toda.
//
// Assim como a tela de conexão, esta tela também é "Stateless": ela não
// guarda nenhuma informação própria, só MOSTRA o que está dentro do
// DroneController (que é quem realmente guarda e atualiza os dados — veja
// drone_controller.dart).
// ============================================================================

class FlightScreen extends StatelessWidget {
  final DroneController drone;
  const FlightScreen({super.key, required this.drone});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        // Essa tela inteira está "dentro" de um ListenableBuilder, ou
        // seja: toda vez que o DroneController muda (a cada 50 ms, por
        // exemplo, quando a simulação atualiza a telemetria), tudo aqui é
        // redesenhado automaticamente com os valores mais recentes.
        child: ListenableBuilder(
          listenable: drone,
          builder: (context, _) => Column(children: [
            _TopBar(drone: drone),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                // LayoutBuilder mede o espaço disponível (c.maxHeight) para
                // calcular um tamanho de joystick que caiba bem tanto em
                // telas pequenas quanto em telas maiores.
                child: LayoutBuilder(builder: (context, c) {
                  final stick = (c.maxHeight * 0.85).clamp(140.0, 230.0);
                  return Column(children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Joystick esquerdo, encostado na borda.
                          _StickColumn(
                            size: stick,
                            caption: 'Altitude / giro',
                            child: Joystick(
                              key: const ValueKey('left'),
                              size: stick,
                              // springY: true faz este joystick também
                              // voltar sozinho para o centro quando o dedo
                              // é solto (antes ele ficava "travado" onde
                              // soltasse, como um acelerador de verdade).
                              springY: true,
                              initialY: 0,
                              onChanged: drone.setLeftStick,
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Telemetria no meio: motores de um lado,
                          // horizonte do outro.
                          Expanded(child: _MotorsPanel(drone: drone)),
                          const SizedBox(width: 10),
                          Expanded(child: _ImuPanel(drone: drone)),
                          const SizedBox(width: 16),
                          // Joystick direito, encostado na borda.
                          _StickColumn(
                            size: stick,
                            caption: 'Inclinacao',
                            child: Joystick(
                              key: const ValueKey('right'),
                              size: stick,
                              // Este já voltava para o centro por padrão
                              // (springY é true por padrão em Joystick).
                              onChanged: drone.setRightStick,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          // O botão muda de cor (fica amarelo de "atenção")
                          // quando a carga já foi liberada, para dar um
                          // feedback visual claro.
                          backgroundColor: drone.cargoRelease
                              ? FarmColors.warn
                              : FarmColors.active,
                          foregroundColor: drone.cargoRelease
                              ? FarmColors.background
                              : FarmColors.text,
                        ),
                        onPressed: drone.toggleCargo,
                        icon: Icon(drone.cargoRelease
                            ? Icons.lock_open
                            : Icons.inventory_2),
                        label: Text(drone.cargoRelease
                            ? 'CARGA LIBERADA'
                            : 'LIBERAR CARGA'),
                      ),
                    ),
                  ]);
                }),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Barra superior da tela de voo: botão de desconectar + nome do app +
/// status + números de bateria/altura/velocidade.
class _TopBar extends StatelessWidget {
  final DroneController drone;
  const _TopBar({required this.drone});

  @override
  Widget build(BuildContext context) {
    final lowBattery = drone.battery < 20;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(children: [
        IconButton(
          tooltip: 'Desconectar',
          icon: const Icon(Icons.power_settings_new, color: FarmColors.alert),
          onPressed: () {
            drone.disconnect();
            // Volta para a tela anterior (a tela de conexão).
            Navigator.of(context).pop();
          },
        ),
        const Text('F.A.R.M | DRONE-01',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
        const SizedBox(width: 12),
        StatusPill(
          label: drone.simulation ? 'SIMULACAO' : 'CONECTADO',
          color: drone.simulation ? FarmColors.warn : FarmColors.ok,
        ),
        // Spacer "empurra" os widgets seguintes para a direita, ocupando
        // todo o espaço vazio entre eles e o que vem antes.
        const Spacer(),
        StatTile(
          icon: lowBattery ? Icons.battery_alert : Icons.battery_full,
          value: drone.battery.toStringAsFixed(0),
          unit: '%',
          color: lowBattery ? FarmColors.alert : FarmColors.ok,
        ),
        StatTile(
            icon: Icons.height,
            value: drone.altitude.toStringAsFixed(1),
            unit: 'm'),
        StatTile(
            icon: Icons.speed,
            value: drone.speed.toStringAsFixed(1),
            unit: 'm/s'),
      ]),
    );
  }
}

/// Agrupa um joystick com a legenda (texto) embaixo dele, para não
/// repetir esse "empilhamento" nos dois lados da tela.
class _StickColumn extends StatelessWidget {
  final double size;
  final String caption;
  final Widget child;
  const _StickColumn(
      {required this.size, required this.caption, required this.child});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          child,
          const SizedBox(height: 6),
          Text(caption,
              style:
                  const TextStyle(color: FarmColors.textDim, fontSize: 11)),
        ],
      );
}

/// Mostra a potência de cada um dos 4 motores (M1 a M4) como uma barra de
/// progresso + porcentagem, dentro de um Panel com título "Motores".
class _MotorsPanel extends StatelessWidget {
  final DroneController drone;
  const _MotorsPanel({required this.drone});

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Motores',
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Um "for" dentro de uma lista de widgets: monta uma linha para
          // cada motor (M1, M2, M3, M4), lendo drone.motors[i].
          for (var i = 0; i < 4; i++)
            Row(children: [
              Text('M${i + 1}',
                  style: const TextStyle(
                      color: FarmColors.textDim, fontSize: 12)),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: drone.motors[i], // 0..1 -> enche a barra de 0% a 100%
                    minHeight: 8,
                    backgroundColor: FarmColors.background,
                    color: FarmColors.accent,
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text('${(drone.motors[i] * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: numberStyle.copyWith(fontSize: 12)),
              ),
            ]),
        ],
      ),
    );
  }
}

/// Mostra o "horizonte artificial" (desenhado por HorizonPainter, em
/// widgets.dart) junto com os ângulos (pitch/roll/yaw) e a leitura do
/// acelerômetro simulado, dentro de um Panel com título "IMU (MPU6050)".
/// IMU = sensor que mede inclinação/aceleração; MPU6050 é o modelo de
/// sensor real que seria usado no drone físico.
class _ImuPanel extends StatelessWidget {
  final DroneController drone;
  const _ImuPanel({required this.drone});

  @override
  Widget build(BuildContext context) {
    final small = numberStyle.copyWith(fontSize: 11);
    return Panel(
      title: 'IMU (MPU6050)',
      child: Column(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox.expand(
              child: CustomPaint(
                  painter: HorizonPainter(drone.imuPitch, drone.imuRoll)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
            'P ${drone.imuPitch.toStringAsFixed(0)}  R ${drone.imuRoll.toStringAsFixed(0)}  Y ${drone.imuYaw.toStringAsFixed(0)}',
            style: small),
        Text(
            'a ${drone.accX.toStringAsFixed(2)} ${drone.accY.toStringAsFixed(2)} ${drone.accZ.toStringAsFixed(2)} g',
            style: small.copyWith(color: FarmColors.textDim)),
      ]),
    );
  }
}
