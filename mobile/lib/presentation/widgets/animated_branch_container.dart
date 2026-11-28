import 'package:flutter/material.dart';

/// Giữ nguyên trạng thái của từng tab đã truy cập nhưng lazy-mount ở lần mở app
/// đầu tiên để vào Trang chủ không phải build + gọi API cả 4 tab cùng lúc,
/// đồng thời bọc RepaintBoundary cô lập GPU layer giữa các tab.
class AnimatedBranchContainer extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;

  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer> {
  final Set<int> _activatedBranches = <int>{};

  @override
  void initState() {
    super.initState();
    _activatedBranches.add(widget.currentIndex);
  }

  @override
  void didUpdateWidget(AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _activatedBranches.add(widget.currentIndex);
    _activatedBranches.removeWhere((i) => i < 0 || i >= widget.children.length);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.children.length, (index) {
        final isActive = index == widget.currentIndex;
        if (!_activatedBranches.contains(index)) {
          return const SizedBox.shrink();
        }
        return Offstage(
          offstage: !isActive,
          child: TickerMode(
            enabled: isActive,
            child: IgnorePointer(
              ignoring: !isActive,
              child: RepaintBoundary(child: widget.children[index]),
            ),
          ),
        );
      }),
    );
  }
}
