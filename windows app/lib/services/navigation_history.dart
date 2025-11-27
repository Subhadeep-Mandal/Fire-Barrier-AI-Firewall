import 'package:flutter/widgets.dart';

/// Simple navigation history manager that records route names and supports back/forward.
class NavigationHistory extends NavigatorObserver {
  NavigationHistory._private();
  static final NavigationHistory instance = NavigationHistory._private();

  final List<String> _backStack = [];
  final List<String> _forwardStack = [];

  List<String> get backStack => List.unmodifiable(_backStack);
  List<String> get forwardStack => List.unmodifiable(_forwardStack);

  /// Current route name as a [ValueNotifier] so UI can listen and swap pages
  final ValueNotifier<String> currentRoute = ValueNotifier<String>('/dashboard');

  String? get current => _backStack.isNotEmpty ? _backStack.last : currentRoute.value;

  /// Navigate to a new page without using [Navigator] route transitions. This
  /// updates the internal history stacks and notifies listeners to swap the
  /// visible page (e.g. via an [AnimatedSwitcher]).
  void navigateTo(String route) {
    if (route == currentRoute.value) return;
    _backStack.add(route);
    _forwardStack.clear();
    currentRoute.value = route;
  }

  void goBack(BuildContext context) {
    if (_backStack.length <= 1) {
      if (Navigator.canPop(context)) Navigator.maybePop(context);
      return;
    }
    final current = _backStack.removeLast();
    _forwardStack.add(current);
    final previous = _backStack.last;
    currentRoute.value = previous;
  }

  void goForward(BuildContext context) {
    if (_forwardStack.isEmpty) return;
    final next = _forwardStack.removeLast();
    _backStack.add(next);
    currentRoute.value = next;
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    final name = route.settings.name;
    if (name != null) {
      _backStack.add(name);
      _forwardStack.clear();
    }
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    final name = newRoute?.settings.name;
    if (name != null) {
      if (_backStack.isNotEmpty) _backStack.removeLast();
      _backStack.add(name);
      _forwardStack.clear();
    }
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (_backStack.isNotEmpty) _backStack.removeLast();
    if (previousRoute?.settings.name != null) {
      _backStack.add(previousRoute!.settings.name!);
    }
    super.didPop(route, previousRoute);
  }
}
