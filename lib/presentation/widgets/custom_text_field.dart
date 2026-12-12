// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.enabled = true,
    this.password = false,
    this.email = false,
    this.maxLength,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final bool enabled;
  final bool password;
  final bool email;
  final int? maxLength;
  final TextInputAction? textInputAction;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    validator: widget.validator,
    maxLength: widget.maxLength,
    textInputAction: widget.textInputAction,
    keyboardType: widget.email ? TextInputType.emailAddress : null,
    autocorrect: !widget.email && !widget.password,
    enableSuggestions: !widget.password,
    obscureText: widget.password && !_visible,
    decoration: InputDecoration(
      labelText: widget.label,
      errorMaxLines: 3,
      suffixIcon: widget.password
          ? IconButton(
              tooltip: _visible ? 'Hide password' : 'Show password',
              icon: Icon(
                _visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _visible = !_visible),
            )
          : null,
    ),
  );
}
