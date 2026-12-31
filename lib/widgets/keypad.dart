import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'motion.dart';

/// Keys for typing the cash received, like the ones on a till.
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.value,
    required this.onChanged,
    this.keyHeight = 48,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final double keyHeight;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['000', '0', '⌫'],
  ];

  void _press(String key) {
    unawaited(HapticFeedback.selectionClick());
    if (key == '⌫') return onChanged(value ~/ 10);
    final next = int.parse('$value$key');
    if (next <= 1000000000) onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final row in _rows)
        Row(
          children: [
            for (final key in row)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Pressable(
                    child: Material(
                      color: key == '⌫' ? PosColors.mist : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _press(key),
                        onLongPress: key == '⌫' ? () => onChanged(0) : null,
                        child: SizedBox(
                          height: keyHeight,
                          child: Center(
                            child: key == '⌫'
                                ? const Icon(
                                    Icons.backspace_outlined,
                                    size: 20,
                                    semanticLabel: 'Hapus angka',
                                    color: PosColors.deep,
                                  )
                                : Text(
                                    key,
                                    style: type(17, 500),
                                    textScaler: TextScaler.noScaling,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
