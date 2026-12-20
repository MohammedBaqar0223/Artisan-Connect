import 'package:flutter/material.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

/// Ensures a user is signed in, opening [AuthPage] if needed.
/// Returns true if signed in after this call.
Future<bool> ensureSignedIn(BuildContext context, {String? reason}) async {
  final state = AppStateScope.of(context);
  if (state.isSignedIn) return true;

  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => AuthPage(reason: reason)),
  );
  return result == true && state.isSignedIn;
}

class AuthPage extends StatefulWidget {
  final String? reason;
  final bool startInRegisterMode;

  const AuthPage({
    super.key,
    this.reason,
    this.startInRegisterMode = false,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  late bool _isRegister;
  bool _submitting = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.startInRegisterMode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    final appState = AppStateScope.of(context);

    try {
      if (_isRegister) {
        await appState.register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          phone: _phoneController.text.trim(),
        );
      } else {
        await appState.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _signInDemo() async {
    setState(() {
      _isRegister = false;
      _emailController.text = 'artisan@kalagiri.local';
      _passwordController.text = 'artisan123';
    });
    await _submit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isRegister ? 'Create account' : 'Sign in'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.storefront_rounded, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'KalaGiri Marketplace',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.reason ??
                            'One account lets you both buy handmade crafts and sell your own creations.',
                        style: const TextStyle(
                          color: Colors.white70,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.login_rounded),
                      label: Text('Sign in'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.person_add_outlined),
                      label: Text('Register'),
                    ),
                  ],
                  selected: {_isRegister},
                  onSelectionChanged: _submitting
                      ? null
                      : (selection) {
                          setState(() => _isRegister = selection.first);
                        },
                ),
                const SizedBox(height: 16),
                SectionCard(
                  icon: _isRegister
                      ? Icons.badge_outlined
                      : Icons.lock_open_rounded,
                  title: _isRegister ? 'Your details' : 'Account credentials',
                  children: [
                    if (_isRegister) ...[
                      TextFormField(
                        controller: _nameController,
                        enabled: !_submitting,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Full name or studio name',
                          hintText: 'e.g. Meera Pottery Studio',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) {
                          if (!_isRegister) return null;
                          if (value == null || value.trim().length < 2) {
                            return 'Enter your name (at least 2 characters)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        enabled: !_submitting,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Phone number (optional)',
                          hintText: '+91 98765 43210',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _emailController,
                      enabled: !_submitting,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        hintText: 'you@example.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (!text.contains('@') ||
                            !text.split('@').last.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      enabled: !_submitting,
                      obscureText: _obscurePassword,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: _isRegister ? 'At least 6 characters' : null,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _isRegister
                              ? Icons.check_circle_outline
                              : Icons.login_rounded,
                        ),
                  label: Text(
                    _submitting
                        ? 'Please wait…'
                        : (_isRegister ? 'Create account' : 'Sign in'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _submitting ? null : _signInDemo,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Quick sign in as Demo Artisan'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Demo account: artisan@kalagiri.local / artisan123',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
