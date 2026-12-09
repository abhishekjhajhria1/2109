/// Where your AI comes from, and the key that pays for it (ADR-0070).
///
/// Two screens in one sheet: pick a provider, then paste a key. Nothing is
/// kept until both are answered, and **the address is checked by the core
/// before anything is saved** — so "that address would send your key over the
/// open internet" is said while the reader is still looking at it, rather than
/// the first time they ask a question.
///
/// The key goes to the phone's keystore and never into the op log, which is
/// exported and merged onto other devices. The sheet says which of those two
/// places it ended up in, because on a desktop there is no keystore and
/// implying otherwise would be a lie about somebody's secret.
library;

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

import '../core/ai.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/horizon.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';

/// Opens the choice of provider and key, grown out of [origin].
void showAssistant(BuildContext origin) {
  showFormSheet(
    origin,
    title: 'Your own AI',
    form: (BuildContext c) => const AssistantSheet(),
  );
}

/// What is in use and what can be done to it; or the providers to choose
/// from; or, once one is chosen, its key - a form whose *Keep it* is
/// checked by the core before anything is saved.
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key, this.offered, this.use});

  /// The providers, in place of the core's, in a test.
  final List<AiProvider>? offered;

  /// The keeping, in place of the core's check and the keystore, in a
  /// test. A refusal throws [BrainError], as the core's check does.
  final Future<void> Function(AiSetup wanted, String key)? use;

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet> {
  final TextEditingController _key = TextEditingController();
  final TextEditingController _model = TextEditingController();
  final TextEditingController _address = TextEditingController();

  /// The provider being set up, or null while one is being chosen.
  AiProvider? _chosen;

  /// What the core said was wrong, shown where it happened.
  String? _trouble;

  bool _working = false;

  /// Set while the reader is choosing a replacement, so the settled panel does
  /// not draw over the list they just asked for.
  bool _replacing = false;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Assistant? assistant = host?.assistant;
    final AiSetup? setup = assistant?.setup;
    final AiProvider? chosen = _chosen;
    final Brain? brain = host?.brain;
    final List<AiProvider>? offered = widget.offered;

    if (offered == null && (assistant == null || brain == null)) {
      return const FormSheet(
        lead: 'The core is not open yet.',
        children: <Widget>[],
      );
    }

    if (chosen == null && assistant != null && setup != null && !_replacing) {
      return _settled(p, assistant, setup);
    }

    if (chosen != null) return _form(p, chosen);

    return FormSheet(
      lead:
          'Until this app has a model of its own, it asks yours. The key '
          'stays on this phone — the app only adds it to the call.',
      children: <Widget>[_providers(offered, brain)],
    );
  }

  /// Everyone the core offers, in its order.
  Widget _providers(List<AiProvider>? given, Brain? brain) {
    final List<AiProvider> offered;
    try {
      offered = given ?? AiProvider.parseAll(brain!.aiProviders());
    } on BrainError catch (e) {
      return SheetLead(e.message);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Saekhi's own, first, when this build has it (ADR-0147): one tap,
        // no key to find.
        if (horizonBuilt && given == null)
          PaperRow(
            title: 'Saekhi Horizon',
            sub:
                'Saekhi’s own AI, free while we test: up to 30 answers a '
                'day. A short brief goes out, never your notes, and nothing '
                'you ask is kept.',
            subLines: 3,
            chevron: true,
            onTap: _working ? null : (_) => _useHorizon(),
          ),
        for (final AiProvider provider in offered)
          PaperRow(
            title: provider.name,
            sub: provider.note,
            subLines: 2,
            chevron: true,
            onTap: (_) => setState(() {
              _chosen = provider;
              _model.text = provider.model;
              _address.text = provider.baseUrl;
              _trouble = null;
            }),
          ),
      ],
    );
  }

  /// The key, and whatever else this provider leaves to the reader.
  Widget _form(Paper p, AiProvider provider) {
    final bool needsAddress = provider.baseUrl.isEmpty;
    final String? trouble = _trouble;
    return FormSheet(
      lead: provider.note,
      foot: FormFoot(
        save: _working ? 'Keeping it…' : 'Keep it',
        onSave: _working ? null : () => _keep(provider),
        also: QuietButton(
          label: 'Someone else',
          onTap: () => setState(() {
            _chosen = null;
            _trouble = null;
          }),
        ),
      ),
      children: <Widget>[
        PaperBox(
          label: 'Asking',
          value: provider.name,
          sub: provider.keyAt.isEmpty ? null : 'Get a key at ${provider.keyAt}',
        ),
        PaperField(
          controller: _key,
          label: 'Key',
          hint: 'Paste the key',
          autofocus: true,
          capitalization: TextCapitalization.none,
        ),
        PaperField(
          controller: _model,
          label: 'Model',
          hint: 'Which model',
          capitalization: TextCapitalization.none,
        ),
        if (needsAddress)
          PaperField(
            controller: _address,
            label: 'Address',
            hint: 'https://…/v1',
            capitalization: TextCapitalization.none,
          ),
        if (trouble != null)
          Text(trouble, style: PaperType.body.copyWith(color: p.ink)),
      ],
    );
  }

  /// What is already set up, and the two things that can be done to it.
  Widget _settled(Paper p, Assistant assistant, AiSetup setup) {
    return FormSheet(
      children: <Widget>[
        PaperBox(
          label: assistant.onHorizon ? 'Saekhi Horizon' : 'In use',
          value: assistant.onHorizon
              ? 'Saekhi’s own AI'
              : '${setup.provider} · ${setup.model}',
          sub: assistant.onHorizon
              ? 'Free while we test, up to 30 answers a day'
              : null,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              assistant.onHorizon
                  ? 'A short brief goes out for each answer, never your notes. '
                        'Saekhi keeps nothing you ask, only a count of answers '
                        'per day.'
                  : assistant.storedSafely
                  ? 'The key is held in this phone’s keystore, and never in '
                        'your log.'
                  : 'The key is held in a file on this device, and never in '
                        'your log. Nothing here can encrypt it.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: PaperSpace.s3),
            PaperRow(
              title: assistant.onHorizon ? 'Use another AI' : 'Replace the key',
              sub: assistant.onHorizon
                  ? 'A key of your own instead'
                  : 'Or choose somewhere else to ask',
              chevron: true,
              onTap: (_) => setState(() {
                _chosen = null;
                _key.clear();
                _trouble = null;
                // Leaving `setup` in place would draw this same panel again;
                // the list is what "replace" means.
                _replacing = true;
              }),
            ),
            PaperRow(
              title: assistant.onHorizon ? 'Turn Horizon off' : 'Forget it',
              sub: assistant.onHorizon
                  ? 'And forget what it answered on this phone'
                  : 'The key and everything it answered',
              rule: false,
              onTap: (_) => _forget(assistant),
            ),
          ],
        ),
      ],
    );
  }

  /// Saekhi Horizon: the install id stands where a key would, and the relay
  /// holds the real one.
  Future<void> _useHorizon() async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Brain? brain = host?.brain;
    final Assistant? assistant = host?.assistant;
    if (brain == null || assistant == null) return;
    setState(() {
      _working = true;
      _trouble = null;
    });
    try {
      brain.aiCheck(horizonSetup.endpoint);
      await assistant.use(horizonSetup, await assistant.install());
      if (!mounted) return;
      sheetDone(context, null);
    } on BrainError catch (e) {
      if (!mounted) return;
      Feel.refused();
      setState(() {
        _trouble = e.message;
        _working = false;
      });
    }
  }

  Future<void> _keep(AiProvider provider) async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Brain? brain = host?.brain;
    final Assistant? assistant = host?.assistant;
    final Future<void> Function(AiSetup, String)? use = widget.use;
    if (use == null && (brain == null || assistant == null)) return;

    final String model = _model.text.trim().isEmpty
        ? provider.model
        : _model.text.trim();
    final String address = _address.text.trim().isEmpty
        ? provider.baseUrl
        : _address.text.trim();

    final bool haveKey =
        _key.text.trim().isNotEmpty || (await assistant?.ready ?? false);
    if (!mounted) return;
    if (!haveKey) {
      Feel.refused();
      setState(() => _trouble = 'Paste a key first.');
      return;
    }

    setState(() {
      _working = true;
      _trouble = null;
    });

    final AiSetup wanted = AiSetup(
      provider: provider.id,
      dialect: provider.dialect,
      baseUrl: address,
      model: model,
    );

    try {
      if (use != null) {
        await use(wanted, _key.text);
      } else {
        // The core decides whether this is somewhere a key may go.
        brain!.aiCheck(wanted.endpoint);
        await assistant!.use(wanted, _key.text);
      }
      if (!mounted) return;
      _key.clear();
      sheetDone(context, null);
    } on BrainError catch (e) {
      if (!mounted) return;
      Feel.refused();
      setState(() {
        _trouble = e.message;
        _working = false;
      });
    }
  }

  Future<void> _forget(Assistant assistant) async {
    await assistant.forget();
    if (!mounted) return;
    sheetDone(context, null);
  }
}
