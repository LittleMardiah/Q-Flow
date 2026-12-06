import 'package:flutter/material.dart';

import '../l10n/qflow_l10n.dart';

class StudyFlowHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final VoidCallback onBack;
  final Widget? action;

  const StudyFlowHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.onBack,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        IconButton.outlined(
          onPressed: onBack,
          tooltip: QFlowL10n.of(context).backTooltip,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                eyebrow,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: scheme.primary,
                ),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}
