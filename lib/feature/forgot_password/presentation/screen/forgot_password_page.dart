import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../cubit/forgot_password_cubit.dart';

/// Màn hình Quên mật khẩu & Kiểm tra email đồng bộ Figma `003` & `004`.
class ForgotPasswordPage extends StatelessWidget {
  final String? initialEmail;

  const ForgotPasswordPage({super.key, this.initialEmail});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => isDependencyRegistered<ForgotPasswordCubit>()
          ? getIt<ForgotPasswordCubit>()
          : ForgotPasswordCubit(),
      child: _ForgotPasswordView(initialEmail: initialEmail),
    );
  }
}

class _ForgotPasswordView extends StatefulWidget {
  final String? initialEmail;

  const _ForgotPasswordView({this.initialEmail});

  @override
  State<_ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<_ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailController.text = widget.initialEmail!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;

    return Scaffold(
      backgroundColor: context.canvasBg,
      appBar: AppBar(
        backgroundColor: context.canvasBg,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: InkWell(
              onTap: () => Navigator.of(context).maybePop(),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.cardBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.subtleBorder),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: context.inkPrimary,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Quên mật khẩu',
          style: TextStyle(
            color: context.inkPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
      ),
      body: BlocConsumer<ForgotPasswordCubit, ForgotPasswordState>(
        listener: (context, state) {
          if (state is ForgotPasswordFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is ForgotPasswordSuccess) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: context.cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: context.subtleBorder),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: context.mintPillBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.mark_email_read_outlined,
                            size: 34,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Đã gửi liên kết',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: context.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Mở thư gửi đến ${state.email} và chọn liên kết để tạo mật khẩu mới.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: context.inkSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      color: context.cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.subtleBorder),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: context.mintPillBg,
                            child: Icon(Icons.mail_outline_rounded, color: primary),
                          ),
                          title: Text(
                            'Chưa nhận được thư?',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'Kiểm tra thư rác hoặc gửi lại.',
                            style: TextStyle(color: context.inkSecondary),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: context.inkSecondary,
                          ),
                          onTap: () => context
                              .read<ForgotPasswordCubit>()
                              .submit(_emailController.text.trim()),
                        ),
                        Divider(
                          height: 1,
                          indent: 72,
                          color: context.subtleBorder,
                        ),
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: context.mintPillBg,
                            child: Icon(Icons.edit_outlined, color: primary),
                          ),
                          title: Text(
                            'Đổi địa chỉ email',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'Sửa email nhận liên kết',
                            style: TextStyle(color: context.inkSecondary),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: context.inkSecondary,
                          ),
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Về màn hình đăng nhập',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final isLoading = state is ForgotPasswordLoading;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: context.mintPillBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.vpn_key_outlined,
                        size: 36,
                        color: primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Đặt lại mật khẩu',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: context.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nhập email bạn đã dùng để đăng ký.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: context.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Email tài khoản',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: context.cardBg,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: context.subtleBorder),
                    ),
                    child: TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      enabled: !isLoading,
                      style: TextStyle(color: context.inkPrimary, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'minhanh@example.com',
                        hintStyle: TextStyle(color: context.inkSecondary),
                        prefixIcon: Icon(
                          Icons.mail_outline_rounded,
                          color: context.inkSecondary,
                        ),
                        border: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 15,
                        ),
                      ),
                      validator: (value) =>
                          context.read<ForgotPasswordCubit>().validateEmail(value),
                    ),
                  ),
                  const SizedBox(height: 26),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              if (_formKey.currentState!.validate()) {
                                context
                                    .read<ForgotPasswordCubit>()
                                    .submit(_emailController.text.trim());
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Gửi liên kết đặt lại',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Quay về đăng nhập',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
