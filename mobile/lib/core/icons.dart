import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/models.dart';

/// One icon source (Lucide), exposed under design-system names (4.2).
abstract final class FmwIcons {
  static const IconData jobs = LucideIcons.briefcase;
  static const IconData myJobs = LucideIcons.listChecks;
  static const IconData alerts = LucideIcons.bell;
  static const IconData me = LucideIcons.user;
  static const IconData phone = LucideIcons.phone;
  static const IconData message = LucideIcons.messageCircle;
  static const IconData directions = LucideIcons.navigation;
  static const IconData plus = LucideIcons.plus;
  static const IconData back = LucideIcons.chevronLeft;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData chevronDown = LucideIcons.chevronDown;
  static const IconData close = LucideIcons.x;
  static const IconData check = LucideIcons.check;
  static const IconData minus = LucideIcons.minus;
  static const IconData flag = LucideIcons.flag;
  static const IconData clock = LucideIcons.clock;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData mapPin = LucideIcons.mapPin;
  static const IconData users = LucideIcons.users;
  static const IconData star = LucideIcons.star;
  static const IconData lock = LucideIcons.lock;
  static const IconData info = LucideIcons.info;
  static const IconData hourglass = LucideIcons.hourglass;
  static const IconData userPlus = LucideIcons.userPlus;
  static const IconData rupee = LucideIcons.indianRupee;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData error = LucideIcons.circleAlert;
  static const IconData settings = LucideIcons.settings;
  static const IconData safety = LucideIcons.shieldCheck;
  static const IconData help = LucideIcons.circleHelp;
  static const IconData logout = LucideIcons.logOut;
  static const IconData offline = LucideIcons.wifiOff;
  static const IconData gallery = LucideIcons.layoutGrid;
  static const IconData swap = LucideIcons.refreshCw;
  static const IconData more = LucideIcons.ellipsisVertical;
  static const IconData arrowUp = LucideIcons.arrowUp;
  static const IconData arrowDown = LucideIcons.arrowDown;
  static const IconData arrowLeft = LucideIcons.arrowLeft;
  static const IconData arrowRight = LucideIcons.arrowRight;

  /// Icon of a category by its slug. A slug an admin adds later gets the generic "dots".
  static IconData forSlug(String slug) => switch (slug) {
    'catering_waiter' => forCategory(JobCategory.catering),
    'kitchen_helper' => forCategory(JobCategory.kitchen),
    'workshop_assistant' => forCategory(JobCategory.workshop),
    'automotive_helper' => forCategory(JobCategory.automotive),
    'shop_assistant' => forCategory(JobCategory.shop),
    'delivery' => forCategory(JobCategory.delivery),
    'event_staff' => forCategory(JobCategory.event),
    'loading_unloading' => forCategory(JobCategory.loading),
    'farm_field' => forCategory(JobCategory.farm),
    'cleaning' => forCategory(JobCategory.cleaning),
    _ => forCategory(JobCategory.other),
  };

  static IconData forCategory(JobCategory c) => switch (c) {
    JobCategory.catering => LucideIcons.utensils,
    JobCategory.kitchen => LucideIcons.chefHat,
    JobCategory.workshop => LucideIcons.wrench,
    JobCategory.automotive => LucideIcons.car,
    JobCategory.shop => LucideIcons.store,
    JobCategory.delivery => LucideIcons.bike,
    JobCategory.event => LucideIcons.tent,
    JobCategory.loading => LucideIcons.package,
    JobCategory.farm => LucideIcons.sprout,
    JobCategory.cleaning => LucideIcons.sprayCan,
    JobCategory.other => LucideIcons.ellipsis,
  };
}
