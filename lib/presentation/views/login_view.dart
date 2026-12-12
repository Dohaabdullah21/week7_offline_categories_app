import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../widgets/auth_form.dart';

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final message = Get.arguments;
    return AuthForm(
      register: false,
      message: message is String ? message : null,
    );
  }
}
