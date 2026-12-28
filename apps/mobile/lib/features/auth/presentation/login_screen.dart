import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/backend_target.dart';
import 'package:kaammitra_mobile/core/config/test_login.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/login_controller.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Phone number, then the code from the SMS.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    required this.onCancel,
    required this.onTestAccount,
    super.key,
  });

  /// Goes back to where the person came from, still as a guest.
  final VoidCallback onCancel;

  /// Closed testing only: opens the side of the app that fits the account.
  final ValueChanged<bool> onTestAccount;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const int _codeLength = 6;

  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _language => Localizations.localeOf(context).languageCode;

  LoginController get _controller => ref.read(loginControllerProvider.notifier);

  void _back() {
    if (ref.read(loginControllerProvider).request == null) {
      widget.onCancel();
    } else {
      _code.clear();
      _controller.changePhone();
    }
  }

  void _sendCode() {
    FocusScope.of(context).unfocus();
    unawaited(_controller.sendCode(_phone.text, languageCode: _language));
  }

  /// Closed testing: the number and the code are filled in.
  Future<void> _useTestAccount(
    TestLogin login, {
    required bool isWorker,
  }) async {
    widget.onTestAccount(isWorker);
    await _controller.sendCode(
      isWorker ? login.worker : login.customer,
      languageCode: _language,
    );
    if (mounted && ref.read(loginControllerProvider).request != null) {
      _code.text = login.code;
    }
  }

  void _verify() => unawaited(_controller.verify(_code.text));

  String? _error(AppLocalizations l10n, Object? failure) {
    if (failure == null) {
      return null;
    }
    final String message = failureMessage(l10n, failure);
    // The exact reason helps while setting up Firebase.
    return kDebugMode && failure is AppFailure
        ? '$message\n[debug: ${failure.debugMessage}]'
        : message;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final LoginState state = ref.watch(loginControllerProvider);
    final CodeRequest? request = state.request;
    final String? error = _error(l10n, state.failure);
    final TestLogin? testLogin = ref.watch(testLoginProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        appBar: BrandAppBar(onBack: _back),
        body: PageScroll(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: <Widget>[
            if (request != null)
              ..._codeStep(l10n, state, request, error, testLogin)
            else if (testLogin != null)
              ..._accountStep(l10n, state, error, testLogin)
            else
              ..._phoneStep(l10n, state, error),
            // Never in a version for people.
            if (kDebugMode)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.xl),
                child: Text(
                  isLiveBackend
                      ? '[debug: LIVE Firebase]'
                      : '[debug: local backend]',
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _phoneStep(
    AppLocalizations l10n,
    LoginState state,
    String? error,
  ) {
    return <Widget>[
      _Heading(
        icon: Icons.phone_iphone,
        title: l10n.loginPhoneTitle,
        body: l10n.loginPhoneBody,
      ),
      AppTextField(
        key: const ValueKey<String>('phone'),
        label: l10n.loginPhoneLabel,
        controller: _phone,
        hint: '98000 00001',
        prefixText: '+91 ',
        error: error,
        isEnabled: !state.isBusy,
        keyboardType: TextInputType.phone,
        autofillHints: const <String>[AutofillHints.telephoneNumberNational],
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.allow(RegExp('[0-9०-९+ -]')),
          LengthLimitingTextInputFormatter(16),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      AppButton(
        label: l10n.loginSendCode,
        isLoading: state.isBusy,
        onPressed: _sendCode,
      ),
    ];
  }

  List<Widget> _accountStep(
    AppLocalizations l10n,
    LoginState state,
    String? error,
    TestLogin login,
  ) {
    Widget account({required bool isWorker}) => ChoiceCard(
      key: ValueKey<String>(isWorker ? 'test_worker' : 'test_customer'),
      title: isWorker ? l10n.testLoginWorker : l10n.testLoginCustomer,
      body: IndianPhone.format(
        '+91${isWorker ? login.worker : login.customer}',
      ),
      icon: isWorker ? Icons.handyman_outlined : Icons.home_outlined,
      accent: isWorker ? context.palette.orangeDeep : null,
      accentSoft: isWorker ? context.palette.orangeSoft : null,
      isSelected: false,
      onTap: () {
        if (!state.isBusy) {
          unawaited(_useTestAccount(login, isWorker: isWorker));
        }
      },
    );
    return <Widget>[
      _Heading(
        icon: Icons.science_outlined,
        title: l10n.testLoginTitle,
        body: l10n.testLoginBody,
      ),
      account(isWorker: false),
      const SizedBox(height: AppSpacing.md),
      account(isWorker: true),
      if (state.isBusy) ...<Widget>[
        const SizedBox(height: AppSpacing.xl),
        const Center(child: CircularProgressIndicator()),
      ],
      if (error != null) ...<Widget>[
        const SizedBox(height: AppSpacing.xl),
        Text(
          error,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: context.palette.error),
        ),
      ],
    ];
  }

  List<Widget> _codeStep(
    AppLocalizations l10n,
    LoginState state,
    CodeRequest request,
    String? error,
    TestLogin? testLogin,
  ) {
    return <Widget>[
      _Heading(
        icon: Icons.sms_outlined,
        title: l10n.loginCodeTitle,
        body: testLogin == null
            ? l10n.loginCodeBody(IndianPhone.format(request.phone))
            : l10n.testLoginCode,
      ),
      AppTextField(
        key: const ValueKey<String>('code'),
        label: l10n.loginCodeLabel,
        isCode: true,
        controller: _code,
        error: error,
        isEnabled: !state.isBusy,
        keyboardType: TextInputType.number,
        autofillHints: const <String>[AutofillHints.oneTimeCode],
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.allow(RegExp('[0-9०-९]')),
          LengthLimitingTextInputFormatter(_codeLength),
        ],
        onChanged: (String value) {
          if (value.length == _codeLength) {
            _verify();
          }
        },
      ),
      const SizedBox(height: AppSpacing.xl),
      AppButton(
        label: l10n.loginVerify,
        isLoading: state.isBusy,
        onPressed: _verify,
      ),
      const SizedBox(height: AppSpacing.sm),
      // No message is sent to a test number.
      if (testLogin == null)
        _ResendButton(
          // A new message starts a new countdown.
          key: ValueKey<int>(state.sentCount),
          wait: state.resendWait,
          isEnabled: !state.isBusy,
          onPressed: () {
            _code.clear();
            unawaited(_controller.resend(languageCode: _language));
          },
        ),
      AppButton(
        label: l10n.loginChangePhone,
        kind: AppButtonKind.text,
        onPressed: state.isBusy ? null : _back,
      ),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconBadge(icon: icon, size: 60),
          const SizedBox(height: AppSpacing.lg),
          Text(title, style: text.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            style: text.bodyLarge?.copyWith(color: context.palette.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _ResendButton extends StatefulWidget {
  const _ResendButton({
    required this.wait,
    required this.isEnabled,
    required this.onPressed,
    super.key,
  });

  final Duration wait;
  final bool isEnabled;
  final VoidCallback onPressed;

  @override
  State<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<_ResendButton> {
  late int _secondsLeft = widget.wait.inSeconds;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isWaiting = _secondsLeft > 0;
    return AppButton(
      label: isWaiting ? l10n.loginResendIn(_secondsLeft) : l10n.loginResend,
      kind: AppButtonKind.text,
      onPressed: isWaiting || !widget.isEnabled ? null : widget.onPressed,
    );
  }
}
