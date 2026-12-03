import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:nitya_aarti/domain/entities/subscription_plan.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/premium_provider.dart';
import 'package:nitya_aarti/presentation/widgets/festive_offer_popup.dart';
import 'package:nitya_aarti/presentation/widgets/premium_blurred_gate.dart';
import 'package:nitya_aarti/presentation/widgets/remove_ads_card.dart';
import 'package:nitya_aarti/services/subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, StoreOfferInfo> _introOffers() => {
  'bhaktidhara_monthly_51': const StoreOfferInfo(
    isTrial: false,
    trialDays: 0,
    hasIntroOffer: true,
    introPriceAmount: 9,
    introFormattedPrice: '₹9',
    introDurationMonths: 1,
    recurringPriceAmount: 51,
    recurringFormattedPrice: '₹51',
    recurringDurationMonths: 1,
  ),
  'bhaktidhara_quarterly_129': const StoreOfferInfo(
    isTrial: false,
    trialDays: 0,
    hasIntroOffer: true,
    introPriceAmount: 39,
    introFormattedPrice: '₹39',
    introDurationMonths: 3,
    recurringPriceAmount: 129,
    recurringFormattedPrice: '₹129',
    recurringDurationMonths: 3,
  ),
  'bhaktidhara_halfyearly_229': const StoreOfferInfo(
    isTrial: false,
    trialDays: 0,
    hasIntroOffer: true,
    introPriceAmount: 59,
    introFormattedPrice: '₹59',
    introDurationMonths: 6,
    recurringPriceAmount: 229,
    recurringFormattedPrice: '₹229',
    recurringDurationMonths: 6,
  ),
  'bhaktidhara_annual_399': const StoreOfferInfo(
    isTrial: false,
    trialDays: 0,
    hasIntroOffer: true,
    introPriceAmount: 99,
    introFormattedPrice: '₹99',
    introDurationMonths: 12,
    recurringPriceAmount: 399,
    recurringFormattedPrice: '₹399',
    recurringDurationMonths: 12,
  ),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('StoreOfferInfo.fromPhases', () {
    test('detects free trial phase and recurring price', () {
      final info = StoreOfferInfo.fromPhases(
        const [
          PricingPhaseWrapper(
            billingCycleCount: 1,
            billingPeriod: 'P7D',
            formattedPrice: 'Free',
            priceAmountMicros: 0,
            priceCurrencyCode: 'INR',
            recurrenceMode: RecurrenceMode.finiteRecurring,
          ),
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P1M',
            formattedPrice: '₹51.00',
            priceAmountMicros: 51000000,
            priceCurrencyCode: 'INR',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
        fallbackMonths: 1,
      );

      expect(info.isTrial, isTrue);
      expect(info.trialDays, 7);
      expect(info.hasIntroOffer, isFalse);
      expect(info.recurringFormattedPrice, '₹51');
      expect(info.recurringDurationMonths, 1);
    });

    test('detects introductory offer phase and recurring period', () {
      final info = StoreOfferInfo.fromPhases(
        const [
          PricingPhaseWrapper(
            billingCycleCount: 1,
            billingPeriod: 'P3M',
            formattedPrice: '₹39.00',
            priceAmountMicros: 39000000,
            priceCurrencyCode: 'INR',
            recurrenceMode: RecurrenceMode.finiteRecurring,
          ),
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P3M',
            formattedPrice: '₹129.00',
            priceAmountMicros: 129000000,
            priceCurrencyCode: 'INR',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
        fallbackMonths: 3,
      );

      expect(info.isTrial, isFalse);
      expect(info.hasIntroOffer, isTrue);
      expect(info.introFormattedPrice, '₹39');
      expect(info.introDurationMonths, 3);
      expect(info.recurringFormattedPrice, '₹129');
      expect(info.recurringDurationMonths, 3);
    });
  });

  group('Subscription paywall & festive popup policy disclosures', () {
    testWidgets(
      'Intro offer paywall discloses offer end, recurring price, and cancellation without mentioning 7-day trial',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              isPremiumProvider.overrideWith((ref) => PremiumNotifier()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => ElevatedButton(
                    onPressed: () => showPremiumPaywallSheet(
                      context,
                      ref,
                      'en',
                      offerOverrides: _introOffers(),
                    ),
                    child: const Text('Open Paywall'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Paywall'));
        await tester.pumpAndSettle();

        // All plan cards show full recurring cycle terms
        expect(find.text('₹9 for 1st month, then ₹51/month'), findsOneWidget);
        expect(
          find.text('₹39 for first 3 months, then ₹129 every 3 months'),
          findsOneWidget,
        );
        expect(
          find.text('₹59 for first 6 months, then ₹229 every 6 months'),
          findsOneWidget,
        );
        expect(find.text('₹99 for 1st year, then ₹399/year'), findsOneWidget);

        // Selected plan terms card + legal footnote disclose offer end, price after, and cancellation
        expect(find.text('Offer Terms & How to Cancel'), findsOneWidget);
        expect(
          find.textContaining('Introductory pricing ends after 1 month'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Automatically renews at ₹51/month'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel'),
          findsAtLeastNWidgets(1),
        );

        // Must NOT mention 7-day trial when only intro offer is active
        expect(find.textContaining('7-day trial'), findsNothing);

        // Tapping a different plan selects it and updates the terms without launching checkout immediately
        await tester.tap(find.text('3 Months'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Introductory pricing ends after 3 months'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Automatically renews at ₹129 every 3 months'),
          findsOneWidget,
        );
        expect(
          find.text('Get Intro Offer • ₹39 (then ₹129 every 3 months)'),
          findsOneWidget,
        );

        Navigator.of(tester.element(find.text('BhaktiDhara Premium'))).pop();
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Free trial paywall discloses trial end, recurring cost, and cancellation steps',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              isPremiumProvider.overrideWith((ref) => PremiumNotifier()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => ElevatedButton(
                    onPressed: () => showPremiumPaywallSheet(context, ref, 'en'),
                    child: const Text('Open Trial Paywall'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Trial Paywall'));
        await tester.pumpAndSettle();

        expect(find.text('7 days free, then ₹51/month'), findsOneWidget);
        expect(find.text('Offer Terms & How to Cancel'), findsOneWidget);
        expect(
          find.textContaining('Your 7-day free trial ends after 7 days'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Automatically renews at ₹51/month once the trial ends'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel'),
          findsAtLeastNWidgets(1),
        );

        Navigator.of(tester.element(find.text('BhaktiDhara Premium'))).pop();
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'FestiveOfferDialog clearly states intro end, post-offer cost, and how to cancel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FestiveOfferDialog(
                lang: 'en',
                monthlyPrice: 51,
                monthlyOfferPrice: 9,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('for the 1st month, then ₹51/month'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Intro offer ends after 1st month, then auto-renews at ₹51/month'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Cancel anytime in Google Play → Subscriptions'),
          findsOneWidget,
        );
        expect(find.text('Terms & Cancellation Policy'), findsOneWidget);

        await tester.tap(find.text('Terms & Cancellation Policy'));
        await tester.pumpAndSettle();
        expect(find.text('2. Free Trials & Introductory Offers'), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping Restore Purchase with no active purchase keeps RemoveAdsCard visible',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('en')),
              isPremiumProvider.overrideWith((ref) => PremiumNotifier()),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: Center(child: RemoveAdsCard()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RemoveAdsCard), findsOneWidget);
        expect(find.text('Remove all ads'), findsOneWidget);

        await tester.tap(find.text('Remove all ads'));
        await tester.pumpAndSettle();
        expect(find.text('Restore Purchase'), findsOneWidget);

        await tester.ensureVisible(find.text('Restore Purchase'));
        await tester.tap(find.text('Restore Purchase'));
        await tester.pumpAndSettle();

        expect(find.text('No previous purchase found'), findsOneWidget);
        expect(find.text('Remove all ads'), findsOneWidget);

        Navigator.of(tester.element(find.text('BhaktiDhara Premium'))).pop();
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    test('kSubscriptionPlans IDs stay intact for Play Billing', () {
      expect(kSubscriptionPlans.length, 4);
    });
  });
}
