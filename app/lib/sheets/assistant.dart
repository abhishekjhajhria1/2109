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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// Opens the choice of provider and key.
void showAssistant(BuildContext context) {
  showSheet(context, (BuildContext c) => const AssistantSheet());
}

class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key});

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
    final Palette p = Skin.of(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Assistant? assistant = host?.assistant;
    final AiSetup? setup = assistant?.setup;
    final AiProvider? chosen = _chosen;

    if (assistant == null || host?.brain == null) {
      return const _Saying('The core is not open yet.');
    }

    if (chosen == null && setup != null && !_replacing) {
      return _settled(p, assistant, setup);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(chosen == null ? 'Bring your own AI' : chosen.name),
        Text(
          chosen == null
              ? 'Until this app has a model of its own, it asks yours. The key '
                    'stays on this phone — the app only adds it to the call.'
              : chosen.note,
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        if (chosen == null) _providers(host!.brain!) else ..._form(p, chosen),
      ],
    );
  }

  /// Everyone the core offers, in its order.
  Widget _providers(Brain brain) {
    final List<AiProvider> offered;
    try {
      offered = AiProvider.parseAll(brain.aiProviders());
    } on BrainError catch (e) {
      return _Saying(e.message);
    }

    return Ledger(
      children: <Widget>[
        // Saekhi's own, first, when this build has it (ADR-0147): one tap,
        // no key to find.
        if (horizonBuilt)
          AppRow(
            flat: true,
            title: 'Saekhi Horizon',
            subtitle:
                'Saekhi’s own AI, free while we test: up to 30 answers a '
                'day. A short brief goes out, never your notes, and nothing '
                'you ask is kept.',
            subtitleLines: 3,
            onTap: _working ? null : _useHorizon,
          ),
        for (final AiProvider provider in offered)
          AppRow(
            flat: true,
            title: provider.name,
            subtitle: provider.note,
            subtitleLines: 2,
            onTap: () => setState(() {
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
  List<Widget> _form(Palette p, AiProvider provider) {
    final bool needsAddress = provider.baseUrl.isEmpty;
    return <Widget>[
      if (provider.keyAt.isNotEmpty) ...<Widget>[
        Text(
          'Get a key at ${provider.keyAt}',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 12),
      ],
      Writing(
        controller: _key,
        hint: 'Paste the key',
        autofocus: true,
        capitalization: TextCapitalization.none,
      ),
      const SizedBox(height: 12),
      Writing(
        controller: _model,
        hint: 'Which model',
        capitalization: TextCapitalization.none,
      ),
      if (needsAddress) ...<Widget>[
        const SizedBox(height: 12),
        Writing(
          controller: _address,
          hint: 'https://…/v1',
          capitalization: TextCapitalization.none,
        ),
      ],
      if (_trouble != null) ...<Widget>[
        const SizedBox(height: 12),
        Text(_trouble!, style: Typo.body.copyWith(color: p.ink)),
      ],
      const SizedBox(height: 16),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: _working ? 'Keeping it…' : 'Keep it',
            subtitle: 'Checked before it is saved',
            onTap: _working ? null : () => _keep(provider),
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Someone else',
            subtitle: 'Go back to the list',
            onTap: () => setState(() {
              _chosen = null;
              _trouble = null;
            }),
          ),
        ],
      ),
    ];
  }

  /// What is already set up, and the two things that can be done to it.
  Widget _settled(Palette p, Assistant assistant, AiSetup setup) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(assistant.onHorizon ? 'Saekhi Horizon' : 'Your own AI'),
        Text(
          assistant.onHorizon
              ? 'Saekhi’s own AI · free while we test, up to 30 answers a day'
              : '${setup.provider} · ${setup.model}',
          style: Typo.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          assistant.onHorizon
              ? 'A short brief goes out for each answer, never your notes. '
                    'Saekhi keeps nothing you ask, only a count of answers '
                    'per day.'
              : assistant.storedSafely
              ? 'The key is held in this phone’s keystore, and never in your log.'
              : 'The key is held in a file on this device, and never in your log. '
                    'Nothing here can encrypt it.',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: assistant.onHorizon ? 'Use another AI' : 'Replace the key',
              subtitle: assistant.onHorizon
                  ? 'A key of your own instead'
                  : 'Or choose somewhere else to ask',
              onTap: () => setState(() {
                _chosen = null;
                _key.clear();
                _trouble = null;
                // Leaving `setup` in place would draw this same panel again;
                // the list is what "replace" means.
                _replacing = true;
              }),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: assistant.onHorizon ? 'Turn Horizon off' : 'Forget it',
              subtitle: assistant.onHorizon
                  ? 'And forget what it answered on this phone'
                  : 'The key and everything it answered',
              onTap: () => _forget(assistant),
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
      ShellScope.of(context).dismissTop();
    } on BrainError catch (e) {
      if (!mounted) return;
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
    if (brain == null || assistant == null) return;

    final String model = _model.text.trim().isEmpty
        ? provider.model
        : _model.text.trim();
    final String address = _address.text.trim().isEmpty
        ? provider.baseUrl
        : _address.text.trim();

    final bool haveKey = _key.text.trim().isNotEmpty || await assistant.ready;
    if (!mounted) return;
    if (!haveKey) {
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
      // The core decides whether this is somewhere a key may go.
      brain.aiCheck(wanted.endpoint);
      await assistant.use(wanted, _key.text);
      if (!mounted) return;
      _key.clear();
      ShellScope.of(context).dismissTop();
    } on BrainError catch (e) {
      if (!mounted) return;
      setState(() {
        _trouble = e.message;
        _working = false;
      });
    }
  }

  Future<void> _forget(Assistant assistant) async {
    await assistant.forget();
    if (!mounted) return;
    ShellScope.of(context).dismissTop();
  }
}

/// One sentence, when there is nothing to offer.
class _Saying extends StatelessWidget {
  const _Saying(this.said);

  final String said;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      const Heading('Your own AI'),
      Text(said, style: Typo.body.copyWith(color: Skin.of(context).inkSoft)),
    ],
  );
}
