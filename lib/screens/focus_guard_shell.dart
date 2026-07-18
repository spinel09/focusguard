import 'dart:async';

import 'package:flutter/material.dart';

import '../models/focus_models.dart';
import '../services/focus_guard_store.dart';

class FocusGuardShell extends StatefulWidget {
  const FocusGuardShell({super.key});

  @override
  State<FocusGuardShell> createState() => _FocusGuardShellState();
}

class _FocusGuardShellState extends State<FocusGuardShell>
    with WidgetsBindingObserver {
  late final FocusGuardStore store;
  int index = 0;
  String search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store = FocusGuardStore()..addListener(_refresh);
    store.initialize();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.refreshPermissionsAndUsage();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(_refresh);
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _Dashboard(store: store, onShowApps: () => setState(() => index = 1)),
      _AppsPage(
        store: store,
        search: search,
        onSearch: (value) => setState(() => search = value),
        onEdit: _editRule,
      ),
      _WebsitesPage(store: store),
      _StatsPage(store: store),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Row(
          children: [
            _ShieldLogo(),
            SizedBox(width: 11),
            Text('FocusGuard', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: store.refresh,
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: store.loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: IndexedStack(index: index, children: pages),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield_rounded),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.apps_rounded),
            selectedIcon: Icon(Icons.app_blocking_rounded),
            label: 'Applications',
          ),
          NavigationDestination(
            icon: Icon(Icons.language_rounded),
            selectedIcon: Icon(Icons.gpp_bad_rounded),
            label: 'Sites',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            selectedIcon: Icon(Icons.query_stats_rounded),
            label: 'Rapports',
          ),
        ],
      ),
    );
  }

  Future<void> _editRule(InstalledApp app) async {
    var rule = store.rules[app.packageName];
    if (rule == null) {
      await store.toggleApp(app, true);
      rule = store.rules[app.packageName];
    }
    if (!mounted || rule == null) return;
    final updated = await showModalBottomSheet<BlockRule>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101624),
      builder: (_) => _RuleEditor(rule: rule!),
    );
    if (updated != null) await store.updateRule(updated);
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.store, required this.onShowApps});
  final FocusGuardStore store;
  final VoidCallback onShowApps;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6D28D9), Color(0xFF312E81)],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.enabled
                          ? 'Protection active'
                          : 'Protection en pause',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${store.protectedCount} élément${store.protectedCount > 1 ? 's' : ''} sous contrôle',
                      style: const TextStyle(color: Color(0xFFD8B4FE)),
                    ),
                  ],
                ),
              ),
              Switch(value: store.enabled, onChanged: store.setEnabled),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const _SectionTitle('Autorisations Android'),
        _PermissionCard(
          icon: Icons.accessibility_new_rounded,
          title: 'Service de blocage',
          subtitle:
              'Détecte uniquement les applications et domaines que tu as choisis.',
          granted: store.accessibilityAccess,
          onTap: store.openAccessibilitySettings,
        ),
        _PermissionCard(
          icon: Icons.insights_rounded,
          title: 'Accès aux statistiques',
          subtitle:
              'Mesure le temps utilisé pour appliquer les limites quotidiennes.',
          granted: store.usageAccess,
          onTap: store.openUsageSettings,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                value: '${store.rules.length}',
                label: 'apps bloquées',
                icon: Icons.app_blocking_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                value: '${store.websites.length}',
                label: 'sites bloqués',
                icon: Icons.public_off_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _SectionTitle('Règles actives'),
        if (store.rules.isEmpty)
          _EmptyCard(
            title: 'Aucune application sélectionnée',
            actionLabel: 'Choisir des applications',
            onAction: onShowApps,
          )
        else
          ...store.rules.values
              .take(4)
              .map(
                (rule) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: const CircleAvatar(
                    child: Icon(Icons.lock_clock_rounded),
                  ),
                  title: Text(
                    rule.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_ruleSummary(rule)),
                ),
              ),
        if (store.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              store.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

class _AppsPage extends StatelessWidget {
  const _AppsPage({
    required this.store,
    required this.search,
    required this.onSearch,
    required this.onEdit,
  });
  final FocusGuardStore store;
  final String search;
  final ValueChanged<String> onSearch;
  final ValueChanged<InstalledApp> onEdit;

  @override
  Widget build(BuildContext context) {
    final query = search.trim().toLowerCase();
    final visible = store.apps
        .where(
          (app) =>
              app.name.toLowerCase().contains(query) ||
              app.packageName.contains(query),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: TextField(
            onChanged: onSearch,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Rechercher une application',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              Text(
                '${store.rules.length} sélectionnée${store.rules.length > 1 ? 's' : ''}',
                style: const TextStyle(
                  color: Color(0xFFA78BFA),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${visible.length} applications',
                style: const TextStyle(color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(child: Text('Aucune application trouvée'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (context, index) {
                    final app = visible[index];
                    final selected = store.rules.containsKey(app.packageName);
                    return ListTile(
                      onTap: () =>
                          selected ? onEdit(app) : store.toggleApp(app, true),
                      leading: _AppIcon(app: app),
                      title: Text(
                        app.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        selected
                            ? _ruleSummary(store.rules[app.packageName]!)
                            : '${_duration(app.usage)} aujourd’hui',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selected)
                            IconButton(
                              onPressed: () => onEdit(app),
                              icon: const Icon(Icons.tune_rounded),
                              tooltip: 'Modifier la règle',
                            ),
                          Switch(
                            value: selected,
                            onChanged: (value) => store.toggleApp(app, value),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _WebsitesPage extends StatelessWidget {
  const _WebsitesPage({required this.store});
  final FocusGuardStore store;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        const Text(
          'Sites bloqués',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'FocusGuard vérifie la barre d’adresse des navigateurs compatibles lorsque le service de blocage est activé.',
          style: TextStyle(color: Color(0xFF94A3B8), height: 1.4),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => _addWebsite(context),
          icon: const Icon(Icons.add_link_rounded),
          label: const Text('Ajouter un domaine'),
        ),
        const SizedBox(height: 18),
        if (store.websites.isEmpty)
          const _EmptyCard(title: 'Aucun site bloqué')
        else
          ...store.websites.map(
            (domain) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.language_rounded),
                ),
                title: Text(domain),
                subtitle: const Text(
                  'Bloqué dans Chrome, Edge, Firefox, Brave, Opera et Samsung Internet',
                ),
                trailing: IconButton(
                  onPressed: () => store.removeWebsite(domain),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          color: const Color(0xFF172036),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.privacy_tip_outlined, color: Color(0xFFA78BFA)),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'La détection Web reste locale : aucune adresse visitée n’est enregistrée ni envoyée sur Internet.',
                    style: TextStyle(height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _addWebsite(BuildContext context) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ajouter un site'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'exemple.com',
            prefixIcon: Icon(Icons.public_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    final added = await store.addWebsite(value);
    if (!added && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Entre un domaine valide qui n’est pas déjà présent.'),
        ),
      );
    }
  }
}

class _StatsPage extends StatelessWidget {
  const _StatsPage({required this.store});
  final FocusGuardStore store;

  @override
  Widget build(BuildContext context) {
    final used = store.apps.where((app) => app.usageMilliseconds > 0).toList()
      ..sort((a, b) => b.usageMilliseconds.compareTo(a.usageMilliseconds));
    final maxUsage = used.isEmpty ? 1 : used.first.usageMilliseconds;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        const Text(
          'Rapport du jour',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          '${_duration(Duration(milliseconds: store.totalUsageMilliseconds))} de temps d’écran mesuré',
          style: const TextStyle(color: Color(0xFF94A3B8)),
        ),
        const SizedBox(height: 20),
        if (!store.usageAccess)
          _EmptyCard(
            title: 'Autorise les statistiques pour afficher le rapport',
            actionLabel: 'Ouvrir les réglages',
            onAction: store.openUsageSettings,
          )
        else if (used.isEmpty)
          const _EmptyCard(title: 'Aucune utilisation enregistrée aujourd’hui')
        else
          ...used.take(20).map((app) {
            final rule = store.rules[app.packageName];
            final progress = app.usageMilliseconds / maxUsage;
            return Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: Row(
                children: [
                  _AppIcon(app: app, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                app.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              _duration(app.usage),
                              style: const TextStyle(color: Color(0xFFC4B5FD)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        LinearProgressIndicator(
                          value: progress.clamp(0, 1),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        if (rule?.limitEnabled == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              'Limite : ${rule!.dailyLimitMinutes} min',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({required this.rule});
  final BlockRule rule;

  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  late bool scheduleEnabled;
  late bool limitEnabled;
  late int startMinutes;
  late int endMinutes;
  late int dailyLimit;
  late List<int> days;
  late final TextEditingController messageController;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    scheduleEnabled = rule.scheduleEnabled;
    limitEnabled = rule.limitEnabled;
    startMinutes = rule.startMinutes;
    endMinutes = rule.endMinutes;
    dailyLimit = rule.dailyLimitMinutes;
    days = [...rule.days];
    messageController = TextEditingController(text: rule.message);
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const dayNames = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.rule.name,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            Text(
              widget.rule.packageName,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
            const SizedBox(height: 20),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: scheduleEnabled,
              onChanged: (value) => setState(() => scheduleEnabled = value),
              title: const Text('Bloquer pendant une plage horaire'),
              subtitle: const Text(
                'L’application sera inaccessible les jours et heures sélectionnés.',
              ),
            ),
            if (scheduleEnabled) ...[
              Row(
                children: [
                  Expanded(
                    child: _TimeButton(
                      label: 'Début',
                      minutes: startMinutes,
                      onTap: () => _pickTime(true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TimeButton(
                      label: 'Fin',
                      minutes: endMinutes,
                      onTap: () => _pickTime(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (index) {
                  final day = index + 1;
                  final selected = days.contains(day);
                  return FilterChip(
                    label: Text(dayNames[index]),
                    selected: selected,
                    onSelected: (_) => setState(
                      () => selected ? days.remove(day) : days.add(day),
                    ),
                  );
                }),
              ),
            ],
            const Divider(height: 32),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: limitEnabled,
              onChanged: (value) => setState(() => limitEnabled = value),
              title: const Text('Limiter le temps quotidien'),
              subtitle: Text('$dailyLimit minutes maximum par jour'),
            ),
            if (limitEnabled)
              Slider(
                value: dailyLimit.toDouble(),
                min: 5,
                max: 180,
                divisions: 35,
                label: '$dailyLimit min',
                onChanged: (value) =>
                    setState(() => dailyLimit = value.round()),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: messageController,
              maxLines: 3,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Message sur l’écran de blocage',
                prefixIcon: Icon(Icons.format_quote_rounded),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  widget.rule.copyWith(
                    scheduleEnabled: scheduleEnabled,
                    limitEnabled: limitEnabled,
                    startMinutes: startMinutes,
                    endMinutes: endMinutes,
                    dailyLimitMinutes: dailyLimit,
                    days: days,
                    message: messageController.text.trim().isEmpty
                        ? widget.rule.message
                        : messageController.text.trim(),
                  ),
                ),
                icon: const Icon(Icons.save_rounded),
                label: const Text('Enregistrer la règle'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(bool start) async {
    final value = start ? startMinutes : endMinutes;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );
    if (selected == null) return;
    setState(() {
      final minutes = selected.hour * 60 + selected.minute;
      if (start) {
        startMinutes = minutes;
      } else {
        endMinutes = minutes;
      }
    });
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.minutes,
    required this.onTap,
  });
  final String label;
  final int minutes;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.schedule_rounded),
    label: Text('$label  ${_clock(minutes)}'),
  );
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: granted
            ? const Color(0xFF14532D)
            : const Color(0xFF3F2B16),
        child: Icon(
          icon,
          color: granted ? const Color(0xFF86EFAC) : const Color(0xFFFBBF24),
        ),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: granted
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80))
          : TextButton(onPressed: onTap, child: const Text('Autoriser')),
      onTap: granted ? null : onTap,
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.value,
    required this.label,
    required this.icon,
  });
  final String value;
  final String label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFA78BFA)),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
          Text(label, style: const TextStyle(color: Color(0xFF94A3B8))),
        ],
      ),
    ),
  );
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.app, this.size = 48});
  final InstalledApp app;
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .22),
    child: app.icon == null
        ? Container(
            width: size,
            height: size,
            color: const Color(0xFF252E42),
            child: const Icon(Icons.android_rounded),
          )
        : Image.memory(
            app.icon!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.title, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(
            Icons.hourglass_empty_rounded,
            size: 38,
            color: Color(0xFF64748B),
          ),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center),
          if (onAction != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
  );
}

class _ShieldLogo extends StatelessWidget {
  const _ShieldLogo();
  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFA78BFA), Color(0xFF6D28D9)],
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Icon(Icons.shield_rounded, size: 23),
  );
}

String _duration(Duration value) {
  if (value.inHours > 0) {
    return '${value.inHours} h ${value.inMinutes.remainder(60)} min';
  }
  return '${value.inMinutes} min';
}

String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

String _ruleSummary(BlockRule rule) {
  final parts = <String>[];
  if (rule.scheduleEnabled) {
    parts.add('${_clock(rule.startMinutes)}–${_clock(rule.endMinutes)}');
  }
  if (rule.limitEnabled) parts.add('${rule.dailyLimitMinutes} min/jour');
  return parts.isEmpty ? 'Règle désactivée' : parts.join(' • ');
}
