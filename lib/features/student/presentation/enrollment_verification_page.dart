import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../core/live/student_load.dart';
import '../../../core/live/student_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../../shared/widgets/lnu_verification_badge.dart';
import '../../../shared/widgets/student_load_preview.dart';

typedef PickedStudentLoad = ({Uint8List bytes, String name});

class EnrollmentVerificationPage extends StatefulWidget {
  const EnrollmentVerificationPage({
    super.key,
    this.onSignOut,
    this.onEditProfile,
  });
  final VoidCallback? onSignOut;
  final VoidCallback? onEditProfile;

  static Future<PickedStudentLoad?> Function() documentPicker = _pickDocument;
  static Future<PickedStudentLoad?> _pickDocument() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: studentLoadExtensions,
    );
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > studentLoadMaxBytes) {
      throw const StudentRepositoryException(
        'Choose a file no larger than 5 MB.',
      );
    }
    return (bytes: await file.readAsBytes(), name: file.name);
  }

  @override
  State<EnrollmentVerificationPage> createState() =>
      _EnrollmentVerificationPageState();
}

class _EnrollmentVerificationPageState
    extends State<EnrollmentVerificationPage> {
  PickedStudentLoad? _picked;
  String? _error;
  bool _submitting = false;
  bool _dragging = false;

  void _select(PickedStudentLoad picked) {
    final problem = validateStudentLoad(picked.name, picked.bytes);
    setState(() {
      _error = problem;
      _picked = problem == null ? picked : null;
    });
  }

  Future<void> _choose() async {
    try {
      final picked = await EnrollmentVerificationPage.documentPicker();
      if (picked != null && mounted) _select(picked);
    } on StudentRepositoryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      debugPrint('Could not select Student Load: $error');
      if (mounted) {
        setState(() => _error = 'Could not open the file. Try again.');
      }
    }
  }

  Future<void> _drop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    if (_submitting) return;
    if (details.files.length != 1) {
      setState(() => _error = 'Choose one file at a time.');
      return;
    }
    try {
      final file = details.files.single;
      if (await file.length() > studentLoadMaxBytes) {
        throw const StudentRepositoryException(
          'Choose a file no larger than 5 MB.',
        );
      }
      final bytes = await file.readAsBytes();
      if (mounted) _select((bytes: bytes, name: file.name));
    } on StudentRepositoryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      debugPrint('Could not read dropped Student Load: $error');
      if (mounted) {
        setState(() => _error = 'Could not open the file. Try again.');
      }
    }
  }

  Future<void> _submit() async {
    final picked = _picked;
    if (picked == null || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (LiveSession.isLive) {
        await StudentRepository.instance.submitStudentLoad(
          LiveSession.user!,
          picked.bytes,
          picked.name,
        );
      } else if (!EnrollmentVerificationDemoData.submit(
        EnrollmentVerificationDemoData.currentStudentId,
        picked.bytes,
        picked.name,
      )) {
        throw const StudentRepositoryException(
          'A request is already pending or approved.',
        );
      }
      if (mounted) {
        setState(() => _picked = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LiveSession.isLive
                  ? 'Student Load submitted for verification.'
                  : 'Demo submission complete. No document was sent.',
            ),
          ),
        );
      }
    } on StudentRepositoryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Inside the phone shell the shell bar already shows the page title, so
    // the page keeps a single heading instead of repeating it in an app bar.
    final inShell = LnuShellScope.hidesAppBar(context);
    return Scaffold(
      appBar: inShell
          ? null
          : AppBar(
              automaticallyImplyLeading: widget.onSignOut == null,
              actions: [
                if (widget.onSignOut != null)
                  TextButton(
                    onPressed: _submitting ? null : widget.onSignOut,
                    child: const Text('Sign out'),
                  ),
              ],
            ),
      body: ValueListenableBuilder<Map<String, EnrollmentRequest>>(
        valueListenable: EnrollmentVerificationDemoData.requests,
        builder: (context, _, _) {
          final request = EnrollmentVerificationDemoData.forStudent(
            EnrollmentVerificationDemoData.currentStudentId,
          );
          final legacyPending =
              LiveSession.isLive &&
              request.status == EnrollmentStatus.pending &&
              request.loadFileName == null;
          final canUpload =
              request.status == EnrollmentStatus.notSubmitted ||
              request.status == EnrollmentStatus.rejected ||
              legacyPending;
          return LnuPageLayout(
            maxWidth: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!inShell) ...[
                  const LnuSectionHeader(title: 'Enrollment Verification'),
                  const SizedBox(height: 16),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.fact_check_outlined,
                        color: palette.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Submit your official Student Load for review by Guidance Personnel.',
                            style: TextStyle(color: palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!LiveSession.isLive)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text(
                      'Demo Mode: no document is uploaded or reviewed.',
                    ),
                  ),
                const SizedBox(height: 24),
                LnuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Verification status',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          LnuVerificationBadge(status: request.status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        legacyPending
                            ? 'A Student Load is required before your request can be approved.'
                            : switch (request.status) {
                                EnrollmentStatus.notSubmitted => 'Upload your Student Load to begin verification.',
                                EnrollmentStatus.pending => 'Your Student Load is awaiting Guidance review.',
                                EnrollmentStatus.verified =>
                                  'Your enrollment has been approved.',
                                EnrollmentStatus.rejected => 'Please upload a corrected Student Load and submit it again.',
                              },
                      ),
                      if (request.rejectionReason != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Rejection reason: ${request.rejectionReason}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _progress(request.status, legacyPending),
                const SizedBox(height: 16),
                if (canUpload)
                  _uploadCard()
                else if (request.loadFileName != null)
                  _submittedCard(request),
                if (widget.onEditProfile != null && canUpload && !legacyPending)
                  TextButton(
                    onPressed: _submitting ? null : widget.onEditProfile,
                    child: const Text('Edit my information'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _progress(EnrollmentStatus status, bool legacyPending) {
    final submitted = status != EnrollmentStatus.notSubmitted && !legacyPending;
    final reviewed =
        status == EnrollmentStatus.verified ||
        status == EnrollmentStatus.rejected;
    final steps = [
      ('Submitted', submitted),
      ('Under Review', submitted),
      (status == EnrollmentStatus.rejected ? 'Rejected' : 'Approved', reviewed),
    ];
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verification progress',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              for (var i = 0; i < steps.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: steps[i].$2
                          ? context.palette.primary
                          : context.palette.border,
                      child: steps[i].$2
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 17,
                            )
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: context.palette.text,
                                fontSize: 12,
                              ),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Text(steps[i].$1),
                    if (i < steps.length - 1) ...[
                      const SizedBox(width: 12),
                      Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: context.palette.muted,
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uploadCard() {
    final palette = context.palette;
    final selected = _picked;
    Widget dropArea = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: _dragging ? .12 : .035),
        border: Border.all(color: palette.primary.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_upload_outlined, size: 38, color: palette.primary),
          const SizedBox(height: 8),
          Text(
            kIsWeb
                ? 'Drag and drop your Student Load here'
                : 'Choose your Student Load',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text('PDF, JPG, JPEG or PNG · Maximum 5 MB'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _submitting ? null : _choose,
            icon: const Icon(Icons.attach_file),
            label: Text(
              selected == null ? 'Choose Student Load' : 'Replace file',
            ),
          ),
        ],
      ),
    );
    if (kIsWeb) {
      dropArea = DropTarget(
        onDragDone: _drop,
        onDragEntered: (_) {
          if (!_submitting) setState(() => _dragging = true);
        },
        onDragExited: (_) => setState(() => _dragging = false),
        child: dropArea,
      );
    }
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Document upload',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Make sure your official Student Load is clear and readable.',
          ),
          const SizedBox(height: 16),
          dropArea,
          if (selected != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.insert_drive_file_outlined, color: palette.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        _fileSize(selected.bytes.length),
                        style: TextStyle(color: palette.muted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                          _picked = null;
                          _error = null;
                        }),
                  child: const Text('Remove'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 500),
                child: StudentLoadPreview(
                  bytes: selected.bytes,
                  fileName: selected.name,
                ),
              ),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_submitting) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            const Text(
              'Uploading and saving securely. Please keep this page open.',
            ),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: selected == null || _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(
              _submitting
                  ? 'Submitting…'
                  : _error != null && selected != null
                  ? 'Retry submission'
                  : 'Submit for Verification',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  String _fileSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';

  Widget _submittedCard(EnrollmentRequest request) => LnuCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Submitted Student Load',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(request.loadFileName!),
        const SizedBox(height: 12),
        if (request.loadDocument != null)
          StudentLoadPreview(
            bytes: request.loadDocument!,
            fileName: request.loadFileName!,
          )
        else if (LiveSession.isLive)
          ValueListenableBuilder<Map<String, String>>(
            valueListenable: LiveSession.loadErrors,
            builder: (context, errors, _) {
              final record = LiveSession.roster.value.firstOrNull;
              final error = errors[record?.uid];
              return Column(
                children: [
                  Text(error ?? 'Loading Student Load…'),
                  if (error != null && record != null)
                    TextButton(
                      onPressed: () => LiveSession.ensureStudentLoad(record),
                      child: const Text('Try again'),
                    ),
                ],
              );
            },
          ),
      ],
    ),
  );
}
