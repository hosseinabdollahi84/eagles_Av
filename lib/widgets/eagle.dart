import 'dart:math';

import 'package:flutter/material.dart';

/// The emblem. The scope on its head is where the radar rings start.
class Eagle extends StatelessWidget {
  const Eagle({super.key, required this.width, this.facesLeft = false});

  final double width;
  final bool facesLeft;

  static const _aspect = 834 / 635;
  static const _scope = Offset(.465, .435);

  double get height => width / _aspect;

  /// The center of the scope, measured from the bottom right corner of the picture.
  Offset get scopeFromCorner => Offset(
    width * (facesLeft ? _scope.dx : 1 - _scope.dx),
    height * (1 - _scope.dy),
  );

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/eagle.png',
      width: width,
      height: height,
      excludeFromSemantics: true,
    );
    return facesLeft
        ? Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY(pi),
            child: image,
          )
        : image;
  }
}
