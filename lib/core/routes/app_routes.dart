import 'package:flutter/material.dart';
import 'package:mc_express/features/auth/presentation/auth_screen.dart';
import 'package:mc_express/features/booking/presentation/balance_payment_screen.dart';
import 'package:mc_express/features/booking/presentation/booking_success_screen.dart';
import 'package:mc_express/features/booking/presentation/booking_summary_screen.dart';
import 'package:mc_express/features/booking/presentation/quote_request_screen.dart';
import 'package:mc_express/features/booking/presentation/rating_screen.dart';
import 'package:mc_express/features/booking/presentation/recharge_screen.dart';
import 'package:mc_express/features/booking/presentation/service_chat_screen.dart';
import 'package:mc_express/features/booking/presentation/service_offers_screen.dart';
import 'package:mc_express/features/booking/presentation/service_payment_screen.dart';
import 'package:mc_express/features/booking/presentation/tracking_screen.dart';
import 'package:mc_express/features/home/presentation/home_screen.dart';
import 'package:mc_express/features/onboarding/presentation/account_type_screen.dart';
import 'package:mc_express/features/onboarding/presentation/location_permission_screen.dart';
import 'package:mc_express/features/onboarding/presentation/service_groups_screen.dart';
import 'package:mc_express/features/professional/presentation/professional_dashboard_screen.dart';
import 'package:mc_express/features/professional/presentation/professional_earnings_screen.dart';
import 'package:mc_express/features/professional/presentation/professional_profile_screen.dart';
import 'package:mc_express/features/professional/presentation/professional_radar_screen.dart';
import 'package:mc_express/features/professional/presentation/professional_work_screen.dart';
import 'package:mc_express/features/profile/presentation/account_screen.dart';
import 'package:mc_express/features/profile/presentation/history_screen.dart';
import 'package:mc_express/features/profile/presentation/professional_settings_screen.dart';
import 'package:mc_express/features/splash/presentation/goodbye_screen.dart';
import 'package:mc_express/features/search/presentation/professionals_screen.dart';
import 'package:mc_express/features/splash/presentation/splash_screen.dart';

class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String accountType = '/account-type';
  static const String locationPermission = '/location-permission';
  static const String serviceGroups = '/service-groups';
  static const String auth = '/auth';
  static const String home = '/home';
  static const String professionals = '/professionals';
  static const String professionalProfile = '/professional-profile';
  static const String professionalDashboard = '/professional-dashboard';
  static const String professionalRadar = '/professional-radar';
  static const String professionalEarnings = '/professional-earnings';
  static const String professionalWork = '/professional-work';
  static const String quoteRequest = '/quote-request';
  static const String bookingSummary = '/booking-summary';
  static const String bookingSuccess = '/booking-success';
  static const String serviceOffers = '/service-offers';
  static const String serviceChat = '/service-chat';
  static const String tracking = '/tracking';
  static const String servicePayment = '/service-payment';
  static const String balancePayment = '/balance-payment';
  static const String recharge = '/recharge';
  static const String rating = '/rating';
  static const String history = '/history';
  static const String account = '/account';
  static const String professionalSettings = '/professional-settings';
  static const String goodbye = '/goodbye';

  static Map<String, WidgetBuilder> get routes {
    return {
      splash: (_) => const SplashScreen(),
      accountType: (_) => const AccountTypeScreen(),
      locationPermission: (_) => const LocationPermissionScreen(),
      serviceGroups: (_) => const ServiceGroupsScreen(),
      auth: (_) => const AuthScreen(),
      home: (_) => const HomeScreen(),
      professionals: (_) => const ProfessionalsScreen(),
      professionalProfile: (_) => const ProfessionalProfileScreen(),
      professionalDashboard: (_) => const ProfessionalDashboardScreen(),
      professionalRadar: (_) => const ProfessionalRadarScreen(),
      professionalEarnings: (_) => const ProfessionalEarningsScreen(),
      professionalWork: (_) => const ProfessionalWorkScreen(),
      quoteRequest: (_) => const QuoteRequestScreen(),
      bookingSummary: (_) => const BookingSummaryScreen(),
      bookingSuccess: (_) => const BookingSuccessScreen(),
      serviceOffers: (_) => const ServiceOffersScreen(),
      serviceChat: (_) => const ServiceChatScreen(),
      tracking: (_) => const TrackingScreen(),
      servicePayment: (_) => const ServicePaymentScreen(),
      balancePayment: (_) => const BalancePaymentScreen(),
      recharge: (_) => const RechargeScreen(),
      rating: (_) => const RatingScreen(),
      history: (_) => const HistoryScreen(),
      account: (_) => const AccountScreen(),
      professionalSettings: (_) => const ProfessionalSettingsScreen(),
      goodbye: (_) => const GoodbyeScreen(),
    };
  }
}
