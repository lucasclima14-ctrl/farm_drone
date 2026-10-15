import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'drone_controller.dart';
import 'theme.dart';
import 'widgets.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Esta é a "Tela de Configuração" do app: aqui o usuário pode digitar o IP
// e a porta de rede do drone (ESP32), escolher a frequência de envio dos
// comandos, e ligar/desligar o modo de simulação (usado quando ainda não
// há um drone físico para testar).
//
// Em Flutter, cada "tela" normalmente é uma classe que descreve COMO ela
// deve se parecer (o método build) e O QUE fazer quando o usuário interage
// com ela (os outros métodos). O Flutter se encarrega de desenhar tudo na
// tela de verdade sempre que algo muda.
//
// Esta tela é "Stateful" (tem estado próprio) porque precisa guardar, por
// exemplo, o texto que o usuário está digitando nas caixas de IP e porta
// ANTES de confirmar — isso é diferente das outras telas do app, que são
// "Stateless" (sem estado próprio) e só mostram o que está dentro do
// DroneController.
// ============================================================================

class SettingsScreen extends StatefulWidget {
  final DroneController drone;
  const SettingsScreen({super.key, required this.drone});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

/// A "State" (estado) é onde ficam guardadas as informações que só
/// importam enquanto esta tela está aberta — como o texto digitado nos
/// campos, antes de o usuário confirmar e salvar de verdade no
/// DroneController.
class _SettingsScreenState extends State<SettingsScreen> {
  // TextEditingController é uma ferramenta pronta do Flutter para "ligar"
  // uma caixa de texto (TextField) na tela com uma variável no código.
  // Criamos um controller para cada campo editável desta tela.
  late final TextEditingController _ipController;
  late final TextEditingController _portController;
  late final TextEditingController _intervalController;

  /// Guarda uma mensagem para avisar o usuário se ele digitou algo
  /// inválido (por exemplo, uma porta que não é um número). Fica "null"
  /// quando não há nenhum erro para mostrar.
  String? _validationError;

  /// initState roda UMA VEZ, quando esta tela é criada — é o lugar certo
  /// para preparar coisas que vão ser usadas durante toda a vida da tela,
  /// como preencher os campos de texto com os valores atuais do drone.
  @override
  void initState() {
    super.initState();
    final drone = widget.drone;
    _ipController = TextEditingController(text: drone.droneIp);
    _portController = TextEditingController(text: drone.dronePort.toString());
    _intervalController =
        TextEditingController(text: drone.sendInterval.inMilliseconds.toString());
  }

  /// dispose roda quando a tela é fechada/destruída — serve para "limpar a
  /// casa" e evitar desperdício de memória, liberando os controllers que
  /// não vão mais ser usados.
  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  /// Valida os campos e, se tudo estiver certo, salva os novos valores no
  /// DroneController (que é o "cérebro" compartilhado por todo o app —
  /// veja drone_controller.dart).
  void _save() {
    final ip = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim());
    final intervalMs = int.tryParse(_intervalController.text.trim());

    // Uma validação bem simples, só para evitar valores claramente
    // quebrados. "setState" avisa o Flutter: "o estado desta tela mudou,
    // redesenhe-a" — é assim que a mensagem de erro aparece/desaparece.
    if (ip.isEmpty) {
      setState(() => _validationError = 'Digite o IP do drone.');
      return;
    }
    if (port == null || port <= 0 || port > 65535) {
      setState(() => _validationError = 'Porta invalida (use um numero de 1 a 65535).');
      return;
    }
    if (intervalMs == null || intervalMs < 10 || intervalMs > 1000) {
      setState(() => _validationError =
          'Intervalo de envio invalido (use entre 10 e 1000 ms).');
      return;
    }

    widget.drone.updateConnectionSettings(ip: ip, port: port);
    widget.drone.updateSendIntervalMs(intervalMs);

    setState(() => _validationError = null);

    // Volta para a tela anterior (a tela de conexão), fechando esta.
    // "context.mounted" verifica se a tela ainda está na memória antes de
    // navegar — uma boa prática para evitar erros se o usuário já tiver
    // saído daqui por outro caminho.
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final drone = widget.drone;
    // Os campos só podem ser editados quando o drone está desconectado —
    // não faz sentido trocar o IP no meio de uma conexão ativa.
    final locked = drone.link != LinkState.off;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuracoes'),
        backgroundColor: FarmColors.panel,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              // Impede que o painel fique gigante em telas largas: no
              // máximo 480 pixels de largura, mas pode ficar menor se a
              // tela for pequena.
              constraints: const BoxConstraints(maxWidth: 480),
              // expand: false faz este painel ocupar só a altura do
              // próprio conteúdo (veja o comentário em cima da classe
              // Panel, em widgets.dart) — é o que ele precisa aqui, já que
              // está dentro de uma lista que pode rolar, sem uma altura
              // "disponível" fixa.
              child: Panel(
                expand: false,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Conexao com o drone',
                        style:
                            TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text(
                      'Esses dados dizem ao app para onde mandar os '
                      'comandos. Eles tem que ser iguais aos configurados '
                      'no ESP32 (o microcontrolador dentro do drone).',
                      style: TextStyle(color: FarmColors.textDim, fontSize: 12),
                    ),
                    const SizedBox(height: 18),

                    if (locked)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Desconecte o drone para poder alterar as '
                          'configuracoes.',
                          style: const TextStyle(
                              color: FarmColors.warn, fontSize: 13),
                        ),
                      ),

                    _LabeledField(
                      label: 'Endereco IP do drone',
                      hint: 'ex: 192.168.4.1',
                      controller: _ipController,
                      enabled: !locked,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Porta',
                      hint: 'ex: 4210',
                      controller: _portController,
                      enabled: !locked,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                    ),
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Intervalo de envio (ms)',
                      hint: 'ex: 50 (20 pacotes por segundo)',
                      controller: _intervalController,
                      enabled: !locked,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                    ),

                    const SizedBox(height: 20),
                    const Divider(color: FarmColors.border),
                    const SizedBox(height: 12),

                    Row(children: [
                      Switch(
                        value: drone.simulation,
                        onChanged: locked ? null : drone.setSimulation,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Modo simulacao: liga sem precisar do ESP32 '
                          'fisico, gerando numeros falsos de voo. '
                          'Desligue quando o drone de verdade estiver '
                          'pronto.',
                          style:
                              TextStyle(color: FarmColors.textDim, fontSize: 12),
                        ),
                      ),
                    ]),

                    if (_validationError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(_validationError!,
                            style:
                                const TextStyle(color: FarmColors.alert, fontSize: 13)),
                      ),

                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: FarmColors.active),
                        onPressed: locked ? null : _save,
                        child: const Text('SALVAR'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Widget auxiliar (reutilizável) que mostra um texto de etiqueta (label)
/// em cima de uma caixa de texto (TextField), para não repetir esse
/// padrão de layout em cada campo acima.
class _LabeledField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool enabled;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  const _LabeledField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.enabled,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: FarmColors.textDim, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: FarmColors.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: FarmColors.textDim),
            filled: true,
            fillColor: FarmColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: FarmColors.border),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
      ],
    );
  }
}
