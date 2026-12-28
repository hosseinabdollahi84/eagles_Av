import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Ties a controller to one page: created once when the page opens, closed when it goes.
class ControllerScope<T extends GetxController> extends StatefulWidget {
  const ControllerScope({
    super.key,
    required this.create,
    required this.builder,
  });

  final T Function() create;
  final Widget Function(BuildContext context, T controller) builder;

  @override
  State<ControllerScope<T>> createState() => _ControllerScopeState<T>();
}

class _ControllerScopeState<T extends GetxController>
    extends State<ControllerScope<T>> {
  late final T _controller = widget.create();

  @override
  void initState() {
    super.initState();
    _controller.onStart();
  }

  @override
  void dispose() {
    _controller.onDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
