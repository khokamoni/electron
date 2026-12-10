import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/security_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

class DecoyCalculatorScreen extends StatefulWidget {
  const DecoyCalculatorScreen({super.key});

  @override
  State<DecoyCalculatorScreen> createState() => _DecoyCalculatorScreenState();
}

class _DecoyCalculatorScreenState extends State<DecoyCalculatorScreen> {
  String _display = '0';
  String _expression = '';
  double? _firstOperand;
  String? _operator;
  bool _shouldResetDisplay = false;

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Standard Calculator',
          style: TextStyle(color: Color(0xFF8B949E), fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: Color(0xFF444444)),
            tooltip: 'Secret Exit to Lock',
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Calculator Screen Display
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.all(24),
                alignment: Alignment.bottomRight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _expression,
                      style: const TextStyle(color: Color(0xFF444444), fontSize: 22),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _display,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Calculator Keypad
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  children: [
                    _buildRow(['C', '±', '%', '÷'], [
                      const Color(0xFF777777),
                      const Color(0xFF777777),
                      const Color(0xFF777777),
                      Colors.orange,
                    ]),
                    const SizedBox(height: BallotSpace.gutterSm),
                    _buildRow(['7', '8', '9', '×'], [
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      Colors.orange,
                    ]),
                    const SizedBox(height: BallotSpace.gutterSm),
                    _buildRow(['4', '5', '6', '−'], [
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      Colors.orange,
                    ]),
                    const SizedBox(height: BallotSpace.gutterSm),
                    _buildRow(['1', '2', '3', '+'], [
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      Colors.orange,
                    ]),
                    const SizedBox(height: BallotSpace.gutterSm),
                    _buildRow(['0', '.', '⌫', '='], [
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      const Color(0xFF333333),
                      const Color(0xFF3B6750),
                    ]),
                  ],
                ),
              ),
            ),
            // Discreet Version Footer (Long-Press to Exit to Lock Screen)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: BallotSpace.gutterMd),
              color: Colors.black,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'STANDARD SCIENTIFIC',
                    style: TextStyle(color: Color(0xFF242424), fontSize: 10, letterSpacing: 1),
                  ),
                  GestureDetector(
                    onLongPress: () {
                      final sec = context.read<SecurityService>();
                      sec.exitDecoyMode();
                      if (mounted) Navigator.pop(context);
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: const Text(
                        'CalcUtil v2.4.1 (build 108)',
                        style: TextStyle(color: Color(0xFF242424), fontSize: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(List<String> labels, List<Color> colors) {
    return Expanded(
      child: Row(
        children: List.generate(4, (i) {
          final label = labels[i];
          final color = colors[i];

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  if (label == 'C') {
                    setState(() {
                      _display = '0';
                      _expression = '';
                      _firstOperand = null;
                      _operator = null;
                      _shouldResetDisplay = false;
                    });
                  } else if (label == '=') {
                    _onEqualsPress();
                  } else if (['+', '−', '×', '÷'].contains(label)) {
                    _onOperatorPress(label);
                  } else if (label == '⌫') {
                    setState(() {
                      if (_display.length > 1) {
                        _display = _display.substring(0, _display.length - 1);
                      } else {
                        _display = '0';
                      }
                    });
                  } else {
                    _onDigitPress(label);
                  }
                },
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  void _onDigitPress(String digit) {
    setState(() {
      if (_display == '0' || _shouldResetDisplay) {
        _display = digit;
        _shouldResetDisplay = false;
      } else {
        _display += digit;
      }
    });
  }

  void _onOperatorPress(String op) {
    setState(() {
      _firstOperand = double.tryParse(_display);
      _operator = op;
      _expression = '$_display $op ';
      _shouldResetDisplay = true;
    });
  }

  void _onEqualsPress() {
    if (_firstOperand == null || _operator == null) return;
    final second = double.tryParse(_display) ?? 0.0;
    double result = 0.0;

    switch (_operator) {
      case '+':
        result = _firstOperand! + second;
        break;
      case '−':
        result = _firstOperand! - second;
        break;
      case '×':
        result = _firstOperand! * second;
        break;
      case '÷':
        result = second != 0 ? _firstOperand! / second : 0.0;
        break;
    }

    setState(() {
      _display = result.toString().endsWith('.0')
          ? result.toInt().toString()
          : result.toStringAsFixed(2);
      _expression = '';
      _firstOperand = null;
      _operator = null;
      _shouldResetDisplay = true;
    });
  }
}
