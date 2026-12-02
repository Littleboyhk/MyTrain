// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bengali Bangla (`bn`).
class L10nBn extends L10n {
  L10nBn([String locale = 'bn']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ট্র্যাক';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'বুকিং';

  @override
  String get navProfile => 'প্রোফাইল';

  @override
  String get navGames => 'Games';

  @override
  String get gamesTitle => 'Offline Games';

  @override
  String get gamesSubtitle =>
      'No signal needed — play anywhere on your journey';

  @override
  String get gamesSectionPlay => 'PLAY';

  @override
  String get gamesSectionRecords => 'YOUR RECORDS';

  @override
  String get game2048Name => '2048';

  @override
  String get game2048Tagline => 'Swipe to merge tiles';

  @override
  String get ticTacToeName => 'Tic-Tac-Toe';

  @override
  String get ticTacToeTagline => 'Beat the unbeatable AI';

  @override
  String get ludoName => 'Ludo';

  @override
  String get ludoTagline => 'Race four pieces home';

  @override
  String get ludoStart => 'Start Game';

  @override
  String get ludoSetupTitle => 'Ludo';

  @override
  String get ludoSetupBody =>
      'You play red and roll first. Get all four pieces home before the bot does.';

  @override
  String get ludoOpponents => 'OPPONENTS';

  @override
  String get ludoOneBot => '1 bot';

  @override
  String get ludoDifficulty => 'DIFFICULTY';

  @override
  String get ludoCasual => 'Casual';

  @override
  String get ludoSharp => 'Sharp';

  @override
  String get ludoYourTurn => 'Your turn — roll';

  @override
  String get ludoTapPiece => 'Tap a piece to move it';

  @override
  String get ludoRolling => 'Rolling…';

  @override
  String get ludoMoving => 'Moving…';

  @override
  String ludoBotTurn(String seat) {
    return '$seat is thinking…';
  }

  @override
  String get ludoNoMove => 'No legal move — turn passes';

  @override
  String get ludoThreeSixes => 'Three sixes — turn forfeited';

  @override
  String get ludoCaptured => 'Captured!';

  @override
  String get ludoYouWin => 'You win!';

  @override
  String ludoYouLose(String seat) {
    return '$seat got home first';
  }

  @override
  String get ludoRecordWins => 'WINS';

  @override
  String get ludoRecordPlayed => 'PLAYED';

  @override
  String get ludoSeatRed => 'Red';

  @override
  String get ludoSeatGreen => 'Green';

  @override
  String get ludoSeatYellow => 'Yellow';

  @override
  String get ludoSeatBlue => 'Blue';

  @override
  String ludoHomeCount(int count) {
    return '$count home';
  }

  @override
  String get gamesBestScore => 'BEST';

  @override
  String get gamesScore => 'SCORE';

  @override
  String get gamesHighestTile => 'BEST TILE';

  @override
  String get gamesNewGame => 'New Game';

  @override
  String get gamesTryAgain => 'Try Again';

  @override
  String get gamesPlayAgain => 'Play Again';

  @override
  String get gamesUndo => 'Undo';

  @override
  String get games2048Won => 'You reached 2048!';

  @override
  String get games2048KeepGoing => 'Keep Going';

  @override
  String get games2048GameOver => 'No moves left';

  @override
  String get games2048Hint => 'Swipe to move all tiles. Same numbers merge.';

  @override
  String get ticTacToeVsAi => 'vs AI';

  @override
  String get ticTacToeTwoPlayer => '2 Players';

  @override
  String get ticTacToeYourTurn => 'Your turn';

  @override
  String get ticTacToeAiTurn => 'AI thinking…';

  @override
  String ticTacToePlayerTurn(String mark) {
    return '$mark to play';
  }

  @override
  String get ticTacToeYouWin => 'You win!';

  @override
  String get ticTacToeYouLose => 'AI wins';

  @override
  String get ticTacToeDraw => 'Draw';

  @override
  String ticTacToeMarkWins(String mark) {
    return '$mark wins!';
  }

  @override
  String get ticTacToeRecordWins => 'Won';

  @override
  String get ticTacToeRecordLosses => 'Lost';

  @override
  String get ticTacToeRecordDraws => 'Drawn';

  @override
  String get ticTacToeAiNote => 'Only games against the AI are counted.';

  @override
  String get gamesResetRecords => 'Reset records';

  @override
  String get gamesResetConfirmTitle => 'Reset game records?';

  @override
  String get gamesResetConfirmBody =>
      'Your best score and win record will be cleared. This cannot be undone.';

  @override
  String get gamesResetConfirmAction => 'Reset';

  @override
  String get gamesCancel => 'Cancel';

  @override
  String get gamesNoRecordsYet => 'No games played yet';

  @override
  String get heroTitle => 'আপনার পরবর্তী যাত্রা ট্র্যাক করুন';

  @override
  String get heroSubtitle =>
      'সারা ভারতে লাইভ স্ট্যাটাস, PNR ও প্ল্যাটফর্ম তথ্য';

  @override
  String get nearestStation => 'নিকটতম স্টেশন';

  @override
  String get usingNearestStation => 'নিকটতম স্টেশন ব্যবহার করা হচ্ছে';

  @override
  String get searchByRoute => 'রুট অনুযায়ী';

  @override
  String get searchByTrainNo => 'ট্রেন নম্বর অনুযায়ী';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'কোথা থেকে';

  @override
  String get fieldTo => 'কোথায়';

  @override
  String get selectStation => 'স্টেশন নির্বাচন করুন';

  @override
  String get searchTrains => 'ট্রেন খুঁজুন';

  @override
  String get hintTrainNumber => 'ট্রেন নম্বর লিখুন (যেমন 12951)';

  @override
  String get hintSearchAny => 'ট্রেনের নাম, নম্বর বা স্টেশন খুঁজুন';

  @override
  String get searchCityStationCode => 'শহর, স্টেশন বা কোড খুঁজুন';

  @override
  String get selectOrigin => 'যাত্রা শুরুর স্টেশন নির্বাচন করুন';

  @override
  String get selectDestination => 'গন্তব্য স্টেশন নির্বাচন করুন';

  @override
  String get sectionRecent => 'সাম্প্রতিক';

  @override
  String get sectionPopular => 'জনপ্রিয় স্টেশন';

  @override
  String get filterAllTrains => 'সব ট্রেন';

  @override
  String get filterNearby => 'কাছাকাছি';

  @override
  String get filterRunningStatus => 'চলাচলের অবস্থা';

  @override
  String get filterPnrStatus => 'PNR অবস্থা';

  @override
  String get filterLiveMap => 'লাইভ ম্যাপ';

  @override
  String get filterExpress => 'এক্সপ্রেস';

  @override
  String get filterSuperfast => 'সুপারফাস্ট';

  @override
  String get filterPassenger => 'প্যাসেঞ্জার';

  @override
  String get filterOnTime => 'সময়মতো';

  @override
  String get filterDelayed => 'বিলম্বিত';

  @override
  String countDepartures(int count) {
    return '$countটি আসন্ন প্রস্থান';
  }

  @override
  String countNearYou(int count) {
    return 'আপনার কাছে $countটি ট্রেন';
  }

  @override
  String countRunning(int count) {
    return '$countটি ট্রেন চলছে';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$countটি ট্রেন · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" এর সাথে মিলছে $countটি';
  }

  @override
  String get sectionPersonal => 'PERSONAL';

  @override
  String get sectionSpot => 'SPOT SETTINGS';

  @override
  String get sectionSpeedometer => 'SPEEDOMETER SETTINGS';

  @override
  String get sectionMapView => 'MAP VIEW';

  @override
  String get sectionThreeDView => '3D LIVE VIEW';

  @override
  String get sectionSearchResults => 'SEARCH RESULTS';

  @override
  String get sectionAlarm => 'ALARM SETTINGS';

  @override
  String get timeSettings => 'Time settings';

  @override
  String get timeSettingsHint => 'Show times as AM/PM instead of 24-hour';

  @override
  String get insideTrainSetting => 'Are you inside train option';

  @override
  String get insideTrainSettingHint =>
      'Suggest sharing your location when a journey opens';

  @override
  String get spotNotifications => 'Spot notifications';

  @override
  String get spotNotificationsHint =>
      'Your location as a standing notification';

  @override
  String get spotNotificationsUnsupported =>
      'Not available in this build — needs a notification plugin, and has no web equivalent';

  @override
  String get speedometerSetting => 'Speedometer (Beta)';

  @override
  String get speedometerSettingHint => 'Show live GPS speed while tracking';

  @override
  String get speedometerRequiresGps =>
      'Appears on the tracking screen once you start sharing your location in GPS mode, which is where the speed reading comes from.';

  @override
  String get mapViewSetting => 'Route map on train cards';

  @override
  String get mapViewSettingHint =>
      'Show a satellite map of the route in search results';

  @override
  String get mapViewOffNote =>
      'Off by default to save mobile data — each map on screen downloads satellite tiles. Turn it on any time.';

  @override
  String get mapViewOnNote =>
      'Every train card in your search results now loads a satellite map of its route.';

  @override
  String get threeDViewSetting => '3D train & station view';

  @override
  String get threeDViewSettingHint =>
      'Watch an interactive 3D train and station diorama while tracking';

  @override
  String get threeDViewOffNote =>
      'Off by default to keep the app small — 3D train & station models are downloaded only if you enable this.';

  @override
  String get threeDDownloadPack => 'Download 3D pack';

  @override
  String get threeDClearCache => 'Delete 3D pack';

  @override
  String get compactResultsSetting => 'Compact search results';

  @override
  String get compactResultsSettingHint =>
      'Fit more trains on screen by tightening each card';

  @override
  String get compactResultsOffNote =>
      'Results use the roomy layout. Trains that have already left are dimmed either way — that is not affected by this switch.';

  @override
  String get compactResultsOnNote =>
      'Cards are tighter and the weekday row uses single letters. Same information, more trains per screen.';

  @override
  String get notRunningToday => 'Not running today';

  @override
  String get alarmTone => 'Alarm tone';

  @override
  String alarmToneChanged(String tone) {
    return 'Alarm tone set to $tone';
  }

  @override
  String get alarmTonePlaybackNote =>
      'Select an alarm tone to preview and set your preferred sound.';

  @override
  String get noTrainsMatch => 'আপনার ফিল্টারের সাথে কোনো ট্রেন মিলছে না';

  @override
  String trainNotFound(String number) {
    return 'Train $number not found';
  }

  @override
  String get trainNotFoundHint => 'Check the number and try again';

  @override
  String get trainLookupFailed => 'Couldn\'t check right now';

  @override
  String get trainLookupFailedHint =>
      'Something went wrong reaching the railway data. Try again in a moment.';

  @override
  String searchingTrain(String number) {
    return 'Looking up train $number…';
  }

  @override
  String get statusOnTime => 'সময়মতো';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes মিনিট বিলম্ব';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes মিনিটে';
  }

  @override
  String get platformTba => 'প্ল্যাটফর্ম ঘোষণা হয়নি';

  @override
  String get liveGps => 'লাইভ GPS';

  @override
  String get pantry => 'প্যান্ট্রি';

  @override
  String get acThreeTier => 'AC 3-টিয়ার';

  @override
  String get acTwoTier => 'AC 2-টিয়ার';

  @override
  String scheduledDays(Object days) {
    return 'নির্ধারিত · $days';
  }

  @override
  String get runsDaily => 'প্রতিদিন';

  @override
  String get bookTitle => 'আপনার টিকিট বুক করুন';

  @override
  String get bookBody => 'সংরক্ষণ সরকারি IRCTC পোর্টালে হয়।';

  @override
  String get bookCta => 'IRCTC-তে এগিয়ে যান';

  @override
  String get bookSheetTitle => 'IRCTC-তে বুক করুন';

  @override
  String get bookSheetBody => 'টিকিট বুকিং সরকারি IRCTC পোর্টালে হয়।';

  @override
  String get bookOpening => 'IRCTC খোলা হচ্ছে — সংযুক্তি শিগগিরই';

  @override
  String get cancel => 'বাতিল';

  @override
  String get tryAgain => 'আবার চেষ্টা করুন';

  @override
  String get gotIt => 'বুঝেছি';

  @override
  String get pnrHint => '১০ সংখ্যার PNR';

  @override
  String get pnrCheckCta => 'PNR অবস্থা দেখুন';

  @override
  String get pnrNotFoundTitle => 'PNR পাওয়া যায়নি';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr খুঁজে পাওয়া যায়নি। আপনার টিকিটের ১০ সংখ্যার নম্বর যাচাই করে আবার চেষ্টা করুন।';
  }

  @override
  String get pnrSampleTip => 'টিপ: লাইভ উদাহরণ দেখতে উপরের নমুনায় ট্যাপ করুন।';

  @override
  String get pnrSampleConfirmed => 'নিশ্চিত';

  @override
  String get pnrSampleWaitlisted => 'অপেক্ষমাণ';

  @override
  String get pnrSampleMixed => 'মিশ্র';

  @override
  String get checkBackLaterTitle => 'পরে দেখুন';

  @override
  String get pnrQuotaBody =>
      'মাসিক অনুরোধ সীমা শেষ হওয়ায় লাইভ PNR তথ্য সাময়িকভাবে অনুপলব্ধ। পরে চেষ্টা করুন।';

  @override
  String get routeUnavailableTitle => 'রুট অনুপলব্ধ';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'ট্রেন $number এর রুট লোড করা যায়নি।';
  }

  @override
  String get routeUnavailableNotConnected =>
      'এই বিল্ডে লাইভ রুট ডেটা এখনও সংযুক্ত নয়।';

  @override
  String get routeUnavailableQuota =>
      'লাইভ রেলওয়ে ডেটা সাময়িকভাবে অনুপলব্ধ। পরে দেখুন।';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'ট্রেন $number এর রুট ডেটা অসঙ্গত মনে হচ্ছে, তাই দেখানো হচ্ছে না।';
  }

  @override
  String liveTimelineStations(int count) {
    return 'লাইভ টাইমলাইন · $countটি স্টেশন';
  }

  @override
  String get destinationAlarm => 'গন্তব্য অ্যালার্ম';

  @override
  String get coachPosition => 'কোচের অবস্থান';

  @override
  String get setAlarm => 'অ্যালার্ম সেট করুন';

  @override
  String get unableToFetchRoute => 'রুট আনা যায়নি। সংযোগ পরীক্ষা করুন।';

  @override
  String get settingsTitle => 'সেটিংস';

  @override
  String get sectionAppearance => 'উপস্থাপনা';

  @override
  String get themeSystem => 'সিস্টেম';

  @override
  String get themeLight => 'লাইট';

  @override
  String get themeDark => 'ডার্ক';

  @override
  String get appearanceHint =>
      'My Train কেমন দেখাবে তা বাছুন। \"সিস্টেম\" আপনার ডিভাইসের সেটিং অনুসরণ করে।';

  @override
  String get sectionLanguage => 'ভাষা';

  @override
  String get language => 'ভাষা';

  @override
  String get sectionAbout => 'অ্যাপ সম্পর্কে';

  @override
  String aboutVersion(Object version) {
    return 'সংস্করণ $version';
  }

  @override
  String get aboutCoverage => 'কভারেজ';

  @override
  String aboutCoverageValue(Object count) {
    return '$countটি রেলস্টেশন';
  }

  @override
  String get aboutStationData => 'স্টেশন ডেটা';

  @override
  String get chooseLanguage => 'ভাষা নির্বাচন করুন';

  @override
  String get chooseLanguageSubtitle =>
      'My Train কোন ভাষায় পড়তে চান তা বাছুন।';

  @override
  String get submit => 'জমা দিন';

  @override
  String languageChanged(Object language) {
    return 'ভাষা $language এ সেট করা হয়েছে';
  }

  @override
  String platformNumber(Object platform) {
    return 'প্ল্যাটফর্ম $platform';
  }

  @override
  String get weekdayLetters => 'রবি,সোম,মঙ্গল,বুধ,বৃহ,শুক্র,শনি';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date পর্যন্ত চলে';
  }
}
