import 'package:flutter/material.dart';

import 'drone_controller.dart';
import 'flight_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Esta é a PRIMEIRA tela que o usuário vê ao abrir o app (veja main.dart).
// Mesmo com a janela na horizontal (a tela de voo precisa disso, para os
// joysticks caberem nas bordas), esta tela fica com o conteúdo centralizado
// em uma "coluna" vertical, no meio da tela — como um cartão — em vez de
// esticado de ponta a ponta, porque fica mais parecido com um app de
// celular de verdade e não "perdido" numa janela larga. Mostra:
//   - O nome/identidade do projeto, em cima.
//   - Um painel de conexão logo abaixo, com o status (ligado/conectando/
//     desligado), um botão para ligar o modo simulação, e o botão
//     principal para conectar ao drone e ir para a tela de voo.
//   - Um botão de engrenagem (canto superior direito) que abre a tela de
//     Configurações, onde dá para trocar o IP, a porta e outros detalhes
//     da conexão (veja settings_screen.dart).
// ============================================================================

class ConnectionScreen extends StatelessWidget {
  final DroneController drone;
  const ConnectionScreen({super.key, required this.drone});

  /// Função chamada quando o usuário aperta o botão "CONECTAR DRONE".
  /// É "assíncrona" (async/await) porque drone.connect() pode demorar um
  /// pouco (de verdade, ao abrir a rede; ou simulado, com um pequeno
  /// atraso de propósito — veja drone_controller.dart).
  Future<void> _connect(BuildContext context) async {
    await drone.connect();
    // "context.mounted" checa se esta tela ainda existe na memória antes de
    // usá-la de novo — é uma proteção comum em Flutter para código
    // assíncrono, porque o usuário pode ter saído da tela enquanto o
    // "await" estava esperando.
    if (!context.mounted || !drone.connected) return;
    // Navigator.push troca de tela, "empilhando" a nova tela (FlightScreen)
    // por cima desta. Mais pra frente, flight_screen.dart usa
    // Navigator.pop() para "desempilhar" e voltar para esta tela.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FlightScreen(drone: drone)),
    );
  }

  /// Abre a tela de Configurações por cima desta tela.
  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SettingsScreen(drone: drone)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        // ListenableBuilder "escuta" o DroneController (o parâmetro
        // listenable) e roda o "builder" de novo toda vez que o
        // controller chama notifyListeners(). É assim que, por exemplo, o
        // texto "CONECTANDO..." aparece e depois some automaticamente, sem
        // precisarmos escrever nenhum código extra para "atualizar a
        // tela": o Flutter faz isso por nós.
        child: ListenableBuilder(
          listenable: drone,
          builder: (context, _) {
            final connecting = drone.link == LinkState.connecting;
            final on = drone.connected;
            // Escolhe a cor e o texto do status de acordo com o estado
            // atual da conexão (ligado = verde, conectando = amarelo,
            // desligado = cinza).
            final statusColor = on
                ? FarmColors.ok
                : connecting
                    ? FarmColors.warn
                    : FarmColors.textDim;
            final statusLabel = on
                ? 'CONECTADO'
                : connecting
                    ? 'CONECTANDO...'
                    : 'DESLIGADO';

            return Stack(children: [
              // Center + SingleChildScrollView: centraliza tudo no meio da
              // janela (mesmo ela sendo larga) e, se a janela for baixa,
              // ainda dá para rolar em vez de "quebrar" o layout.
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    // Limita a largura do "cartão" para ele não esticar
                    // feio numa janela larga — fica com cara de app de
                    // celular, centralizado, em vez de tela de desktop.
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // ---- Identidade (em cima, centralizada) ----
                        const Text('F.A.R.M',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2)),
                        const SizedBox(height: 4),
                        const Text('DRONE-01',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 20,
                                color: FarmColors.accent,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        const Text(
                            'Controle de drone de entrega\nPUC Minas - Engenharia da Computacao',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: FarmColors.textDim, height: 1.4)),
                        const SizedBox(height: 28),

                        // ---- Painel de conexao (embaixo) ----
                        // expand: false faz este painel ocupar só a altura
                        // do próprio conteúdo (veja o comentário em cima da
                        // classe Panel, em widgets.dart) — é o que ele
                        // precisa aqui, já que está dentro de uma lista que
                        // pode rolar, sem uma altura "disponível" fixa.
                        Panel(
                          expand: false,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Ligacao',
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700)),
                                  StatusPill(
                                      label: statusLabel, color: statusColor),
                                ],
                              ),
                              const SizedBox(height: 14),
                              // Mostra o destino (IP:porta) somente fora do
                              // modo simulação, já que em simulação não há
                              // uma conexão real para mostrar.
                              _InfoRow(
                                  'Destino',
                                  drone.simulation
                                      ? 'simulado'
                                      : '${drone.droneIp}:${drone.dronePort}'),
                              _InfoRow('Protocolo',
                                  'UDP, ${(1000 / drone.sendInterval.inMilliseconds).round()} pacotes/s'),
                              _InfoRow('Bateria', '--'),
                              const SizedBox(height: 12),
                              Row(children: [
                                Switch(
                                  value: drone.simulation,
                                  onChanged: on || connecting
                                      ? null
                                      : drone.setSimulation,
                                ),
                                const SizedBox(width: 6),
                                const Expanded(
                                    child: Text('Modo simulacao (sem ESP32)',
                                        style: TextStyle(
                                            color: FarmColors.textDim,
                                            fontSize: 13))),
                              ]),
                              if (drone.error != null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                      top: 4, bottom: 6),
                                  child: Text(drone.error!,
                                      style: const TextStyle(
                                          color: FarmColors.alert,
                                          fontSize: 12)),
                                ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: FarmColors.active),
                                  onPressed: connecting
                                      ? null
                                      : () => _connect(context),
                                  child: connecting
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2))
                                      : Text(on
                                          ? 'ABRIR PAINEL DE VOO'
                                          : 'CONECTAR DRONE'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Botão de engrenagem no canto superior direito, para abrir
              // a tela de Configuracoes. Fica dentro de um Stack (pilha de
              // widgets sobrepostos) para poder ser posicionado "flutuando"
              // por cima do resto do conteudo, usando Positioned.
              Positioned(
                top: 16,
                right: 16,
                child: IconButton(
                  tooltip: 'Configuracoes',
                  // Desabilita o botao enquanto conectado/conectando, pelo
                  // mesmo motivo de dentro da tela de configuracoes: nao
                  // faz sentido trocar o IP no meio de uma conexao ativa.
                  onPressed:
                      (on || connecting) ? null : () => _openSettings(context),
                  icon: const Icon(Icons.settings, color: FarmColors.textDim),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Widget auxiliar simples: uma linha com um rótulo (label) à esquerda e um
/// valor à direita, usada no painel de conexão (ex: "Destino: simulado").
class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(
              width: 90,
              child: Text(label,
                  style: const TextStyle(
                      color: FarmColors.textDim, fontSize: 13))),
          Text(value, style: numberStyle.copyWith(fontSize: 13)),
        ]),
      );
}
