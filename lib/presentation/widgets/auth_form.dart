// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../controllers/auth_controller.dart';
import 'custom_text_field.dart';
import 'form_validation.dart';
import 'loading_widget.dart';

class AuthForm extends StatefulWidget {
  const AuthForm({super.key, required this.register, this.message});

  final bool register;
  final String? message;

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final register = widget.register;
    final controller = Get.find<AuthController>(
      tag: register ? AppRoutes.register : AppRoutes.login,
    );
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Obx(() {
                    final busy = controller.submitting.value;
                    final error = controller.error.value;
                    return Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: CircleAvatar(
                              radius: 24,
                              backgroundColor:
                                  theme.colorScheme.primaryContainer,
                              foregroundColor:
                                  theme.colorScheme.onPrimaryContainer,
                              child: const Icon(Icons.folder_outlined),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            register ? 'Create account' : 'Sign in',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Categories Manager',
                            style: theme.textTheme.bodyLarge,
                          ),
                          if (widget.message case final message?) ...[
                            const SizedBox(height: 12),
                            Text(
                              message,
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          CustomTextField(
                            controller: _email,
                            label: 'Email',
                            email: true,
                            validator: FormValidation.email,
                            enabled: !busy,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            controller: _password,
                            label: 'Password',
                            password: true,
                            validator: FormValidation.password,
                            enabled: !busy,
                            textInputAction: register
                                ? TextInputAction.next
                                : TextInputAction.done,
                          ),
                          if (register) ...[
                            const SizedBox(height: 14),
                            CustomTextField(
                              controller: _confirm,
                              label: 'Confirm password',
                              password: true,
                              validator: (value) =>
                                  FormValidation.confirmPassword(
                                    value,
                                    _password.text,
                                  ),
                              enabled: !busy,
                              textInputAction: TextInputAction.done,
                            ),
                          ],
                          if (error != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              error,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: busy
                                ? null
                                : () {
                                    if (!_form.currentState!.validate()) return;
                                    FocusScope.of(context).unfocus();
                                    if (register) {
                                      controller.register(
                                        _email.text,
                                        _password.text,
                                      );
                                    } else {
                                      controller.login(
                                        _email.text,
                                        _password.text,
                                      );
                                    }
                                  },
                            child: busy
                                ? const LoadingWidget(
                                    compact: true,
                                    label: 'Submitting',
                                  )
                                : Text(register ? 'Register' : 'Login'),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () {
                                    Get.offNamed<void>(
                                      register
                                          ? AppRoutes.login
                                          : AppRoutes.register,
                                    );
                                  },
                            child: Text(
                              register
                                  ? 'Already registered? Sign in'
                                  : 'Create an account',
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
