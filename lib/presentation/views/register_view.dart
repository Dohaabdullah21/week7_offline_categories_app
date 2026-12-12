import 'package:flutter/widgets.dart';

import '../widgets/auth_form.dart';

class RegisterView extends StatelessWidget {
  const RegisterView({super.key});

  @override
  Widget build(BuildContext context) => const AuthForm(register: true);
}
