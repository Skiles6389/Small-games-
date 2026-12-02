import 'ad_config.dart';
import 'ad_service.dart';

/// The web has no AdMob: placeholders stand in so the flow can be tried.
AdService createAdService(AdConfig? config) => FakeAdService();
