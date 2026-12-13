import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/utils/catalog_image_resolver.dart';
import '../../../../../core/widgets/product_list_item.dart';
import '../../../../../core/widgets/buyer_loading.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/router/app_router.dart';
import '../cubit/product_cubit.dart';
import '../cubit/product_state.dart';

class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProductCubit()..loadProductData(),
      child: const ProductView(),
    );
  }
}

class ProductView extends StatefulWidget {
  const ProductView({super.key});

  @override
  State<ProductView> createState() => _ProductViewState();
}

class _ProductViewState extends State<ProductView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Lắng nghe scroll để load more
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Xử lý khi scroll đến cuối danh sách
  void _onScroll() {
    if (_isBottom) {
      context.read<ProductCubit>().loadMoreProducts();
    }
  }

  /// Kiểm tra đã scroll đến cuối chưa
  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    // Load khi còn cách đáy 200px
    return currentScroll >= (maxScroll - 200);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductCubit, ProductState>(
      listener: (context, state) {
        if (state is ProductError && state.requiresLogin) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/login',
            (route) => false,
          );
        }
      },
      builder: (context, state) {
        final cs = Theme.of(context).colorScheme;
        // Hiển thị loading chung khi đang load dữ liệu ban đầu
        if (state is ProductLoading) {
          return Scaffold(
            backgroundColor: cs.surface,
            body: Column(
              children: [
                _buildHeader(context),
                const Expanded(
                  child: BuyerLoading(message: 'Đang tải món ăn...'),
                ),
              ],
            ),
          );
        }

        // Hiển thị lỗi
        if (state is ProductError) {
          return Scaffold(
            backgroundColor: cs.surface,
            body: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            state.message,
                            style: const TextStyle(color: Colors.red, fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => context.read<ProductCubit>().loadProductData(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Thử lại'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00B40F),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Hiển thị nội dung khi đã load xong
        return Scaffold(
          backgroundColor: cs.surface,
          body: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => context.read<ProductCubit>().refreshData(),
                  color: const Color(0xFF00B40F),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          children: [
                            const SizedBox(height: 16),
                            _buildCategoryTitle(),
                            const SizedBox(height: 16),
                            _buildCategoryTabs(context),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                      _buildProductList(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return BlocBuilder<ProductCubit, ProductState>(
      builder: (context, state) {
        final searchQuery = state is ProductLoaded ? state.searchQuery : '';
        
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Market Selector
                // MarketSelector(
                //   selectedRegion: selectedRegion,
                //   selectedRegionMa: selectedRegionMa,
                //   selectedMarket: selectedMarket,
                //   selectedMarketMa: selectedMarketMa,
                //   onRegionSelected: (maKhuVuc, tenKhuVuc) {
                //     context.read<ProductCubit>().selectRegion(maKhuVuc, tenKhuVuc);
                //   },
                //   onMarketSelected: (maCho, tenCho) {
                //     context.read<ProductCubit>().selectMarket(maCho, tenCho);
                //   },
                // ),
                // const SizedBox(height: 12),
                
                // Search Bar Row
                Row(
                  children: [
                    // Search Bar
                    Expanded(
                      child: _buildSearchBar(context, searchQuery),
                    ),
                    const SizedBox(width: 12),
                    
                    // Cart Icon with Badge
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBar(BuildContext context, String searchQuery) {
    return GestureDetector(
      onTap: () {
        AppRouter.navigateTo(context, RouteName.search);
      },
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFE0E0E0),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search,
              size: 20,
              color: Color(0xFF8E8E93),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Tìm kiếm món ăn..',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 15,
                  color: Color(0xFF8E8E93),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Category tabs (horizontal scrollable)
  Widget _buildCategoryTabs(BuildContext context) {
    return BlocBuilder<ProductCubit, ProductState>(
      builder: (context, state) {
        if (state is ProductLoaded && state.categories.isNotEmpty) {
          return SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: state.categories.length,
              itemBuilder: (context, index) {
                final category = state.categories[index];
                final isSelected = state.selectedCategory == category.maDanhMucMonAn;

                return GestureDetector(
                  onTap: () {
                    AppRouter.navigateTo(
                      context,
                      RouteName.categoryProducts,
                      arguments: {
                        'categoryId': category.maDanhMucMonAn,
                        'categoryName': category.tenDanhMucMonAn,
                      },
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF00B40F)
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF00B40F)
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        category.soMonAn > 0
                            ? '${category.tenDanhMucMonAn} (${category.soMonAn})'
                            : category.tenDanhMucMonAn,
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : const Color(0xFF1F2937),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }

        return const SizedBox(height: 40);
      },
    );
  }

  /// Category title "Danh mục"
  Widget _buildCategoryTitle() {
    return const Padding(
      padding: EdgeInsets.only(left: 20),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Danh mục nấu ăn',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.25,
            color: Color(0xFF000000),
            height: 1.18,
          ),
        ),
      ),
    );
  }

  /// Product list
  Widget _buildProductList(BuildContext context) {
    return BlocBuilder<ProductCubit, ProductState>(
      builder: (context, state) {
        if (state is ProductLoaded) {
          final monAnList = state.monAnList;

          if (monAnList.isEmpty) {
            return SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.restaurant_menu, size: 64, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    Text(
                      'Chưa có món ăn nào',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  // Hiển thị loading indicator ở cuối danh sách khi load more
                  if (index >= monAnList.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: BuyerLoadingSmall(size: 32),
                      ),
                    );
                  }

                  final monAnWithImage = monAnList[index];
                  final monAn = monAnWithImage.monAn;
                  final imageUrl = monAnWithImage.imageUrl;

                  return ProductListItem(
                    productName: monAn.tenMonAn,
                    imagePath: CatalogImageResolver.resolveImagePath(
                      imageUrl,
                      isDish: true,
                    ),
                    servings: monAnWithImage.servings,
                    difficulty: monAnWithImage.difficulty,
                    cookTime: monAnWithImage.cookTime,
                    onViewDetail: () {
                      AppRouter.navigateTo(
                        context,
                        RouteName.productDetail,
                        arguments: monAn.maMonAn,
                      );
                    },
                  );
                },
                childCount: monAnList.length + (state.isLoadingMore ? 1 : 0),
              ),
            ),
          );
        }

        return const SliverToBoxAdapter(child: SizedBox.shrink());
      },
    );
  }
}
