import 'package:flutter/material.dart';
import 'catalog.dart';
import 'create_school_screen.dart';
import 'plans_screen.dart';
import 'trial_codes_screen.dart';
import 'widgets.dart';

/// The real screen for a catalog item, or a "Coming soon" page while it is not built yet.
Widget screenFor(SaItem it) {
  switch (it.title) {
    case 'Create School':
      return const CreateSchoolScreen();
    case 'Subscription Plans':
      return const PlansScreen();
    case 'Trial Codes':
      return const TrialCodesScreen();
    default:
      return ComingSoonScreen(title: it.title, subtitle: it.sub, icon: it.icon);
  }
}

/// Items that are already built (used to hide the "Soon" chip).
const Set<String> builtTitles = {'Create School', 'Subscription Plans', 'Trial Codes'};
