import 'package:flutter/material.dart';

/// Экран задания по умолчанию: крестик и страница Яндекса.
class SmartCaptchaChallengePage extends StatelessWidget {
  const SmartCaptchaChallengePage({required this.challenge, super.key});

  static Route<void> route(Widget challenge) => MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => SmartCaptchaChallengePage(challenge: challenge),
  );

  final Widget challenge;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerRight,
            child: CloseButton(color: Colors.black),
          ),
          Expanded(child: challenge),
        ],
      ),
    ),
  );
}
