import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../events/events_provider.dart';

/// eventId == null : création. Sinon : modification.
class EventFormPage extends ConsumerWidget {
  const EventFormPage({super.key, this.eventId});
  final int? eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (eventId == null) return const _EventForm();
    final async = ref.watch(eventDetailProvider(eventId!));
    return async.when(
      loading: () =>
      const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(eventDetailProvider(eventId!)),
        ),
      ),
      data: (ev) => _EventForm(initial: ev),
    );
  }
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({this.initial});
  final EventItem? initial;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _location = TextEditingController();
  final _city = TextEditingController();
  final _capacity = TextEditingController(text: '10');
  final _startCtl = TextEditingController();
  final _endCtl = TextEditingController();
  int? _category;
  DateTime? _start, _end;
  bool _auto = true, _loading = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    if (e != null) {
      _title.text = e.title;
      _desc.text = e.description;
      _location.text = e.location;
      _city.text = e.city;
      _capacity.text = e.capacity.toString();
      _category = e.category;
      _start = e.start;
      _end = e.end;
      _auto = e.autoConfirm;
      _startCtl.text = fmtDateTime(e.start);
      _endCtl.text = fmtDateTime(e.end);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _location, _city, _capacity, _startCtl, _endCtl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickStart() async {
    final d = await pickDateTime(context, initial: _start);
    if (d == null) return;
    setState(() {
      _start = d;
      _startCtl.text = fmtDateTime(d);
      if (_end == null || !_end!.isAfter(d)) {
        _end = d.add(const Duration(hours: 2));
        _endCtl.text = fmtDateTime(_end!);
      }
    });
  }

  Future<void> _pickEnd() async {
    final d = await pickDateTime(context, initial: _end ?? _start);
    if (d == null) return;
    setState(() {
      _end = d;
      _endCtl.text = fmtDateTime(d);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final body = {
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'location': _location.text.trim(),
      'city': _city.text.trim(),
      'category': _category,
      'start': _start!.toUtc().toIso8601String(),
      'end': _end!.toUtc().toIso8601String(),
      'capacity': int.parse(_capacity.text.trim()),
      'auto_confirm': _auto,
    };
    try {
      final dio = ApiService.instance.dio;
      if (_editing) {
        await dio.patch('/events/${widget.initial!.id}/', data: body);
        ref.invalidate(eventDetailProvider(widget.initial!.id));
      } else {
        await dio.post('/events/', data: body);
      }
      ref.invalidate(myEventsProvider);
      if (mounted) {
        showSnack(context, _editing ? 'Événement mis à jour' : 'Événement créé');
        context.pop();
      }
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesProvider);
    final duration = (_start != null && _end != null && _end!.isAfter(_start!))
        ? _end!.difference(_start!).inMinutes / 60
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Modifier l’événement' : 'Nouvel événement'),
      ),
      body: PageBody(
        maxWidth: 640,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: cardDecoration(),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _title,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => Validators.required(v, 'Le titre'),
                    decoration: const InputDecoration(
                      labelText: 'Titre',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),
                  cats.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(parseError(e)),
                    data: (list) => list.isEmpty
                        ? const Text(
                        'Aucune catégorie disponible. Demandez à l’administrateur d’en créer.',
                        style: TextStyle(color: AppColors.danger))
                        : DropdownButtonFormField<int>(
                      initialValue: _category,
                      items: [
                        for (final c in list)
                          DropdownMenuItem(value: c.id, child: Text(c.name)),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                      validator: (v) =>
                      v == null ? 'Choisissez une catégorie' : null,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _desc,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _location,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Lieu (adresse précise)',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _city,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => Validators.required(v, 'La ville'),
                    decoration: const InputDecoration(
                      labelText: 'Ville',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _startCtl,
                    readOnly: true,
                    onTap: _pickStart,
                    validator: (_) {
                      if (_start == null) return 'Choisissez la date de début';
                      if (!_editing && _start!.isBefore(DateTime.now())) {
                        return 'La date doit être dans le futur';
                      }
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Début',
                      prefixIcon: Icon(Icons.event_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _endCtl,
                    readOnly: true,
                    onTap: _pickEnd,
                    validator: (_) {
                      if (_end == null) return 'Choisissez la date de fin';
                      if (_start != null && !_end!.isAfter(_start!)) {
                        return 'La fin doit être après le début';
                      }
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Fin',
                      prefixIcon: Icon(Icons.event_available_rounded),
                    ),
                  ),
                  if (duration != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDFA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Durée estimée : ${fmtDuration(duration)} (utilisée pour le calcul des heures de bénévolat)',
                        style: const TextStyle(
                            color: AppColors.primaryDark, fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _capacity,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      return (n == null || n < 1) ? 'Au moins 1 place' : null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Nombre de places',
                      prefixIcon: Icon(Icons.groups_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _auto,
                    onChanged: (v) => setState(() => _auto = v),
                    title: const Text('Confirmer automatiquement les inscriptions'),
                    subtitle: const Text(
                        'Désactivé : vous validerez chaque demande manuellement.'),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: _editing ? 'Enregistrer' : 'Publier l’événement',
                    onPressed: _save,
                    loading: _loading,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}