import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_provider.dart';

class ContactPage extends ConsumerStatefulWidget {
  const ContactPage({super.key});

  @override
  ConsumerState<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends ConsumerState<ContactPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _first, _last, _email;
  final _message = TextEditingController();
  bool _loading = false, _sent = false;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authProvider).user;
    _first = TextEditingController(text: u?.firstName ?? '');
    _last = TextEditingController(text: u?.lastName ?? '');
    _email = TextEditingController(text: u?.email ?? '');
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ApiService.instance.dio.post('/contact/', data: {
        'first_name': _first.text.trim(),
        'last_name': _last.text.trim(),
        'email': _email.text.trim(),
        'message': _message.text.trim(),
      });
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contact')),
      body: PageBody(
        maxWidth: 560,
        child: _sent
            ? Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: EmptyState(
              icon: Icons.mark_email_read_rounded,
              title: 'Message envoyé',
              message:
              'Merci ! Votre message a été transmis à l’administrateur.',
              actionLabel: 'Retour',
              onAction: () =>
              context.canPop() ? context.pop() : context.go('/explore'),
            ),
          ),
        )
            : SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: cardDecoration(),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Écrivez-nous',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Tous les champs sont obligatoires.',
                      style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _first,
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                              Validators.required(v, 'Le prénom'),
                          decoration:
                          const InputDecoration(labelText: 'Prénom'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _last,
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                              Validators.required(v, 'Le nom'),
                          decoration:
                          const InputDecoration(labelText: 'Nom'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: Validators.email,
                    decoration: const InputDecoration(
                      labelText: 'Adresse e-mail',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _message,
                    maxLines: 6,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Le message est obligatoire';
                      }
                      return v.trim().length < 10
                          ? 'Message trop court (10 caractères minimum)'
                          : null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Message',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                      label: 'Envoyer',
                      onPressed: _send,
                      loading: _loading),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}