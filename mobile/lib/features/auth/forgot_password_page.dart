import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/widgets.dart';

/// Mot de passe oublié en 2 étapes :
/// 1) l'e-mail ; 2) les deux codes reçus par e-mail + nouveau mot de passe.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form1 = GlobalKey<FormState>();
  final _form2 = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _uid = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _uid.dispose();
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendEmail() async {
    if (!_form1.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ApiService.instance.dio
          .post('/auth/forgot-password/', data: {'email': _email.text.trim()});
      if (!mounted) return;
      setState(() => _codeSent = true);
      showSnack(context, 'Si ce compte existe, un e-mail vient d’être envoyé.');
    } on DioException catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    if (!_form2.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ApiService.instance.dio.post('/auth/reset-password/', data: {
        'uid': _uid.text.trim(),
        'token': _token.text.trim(),
        'new_password': _password.text,
      });
      if (!mounted) return;
      showSnack(context, 'Mot de passe modifié. Connectez-vous.');
      context.go('/login');
    } on DioException catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Mot de passe oublié',
      subtitle: _codeSent
          ? 'Saisissez les deux codes reçus par e-mail et choisissez un '
          'nouveau mot de passe.'
          : 'Indiquez votre e-mail : nous vous enverrons les codes de '
          'réinitialisation.',
      onBack: () => context.go('/login'),
      child: _codeSent ? _stepTwo() : _stepOne(),
    );
  }

  Widget _stepOne() => Form(
    key: _form1,
    child: Column(
      children: [
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
          decoration: const InputDecoration(
            labelText: 'Adresse e-mail',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
            label: 'Envoyer les codes', onPressed: _sendEmail, loading: _loading),
        TextButton(
          onPressed: () => setState(() => _codeSent = true),
          child: const Text('J’ai déjà mes codes'),
        ),
      ],
    ),
  );

  Widget _stepTwo() => Form(
    key: _form2,
    child: Column(
      children: [
        TextFormField(
          controller: _uid,
          validator: (v) => Validators.required(v, 'Le code uid'),
          decoration: const InputDecoration(
            labelText: 'Code uid',
            prefixIcon: Icon(Icons.tag_rounded),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _token,
          validator: (v) => Validators.required(v, 'Le code token'),
          decoration: const InputDecoration(
            labelText: 'Code token',
            prefixIcon: Icon(Icons.vpn_key_outlined),
          ),
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _password,
          label: 'Nouveau mot de passe',
          validator: Validators.password,
          action: TextInputAction.done,
          onSubmitted: _reset,
        ),
        const SizedBox(height: 24),
        PrimaryButton(
            label: 'Changer le mot de passe', onPressed: _reset, loading: _loading),
        TextButton(
          onPressed: () => setState(() => _codeSent = false),
          child: const Text('Renvoyer un e-mail'),
        ),
      ],
    ),
  );
}
