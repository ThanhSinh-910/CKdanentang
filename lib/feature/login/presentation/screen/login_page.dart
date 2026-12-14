import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/theme_mode_selector.dart';
import '../cubit/login_cubit.dart';

/// Màn hình đăng nhập đồng bộ nguyên mẫu Figma `001 • Đăng nhập / Người mua`.
class LoginPage extends StatelessWidget {
  final String? initialEmail;

  const LoginPage({super.key, this.initialEmail});

  static const String routeName = '/login';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => isDependencyRegistered<LoginCubit>()
          ? getIt<LoginCubit>()
          : LoginCubit(),
      child: LoginView(initialEmail: initialEmail),
    );
  }
}

/// View của màn hình đăng nhập
class LoginView extends StatefulWidget {
  final String? initialEmail;

  const LoginView({super.key, this.initialEmail});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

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
    _passwordController.dispose();
    super.dispose();
  }

  void _showRoleQuickPicker(BuildContext context) {
    const accounts = [
      (
        role: 'Người mua',
        subtitle: 'Đi chợ, Bếp AI, Quét AI, Giỏ hàng',
        username: 'nguoimua',
        icon: Icons.shopping_bag_outlined,
      ),
      (
        role: 'Tiểu thương',
        subtitle: 'Sạp A12 • Quản lý đơn & Tồn kho',
        username: 'nguoiban',
        icon: Icons.storefront_outlined,
      ),
      (
        role: 'Shipper',
        subtitle: 'Nhận đơn đa sạp & Đối soát COD',
        username: 'shipper',
        icon: Icons.delivery_dining_outlined,
      ),
      (
        role: 'Quản lý chợ',
        subtitle: 'Sơ đồ chợ, Duyệt đối tác, Thu thuế CSV',
        username: 'admin',
        icon: Icons.admin_panel_settings_outlined,
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Chọn vai trò trải nghiệm DNGO',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Điền nhanh tài khoản mẫu để kiểm thử toàn bộ hệ sinh thái 4 vai trò.',
                  style: TextStyle(fontSize: 13, color: context.inkSecondary),
                ),
                const SizedBox(height: 12),
                ...accounts.map(
                  (acc) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: CircleAvatar(
                      backgroundColor: context.mintPillBg,
                      child: Icon(acc.icon, color: context.colorScheme.primary),
                    ),
                    title: Text(
                      acc.role,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.inkPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${acc.username} • ${acc.subtitle}',
                      style: TextStyle(fontSize: 12, color: context.inkSecondary),
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        _emailController.text = acc.username;
                        _passwordController.text = 'Dngo@123456';
                        Navigator.pop(ctx);
                      },
                      child: const Text('Điền nhanh'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.colorScheme.primary;
    return BlocListener<LoginCubit, LoginState>(
      listener: (context, state) async {
        if (state is LoginSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Colors.green,
            ),
          );

          final authService = getIt<AuthService>();
          final vaiTro = await authService.getUserRole();
          bool isApproved = true;
          if (vaiTro == 'nguoi_ban' || vaiTro == 'shipper') {
            try {
              isApproved = await authService.isUserApproved();
            } catch (_) {
              isApproved = true;
            }
          }
          if (!context.mounted) return;

          if ((vaiTro == 'nguoi_ban' || vaiTro == 'shipper') && !isApproved) {
            AppRouter.navigateAndRemoveUntil(context, RouteName.partnerPending);
          } else if (vaiTro == 'quan_ly_cho') {
            AppRouter.navigateAndRemoveUntil(context, RouteName.adminHome);
          } else if (vaiTro == 'nguoi_ban') {
            AppRouter.navigateAndRemoveUntil(context, RouteName.sellerMain);
          } else if (vaiTro == 'shipper') {
            AppRouter.navigateAndRemoveUntil(context, RouteName.shipperMain);
          } else {
            AppRouter.navigateAndRemoveUntil(context, RouteName.main);
          }
        } else if (state is LoginFailure) {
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
        body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = MediaQuery.sizeOf(context).height < 720;
          final heroHeight = isCompact ? 132.0 : 256.0;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Hero market photo banner + Dark Emerald tint + logo + role button
                Stack(
                  children: [
                    SizedBox(
                      height: heroHeight,
                      width: double.infinity,
                      child: Image.asset(
                        'assets/img/shop_seller_1.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.forestDeep,
                        ),
                      ),
                    ),
                    Container(
                      height: heroHeight,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.forestDeep.withValues(alpha: 0.52),
                            AppColors.forestDeep.withValues(alpha: 0.34),
                          ],
                        ),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                        child: SizedBox(
                          height: heroHeight - (isCompact ? 26 : 56),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const ThemeModeActionButton(
                                      iconColor: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    width: isCompact ? 116 : 142,
                                    height: isCompact ? 44 : 58,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(15),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.12),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Image.asset(
                                      'assets/img/splash_logo.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _showRoleQuickPicker(context),
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.12),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        'Chọn vai trò',
                                        style: TextStyle(
                                          color: AppColors.primaryLight,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Overlapping Sheet matching Figma `001 • Đăng nhập`
                Transform.translate(
                  offset: Offset(0, isCompact ? -18 : -28),
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.canvasBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(30),
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      22,
                      isCompact ? 14 : 26,
                      22,
                      isCompact ? 14 : 28,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Chào bạn!',
                            style: TextStyle(
                              fontSize: isCompact ? 24 : 32,
                              fontWeight: FontWeight.w800,
                              color: context.inkPrimary,
                              height: 1.15,
                            ),
                          ),
                          SizedBox(height: isCompact ? 2 : 6),
                          Text(
                            'Đăng nhập để bắt đầu đi chợ.',
                            style: TextStyle(
                              fontSize: isCompact ? 13.5 : 15.5,
                              color: context.inkSecondary,
                            ),
                          ),
                          SizedBox(height: isCompact ? 12 : 22),
                          Text(
                            'Email',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.inkPrimary,
                            ),
                          ),
                          SizedBox(height: isCompact ? 4 : 8),
                          _buildEmailField(),
                          SizedBox(height: isCompact ? 10 : 18),
                          Text(
                            'Mật khẩu',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.inkPrimary,
                            ),
                          ),
                          SizedBox(height: isCompact ? 4 : 8),
                          _buildPasswordField(),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                final raw = _emailController.text.trim();
                                AppRouter.navigateTo(
                                  context,
                                  RouteName.forgotPassword,
                                  arguments: raw.contains('@') ? raw : null,
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: primaryColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                              ),
                              child: const Text(
                                'Quên mật khẩu?',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: isCompact ? 8 : 16),
                          _buildLoginButton(),
                          SizedBox(height: isCompact ? 10 : 20),
                          _buildRegisterLink(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildEmailField() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.subtleBorder, width: 1),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Icon(
              Icons.mail_outline_rounded,
              color: context.inkSecondary,
              size: 20,
            ),
          ),
          Expanded(
            child: TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(
                color: context.inkPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'Email hoặc tên đăng nhập',
                hintStyle: TextStyle(
                  fontSize: 15,
                  color: context.inkSecondary,
                ),
                filled: false,
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 0,
                  vertical: 15,
                ),
              ),
              validator: (value) {
                return context.read<LoginCubit>().validateEmail(value);
              },
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _buildPasswordField() {
    return BlocBuilder<LoginCubit, LoginState>(
      builder: (context, state) {
        final cubit = context.read<LoginCubit>();
        final isPasswordVisible = cubit.isPasswordVisible;

        return Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.subtleBorder, width: 1),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: context.inkSecondary,
                  size: 20,
                ),
              ),
              Expanded(
                child: TextFormField(
                  controller: _passwordController,
                  obscureText: !isPasswordVisible,
                  style: TextStyle(
                    color: context.inkPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Mật khẩu',
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: context.inkSecondary,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: 15,
                    ),
                  ),
                  validator: (value) {
                    return cubit.validatePassword(value);
                  },
                ),
              ),
              IconButton(
                onPressed: () {
                  cubit.togglePasswordVisibility();
                },
                icon: Icon(
                  isPasswordVisible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: context.inkSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoginButton() {
    return BlocBuilder<LoginCubit, LoginState>(
      builder: (context, state) {
        final isLoading = state is LoginLoading;

        return SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: isLoading
                ? null
                : () {
                    if (_formKey.currentState!.validate()) {
                      context.read<LoginCubit>().login(
                            email: _emailController.text.trim(),
                            password: _passwordController.text,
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
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Đăng nhập',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildRegisterLink() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          Text(
            'Chưa có tài khoản?  ',
            style: TextStyle(
              fontSize: 15,
              color: context.inkSecondary,
            ),
          ),
          GestureDetector(
            onTap: () {
              AppRouter.navigateTo(context, RouteName.register);
            },
            child: Text(
              'Đăng ký',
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
