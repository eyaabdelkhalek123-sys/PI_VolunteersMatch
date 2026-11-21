import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/user.dart';
import '../auth/auth_provider.dart';

/// Modifier mon profil : champs selon le rôle, photo/logo, mot de passe.
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final AppUser _user;
  late final Map<String, TextEditingController> _c;
  DateTime? _birth;
  bool _saving = false;
  bool _photoBusy = false;

  @override
  void initState() {
    super.initState();
    _user = ref.read(authProvider).user!;
    _c = {
      'first_name': TextEditingController(text: _user.firstName),
      'last_name': TextEditingController(text: _user.lastName),
      'phone': TextEditingController(text: _user.phone),
      'city': TextEditingController(text: _user.city),
      'skills': TextEditingController(text: _user.skills),
      'organization_name': TextEditingController(text: _user.organizationName),
      'address': TextEditingController(text: _user.address),
      'registration_number':
      TextEditingController(text: _user.registrationNumber),
      'domains': TextEditingController(text: _user.domains),
      'website': TextEditingController(text: _user.website),
      'description': TextEditingController(text: _user.description),
    };
    _birth = DateTime.tryParse(_user.birthDate);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String label, IconData icon,
      {String? Function(String?)? validator,
        TextInputType? type,
        int maxLines = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: _c[key],
          keyboardType: type,
          maxLines: maxLines,
          validator: validator,
          decoration: InputDecoration(
              labelText: label,
              prefixIcon: maxLines == 1 ? Icon(icon) : null),
        ),
      );

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 900, imageQuality: 85);
      if (file == null) return;
      setState(() => _photoBusy = true);
      final bytes = await file.readAsBytes();
      await ref.read(authProvider.notifier).uploadPhoto(
          bytes, file.name.isEmpty ? 'photo.jpg' : file.name);
      if (mounted) showSnack(context, 'Photo mise à jour.');
    } catch (e) {
      if (mounted) {
        showSnack(context, e is ApiException ? e.message : parseError(e),
            error: true);
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _photoBusy = true);
    try {
      await ref.read(authProvider.notifier).removePhoto();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _pickBirth() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(2000),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _birth = d);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    String v(String k) => _c[k]!.text.trim();
    final data = <String, dynamic>{
      'first_name': v('first_name'),
      'last_name': v('last_name'),
      'phone': v('phone'),
      'city': v('city'),
      if (_user.isParticipant) ...{
        'skills': v('skills'),
        'birth_date': _birth == null ? null : isoDate(_birth!),
      },
      if (_user.isAssociation) ...{
        'organization_name': v('organization_name'),
        'address': v('address'),
        'registration_number': v('registration_number'),
        'domains': v('domains'),
        'website': v('website'),
        'description': v('description'),
      },
    };
    try {
      await ref.read(authProvider.notifier).updateProfile(data);
      if (!mounted) return;
      showSnack(context, 'Profil enregistré.');
      context.pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (done == true && mounted) {
      showSnack(context, 'Mot de passe modifié.');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Écoute pour rafraîchir l'avatar après envoi de la photo
    final user = ref.watch(authProvider).user ?? _user;
    final isAsso = user.isAssociation;

    return Scaffold(
      appBar: AppBar(title: const Text('Modifier mon profil')),
      body: PageBody(
        maxWidth: 640,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        UserAvatar(user: user, radius: 48),
                        if (_photoBusy)
                          const CircularProgressIndicator(strokeWidth: 3),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: _photoBusy ? null : _pickPhoto,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(isAsso ? 'Changer le logo' : 'Changer la photo'),
                        ),
                        if (user.photoUrl.isNotEmpty)
                          TextButton.icon(
                            onPressed: _photoBusy ? null : _removePhoto,
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: AppColors.danger),
                            label: const Text('Supprimer',
                                style: TextStyle(color: AppColors.danger)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isAsso)
                _field('organization_name', 'Nom de l’association',
                    Icons.apartment_rounded,
                    validator: (v) =>
                        Validators.required(v, 'Le nom de l’association')),
              _field('first_name', isAsso ? 'Prénom du responsable' : 'Prénom',
                  Icons.person_outline_rounded),
              _field('last_name', isAsso ? 'Nom du responsable' : 'Nom',
                  Icons.person_outline_rounded),
              _field('phone', 'Téléphone', Icons.phone_outlined,
                  type: TextInputType.phone, validator: Validators.phone),
              _field('city', 'Ville', Icons.location_on_outlined,
                  validator: (v) => Validators.required(v, 'La ville')),
              if (user.isParticipant) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        alignment: Alignment.centerLeft),
                    onPressed: _pickBirth,
                    icon: const Icon(Icons.cake_outlined),
                    label: Text(_birth == null
                        ? 'Date de naissance'
                        : 'Né(e) le ${fmtDate(_birth!)}'),
                  ),
                ),
                _field('skills', 'Compétences (séparées par des virgules)',
                    Icons.psychology_outlined),
              ],
              if (isAsso) ...[
                _field('address', 'Adresse', Icons.place_outlined),
                _field('registration_number', 'N° d’enregistrement',
                    Icons.badge_outlined),
                _field('domains', 'Domaines d’action (séparés par des virgules)',
                    Icons.category_outlined),
                _field('website', 'Site web', Icons.link_rounded,
                    type: TextInputType.url, validator: Validators.url),
                _field('description', 'Description', Icons.notes_rounded,
                    maxLines: 4),
              ],
              PrimaryButton(
                  label: 'Enregistrer', onPressed: _save, loading: _saving),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _changePassword,
                icon: const Icon(Icons.lock_outline_rounded),
                label: const Text('Changer le mot de passe'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordDialog extends ConsumerStatefulWidget {
  const _PasswordDialog();

  @override
  ConsumerState<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends ConsumerState<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).changePassword(_old.text, _new.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Changer le mot de passe'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PasswordField(
                  controller: _old,
                  label: 'Mot de passe actuel',
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Le mot de passe actuel est obligatoire'
                      : null,
                ),
                const SizedBox(height: 14),
                PasswordField(
                  controller: _new,
                  label: 'Nouveau mot de passe',
                  validator: Validators.password,
                ),
                const SizedBox(height: 14),
                PasswordField(
                  controller: _confirm,
                  label: 'Confirmer le nouveau mot de passe',
                  action: TextInputAction.done,
                  onSubmitted: _submit,
                  validator: (v) =>
                  v != _new.text ? 'Les mots de passe diffèrent' : null,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!,
                        style: const TextStyle(
                            color: AppColors.danger, fontSize: 13)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _loading ? null : _submit,
          child: const Text('Modifier'),
        ),
      ],
    );
  }
}
