import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The app's icon vocabulary.
///
/// **Semantic names, one family.** Screens ask for *what a glyph means* —
/// `AppIcons.security`, `AppIcons.offline` — never for a particular drawing.
/// That keeps a concept looking identical everywhere it appears and makes a
/// family swap a change to this file rather than a sweep of the codebase.
///
/// The family is [Lucide](https://lucide.dev): a single 24px grid at a uniform
/// 2px stroke. It replaced Material Icons, which the app had been drawing from
/// all three families at once — 78 `_rounded`, 63 filled and 40 `_outlined`
/// references, with fifteen-odd screens mixing two or three in the same view.
/// Material's families differ in stroke terminal and corner radius, so a soft
/// rounded glyph beside a heavy filled one read as sloppy no matter what the
/// palette did.
///
/// Linear line icons are also the right register for ink & paper: they sit
/// with the hairline rules rather than fighting them, and they hold their
/// weight against text instead of blotting next to it.
///
/// Adding one: give it a *meaning*, not a picture. `AppIcons.compliance`, not
/// `AppIcons.gavel`.
abstract final class AppIcons {

  // Navigation & chrome
  static const IconData home = LucideIcons.house;
  static const IconData switchAccount = LucideIcons.arrowLeftRight;
  static const IconData back = LucideIcons.arrowLeft;
  static const IconData forward = LucideIcons.chevronRight;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData close = LucideIcons.x;
  static const IconData expand = LucideIcons.chevronDown;
  static const IconData collapse = LucideIcons.chevronUp;
  static const IconData apps = LucideIcons.layoutGrid;
  static const IconData grid = LucideIcons.layoutGrid;
  static const IconData widgets = LucideIcons.blocks;
  static const IconData inbox = LucideIcons.inbox;
  static const IconData notifications = LucideIcons.bell;
  static const IconData search = LucideIcons.search;

  // State & feedback
  static const IconData success = LucideIcons.circleCheck;
  static const IconData error = LucideIcons.circleAlert;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData info = LucideIcons.info;
  static const IconData pending = LucideIcons.hourglass;
  static const IconData priority = LucideIcons.circleAlert;
  static const IconData elapsed = LucideIcons.timer;
  static const IconData noResults = LucideIcons.searchX;

  // Security & compliance
  static const IconData security = LucideIcons.shieldCheck;
  static const IconData shield = LucideIcons.shield;
  static const IconData verified = LucideIcons.badgeCheck;
  static const IconData verifiedUser = LucideIcons.shieldCheck;
  static const IconData privacy = LucideIcons.shieldAlert;
  static const IconData compliance = LucideIcons.gavel;
  static const IconData adminPolicy = LucideIcons.shieldUser;
  static const IconData protectionWarning = LucideIcons.shieldAlert;
  static const IconData protectionFailed = LucideIcons.shieldX;
  static const IconData lock = LucideIcons.lock;
  static const IconData unlocked = LucideIcons.lockOpen;
  static const IconData lockTimed = LucideIcons.lock;
  static const IconData blocked = LucideIcons.ban;
  static const IconData credential = LucideIcons.idCard;

  // Device & hardware
  static const IconData device = LucideIcons.smartphone;
  static const IconData deviceSetup = LucideIcons.smartphone;
  static const IconData processor = LucideIcons.cpu;
  static const IconData storage = LucideIcons.hardDrive;
  static const IconData batteryFull = LucideIcons.batteryFull;
  static const IconData batteryCharging = LucideIcons.batteryCharging;
  static const IconData batteryLow = LucideIcons.batteryWarning;
  static const IconData batteryUnknown = LucideIcons.batteryWarning;
  // Discrete charge steps for the launcher status bar. Lucide draws three
  // fill levels rather than Material's five bars, so 70/50/30 collapse onto
  // medium; the numeric percentage beside the glyph carries the precision.
  static const IconData batteryHigh = LucideIcons.batteryFull;
  static const IconData batteryMedium = LucideIcons.batteryMedium;
  static const IconData batteryEmpty = LucideIcons.batteryLow;
  static const IconData power = LucideIcons.zap;
  static const IconData flash = LucideIcons.zap;
  static const IconData server = LucideIcons.server;
  static const IconData package = LucideIcons.package;

  // Connectivity & sync
  static const IconData wifi = LucideIcons.wifi;
  static const IconData wifiOff = LucideIcons.wifiOff;
  static const IconData offline = LucideIcons.cloudOff;
  static const IconData synced = LucideIcons.cloudCheck;
  static const IconData sync = LucideIcons.refreshCw;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData network = LucideIcons.settings2;
  static const IconData networkCheck = LucideIcons.activity;
  static const IconData link = LucideIcons.link;
  static const IconData download = LucideIcons.download;
  static const IconData update = LucideIcons.download;
  static const IconData systemUpdate = LucideIcons.cloudDownload;

  // Location
  static const IconData location = LucideIcons.mapPin;
  static const IconData locationOff = LucideIcons.mapPinOff;
  static const IconData locationWrong = LucideIcons.mapPinX;
  static const IconData locate = LucideIcons.locateFixed;
  static const IconData map = LucideIcons.map;

  // People & organisation
  static const IconData user = LucideIcons.user;
  static const IconData userBlocked = LucideIcons.userX;
  static const IconData organisation = LucideIcons.building2;
  static const IconData support = LucideIcons.headset;
  static const IconData store = LucideIcons.store;
  static const IconData shipping = LucideIcons.truck;

  // Communication
  static const IconData mail = LucideIcons.mail;
  static const IconData mailRead = LucideIcons.mailCheck;
  static const IconData mailUnread = LucideIcons.mailOpen;
  static const IconData announcement = LucideIcons.megaphone;
  static const IconData phone = LucideIcons.smartphone;

  // Documents & data
  static const IconData document = LucideIcons.fileText;
  static const IconData report = LucideIcons.fileText;
  static const IconData date = LucideIcons.calendar;
  static const IconData time = LucideIcons.clock;
  static const IconData filter = LucideIcons.filter;
  static const IconData filterClear = LucideIcons.filterX;
  static const IconData pin = LucideIcons.pin;
  static const IconData scanQr = LucideIcons.scanQrCode;

  // Settings & appearance
  static const IconData tune = LucideIcons.slidersHorizontal;
  static const IconData appearance = LucideIcons.palette;
  static const IconData themeLight = LucideIcons.sun;
  static const IconData themeDark = LucideIcons.moon;
  static const IconData themeAuto = LucideIcons.sunMoon;
  static const IconData language = LucideIcons.languages;
  static const IconData signOut = LucideIcons.logOut;
  static const IconData delete = LucideIcons.trash2;
  static const IconData backspace = LucideIcons.delete;
  static const IconData debug = LucideIcons.bug;
  static const IconData reveal = LucideIcons.eye;
  static const IconData conceal = LucideIcons.eyeOff;
  static const IconData cameraBlocked = LucideIcons.cameraOff;
}
