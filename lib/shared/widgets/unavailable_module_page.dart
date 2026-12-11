import 'package:flutter/material.dart';

import 'lnu_shell_scope.dart';

class UnavailableModulePage extends StatelessWidget {
  const UnavailableModulePage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '$title is not available yet. No data will be saved or sent.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
