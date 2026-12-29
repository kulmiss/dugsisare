import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// One tappable line of a list where one thing is picked. The picked one has a tick.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          selected: selected,
          selectedColor: c.accent,
          title: Text(label),
          trailing: selected
              ? Icon(Icons.check, color: c.accent, size: 20)
              : null,
          onTap: onTap,
        ),
        const Divider(),
      ],
    );
  }
}
