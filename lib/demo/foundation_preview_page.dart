import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../shared/widgets/lnu_button.dart';
import '../shared/widgets/lnu_card.dart';
import '../shared/widgets/lnu_page_layout.dart';
import '../shared/widgets/lnu_section_header.dart';
import '../shared/widgets/lnu_text_field.dart';

class FoundationPreviewPage extends StatelessWidget {
  const FoundationPreviewPage({super.key});

  void _showPreviewMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preview only — no data was submitted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.school_outlined, color: AppColors.primary),
            SizedBox(width: 10),
            Text('LNUGuide'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Center(
              child: Chip(
                avatar: const Icon(Icons.design_services_outlined, size: 16),
                label: const Text('UI-M1 preview'),
                side: BorderSide.none,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              ),
            ),
          ),
        ],
      ),
      body: LnuPageLayout(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Project foundation',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Reusable building blocks for the LNUGuide web and mobile interfaces.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            _buildColorPalette(context),
            const SizedBox(height: 20),
            _buildButtonPreview(context),
            const SizedBox(height: 20),
            _buildFieldPreview(),
            const SizedBox(height: 20),
            _buildCardPreview(context),
          ],
        ),
      ),
    );
  }

  Widget _buildColorPalette(BuildContext context) {
    final colors = [
      ('Primary Maroon', AppColors.primary),
      ('Dark Maroon', AppColors.darkMaroon),
      ('White', AppColors.white),
      ('Light Gray', AppColors.lightGray),
      ('Dark Text', AppColors.darkText),
    ];

    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(
            title: 'Color palette',
            description: 'Core colors from the LNUGuide design system.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (name, color) in colors)
                _ColorSwatch(name: name, color: color),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildButtonPreview(BuildContext context) {
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(
            title: 'Buttons',
            description: 'Primary, secondary, and text button styles.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              LnuButton(
                label: 'Primary action',
                icon: Icons.arrow_forward,
                onPressed: () => _showPreviewMessage(context),
              ),
              LnuButton(
                label: 'Secondary action',
                variant: LnuButtonVariant.secondary,
                onPressed: () => _showPreviewMessage(context),
              ),
              LnuButton(
                label: 'Text action',
                variant: LnuButtonVariant.text,
                onPressed: () => _showPreviewMessage(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFieldPreview() {
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(
            title: 'Form fields',
            description: 'Shared form styling with validation support.',
          ),
          const SizedBox(height: 16),
          const LnuTextField(
            label: 'Email or phone number',
            hint: 'name@example.com',
            prefixIcon: Icons.person_outline,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          const LnuTextField(
            label: 'Message',
            hint: 'Type a short message',
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildCardPreview(BuildContext context) {
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(
            title: 'Reusable content card',
            description: 'Cards provide a consistent surface for page content.',
          ),
          const SizedBox(height: 16),
          LnuCard(
            padding: const EdgeInsets.all(16),
            onTap: () => _showPreviewMessage(context),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.primary),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Tap this sample card to preview an action.'),
                ),
                Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(height: 8),
          Text(name, style: Theme.of(context).textTheme.labelLarge),
          Text(
            '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
