// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Marathi (`mr`).
class L10nMr extends L10n {
  L10nMr([String locale = 'mr']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ट्रॅक';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'बुकिंग';

  @override
  String get navProfile => 'प्रोफाइल';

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
  String get heroTitle => 'तुमचा पुढील प्रवास ट्रॅक करा';

  @override
  String get heroSubtitle =>
      'संपूर्ण भारतात लाइव्ह स्थिती, PNR आणि प्लॅटफॉर्म माहिती';

  @override
  String get nearestStation => 'जवळचे स्थानक';

  @override
  String get usingNearestStation => 'जवळचे स्थानक वापरले जात आहे';

  @override
  String get searchByRoute => 'मार्गानुसार';

  @override
  String get searchByTrainNo => 'गाडी क्रमांकानुसार';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'कुठून';

  @override
  String get fieldTo => 'कुठवर';

  @override
  String get selectStation => 'स्थानक निवडा';

  @override
  String get searchTrains => 'गाड्या शोधा';

  @override
  String get hintTrainNumber => 'गाडी क्रमांक टाका (उदा. 12951)';

  @override
  String get hintSearchAny => 'गाडीचे नाव, क्रमांक किंवा स्थानक शोधा';

  @override
  String get searchCityStationCode => 'शहर, स्थानक किंवा कोड शोधा';

  @override
  String get selectOrigin => 'प्रस्थान स्थानक निवडा';

  @override
  String get selectDestination => 'गंतव्य स्थानक निवडा';

  @override
  String get sectionRecent => 'अलीकडील';

  @override
  String get sectionPopular => 'लोकप्रिय स्थानके';

  @override
  String get filterAllTrains => 'सर्व गाड्या';

  @override
  String get filterNearby => 'जवळपास';

  @override
  String get filterRunningStatus => 'धावण्याची स्थिती';

  @override
  String get filterPnrStatus => 'PNR स्थिती';

  @override
  String get filterLiveMap => 'लाइव्ह नकाशा';

  @override
  String get filterExpress => 'एक्सप्रेस';

  @override
  String get filterSuperfast => 'सुपरफास्ट';

  @override
  String get filterPassenger => 'पॅसेंजर';

  @override
  String get filterOnTime => 'वेळेवर';

  @override
  String get filterDelayed => 'उशीर';

  @override
  String countDepartures(int count) {
    return '$count आगामी प्रस्थाने';
  }

  @override
  String countNearYou(int count) {
    return 'तुमच्या जवळ $count गाड्या';
  }

  @override
  String countRunning(int count) {
    return '$count गाड्या धावत आहेत';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count गाड्या · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" शी जुळणाऱ्या $count';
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
  String get noTrainsMatch => 'तुमच्या फिल्टरशी कोणतीही गाडी जुळत नाही';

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
  String get statusOnTime => 'वेळेवर';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes मिनिटे उशीर';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes मिनिटांत';
  }

  @override
  String get platformTba => 'प्लॅटफॉर्म जाहीर नाही';

  @override
  String get liveGps => 'लाइव्ह GPS';

  @override
  String get pantry => 'पँट्री';

  @override
  String get acThreeTier => 'AC 3-टियर';

  @override
  String get acTwoTier => 'AC 2-टियर';

  @override
  String scheduledDays(Object days) {
    return 'नियोजित · $days';
  }

  @override
  String get runsDaily => 'दररोज';

  @override
  String get bookTitle => 'तुमचे तिकीट बुक करा';

  @override
  String get bookBody => 'आरक्षण अधिकृत IRCTC पोर्टलवर होते.';

  @override
  String get bookCta => 'IRCTC वर सुरू ठेवा';

  @override
  String get bookSheetTitle => 'IRCTC वर बुक करा';

  @override
  String get bookSheetBody => 'तिकीट बुकिंग अधिकृत IRCTC पोर्टलवर होते.';

  @override
  String get bookOpening => 'IRCTC उघडत आहे — एकत्रीकरण लवकरच';

  @override
  String get cancel => 'रद्द करा';

  @override
  String get tryAgain => 'पुन्हा प्रयत्न करा';

  @override
  String get gotIt => 'समजले';

  @override
  String get pnrHint => '10 अंकी PNR';

  @override
  String get pnrCheckCta => 'PNR स्थिती तपासा';

  @override
  String get pnrNotFoundTitle => 'PNR आढळले नाही';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr सापडले नाही. तुमच्या तिकिटावरील 10 अंकी क्रमांक तपासा आणि पुन्हा प्रयत्न करा.';
  }

  @override
  String get pnrSampleTip =>
      'टीप: लाइव्ह उदाहरण पाहण्यासाठी वरील नमुन्यावर टॅप करा.';

  @override
  String get pnrSampleConfirmed => 'निश्चित';

  @override
  String get pnrSampleWaitlisted => 'प्रतीक्षा यादी';

  @override
  String get pnrSampleMixed => 'मिश्र';

  @override
  String get checkBackLaterTitle => 'नंतर पहा';

  @override
  String get pnrQuotaBody =>
      'मासिक विनंती मर्यादा संपल्याने लाइव्ह PNR माहिती तात्पुरती उपलब्ध नाही. कृपया नंतर प्रयत्न करा.';

  @override
  String get routeUnavailableTitle => 'मार्ग उपलब्ध नाही';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'गाडी $number चा मार्ग लोड होऊ शकला नाही.';
  }

  @override
  String get routeUnavailableNotConnected =>
      'या बिल्डमध्ये लाइव्ह मार्ग डेटा अद्याप जोडलेला नाही.';

  @override
  String get routeUnavailableQuota =>
      'लाइव्ह रेल्वे डेटा तात्पुरता उपलब्ध नाही. कृपया नंतर पहा.';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'गाडी $number चा मार्ग डेटा विसंगत वाटतो, म्हणून दाखवला जात नाही.';
  }

  @override
  String liveTimelineStations(int count) {
    return 'लाइव्ह टाइमलाइन · $count स्थानके';
  }

  @override
  String get destinationAlarm => 'गंतव्य गजर';

  @override
  String get coachPosition => 'डबा स्थिती';

  @override
  String get setAlarm => 'गजर लावा';

  @override
  String get unableToFetchRoute => 'मार्ग मिळवता आला नाही. कनेक्शन तपासा.';

  @override
  String get settingsTitle => 'सेटिंग्ज';

  @override
  String get sectionAppearance => 'देखावा';

  @override
  String get themeSystem => 'सिस्टम';

  @override
  String get themeLight => 'लाइट';

  @override
  String get themeDark => 'डार्क';

  @override
  String get appearanceHint =>
      'My Train कसे दिसावे ते निवडा. \"सिस्टम\" तुमच्या डिव्हाइसची सेटिंग पाळते.';

  @override
  String get sectionLanguage => 'भाषा';

  @override
  String get language => 'भाषा';

  @override
  String get sectionAbout => 'अॅपविषयी';

  @override
  String aboutVersion(Object version) {
    return 'आवृत्ती $version';
  }

  @override
  String get aboutCoverage => 'व्याप्ती';

  @override
  String aboutCoverageValue(Object count) {
    return '$count रेल्वे स्थानके';
  }

  @override
  String get aboutStationData => 'स्थानक डेटा';

  @override
  String get chooseLanguage => 'भाषा निवडा';

  @override
  String get chooseLanguageSubtitle =>
      'My Train कोणत्या भाषेत वाचायचे ते निवडा.';

  @override
  String get submit => 'सबमिट करा';

  @override
  String languageChanged(Object language) {
    return 'भाषा $language वर सेट केली';
  }

  @override
  String platformNumber(Object platform) {
    return 'प्लॅटफॉर्म $platform';
  }

  @override
  String get weekdayLetters => 'रवि,सोम,मंगळ,बुध,गुरु,शुक्र,शनि';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date पर्यंत धावते';
  }
}
