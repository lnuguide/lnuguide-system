import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import 'emergency_report_live_page.dart';
import '../../../demo/emergency_report_demo_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

class EmergencyReportPreviewPage extends StatefulWidget {
  const EmergencyReportPreviewPage({super.key});

  @override
  State<EmergencyReportPreviewPage> createState() =>
      _EmergencyReportPreviewPageState();
}

class _EmergencyReportPreviewPageState
    extends State<EmergencyReportPreviewPage> {
  static const _categories = EmergencyReportDemoData.categories;

  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  String? _selectedCategory;
  bool _showStatusPreview = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  void _previewStatus() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _showStatusPreview = true);
  }

  void _startNewPreview() {
    setState(() {
      _showStatusPreview = false;
      _selectedCategory = null;
      _descriptionController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (LiveSession.isLive) return const EmergencyReportLivePage();
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: MediaQuery.sizeOf(context).width < 400
                  ? Text('Emergency')
                  : Row(
                      children: [
                        Icon(
                          Symbols.health_and_safety_rounded,
                          color: context.palette.primary,
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Emergency support',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: _DemoBadge(
                      label: MediaQuery.sizeOf(context).width < 400
                          ? 'DEMO'
                          : 'DEMO MODE',
                    ),
                  ),
                ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _InactiveNotice(),
            const SizedBox(height: 24),
            if (_showStatusPreview)
              _buildStatusPreview(context)
            else
              _buildForm(context),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The page bar shows the page title, so this section keeps its own
          // form-specific heading at every width.
          const LnuSectionHeader(title: 'Emergency Support form preview'),
          const SizedBox(height: 20),
          LnuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  itemHeight: null,
                  selectedItemBuilder: (context) => [
                    for (final category in _categories)
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Concern category',
                    hintText: 'Choose a category',
                    prefixIcon: Icon(Symbols.category_rounded),
                  ),
                  items: [
                    for (final category in _categories)
                      DropdownMenuItem(
                        value: category,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(category),
                        ),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedCategory = value),
                  validator: (value) =>
                      value == null ? 'Choose a concern category.' : null,
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 5,
                  maxLines: 8,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Describe a sample concern for this preview...',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a description for the preview.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _previewStatus,
                  icon: const Icon(Symbols.visibility_rounded),
                  label: Text('Preview report status'),
                ),
                const SizedBox(height: 12),
                Text(
                  'This control only opens a local UI preview. It does not create, submit, or deliver a report.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPreview(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LnuSectionHeader(
          title: 'Report status preview',
          description: 'This screen is a demonstration, not a real report.',
        ),
        const SizedBox(height: 20),
        LnuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    Icon(
                      Symbols.do_not_disturb_on_rounded,
                      size: 52,
                      color: context.palette.primary,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Not sent or received',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.palette.primary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Emergency reporting is inactive in Demo Mode.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Divider(),
              const SizedBox(height: 12),
              Text(
                'Preview details',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              _PreviewDetail(
                label: 'Concern category',
                value: _selectedCategory ?? 'Not selected',
              ),
              const SizedBox(height: 12),
              Text(
                'Description',
                style: TextStyle(
                  color: context.palette.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(_descriptionController.text.trim()),
              const SizedBox(height: 18),
              Text(
                'These details remain only in this screen preview and are not saved. If you or someone else is in immediate danger, contact local emergency services or a trusted person directly.',
                style: TextStyle(color: context.palette.primary, fontSize: 12),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _showStatusPreview = false),
                    icon: const Icon(Symbols.edit_rounded),
                    label: Text('Edit preview'),
                  ),
                  FilledButton(
                    onPressed: _startNewPreview,
                    child: Text('Start new preview'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PreviewDetail extends StatelessWidget {
  const _PreviewDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.palette.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(value),
      ],
    );
  }
}

class _InactiveNotice extends StatelessWidget {
  const _InactiveNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        border: Border.all(color: const Color(0xFFE9D5A3)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.warning_rounded, color: AppColors.darkMaroon),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Emergency reporting is not active in Demo Mode. This form cannot contact guidance personnel or emergency services. No report will be sent or received.',
              style: TextStyle(color: AppColors.darkMaroon),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}
