import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Trả về URI thực tế của route đang đứng trên cùng trong [GoRouter], bao gồm
/// cả route được mở qua `context.push(...)` ([ImperativeRouteMatch]) vốn bị
/// `routeInformationProvider.value.uri` và `currentConfiguration.uri` bỏ qua khi
/// `GoRouter.optionURLReflectsImperativeAPIs == false`.
Uri resolveTopRouteUri(GoRouter router) {
  final config = router.routerDelegate.currentConfiguration;
  if (config.isEmpty) {
    return router.routeInformationProvider.value.uri;
  }
  return config.last.buildState(router.configuration, config).uri;
}

/// Quay lại màn trước một cách an toàn cho cả luồng `GoRouter` lẫn test/modal
/// đứng độc lập (`Navigator`), tránh lỗi `GoError: There is nothing to pop` hoặc
/// pop nhầm route gốc gây đen màn hình.
void safePopOrGo(
  BuildContext context, {
  Object? result,
  String fallback = '/',
}) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    if (router.canPop()) {
      router.pop(result);
    } else {
      router.go(fallback);
    }
    return;
  }
  Navigator.of(context).maybePop(result);
}

/// Theo dõi các route đang trong animation pop hoặc cử chỉ vuốt-back trên root
/// [Navigator] để lớp nền chung không bị ẩn sớm trước khi transition kết thúc.
class RootTransitionObserver extends NavigatorObserver {
  final ValueNotifier<bool> hasActiveTransition = ValueNotifier<bool>(false);
  final Set<Route<dynamic>> _animatingPopRoutes = <Route<dynamic>>{};
  bool _userGestureInProgress = false;
  bool _syncScheduled = false;

  void _sync() {
    final active = _userGestureInProgress || _animatingPopRoutes.isNotEmpty;
    if (hasActiveTransition.value == active) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_syncScheduled) return;
      _syncScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncScheduled = false;
        final resolved =
            _userGestureInProgress || _animatingPopRoutes.isNotEmpty;
        if (hasActiveTransition.value != resolved) {
          hasActiveTransition.value = resolved;
        }
      });
      return;
    }
    hasActiveTransition.value = active;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute<dynamic>) return;
    final anim = route.animation;
    if (anim == null || anim.status == AnimationStatus.dismissed) return;
    if (!_animatingPopRoutes.add(route)) return;
    _sync();

    void onStatus(AnimationStatus status) {
      if (status == AnimationStatus.dismissed) {
        anim.removeStatusListener(onStatus);
        if (_animatingPopRoutes.remove(route)) {
          _sync();
        }
      }
    }

    anim.addStatusListener(onStatus);
    route.completed.whenComplete(() {
      anim.removeStatusListener(onStatus);
      if (_animatingPopRoutes.remove(route)) {
        _sync();
      }
    });
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_animatingPopRoutes.remove(route)) {
      _sync();
    }
  }

  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    _userGestureInProgress = true;
    _sync();
  }

  @override
  void didStopUserGesture() {
    _userGestureInProgress = false;
    _sync();
  }
}
