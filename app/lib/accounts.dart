import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'editor.dart' show failure;
import 'model.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key, required this.controller});
  final WorkspaceController controller;
  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final email = TextEditingController();
  final name = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool reveal = false;
  String? message;
  @override
  void dispose() {
    email.dispose();
    name.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() => message = null);
    try {
      if (register) {
        await widget.controller.register(email.text, name.text, password.text);
        if (mounted) {
          setState(() {
            register = false;
            password.clear();
            message = 'Account created. Sign in to continue.';
          });
        }
      } else {
        await widget.controller.signIn(email.text, password.text);
      }
    } catch (error) {
      if (mounted) setState(() => message = failure(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Icon(Icons.dashboard_customize_outlined, size: 32),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Personal Assistant',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Organize your plans, goals and spending in one place.',
                ),
                const SizedBox(height: 24),
                if (register) ...[
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: !reveal,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText: register ? '10–128 characters' : null,
                    suffixIcon: IconButton(
                      tooltip: reveal ? 'Hide password' : 'Show password',
                      onPressed: () => setState(() => reveal = !reveal),
                      icon: Icon(
                        reveal ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                  onSubmitted: (_) {
                    if (!widget.controller.busy) submit();
                  },
                ),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(liveRegion: true, child: Text(message!)),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: widget.controller.busy ? null : submit,
                  child: Text(register ? 'Create account' : 'Sign in'),
                ),
                TextButton(
                  onPressed: widget.controller.busy
                      ? null
                      : () => setState(() {
                          register = !register;
                          password.clear();
                          message = null;
                        }),
                  child: Text(
                    register ? 'Back to sign in' : 'Create a local account',
                  ),
                ),
                if (widget.controller.busy)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Checking your account',
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class AccountEditor extends StatefulWidget {
  const AccountEditor({
    super.key,
    required this.controller,
    required this.user,
    required this.password,
  });
  final WorkspaceController controller;
  final Account user;
  final bool password;
  @override
  State<AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<AccountEditor> {
  late final TextEditingController first = TextEditingController(
    text: widget.password ? '' : widget.user.name,
  );
  final next = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    first.dispose();
    next.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.password) {
        await widget.controller.changePassword(first.text, next.text);
      } else {
        await widget.controller.updateProfile(first.text);
      }
      if (mounted) Navigator.pop(context);
    } catch (exception) {
      if (mounted) {
        setState(() {
          busy = false;
          error = failure(exception);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.password ? 'Change password' : 'Edit display name'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: first,
          obscureText: widget.password,
          decoration: InputDecoration(
            labelText: widget.password ? 'Current password' : 'Display name',
          ),
        ),
        if (widget.password) ...[
          const SizedBox(height: 12),
          TextField(
            controller: next,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'New password',
              helperText: '10–128 characters',
            ),
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(liveRegion: true, child: Text(error!)),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: busy ? null : submit, child: const Text('Save')),
    ],
  );
}
