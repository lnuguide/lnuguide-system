import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/emergency_report_demo_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

/// Real emergency reporting for signed-in students: reports are saved to
/// Firestore and visible to Guidance Personnel.
class EmergencyReportLivePage extends StatefulWidget {
  const EmergencyReportLivePage({super.key});

  @override
  State<EmergencyReportLivePage> createState() =>
      _EmergencyReportLivePageState();
}

class _EmergencyReportLivePageState extends State<EmergencyReportLivePage> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  String? _category;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = LiveSession.user!;
    final record = LiveSession.roster.value.isEmpty
        ? null
        : LiveSession.roster.value.first;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await EmergencyReportRepository.instance.submit(
        uid: user.uid,
        studentName: record?.fullName ?? '',
        studentId: record?.studentId ?? '',
        category: _category!,
        description: _description.text,
      );
      if (!mounted) return;
      _description.clear();
      setState(() {
        _category = null;
        _sending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report sent to Guidance Personnel.')),
      );
    } on CommunityException catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: const Text('Emergency Support'),
            ),
      body: LnuPageLayout(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (MediaQuery.sizeOf(context).width >= 700) ...[
              const LnuSectionHeader(title: 'Report a concern'),
              const SizedBox(height: 16),
            ],
            const Text(
              'Guidance Personnel will see your name, Student ID and this report.',
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D6),
                border: Border.all(color: const Color(0xFFE9D5A3)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'This is not an emergency hotline and may not be read immediately. If you or someone else is in immediate danger, contact local emergency services or a trusted person directly.',
                style: TextStyle(color: AppColors.darkMaroon),
              ),
            ),
            const SizedBox(height: 20),
            LnuCard(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      itemHeight: null,
                      selectedItemBuilder: (context) => [
                        for (final c in EmergencyReportDemoData.categories)
                          Text(c, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Concern category',
                        prefixIcon: Icon(Symbols.category_rounded),
                      ),
                      items: [
                        for (final c in EmergencyReportDemoData.categories)
                          DropdownMenuItem(
                            value: c,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(c),
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                      validator: (v) =>
                          v == null ? 'Choose a concern category.' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      minLines: 4,
                      maxLines: 8,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) => (v == null || v.trim().length < 10)
                          ? 'Please describe the concern (at least 10 characters).'
                          : null,
                    ),
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    FilledButton.icon(
                      onPressed: _sending ? null : _submit,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Symbols.send_rounded),
                      label: Text(_sending ? 'Sending…' : 'Submit report'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const LnuSectionHeader(title: 'Your reports'),
            const SizedBox(height: 12),
            ValueListenableBuilder<List<EmergencyReport>>(
              valueListenable: LiveSession.emergencyReports,
              builder: (context, reports, _) {
                if (reports.isEmpty) {
                  return const LnuCard(
                    child: Text('You have not sent any reports.'),
                  );
                }
                return Column(
                  children: [
                    for (final r in reports) ...[
                      LnuCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.category,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  EmergencyReport.statusLabel(r.status),
                                  style: TextStyle(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (r.createdAt != null)
                              Text(
                                formatShortDateTime(r.createdAt!),
                                style: TextStyle(
                                  color: palette.muted,
                                  fontSize: 12,
                                ),
                              ),
                            const SizedBox(height: 8),
                            Text(r.description),
                            if (r.followUpNote.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Guidance note: ${r.followUpNote}',
                                style: TextStyle(color: palette.primary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
