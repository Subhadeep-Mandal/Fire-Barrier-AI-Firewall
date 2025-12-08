import 'package:flutter/foundation.dart';

/// Global controller to toggle sidebar collapsed/expanded state.
class SidebarController {
  SidebarController._private();
  static final SidebarController instance = SidebarController._private();

  final ValueNotifier<bool> isCollapsed = ValueNotifier<bool>(false);

  void toggle() => isCollapsed.value = !isCollapsed.value;
  void setCollapsed(bool v) => isCollapsed.value = v;
}
