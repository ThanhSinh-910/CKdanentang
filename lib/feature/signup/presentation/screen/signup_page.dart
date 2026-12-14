import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/signup_cubit.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/theme_mode_selector.dart';

/// Màn hình tạo tài khoản đồng bộ Figma `002 • Tạo tài khoản / Người mua`.
class SignUpPage extends StatelessWidget {
  const SignUpPage({super.key});

  static const String routeName = '/signup';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => isDependencyRegistered<SignUpCubit>()
          ? getIt<SignUpCubit>()
          : SignUpCubit(),
      child: const SignUpView(),
    );
  }
}

/// View của màn hình đăng ký
class SignUpView extends StatefulWidget {
  const SignUpView({super.key});

  @override
  State<SignUpView> createState() => _SignUpViewState();
}

class _SignUpViewState extends State<SignUpView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _stallNameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _stallNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SignUpCubit, SignUpState>(
      listener: (context, state) {
        if (state is SignUpSuccess) {
          final isPendingPartner = !state.isApproved &&
              (state.role == 'nguoi_ban' || state.role == 'shipper');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor:
                  isPendingPartner ? AppColors.accentOrange : Colors.green,
            ),
          );
          if (isPendingPartner) {
            AppRouter.navigateAndRemoveUntil(context, RouteName.partnerPending);
          } else {
            Navigator.of(context).pushReplacementNamed(
              '/login',
              arguments: state.registeredEmail,
            );
          }
        } else if (state is SignUpFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Scaffold(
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
            'Tạo tài khoản',
            style: TextStyle(
              color: context.inkPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 19,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ThemeModeActionButton(iconColor: context.inkPrimary),
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, _) {
            final isCompact = MediaQuery.sizeOf(context).height < 720;
            final fieldGap = isCompact ? 8.0 : 14.0;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, isCompact ? 4 : 8, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSegmentedRoleSelector(),
                    SizedBox(height: isCompact ? 10 : 20),
                    _buildFieldLabel('Họ và tên'),
                    const SizedBox(height: 4),
                    _buildInputField(
                      controller: _nameController,
                      hintText: 'Nguyễn Minh Anh',
                      icon: Icons.person_outline_rounded,
                      validator: (value) =>
                          context.read<SignUpCubit>().validateName(value),
                    ),
                    SizedBox(height: fieldGap),
                    _buildFieldLabel('Mật khẩu'),
                    const SizedBox(height: 4),
                    _buildPasswordField(),
                    SizedBox(height: fieldGap),
                    _buildFieldLabel('Nhập lại mật khẩu'),
                    const SizedBox(height: 4),
                    _buildConfirmPasswordField(),
                    SizedBox(height: fieldGap),
                    _buildFieldLabel('Email hoặc tên đăng nhập'),
                    const SizedBox(height: 4),
                    _buildInputField(
                      controller: _emailController,
                      hintText: 'minhanh@example.com',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) =>
                          context.read<SignUpCubit>().validateEmail(value),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Dùng ít nhất 6–8 ký tự cho mật khẩu.',
                      style:
                          TextStyle(fontSize: 12, color: context.inkSecondary),
                    ),
                    _buildPartnerExtraSection(),
                    SizedBox(height: isCompact ? 12 : 24),
                    _buildSignUpButton(),
                    const SizedBox(height: 12),
                    _buildLoginLink(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: context.inkPrimary,
      ),
    );
  }

  Widget _buildSegmentedRoleSelector() {
    return BlocBuilder<SignUpCubit, SignUpState>(
      buildWhen: (prev, curr) => curr is SignUpRoleChanged,
      builder: (context, state) {
        final selectedRole = context.read<SignUpCubit>().selectedRole;
        const segments = [
          ('nguoi_mua', 'Người Mua'),
          ('nguoi_ban', 'Người Bán'),
          ('shipper', 'Shipper'),
        ];

        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.mintPillBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Row(
            children: segments.map((seg) {
              final active = selectedRole == seg.$1;
              return Expanded(
                child: InkWell(
                  onTap: () => context.read<SignUpCubit>().setRole(seg.$1),
                  borderRadius: BorderRadius.circular(11),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: active ? context.cardBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      seg.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? context.colorScheme.primary
                            : context.inkSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.subtleBorder),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 15, color: context.inkPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: context.inkSecondary),
          filled: false,
          prefixIcon: Icon(icon, color: context.inkSecondary, size: 20),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildPasswordField() {
    return BlocBuilder<SignUpCubit, SignUpState>(
      buildWhen: (prev, curr) => curr is SignUpPasswordVisibilityChanged,
      builder: (context, state) {
        final isPasswordVisible = context.read<SignUpCubit>().isPasswordVisible;
        return Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.subtleBorder),
          ),
          child: TextFormField(
            controller: _passwordController,
            obscureText: !isPasswordVisible,
            style: TextStyle(fontSize: 15, color: context.inkPrimary),
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: TextStyle(color: context.inkSecondary),
              filled: false,
              prefixIcon: Icon(
                Icons.lock_outline_rounded,
                color: context.inkSecondary,
                size: 20,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  isPasswordVisible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: context.inkSecondary,
                  size: 20,
                ),
                onPressed: () =>
                    context.read<SignUpCubit>().togglePasswordVisibility(),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            ),
            validator: (value) =>
                context.read<SignUpCubit>().validatePassword(value),
          ),
        );
      },
    );
  }

  Widget _buildConfirmPasswordField() {
    return BlocBuilder<SignUpCubit, SignUpState>(
      buildWhen: (prev, curr) => curr is SignUpPasswordVisibilityChanged,
      builder: (context, state) {
        final isPasswordVisible = context.read<SignUpCubit>().isPasswordVisible;
        return Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.subtleBorder),
          ),
          child: TextFormField(
            controller: _confirmPasswordController,
            obscureText: !isPasswordVisible,
            style: TextStyle(fontSize: 15, color: context.inkPrimary),
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: TextStyle(color: context.inkSecondary),
              filled: false,
              prefixIcon: Icon(
                Icons.lock_outline_rounded,
                color: context.inkSecondary,
                size: 20,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            ),
            validator: (value) =>
                context.read<SignUpCubit>().validateConfirmPassword(
                      _passwordController.text,
                      value,
                    ),
          ),
        );
      },
    );
  }

  Widget _buildPartnerExtraSection() {
    return BlocBuilder<SignUpCubit, SignUpState>(
      buildWhen: (prev, curr) =>
          curr is SignUpRoleChanged || curr is SignUpMarketChanged,
      builder: (context, state) {
        final cubit = context.read<SignUpCubit>();
        final role = cubit.selectedRole;
        if (role != 'nguoi_ban' && role != 'shipper') {
          return const SizedBox.shrink();
        }
        final selectedMarket = cubit.selectedMarketId;
        const markets = [
          ('C01', 'Chợ Bến Thành'),
          ('DN01', 'Chợ Hàn'),
          ('DN02', 'Chợ Bắc Mỹ An'),
        ];

        return Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.mintPillBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Thông tin đối tác & khu vực chợ*',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.inkPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: markets.map((entry) {
                  final selected = selectedMarket == entry.$1;
                  return ChoiceChip(
                    label: Text(entry.$2),
                    selected: selected,
                    selectedColor: context.colorScheme.primary,
                    backgroundColor: context.cardBg,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : context.inkPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => cubit.setMarketId(entry.$1),
                  );
                }).toList(),
              ),
              if (role == 'nguoi_ban') ...[
                const SizedBox(height: 12),
                _buildInputField(
                  controller: _stallNameController,
                  hintText: 'Tên gian hàng (tùy chọn)',
                  icon: Icons.storefront_outlined,
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Hồ sơ đối tác sẽ được Ban quản lý chợ duyệt trực tiếp trên app.',
                style: TextStyle(
                  fontSize: 12,
                  color: context.amberPillInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSignUpButton() {
    return BlocBuilder<SignUpCubit, SignUpState>(
      builder: (context, state) {
        final isLoading = state is SignUpLoading;
        return SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: isLoading
                ? null
                : () async {
                    if (_formKey.currentState!.validate()) {
                      await context.read<SignUpCubit>().signUp(
                            username: _emailController.text.trim(),
                            password: _passwordController.text,
                            confirmPassword: _confirmPasswordController.text,
                            fullName: _nameController.text.trim(),
                            stallName: _stallNameController.text.trim(),
                          );
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
            child: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Đăng ký',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildLoginLink() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          Text(
            'Đã có tài khoản? ',
            style: TextStyle(fontSize: 15, color: context.inkSecondary),
          ),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Text(
              'Đăng nhập',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: context.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
