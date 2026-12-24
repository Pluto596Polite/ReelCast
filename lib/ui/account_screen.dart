import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth.dart';
import '../services/store.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/scene.dart';

Future<void> openAccount(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));

const _red = Color(0xFFD93A3F);

/// Sign in, create an account, or manage the signed-in one.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: ListenableBuilder(
          listenable: Listenable.merge([AuthService.instance, Store.instance]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (AuthService.instance.user != null) const _Profile() else if (AuthService.instance.available) const _SignInForm() else const _NotReady(),
                    const SizedBox(height: 14),
                    const _Backup(),
                  ]),
                ),
              ),
            ],
          ),
        ),
      );
}

class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel(this.children);
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)));
}

class _NotReady extends StatelessWidget {
  const _NotReady();
  @override
  Widget build(BuildContext context) => _Panel([
        Text('Accounts are not connected yet', style: context.tt.headlineSmall),
        const SizedBox(height: 8),
        const Text('You are in guest mode. Everything is saved on this device only, so make a backup before you uninstall.'),
      ]);
}

class _SignInForm extends StatefulWidget {
  const _SignInForm();
  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _password = TextEditingController();
  final _auth = AuthService.instance;
  bool _create = true, _hidden = true, _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _error = null; });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (_busy || !_form.currentState!.validate()) return;
    _run(() async {
      _create
          ? await _auth.signUp(name: _name.text, email: _email.text, password: _password.text)
          : await _auth.signIn(_email.text, _password.text);
      TextInput.finishAutofillContext();
    });
  }

  Future<void> _forgot() async {
    if (!AuthService.looksLikeEmail(_email.text)) return setState(() => _error = 'Type your email above first');
    await _run(() => _auth.resetPassword(_email.text));
    // Same message either way, so nobody can probe which emails have accounts.
    if (mounted && _error == null) context.toast('If that email has an account, a reset link is on its way');
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(borderRadius: BorderRadius.circular(22), child: const SizedBox(height: 130, child: SpotScene('harbour', light: SceneLight.dawn, animate: true))),
        const SizedBox(height: 14),
        _Panel([
          Text(_create ? 'Create your account' : 'Welcome back', style: context.tt.headlineSmall),
          const SizedBox(height: 4),
          Text('Keeps your trips, gear, spots and plans safe, and the same on every device.', style: TextStyle(color: context.muted)),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: true, label: Text('Create account')), ButtonSegment(value: false, label: Text('Sign in'))],
            selected: {_create},
            onSelectionChanged: _busy ? null : (s) => setState(() { _create = s.first; _error = null; }),
          ),
          const SizedBox(height: 16),
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_create) ...[
                  TextFormField(
                    controller: _name, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(labelText: 'Name'),
                    validator: (v) => v!.trim().isEmpty ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email, keyboardType: TextInputType.emailAddress, textInputAction: TextInputAction.next, autocorrect: false, autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => AuthService.looksLikeEmail(v!) ? null : 'Check the email address',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password, obscureText: _hidden, onFieldSubmitted: (_) => _submit(),
                  autofillHints: [_create ? AutofillHints.newPassword : AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password', helperText: _create ? '8+ characters with a number' : null,
                    suffixIcon: IconButton(tooltip: _hidden ? 'Show password' : 'Hide password', icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hidden = !_hidden)),
                  ),
                  validator: (v) => _create ? AuthService.passwordProblem(v!) : (v!.isEmpty ? 'Enter your password' : null),
                ),
              ]),
            ),
          ),
          if (_error != null) WarnBox(_error!),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(_create ? 'Create account' : 'Sign in'),
          ),
          if (!_create) TextButton(onPressed: _busy ? null : _forgot, child: const Text('Forgot password?')),
          if (_auth.googleEnabled) ...[
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _busy ? null : () => _run(_auth.signInWithGoogle), child: const Text('Continue with Google')),
          ],
          if (_auth.appleEnabled) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _busy ? null : () => _run(_auth.signInWithApple), icon: const Icon(Icons.apple), label: const Text('Continue with Apple')),
          ],
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_outline, size: 18, color: context.muted),
            const SizedBox(width: 8),
            Expanded(child: Text('Encrypted in transit and in storage by Google Firebase. ReelCast never stores your password. You can delete everything at any time.', style: TextStyle(color: context.muted, fontSize: 13.5))),
          ]),
        ]),
      ]);
}

class _Profile extends StatelessWidget {
  const _Profile();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // Listens itself: as a const child it is not rebuilt by the screen above it.
        listenable: Listenable.merge([AuthService.instance, Store.instance]),
        builder: (context, _) => AuthService.instance.user == null ? const SizedBox() : _content(context),
      );

  Widget _content(BuildContext context) {
    final auth = AuthService.instance, store = Store.instance, u = auth.user!;
    final name = (u.displayName ?? '').isEmpty ? 'Angler' : u.displayName!;
    return _Panel([
      Row(children: [
        CircleAvatar(radius: 28, backgroundColor: accent, child: Text(name[0].toUpperCase(), style: context.tt.headlineSmall?.copyWith(color: Colors.white))),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: context.tt.headlineSmall), Text(u.email ?? '', style: TextStyle(color: context.muted))])),
        IconButton(tooltip: 'Change name', icon: const Icon(Icons.edit_outlined), onPressed: () => _rename(context, name)),
      ]),
      const SizedBox(height: 14),
      if (auth.syncing) const Row(children: [SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)), SizedBox(width: 10), Text('Loading your data…')])
      else Row(children: [
        const Icon(Icons.cloud_done_outlined, color: good),
        const SizedBox(width: 8),
        Expanded(child: Text('Synced: ${store.list('trips').length} trips, ${store.list('gear').length} gear, ${store.list('spots').length} spots, ${store.list('plans').length} plans')),
      ]),
      if (auth.movedFromGuest > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${auth.movedFromGuest} items from guest mode were moved into your account.', style: TextStyle(color: context.muted))),
      if (!u.emailVerified && auth.usesPassword) ...[
        const WarnBox('Confirm your email so you can recover the account. Check your inbox and spam.'),
        Wrap(children: [
          TextButton(onPressed: () => _try(context, auth.resendVerification, 'Email sent'), child: const Text('Send again')),
          TextButton(onPressed: () => _try(context, auth.refresh, null), child: const Text('I have confirmed')),
        ]),
      ],
      const SizedBox(height: 14),
      if (auth.usesPassword) OutlinedButton(onPressed: () => _changePassword(context), child: const Text('Change password')),
      const SizedBox(height: 10),
      OutlinedButton(onPressed: () => _try(context, auth.signOut, 'Signed out'), child: const Text('Sign out')),
      TextButton(style: TextButton.styleFrom(foregroundColor: context.cs.error), onPressed: () => _delete(context), child: const Text('Delete account and data')),
    ]);
  }

  static Future<bool> _try(BuildContext context, Future<void> Function() action, String? done) async {
    try {
      await action();
      if (context.mounted && done != null) context.toast(done);
      return true;
    } catch (e) {
      if (context.mounted) context.toast(AuthService.friendly(e));
      return false;
    }
  }

  Future<void> _rename(BuildContext context, String current) async {
    final v = await _ask(context, title: 'Your name', action: 'Save', fields: [('Name', false)], initial: current);
    if (v != null && v[0].trim().isNotEmpty && context.mounted) await _try(context, () => AuthService.instance.rename(v[0]), null);
  }

  Future<void> _changePassword(BuildContext context) async {
    final v = await _ask(context, title: 'Change password', action: 'Change', fields: [('Current password', true), ('New password', true)]);
    if (v == null || !context.mounted) return;
    final problem = AuthService.passwordProblem(v[1]);
    if (problem != null) return context.toast(problem);
    await _try(context, () => AuthService.instance.changePassword(v[0], v[1]), 'Password changed');
  }

  Future<void> _delete(BuildContext context) async {
    final auth = AuthService.instance;
    final v = await _ask(context,
        title: 'Delete account?', action: 'Delete forever', danger: true,
        message: 'This removes your login and all trips, gear, spots and plans from every device. It cannot be undone.',
        fields: [if (auth.usesPassword) ('Password', true)]);
    if (v != null && context.mounted) await _try(context, () => auth.deleteAccount(password: v.firstOrNull), 'Account deleted');
  }

  static Future<List<String>?> _ask(BuildContext context, {required String title, required String action, required List<(String, bool)> fields, String? message, String initial = '', bool danger = false}) {
    final ctrls = [for (final _ in fields) TextEditingController(text: initial)];
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (message != null) Text(message),
            for (final (i, f) in fields.indexed) Padding(padding: const EdgeInsets.only(top: 14), child: TextField(controller: ctrls[i], obscureText: f.$2, autofocus: i == 0, decoration: InputDecoration(labelText: f.$1))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(style: danger ? FilledButton.styleFrom(backgroundColor: _red) : null, onPressed: () => Navigator.pop(ctx, [for (final c in ctrls) c.text]), child: Text(action)),
        ],
      ),
    );
  }
}

/// Copy-paste backup that works in guest mode too, e.g. before a reinstall.
class _Backup extends StatelessWidget {
  const _Backup();
  @override
  Widget build(BuildContext context) => _Panel([
        Text('Backup', style: context.tt.titleLarge),
        const SizedBox(height: 4),
        Text('Copy your data as text and keep it in a note or message to yourself. It includes your fishing spots.', style: TextStyle(color: context.muted)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.copy), label: const Text('Copy backup'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: Store.instance.exportJson()));
              if (context.mounted) context.toast('Backup copied');
            },
          ),
          OutlinedButton.icon(icon: const Icon(Icons.restore), label: const Text('Restore'), onPressed: () => _restore(context)),
        ]),
      ]);

  Future<void> _restore(BuildContext context) async {
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup'),
        content: TextField(controller: text, maxLines: 6, decoration: const InputDecoration(hintText: 'Paste your backup here')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore'))],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final n = await Store.instance.importJson(text.text);
      if (context.mounted) context.toast('$n items restored');
    } catch (_) {
      if (context.mounted) context.toast('That is not a complete ReelCast backup');
    }
  }
}
