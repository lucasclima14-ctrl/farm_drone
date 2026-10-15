import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// ============================================================================
// O QUE É ESTE ARQUIVO?
// ----------------------------------------------------------------------------
// Aqui ficam os "componentes" (widgets) reutilizáveis do app: pedaços de
// interface usados em mais de uma tela, para não precisar repetir o mesmo
// código. Pense neles como peças de Lego prontas: Panel é uma "caixinha"
// com borda, StatusPill é uma "etiqueta" colorida de status, StatTile é um
// "cartãozinho" de número com ícone, Joystick é o controle virtual que o
// dedo arrasta, e HorizonPainter desenha o "horizonte artificial" (aquela
// linha que mostra a inclinação do drone).
// ============================================================================

/// Um "cartão"/painel com fundo, borda arredondada e, opcionalmente, um
/// título em cima. Usado em várias telas para agrupar informações
/// relacionadas (ex: o painel de "Ligação" na tela de conexão).
///
/// [expand] controla como o painel se comporta verticalmente:
///   - true (padrão): o painel "estica" o conteúdo para preencher TODO o
///     espaço vertical que ele recebe de quem o chamou (usado nos painéis
///     de Motores/IMU da tela de voo, que ficam dentro de um Expanded e
///     precisam ocupar a altura inteira disponível).
///   - false: o painel só ocupa a altura que o próprio conteúdo precisa,
///     nem mais nem menos (usado nas telas de Conexão e Configurações,
///     onde o painel fica dentro de uma lista que pode rolar — ali não
///     existe uma altura "disponível" fixa para esticar, então tentar
///     esticar quebra o layout).
class Panel extends StatelessWidget {
  final String? title;
  final Widget child; // o conteúdo de dentro do painel
  final EdgeInsets padding; // o espaçamento interno (entre a borda e o conteúdo)
  final bool expand;

  const Panel({
    super.key,
    this.title,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: FarmColors.panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        // Quando expand é false, a coluna deve ocupar só a altura do seu
        // conteúdo (MainAxisSize.min); quando true, ela ocupa toda a
        // altura disponível (MainAxisSize.max, o padrão do Column), que é
        // o que permite ao Expanded logo abaixo fazer sentido.
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // O "..." (spread operator) insere uma lista de widgets dentro
          // de outra lista. Aqui, só adiciona o título (e um espaço
          // embaixo dele) SE um título tiver sido passado — senão, a lista
          // fica vazia e nada é mostrado.
          if (title != null) ...[
            Text(title!,
                style: const TextStyle(
                    color: FarmColors.textDim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
          ],
          // Expanded faz o conteúdo ocupar todo o espaço restante dentro
          // da coluna (por exemplo, para o gráfico do horizonte artificial
          // crescer e preencher o painel) — só usamos isso quando expand
          // é true; caso contrário, colocamos o conteúdo direto, sem
          // forçar nenhum tamanho.
          expand ? Expanded(child: child) : child,
        ],
      ),
    );
  }
}

/// Uma "etiqueta" arredondada com uma bolinha colorida e um texto, usada
/// para indicar o status atual (ex: "CONECTADO" em verde, "DESLIGADO" em
/// cinza).
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const StatusPill({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        // withOpacity(0.15) deixa a cor bem "fraquinha", usada só como
        // fundo, para não competir visualmente com o texto.
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Um pequeno "cartão" com ícone + número + unidade, usado na barra de
/// cima da tela de voo para mostrar bateria, altura e velocidade.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String unit;
  final Color color;

  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.unit,
    this.color = FarmColors.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: FarmColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FarmColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(value, style: numberStyle.copyWith(fontSize: 16, color: color)),
        const SizedBox(width: 3),
        Text(unit,
            style: const TextStyle(color: FarmColors.textDim, fontSize: 11)),
      ]),
    );
  }
}

/// Joystick virtual (o "bastão" circular que o usuário arrasta com o
/// dedo). Devolve valores de -1 a 1 em cada eixo (x e y), onde y positivo
/// significa "para cima".
///
/// Se [springY] for false, o eixo vertical "fica preso" onde o dedo
/// soltar (é assim que o acelerador funciona: solta e ele continua na
/// mesma potência, em vez de voltar a zero sozinho).
///
/// Esta classe é dividida em duas partes, como é comum em widgets que têm
/// estado próprio no Flutter:
///   - Joystick: a "casca" pública, que só guarda a configuração (tamanho,
///     comportamento, o que fazer quando o valor mudar).
///   - _JoystickState: o "miolo" privado, que de fato guarda a posição
///     atual (_x, _y) e reage ao toque do usuário.
class Joystick extends StatefulWidget {
  final double size;
  final bool springY;
  final double initialY;
  final void Function(double x, double y) onChanged;

  const Joystick({
    super.key,
    required this.size,
    required this.onChanged,
    this.springY = true,
    this.initialY = 0,
  });

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  // "late" significa "essa variável vai ser preenchida um pouquinho
  // depois da criação do objeto, mas antes de ser usada" — aqui ela já é
  // preenchida na mesma linha, então o "late" apenas evita um aviso do
  // compilador por causa do "widget.initialY".
  late double _x = 0;
  late double _y = widget.initialY;

  // "Getters": como são calculados a partir de widget.size, não precisam
  // guardar o valor em uma variável separada — são recalculados cada vez
  // que alguém os lê.
  double get _knob => widget.size * 0.36; // tamanho da "bolinha" central
  double get _travel => (widget.size - _knob) / 2; // quanto a bolinha pode andar

  /// Chamado a cada movimento do dedo na tela. Recebe a posição (p) e
  /// calcula, a partir dela, os valores -1..1 de x e y.
  void _update(Offset p) {
    var x = (p.dx - widget.size / 2) / _travel;
    var y = -(p.dy - widget.size / 2) / _travel; // inverte o sinal: tela cresce pra baixo, mas "pra cima" deve ser positivo
    // Garante que o ponto (x, y) nunca fique fora do círculo do joystick
    // (sem isso, arrastar bem para o canto faria x e y passarem de 1).
    final len = math.sqrt(x * x + y * y);
    if (len > 1) {
      x /= len;
      y /= len;
    }
    // setState avisa o Flutter: "a aparência deste widget mudou,
    // redesenhe-o" — é assim que a bolinha do joystick "segue" o dedo na
    // tela.
    setState(() {
      _x = x;
      _y = y;
    });
    widget.onChanged(_x, _y);
  }

  /// Chamado quando o dedo é solto (ou o gesto é cancelado). x sempre
  /// volta a 0; y só volta a 0 se springY for true (acelerador, por
  /// exemplo, não "volta sozinho").
  void _release() {
    setState(() {
      _x = 0;
      if (widget.springY) _y = 0;
    });
    widget.onChanged(_x, _y);
  }

  @override
  Widget build(BuildContext context) {
    // GestureDetector é o widget do Flutter que "escuta" toques e
    // arrastos na tela, e chama as funções certas conforme o usuário
    // interage.
    return GestureDetector(
      onPanStart: (d) => _update(d.localPosition), // dedo tocou e começou a mover
      onPanUpdate: (d) => _update(d.localPosition), // dedo continua movendo
      onPanEnd: (_) => _release(), // dedo foi solto
      onPanCancel: _release, // o gesto foi interrompido (ex: ligação chegando)
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FarmColors.panel,
          border: Border.all(color: FarmColors.border, width: 2),
        ),
        // Stack sobrepõe widgets um em cima do outro (aqui: o círculo de
        // fundo e, por cima, a bolinha que se move).
        child: Stack(children: [
          Center(
              child: Container(
                  width: widget.size * 0.5,
                  height: widget.size * 0.5,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: FarmColors.border)))),
          // Align posiciona a bolinha dentro do círculo de acordo com
          // _x/_y (que vão de -1 a 1): Alignment(-1,-1) é o canto superior
          // esquerdo, Alignment(1,1) o inferior direito, e assim por
          // diante. O "-_y" inverte de novo o eixo vertical para combinar
          // com o sistema de coordenadas do widget Align.
          Align(
            alignment: Alignment(_x, -_y),
            child: Container(
              width: _knob,
              height: _knob,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: FarmColors.active,
                border: Border.all(color: FarmColors.accent, width: 2),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Desenha o "horizonte artificial": aquele indicador clássico de
/// aviões/drones que mostra a inclinação (pitch e roll) com uma linha
/// dividindo "céu" (azul) e "terra" (escuro).
///
/// CustomPainter é a ferramenta do Flutter para desenhar formas "à mão",
/// usando comandos de desenho (linhas, retângulos, rotações) em vez de
/// montar com widgets prontos — útil quando o resultado visual é bem
/// específico, como aqui.
class HorizonPainter extends CustomPainter {
  final double pitch, roll; // em graus
  HorizonPainter(this.pitch, this.roll);

  /// paint é chamado pelo Flutter sempre que este desenho precisa ser
  /// (re)feito. "canvas" é a "tela de pintura" onde os comandos de
  /// desenho são aplicados; "size" é o tamanho disponível para desenhar.
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero); // o ponto central da área de desenho
    canvas.save(); // guarda o estado atual do "pincel" para poder restaurar depois
    canvas.clipRect(Offset.zero & size); // não deixa desenhar fora da área
    canvas.translate(c.dx, c.dy); // move a origem do desenho para o centro
    canvas.rotate(-roll * math.pi / 180); // gira o desenho de acordo com o roll (graus -> radianos)
    canvas.translate(0, pitch * size.height / 60); // desloca para cima/baixo de acordo com o pitch

    // Desenha dois retangulos gigantes (maiores que a tela, para garantir
    // que cubram tudo mesmo depois de girar): um azul (representa o céu)
    // e um escuro (representa o solo), separados pela linha do horizonte.
    final big = size.longestSide * 2;
    canvas.drawRect(Rect.fromLTRB(-big, -big, big, 0),
        Paint()..color = FarmColors.active);
    canvas.drawRect(Rect.fromLTRB(-big, 0, big, big),
        Paint()..color = const Color(0xFF0A0F24));
    canvas.drawLine(Offset(-big, 0), Offset(big, 0),
        Paint()..color = FarmColors.accent..strokeWidth = 2);
    canvas.restore(); // devolve o "pincel" ao estado de antes (sem a rotação/translação)

    // Por fim, desenha por cima um "marcador fixo" (duas tracinhos e um
    // ponto no centro) que NÃO gira com o drone — representa a referência
    // do próprio celular/tela, como a "mira" de um avião.
    final mark = Paint()
      ..color = FarmColors.warn
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawLine(c.translate(-24, 0), c.translate(-8, 0), mark);
    canvas.drawLine(c.translate(8, 0), c.translate(24, 0), mark);
    canvas.drawCircle(c, 3, mark);
  }

  /// Diz ao Flutter quando vale a pena redesenhar: só quando pitch ou roll
  /// realmente mudaram (evita desenhar de novo sem necessidade, o que
  /// economiza processamento).
  @override
  bool shouldRepaint(HorizonPainter old) =>
      old.pitch != pitch || old.roll != roll;
}
