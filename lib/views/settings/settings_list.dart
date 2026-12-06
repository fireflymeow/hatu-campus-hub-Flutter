import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class SettingsList extends StatelessWidget {
  const SettingsList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: context.listInsets.page(
        top: context.contentTopPadding,
        bottom: 20 + context.bottomInset,
      ),
      children: children,
    );
  }
}
