import 'package:flutter/material.dart';

import 'theme.dart';

class CoffeeLives extends StatelessWidget {
  const CoffeeLives({super.key, required this.remaining, this.total = 5});

  final int remaining;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Cafés restantes: $remaining de $total',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < total; i++)
          Icon(
            i < remaining
                ? Icons.local_cafe_rounded
                : Icons.local_cafe_outlined,
            size: 17,
            color: i < remaining ? context.amber : context.border,
          ),
      ],
    ),
  );
}
