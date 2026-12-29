import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authService,
  });

  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  AppRole _selectedRole = AppRole.student;
  bool _isCreateMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _idController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate() || _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isCreateMode) {
        await widget.authService.registerPreRegisteredAccount(
          identifier: _idController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          role: _selectedRole,
        );
      } else {
        await widget.authService.signIn(
          identifier: _idController.text.trim(),
          password: _passwordController.text,
          role: _selectedRole,
        );
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isStudent = _selectedRole == AppRole.student;
    final idLabel = _isCreateMode
        ? switch (_selectedRole) {
            AppRole.student => 'University Number',
            AppRole.driver => 'Driver ID',
            AppRole.admin => 'Admin ID',
          }
        : switch (_selectedRole) {
            AppRole.student => 'University Number or Email',
            AppRole.driver => 'Driver ID or Email',
            AppRole.admin => 'Admin ID or Email',
          };
    final idHint = switch (_selectedRole) {
      AppRole.student =>
        _isCreateMode ? 'e.g. SG25ADI001' : 'e.g. SG25ADI000 or name@email.com',
      AppRole.driver =>
        _isCreateMode ? 'e.g. DRV001' : 'e.g. DRV000 or name@email.com',
      AppRole.admin =>
        _isCreateMode ? 'e.g. ADMIN01' : 'e.g. ADMIN01 or admin@email.com',
    };
    final buttonLabel = _isCreateMode
        ? 'Create Account'
        : switch (_selectedRole) {
            AppRole.student => 'Continue as Student',
            AppRole.driver => 'Continue as Driver',
            AppRole.admin => 'Continue as Admin',
          };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.directions_bus_rounded,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Campus Bus Tracker',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isCreateMode
                          ? 'Enter the ID from your admin, then choose your own email & password.'
                          : 'Sign in to track or share your morning bus location.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    SegmentedButton<AppRole>(
                      segments: [
                        const ButtonSegment<AppRole>(
                          value: AppRole.student,
                          label: Text('Student'),
                          icon: Icon(Icons.school_outlined),
                        ),
                        const ButtonSegment<AppRole>(
                          value: AppRole.driver,
                          label: Text('Driver'),
                          icon: Icon(Icons.badge_outlined),
                        ),
                        if (kIsWeb)
                          const ButtonSegment<AppRole>(
                            value: AppRole.admin,
                            label: Text('Admin'),
                            icon: Icon(Icons.admin_panel_settings_outlined),
                          ),
                      ],
                      selected: {_selectedRole},
                      onSelectionChanged: _isLoading
                          ? null
                          : (selection) {
                              setState(() {
                                _selectedRole = selection.first;
                                _errorMessage = null;
                              });
                            },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _idController,
                      enabled: !_isLoading,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: idLabel,
                        hintText: idHint,
                        prefixIcon: Icon(
                          switch (_selectedRole) {
                            AppRole.student => Icons.person_outline,
                            AppRole.driver => Icons.badge_outlined,
                            AppRole.admin => Icons.admin_panel_settings_outlined,
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return isStudent
                              ? 'Enter your university number or email'
                              : 'Enter your ID or email';
                        }
                        return null;
                      },
                    ),
                    if (_isCreateMode) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        enabled: !_isLoading,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Your Email',
                          hintText: 'name@email.com',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          if (!_isCreateMode) return null;
                          if (value == null || !value.trim().contains('@')) {
                            return 'Enter a valid email address';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      enabled: !_isLoading,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleSubmit(),
                      decoration: InputDecoration(
                        labelText: _isCreateMode ? 'Choose Password' : 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Enter your password';
                        }
                        if (_isCreateMode && value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 20,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _handleSubmit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(buttonLabel),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _isCreateMode = !_isCreateMode;
                                _errorMessage = null;
                              });
                            },
                      child: Text(
                        _isCreateMode
                            ? 'Already have an account? Sign In'
                            : 'First time? Create Account',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
