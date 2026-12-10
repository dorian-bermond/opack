import 'package:material_ui/material_ui.dart';

/// A part of a page that folds to its title: a card, its header tapped
/// to fold or unfold, open to begin with unless said otherwise.
class FoldingCard extends StatelessWidget {
  const FoldingCard({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = true,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(title, style: theme.textTheme.titleMedium),
        children: children,
      ),
    );
  }
}
