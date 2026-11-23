import '../data/identity/models.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';

extension JobCategoryLabel on JobCategory {
  String label(AppLocalizations l) => switch (this) {
    JobCategory.catering => l.categoryCatering,
    JobCategory.kitchen => l.categoryKitchen,
    JobCategory.workshop => l.categoryWorkshop,
    JobCategory.automotive => l.categoryAutomotive,
    JobCategory.shop => l.categoryShop,
    JobCategory.delivery => l.categoryDelivery,
    JobCategory.event => l.categoryEvent,
    JobCategory.loading => l.categoryLoading,
    JobCategory.farm => l.categoryFarm,
    JobCategory.cleaning => l.categoryCleaning,
    JobCategory.other => l.categoryOther,
  };
}

/// Worker-word label of a job category slug (the skills a seeker can pick).
/// Null for a slug the app does not know, so the chip is skipped.
String? skillLabel(AppLocalizations l, String slug) => switch (slug) {
  'catering_waiter' => l.skillCateringWaiter,
  'kitchen_helper' => l.skillKitchenHelper,
  'workshop_assistant' => l.skillWorkshopAssistant,
  'automotive_helper' => l.skillAutomotiveHelper,
  'shop_assistant' => l.skillShopAssistant,
  'delivery' => l.skillDelivery,
  'event_staff' => l.skillEventStaff,
  'loading_unloading' => l.skillLoadingUnloading,
  'farm_field' => l.skillFarmField,
  'cleaning' => l.skillCleaning,
  'other' => l.skillOther,
  _ => null,
};

/// The seeded category slugs, used while the list is loading or offline.
const List<String> knownSkillSlugs = [
  'catering_waiter',
  'kitchen_helper',
  'workshop_assistant',
  'automotive_helper',
  'shop_assistant',
  'delivery',
  'event_staff',
  'loading_unloading',
  'farm_field',
  'cleaning',
  'other',
];

extension EmployerTypeLabel on EmployerType {
  String label(AppLocalizations l) => switch (this) {
    EmployerType.restaurant => l.employerTypeHotel,
    EmployerType.caterer => l.employerTypeCaterer,
    EmployerType.workshop => l.employerTypeWorkshop,
    EmployerType.shop => l.employerTypeShop,
    EmployerType.farm => l.employerTypeFarm,
    EmployerType.eventOrg => l.employerTypeEvents,
    EmployerType.household => l.employerTypeHousehold,
    EmployerType.other => l.employerTypeOther,
  };
}
