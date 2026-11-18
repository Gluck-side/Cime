import 'package:flutter/foundation.dart' show kReleaseMode;

/// Release builds for Android and Windows share the first commercial scope:
/// general and specialized retail. Partial verticals remain in the demo build.
/// Debug builds retain the full prototype catalog for development and review.
const commercialLaunchEdition = bool.fromEnvironment(
  'CIME_COMMERCIAL_LAUNCH',
  defaultValue: kReleaseMode,
);

const commercialWorkspaceTypes = <String>{'business'};
const commercialIndustryDomains = <String>{'Entreprise'};
