import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design/tokens.dart';
import '../../state/auth_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/helpers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/status_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'This field is required' : null;

  String? _emailRule(String? v) {
    if (v == null || v.trim().isEmpty) return 'Enter your email address';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _passwordRule(String? v) {
    if (v == null || v.isEmpty) return 'Enter your password';
    if (_register && v.length < 6) return 'Use at least 6 characters';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthController>();
    if (_register) {
      await auth.register(_name.text, _email.text, _password.text);
    } else {
      await auth.signIn(_email.text, _password.text);
    }
  }

  Future<void> _forgot() async {
    final auth = context.read<AuthController>();
    final ctrl = TextEditingController(text: _email.text);
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("We'll email you a link to choose a new password.",
                style: ctx.text.bodySmall),
            const SizedBox(height: Space.l),
            ClTextField(
              label: 'Email',
              controller: ctrl,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
            ),
          ],
        ),
        actionsPadding:
            const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
        actions: [
          ClButton(
              label: 'Send reset link',
              onPressed: () => Navigator.pop(ctx, ctrl.text)),
        ],
      ),
    );
    if (email == null || email.trim().isEmpty) return;
    final ok = await auth.resetPassword(email);
    if (!mounted) return;
    showToast(context,
        ok ? 'Reset link sent to ${email.trim()}' : (auth.error ?? 'Could not send link'),
        error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.l),
                Text('CamLink', style: context.text.titleMedium),
                const SizedBox(height: Space.huge),
                Text(_register ? 'Create your account' : 'Welcome back',
                    style: context.text.displayLarge),
                const SizedBox(height: Space.s),
                Text(
                  _register
                      ? 'One account for your camera and viewer phones.'
                      : 'Sign in to watch and manage your cameras.',
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.colors.textSecondary),
                ),
                const SizedBox(height: Space.huge),
                if (auth.error != null) ...[
                  InlineBanner(message: auth.error!, kind: StatusKind.error),
                  const SizedBox(height: Space.l),
                ],
                if (_register) ...[
                  ClTextField(
                    label: 'Name',
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    validator: _required,
                  ),
                  const SizedBox(height: Space.l),
                ],
                ClTextField(
                  label: 'Email',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: _emailRule,
                ),
                const SizedBox(height: Space.l),
                ClTextField(
                  label: 'Password',
                  controller: _password,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  validator: _passwordRule,
                  onSubmitted: (_) => _submit(),
                ),
                if (!_register)
                  Align(
                    alignment: Alignment.centerRight,
                    child: ClButton(
                      label: 'Forgot password?',
                      kind: ClButtonKind.text,
                      expand: false,
                      onPressed: _forgot,
                    ),
                  )
                else
                  const SizedBox(height: Space.l),
                const SizedBox(height: Space.s),
                ClButton(
                  label: _register ? 'Create account' : 'Sign in',
                  loading: auth.busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: Space.m),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.m),
                      child: Text('or', style: context.text.bodySmall),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: Space.m),
                ClButton(
                  label: 'Continue with Google',
                  kind: ClButtonKind.secondary,
                  onPressed: auth.busy
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          context.read<AuthController>().signInWithGoogle();
                        },
                ),
                const SizedBox(height: Space.l),
                Center(
                  child: ClButton(
                    label: _register
                        ? 'I already have an account'
                        : 'Create a new account',
                    kind: ClButtonKind.text,
                    expand: false,
                    onPressed: () {
                      auth.clearError();
                      setState(() => _register = !_register);
                    },
                  ),
                ),
                const SizedBox(height: Space.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
