import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'gym_motion.dart';

/// Một wrapper widget dùng để thêm hiệu ứng rung (shake) và phản hồi xúc giác (HapticFeedback)
/// khi trạng thái lỗi `hasError` chuyển từ false sang true.
class GymShakeWrapper extends StatefulWidget {
  final bool hasError;
  final Key? shakeKey;
  final Widget child;

  const GymShakeWrapper({
    super.key,
    required this.hasError,
    this.shakeKey,
    required this.child,
  });

  @override
  State<GymShakeWrapper> createState() => _GymShakeWrapperState();
}

class _GymShakeWrapperState extends State<GymShakeWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GymMotion.reduceMotion(context)) _controller.stop();
  }

  @override
  void didUpdateWidget(covariant GymShakeWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.hasError && !oldWidget.hasError) ||
        (widget.hasError &&
            widget.shakeKey != null &&
            widget.shakeKey != oldWidget.shakeKey)) {
      // Khi có lỗi mới xuất hiện hoặc key thay đổi
      HapticFeedback.heavyImpact();
      if (!GymMotion.reduceMotion(context)) _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (GymMotion.reduceMotion(context)) return widget.child;
    return widget.child
        .animate(controller: _controller, autoPlay: false)
        .shakeX(
          hz: 6,
          amount: 4,
          duration: GymMotion.content,
          curve: GymMotion.stateCurve,
        );
  }
}
