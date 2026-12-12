import 'dart:math' as math;

import 'package:flutter/material.dart';

const _ikonlar = <IconData>[
  Icons.menu_book,
  Icons.hourglass_empty,
  Icons.public,
  Icons.balance,
  Icons.newspaper,
  Icons.edit,
  Icons.school,
  Icons.calculate,
  Icons.science,
  Icons.terrain,
  Icons.gavel,
  Icons.add,
  Icons.remove,
  Icons.percent,
  Icons.spellcheck,
];

const _semboller = ['π', '√', '∑', '÷', '×', 'ğ', 'ş'];

class ArkaPlanSekilleri extends StatelessWidget {
  const ArkaPlanSekilleri({super.key});

  @override
  Widget build(BuildContext context) {
    final renk = Theme.of(context).colorScheme.primary.withValues(alpha: 0.08);

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, c) {
            const sutun = 4;
            const hucre = 90.0;
            final satir = (c.maxHeight / hucre).ceil();
            final genislik = c.maxWidth / sutun;
            final rnd = math.Random(7);
            final ogeler = <Widget>[];
            var n = 0;

            for (var r = 0; r < satir; r++) {
              for (var s = 0; s < sutun; s++) {
                final x = (s + 0.1 + rnd.nextDouble() * 0.6) * genislik;
                final y = (r + 0.1 + rnd.nextDouble() * 0.6) * hucre;
                final boyut = 22 + rnd.nextDouble() * 14;
                final aci = (rnd.nextDouble() - 0.5) * 0.9;
                final sembol = (r + s) % 3 == 2;

                ogeler.add(
                  Positioned(
                    left: x,
                    top: y,
                    child: Transform.rotate(
                      angle: aci,
                      child: sembol
                          ? Text(
                              _semboller[n % _semboller.length],
                              style: TextStyle(
                                fontSize: boyut,
                                fontWeight: FontWeight.bold,
                                color: renk,
                              ),
                            )
                          : Icon(
                              _ikonlar[n % _ikonlar.length],
                              size: boyut,
                              color: renk,
                            ),
                    ),
                  ),
                );
                n++;
              }
            }

            return Stack(clipBehavior: Clip.hardEdge, children: ogeler);
          },
        ),
      ),
    );
  }
}