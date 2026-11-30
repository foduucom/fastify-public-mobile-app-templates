import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/data/models/intro_slider_model.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:get/get.dart';

class OnboardingController extends GetxController {
  final RxInt currentIndex = 0.obs;
  final RxBool isLoading = false.obs;
  final RxBool isPaused = false.obs;
  final RxList<IntroSlideItem> slides = <IntroSlideItem>[].obs;

  final PageController pageController = PageController();
  Timer? autoPaginationTimer;

  // Electronics fallback slides shown immediately and when offline
  static final List<IntroSlideItem> fallbackSlides = [
    IntroSlideItem.fromAsset(
      assetPath: 'assets/images/electro_onboarding_1.png',
      heading: 'Smart Tech, Everyday Life',
      description:
          'Explore the latest smartphones, laptops, audio gear, and smart gadgets in one place.',
      buttonText: 'Next',
      altText: 'Latest smartphones, laptops and wireless headphones showcase',
      order: 0,
    ),
    IntroSlideItem.fromAsset(
      assetPath: 'assets/images/electro_onboarding_2.png',
      heading: '100% Genuine & Best Deals',
      description:
          'Shop authentic electronics from top brands with exclusive app-only offers and warranty.',
      buttonText: 'Next',
      altText: 'Authentic electronics deals with brand warranty',
      order: 1,
    ),
    IntroSlideItem.fromAsset(
      assetPath: 'assets/images/electro_onboarding_3.png',
      heading: 'Fast Delivery & Easy Support',
      description:
          'Enjoy express doorstep delivery, secure payments, and hassle-free returns.',
      buttonText: 'Get Started',
      altText: 'Express delivery and secure checkout for electronics',
      order: 2,
    ),
  ];

  int get totalPages => slides.isEmpty ? fallbackSlides.length : slides.length;
  bool get isLastPage => currentIndex.value >= totalPages - 1;

  IntroSlideItem get currentSlide {
    if (slides.isNotEmpty && currentIndex.value < slides.length) {
      return slides[currentIndex.value];
    }
    if (currentIndex.value < fallbackSlides.length) {
      return fallbackSlides[currentIndex.value];
    }
    return fallbackSlides.first;
  }

  IntroSlideItem getSlide(int index) {
    if (slides.isNotEmpty && index < slides.length) {
      return slides[index];
    }
    if (index < fallbackSlides.length) {
      return fallbackSlides[index];
    }
    return fallbackSlides.first;
  }

  @override
  void onInit() {
    super.onInit();
    // Seed with local electronics slides so UI is never blank
    slides.assignAll(fallbackSlides);

    fetchIntroSlides();

    Future.delayed(const Duration(seconds: 3), () {
      if (!isClosed) startAutoPagination();
    });
  }

  /// Fetches intro slider from backend via BasicProvider (cached & retried).
  Future<void> fetchIntroSlides() async {
    try {
      isLoading.value = true;
      final response =
          await BasicProvider('slider/intro').getRequest(useCache: true);

      if (response == null) return;

      List<dynamic>? contentList;
      if (response is Map) {
        if (response['content'] is List) {
          contentList = response['content'] as List;
        } else if (response['data'] is Map &&
            response['data']['content'] is List) {
          contentList = response['data']['content'] as List;
        }
      } else if (response is List) {
        contentList = response;
      }

      if (contentList == null || contentList.isEmpty) return;

      final items = contentList
          .whereType<Map>()
          .map((item) => IntroSlideItem.fromJson(item))
          .toList();

      if (items.isEmpty) return;

      items.sort((a, b) => a.order.compareTo(b.order));
      slides.assignAll(items);
      slides.refresh();

      // Pre-cache remote WebP images
      for (final item in items) {
        if (!item.isAsset && item.fullImageUrl.isNotEmpty) {
          try {
            CachedNetworkImageProvider(item.fullImageUrl)
                .resolve(ImageConfiguration.empty);
          } catch (e) {
            debugPrint('Onboarding image pre-cache warning: $e');
          }
        }
      }

      restartAutoPagination();
    } catch (e) {
      debugPrint('Onboarding fetchIntroSlides error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void startAutoPagination() {
    autoPaginationTimer?.cancel();

    autoPaginationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!pageController.hasClients) {
        timer.cancel();
        return;
      }

      if (isPaused.value) return;

      try {
        if (currentIndex.value < totalPages - 1) {
          pageController.nextPage(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOutCubic,
          );
        } else {
          pageController.animateToPage(
            0,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeInOutCubic,
          );
        }
      } catch (e) {
        debugPrint('Onboarding auto pagination error: $e');
        timer.cancel();
      }
    });
  }

  @override
  void onClose() {
    stopAutoPagination();
    pageController.dispose();
    super.onClose();
  }

  void stopAutoPagination() {
    autoPaginationTimer?.cancel();
    autoPaginationTimer = null;
  }

  void restartAutoPagination() {
    stopAutoPagination();
    startAutoPagination();
  }

  void pauseAutoPagination() {
    isPaused.value = true;
  }

  void resumeAutoPagination() {
    isPaused.value = false;
  }

  void handlePageChange(int page) {
    currentIndex.value = page;
    restartAutoPagination();
  }

  void handleSkipPress() {
    navigateToMainApp();
  }

  void handlePrimaryButtonPress() {
    if (isLastPage) {
      navigateToMainApp();
    } else {
      goToPage(currentIndex.value + 1);
    }
  }

  void navigateToMainApp() {
    stopAutoPagination();
    AuthDetails.markIntroViewed();

    final isAuthorized =
        AuthDetails.isUserLogin() && AuthDetails.getToken() != null;
    if (isAuthorized) {
      Get.offAllNamed(Routes.BOTTOMBAR);
    } else {
      Get.offAllNamed(isOtpLogin ? Routes.MOBILELOGIN : Routes.LOGIN);
    }
  }

  void goToPage(int page) {
    if (!pageController.hasClients) return;
    pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOutCubic,
    );
  }
}
