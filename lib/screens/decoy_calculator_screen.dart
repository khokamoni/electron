import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/security_service.dart';

/// Decoy Calculator Screen — Plausible deniability mode.
/// When triggered via duress PIN (9999), this screen appears as a standard calculator.
/// Long-pressing the version text ("v2.4.1") safely returns to the lock screen.
class DecoyCalculatorScreen extends StatefulWidget {
  const DecoyCalculatorScreen({super.key});

  @override
  State<DecoyCalculatorScreen> createState() => _DecoyCalculatorScreenState();
}

class _DecoyCalculatorScreenState extends State<DecoyCalculatorScreen> with SingleTickerProviderStateMixin {
  String _display = '0';
  String _expression = '';
  double? _firstOperand;
  String? _operator;
  bool _shouldResetDisplay = false;

  // Animation state for decoy mode active indicator
  late AnimationController _pulseController;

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
      case '-':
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

  void _onClear() {
    setState(() {
      _display = '0';
      _expression = '';
      _firstOperand = null;
      _operator = null;
      _shouldResetDisplay = false;
    });
  }

  void _toggleDecoyMode() {
    context.read<SecurityService>().exitDecoyMode();
    if (mounted) Navigator.pop(context);
  }

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..addListener(() {
          setState(() {});
        });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Calculator',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
        actions: [
          // Secret exit gesture: long-pressing or tapping the info button safely returns to lock screen
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white24),
            tooltip: 'Secret Exit to Lock',
            onPressed: () {
              // Multiple taps cycle: short tap does nothing (keeps decoy active),
              // long press exits - handled via the version text GestureDetector below
            },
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
                      style: const TextStyle(color: Colors.white38, fontSize: 22),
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
                    _buildRow(['C', '±', '%', '÷'], [Colors.grey[700]!, Colors.grey[700]!, Colors.grey[700]!, Colors.orange]),
                    _buildRow(['7', '8', '9', '×'], [Colors.grey[850]!, Colors.grey[850]!, Colors.grey[850]!, Colors.orange]),
                    _buildRow(['4', '5', '6', '-'], [Colors.grey[850]!, Colors.grey[850]!, Colors.grey[850]!, Colors.orange]),
                    _buildRow(['1', '2', '3', '+'], [Colors.grey[850]!, Colors.grey[850]!, Colors.grey[850]!, Colors.orange]),
                    _buildRow(['0', '.', '⌫', '='], [Colors.grey[850]!, Colors.grey[850]!, Colors.grey[850]!, Colors.orange]),
                  ],
                ),
              ),
            ),
            // Duress mode subtle indicator at the bottom
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: Colors.black,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'STANDARD SCIENTIFIC',
                    style: TextStyle(color: Colors.white24, fontSize: 10, letterSpacing: 1),
                  ),
                  // Version text with long-press to exit decoy
                  GestureDetector(
                    onLongPress: _toggleDecoyMode,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        'v2.4.1',
                        style: const TextStyle(color: Colors.white24, fontSize: 10),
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
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  if (label == 'C') {
                    _onClear();
                  } else if (label == '=') {
                    _onEqualsPress();
                  } else if (['+', '-', '×', '÷'].contains(label)) {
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
}