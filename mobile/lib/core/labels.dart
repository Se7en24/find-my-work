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
