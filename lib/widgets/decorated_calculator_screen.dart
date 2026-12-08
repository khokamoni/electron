import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/security_service.dart';

/// Decoy Calculator Screen — Plausible deniability mode.
/// When triggered via duress PIN, this screen appears as a standard scientific calculator.
/// Long-pressing the version text returns to the lock screen.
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
  final bool _decoyPulseActive = false;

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
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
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
          // Secret exit gesture: long-press version text to return to lock screen
          Tooltip(
            message: 'Long press version to exit decoy mode',
            child: IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white24),
              tooltip: 'Secret Exit to Lock',
              onPressed: () {
                // Short tap: do nothing (keeps decoy active)
                // Long press (>= 500ms): exit decoy - handled via GestureDetector below
              },
            ),
          ),
          // Version badge with pulse animation when decoy is active
          StreamBuilder<bool>(
            stream: Stream.periodic(const Duration(milliseconds: 800)).map((_) => !_decoyPulseActive),
            builder: (context, snapshot) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white24, width: 0.5),
                ),
                child: GestureDetector(
                  onLongPress: _toggleDecoyMode,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'STANDARD SCIENTIFIC',
                        style: TextStyle(
                          color: Colors.white24,
                          fontSize: 10,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Pulse animation when decoy mode is active
                      Transform.rotate(
                        angle: _decoyPulseActive ? 0.3 : 0,
                        child: Icon(
                          Icons.flash_on,
                          color: _decoyPulseActive ? Colors.amber : Colors.white24,
                          size: _decoyPulseActive ? 14 : 12,
                        ),
                      ),
                      const Text(
                        'v2.4.1',
                        style: TextStyle(color: Colors.white24, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        actionsIconTheme: const IconThemeData(color: Colors.white70),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Calculator Screen Display with improved contrast
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.all(24),
                alignment: Alignment.bottomRight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Expression line - show operator when present
                    Text(
                      _expression.isNotEmpty ? _expression : '',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _display,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontWeight: FontWeight.w300,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Calculator Keypad with better spacing and color coding
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  children: [
                    _buildRow(['C', '±', '%', '÷'], [
                      Colors.grey[700]!,
                      Colors.grey[700]!,
                      Colors.grey[700]!,
                      Colors.orange,
                    ]),
                    const SizedBox(height: 8),
                    _buildRow(['7', '8', '9', '×'], [
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.orange,
                    ]),
                    const SizedBox(height: 8),
                    _buildRow(['4', '5', '6', '-'], [
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.orange,
                    ]),
                    const SizedBox(height: 8),
                    _buildRow(['1', '2', '3', '+'], [
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.orange,
                    ]),
                    const SizedBox(height: 8),
                    _buildRow(['0', '.', '⌫', '='], [
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.grey[850]!,
                      Colors.orange,
                    ]),
                  ],
                ),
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