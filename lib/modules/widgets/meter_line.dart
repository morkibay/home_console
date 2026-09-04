import 'package:flutter/material.dart';

class MeterLine extends StatelessWidget {
  const MeterLine({super.key, required this.label, required this.value, required this.description});

  final String label;
  final int value;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: $value/10',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            description,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
