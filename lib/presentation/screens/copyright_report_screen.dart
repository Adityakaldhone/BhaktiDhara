import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/backend_service.dart';

typedef CopyrightReportSubmitter =
    Future<String> Function(Map<String, dynamic> report);

/// "Report a copyright concern" form. Prefilled with the page and song ids;
/// it opens a private case for a person to review and never removes content
/// by itself.
class CopyrightReportScreen extends StatefulWidget {
  final String pageId;
  final String songId;
  final String videoId;
  final String pageTitle;
  final CopyrightReportSubmitter? submitter;

  const CopyrightReportScreen({
    super.key,
    required this.pageId,
    this.songId = '',
    this.videoId = '',
    this.pageTitle = '',
    this.submitter,
  });

  @override
  State<CopyrightReportScreen> createState() => _CopyrightReportScreenState();
}

class _CopyrightReportScreenState extends State<CopyrightReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _organisation = TextEditingController();
  final _workTitle = TextEditingController();
  final _description = TextEditingController();
  final _relationshipDetail = TextEditingController();
  final _supporting = TextEditingController();
  final _links = TextEditingController();

  static const _materials = {
    'lyrics': 'Lyrics / बोल',
    'roman_transliteration': 'Roman script / रोमन लिपि',
    'translation': 'Translation / अनुवाद',
    'video': 'Video',
    'whole_page': 'Whole page / पूरा पेज',
    'other': 'Other / अन्य',
  };
  static const _relationships = {
    'copyright_owner': 'I own the copyright',
    'authorised_agent': 'Authorised agent of the owner',
    'publisher': 'Publisher',
    'licensee': 'Exclusive licensee',
    'other': 'Other',
  };

  final Set<String> _selectedMaterial = {'lyrics'};
  String? _relationship;
  bool _goodFaith = false;
  bool _accurate = false;
  bool _legalNotice = false;
  bool _sending = false;
  String? _error;
  String? _caseNumber;

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _organisation,
      _workTitle,
      _description,
      _relationshipDetail,
      _supporting,
      _links,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _payload() => {
    'pageId': widget.pageId,
    if (widget.songId.isNotEmpty) 'songId': widget.songId,
    if (widget.videoId.isNotEmpty) 'videoId': widget.videoId,
    'claimantName': _name.text.trim(),
    'claimantEmail': _email.text.trim(),
    'claimantPhone': _phone.text.trim(),
    'claimantOrganisation': _organisation.text.trim(),
    'relationship': _relationship,
    'relationshipDetail': _relationshipDetail.text.trim(),
    'workTitle': _workTitle.text.trim(),
    'disputedMaterial': _selectedMaterial.toList(),
    'materialDescription': _description.text.trim(),
    'supportingInfo': _supporting.text.trim(),
    'evidenceLinks': _links.text
        .split(RegExp(r'\s+'))
        .where((l) => l.isNotEmpty)
        .take(10)
        .toList(),
    'isLegalNotice': _legalNotice,
    'goodFaith': _goodFaith,
    'accurate': _accurate,
    'lang': Localizations.localeOf(context).languageCode,
  };

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMaterial.isEmpty) {
      setState(() => _error = 'Choose what the concern is about.');
      return;
    }
    if (!_goodFaith || !_accurate) {
      setState(() => _error = 'Please confirm both statements.');
      return;
    }
    setState(() => _sending = true);
    try {
      final submit = widget.submitter ?? BackendService.submitCopyrightReport;
      final number = await submit(_payload());
      if (mounted) setState(() => _caseNumber = number);
    } on CopyrightReportException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = switch (e.statusCode) {
          429 =>
            'Too many reports from this connection. Please try again later.',
          400 => e.detail.isNotEmpty ? e.detail : 'Please check the form.',
          _ =>
            'Could not send the report. Check your connection and try again.',
        };
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not send the report. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Report a copyright concern',
          style: GoogleFonts.mukta(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(child: _caseNumber != null ? _receipt() : _form(context)),
    );
  }

  Widget _receipt() => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      key: const Key('copyright-report-receipt'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.mark_email_read_rounded, size: 40),
        const SizedBox(height: 12),
        Text(
          'Case number: $_caseNumber',
          style: GoogleFonts.mukta(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Received. A person will review your report and may contact you by '
          'email. Keep this case number. This receipt is not a decision.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  Widget _form(BuildContext context) {
    String? required(String? v, [int min = 1]) =>
        (v ?? '').trim().length < min ? 'Required' : null;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Tell us which material you believe infringes your rights. A '
            'person reviews every report; sending it does not remove anything '
            'automatically. Your contact details are kept private.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Page',
              border: OutlineInputBorder(),
            ),
            child: SelectableText(
              [
                if (widget.pageTitle.isNotEmpty) widget.pageTitle,
                'Page ID: ${widget.pageId}',
                if (widget.songId.isNotEmpty) 'Song ID: ${widget.songId}',
                if (widget.videoId.isNotEmpty) 'Video ID: ${widget.videoId}',
              ].join('\n'),
              key: const Key('copyright-report-ids'),
            ),
          ),
          const SizedBox(height: 16),
          Text('What is the concern about?', style: _label),
          Wrap(
            spacing: 6,
            children: [
              for (final e in _materials.entries)
                FilterChip(
                  label: Text(e.value),
                  selected: _selectedMaterial.contains(e.key),
                  onSelected: (on) => setState(() {
                    on
                        ? _selectedMaterial.add(e.key)
                        : _selectedMaterial.remove(e.key);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _field(
            _description,
            'Which verses or parts are disputed?',
            key: 'copyright-report-description',
            maxLines: 4,
            validator: (v) => required(v, 10),
          ),
          _field(_workTitle, 'Title of your work (optional)'),
          const SizedBox(height: 8),
          Text('Your details', style: _label),
          _field(
            _name,
            'Full name',
            key: 'copyright-report-name',
            validator: required,
          ),
          _field(
            _email,
            'Email',
            key: 'copyright-report-email',
            keyboard: TextInputType.emailAddress,
            validator: (v) =>
                RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim())
                ? null
                : 'Enter a valid email',
          ),
          _field(_phone, 'Phone (optional)', keyboard: TextInputType.phone),
          _field(_organisation, 'Organisation (optional)'),
          DropdownButtonFormField<String>(
            key: const Key('copyright-report-relationship'),
            initialValue: _relationship,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Your relationship to the work',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final e in _relationships.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _relationship = v),
            validator: (v) => v == null ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          _field(
            _relationshipDetail,
            'Details of your rights (optional)',
            maxLines: 2,
          ),
          _field(
            _supporting,
            'Supporting information (registration, publication, licence)',
            maxLines: 4,
          ),
          _field(
            _links,
            'Links to evidence (optional, one per line)',
            maxLines: 2,
          ),
          CheckboxListTile(
            value: _legalNotice,
            onChanged: (v) => setState(() => _legalNotice = v ?? false),
            title: const Text(
              'This is a formal legal notice',
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          CheckboxListTile(
            key: const Key('copyright-report-good-faith'),
            value: _goodFaith,
            onChanged: (v) => setState(() => _goodFaith = v ?? false),
            title: const Text(
              'I believe in good faith that this use is not authorised by the '
              'rights holder or the law.',
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          CheckboxListTile(
            key: const Key('copyright-report-accurate'),
            value: _accurate,
            onChanged: (v) => setState(() => _accurate = v ?? false),
            title: const Text('The information in this report is accurate.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                key: const Key('copyright-report-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('copyright-report-submit'),
            onPressed: _sending ? null : _submit,
            child: Text(_sending ? 'Sending…' : 'Send report'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  TextStyle get _label =>
      GoogleFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700);

  Widget _field(
    TextEditingController c,
    String label, {
    String? key,
    int maxLines = 1,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: key == null ? null : Key(key),
      controller: c,
      maxLines: maxLines,
      keyboardType: keyboard,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

/// Small "Report a copyright concern" link shown on song pages.
class CopyrightReportLink extends StatelessWidget {
  final String pageId;
  final String songId;
  final String videoId;
  final String pageTitle;
  final Color color;

  const CopyrightReportLink({
    super.key,
    required this.pageId,
    this.songId = '',
    this.videoId = '',
    this.pageTitle = '',
    this.color = const Color(0xFFFFE0B2),
  });

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      key: const Key('copyright-report-link'),
      style: TextButton.styleFrom(foregroundColor: color),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CopyrightReportScreen(
            pageId: pageId,
            songId: songId,
            videoId: videoId,
            pageTitle: pageTitle,
          ),
        ),
      ),
      icon: const Icon(Icons.flag_outlined, size: 16),
      label: Text(
        'Report a copyright concern',
        style: GoogleFonts.mukta(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ),
  );
}
