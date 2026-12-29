import 'package:foddu/app/modules/coupons/bindings/coupons_binding.dart';
import 'package:foddu/app/modules/coupons/views/coupons_view.dart';
import 'package:foddu/app/modules/support_ticket/bindings/support_ticket_binding.dart';
import 'package:foddu/app/modules/support_ticket/views/support_ticket_view.dart';
import 'package:foddu/app/modules/support_ticket_details/bindings/support_ticket_details_binding.dart';
import 'package:foddu/app/modules/support_ticket_details/views/support_ticket_details_view.dart';
import 'package:foddu/app/modules/reviews/bindings/my_reviews_binding.dart';
import 'package:foddu/app/modules/reviews/views/my_reviews_view.dart';
import 'package:foddu/app/modules/blog/binding.dart/blog_binding.dart';
import 'package:foddu/app/modules/blog/views/blog_view.dart';
import 'package:foddu/app/modules/blog/views/blog_details_view.dart';
import 'package:foddu/app/modules/aboutus/bindings/aboutus_binding.dart';
import 'package:foddu/app/modules/aboutus/views/aboutus_view.dart';
import 'package:foddu/app/modules/contact/views/contact_view.dart';
import 'package:foddu/app/modules/profile_legacy/contact/view/contact_us_view.dart';
import 'package:foddu/app/modules/category_search/bindings/category_search_binding.dart';
import 'package:foddu/app/modules/category_search/views/category_search_view.dart';
import 'package:foddu/app/modules/profile_legacy/orders/binding/order_binding.dart';
import 'package:foddu/app/modules/profile_legacy/orders/order_products/binding/order_products_binding.dart';
import 'package:foddu/app/modules/profile_legacy/orders/order_products/view/order_view.dart';
import 'package:foddu/app/modules/profile_legacy/orders/orders_details/binding/orderdetails_binding.dart';
import 'package:foddu/app/modules/profile_legacy/orders/orders_details/view/orderdetails_view.dart';
import 'package:foddu/app/modules/profile_legacy/orders/view/order_view.dart';
import 'package:foddu/app/modules/profile_legacy/privacy_policy/view/privacy_policy_view.dart';
import 'package:foddu/app/modules/profile_legacy/terms&condition/view/terms_conditions_view.dart';
import 'package:foddu/app/modules/add_profile/bindings/add_profile_binding.dart';
import 'package:foddu/app/modules/add_profile/views/add_profile_view.dart';
import 'package:foddu/app/modules/address/bindings/address_form_binding.dart';
import 'package:foddu/app/modules/address/bindings/address_list_binding.dart';
import 'package:foddu/app/modules/address/views/address_form_view.dart';
import 'package:foddu/app/modules/address/views/address_list_view.dart';
import 'package:foddu/app/modules/addtocart/bindings/add_to_cart_bindings.dart';
import 'package:foddu/app/modules/addtocart/views/add_to_cart_views.dart';
import 'package:foddu/app/modules/auth/createnewpassword/bindings/create_new_password__bindings.dart';
import 'package:foddu/app/modules/auth/createnewpassword/views/create_new_password_view.dart';
import 'package:foddu/app/modules/auth/forgotepassword/bindings/forgotepassword_binding.dart';
import 'package:foddu/app/modules/auth/forgotepassword/views/forgotepassword_view.dart';
import 'package:foddu/app/modules/auth/login/bindings/login_binding.dart';

import 'package:foddu/app/modules/auth/login/views/login_view.dart';
import 'package:foddu/app/modules/auth/otp/binding/otp_binding.dart';
import 'package:foddu/app/modules/auth/otp/view/otp_view.dart';
import 'package:foddu/app/modules/auth/register/bindings/register_binding.dart';
import 'package:foddu/app/modules/auth/register/views/register_view.dart';
import 'package:foddu/app/modules/bottomar/bindings/bottombar_binding.dart';
import 'package:foddu/app/modules/bottomar/views/bottombar_view.dart';
import 'package:foddu/app/modules/cart/bindings/cart_binding.dart';
import 'package:foddu/app/modules/cart/views/cart_view.dart';
import 'package:foddu/app/modules/category/bindings/category_binding.dart';
import 'package:foddu/app/modules/category/views/categorydetail_view.dart';
import 'package:foddu/app/modules/checkout/bindings/checkout_bindings.dart';
import 'package:foddu/app/modules/checkout/views/checkout_views.dart';
import 'package:foddu/app/modules/choose_category/bindings/choose_category_binding.dart';
import 'package:foddu/app/modules/choose_category/views/choose_category_view.dart';
import 'package:foddu/app/modules/helpandsupport/bindings/helpandsupport_binding.dart';
import 'package:foddu/app/modules/helpandsupport/views/helpandsupport_view.dart';
import 'package:foddu/app/modules/homepage/bindings/homepage_binding.dart';
import 'package:foddu/app/modules/homepage/views/home_page_view.dart';
import 'package:foddu/app/modules/intro/bindings/intro_binding.dart';
import 'package:foddu/app/modules/intro/views/intro_view.dart';
import 'package:foddu/app/modules/notification/binding/notificatin_binding.dart';
import 'package:foddu/app/modules/notification/views/notification_view.dart';
import 'package:foddu/app/modules/onboarding/bindings/onboarding_binding.dart';
import 'package:foddu/app/modules/onboarding/views/onboarding_view.dart';
import 'package:foddu/app/modules/orderResponse/bindings/checkout_binding.dart';
import 'package:foddu/app/modules/orderResponse/views/ordersucess_view.dart';
import 'package:foddu/app/modules/product/bindings/product_binding.dart';
import 'package:foddu/app/modules/product/views/product_view.dart';
import 'package:foddu/app/modules/search/bindings/search_binding.dart';
import 'package:foddu/app/modules/search/views/search_view.dart';
import 'package:foddu/app/modules/shop/bindings/shop_binding.dart';
import 'package:foddu/app/modules/shop/views/shop_view.dart';
import 'package:foddu/app/modules/splashscreen/bindings/splashscreen_binding.dart';
import 'package:foddu/app/modules/splashscreen/view/splashscreen_view.dart';
import 'package:foddu/app/modules/termsandcondition/bindings/termsandcondition_binding.dart';
import 'package:foddu/app/modules/termsandcondition/views/termsandcondition_view.dart';
import 'package:foddu/app/modules/wishlist/bindings/wishlist_binding.dart';
import 'package:foddu/app/modules/wishlist/views/wishlist_view.dart';
import 'package:foddu/app/routes/middleware/require_customer_auth_middleware.dart';
import 'package:get/get.dart';
part 'app_routes.dart';

class AppPages {
  AppPages._();

  static const INITIAL = Routes.SPLASH;

  static List<GetPage<dynamic>> get pages => routes;

  static final routes = [
    GetPage(
        name: _Paths.INTRO,
        page: () => const IntroView(),
        binding: IntroBinding()),
    GetPage(
      name: _Paths.SPLASH,
      page: () => const SplashscreenView(),
      binding: SplashscreenBinding(),
    ),
    GetPage(
      name: _Paths.ONBOARDING,
      page: () => const OnboardingView(),
      binding: OnboardingBinding(),
    ),

    GetPage(
      name: _Paths.REGISTER,
      page: () => const RegisterView(),
      binding: RegisterBinding(),
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 300),
    ),

    GetPage(
      name: _Paths.ADDRESS_LIST,
      page: () => const AddressListView(),
      binding: AddressListBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),
    GetPage(
      name: _Paths.ADDRESS_FORM,
      page: () => const AddressFormView(),
      binding: AddressFormBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),

    // GetPage(
    //   name: _Paths.SIGNIN,
    //   page: () => const SigninView(),
    //   binding: SigninBindings(),
    // ),

    GetPage(
      name: _Paths.LOGIN,
      page: () => const LoginView(),
      binding: LoginBinding(),
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 300),
    ),

    // GetPage(
    //   name: _Paths.SIGNUP,
    //   page: () => const SignupView(),
    //   binding: SignupBinding(),
    // ),

    GetPage(
      name: _Paths.SEARCH,
      page: () => const SearchView(),
      binding: SearchBinding(),
    ),

    GetPage(
      name: _Paths.FOREGETPASSWORD,
      page: () => const ForgotepasswordView(),
      binding: ForgotepasswordBinding(),
    ),

    GetPage(
      name: _Paths.OTP,
      page: () => const OtpView(),
      binding: OtpBinding(),
    ),

    GetPage(
      name: _Paths.HOME,
      page: () => const HomePageView(),
      binding: HomepageBinding(),
    ),

    GetPage(
      name: _Paths.CREATENEWPASSWORD,
      page: () => const CreateNewPasswordView(),
      binding: CreateNewPasswordBinding(),
    ),

    GetPage(
      name: _Paths.ADDPROFILE,
      page: () => const AddProfileView(),
      binding: AddProfileBinding(),
    ),

    GetPage(
      name: _Paths.CHOOSECATEGORY,
      page: () => const ChooseCategoryView(),
      binding: ChooseCategoryBinding(),
    ),

    // GetPage(
    //   name: _Paths.PRODUCTDETAILS,
    //   page: () => const ProductDetailViews(),
    //   binding: ProductDetailsBinding(),
    // ),

    GetPage(
      name: _Paths.ADDTOCART,
      page: () => const AddToCartViews(),
      binding: AddToCartBindings(),
    ),

    GetPage(
        name: _Paths.CART,
        page: () => const CartView(),
        binding: CartBinding(),
        children: [
          GetPage(
            name: _Paths.PAYMENT,
            page: () => CheckoutViews(),
            binding: CheckOutBinding(),
          ),
          GetPage(
            name: _Paths.ORDERSUCCESS,
            page: () => const OrdersucessView(),
            binding: OrderResponseBinding(),
          ),
        ]),

    GetPage(
      name: _Paths.PRODUCTDETAILS,
      page: () => ProductView(),
      binding: ProductBinding(),
    ),
    // Allow product details to resolve from an ID in the route URL. Existing
    // in-app navigation can continue passing the productId argument.
    GetPage(
      name: '${_Paths.PRODUCTDETAILS}/:productId',
      page: () => ProductView(),
      binding: ProductBinding(),
    ),

    GetPage(
      name: _Paths.CHECKOUT,
      page: () => CheckoutViews(),
      binding: CheckOutBinding(),
    ),

    GetPage(
      name: _Paths.DETAILCATEGORY,
      page: () => CategeorydetailView(),
      binding: CategoryBinding(),
    ),

    GetPage(
      name: _Paths.SHOPPRODUCTLISTVIEW,
      page: () => const ShopView(),
      binding: ShopBinding(),
    ),

    GetPage(
      name: _Paths.WISHLIST,
      page: () => WishlistView(),
      binding: WishlistBinding(),
    ),

    GetPage(
      name: _Paths.ORDERS,
      page: () => OrdersView(),
      binding: OrdersBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),

    GetPage(
      name: _Paths.ORDER_DETAILS,
      page: () => const OrderdetailView(),
      binding: OrderdetailBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),

    GetPage(
      name: _Paths.ORDER_PRODUCTS,
      page: () => const OrderProductsView(),
      binding: OrderProductsBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),
    // GetPage(
    //   name: _Paths.LOGIN,
    //   page: () => LoginView(),
    //   binding: LoginBinding(),
    // ),

    // GetPage(
    //   name: _Paths.MOBILELOGINOTP,
    //   page: () => LoginOtpView(),
    //   binding: MobileNoLoginBinding(),
    // ),
    // GetPage(
    //   name: _Paths.MOBILEREGISTER,
    //   page: () => MobileNoRegisterView(),
    //   binding: MobileNoLoginBinding(),
    // ),
    // GetPage(
    //   name: _Paths.HOME,
    //   page: () => Testinghome(),
    //   binding: HomepageBinding(),
    // ),

    GetPage(
      name: _Paths.PAYMENT,
      page: () => CheckoutViews(),
      binding: CheckOutBinding(),
    ),

    GetPage(
      name: _Paths.BOTTOMBAR,
      page: () => BottombarView(),
      binding: BottombarBinding(),
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 300),
    ),
    // GetPage(
    //   name: _Paths.CATEGORY,
    //   page: () => CategoryView(),
    //   binding: CategoryBinding(),
    // ),
    GetPage(
      name: _Paths.NOTIFICATION,
      page: () => const NotificationsView(),
      binding: NotificationsBinding(),
    ),

    GetPage(
      name: _Paths.HELPANDSUPPORT,
      page: () => const HelpandsupportView(),
      binding: HelpandsupportBinding(),
    ),
    GetPage(
      name: _Paths.ABOUTUS,
      page: () => const AboutusView(),
      binding: AboutusBinding(),
    ),
    GetPage(
      name: _Paths.TERMSANDCONDITION,
      page: () => const TermsandconditionView(),
      binding: TermsandconditionBinding(),
    ),
    // GetPage(
    //   name: _Paths.CUSTOMPAGE,
    //   page: () => CustomPageView(),
    //   binding: CustomPageBinding(),
    // ),

    GetPage(
      name: _Paths.CONTACT,
      page: () => const ContactView(),
    ),
    GetPage(
      name: _Paths.CONTACTUS,
      page: () => const ContactUsView(),
    ),

    GetPage(
      name: _Paths.PRIVACY_POLICY,
      page: () => const PrivacyPolicyView(),
    ),
    GetPage(
      name: _Paths.TERMS_CONDITIONS,
      page: () => const TermsConditionsView(),
    ),
    GetPage(
      name: _Paths.CATEGORY_SEARCH,
      page: () => const CategorySearchView(),
      binding: CategorySearchBinding(),
    ),
    GetPage(
      name: _Paths.SUPPORT_TICKET,
      page: () => const SupportTicketView(),
      binding: SupportTicketBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),
    GetPage(
      name: _Paths.SUPPORT_TICKET_DETAILS,
      page: () => const SupportTicketDetailsView(),
      binding: SupportTicketDetailsBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),
    GetPage(
      name: _Paths.MY_REVIEWS,
      page: () => const MyReviewsView(),
      binding: MyReviewsBinding(),
      middlewares: [RequireCustomerAuthMiddleware()],
    ),
    GetPage(
      name: _Paths.BLOG,
      page: () => const BlogView(),
      binding: BlogBinding(),
    ),
    GetPage(
      name: _Paths.BLOG_DETAILS,
      page: () => const BlogDetailsView(),
      binding: BlogBinding(),
    ),
    GetPage(
      name: _Paths.COUPONS,
      page: () => const CouponsView(),
      binding: CouponsBinding(),
    ),
  ];

  // GetPage(
  //   name: _Paths.PAYMENT,
  //   page: () =>
  // ),
  // GetPage(
  //   name: _Paths.BLOG,
  //   page: () => BlogView(),
  //   binding: BlogBinding(),
  // ),
  // GetPage(
  //   name: _Paths.BLOG_DETAILS,
  //   page: () => BlogDetailsView(),
  //   binding: BlogBinding(),
  // ),
  // GetPage(
  //   name: _Paths.CONTACT,
  //   page: () => ContactView(),
  //   binding: ContactBinding(),
  // ),
  // GetPage(
  //   name: _Paths.PROFILE,
  //   page: () => ProfileView(),
  //   binding: ProfileBinding(),
  // ),
  // GetPage(
  //   name: _Paths.DELETE_ACCOUNT,
  //   page: () => DeleteAccountView(),
  //   binding: DeleteAccountBinding(),
  // ),
  // GetPage(
  //   name: _Paths.ORDERS,
  //   page: () => OrdersView(),
  //   binding: OrdersBindi
  //];
}
