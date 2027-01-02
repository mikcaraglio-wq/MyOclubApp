import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/fiso_calendar.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';

/// Admin: creates draft activities from the FISO calendar file. Every foot
/// orienteering (C-O) race in the file is listed, whatever its level: the
/// filters chosen on fiso.it (levels, region, year) decide what is in it.
/// Several files can be imported one after the other.
class FisoImportScreen extends StatefulWidget {
  final String clubId;
  const FisoImportScreen({super.key, required this.clubId});

  @override
  State<FisoImportScreen> createState() => _FisoImportScreenState();
}

class _FisoImportScreenState extends State<FisoImportScreen> {
  final _repo = ActivityRepo.instance;
  List<FisoRace>? _races;
  Map<String, DateTime> _imported = {};
  final Set<String> _selected = {};
  bool _busy = false;

  Future<void> _pickFile() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'CSV', extensions: ['csv'], mimeTypes: ['text/csv']),
    ]);
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final races = parseFisoCalendar(decodeFisoFile(await file.readAsBytes()))
          .where((r) => r.discipline == 'CO')
          .toList();
      final imported = await _repo.importedRaces(widget.clubId);
      if (!mounted) return;
      final today = DateUtils.dateOnly(DateTime.now());
      setState(() {
        _races = races;
        _imported = imported;
        _selected
          ..clear()
          ..addAll([
            for (final r in races)
              if (r.canImport &&
                  !imported.containsKey(r.ref) &&
                  !r.date.isBefore(today))
                r.ref!
          ]);
      });
    } on FormatException catch (e) {
      if (mounted) showInfo(context, e.message);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      await _repo.importRaces([
        for (final r in _races!)
          if (_selected.contains(r.ref)) r.toDraft(widget.clubId, created: now)
      ]);
      if (!mounted) return;
      showInfo(context, tr('{0} drafts created.', [_selected.length]));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tile(FisoRace r) {
    final existing = _imported[r.ref];
    final String? note;
    if (!r.canImport) {
      note = tr('Cancelled, already held or not confirmed by FISO');
    } else if (existing == null) {
      note = null;
    } else if (DateUtils.isSameDay(existing, r.date)) {
      note = tr('Already imported');
    } else {
      note = tr('Already imported, but with the date {0}. '
          'Change it in the activity.', [fmtDate(existing)]);
    }
    final race = [
      r.level == null ? tr('No level') : tr('Level {0}', [r.level]),
      raceKinds[r.kind]!,
      raceFormats[r.format] ?? tr('format not recognised: set it in the draft'),
    ].join(' · ');

    return CheckboxListTile(
      value: _selected.contains(r.ref),
      onChanged: note != null || _busy
          ? null
          : (on) => setState(
              () => on == true ? _selected.add(r.ref!) : _selected.remove(r.ref)),
      title: Text(r.name),
      subtitle: Text([
        '${fmtDate(r.date)} · ${r.location}',
        race,
        if (note != null) note,
      ].join('\n')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final races = _races;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Import FISO calendar'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SelectableText(
            tr('1. Open https://www.fiso.it/gare\n'
            '2. Filter: C-O, the year and the levels you want (e.g. 3° and '
            '4° livello, or 1° and 2° for your region); tap Applica\n'
            '3. Tap "Scarica in formato csv"\n'
            '4. Choose the downloaded file here. For other levels or regions, '
            'download another file and import it too: races already imported '
            'are skipped.'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.upload_file),
            label: Text(tr('Choose file')),
            onPressed: _busy ? null : _pickFile,
          ),
          if (_busy) const LinearProgressIndicator(),
          if (races != null) ...[
            const SizedBox(height: 12),
            if (races.isEmpty)
              Text(tr('The file has no C-O races.')),
            for (final r in races) _tile(r),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || _selected.isEmpty ? null : _import,
              child: Text(tr('Create {0} drafts', [_selected.length])),
            ),
          ],
        ],
      ),
    );
  }
}
