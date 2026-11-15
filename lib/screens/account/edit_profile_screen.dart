import 'package:flutter/material.dart';

import '../../models/auth_controller.dart';
import '../../services/auth_repository.dart';
import '../../theme/yc_style.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({this.auth, super.key});
  final AuthController? auth;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _auth = widget.auth ?? AuthController.instance;
  late final _name = TextEditingController(text: _auth.session?.user.name);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _auth.updateProfile(_name.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved')));
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is AuthFailure
              ? error.message
              : 'Could not save your profile. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: YCStyle.theme(context),
    child: PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: YCStyle.background,
        appBar: AppBar(title: const Text('Edit profile')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const CircleAvatar(
                      radius: 36,
                      backgroundColor: YCStyle.selected,
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: YCStyle.blue,
                        size: 36,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('The person behind the plans', style: YCStyle.title),
                    const SizedBox(height: 8),
                    Text(
                      'Your name appears in your traveller profile.',
                      style: YCStyle.secondary,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _name,
                      enabled: !_saving,
                      maxLength: 120,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter your name.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      child: SelectableText(
                        _auth.session?.user.email ??
                            'Sign in to view your account',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your email identifies your account and cannot be changed here.',
                      style: YCStyle.secondary,
                    ),
                    const SizedBox(height: 28),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save profile'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
